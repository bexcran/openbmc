FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

SRC_URI += " \
            file://altrad8.cfg \
            file://0001-i2c-aspeed-Acknowledge-Tx-done-irq-late.patch \
            file://0002-hwmon-smpro-Do-not-report-absent-sensors.patch \
            file://0003-usb-gadget-u_ether-Clear-is_suspend-on-connect.patch \
            file://0004-mctp-i2c-Keep-muxes-connected-while-waiting-for-a-re.patch \
            file://0005-ARM-dts-aspeed-altrad8-Enable-MCTP-on-the-PCIe-slots.patch \
            file://0006-mctp-i2c-Do-not-warn-when-no-endpoint-acknowledges-i.patch \
            file://0007-ARM-dts-aspeed-altrad8-Add-a-partition-for-TF-A-and-.patch \
            "


