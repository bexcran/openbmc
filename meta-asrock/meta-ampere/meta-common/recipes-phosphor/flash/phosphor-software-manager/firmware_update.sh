#!/bin/bash

usage () {
	echo "Usage:"
	echo "      $(basename "$0") <image path> "
	echo "Where:"
	echo "	<image path>: the path link to folder, which include image file and MANIFEST"
	echo "Example:"
	echo "     $(basename "$0") /tmp/images/ghdh1393"
}


# Log why an update was refused in the Redfish event log, where the user
# can see it.
refuse() { # <reason>
	echo "ERROR: $1"
	if [ -f /usr/share/ampere-utils/ampere_update_status.sh ]; then
		# shellcheck source=/dev/null
		. /usr/share/ampere-utils/ampere_update_status.sh
		update_event UpdateNotApplicable \
			"$(sed -n 's/^version=//p' "$MANIFEST_PATH" 2>/dev/null) ($1)" \
			"host firmware" 3
	fi
	exit 1
}

IMG_PATH="$1"
if [ ! -d "$IMG_PATH" ]; then
	echo "The folder $IMG_PATH does not exist"
	usage
	exit 1
fi

MANIFEST_PATH="${IMG_PATH}/MANIFEST"
if [ ! -f "$MANIFEST_PATH" ]; then
	echo "The MANIFEST file $MANIFEST_PATH does not exist"
	usage
	exit 1
fi

# OpenBMC's gen-bios-tar puts the value in quotes
EXTENDED_VERSION=$(awk '/ExtendedVersion/ {print}' "${MANIFEST_PATH}" | cut -d "=" -f 2 | tr -d '"')

# If the ExtendedVersion is empty, set default to update the host firmware on primary device
if [ -z "$EXTENDED_VERSION" ]
then
	EXTENDED_VERSION="primary"
fi

# Assign the command based on the ExtendedVersion
case ${EXTENDED_VERSION} in
	"primary")
		IMAGE=$(find "${IMG_PATH}" -type f \( -name "*.img" -o -name "*.bin" -o -name "*.rom" -o -name "*.spi" \))
		# The contents of the image decide what is flashed: UEFI, TF-A (ATF)
		# and UEFI, or the whole SPI-NOR flash
		CMD="/usr/sbin/ampere_flash_bios.sh $IMAGE"
		;;

	"primary-full")
		IMAGE=$(find "${IMG_PATH}" -type f \( -name "*.img" -o -name "*.bin" -o -name "*.rom" -o -name "*.spi" \))
		CMD="/usr/sbin/ampere_flash_bios.sh --full $IMAGE"
		;;

	"eeprom" | "eeprom-primary" | "scp-primary")
		IMAGE=$(find "${IMG_PATH}" -type f \( -name "*.img" -o -name "*.slim" -o -name "*.rom" -o -name "*.bin" \))
		CMD="/usr/sbin/ampere_firmware_upgrade.sh eeprom $IMAGE 1"
		;;

	"eeprom-secondary" | "scp-secondary")
		IMAGE=$(find "${IMG_PATH}" -type f \( -name "*.img" -o -name "*.slim" -o -name "*.rom" -o -name "*.bin" \))
		CMD="/usr/sbin/ampere_firmware_upgrade.sh eeprom $IMAGE 2"
		;;

	"fru" | "mbfru")
		IMAGE=$(find "${IMG_PATH}" -type f \( -name "*.bin" \))
		CMD="/usr/sbin/ampere_firmware_upgrade.sh fru $IMAGE 1"
		;;


	"bmcfru")
		IMAGE=$(find "${IMG_PATH}" -type f \( -name "*.bin" \))
		CMD="/usr/sbin/ampere_firmware_upgrade.sh fru $IMAGE 2"
		;;
	*)
		refuse "unknown ExtendedVersion ${EXTENDED_VERSION} in the MANIFEST"
		;;
esac


if [ -z "$IMAGE" ]
then
	refuse "the package has no firmware image file"
fi
if [ "$(echo "$IMAGE" | wc -l)" -ne 1 ]
then
	refuse "the package has more than one firmware image file"
fi

if ! eval "$CMD";
then
	echo "ERROR: The firmware update not successful"
	exit 1
fi
