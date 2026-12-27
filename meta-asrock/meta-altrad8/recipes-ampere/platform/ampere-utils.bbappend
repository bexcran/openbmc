FILESEXTRAPATHS:append := "${THISDIR}/${PN}:"

inherit systemd

SRC_URI:append = " \
                  file://ampere_power_util.sh \
                  file://ampere_firmware_upgrade.sh \
                  file://ampere_flash_bios.sh \
                  file://ampere_update_status.sh \
                  file://ampere_driver_binder.sh \
                  file://ampere_power_monitor.sh \
                  file://ampere-power-monitor.service \
                 "

SYSTEMD_SERVICE:${PN} += "ampere-power-monitor.service"

S = "${UNPACKDIR}"

do_install:append() {
    install -d ${D}/usr/sbin
    install -m 0755 ${UNPACKDIR}/ampere_power_util.sh ${D}/${sbindir}/
    install -m 0755 ${UNPACKDIR}/ampere_firmware_upgrade.sh ${D}/${sbindir}/
    install -m 0755 ${UNPACKDIR}/ampere_flash_bios.sh ${D}/${sbindir}/
    install -m 0755 ${UNPACKDIR}/ampere_driver_binder.sh ${D}/${sbindir}/
    install -m 0755 ${UNPACKDIR}/ampere_power_monitor.sh ${D}/${sbindir}/
    install -D -m 0644 ${UNPACKDIR}/ampere_update_status.sh ${D}${datadir}/ampere-utils/ampere_update_status.sh

    install -d ${D}${systemd_system_unitdir}
    install -m 0644 ${UNPACKDIR}/ampere-power-monitor.service ${D}${systemd_system_unitdir}/
}
