"""Build-time input indexing. Read DEB metadata; never execute package scripts."""
from pathlib import Path
import hashlib
import io
import json
import subprocess
import tarfile

source = Path(__file__).resolve().parents[1] / 'appinstall'
records = []
for path in sorted(source.glob('*.deb')):
    fields = {key: subprocess.check_output(['dpkg-deb', '-f', str(path), key], text=True).strip()
              for key in ['Package', 'Version', 'Architecture', 'Installed-Size', 'Depends']}
    if fields['Architecture'] not in ['arm64', 'all']:
        raise SystemExit('Unsupported architecture: ' + path.name)
    with path.open('rb') as stream:
        digest = hashlib.file_digest(stream, 'sha256').hexdigest()
    control = subprocess.check_output(['dpkg-deb', '--ctrl-tarfile', str(path)])
    with tarfile.open(fileobj=io.BytesIO(control)) as archive:
        scripts = [Path(item.name).name for item in archive
                   if Path(item.name).name in ['preinst', 'postinst', 'prerm', 'postrm']]
    records.append({'file': path.name, 'bytes': path.stat().st_size, 'sha256': digest,
                    **fields, 'maintainer_scripts': scripts})
    print(fields['Package'], fields['Version'], fields['Architecture'], flush=True)
if not records:
    raise SystemExit('No input DEB files')
if len({record['Package'] for record in records}) != len(records):
    raise SystemExit('Keep only one version of each package in appinstall')
index = {'schema_version': 1,
         'source': 'User-supplied local Debian packages; hashes pin these exact input files.',
         'packages': records}
(source / 'packages.json').write_text(json.dumps(index, indent=2) + '\n')
