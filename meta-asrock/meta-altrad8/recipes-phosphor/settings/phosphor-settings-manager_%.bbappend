FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

# The BMC treats a failed power on as a host crash, and recovers by shutting the
# host down and starting it again. That also hits a host that someone has started
# by hand in the meantime.
SRC_URI:append = " file://altrad8-disable-auto-reboot.override.yml"
