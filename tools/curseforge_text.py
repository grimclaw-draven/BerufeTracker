# Texts for releases and CurseForge.
#   python3 tools/curseforge_text.py description <output file>
#       CurseForge project description: all READMEs as plain text one after another, separated by a dashed line.
#   python3 tools/curseforge_text.py description-md <output file>
#       The same as Markdown (choose description type "Markdown" on CurseForge and paste).
#   python3 tools/curseforge_text.py changelog <version> <output file>
#       CurseForge changelog: the changelog of every language one after another (plain text with bullets), only the
#       newest minor versions with their hotfixes (KEEP_MINORS), then a link to the full changelog on GitHub.
#       Aborts if a language does not have the section for the new version yet.
#   python3 tools/curseforge_text.py release-notes <version> <output file>
#       GitHub release: English only, this version only (Markdown), followed by links to the other languages.
import os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REPO = os.environ.get('GITHUB_REPOSITORY') or 'grimclaw-draven/BerufeTracker'
# English lives in the root folder, the other languages in readme/ and changelog/
LANGS = [(None, 'English'), ('de', 'Deutsch'), ('fr', 'Français'), ('es', 'Español'), ('pt-BR', 'Português'),
         ('it', 'Italiano'), ('ru', 'Русский'), ('ko', '한국어'), ('zh-CN', '简体中文'), ('zh-TW', '繁體中文')]
SEP = '\n\n\n--------------------------------------------------\n\n\n'
OTHERS = ' · '.join(name for _, name in LANGS[1:])

def path_of(kind, code):
    return f'{kind.upper()}.md' if code is None else f'{kind}/{code}.md'

def read(name):
    path = os.path.join(ROOT, name)
    return open(path, encoding='utf8').read().splitlines() if os.path.exists(path) else []

def plain(lines, bullets=False):
    """Markdown -> plain text: links to text, no bold/code/heading markers; optionally keep bullets."""
    out = []
    for l in lines:
        l = re.sub(r'\[([^\]]+)\]\([^)]+\)', r'\1', l)
        l = l.replace('**', '').replace('`', '')
        l = re.sub(r'^#+\s*', '', l)
        l = re.sub(r'^\*(.*)\*$', r'\1', l)
        if not bullets: l = re.sub(r'^- ', '', l)
        out.append(l)
    return re.sub(r'\n{3,}', '\n\n', '\n'.join(out)).strip()

def join(sections):
    parts = []
    for index, (title, name, body) in enumerate(sections):
        note = f'\n\n(More languages below: {OTHERS})' if index == 0 else ''
        parts.append(f'{title}  ({name}){note}\n\n{body}')
    return SEP.join(parts) + '\n'

def version_section(lines, version):
    """Lines of the section '## <version> ...' without the heading; None if it does not exist."""
    body, inside = [], False
    for line in lines:
        if line.startswith('## '):
            if inside: break
            head = line[3:].strip()
            inside = head == version or head.startswith(version + ' ')
            continue
        if inside: body.append(line)
    text = '\n'.join(body).strip()
    return text if inside and text else None

def description():
    sections = []
    for code, name in LANGS:
        lines = read(path_of('readme', code))
        sections.append(('BerufeTracker', name, plain(lines[3:])))  # line 1 title, line 3 language bar
    return join(sections)

def absolute_links(line):
    """Relative links in the READMEs (e.g. readme/de.md) lead nowhere on CurseForge: point them to GitHub."""
    return re.sub(r'\]\((?!https?://|#)([^)]+)\)', lambda m: f'](https://github.com/{REPO}/blob/main/{m.group(1)})', line)

# Languages shown in full in the CurseForge description; the others as a short version with a link to the
# full README (CurseForge rejects descriptions that are too large: "request entity too large", all ten ≈ 74 KB).
FULL_LANGS = (None, 'de')

def first_sentence(text):
    m = re.match(r'^(.+?[.。!?！？])(?=\s|$)', text)
    return m.group(1) if m else text

def short_readme(lines, code, name):
    """Short version: introduction, each feature with its first sentence, link to the full README."""
    heads = [i for i, l in enumerate(lines) if l.startswith('## ')]
    out = lines[:heads[0]]
    for l in lines[heads[0]:heads[1]]:
        out.append('- ' + first_sentence(l[2:]) if l.startswith('- ') else l)
    url = f'https://github.com/{REPO}/blob/main/{path_of("readme", code)}'
    out += ['', f'**→ [BerufeTracker README ({name})]({url})**']
    return out

