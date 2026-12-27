FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

SRC_URI += " \
    file://50-altrad8-watchdog.conf \
    file://50-altrad8-journal.conf \
    "

FILES:${PN} += " \
    ${systemd_unitdir}/system.conf.d/50-altrad8-watchdog.conf \
    ${systemd_unitdir}/journald.conf.d/50-altrad8-journal.conf \
    "

do_install:append() {
    install -D -m 0644 ${UNPACKDIR}/50-altrad8-watchdog.conf \
        ${D}${systemd_unitdir}/system.conf.d/50-altrad8-watchdog.conf
    install -D -m 0644 ${UNPACKDIR}/50-altrad8-journal.conf \
        ${D}${systemd_unitdir}/journald.conf.d/50-altrad8-journal.conf
}
