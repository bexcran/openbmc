#!/bin/bash

# Copyright (c) 2021-2025 Ampere Computing LLC

# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#	http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

# shellcheck disable=SC2046

set -o errexit
set -o nounset
set -o pipefail

# shellcheck source=ampere_update_status.sh
. /usr/share/ampere-utils/ampere_update_status.sh

SPI_TO_BMC=0
FLASH_MSG=/run/ampere-flash-bios.msg

# Where the parts of the host firmware are in the SPI-NOR flash:
#   0     blank in Ampere's images
#   4 MB  TF-A, with the board settings in its last 64 KB
#   6 MB  UEFI, in a TF-A Firmware Image Package (FIP)
# An image can hold the whole flash, TF-A and UEFI, or one of the two.
MB=$((1024 * 1024))
TFA_OFFSET=$((4 * MB))
UEFI_OFFSET=$((6 * MB))

# Bytes of the image as hex digits. The offset and length are multiples of 8.
image_hex() { # <offset> <length>
	dd if="$IMAGE" bs=8 skip=$(($1 / 8)) count=$(($2 / 8)) 2> /dev/null |
		hexdump -v -e '/1 "%02x"'
}

le64() { # <16 hex digits, least significant byte first>
	local h=$1
	echo $((16#${h:14:2}${h:12:2}${h:10:2}${h:8:2}${h:6:2}${h:4:2}${h:2:2}${h:0:2}))
}

has_tfa() { # <offset>
	# "AMPC", the start of Ampere's image header
	[ "$(image_hex "$1" 8 | cut -c 1-8)" = 414d5043 ]
}

# Whether there is a FIP with UEFI in it (BL33) at the offset. Ends the
# update if the FIP is cut short.
has_uefi() { # <offset>
	local toc entry pos end bl33=0
	# The header, and more entries than any image has
	toc=$(image_hex "$1" $((16 + 16 * 40)))
	[ "${toc:0:16}" = 010064aa78563412 ] || return 1
	for ((pos = 32; pos + 80 <= ${#toc}; pos += 80)); do
		# UUID, offset, size and flags
		entry=${toc:pos:80}
		case "${entry:0:32}" in
			d6d0eea7fcead54b97829934f234b6e4)
				bl33=1
				;;
			00000000000000000000000000000000)
				# The last entry: its offset is the end of the FIP
				end=$(($1 + $(le64 "${entry:32:16}")))
				[ "$bl33" = 1 ] && [ "$end" -gt "$1" ] || return 1
				[ "$(stat -c %s "$IMAGE")" -ge "$end" ] ||
					fail "the image is incomplete: it should have at least $end bytes"
				return 0
				;;
		esac
	done
	return 1
}

# Sets IMAGE_HOLDS to what the image holds, going by its contents: full, code
# (TF-A and UEFI), uefi or tfa, or nothing if it is not recognized
identify_image() {
	IMAGE_HOLDS=""
	if has_uefi 0; then
		IMAGE_HOLDS=uefi
	elif has_tfa 0; then
		if has_uefi $((UEFI_OFFSET - TFA_OFFSET)); then
			IMAGE_HOLDS=code
		else
			IMAGE_HOLDS=tfa
		fi
	elif has_tfa "$TFA_OFFSET" && has_uefi "$UEFI_OFFSET"; then
		IMAGE_HOLDS=full
	fi
}

area_name() { # <full, code, uefi or tfa>
	case "$1" in
		full) echo "host firmware (whole SPI-NOR flash)" ;;
		code) echo "host TF-A and UEFI firmware" ;;
		tfa) echo "host TF-A firmware" ;;
		uefi) echo "host UEFI firmware" ;;
	esac
}

