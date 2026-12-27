FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

SRC_URI += "file://0001-requester-Try-again-to-find-the-MCTP-endpoint-s-conf.patch"

# The host does not speak PLDM: pldmd is only here to read the sensors of PCIe
# cards. Do not hook the soft power off service into the host shutdown and
# reboot targets, as the recipe does even when the service is not installed.
PACKAGECONFIG:remove = "softoff"

pkg_postinst:${PN} () {
    :
}
pkg_prerm:${PN} () {
    :
}
