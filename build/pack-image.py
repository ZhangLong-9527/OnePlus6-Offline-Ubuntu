"""Build-time sparse split and byte-for-byte reconstruction check."""
from pathlib import Path
import hashlib
import json
import shutil
import struct
import subprocess
import tempfile

work = Path('/var/tmp/op6-offline')
bundle = Path('/mnt/d/AilongProject/oneplue6/OnePlus6-Offline-Ubuntu')
raw = work / 'rootfs.raw'
image = work / 'rootfs.sparse.img'
# A fresh prefix prevents stale segments from an earlier image entering a rebuild.
split_directory = tempfile.TemporaryDirectory(prefix='op6-split-', dir=work)
prefix = Path(split_directory.name) / 'split'
check = work / 'reassembled.raw'
def digest(path):
    h = hashlib.sha256()
    with path.open('rb') as f:
        while block := f.read(8 * 1024 * 1024):
            h.update(block)
    return h.hexdigest()

subprocess.run(['img2simg', str(raw), str(image), '4096'], check=True)
subprocess.run(['simg2simg', str(image), str(prefix), str(384 * 1024 * 1024)], check=True)
parts = sorted(Path(split_directory.name).glob('split.*'), key=lambda p: int(p.suffix[1:]))
assert parts, 'No output segments'
subprocess.run(['simg2img', *(str(p) for p in parts), str(check)], check=True)
original_hash = digest(raw)
assert check.stat().st_size == raw.stat().st_size
assert digest(check) == original_hash, 'Reconstruction differs'
subprocess.run(['e2fsck', '-fn', str(check)], check=True)
segments = []
for index, part in enumerate(parts, 1):
    name = f'rootfs-{index:03d}.img'
    out = bundle / 'images' / name
    shutil.copy2(part, out)
    segments.append({'file': name, 'bytes': out.stat().st_size, 'sha256': digest(out)})
manifest = {'device': 'oneplus,enchilada', 'block_size': 4096,
            'logical_bytes': raw.stat().st_size, 'raw_sha256': original_hash,
            'segment_count': len(segments), 'segments': segments,
            'reassembly': 'simg2img all listed segments, in order, into one output file'}
(bundle / 'images/rootfs-segments.json').write_text(json.dumps(manifest, indent=2) + '\n')
(bundle / 'build/image-integrity.json').write_text(json.dumps({
    'logical_bytes': raw.stat().st_size, 'raw_sha256': original_hash,
    'reassembled_sha256': digest(check), 'e2fsck_read_only': 'passed',
    'segments': len(segments), 'byte_for_byte_reassembly': True}, indent=2) + '\n')
print(json.dumps(manifest, indent=2), flush=True)
split_directory.cleanup()
