#!/bin/bash
#
# Follow the power supply's power-good signal and publish it as the chassis and
# host power state, so that IPMI and Redfish report what the hardware is doing
# even when the host powers itself off or the BMC reboots under a running host.
#
# Only one process can hold a GPIO line at a time. This service is the only
# reader of ps-pwr-ok: everything else reads the value from STATE_FILE.

STATE_FILE="/run/openbmc/ps-pwr-ok"
# Tells the state manager units that the chassis was already on at BMC boot
CHASSIS_ON_FILE="/run/openbmc/chassis@0-on"
# Re-read the line and check the published state this often
RECHECK_SECONDS=10

STATE="xyz.openbmc_project.State"

get_state() {
	busctl get-property "${STATE}.$1" "/xyz/openbmc_project/state/${1,,}0" \
		"${STATE}.$1" "$2" | sed 's/.*\.//; s/"$//'
}

set_state() {
	echo "$1 state is $4, setting it to $3"
	busctl set-property "${STATE}.$1" "/xyz/openbmc_project/state/${1,,}0" \
		"${STATE}.$1" "$2" s "${STATE}.$1.${2#Current}.$3"
}

# The state managers also set these properties, when a power on or off request
# completes and whether or not the power supply followed, so check them on every
# pass. Unless the power just changed, leave any other state alone: the chassis
# or host may be in transition, or the host quiesced.
publish() {
	local value=$1 changed=$2 chassis="Off" host="Off" current
	if [ "${value}" = "1" ]; then
		chassis="On"
		host="Running"
	fi

	if [ "${changed}" = "1" ]; then
		echo "ps-pwr-ok is ${value}"
		echo "${value}" > "${STATE_FILE}.tmp" && mv "${STATE_FILE}.tmp" "${STATE_FILE}"
	fi

	current=$(get_state Chassis CurrentPowerState)
	if [ "${current}" != "${chassis}" ] &&
		{ [ "${changed}" = "1" ] || [[ "${current}" =~ ^(On|Off)$ ]]; }; then
		set_state Chassis CurrentPowerState "${chassis}" "${current}" || return 1
	fi

	current=$(get_state Host CurrentHostState)
	if [ "${current}" != "${host}" ] &&
		{ [ "${changed}" = "1" ] || [[ "${current}" =~ ^(Off|Running)$ ]]; }; then
		set_state Host CurrentHostState "${host}" "${current}" || return 1
	fi
}

# systemd does nothing when asked to start a target that is still active. These
# stay active when the host is turned on by hand or turns itself off, and the
# next request to turn it off or on would have no effect.
clear_targets() {
	local targets
	if [ "$1" = "1" ]; then
		targets="obmc-host-shutdown obmc-host-stop obmc-host-stop-pre
			obmc-host-stopping obmc-host-stopped obmc-host-reboot
			obmc-chassis-hard-poweroff obmc-chassis-poweroff
			obmc-chassis-powered-off"
	else
		targets="obmc-host-start obmc-host-startmin obmc-host-start-pre
			obmc-host-starting obmc-host-started obmc-host-already-on
			obmc-host-force-warm-reboot obmc-host-warm-reboot
			obmc-chassis-poweron"
	fi

	# shellcheck disable=SC2046,SC2086
	systemctl --no-block stop $(printf '%s@0.target ' ${targets}) 2>/dev/null
}

# Stopping targets while a power request is being carried out would break it off
request_in_progress() {
	systemctl list-jobs --no-legend --plain |
		grep -qE ' (obmc-(host|chassis)-|host-(poweron|force|graceful)|phosphor-reboot-host|chassis-power)|SoftPowerOff'
}

wait_for_edge() {
	gpiomon --silent --num-events=1 "${chip}" "${line}" &
	local monitor=$!
	( sleep "${RECHECK_SECONDS}"; kill "${monitor}" 2>/dev/null ) &
	local timer=$!
	wait "${monitor}" 2>/dev/null
	kill "${timer}" 2>/dev/null
	wait "${timer}" 2>/dev/null
}

mkdir -p /run/openbmc

if ! read -r chip line < <(gpiofind ps-pwr-ok) || [ -z "${line}" ]; then
	echo "GPIO line ps-pwr-ok not found"
	exit 1
fi

last=""
ready=0
clear=0
while true; do
	if ! value=$(gpioget "${chip}" "${line}"); then
		echo "Failed to read ps-pwr-ok"
		sleep 1
		continue
	fi

	if [ "${value}" != "${last}" ]; then
		if [ "${value}" != "1" ]; then
			rm -f "${CHASSIS_ON_FILE}"
		elif [ -z "${last}" ]; then
			touch "${CHASSIS_ON_FILE}"
		fi
		if [ -n "${last}" ]; then
			clear=1
		fi
		# Record the POST codes of this boot, also one the BMC did not start
		if [ "${value}" = "1" ]; then
			systemctl --no-block start ampere-boot-progress.service
		fi
		# Try again on the next pass if the state managers did not accept it
		if publish "${value}" 1; then
			last="${value}"
		fi
	else
		publish "${value}" 0
	fi

	if [ "${clear}" = "1" ] && ! request_in_progress; then
		clear_targets "${value}"
		clear=0
	fi

	if [ "${ready}" = "0" ]; then
		systemd-notify --ready
		ready=1
	fi

	wait_for_edge
done
