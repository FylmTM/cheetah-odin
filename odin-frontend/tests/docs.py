"""The counts in docs/coverage.md, and the links between the docs. With --write, it puts the counts there itself."""
import re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
COVERAGE = ROOT / 'odin-frontend/docs/coverage.md'
DOCS = [ROOT / 'README.md', ROOT / 'NOTICE.md', ROOT / 'odin-frontend/README.md', *sorted(COVERAGE.parent.glob('*.md')), *sorted(ROOT.glob('game-*/README.md')), *sorted(ROOT.glob('game-*/art/README.md'))]
MARKS = {'✅': '🟩', '🟡': '🟨', '❌': '🟥'}
wrong = []

def anchor(heading):  # As GitHub makes them
    text = re.sub(r'\[([^\]]*)\]\([^)]*\)', r'\1', heading.replace('`', '')).strip().lower()
    return re.sub(r'[^\w\- ]', '', text).replace(' ', '-')

def prose(text): return re.sub(r'^```.*?^```$', '', text, flags=re.M | re.S)

def headings(path): return re.findall(r'^#+ (.+)$', prose(path.read_text(encoding='utf-8')), re.M)

def summary(text):
    total, lines = dict.fromkeys(MARKS, 0), []
    for part in re.split(r'^## ', text, flags=re.M)[1:]:
        name, rows = part.split('\n', 1)[0], re.findall(r'^\| (\S+) \| ', part, re.M)
        count = {m: rows.count(m) for m in MARKS}
        if not any(count.values()): continue
        for m in MARKS: total[m] += count[m]
        lines.append(f'| [{name}](#{anchor(name)}) | ' + ' | '.join(str(n or '') for n in count.values()) + ' | ' + ''.join(s * count[m] for m, s in MARKS.items()) + ' |')
    return '\n'.join(lines + [f'| **All {sum(total.values())}** | ' + ' | '.join(f'**{n}**' for n in total.values()) + ' | |'])

text = COVERAGE.read_text(encoding='utf-8')
right, found = re.subn(r'(?<=\|--:\|--:\|--:\|---\|\n).*?(?=\n\n)', lambda _: summary(text), text, count=1, flags=re.S)
if found != 1: wrong.append('docs/coverage.md has no summary where this looks for it')
elif '--write' in sys.argv: COVERAGE.write_text(right, encoding='utf-8', newline='\n')
elif right != text: wrong.append('docs/coverage.md counts something else than its rows: python tests/docs.py --write')

# The example in the first README is of the game that `cheetah new` makes, which other tests build
template = (ROOT / 'odin-frontend/template/sim/game.odin').read_text(encoding='utf-8')
for example in re.findall(r'^```odin\n(.*?)^```$', (ROOT / 'README.md').read_text(encoding='utf-8'), re.M | re.S):
    for part in example.strip().split('\n\n'):
        if part not in template: wrong.append(f'README.md: this isn\'t in template/sim/game.odin: {part}')

# The Cheetah that they tell people to install is the one that the command looks for
version = re.search(r'^SDK :: "(.+?)"', (ROOT / 'odin-frontend/cli/project.odin').read_text(encoding='utf-8'), re.M)[1]
for doc in (ROOT / 'README.md', COVERAGE, COVERAGE.with_name('guide.md')):
    said = set(re.findall(r"(?<![\d.])0\.\d+\.\d+", doc.read_text(encoding='utf-8')))
    if said != {version}: wrong.append(f'{doc.name} is about Cheetah {", ".join(sorted(said)) or "of no version"}, and the command takes {version}')

links = 0
for doc in DOCS:
    for to in re.findall(r'\]\(([^)\s]+)\)', prose(doc.read_text(encoding='utf-8'))):
        if re.match(r'https?:', to): continue
        links += 1
        file, _, place = to.partition('#')
        target = (doc.parent / file).resolve() if file else doc
        if not target.exists(): wrong.append(f'{doc.name}: {to} isn\'t there')
        elif place and place not in map(anchor, headings(target)): wrong.append(f'{doc.name}: {to} leads to no heading')

print('\n'.join(wrong) or f'docs: {links} links lead somewhere, and the coverage is counted right')
sys.exit(bool(wrong))
