#!/usr/bin/python3
import os
import pty
from pathlib import Path
import re
import secrets
import subprocess
import time

def run_btmgmt(arguments, timeout=5):
    # BlueZ 5.85 hangs when stdin is /dev/null (systemd's default), even for
    # one-shot commands. A live PTY input lets the command finish normally.
    master, slave = pty.openpty()
    try:
        return subprocess.run(['btmgmt', *arguments], stdin=slave,
                              capture_output=True, text=True, check=True,
                              timeout=timeout).stdout
    finally:
        os.close(slave)
        os.close(master)


def missing_controller_options(status):
    # sysfs hci0 appears before firmware setup and MGMT registration complete.
    # Inspect only hci0: other controllers must not determine its readiness.
    # Configured controllers have a second hci0: Configuration options block.
    for controller in re.findall(r'^hci0:.*?(?=^hci\d+:|\Z)', status, re.M | re.S):
        options = re.search(r'^\s*missing options:([^\r\n]*)', controller, re.M)
        if options:
            return set(options.group(1).split())
    return None


def wait_for_controller(timeout, require_configured=False):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        try:
            options = missing_controller_options(run_btmgmt(['extinfo']))
            if options is not None and (not require_configured or not options):
                return options
        except (subprocess.TimeoutExpired, subprocess.CalledProcessError):
            pass  # Firmware setup can temporarily hide the MGMT index.
        time.sleep(1)
    raise SystemExit('hci0 did not become ready within the initialization timeout.')


def main():
    if os.geteuid() != 0:
        raise SystemExit('Run as root')
    if b'oneplus,enchilada\0' not in Path('/proc/device-tree/compatible').read_bytes():
        raise SystemExit('This helper is only for the verified OnePlus 6')

    state = Path('/var/lib/oneplus6-bluetooth')
    state.mkdir(mode=0o700, exist_ok=True)
    address_file = state / 'test-address'
    if not address_file.exists():
        # Retain the per-install identity so existing Bluetooth bonds survive.
        address = ':'.join(f'{byte:02X}' for byte in b'\x02' + secrets.token_bytes(5))
        with open(address_file, 'x', opener=lambda path, flags: os.open(path, flags, 0o600)) as handle:
            handle.write(address + '\n')
    address = address_file.read_text().strip()
    if not re.fullmatch(r'02(?::[0-9A-F]{2}){5}', address):
        raise SystemExit('Unexpected test address; inspect the local state file')

    options = wait_for_controller(45)
    if 'public-address' not in options:
        print('Bluetooth controller already configured; skipping identity change.', flush=True)
        return

    run_btmgmt(['--index', '0', 'public-addr', address], timeout=12)
    # The index briefly disappears during reconfiguration. Wait before BlueZ.
    wait_for_controller(20, require_configured=True)
    print('Bluetooth identity restored and hci0 configuration verified.', flush=True)


if __name__ == '__main__':
    main()
