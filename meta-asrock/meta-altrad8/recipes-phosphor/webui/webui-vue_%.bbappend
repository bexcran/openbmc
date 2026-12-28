FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

SRC_URI += " \
    file://0001-POST-codes-Describe-Ampere-Altra-codes.patch \
    file://0002-sensors-Show-a-degree-sign.patch \
    file://0003-firmware-Show-the-progress-of-an-update.patch \
    file://0004-firmware-Remove-the-backup-image.patch \
    file://0005-firmware-Say-why-an-update-failed-and-how-far-it-got.patch \
    file://0006-inventory-Show-the-fan-speed-with-the-right-unit.patch \
    file://0007-inventory-Add-a-drives-table.patch \
    file://0008-inventory-Add-a-PCIe-slots-table.patch \
    file://0009-firmware-Show-the-version-of-each-part-of-the-host-f.patch \
    "
