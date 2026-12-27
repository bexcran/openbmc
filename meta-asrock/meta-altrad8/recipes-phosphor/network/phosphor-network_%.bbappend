FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

# Drop-in for the file phosphor-networkd writes for eth0; it survives a reset
SRC_URI:append = " file://eth0-route-metric.conf "
FILES:${PN} += "${systemd_unitdir}/network/00-bmc-eth0.network.d"

do_install:append() {
    install -D -m 0644 ${UNPACKDIR}/eth0-route-metric.conf \
        ${D}${systemd_unitdir}/network/00-bmc-eth0.network.d/route-metric.conf
}
