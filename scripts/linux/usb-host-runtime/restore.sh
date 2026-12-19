#!/bin/sh
set -eu
driver=/sys/bus/platform/drivers/dwc3
device=a600000.usb
if grep -q '^oneplus6_usb_host ' /proc/modules; then
    if test -L "$driver/$device"; then
        printf '%s' "$device" > "$driver/unbind"
    fi
    rmmod oneplus6_usb_host
fi
if ! test -L "$driver/$device"; then
    printf '%s' "$device" > "$driver/bind"
fi
systemctl start orbital-usb-gadget.service
systemctl start orbital-usb-network.service
cat /sys/kernel/debug/usb/a600000.usb/mode
