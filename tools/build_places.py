"""Builds HdRMap/Places.lua: where the plans of the new dungeons and Scholomance lie in the game world.
Those dungeons have no map of their own in the game, but the plans are put together from minimap pictures, and the game's files say
where each of these belongs: a terrain picture is one tile of the world (WDT: MAID), a picture of a building belongs to a part of a
model (WMOMinimapTexture, WMO: MOGI) that stands somewhere (ADT: MODF). All pictures of a floor must agree, or this stops.
Only numbers of the game client are used (Forever 1.60.1.71619, downloaded from wago.tools).
usage: python3 -I build_places.py <folder with Map.csv and WMOMinimapTexture.csv> <folder for downloads> <Dungeons.lua> <output.lua>"""
import csv, math, os, re, struct, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
CSV, CACHE, PLANS, OUT = sys.argv[1:5]
BUILD = '1.60.1.71619'
NEW = (289, 2959, 2970, 2974, 2981, 2994, 2998, 2999, 3001, 3039, 3052, 3065)
TILE, ZERO = 1600 / 3, 51200 / 3          # size of a terrain tile; the corner of the world, in yards
W, H = 1002, 668                          # size of a plan

def get(f):
    p = f'{CACHE}/{f}'
    if not os.path.exists(p):
        r = subprocess.run(['curl', '-sSf', '-L', '-m', '90', '-o', p + '.part', f'https://wago.tools/api/casc/{f}?version={BUILD}'])
        if r.returncode: return None
        os.rename(p + '.part', p)
    return open(p, 'rb').read()
def many(fs):
    with ThreadPoolExecutor(8) as t: return dict(zip(fs, t.map(get, fs)))
def chunks(d):
    o = 0
    while o + 8 <= len(d):
        n = struct.unpack_from('<I', d, o + 4)[0]
        yield d[o:o + 4][::-1].decode('latin1'), d[o + 8:o + 8 + n]
        o += 8 + n
def table(name, key): return {int(r[key]): r for r in csv.DictReader(open(f'{CSV}/{name}.csv', encoding='utf8'))}
num = lambda v: ('%.2f' % v).rstrip('0').rstrip('.').replace('-0', '0') if abs(v) < .005 else ('%.2f' % v).rstrip('0').rstrip('.')

# The plans, as Dungeons.lua has them: { file, left, top, width, height, 4 corners in the picture }
plans, cur = {}, None
for line in open(PLANS, encoding='utf8'):
    if m := re.match(r'\t\[(\d+)\]', line): cur = plans[int(m[1])] = []
    elif re.match(r'\t\t\t\{ name = ', line): cur.append([])
    elif (m := re.match(r'\t{5}\{ (\d{5,}), (.*?)\s*\}', line)): cur[-1].append((int(m[1]), [float(v) for v in m[2].split(',') if v.strip()]))
maps, parts = table('Map', 'ID'), table('WMOMinimapTexture', 'FileDataID')

def solve(a, b):
    n = len(a[0]); m = [[sum(r[i] * r[j] for r in a) for j in range(n)] + [sum(r[i] * q for r, q in zip(a, b))] for i in range(n)]
    for i in range(n):
        p = max(range(i, n), key=lambda k: abs(m[k][i])); m[i], m[p] = m[p], m[i]
        for k in range(n):
            if k != i: q = m[k][i] / m[i][i]; m[k] = [x - q * y for x, y in zip(m[k], m[i])]
    return [m[i][n] / m[i][i] for i in range(n)]

# A floor that has no plan: The Underbelly. Its plan is put together here from the parts of the city's model that are the sewers.
# top: the streets run right above the sewers, so a room counts only up to here (height in the model).
# Bosses and door: their places in the model, x and y. The source gives them on a map that is not in the game, about 35 yards off.
EXTRA = { (2959, 2): dict(wmo=18950, groups=(60, 61, 62, 63, 64, 65, 77), top=-11, tint=0.75, bosses=[(-14, -32), (137, -17)], doors=[(-233, 44)]) }

