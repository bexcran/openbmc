#!/bin/bash

DELAY_BEFORE_BIND=5
# Bind again every 5 seconds for up to 5 minutes
MAX_ATTEMPTS=60

DEVICE="2-004f"
DRIVER_PATH="/sys/bus/i2c/drivers/smpro-core"

# smpro-hwmon only looks for empty DIMM slots when it is bound. Until the host
# firmware has filled in the DIMM temperatures it either hides every DIMM or
# exposes the empty slots, whose temperature then cannot be read.
dimm_sensors_ready() {
	local label found=1

	for label in "${DRIVER_PATH}/${DEVICE}"/smpro-hwmon.*/hwmon/hwmon*/temp*_label; do
		if ! grep -q "CH[0-7] DIMM" "${label}" 2>/dev/null; then
			continue
		fi
		if ! cat "${label%_label}_input" > /dev/null 2>&1; then
			return 1
		fi
		found=0
	done

	return "${found}"
}

if [ -d "${DRIVER_PATH}/${DEVICE}" ] && dimm_sensors_ready; then
	echo "Driver ${DEVICE} is already bound."
	exit 0
fi

for (( i = 0; i < MAX_ATTEMPTS; i++ )); do
	sleep "${DELAY_BEFORE_BIND}"
	if [ "$(ampere_power_util.sh status)" = "off" ]; then
		echo "The host was turned off"
		exit 0
	fi

	if [ -d "${DRIVER_PATH}/${DEVICE}" ]; then
		echo "${DEVICE}" > "${DRIVER_PATH}/unbind"
	fi

	echo "Binding ${DEVICE}"
	if echo "${DEVICE}" > "${DRIVER_PATH}/bind" && dimm_sensors_ready; then
		# psusensor only looks for hwmon devices when it starts
		systemctl try-restart xyz.openbmc_project.psusensor.service
		exit 0
	fi
done

echo "No DIMM temperatures after ${MAX_ATTEMPTS} attempts"
exit 0
