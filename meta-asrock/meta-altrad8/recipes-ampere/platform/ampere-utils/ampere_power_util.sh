#!/bin/bash

# File indicating we've sent a request to the host to shut down
HOST_SHUTDOWN_IN_PROGRESS_FILE="/run/openbmc/host@0-softpoweroff"
# File indicating the host has indicated it's finished shutting down
HOST_SHUTDOWN_ACK_FILE="/run/openbmc/host@0-softpoweroff-shutdown-ack"
# Time to let the host OS shut down before giving up on its shutdown_ack
HOST_SHUTDOWN_TIMEOUT_SECONDS=180
# Power supply power-good signal, written by ampere_power_monitor.sh
POWER_GOOD_FILE="/run/openbmc/ps-pwr-ok"

# Usage of this utility
usage() {
	echo "Usage:"
	echo "  ampere_power_util.sh [status|shutdown_ack|force_reset|soft_off|host_reboot_wa]"
}

set_gpio() {
	gpio_name=$1
	gpio_value=$2

	# shellcheck disable=SC2046
	gpioset $(gpiofind "${gpio_name}")="${gpio_value}"
}

# ampere_power_monitor.sh holds the ps-pwr-ok line and keeps this file, and the
# chassis and host state on D-Bus, up to date.
power_status() {
	if [ "$(cat "${POWER_GOOD_FILE}" 2>/dev/null)" = "1" ]; then
		echo "on"
	else
		echo "off"
	fi
}

# ampere_power_monitor.sh can take over 10 seconds to notice a change that
# happens while it publishes the previous one.
wait_for_power_off() {
	for _ in {1..30}; do
		if [ "$(power_status)" = "off" ]; then
			return 0
		fi
		sleep 1
	done
	return 1
}

shutdown_ack() {
	# The shutdown ack signal from the host (via the CPLD) is used to indicate
	# to the BMC that the host would like to power off the system.
	if [ -f "/run/openbmc/host@0-softpoweroff" ]; then
		# soft_off() is waiting for this file and will turn the power off
		echo "Shutdown ACK signal received: host has shut down."
		touch /run/openbmc/host@0-softpoweroff-shutdown-ack
		return
	else
		echo "Shutdown ACK signal received: host requested to turn off power."
		set_gpio control-power-n 0
		sleep 6
		set_gpio control-power-n 1
	fi

	if ! wait_for_power_off; then
		echo "ps-pwr-ok still returns on... Shutdown failed."
		exit 1
	fi
}

# The host has finished shutting down for a reboot and waits to be reset.
# host0-ready drops while the host is held in reset: use that to check that the
# reset was seen, since otherwise the host stays down.
reset_ack() {
	for attempt in 1 2 3; do
		set_gpio host0-sysreset-n 0
		sleep 1
		# shellcheck disable=SC2046
		ready=$(gpioget $(gpiofind host0-ready))
		set_gpio host0-sysreset-n 1
		if [ "${ready}" != "1" ]; then
			echo "Host was reset."
			return 0
		fi
		echo "Host did not respond to reset attempt ${attempt}."
		sleep 2
	done
	return 1
}

