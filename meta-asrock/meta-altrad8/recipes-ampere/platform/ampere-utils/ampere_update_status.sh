#!/bin/bash
# shellcheck shell=bash
#
# Report the stages of a host firmware update, for the flashing scripts to
# source.
#
# Each stage, success and failure is logged as a standard Redfish Update
# registry event, so it shows in the Redfish event log and the web UI. When
# the update was started through the BMC's update service (Redfish, the web
# UI), the percentage done also goes to the update's ActivationProgress,
# which bmcweb shows as the update task's PercentComplete.
#
# Usage: update_init <image file> <what is being updated>
#        update_stage <stage> <percent> <description>
#        host_power_off, host_power_restore
#        fail <reason>
#        update_done

UPDATE_ID=""
UPDATE_SERVICE=""
UPDATE_IMAGE="firmware image"
UPDATE_DEVICE="host firmware"
UPDATE_STAGE="preparing"
UPDATE_FAILURE=""
UPDATE_ACTIVE=0

update_event() { # <Update registry message> <arg1> <arg2> [<priority>]
	local a1=${2//,/;} a2=${3//,/;}
	journal-send <<EOF || true
MESSAGE=Firmware update: $1: $a1; $a2
PRIORITY=${4:-6}
REDFISH_MESSAGE_ID=Update.1.2.$1
REDFISH_MESSAGE_ARGS=$a1,$a2
EOF
}

update_progress() { # <percent>
	local path=/xyz/openbmc_project/software/$UPDATE_ID
	local interface=xyz.openbmc_project.Software.ActivationProgress
	[ -n "$UPDATE_ID" ] || return 0
	# The name of the update service depends on how it was built
	if [ -z "$UPDATE_SERVICE" ]; then
		UPDATE_SERVICE=$(busctl call xyz.openbmc_project.ObjectMapper \
			/xyz/openbmc_project/object_mapper \
			xyz.openbmc_project.ObjectMapper GetObject sas \
			"$path" 1 "$interface" 2> /dev/null | cut -d '"' -f 2) || true
	fi
	if [ -z "$UPDATE_SERVICE" ] ||
		! busctl set-property "$UPDATE_SERVICE" "$path" "$interface" \
			Progress y "$1" > /dev/null; then
		echo "The progress ($1%) could not be reported"
	fi
}

update_init() { # <image file> <what is being updated>
	local dir version
	dir=$(dirname "$1")
	case "$dir" in
		/tmp/images/*) UPDATE_ID=$(basename "$dir") ;;
	esac
	UPDATE_IMAGE=$(basename "$1")
	if [ -f "$dir/MANIFEST" ]; then
		version=$(sed -n 's/^version=//p' "$dir/MANIFEST")
		[ -n "$version" ] && UPDATE_IMAGE="$version"
	fi
	UPDATE_DEVICE="$2"
	UPDATE_ACTIVE=1
	echo "Updating the $UPDATE_DEVICE with $UPDATE_IMAGE"
}

update_stage() { # <stage> <percent> <description>
	UPDATE_STAGE="$1"
	echo "== $3"
	case "$1" in
		writing)
			update_event InstallingOnComponent "$UPDATE_IMAGE" "$UPDATE_DEVICE" ;;
		verifying)
			update_event VerifyingAtComponent "$UPDATE_IMAGE" "$UPDATE_DEVICE" ;;
	esac
	update_progress "$2"
}

fail() { # <reason>
	UPDATE_FAILURE="$1"
	echo "Error: $1" >&2
	exit 1
}

# Log the failure, for an EXIT trap: call it with the exit status.
update_finish() { # <exit status>
	local reason message=ApplyFailed
	[ "$UPDATE_ACTIVE" = 1 ] || return 0
	UPDATE_ACTIVE=0
	[ "$1" -eq 0 ] && return 0
	reason=${UPDATE_FAILURE:-"unexpected error while $UPDATE_STAGE"}
	[ "$UPDATE_STAGE" = verifying ] && message=VerificationFailed
	echo "Update failed: $reason" >&2
	update_event "$message" "$UPDATE_IMAGE ($reason)" "$UPDATE_DEVICE" 3
}

chassis_state() {
	obmcutil chassisstate | awk -F. '{print $NF}'
}

wait_for_chassis_off() { # <seconds>
	local cnt=$(($1 / 2))
	while [ "$cnt" -gt 0 ]; do
		sleep 2
		[ "$(chassis_state)" != On ] && return 0
		cnt=$((cnt - 1))
	done
	return 1
}

# Power the host off for flashing: ask its OS to shut down, as the power
# button does, and cut the power only if it has not shut down in 4 minutes.
# Sets chassisstate to the state before, to power the host on again after.
host_power_off() {
	chassisstate=$(chassis_state)
	echo "Current chassis state: $chassisstate"
	[ "$chassisstate" = On ] || return 0

	echo "Asking the host to shut down"
	obmcutil poweroff
	if wait_for_chassis_off 240; then
		echo "The host shut down cleanly."
		return 0
	fi

	echo "The host did not shut down in 4 minutes: cutting its power"
	update_progress 22
	obmcutil chassisoff
	wait_for_chassis_off 60 || fail "the host could not be powered off"
	echo "The host was powered off without shutting down."
}

# Power the host on again if it was on before host_power_off
host_power_restore() {
	[ "${chassisstate:-}" = On ] || return 0
	echo "Waiting 20 seconds before turning on the host"
	sleep 20
	echo "Turning on the host"
	obmcutil poweron
}

update_done() {
	UPDATE_ACTIVE=0
	echo "== Done: the $UPDATE_DEVICE was updated with $UPDATE_IMAGE"
	update_event UpdateSuccessful "$UPDATE_DEVICE" "$UPDATE_IMAGE"
}
