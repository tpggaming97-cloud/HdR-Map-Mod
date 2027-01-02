"""Moves the names in HdRMap/Dungeons.lua so that they do not cover each other or the circles of the bosses,
and parts circles that would lie on each other. Run it after any change of a place, then tools/build_bosses.py."""
import math, pathlib, re
f = pathlib.Path(__file__).resolve().parent.parent / 'HdRMap/Dungeons.lua'
APART, ROUND, LETTER, HIGH = 38, 40, 7.4, 15      # of a 1002 x 668 plan; a little over the usual size
L = f.read_bytes().decode().split('\n'); here = None; pages = {}
for k, l in enumerate(L):
    if re.match(r'\t\[\d+\] = \{ name', l): here = k
    if re.match(r'\t\t\t\{ name = ', l): here = k
    m = re.match(r'(\t+)\{ (\d+), ([\d.]+), ([\d.]+), "(.*?)", ([\d.]+), ([\d.]+) \},$', l)
    if m: pages.setdefault(here, []).append([k, m[1], m[2], float(m[3]), float(m[4]), m[5], float(m[6]), float(m[7]), False])
for rs in pages.values():
    for _ in range(60):
        for i, a in enumerate(rs):
            for b in rs[i + 1:]:
                dx, dy = b[3] - a[3], b[4] - a[4]; d = math.hypot(dx, dy)
                if d < APART - .1:
                    if d < 1: dx, dy, d = 1, 0, 1
                    p = (APART - d) / 2 / d
                    for r, s in ((a, -1), (b, 1)):
                        r[3] += s * p * dx; r[6] += s * p * dx; r[4] += s * p * dy; r[7] += s * p * dy; r[8] = True
    def box(r, side, dx):
        w = len(r[5]) * LETTER / 2; x = min(max(r[3] + dx, w + 4), 998 - w); y = r[4] + side * (ROUND / 2 + 9)
        return x - w, y - HIGH / 2, x + w, y + HIGH / 2
    def over(p, q): return max(0, min(p[2], q[2]) - max(p[0], q[0])) * max(0, min(p[3], q[3]) - max(p[1], q[1]))
    at = [(1 if r[7] > r[4] else -1, r[6] - r[3]) for r in rs]; first = list(at)
    def cost(i, c):
        b = box(rs[i], *c); v = 0
        for j, o in enumerate(rs):
            if j != i: v += over(b, box(o, *at[j])) + 1.5 * over(b, (o[3] - 20, o[4] - 20, o[3] + 20, o[4] + 20))
        if b[1] < 2 or b[3] > 650: v += 400
        return v + (0 if c == first[i] else 6 + abs(c[1]) * .15)
    for _ in range(12):
        for i in range(len(rs)):
            if cost(i, at[i]) <= 6: continue
            at[i] = min([first[i]] + [(s, d) for s in (1, -1) for d in (0, -20, 20, -40, 40, -60, 60, -80, 80)], key=lambda c: cost(i, c))
    for r, c, o in zip(rs, at, first):
        if r[8] or c != o: L[r[0]] = f'{r[1]}{{ {r[2]}, {r[3]:.1f}, {r[4]:.1f}, "{r[5]}", {r[3] + c[1]:.1f}, {r[4] + c[0] * 21:.1f} }},'
    left = [(rs[i][5], round(cost(i, at[i]))) for i in range(len(rs)) if cost(i, at[i]) > 60]
    if left: print('still close:', left)
f.write_bytes('\n'.join(L).encode())
