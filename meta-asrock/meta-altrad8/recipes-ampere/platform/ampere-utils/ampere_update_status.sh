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
#        fail <reason>
#        update_done

UPDATE_ID=""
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
	[ -n "$UPDATE_ID" ] || return 0
	busctl set-property xyz.openbmc_project.Software.BMC.Updater \
		"/xyz/openbmc_project/software/$UPDATE_ID" \
		xyz.openbmc_project.Software.ActivationProgress Progress y "$1" \
		> /dev/null 2>&1 || true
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

update_done() {
	UPDATE_ACTIVE=0
	echo "== Done: the $UPDATE_DEVICE was updated with $UPDATE_IMAGE"
	update_event UpdateSuccessful "$UPDATE_DEVICE" "$UPDATE_IMAGE"
}