soft_off() {
	# Nothing would answer, and the power could come on during the wait
	if [ "$(power_status)" = "off" ]; then
		echo "Host power is already off."
		return 0
	fi

	# Trigger host shutdown request
	rm -f "${HOST_SHUTDOWN_ACK_FILE}"
	touch "${HOST_SHUTDOWN_IN_PROGRESS_FILE}"
	set_gpio host0-shd-req-n 0
	sleep 1s
	set_gpio host0-shd-req-n 1

	echo "Sent shutdown request to host. Waiting for shutdown ACK signal."
	cnt="${HOST_SHUTDOWN_TIMEOUT_SECONDS}"
	while [ $cnt -gt 0 ];
	do
		# Wait for shutdown ACK. shutdown_ack() will create the host@0-softpoweroff-shutdown-ack file
		if [ -f "${HOST_SHUTDOWN_ACK_FILE}" ]; then
			# Host has completed shutting down
			break
		fi
		sleep 1
		cnt=$((cnt - 1))
	done

	if [ $cnt -gt 0 ]; then
		# Soft poweroff is successful
		echo "Host indicated it finished shutting down after $((HOST_SHUTDOWN_TIMEOUT_SECONDS - cnt))s."
		rm -f "${HOST_SHUTDOWN_IN_PROGRESS_FILE}"
		if [ ! -f "${HOST_SHUTDOWN_ACK_FILE}" ]; then
			echo "WARNING: host shutdown ack file doesn't exist."
		fi
		rm -f "${HOST_SHUTDOWN_ACK_FILE}"
		set_gpio control-power-n 0
		sleep 6
		set_gpio control-power-n 1
		wait_for_power_off
	else
		# Otherwise a later shutdown would be taken for the answer to this one
		rm -f "${HOST_SHUTDOWN_IN_PROGRESS_FILE}"
		echo "Soft poweroff was unsuccessful. Host failed to indicate having finished shutting down in ${HOST_SHUTDOWN_TIMEOUT_SECONDS}s."
		exit 1
	fi
}

force_reset() {
	if [ -f "${HOST_SHUTDOWN_IN_PROGRESS_FILE}" ]; then
		# In graceful host reset, after triggering OS shutdown,
		# the phosphor-state-manager will call force-warm-reset
		# In this case the force_reset should wait for shutdown_ack from the host
		echo "Waiting for host to shut down before rebooting."
		cnt="${HOST_SHUTDOWN_TIMEOUT_SECONDS}"
		while [ $cnt -gt 0 ];
		do
			if [ -f "${HOST_SHUTDOWN_ACK_FILE}" ]; then
				# Host has finished shutting down
				break
			fi
			echo "Waiting for shutdown ACK: ${cnt}s remaining"
			sleep 1
			cnt=$((cnt - 1))
		done
		# The host OS failed to shutdown
		if [ $cnt = 0 ]; then
			echo "Shutdown ACK timed out after ${HOST_SHUTDOWN_TIMEOUT_SECONDS}s."
			exit 1
		else
			echo "Host has finished shutting down."
		fi
	fi
	echo "Rebooting the host."
	set_gpio host0-sysreset-n 0
	sleep 1
	set_gpio host0-sysreset-n 1
}

force_off() {
	echo "Force power off the host."
	set_gpio control-power-n 0
	sleep 6
	set_gpio control-power-n 1
}

host_reboot_wa() {
	busctl set-property xyz.openbmc_project.State.Chassis \
		/xyz/openbmc_project/state/chassis0 xyz.openbmc_project.State.Chassis \
		RequestedPowerTransition s "xyz.openbmc_project.State.Chassis.Transition.Off"

	while ( true )
	do
		if systemctl status obmc-power-off@0.target | grep "Active: active"; then
			break
		fi
		sleep 2
	done
	echo "The power is already Off."

	busctl set-property xyz.openbmc_project.State.Host \
		/xyz/openbmc_project/state/host0 xyz.openbmc_project.State.Host \
		RequestedHostTransition s "xyz.openbmc_project.State.Host.Transition.On"
}

if [ $# -lt 1 ]; then
	echo "Insufficient number of parameters"
	usage
	exit 1
fi

mkdir -p /run/openbmc/

if [ "$1" == "shutdown_ack" ]; then
	shutdown_ack
elif [ "$1" == "reset_ack" ]; then
	reset_ack
elif [ "$1" == "status" ]; then
	power_status
elif [ "$1" == "force_reset" ]; then
	force_reset
elif [ "$1" == "host_reboot_wa" ]; then
	host_reboot_wa
elif [ "$1" == "soft_off" ]; then
	soft_off
elif [ "$1" == "force_off" ]; then
  force_off
else
	echo "Invalid parameter"
	usage
fi

exit 0
