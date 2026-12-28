FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

SRC_URI += " \
    file://0001-Accept-SMBIOS-3.9-tables.patch \
    file://0002-dimm-Do-not-report-an-empty-slot-as-failed.patch \
    file://memoryLocationTable.json \
    "

# The board silkscreen says "DIMM A1", without a bank
PACKAGECONFIG:append = " dimm-only-locator"
# List each firmware component the host describes in an SMBIOS type 45 record
# (such as UEFI, TF-A and SCP) in the firmware inventory, named after the
# component rather than its firmware ID.
PACKAGECONFIG:append = " firmware-inventory-dbus expose-firmware-component-name"
# Report a PCIe slot as present only when the host says that it is in use.
# Without this every slot looks occupied.
PACKAGECONFIG:append = " slot-drive-presence"

do_install:append() {
    install -d ${D}${datadir}/smbios-mdr
    install -m 0644 ${UNPACKDIR}/memoryLocationTable.json ${D}${datadir}/smbios-mdr/
}

FILES:${PN} += "${datadir}/smbios-mdr/memoryLocationTable.json"
