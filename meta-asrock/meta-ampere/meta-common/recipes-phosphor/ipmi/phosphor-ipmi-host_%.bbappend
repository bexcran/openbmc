FILESEXTRAPATHS:append := "${THISDIR}/${PN}:"

RRECOMMENDS:${PN} += "ipmitool"
RDEPENDS:${PN} += "bash"

SRC_URI += "\
            file://ampere-phosphor-softpoweroff \
            file://ampere.xyz.openbmc_project.Ipmi.Internal.SoftPowerOff.service \
           "

AMPERE_SOFTPOWEROFF_TMPL = "ampere.xyz.openbmc_project.Ipmi.Internal.SoftPowerOff.service"

do_install:append(){
    install -d ${D}${includedir}/phosphor-ipmi-host
    install -m 0644 -D ${S}/selutility.hpp ${D}${includedir}/phosphor-ipmi-host
    install -m 0755 ${UNPACKDIR}/ampere-phosphor-softpoweroff ${D}/${bindir}/phosphor-softpoweroff
    install -m 0644 ${UNPACKDIR}/${AMPERE_SOFTPOWEROFF_TMPL} ${D}${systemd_unitdir}/system/xyz.openbmc_project.Ipmi.Internal.SoftPowerOff.service
}

# Get Device ID: read the firmware revision from the date-based version
# (see os-release.bbappend), e.g. 20261226-2104-1. The year is the major
# revision (2026 is reported as 26) and the month the minor revision. The day,
# hour, minute and build of the day go in the auxiliary bytes, which read the
# same in hex: 0x26 0x21 0x04 0x01.
EXTRA_OEMESON:append = " \
    -Dfw-ver-regex="^(\\\\d{4})(\\\\d{2})(\\\\d{2})-(\\\\d{2})(\\\\d{2})-(\\\\d{1,2})" \
    -Dmatches-map=1,2,3,4,5,6 \
    "
