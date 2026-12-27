FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"
SRC_URI += "file://0001-bmc-Say-why-an-update-image-was-refused.patch"

PACKAGECONFIG:remove = " static-dual-image"
