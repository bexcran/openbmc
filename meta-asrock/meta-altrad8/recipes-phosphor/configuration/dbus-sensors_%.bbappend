FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

SRC_URI += "file://0001-PSUSensor-Match-the-smpro-hwmon-driver-name.patch"

PACKAGECONFIG:remove = " exitairsensor mcutempsensor"
