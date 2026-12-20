FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

inherit obmc-phosphor-systemd systemd

SRC_URI += " \
            file://block-list.json \
            file://0001-configurations-altrad8-Lower-DIMM-temperature-limits.patch \
            file://0002-configurations-altrad8-Add-the-SoC-supply-currents.patch \
           "
