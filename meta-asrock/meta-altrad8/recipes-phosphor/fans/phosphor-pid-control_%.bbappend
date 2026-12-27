FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"
SRC_URI:append = " file://log-rate.conf"

# The fan control settings come from entity-manager (altrad8.json).

# Empty DIMM slots and drive bays have no sensor: without this, one missing
# sensor stops swampd from controlling the fans at all.
PACKAGECONFIG:append = " handle-missing-object-paths"
# Run the fans at the failsafe speed whenever swampd is not in control.
PACKAGECONFIG:append = " offline-failsafe"

FILES:${PN}:append = " ${systemd_system_unitdir}/phosphor-pid-control.service.d/log-rate.conf"

do_install:append() {
    install -m 0644 -D ${UNPACKDIR}/log-rate.conf \
        ${D}${systemd_system_unitdir}/phosphor-pid-control.service.d/log-rate.conf
}