# Choose the area to write from what the image holds. When an area was asked
# for, check that the image is for it: written elsewhere, it would leave the
# host unable to start.
choose_area() {
	[ "$FORCE" = 1 ] && return 0
	identify_image
	case "$IMAGE_TYPE:$IMAGE_HOLDS" in
		*:) fail "this is not host firmware: found neither UEFI nor TF-A where they should be" ;;
		:tfa) fail "the image holds TF-A without UEFI" ;;
		:*) IMAGE_TYPE=$IMAGE_HOLDS ;;
		"$IMAGE_HOLDS:$IMAGE_HOLDS") ;;
		*) fail "the image is for the $(area_name "$IMAGE_HOLDS"), not the $(area_name "$IMAGE_TYPE")" ;;
	esac
}

do_probe () {
	# Check the PNOR partition is available
	if ! grep "pnor" /proc/mtd > /dev/null; then
		# Check the ASpeed SMC driver bound before
		HOST_SPI=/sys/bus/platform/drivers/spi-aspeed-smc/1e630000.spi
		if [ -d "$HOST_SPI" ]; then
			echo "Unbinding the ASpeed SMC driver"
			echo 1e630000.spi > /sys/bus/platform/drivers/spi-aspeed-smc/unbind
			sleep 2
		fi

		# If the PNOR partition is not available, then bind again driver
		echo "Binding the ASpeed SMC driver"
		echo 1e630000.spi > /sys/bus/platform/drivers/spi-aspeed-smc/bind
		sleep 2
	fi

	if ! grep "pnor" /proc/mtd > /dev/null; then
		fail "the BMC could not find the host's SPI-NOR flash"
	fi
}

switch_spi_bus () {
	if [ "$1" = "bmc" ]; then
		# Switch the host SPI bus to BMC"
		echo "Switching the host SPI bus to BMC"
		if ! gpioset $(gpiofind spi0-program-sel)=0; then
			fail "the host's SPI-NOR flash could not be connected to the BMC"
		fi
		SPI_TO_BMC=1
	else
		# Switch the host SPI bus to HOST."
		echo "Switching the host SPI bus to Host"
		if ! gpioset $(gpiofind spi0-program-sel)=1; then
			fail "the host's SPI-NOR flash could not be given back to the host"
		fi
		SPI_TO_BMC=0
	fi
}

do_flash() {
	case "$IMAGE_TYPE" in
		full)
			MTD=mtd:pnor
			;;
		code)
			MTD=mtd:pnor-code
			;;
		tfa)
			MTD=mtd:pnor-tfa
			;;
		uefi)
			MTD=mtd:pnor-uefi
			;;
	esac

	update_stage writing 25 "Writing the image to ${MTD}"
	# flashcp -p rewrites only the erase blocks that differ, and checks
	# each one after writing. Show its progress in tens of percent, as
	# 25-85% of the whole update.
	rm -f "$FLASH_MSG"
	flashcp.mtd-utils -p -v "$IMAGE" "${MTD}" 2>&1 | tr '\r' '\n' |
	{
		last=-1
		while IFS= read -r line; do
			case "$line" in
				"Processing blocks:"*)
					pct=${line##*(}
					pct=${pct%%%*}
					if [ $((pct / 10)) -ne "$last" ]; then
						last=$((pct / 10))
						echo "Written: ${pct}%"
						update_progress $((25 + pct * 60 / 100))
					fi
					;;
				"") ;;
				*)
					echo "$line"
					echo "$line" > "$FLASH_MSG"
					;;
			esac
		done
	}
}

do_verify() {
	local dev size blocks rest
	update_stage verifying 85 "Verifying the flash contents"
	dev=$(grep "\"${MTD#mtd:}\"" /proc/mtd | cut -d: -f1)
	[ -n "$dev" ] || fail "${MTD} is missing"
	# BusyBox head has no -c, and its dd no iflag=count_bytes
	size=$(stat -c %s "$IMAGE")
	blocks=$((size / 4096))
	rest=$((size % 4096))
	if ! {
		dd if="/dev/$dev" bs=4096 count="$blocks" 2> /dev/null
		if [ "$rest" -gt 0 ]; then
			dd if="/dev/$dev" bs=1 skip=$((blocks * 4096)) count="$rest" 2> /dev/null
		fi
	} | cmp -s - "$IMAGE"; then
		fail "the flash contents do not match the image after writing"
	fi
	echo "The flash contents match the image."
	update_progress 95
}

