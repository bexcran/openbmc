FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"
SRC_URI:append = " file://config.json \
                   file://log-rate.conf \
                   file://0001-Watch-for-missing-sensors-with-a-JSON-configuration.patch \
                           "

# Empty DIMM slots and drive bays have no sensor: without this, one missing
# sensor stops swampd from controlling the fans at all.
PACKAGECONFIG:append = " handle-missing-object-paths"
# Run the fans at the failsafe speed whenever swampd is not in control.
PACKAGECONFIG:append = " offline-failsafe"

FILES:${PN}:append = " ${datadir}/swampd/config.json \
                       ${systemd_system_unitdir}/phosphor-pid-control.service.d/log-rate.conf \
                     "

do_install:append() {
    install -d ${D}${datadir}/swampd
    install -m 0644 -D ${UNPACKDIR}/config.json ${D}${datadir}/swampd/config.json
    install -m 0644 -D ${UNPACKDIR}/log-rate.conf \
        ${D}${systemd_system_unitdir}/phosphor-pid-control.service.d/log-rate.conf
}
