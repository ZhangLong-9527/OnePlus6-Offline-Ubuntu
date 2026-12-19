#!/bin/bash
# Run inside the ARM64 image, with the bundle's scripts at /tmp/op6-fixes.
set -euo pipefail
test "$(dpkg --print-architecture)" = arm64
src=/tmp/op6-fixes
install -m 755 "$src/orbital-usb-gadget" /usr/local/sbin/orbital-usb-gadget
install -m 755 "$src/prepare-bluetooth-address.py" /usr/local/sbin/prepare-bluetooth-address.py
install -m 644 "$src/oneplus6-bluetooth-address.service" /etc/systemd/system/
install -m 644 "$src/oneplus6-clock-restore.service" /etc/systemd/system/
install -m 644 "$src/90-oneplus6-rtc.rules" /etc/udev/rules.d/
install -m 644 "$src/99-oneplus6-internal-storage.rules" /etc/udev/rules.d/
usermod -aG dialout orbital
module_dir=/usr/local/lib/oneplus6-usb-host/7.1.0-rc1-sdm845
install -d "$module_dir"
install -m 644 "$src/usb-host-runtime/oneplus6_usb_host.ko" "$module_dir/"
install -m 755 "$src/usb-host-runtime/oneplus6-usb-mode" /usr/local/sbin/
install -m 644 "$src/usb-host-runtime/oneplus6-usb-host.service" /etc/systemd/system/
# Keep the recovery USB network available on first boot. Host mode is opt-in.
systemctl disable oneplus6-usb-host.service

mkdir -p /etc/dconf/profile /etc/dconf/db/gdm.d /etc/dconf/db/local.d
printf 'user-db:user\nsystem-db:local\n' > /etc/dconf/profile/user
printf 'user-db:user\nsystem-db:gdm\nfile-db:/usr/share/gdm/greeter-dconf-defaults\n' > /etc/dconf/profile/gdm
cat > /etc/dconf/db/local.d/10-oneplus6 <<'SETTINGS'
[org/gnome/desktop/a11y/applications]
screen-keyboard-enabled=true
[org/gnome/desktop/interface]
scaling-factor=uint32 2
clock-format='24h'
[org/gnome/settings-daemon/plugins/power]
sleep-inactive-ac-type='nothing'
sleep-inactive-battery-type='nothing'
power-button-action='interactive'
SETTINGS
cp /etc/dconf/db/local.d/10-oneplus6 /etc/dconf/db/gdm.d/10-oneplus6
dconf update
install -d -o root -g root -m 1777 /tmp/.X11-unix
printf 'd /tmp/.X11-unix 1777 root root -\n' > /etc/tmpfiles.d/oneplus6-x11.conf
cat > /usr/local/sbin/oneplus6-enable-touch <<'TOUCH'
#!/bin/sh
set -eu
for input in /sys/class/input/input*; do
  [ -f "$input/name" ] || continue
  [ "$(cat "$input/name")" = 'Synaptics S3706B' ] || continue
  [ ! -w "$input/inhibited" ] || printf '0' > "$input/inhibited"
done
TOUCH
chmod 755 /usr/local/sbin/oneplus6-enable-touch
mkdir -p /etc/systemd/system/gdm.service.d
printf '[Service]\nExecStartPre=/usr/local/sbin/oneplus6-enable-touch\n' > /etc/systemd/system/gdm.service.d/10-oneplus6-touch.conf
systemctl disable orbital.service
ln -sfn /usr/lib/systemd/system/gdm.service /etc/systemd/system/display-manager.service
systemctl set-default graphical.target
systemctl enable oneplus6-bluetooth-address.service bluetooth.service chrony.service \
  oneplus6-clock-restore.service orbital-usb-gadget.service orbital-usb-network.service \
  orbital-resize-rootfs.service ssh-host-keys.service ssh.service
mkdir -p /etc/bluetooth/main.conf.d
python3 - <<'PY'
from pathlib import Path
p=Path('/etc/bluetooth/main.conf')
s=p.read_text()
s=s.replace('#AutoEnable=true','AutoEnable=true')
p.write_text(s)
PY
/usr/sbin/fake-hwclock save

# Only paths inside the disposable image are sanitized.
rm -f /etc/ssh/ssh_host_* /var/lib/dbus/machine-id
truncate -s 0 /etc/machine-id
rm -rf /var/lib/oneplus6-bluetooth /var/lib/bluetooth/*
rm -f /etc/NetworkManager/system-connections/* /root/.bash_history /home/orbital/.bash_history
rm -rf /root/.ssh /home/orbital/.ssh
find /var/log -type f -exec truncate -s 0 {} +
rm -f /var/lib/systemd/random-seed /usr/sbin/policy-rc.d /tmp/install-packages.sh
apt-get clean
dpkg --audit
test -x /usr/bin/gnome-shell
test -e /lib/firmware/qca/crbtfw21.tlv
test -e /lib/firmware/qca/OnePlus/enchilada/crnv21.bin
echo 'Image configuration complete; no phone was flashed.'
