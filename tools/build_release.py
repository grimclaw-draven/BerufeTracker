"""Builds the release ZIP for CurseForge.

Usage: python -I tools/build_release.py "<addon folder>"
Result: <addon folder>/dev/dist/BerufeTracker-<version>.zip containing the folder BerufeTracker/.
Includes only what the .toc loads, plus LICENSE.md, README.md and CHANGELOG.md.
Seed.lua is replaced by an empty version: your own character data stays local.
"""
import os, re, sys, zipfile

A = sys.argv[1]
NAME = 'BerufeTracker'
toc = open(os.path.join(A, NAME + '.toc'), encoding='utf8').read()
version = re.search(r'^## Version:\s*(\S+)', toc, re.M).group(1)
if version.startswith('@'):  # placeholder for the packager: locally use the version from the latest Git tag
    import subprocess
    try:
        version = subprocess.run(['git', '-C', A, 'describe', '--tags', '--always'], capture_output=True, text=True, check=True).stdout.strip()
    except Exception:
        version = 'dev'
    toc = toc.replace('@project-version@', version)
files = [l.strip() for l in toc.splitlines() if l.strip() and not l.startswith('#')]
EMPTY_SEED = '''-- Initial skill values until a character logs in with the addon. Empty in the release.
local _, BT = ...
BT.SEED_SKILLS = {}
BT.SEED_CAPS = {}
'''

# Safeguard: no personal data or development files in the package
# Personal names and paths that must never end up in the package: one per line in dev/private.txt (not in the repo).
words = ['AppData', 'scratchpad']
private_list = os.path.join(A, 'dev', 'private.txt')
if os.path.isfile(private_list):
    words += [w.strip() for w in open(private_list, encoding='utf8') if w.strip()]
private = re.compile('|'.join(re.escape(w) for w in words), re.I)
# Exceptions: exactly these text snippets are game data (e.g. a creature named like one of your characters);
# one per line in dev/private_allow.txt (not in the repo). Only the exact text is exempted.
allow_list = os.path.join(A, 'dev', 'private_allow.txt')
allowed = [w.strip() for w in open(allow_list, encoding='utf8') if w.strip()] if os.path.isfile(allow_list) else []
problems = []
for f in files:
    if f == 'Seed.lua': continue
    path = os.path.join(A, f)
    if not os.path.isfile(path): problems.append('missing: ' + f); continue
    text = open(path, encoding='utf8').read()
    for snippet in allowed: text = text.replace(snippet, '')
    if private.search(text): problems.append('private data in ' + f)
for f in ['LICENSE.md', 'README.md', 'CHANGELOG.md']:
    if not os.path.isfile(os.path.join(A, f)): problems.append('missing: ' + f)
if problems:
    sys.exit('Aborted:\n  ' + '\n  '.join(problems))

out_dir = os.path.join(A, 'dev', 'dist')
os.makedirs(out_dir, exist_ok=True)
out = os.path.join(out_dir, f'{NAME}-{version}.zip')
with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
    z.writestr(f'{NAME}/{NAME}.toc', toc)
    for f in files:
        if f == 'Seed.lua':
            z.writestr(f'{NAME}/Seed.lua', EMPTY_SEED)
        else:
            z.write(os.path.join(A, f), f'{NAME}/{f}')
    for f in ['LICENSE.md', 'README.md', 'CHANGELOG.md']:
        z.write(os.path.join(A, f), f'{NAME}/{f}')
with zipfile.ZipFile(out) as z:
    for i in z.infolist(): print(f'{i.file_size:>9}  {i.filename}')
print('\n' + out, os.path.getsize(out), 'Bytes')
