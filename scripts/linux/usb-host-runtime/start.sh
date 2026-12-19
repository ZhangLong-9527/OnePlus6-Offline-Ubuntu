#!/bin/sh
set -eu
test "$(uname -r)" = '7.1.0-rc1-sdm845'
test "$(tr -d '\000' </sys/firmware/devicetree/base/soc@0/usb@a6f8800/usb@a600000/dr_mode)" = peripheral
driver=/sys/bus/platform/drivers/dwc3
device=a600000.usb
work=/home/orbital/ch343-work/usb-host-runtime
systemd-run --unit=oneplus6-usb-host-restore --on-active=120s /bin/sh "$work/restore.sh"
trap '/bin/sh "$work/restore.sh"' EXIT
systemctl stop orbital-usb-network.service
systemctl stop orbital-usb-gadget.service
printf '%s' "$device" > "$driver/unbind"
insmod "$work/oneplus6_usb_host.ko"
printf '%s' "$device" > "$driver/bind"
cat /sys/kernel/debug/usb/a600000.usb/mode
lsusb
trap - EXIT
