FILESEXTRAPATHS:append := "${THISDIR}/${PN}:"

SRC_URI += "file://gpio_defs.json"

do_install:append() {
        install -d ${D}${sysconfdir}/default/obmc/gpio/
        install -m 0644 ${UNPACKDIR}/gpio_defs.json ${D}/${sysconfdir}/default/obmc/gpio/
}

FILES:${PN}-signals:append = " ${sysconfdir}/default/obmc/gpio/gpio_defs.json"


# The front panel reset button resets the host at once, like the hardware
# reset it replaces, instead of asking the OS to reboot.
EXTRA_OEMESON:append = " -Dreset-button-do-warm-reboot=enabled"
