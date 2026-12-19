"""Retrieve locked source needed for an external module, with bounded parallel I/O."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import json
import subprocess
import urllib.request
import tarfile

commit = '85f1df2a4ec71d7a91dd95a7a49f889d1595ffa8'
dest = Path('/var/tmp/op6-offline/kernel-build/subsets')
source = Path('/var/tmp/op6-offline/kernel-build/source')
source.mkdir(exist_ok=True)
api = 'https://gitlab.com/api/v4/projects/sdm845-mainline%2Flinux/repository/tree'
entries = json.load(urllib.request.urlopen(api + f'?ref={commit}&path=include&per_page=100', timeout=30))

def get(entry):
    path = entry['path']
    if entry['type'] == 'tree':
        out = dest / (path.replace('/', '-') + '.tar.gz')
        url = f'https://gitlab.com/sdm845-mainline/linux/-/archive/{commit}/linux-{commit}.tar.gz?path={path}'
        subprocess.run(['curl', '-fsSL', '--retry', '2', '--max-time', '900', url, '-o', str(out)], check=True)
        with tarfile.open(out) as archive:
            for member in archive:
                pieces = member.name.split('/', 1)
                if len(pieces) == 1:
                    continue
                member.name = pieces[1]
                archive.extract(member, source, filter='data')
    else:
        out = source / path
        out.parent.mkdir(parents=True, exist_ok=True)
        url = f'https://gitlab.com/sdm845-mainline/linux/-/raw/{commit}/{path}'
        subprocess.run(['curl', '-fsSL', '--retry', '2', '--max-time', '60', url, '-o', str(out)], check=True)
    print('Ready', path, flush=True)

entries += [{'type': 'blob', 'path': p} for p in ['Makefile', 'Kbuild', 'Kconfig', 'COPYING', 'arch/x86/entry/syscalls/syscall_32.tbl']]
with ThreadPoolExecutor(max_workers=10) as pool:
    list(pool.map(get, entries))
