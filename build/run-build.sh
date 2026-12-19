#!/bin/bash
set -euo pipefail
work=/var/tmp/op6-offline
root=$work/rootfs
bundle=/mnt/d/AilongProject/oneplue6/OnePlus6-Offline-Ubuntu
mkdir -p "$root"
mountpoint -q "$root" || mount -o loop "$work/rootfs.raw" "$root"
cleanup() {
  for path in dev/pts dev proc sys; do
    mountpoint -q "$root/$path" && umount "$root/$path" || true
  done
  sync
  umount "$root"
}
trap cleanup EXIT
mount --bind /dev "$root/dev"
mount -t devpts devpts "$root/dev/pts"
mount -t proc proc "$root/proc"
mount --bind /sys "$root/sys"
cp -L /etc/resolv.conf "$root/etc/resolv.conf"
printf '#!/bin/sh\nexit 101\n' > "$root/usr/sbin/policy-rc.d"
chmod 755 "$root/usr/sbin/policy-rc.d"
tr -d '\r' < "$bundle/build/install-packages.sh" > "$root/tmp/install-packages.sh"
chroot "$root" /bin/bash /tmp/install-packages.sh
cp "$root/var/log/op6-offline-packages.tsv" "$bundle/build/packages.tsv"
cp "$root/var/log/op6-offline-plan.txt" "$bundle/build/apt-plan.txt"