def around(p, x, y):   # a place in the model: yards to the east and south from the corner of the world
    c, e = math.cos(p['turn']), math.sin(p['turn'])
    return p['east'] + c * y + e * x - ZERO, p['south'] - e * y + c * x - ZERO
def build(extra, p):
    spots = [around(p, x, y) for g in extra['groups'] for b in [p['groups'][g]] for x in (b[0], b[3]) for y in (b[1], b[4])]
    (e0, e1), (s0, s1) = ((min(v), max(v)) for v in zip(*spots))
    k = min((W - 60) / (e1 - e0), (H - 90) / (s1 - s0))
    cu, cv = (W - k * (e0 + e1)) / 2, (H - k * (s0 + s1)) / 2
    at = lambda x, y: (lambda q: (k * q[0] + cu, k * q[1] + cv))(around(p, x, y))
    pieces = []
    for g in sorted(extra['groups'], key=lambda g: p['groups'][g][2]):
        b = p['groups'][g]
        for f, r in sorted(parts.items()):
            x, y = b[0] + int(r['BlockX']) * 128, b[1] + int(r['BlockY']) * 128
            # Pictures beyond the room are left over from an older model.
            if int(r['WMOID']) != extra['wmo'] or int(r['GroupNum']) != g or x > b[3] or y > b[4]: continue
            us, vs = zip(*(at(x + i * 128, y + j * 128) for i in (0, 1) for j in (0, 1)))
            left, top, right, low = min(us), min(vs), max(us), max(vs)
            (u0, v0), (ux, vx), (uy, vy) = at(x, y), at(x + 128, y), at(x, y + 128)
            d = (ux - u0) * (vy - v0) - (uy - u0) * (vx - v0)
            tex = []
            for u, v in ((left, top), (left, low), (right, top), (right, low)):
                tex += [((u - u0) * (vy - v0) - (uy - u0) * (v - v0)) / d, 1 - ((ux - u0) * (v - v0) - (u - u0) * (vx - v0)) / d]
            pieces.append((f, [left, top, right - left, low - top] + tex))
    return pieces, [at(*q) for q in extra['bosses']], [(u / W, v / H) for u, v in (at(*q) for q in extra['doors'])]

