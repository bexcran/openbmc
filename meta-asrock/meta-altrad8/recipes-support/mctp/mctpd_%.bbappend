FILESEXTRAPATHS:prepend := "${THISDIR}/${BPN}:"

SRC_URI += "\
    file://mctp-local@.service \
    file://0001-mctpd-Only-report-requests-that-time-out-when-verbos.patch \
"

# The SMBus channels of the PCIe slots
MCTP_INTERFACES = "mctpi2c51 mctpi2c52 mctpi2c53 mctpi2c54"

SYSTEMD_SERVICE:${PN} += "${@' '.join('mctp-local@%s.service' % i for i in d.getVar('MCTP_INTERFACES').split())}"
FILES:${PN} += "${systemd_system_unitdir}/mctp-local@.service"
RDEPENDS:${PN} += "mctp"

do_install:append() {
    install -m 0644 ${UNPACKDIR}/mctp-local@.service ${D}${systemd_system_unitdir}/
}
