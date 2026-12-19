"""Build-time download of locked kernel subsets; not used when flashing offline."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import subprocess

commit = '85f1df2a4ec71d7a91dd95a7a49f889d1595ffa8'
base = f'https://gitlab.com/sdm845-mainline/linux/-/archive/{commit}/linux-{commit}.tar.gz'
dest = Path('/var/tmp/op6-offline/kernel-build/subsets')
dest.mkdir(exist_ok=True)

def download(path):
    name = path.replace('/', '-')
    subprocess.run(['curl', '-fsSL', '--retry', '2', '--max-time', '900',
                    base + '?path=' + path, '-o', str(dest / (name + '.tar.gz'))], check=True)
    print('Downloaded', path, flush=True)

with ThreadPoolExecutor(max_workers=4) as pool:
    list(pool.map(download, ['arch/arm64', 'scripts', 'tools/include', 'kernel', 'lib/vdso', 'arch/arm/vdso']))