boxes, models, small, made = {}, {}, {}, {}
for iid in NEW:
    maid = dict(chunks(get(int(maps[iid]['WdtFileDataID']))))['MAID']
    files = {(n % 64, n // 64): struct.unpack_from('<8I', maid, n * 32) for n in range(4096)}
    tile = {f[7]: at for at, f in files.items() if f[7]}
    need = {int(parts[f]['WMOID']) for page in plans[iid] for f, _ in page if f in parts} | {x['wmo'] for (i, _), x in EXTRA.items() if i == iid}
    place = {}
    if need:
        stand = {}
        for d in many([f[1] for f in files.values() if f[1]]).values():
            for k, v in chunks(d or b''):
                if k == 'MODF':
                    for o in range(0, len(v), 64):
                        f = struct.unpack_from('<II6f', v, o); stand[f[0], f[2:8]] = f
        roots = many(sorted({k[0] for k in stand}))
        for (root, _), f in stand.items():
            c = dict(chunks(roots[root] or b''))
            wmo = struct.unpack_from('<I', c['MOHD'], 32)[0] if 'MOHD' in c else None
            if wmo in need:
                assert wmo not in place and abs(f[5]) + abs(f[7]) < 1e-3, 'stands twice or leans'
                place[wmo] = dict(east=f[2], up=f[3], south=f[4], turn=math.radians(f[6]),
                                  groups=[struct.unpack_from('<6f', c['MOGI'], o + 4) for o in range(0, len(c['MOGI']), 32)])
        assert set(place) == need, (iid, need)
    for (i, page), x in EXTRA.items():
        if i == iid:
            made[i, page] = build(x, place[x['wmo']]); plans[i][page - 1] = made[i, page][0]
            for g in x['groups']: b = place[x['wmo']]['groups'][g]; place[x['wmo']]['groups'][g] = (*b[:5], min(b[5], x['top']))
    used = {}
    for page, pieces in enumerate(plans[iid], 1):
        if not pieces: continue
        a, b = [], []
        for f, v in pieces:
            left, top, w, h = v[:4]
            for n, (u, q) in enumerate(((left, top), (left, top + h), (left + w, top), (left + w, top + h))):
                s, t = v[4 + n * 2:6 + n * 2]
                if f in parts:
                    r = parts[f]; wmo, g = int(r['WMOID']), int(r['GroupNum']); p = place[wmo]; box = p['groups'][g]
                    used.setdefault((wmo, g), set()).add(page)
                    # A picture is 128 yards; they are counted from the lowest x and y of the part.
                    x, y = box[0] + (int(r['BlockX']) + s) * 128, box[1] + (int(r['BlockY']) + 1 - t) * 128
                    c, e = math.cos(p['turn']), math.sin(p['turn'])
                    east, south = p['east'] + c * y + e * x, p['south'] - e * y + c * x
                else: east, south = (tile[f][0] + s) * TILE, (tile[f][1] + t) * TILE
                a += [[east - ZERO, 1, 0], [south - ZERO, 0, 1]]; b += [u, q]
        k, cu, cv = solve(a, b)
        off = max(abs(sum(x * y for x, y in zip(r, (k, cu, cv))) - q) for r, q in zip(a, b)) / k
        assert off < 1, (iid, page, off)
        boxes.setdefault(iid, {})[page] = (cv / k, cu / k, (cv - H) / k, (cu - W) / k)
        print(iid, maps[iid]['MapName_lang'], page, f'{len(pieces)} pictures agree within {off:.2f} yd')
    if len(plans[iid]) > 1 and need:
        models[iid] = [(ZERO - p['south'], ZERO - p['east'], p['up'], p['turn'], [(used[wmo, g], p['groups'][g]) for w, g in sorted(used) if w == wmo]) for wmo, p in sorted(place.items())]
# How high the ground is, for the floors that are open land: 24 x 16 places over the plan, left to right, then down.
ground = {}
for iid in NEW:
    maid = None
    for page, b in boxes.get(iid, {}).items():
        if any(f in parts for f, _ in plans[iid][page - 1]): continue
        maid = maid or dict(chunks(get(int(maps[iid]['WdtFileDataID']))))['MAID']
        at = lambda edge: int((ZERO - edge) // TILE)
        sums = {}
        need = [struct.unpack_from('<I', maid, (y * 64 + x) * 32)[0] for y in range(at(b[0]), at(b[2]) + 1) for x in range(at(b[1]), at(b[3]) + 1)]
        for d in many([f for f in need if f]).values():
            for k, v in chunks(d or b''):
                if k != 'MCNK': continue
                x0, y0, z0 = struct.unpack_from('<3f', v, 0x68)
                for j, h in chunks(v[128:]):
                    if j != 'MCVT': continue
                    h = struct.unpack_from('<145f', h)
                    for row in range(9):
                        for col in range(9):
                            u, w = (b[1] - y0 + col * TILE / 128) / (b[1] - b[3]) * 24, (b[0] - x0 + row * TILE / 128) / (b[0] - b[2]) * 16
                            if 0 <= u < 24 and 0 <= w < 16: sums.setdefault((int(w), int(u)), []).append(z0 + h[row * 17 + col])
        mean = [[sum(q) / len(q) if (q := sums.get((w, u))) else None for u in range(24)] for w in range(16)]
        flat = [v for row in mean for v in row if v is not None]
        # Rooms of a building stand over empty, level land: that says nothing.
        if flat and max(flat) - min(flat) > 5: ground[iid, page] = [round(v if v is not None else sum(flat) / len(flat)) for row in mean for v in row]
pictures = sorted({f for iid in NEW for page in plans[iid] for f, _ in page if f in parts})
for f, d in many(pictures).items():
    size = struct.unpack_from('<II', d, 12)
    if size != (256, 256): small[f] = size

out = ['-- GENERATED by tools/build_places.py from the files of the game client: where the plans of the new dungeons and Scholomance lie.', '',
       'local _, ns = ...', '', '-- Borders of every floor in the game world: top, left, bottom, right (as in Markers.lua).', 'local boxes = {']
for iid, pages in boxes.items(): out.append(f'\t[{iid}] = {{ ' + ', '.join(f'[{p}] = {{ ' + ', '.join(map(num, b)) + ' }' for p, b in pages.items()) + ' },')
out += ['}', '', '-- How high the ground is on the floors that are open land: 24 x 16 places over the plan, left to right, then down.', 'local ground = {']
for (iid, page), v in ground.items(): out.append(f'\t{{ {iid}, {page}, {{ ' + ', '.join(map(str, v)) + ' } },')
out += ['}', 'for _, g in ipairs(ground) do ns.Dungeons[g[1]].pages[g[2]].ground = g[3] end', '',
        'for iid, list in pairs(boxes) do', '\tfor page, box in pairs(list) do ns.Dungeons[iid].pages[page].box = box end', 'end', '',
        '-- The rooms, to tell the floors apart. A building: x, y, z, how it is turned; its rooms: smallest and largest x, y, z, then the floors.', 'local buildings = {']
for iid, list in models.items():
    out.append(f'\t[{iid}] = {{')
    for x, y, z, turn, groups in list:
        out.append(f'\t\t{{ {num(x)}, {num(y)}, {num(z)}, {turn:.6f}, rooms = {{')
        out += ['\t\t\t{ ' + ', '.join(num(v) for v in box) + ', ' + ', '.join(map(str, sorted(pages))) + ' },' for pages, box in groups]
        out.append('\t\t} },')
    out.append('\t},')
out += ['}', 'for iid, list in pairs(buildings) do ns.Dungeons[iid].buildings = list end', '',
        '-- Floors without a plan in Dungeons.lua: the plan, as there.', 'local function Plan(page, tint, bosses, doors, pieces)',
        '\tpage.noart, page.tint, page.doors, page.pieces = nil, tint, doors, pieces',
        '\tfor i, b in ipairs(page.bosses) do b[2], b[3], b[5], b[6] = bosses[i][1], bosses[i][2], bosses[i][1], bosses[i][2] + 21 end', 'end']
for (iid, page), (pieces, bosses, doors) in made.items():
    spots = lambda l, n: '{ ' + ', '.join('{ ' + ', '.join(f'{v:.{n}f}' for v in q) + ' }' for q in l) + ' }'
    out.append(f'Plan(ns.Dungeons[{iid}].pages[{page}], {EXTRA[iid, page]["tint"]}, {spots(bosses, 1)}, {spots(doors, 4)}, {{')
    out += [f'\t{{ {f}, ' + ', '.join(f'{x:.4f}' for x in v) + ' },' for f, v in pieces] + ['})']
out += ['',
        '-- Pictures smaller than 256 x 256 show fewer yards, but the plan gives every picture the same room: they were stretched.',
        '-- { width, height }; the picture belongs in the lower left corner.', 'local small = {']
out += [f'\t[{f}] = {{ {w}, {h} }},' for f, (w, h) in small.items()]
out += ['}', 'for iid in pairs(boxes) do', '\tfor _, page in ipairs(ns.Dungeons[iid].pages) do', '\t\tfor _, c in ipairs(page.pieces or {}) do',
        '\t\t\tlocal s = small[c[1]]', '\t\t\tif s then', '\t\t\t\tfor i = 6, 12, 2 do c[i], c[i + 1] = c[i] * 256 / s[1], 1 - (1 - c[i + 1]) * 256 / s[2] end',
        '\t\t\tend', '\t\tend', '\tend', 'end', '']
open(OUT, 'w', encoding='utf8').write('\n'.join(out))
print('small pictures', len(small))
