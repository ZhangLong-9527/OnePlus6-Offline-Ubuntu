#!/bin/bash
# Build-time only: the delivered phone image must not need apt downloads.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l
test "$(dpkg --print-architecture)" = arm64
packages=(ubuntu-desktop-minimal gnome-terminal mesa-utils libinput-tools alsa-utils
  ibus gnome-keyring libpam-gnome-keyring gnome-text-editor gnome-calculator
  gnome-system-monitor fonts-noto-cjk fake-hwclock bluez picocom python3-serial python3-dbus python3-gi vim)
apt-get -o Acquire::Retries=2 -o Acquire::https::Timeout=30 update
apt-get -s --no-install-recommends install "${packages[@]}" > /var/log/op6-offline-plan.txt
if grep -Eq '^Remv |^Inst (linux-image-|linux-headers-|linux-generic|linux-modules-|grub)' /var/log/op6-offline-plan.txt; then
  echo 'Unexpected boot-stack change or removal' >&2; exit 1
fi
apt-get -y --no-install-recommends -o Dpkg::Options::=--force-confold install "${packages[@]}"
dpkg --audit
dpkg-query -W -f='${Package}\t${Version}\t${Architecture}\n' > /var/log/op6-offline-packages.tsv
