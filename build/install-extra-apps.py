"""Run inside the ARM64 build image with appinstall mounted read-only."""
from pathlib import Path
import hashlib
import json
import os
import re
import subprocess

source = Path('/tmp/op6-appinstall')
index = json.loads((source / 'packages.json').read_text())
assert index['schema_version'] == 1
assert subprocess.check_output(['dpkg', '--print-architecture'], text=True).strip() == 'arm64'
assert {p.name for p in source.glob('*.deb')} == {p['file'] for p in index['packages']}, 'Reindex changed appinstall inputs before building'
paths = []
for record in index['packages']:
    name = record['file']
    assert Path(name).name == name and name.endswith('.deb'), 'Invalid input filename'
    path = source / name
    assert path.stat().st_size == record['bytes'], 'Input package size changed: ' + name
    with path.open('rb') as stream:
        assert hashlib.file_digest(stream, 'sha256').hexdigest() == record['sha256'], 'Input package hash changed: ' + name
    for field in ['Package', 'Version', 'Architecture']:
        actual = subprocess.check_output(['dpkg-deb', '-f', str(path), field], text=True).strip()
        assert actual == record[field], field + ' mismatch: ' + name
    assert record['Architecture'] in ['arm64', 'all'], 'Only ARM64/all packages may enter the image'
    paths.append(str(path))

env = dict(os.environ, DEBIAN_FRONTEND='noninteractive', NEEDRESTART_MODE='l')
# Minimal source images can use sources.list without creating this standard directory.
# Chrome's postinst expects it when registering its own update source.
Path('/etc/apt/sources.list.d').mkdir(parents=True, exist_ok=True)
request = ['--no-install-recommends', 'install', 'vim', *paths]
plan = subprocess.run(['apt-get', '-s', *request], text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
Path('/tmp/op6-extra-app-plan.txt').write_text(plan.stdout)
print(plan.stdout, flush=True)
plan.check_returncode()
assert not re.search(r'^Remv |^Inst (?:linux-image-|linux-headers-|linux-generic|linux-modules-|grub)', plan.stdout, re.M), 'Unexpected removal or boot-stack replacement'
subprocess.run(['apt-get', '-y', '-o', 'Dpkg::Options::=--force-confold', *request], env=env, check=True)
assert not subprocess.check_output(['dpkg', '--audit'], text=True).strip()
for record in index['packages']:
    actual = subprocess.check_output(['dpkg-query', '-W', '-f=${Status}\t${Version}\t${Architecture}', record['Package']], text=True)
    assert actual == 'install ok installed\t' + record['Version'] + '\t' + record['Architecture'], 'Package not configured: ' + record['Package']
    print('INSTALLED:', record['Package'], record['Version'], flush=True)
destination = Path('/usr/local/share/oneplus6-preinstalled-apps.json')
destination.write_text(json.dumps(index, indent=2) + '\n')
subprocess.run(['vim', '--version'], check=True)
print('All indexed local applications and Vim installed.', flush=True)
