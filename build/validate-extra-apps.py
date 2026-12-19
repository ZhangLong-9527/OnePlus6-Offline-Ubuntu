"""Read-only ARM64 installed-package, launcher and Vim checks, not GUI emulation."""
from pathlib import Path
import configparser
import json
import shlex
import shutil
import subprocess

def check(condition, message):
    if not condition:
        raise SystemExit('FAIL: ' + message)
    print('PASS: ' + message, flush=True)

index = json.loads(Path('/usr/local/share/oneplus6-preinstalled-apps.json').read_text())
check(bool(index['packages']), str(len(index['packages'])) + ' indexed user applications')
for record in index['packages']:
    name = record['Package']
    actual = subprocess.check_output(['dpkg-query', '-W', '-f=${Status}\t${Version}\t${Architecture}', name], text=True)
    check(actual == 'install ok installed\t' + record['Version'] + '\t' + record['Architecture'], name + ' exact version configured')
    files = subprocess.check_output(['dpkg-query', '-L', name], text=True).splitlines()
    launchers = [Path(p) for p in files if p.startswith('/usr/share/applications/') and p.endswith('.desktop')]
    check(bool(launchers), name + ' desktop launcher installed')
    menu_visible = False
    for desktop in launchers:
        config = configparser.ConfigParser(interpolation=None, strict=False)
        config.optionxform = str
        config.read(desktop)
        entry = config['Desktop Entry']
        check(entry.get('Type') == 'Application', desktop.name + ' is an application')
        executable = shlex.split(entry['Exec'])[0]
        check(shutil.which(executable) is not None, desktop.name + ' launcher executable exists')
        if entry.get('Hidden', 'false').lower() != 'true' and entry.get('NoDisplay', 'false').lower() != 'true':
            menu_visible = True
    check(menu_visible, name + ' has a visible application menu entry')
result = subprocess.run(['runuser', '-u', 'orbital', '--', 'vim', '--version'], text=True, capture_output=True)
check(result.returncode == 0 and 'VIM - Vi IMproved' in result.stdout, 'Vim executes as orbital')
check(not subprocess.check_output(['dpkg', '--audit'], text=True).strip(), 'all package dependencies configured')
print('GUI launches, application logins, proxy connectivity and input-method setup need phone testing.')
