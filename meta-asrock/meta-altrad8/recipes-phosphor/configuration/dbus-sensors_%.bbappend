FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

SRC_URI += " \
    file://0001-PSUSensor-Match-the-smpro-hwmon-driver-name.patch \
    file://0002-PSUSensor-Do-not-log-an-error-when-the-poll-timer-is.patch \
    file://0003-PSUSensor-Log-unsupported-hwmon-drivers-at-debug-lev.patch \
    file://0004-FanSensor-Log-tach-inputs-with-no-configuration-at-d.patch \
    file://0005-FanSensor-Skip-PWM-drivers-that-have-no-enable-attri.patch \
    file://0006-HwmonTempSensor-Skip-hwmon-devices-that-are-not-on-I.patch \
    file://0007-NVMeSensor-Include-the-error-number-in-the-block-rea.patch \
    file://0008-ADCSensor-Honor-PresenceGpio.patch \
    "

PACKAGECONFIG:remove = " exitairsensor mcutempsensor"
