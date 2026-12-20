FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

SRC_URI += " \
            file://altrad8.cfg \
            file://0001-i2c-aspeed-Acknowledge-Tx-done-irq-late.patch \
            file://0002-hwmon-smpro-Do-not-report-absent-sensors.patch \
            file://0003-usb-gadget-u_ether-Clear-is_suspend-on-connect.patch \
            "


