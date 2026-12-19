"""Resolve every undefined module symbol against the exact boot's PREL32 exports."""
from pathlib import Path
import json
import struct
import subprocess

work = Path('/var/tmp/op6-offline/kernel-build')
kernel = (work / 'kernel.uncompressed').read_bytes()
module = work / 'module/oneplus6_usb_host.ko'
undefined = subprocess.check_output(['llvm-nm-21', '-u', str(module)], text=True)
names = [line.split()[-1] for line in undefined.splitlines() if line.strip()]
offsets = {}
for name in names:
    token = name.encode() + b'\0'
    start = 0
    while (index := kernel.find(token, start)) >= 0:
        offsets.setdefault(index, []).append(name)
        start = index + 1
found = {}
for position in range(0, len(kernel) - 12, 4):
    value, name, namespace = struct.unpack_from('<iii', kernel, position)
    name_position = position + 4 + name
    if name_position not in offsets:
        continue
    value_position = position + value
    namespace_position = position + 8 + namespace
    if not (0 <= value_position < len(kernel) and 0 <= namespace_position < len(kernel)):
        continue
    ns = kernel[namespace_position:namespace_position+128].split(b'\0', 1)[0]
    if ns and not all(chr(c).isalnum() or c == 95 for c in ns):
        continue
    for symbol in offsets[name_position]:
        found[symbol] = {'export_entry_offset': position, 'value_offset': value_position,
                         'namespace': ns.decode('ascii')}
missing = sorted(set(names) - found.keys())
result = {'undefined_symbols': names, 'resolved_prel32_export_entries': found, 'missing': missing}
out = Path('/mnt/d/AilongProject/oneplue6/OnePlus6-Offline-Ubuntu/build/module-symbols.json')
out.write_text(json.dumps(result, indent=2) + '\n')
print(json.dumps(result, indent=2))
assert not missing, missing
