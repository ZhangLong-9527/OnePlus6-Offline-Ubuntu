#!/bin/bash
# Build-time only. Installs the indexed local DEBs and dependencies into rootfs.
set -euo pipefail
work=/var/tmp/op6-offline
root=$work/rootfs
bundle=/mnt/d/AilongProject/oneplue6/OnePlus6-Offline-Ubuntu
test -f "$bundle/appinstall/packages.json"
! mountpoint -q "$root"
test "$(stat -c %s "$work/rootfs.raw")" -le 8589934592
if ! test -f "$work/rootfs-before-apps.raw"; then
  cp --sparse=always --reflink=auto "$work/rootfs.raw" "$work/rootfs-before-apps.raw"
fi
# Leave room for the ~2.4 GiB installed applications, dependencies and first boot.
truncate -s 8G "$work/rootfs.raw"
e2fsck -fp "$work/rootfs.raw" || { code=$?; test "$code" = 1; }
resize2fs "$work/rootfs.raw"
mount -o loop "$work/rootfs.raw" "$root"
cleanup() {
  rm -f "$root/usr/sbin/policy-rc.d" "$root/etc/resolv.conf"
  ln -s ../run/systemd/resolve/stub-resolv.conf "$root/etc/resolv.conf"
  for path in tmp/op6-appinstall dev/pts dev proc sys; do
    mountpoint -q "$root/$path" && umount "$root/$path" || true
  done
  sync
  umount "$root"
}
trap cleanup EXIT
mount --bind /dev "$root/dev"
mount -t devpts devpts "$root/dev/pts"
mount -t proc proc "$root/proc"
mount -t sysfs -o ro sysfs "$root/sys"
mkdir -p "$root/tmp/op6-appinstall"
mount --bind "$bundle/appinstall" "$root/tmp/op6-appinstall"
mount -o remount,bind,ro "$root/tmp/op6-appinstall"
rm -f "$root/etc/resolv.conf"
cp -L /etc/resolv.conf "$root/etc/resolv.conf"
printf '#!/bin/sh\nexit 101\n' > "$root/usr/sbin/policy-rc.d"
chmod 755 "$root/usr/sbin/policy-rc.d"
tr -d '\r' < "$bundle/build/install-extra-apps.py" > "$root/tmp/install-extra-apps.py"
if test "${OP6_SKIP_APT_UPDATE:-0}" != 1; then
  chroot "$root" apt-get -o Acquire::Retries=2 -o Acquire::https::Timeout=30 update
fi
chroot "$root" python3 /tmp/install-extra-apps.py
cp "$root/tmp/op6-extra-app-plan.txt" "$bundle/build/extra-app-plan.txt"
rm -f "$root/tmp/install-extra-apps.py" "$root/tmp/op6-extra-app-plan.txt"
chroot "$root" apt-get clean
chroot "$root" dpkg-query -W '-f=${Package}\t${Version}\t${Architecture}\n' > "$bundle/build/packages.tsv"
echo 'Extra applications installed; run image configuration and validation next.'
