FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

SRC_URI += " \
    file://0001-fan-Report-the-RPM-of-a-fan-next-to-its-percentage.patch \
    file://0002-pcie_slots-Turn-the-PCIeSlots-resource-back-on.patch \
    file://0003-update_service-Report-the-name-of-a-firmware-compone.patch \
    "