on_exit() {
	local rc=$?
	if [ "$rc" -ne 0 ] && [ -z "$UPDATE_FAILURE" ] && [ -s "$FLASH_MSG" ]; then
		UPDATE_FAILURE="writing failed: $(cat "$FLASH_MSG")"
	fi
	rm -f "$FLASH_MSG"
	# Never leave the host without its firmware
	if [ "$SPI_TO_BMC" = 1 ]; then
		gpioset $(gpiofind spi0-program-sel)=1 || true
		SPI_TO_BMC=0
	fi
	update_finish "$rc"
	if [ "$rc" -ne 0 ] && [ "${chassisstate:-}" = On ]; then
		echo "The host was left powered off."
	fi
}

usage () {
	echo "Utility to flash the host (arm64/AArch64/ARMv8-A CPU) firmware on Ampere systems."
	echo "Usage:"
	echo "  $(basename "$0") [options] <Host firmware file>"
	echo
	echo "Without -f, -c, -t or -u, the contents of the file decide which area is"
	echo "written. With one of them, the file is refused if it is for another area."
	echo
	echo "Options:"
	echo "  -f, --full                       Flash the entire SPI-NOR chip"
	echo "  -c, --code                       Flash the TF-A (ATF) and UEFI areas"
	echo "  -t, --tfa                        Flash the TF-A (ATF) area"
	echo "  -u, --uefi                       Flash the UEFI area"
	echo "  -F, --force                      Do not check that the file is for the area"
	echo "  -B, --bmc                        Switch the Host SPI bus to the BMC and exit"
	echo "  -H, --host                       Switch the Host SPI bus to the Host and exit"
	echo "  -h, --help                       This help message"
	echo ""
	echo "Note: TF-A (Trusted Firmware for ARMv8-A) is the same as ATF (ARM Trusted Firmware)."
	exit 1
}

# Script starts running here

IMAGE_TYPE=""
FORCE=0

OPTIONS=$(getopt -o fctuFBHh --long full,code,tfa,uefi,force,bmc,host,help -- "$@")
eval set -- "$OPTIONS"

while true; do
	case "$1" in
		-f|--full)
			IMAGE_TYPE=full; shift;;
		-c|--code)
			IMAGE_TYPE=code; shift;;
		-t|--tfa)
			IMAGE_TYPE=tfa; shift;;
		-u|--uefi)
			IMAGE_TYPE=uefi; shift;;
		-F|--force)
			FORCE=1; shift;;
		-B|--bmc)
			switch_spi_bus bmc;
			do_probe;
			exit;;
		-H|--host)
			switch_spi_bus host;
			exit;;
		-h|--help)
			usage;;
		--) shift; break;;
		*) echo "Internal error ($1)!"; exit 1;;
	esac
done

if [ "$#" -eq 1 ] && [ -n "$1" ]; then
	IMAGE="$1"
else
	usage
fi

eval set -- ""

if [ "$FORCE" = 1 ] && [ -z "$IMAGE_TYPE" ]; then
	echo "--force needs the area to write"
	usage
fi

update_init "$IMAGE" "host firmware"
trap on_exit EXIT

[ -f "${IMAGE}" ] || fail "the image file ${IMAGE} does not exist"
[ -s "${IMAGE}" ] || fail "the image file is empty"

choose_area
UPDATE_DEVICE=$(area_name "$IMAGE_TYPE")
echo "The image is for the $UPDATE_DEVICE"

update_stage preparing 21 "Shutting the host down"
host_power_off

update_stage preparing 23 "Connecting the host's SPI-NOR flash to the BMC"
switch_spi_bus bmc

do_probe

# Flash the firmware
do_flash
do_verify

switch_spi_bus host
update_done
host_power_restore
