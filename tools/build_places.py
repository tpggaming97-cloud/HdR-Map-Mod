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

boxes, models, small = {}, {}, {}
for iid in NEW:
    maid = dict(chunks(get(int(maps[iid]['WdtFileDataID']))))['MAID']
    files = {(n % 64, n // 64): struct.unpack_from('<8I', maid, n * 32) for n in range(4096)}
    tile = {f[7]: at for at, f in files.items() if f[7]}
    need = {int(parts[f]['WMOID']) for page in plans[iid] for f, _ in page if f in parts}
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
pictures = sorted({f for iid in NEW for page in plans[iid] for f, _ in page if f in parts})
for f, d in many(pictures).items():
    size = struct.unpack_from('<II', d, 12)
    if size != (256, 256): small[f] = size

out = ['-- GENERATED by tools/build_places.py from the files of the game client: where the plans of the new dungeons and Scholomance lie.', '',
       'local _, ns = ...', '', '-- Borders of every floor in the game world: top, left, bottom, right (as in Markers.lua).', 'local boxes = {']
for iid, pages in boxes.items(): out.append(f'\t[{iid}] = {{ ' + ', '.join(f'[{p}] = {{ ' + ', '.join(map(num, b)) + ' }' for p, b in pages.items()) + ' },')
out += ['}', 'for iid, list in pairs(boxes) do', '\tfor page, box in pairs(list) do ns.Dungeons[iid].pages[page].box = box end', 'end', '',
        '-- The rooms, to tell the floors apart. A building: x, y, z, how it is turned; its rooms: smallest and largest x, y, z, then the floors.', 'local buildings = {']
for iid, list in models.items():
    out.append(f'\t[{iid}] = {{')
    for x, y, z, turn, groups in list:
        out.append(f'\t\t{{ {num(x)}, {num(y)}, {num(z)}, {turn:.6f}, rooms = {{')
        out += ['\t\t\t{ ' + ', '.join(num(v) for v in box) + ', ' + ', '.join(map(str, sorted(pages))) + ' },' for pages, box in groups]
        out.append('\t\t} },')
    out.append('\t},')
out += ['}', 'for iid, list in pairs(buildings) do ns.Dungeons[iid].buildings = list end', '',
        '-- Pictures smaller than 256 x 256 show fewer yards, but the plan gives every picture the same room: they were stretched.',
        '-- { width, height }; the picture belongs in the lower left corner.', 'local small = {']
out += [f'\t[{f}] = {{ {w}, {h} }},' for f, (w, h) in small.items()]
out += ['}', 'for iid in pairs(boxes) do', '\tfor _, page in ipairs(ns.Dungeons[iid].pages) do', '\t\tfor _, c in ipairs(page.pieces or {}) do',
        '\t\t\tlocal s = small[c[1]]', '\t\t\tif s then', '\t\t\t\tfor i = 6, 12, 2 do c[i], c[i + 1] = c[i] * 256 / s[1], 1 - (1 - c[i + 1]) * 256 / s[2] end',
        '\t\t\tend', '\t\tend', '\tend', 'end', '']
open(OUT, 'w', encoding='utf8').write('\n'.join(out))
print('small pictures', len(small))
