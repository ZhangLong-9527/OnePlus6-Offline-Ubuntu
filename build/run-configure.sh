#!/bin/bash
set -euo pipefail
root=/var/tmp/op6-offline/rootfs
bundle=/mnt/d/AilongProject/oneplue6/OnePlus6-Offline-Ubuntu
mount -o loop /var/tmp/op6-offline/rootfs.raw "$root"
cleanup() { for path in dev/pts dev proc sys; do umount "$root/$path" || true; done; sync; umount "$root"; }
trap cleanup EXIT
mount --bind /dev "$root/dev"
mount -t devpts devpts "$root/dev/pts"
mount -t proc proc "$root/proc"
mount --bind /sys "$root/sys"
mkdir -p "$root/tmp/op6-fixes"
cp -r "$bundle/scripts/linux/"* "$root/tmp/op6-fixes/"
find "$root/tmp/op6-fixes" -type f ! -name '*.ko' -exec sed -i 's/\r$//' {} +
tr -d '\r' < "$bundle/build/configure-image.sh" > "$root/tmp/configure-image.sh"
chroot "$root" /bin/bash /tmp/configure-image.sh
tr -d '\r' < "$bundle/build/validate-image.py" > "$root/tmp/validate-image.py"
chroot "$root" /usr/bin/python3 /tmp/validate-image.py > "$bundle/build/image-checks.txt"
rm -f "$root/tmp/validate-image.py"
tr -d '\r' < "$bundle/build/validate-extra-apps.py" > "$root/tmp/validate-extra-apps.py"
chroot "$root" /usr/bin/python3 /tmp/validate-extra-apps.py > "$bundle/build/extra-app-checks.txt"
rm -f "$root/tmp/validate-extra-apps.py"
rm -rf "$root/tmp/op6-fixes" "$root/tmp/configure-image.sh"
rm -f "$root/etc/resolv.conf"
ln -s ../run/systemd/resolve/stub-resolv.conf "$root/etc/resolv.conf"
