#!/bin/bash
# Targeted update of the existing sanitized image; no live phone access.
set -euo pipefail
root=/var/tmp/op6-offline/rootfs
bundle=/mnt/d/AilongProject/oneplue6/OnePlus6-Offline-Ubuntu
deb=/mnt/d/AilongProject/oneplue6/evidence/offline-build-tests-20261120/python3-serial_3.5-2build1_all.deb
test -f "$deb"
printf '%s  %s\n' 81def9a464776c50d88a270c709adb7b136195a62fcca4b962d3355c92c5097f "$deb" | sha256sum -c -
! mountpoint -q "$root"
mount -o loop /var/tmp/op6-offline/rootfs.raw "$root"
cleanup() {
  for path in dev/pts dev proc sys; do umount "$root/$path" || true; done
  sync
  umount "$root"
}
trap cleanup EXIT
mount --bind /dev "$root/dev"
mount -t devpts devpts "$root/dev/pts"
mount -t proc proc "$root/proc"
mount --bind /sys "$root/sys"
tr -d '\r' < "$bundle/scripts/linux/99-oneplus6-internal-storage.rules" > "$root/etc/udev/rules.d/99-oneplus6-internal-storage.rules"
chmod 644 "$root/etc/udev/rules.d/99-oneplus6-internal-storage.rules"
cp "$deb" "$root/tmp/op6-python3-serial.deb"
chroot "$root" dpkg -i /tmp/op6-python3-serial.deb
rm "$root/tmp/op6-python3-serial.deb"
chroot "$root" usermod -aG dialout orbital
tr -d '\r' < "$bundle/build/validate-image.py" > "$root/tmp/validate-image.py"
chroot "$root" python3 /tmp/validate-image.py > "$bundle/build/image-checks.txt"
rm "$root/tmp/validate-image.py"
chroot "$root" dpkg-query -W '-f=${Package}\t${Version}\t${Architecture}\n' > "$bundle/build/packages.tsv"
echo 'Targeted update and ARM64 validation passed.'
