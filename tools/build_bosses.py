"""Puts the bosses, entrances and names of every plan (HdRMap/Dungeons.lua) into the window, HdR Map.cmd, which draws them over the
picture of the plan. usage: python3 tools/build_bosses.py"""
import os, re
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
rows = []; d = page = None
for l in open(root + '/HdRMap/Dungeons.lua', encoding='utf8'):
    m = re.match(r'\t\[(\d+)\] = \{ name = "([^"]+)"', l)
    if m: d = (int(m[1]), m[2])
    m = re.match(r'\t\t\t\{ name = "([^"]*)"', l)
    if m:
        page = [d[0], sum(r[0] == d[0] for r in rows) + 1, d[1], m[1], [], []]; rows.append(page)
    m = re.match(r'\s*\{ (\d+), ([\d.-]+), ([\d.-]+), "([^"]+)", ([\d.-]+), ([\d.-]+) \}', l)
    if m: page[5].append(f'{m[1]},{float(m[2]):.0f},{float(m[3]):.0f},{float(m[5]):.0f},{float(m[6]):.0f},{m[4]}')
    m = re.match(r'\s*doors = (\{.*\})', l)
    if m: page[4] += [f'{float(x) * 1002:.0f},{float(y) * 668:.0f}' for x, y in re.findall(r'\{ ([\d.-]+), ([\d.-]+) \}', m[1])]
text = '\n'.join('|'.join([str(r[0]), str(r[1]), r[2], r[3], ';'.join(r[4]), ';'.join(r[5])]) for r in rows)
assert '"' not in text
p = root + '/HdR Map.cmd'
s = open(p, encoding='utf8', newline='').read()
a, b = '/*bosses*/@"', '"/*end of bosses*/'
i, j = s.index(a) + len(a), s.index(b)
open(p, 'w', encoding='utf8', newline='').write(s[:i] + text.replace('\n', '\r\n') + s[j:])
print(len(rows), 'plans', sum(len(r[5]) for r in rows), 'bosses', sum(len(r[4]) for r in rows), 'entrances', len(text), 'characters')