def description_md():
    """CurseForge project description as Markdown (description type "Markdown"): READMEs one after another, English
    and German in full, the other languages short."""
    parts = []
    for index, (code, name) in enumerate(LANGS):
        lines = [absolute_links(l) for l in read(path_of('readme', code))[3:]]  # line 1 title, line 3 language bar
        # without license info: last section (license) and the "(GPLv3)" notes at the sources
        last = max(i for i, l in enumerate(lines) if l.startswith('## '))
        lines = [re.sub(r'\s*[(（]GPLv3[)）]', '', l) for l in lines[:last]]
        if code not in FULL_LANGS: lines = short_readme(lines, code, name)
        body = re.sub(r'\n{3,}', '\n\n', '\n'.join(lines)).strip()
        note = f'\n\n*More languages below: {OTHERS}*' if index == 0 else ''
        parts.append(f'# BerufeTracker ({name}){note}\n\n{body}')
    return '\n\n---\n\n'.join(parts) + '\n'

# The full changelog in all languages is too big for CurseForge: keep the release's minor version and the three before
# it (e.g. 1.5.x to 1.8.x), all hotfixes included; older versions only via the link.
KEEP_MINORS = 4
OLDER = {None: 'Older versions', 'de': 'Ältere Versionen', 'fr': 'Versions plus anciennes', 'es': 'Versiones anteriores',
         'pt-BR': 'Versões anteriores', 'it': 'Versioni precedenti', 'ru': 'Более ранние версии', 'ko': '이전 버전',
         'zh-CN': '更早的版本', 'zh-TW': '更早的版本'}

def minor_of(head):
    match = re.match(r'(\d+)\.(\d+)', head)
    return (int(match.group(1)), int(match.group(2))) if match else None

def recent(lines, version, code):
    """Changelog lines without the title, only the newest KEEP_MINORS minor versions, plus the link to the rest."""
    newest = minor_of(version)
    keep = {newest}
    for line in lines:
        minor = line.startswith('## ') and minor_of(line[3:].strip())
        if minor and minor < newest and len(keep) < KEEP_MINORS: keep.add(minor)
    out, inside, cut = [], True, False
    for line in lines:
        if line.startswith('# '): continue  # title "# Changelog"
        if line.startswith('## '):
            minor = minor_of(line[3:].strip())
            inside = minor is None or minor in keep
            cut = cut or not inside
        if inside: out.append(line)
    if cut:
        url = f'https://github.com/{REPO}/blob/main/{path_of("changelog", code)}'
        out += ['', f'{OLDER[code]}: {url}']
    return out

def changelog(version):
    sections, missing = [], []
    for code, name in LANGS:
        path = path_of('changelog', code)
        lines = read(path)
        if not version_section(lines, version):
            missing.append(path)
            continue
        sections.append(('BerufeTracker', name, plain(recent(lines, version, code), bullets=True)))
    if missing:
        sys.exit(f'Changelog for {version} missing in: {", ".join(missing)}')
    return join(sections)

def release_notes(version):
    english = version_section(read('CHANGELOG.md'), version)
    if not english:
        sys.exit(f'Changelog for {version} missing in: CHANGELOG.md')
    links = ' · '.join(f'[{name}](https://github.com/{REPO}/blob/{version}/changelog/{code}.md)' for code, name in LANGS[1:])
    return f'{english}\n\nChangelog in other languages: {links}\n'

if __name__ == '__main__':
    mode = sys.argv[1]
    if mode == 'description': text, out = description(), sys.argv[2]
    elif mode == 'description-md': text, out = description_md(), sys.argv[2]
    elif mode == 'changelog': text, out = changelog(sys.argv[2]), sys.argv[3]
    elif mode == 'release-notes': text, out = release_notes(sys.argv[2]), sys.argv[3]
    else: sys.exit('description <file> | description-md <file> | changelog <version> <file> | release-notes <version> <file>')
    open(out, 'w', encoding='utf8', newline='\n').write(text)
    print(f'{out}: {len(text)} characters')
