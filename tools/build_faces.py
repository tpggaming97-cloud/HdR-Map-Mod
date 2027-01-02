"""Makes HdRMap/Faces.lua: who to draw in the circle of every boss.
usage: python3 build_faces.py <creatures.tsv> <display ids in the client, one per line> <out.lua>
creatures.tsv: name, creature id, display id (0 = not known, the game is asked for it)."""
import re, sys
src, client, out = sys.argv[1:]
known = {int(x) for x in open(client)}
who = {}
for l in open(src, encoding='utf8'):
    n, c, d = l.rstrip('\n').split('\t'); who[n.lower()] = (int(c), int(d))
here = None; lists = {}; names = {}; missing = []
for l in open(__file__.replace('tools/build_faces.py', '') + 'HdRMap/Dungeons.lua', encoding='utf8'):
    m = re.match(r'\t\[(\d+)\] = \{ name = "([^"]+)"', l)
    if m: here = int(m[1]); names[here] = m[2]
    m = re.match(r'\s*\{ (\d+), [\d.-]+, [\d.-]+, "([^"]+)"', l)
    if m:
        c, d = who.get(m[2].lower(), (0, 0))
        if d and d not in known: d = 0
        if not c and not d: missing.append(f'{names[here]}: {m[2]}'); continue
        lists.setdefault(here, {})[int(m[1])] = d or -c
o = ["-- Made by tools/build_faces.py. The face in the circle of every boss, drawn by the game from its own models:",
     "-- [dungeon] = { [boss] = the number of its look in the game, or minus the number of the creature, whose look the game is asked for }",
     "local _, ns = ...", "ns.Faces = {"]
for i in sorted(lists): o.append(f'\t[{i}] = {{ ' + ', '.join(f'[{b}] = {v}' for b, v in sorted(lists[i].items())) + f' }},  -- {names[i]}')
open(out, 'w', encoding='utf8', newline='\n').write('\n'.join(o + ['}']) + '\n')
print(sum(map(len, lists.values())), 'faces; none for', missing)
