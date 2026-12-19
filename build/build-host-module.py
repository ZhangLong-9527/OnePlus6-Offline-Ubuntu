"""Build-time module preparation from the exact boot config, without changing it."""
from pathlib import Path
import gzip
import hashlib
import shutil
import subprocess
import tarfile
import time
import zlib

bundle = Path('/mnt/d/AilongProject/oneplue6/OnePlus6-Offline-Ubuntu')
work = Path('/var/tmp/op6-offline/kernel-build')
source = work / 'source'
source.mkdir(exist_ok=True)
boot = (bundle / 'images/boot.img').read_bytes()
assert hashlib.sha256(boot).hexdigest() == '0c5e907d8f9a342523f8ee883c2fb925a5e70b6f6b97ca81980ecb53fc0a87dc'
kernel = zlib.decompress(boot[4096:], 31)
offset = kernel.find(b'IKCFG_ST')
assert offset >= 0
(work / 'kernel.config').write_bytes(zlib.decompress(kernel[offset + 8:], 31))
(work / 'kernel.uncompressed').write_bytes(kernel)
for name in ['arch-arm64', 'scripts', 'tools-include', 'kernel', 'lib-vdso', 'arch-arm-vdso']:
    with tarfile.open(work / 'subsets' / (name + '.tar.gz')) as archive:
        for member in archive:
            parts = member.name.split('/', 1)
            if len(parts) == 1:
                continue
            member.name = parts[1]
            archive.extract(member, source, filter='data')
config = (work / 'kernel.config').read_text()
assert '# CONFIG_MODVERSIONS is not set' in config
assert 'CONFIG_CFI=y' in config
(source / '.config').write_text(config)
(source / 'include/config').mkdir(parents=True, exist_ok=True)
(source / 'include/generated').mkdir(parents=True, exist_ok=True)
# Preserve the exact embedded configuration. A partial source tree cannot run
# olddefconfig (which reads every driver's Kconfig), and must not substitute a
# generic distro configuration. Generate its two equivalent build representations.
auto = []
header = []
for line in config.splitlines():
    if not line.startswith('CONFIG_'):
        continue
    key, value = line.split('=', 1)
    auto_value = value
    if value.startswith('"'):
        auto_value = value[1:-1].replace('\\"', '"').replace('\\\\', '\\')
    auto.append(f'{key}={auto_value}')
    if value == 'y':
        value = '1'
    elif value == 'm':
        key += '_MODULE'
        value = '1'
    header.append(f'#define {key} {value}')
(source / 'include/config/auto.conf.cmd').write_text('# Exact boot-image configuration; no Kconfig substitutions.\n')
(source / 'include/config/auto.conf').write_text('\n'.join(auto) + '\n')
(source / 'include/generated/autoconf.h').write_text('\n'.join(header) + '\n')
assert 'CONFIG_RUST=y' not in config
(source / 'include/generated/rustc_cfg').write_text('# Rust disabled in the exact configuration.\n')
module = work / 'module'
module.mkdir(exist_ok=True)
for name in ['Makefile', 'oneplus6_usb_host.c']:
    text = (bundle / 'scripts/linux/usb-host-runtime' / name).read_text()
    (module / name).write_text(text)
common = ['make', '-C', str(source), 'ARCH=arm64', 'LLVM=-21', 'KERNELRELEASE=7.1.0-rc1-sdm845']
subprocess.run(common + ['modules_prepare', '-j4'], check=True)
subprocess.run(common + [f'M={module}', 'KBUILD_MODPOST_WARN=1', 'modules', '-j4'], check=True)
out = bundle / 'scripts/linux/usb-host-runtime/oneplus6_usb_host.ko'
shutil.copy2(module / out.name, out)
shutil.copy2(work / 'kernel.config', bundle / 'build/kernel.config')
print('Module SHA256', hashlib.sha256(out.read_bytes()).hexdigest(), flush=True)
