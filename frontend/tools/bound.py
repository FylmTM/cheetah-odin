"""bound.py <package> <folder>: writes a game that calls each procedure of cheetah/<package> once, with zeros (tools/bound.sh)"""
import os, re, sys

package, folder = sys.argv[1:]
source = open(f'frontend/cheetah/{package}/{package}.odin', encoding='utf-8').read()
own = set(re.findall(r'^(\w+) :: (?:struct|enum)', source, re.M))
single = {'box2d': 'Physics', 'box3d': 'Physics', 'chunks': 'Streaming'}.get(package)  # Only the match has one of these


def split(text):
    parts, depth, part = [], 0, ''
    for c in text:
        depth += (c in '([{') - (c in ')]}')
        if c == ',' and depth == 0:
            parts.append(part.strip())
            part = ''
        else:
            part += c
    return parts + [part.strip()] if part.strip() else parts


lines = [f'package bound\nimport "cheetah:sim"\nimport "cheetah:{package}"\n']
lines += [f'import "cheetah:{other}"\n' for other in sorted(set(re.findall(r'import "cheetah:(\w+)"', source)) - {'sim'})]
lines.append('@(scene) Main :: struct {}\n@(singleton) Once :: struct { ran: bool }\n')
more, given = (f', single: ^{package}.{single}', ', single') if single else ('', '')
calls = []
for m in re.finditer(r'^(\w+) :: proc\((.*?)\)(?: -> (.*?))? \{ sim\.only_in_a_match\(\) \}', source, re.M):
    name, results = m[1], m[3]
    body, args = '', []
    for i, parameter in enumerate(split(m[2])):
        type = re.sub(r'(?<![\w.])([A-Z]\w*)', lambda t: f'{package}.{t[1]}' if t[1] in own else t[1], parameter.split(':', 1)[1].split('=')[0].strip())
        whole = {'sim.World': 'world^', '^sim.World': 'world', f'{package}.{single}': 'single^', f'^{package}.{single}': 'single'}.get(type)
        if whole:
            args.append(whole)
            continue
        pointer, slice = type.startswith('^'), type.startswith('[]')
        body += f'\ta{i}: {type[1:] if pointer else "[dynamic]" + type[2:] if slice else type}\n'
        args.append(f'&a{i}' if pointer else f'a{i}[:]' if slice else f'a{i}')
    count = 0 if not results else len(split(results[1:-1])) if results.startswith('(') else 1
    body += '\t' + (', '.join(['_'] * count) + ' = ' if count else '') + f'{package}.{name}({", ".join(args)})\n'
    lines.append(f'use_{name} :: proc(world: ^sim.World{more}) {{\n{body}}}\n')
    calls.append(f'\tuse_{name}(world{given})\n')
lines.append(f'@(system) all :: proc(once: ^Once, world: ^sim.World{more}) {{\n\tif !once.ran do return\n{"".join(calls)}}}\n')
os.makedirs(f'{folder}/sim', exist_ok=True)
open(f'{folder}/cheetah.json', 'w').write('{"name": "bound"}')
open(f'{folder}/sim/bound.odin', 'w', encoding='utf-8').write(''.join(lines))
print(f'{package}: {len(calls)} procedures, each called once')
