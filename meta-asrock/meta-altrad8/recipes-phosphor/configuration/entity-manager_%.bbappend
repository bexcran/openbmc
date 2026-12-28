FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

inherit obmc-phosphor-systemd systemd

SRC_URI += " \
            file://block-list.json \
            file://0001-configurations-altrad8-Lower-DIMM-temperature-limits.patch \
            file://0002-configurations-altrad8-Add-the-SoC-supply-currents.patch \
            file://0003-configurations-altrad8-Drop-the-second-fan-speed-sensors.patch \
            file://0004-configurations-altrad8-Rename-sensors-and-move-in-fan-control.patch \
            file://0005-configurations-altrad8-Add-temperature-sensors-for-S.patch \
            file://0006-fru-device-Detect-16-bit-EEPROMs-that-reset-the-word.patch \
            file://0007-configurations-nvidia-Add-the-ConnectX-7-NDR-1P-PCIe.patch \
            file://0008-schemas-Add-Inventory.Item.Drive-and-named-Storage-o.patch \
            file://0009-configurations-samsung-Add-the-PM9A3-960-GB-drive.patch \
            file://0010-configurations-altrad8-Add-a-storage-subsystem.patch \
            file://0011-fru-device-Find-devices-that-are-powered-with-the-ho.patch \
           "
