"""Read-only image checks executed in the ARM64 chroot before packaging."""
import ctypes
from pathlib import Path
import subprocess

root = Path('/')
def check(condition, message):
    if not condition:
        raise SystemExit('FAIL: ' + message)
    print('PASS: ' + message, flush=True)

check(subprocess.check_output(['dpkg', '--print-architecture'], text=True).strip() == 'arm64', 'ARM64 rootfs')
check(not subprocess.check_output(['dpkg', '--audit'], text=True).strip(), 'dpkg audit clean')
for executable in ['gnome-shell', 'gnome-terminal', 'bluetoothctl', 'btmgmt', 'ssh', 'dbus-run-session', 'picocom']:
    check(subprocess.run(['which', executable], capture_output=True).returncode == 0, executable + ' present')
for service in ['gdm.service', 'bluetooth.service', 'oneplus6-bluetooth-address.service', 'chrony.service',
                'oneplus6-clock-restore.service', 'orbital-resize-rootfs.service', 'ssh-host-keys.service',
                'orbital-usb-gadget.service', 'orbital-usb-network.service']:
    check(subprocess.run(['systemctl', 'is-enabled', service], capture_output=True).returncode == 0, service + ' enabled')
check(subprocess.run(['systemctl', 'is-enabled', 'oneplus6-usb-host.service'], capture_output=True).returncode != 0, 'host disabled by default')
check(subprocess.check_output(['systemctl', 'get-default'], text=True).strip() == 'graphical.target', 'GNOME default target')
check(not Path('/etc/machine-id').read_text().strip(), 'machine-id blank')
check(not list(Path('/etc/ssh').glob('ssh_host_*')), 'SSH host keys regenerate per device')
check(not Path('/var/lib/oneplus6-bluetooth').exists(), 'Bluetooth identity generates per install')
check(not list(Path('/var/lib/bluetooth').iterdir()), 'no Bluetooth bonds')
check(not list(Path('/etc/NetworkManager/system-connections').iterdir()), 'no Wi-Fi secrets')
shadow = {line.split(':', 2)[0]: line.split(':', 2)[1] for line in Path('/etc/shadow').read_text().splitlines()}
libcrypt = ctypes.CDLL('libcrypt.so.1')
libcrypt.crypt.argtypes = [ctypes.c_char_p, ctypes.c_char_p]
libcrypt.crypt.restype = ctypes.c_char_p
check(libcrypt.crypt(b'123456', shadow['orbital'].encode()) == shadow['orbital'].encode(), 'documented new-image initial password verified without recording hash')
check(shadow['root'].startswith(('!', '*')), 'root password locked')
for firmware in ['qca/crbtfw21.tlv', 'qca/OnePlus/enchilada/crnv21.bin']:
    check((Path('/lib/firmware') / firmware).is_file(), firmware + ' present')
module = '/usr/local/lib/oneplus6-usb-host/7.1.0-rc1-sdm845/oneplus6_usb_host.ko'
expected = subprocess.check_output(['modinfo', '-k', '7.1.0-rc1-sdm845', '-F', 'vermagic', 'cdc_acm'], text=True)
check(subprocess.check_output(['modinfo', '-F', 'vermagic', module], text=True) == expected, 'host module vermagic matches included cdc_acm')
check(not Path('/usr/sbin/policy-rc.d').exists(), 'build-time service policy removed')
check(Path('/etc/apt/preferences.d/99-orbital-no-ubuntu-kernel').is_file(), 'adapted kernel protected from generic replacement')
check('1d6b' in Path('/usr/local/sbin/orbital-usb-gadget').read_text(), 'RNDIS descriptor fix present')
import grp
import serial
check('orbital' in grp.getgrnam('dialout').gr_mem, 'orbital has serial port group access')
check(serial.Serial is not None, 'Python serial receiver installed')
rule = Path('/etc/udev/rules.d/99-oneplus6-internal-storage.rules')
expected_rule = 'SUBSYSTEM=="block", KERNELS=="1d84000.ufshc", ENV{UDISKS_IGNORE}="1"'
active_rules = [line.strip() for line in rule.read_text().splitlines() if line.strip() and not line.startswith('#')]
check(active_rules == [expected_rule], 'volume hiding limited to internal UFS physical controller')
check(subprocess.run(['udevadm', 'verify', str(rule)], capture_output=True).returncode == 0, 'UFS udev rule syntax valid')
check(Path('/usr/local/share/oneplus6-preinstalled-apps.json').is_file(), 'default application installation receipt present')
check(subprocess.run(['vim', '--version'], capture_output=True).returncode == 0, 'Vim installed and executable')
print('Static/chroot validation only; this does not simulate phone hardware.')
