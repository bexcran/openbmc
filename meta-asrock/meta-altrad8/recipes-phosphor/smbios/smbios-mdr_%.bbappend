FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

SRC_URI += " \
    file://0001-Accept-SMBIOS-3.9-tables.patch \
    file://0002-dimm-Do-not-report-an-empty-slot-as-failed.patch \
    file://memoryLocationTable.json \
    "

# The board silkscreen says "DIMM A1", without a bank
PACKAGECONFIG:append = " dimm-only-locator"

do_install:append() {
    install -d ${D}${datadir}/smbios-mdr
    install -m 0644 ${UNPACKDIR}/memoryLocationTable.json ${D}${datadir}/smbios-mdr/
}

FILES:${PN} += "${datadir}/smbios-mdr/memoryLocationTable.json"
