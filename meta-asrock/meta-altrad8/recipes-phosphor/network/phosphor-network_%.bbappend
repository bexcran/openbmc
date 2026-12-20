FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

SRC_URI:append = " file://config.json "
FILES:${PN} += "${datadir}/network/*.json"

do_install:append() {
    install -d ${D}${datadir}/network/
    install -m 0644 ${UNPACKDIR}/config.json ${D}${datadir}/network/
}

# Drop-in for the file phosphor-networkd writes for eth0; it survives a reset
SRC_URI:append = " file://eth0-route-metric.conf "
FILES:${PN} += "${systemd_unitdir}/network/00-bmc-eth0.network.d"

do_install:append() {
    install -D -m 0644 ${UNPACKDIR}/eth0-route-metric.conf \
        ${D}${systemd_unitdir}/network/00-bmc-eth0.network.d/route-metric.conf
}
