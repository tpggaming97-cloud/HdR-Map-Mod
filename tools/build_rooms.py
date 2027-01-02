"""Builds HdRMap/Rooms.lua for the dungeons whose plans are drawn maps of the game (not put together from minimap pictures):
1. which room belongs to which floor, with its place in the world: the game's own map table names the rooms of every floor
   (UiMapAssignment: WMOGroupID), the files of the game say where they are (WDT, ADT: MODF, WMO: MOGI, MOGP);
2. which minimap pictures show those rooms and the land around them, and at what heights to draw them for each floor. Inside a
   building the minimap shows the rooms that are as high as the player, so one plan needs a few of these drawings.
Only numbers of the game client are used (Forever 1.60.1.71619 and, for the table, 3.4.3.54261, downloaded from wago.tools).
usage: python3 -I build_rooms.py <folder with Map.csv, WMOMinimapTexture.csv and UiMapAssignment.csv (3.4.3.54261)> <folder for downloads> <output.lua>
Rooms1602.lua, what the next version of the game changed: the same with its tables and its own folder for downloads, then: 1.60.2.71567 16002 429"""
import ast, collections, csv, math, os, re, struct, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
CSV, CACHE, OUT = sys.argv[1:4]
BUILD, BEFORE = sys.argv[4] if len(sys.argv) > 4 else '1.60.1.71619', '3.4.3.54261'
TILE, ZERO = 1600 / 3, 51200 / 3          # size of a terrain tile; the corner of the world, in yards
VIEW = 130                                # about how far the minimap shows indoors
MARKERS = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'build_markers.py'), encoding='utf8').read()
FLOORS = ast.literal_eval(re.search(r'^FLOORS = (\{.*?\]\s*\})', MARKERS, re.S | re.M)[1])
if len(sys.argv) > 6: FLOORS = {int(i): FLOORS[int(i)] for i in sys.argv[6:]}

def get(f, head=False, build=BUILD):
    p = f'{CACHE}/{f}' + ('.head' if head else '') + ('' if build == BUILD else '.' + build)
    if not os.path.exists(p):
        for _ in range(20):               # the site answers 429 when asked too often
            r = subprocess.run(['curl', '-sSf', '-L', '-m', '90', '-o', p + '.part', '--retry', '8', f'https://wago.tools/api/casc/{f}?version={build}'])
            if not r.returncode: break
        else: raise SystemExit(f'could not download {f}')
        if head: d = open(p + '.part', 'rb').read(200); open(p + '.part', 'wb').write(d)
        os.rename(p + '.part', p)
    return open(p, 'rb').read()
def many(fs, head=False, build=BUILD):
    with ThreadPoolExecutor(3) as t: return dict(zip(fs, t.map(lambda f: get(f, head, build), fs)))
def chunks(d):
    o = 0
    while o + 8 <= len(d):
        n = struct.unpack_from('<I', d, o + 4)[0]
        yield d[o:o + 4][::-1].decode('latin1'), d[o + 8:o + 8 + n]
        o += 8 + n
def table(name): return csv.DictReader(open(f'{CSV}/{name}.csv', encoding='utf8'))
num = lambda v: ('%.2f' % v).rstrip('0').rstrip('.').replace('-0', '0') if abs(v) < .005 else ('%.2f' % v).rstrip('0').rstrip('.')

maps = {int(r['ID']): r for r in table('Map')}
pictures = collections.defaultdict(list)
for r in table('WMOMinimapTexture'): pictures[int(r['WMOID'])].append(r)
floors = {m: (iid, page) for iid, v in reversed(FLOORS.items()) for page, m in reversed(list(enumerate(v, 1)))}
again = {iid: {page: FLOORS[iid].index(m) + 1 for page, m in enumerate(v, 1)} for iid, v in FLOORS.items()}
boxes, named = {}, collections.defaultdict(set)     # named[iid][room] = { (lowest height, page) }
for r in table('UiMapAssignment'):
    m = int(r['UiMapID'])
    if m not in floors or floors[m][0] != int(r['MapID']): continue
    iid, page = floors[m]
    b = tuple(float(r[f'Region_{i}']) for i in (3, 4, 0, 1))
    if abs(b[0]) > 19998: continue
    boxes[iid, page] = b
    named[iid, int(r['WMOGroupID'])].add((float(r['Region_2']), page))

def modf(v):
    for o in range(0, len(v), 64):
        f = struct.unpack_from('<II6f6fHHHH', v, o)
        yield f[0], f[2:8], (f[17] or 1024) / 1024 if f[14] & 4 else 1
def world(p, x, y): return p[0] + p[6] * (p[4] * x - p[5] * y), p[1] - p[6] * (p[4] * y + p[5] * x)   # a place in the model: x, y in the world

def placed(iid, build=BUILD):             # the terrain pictures and the models of a dungeon
    wdt = collections.defaultdict(bytes, chunks(get(int(maps[iid]['WdtFileDataID']), build=build)))
    files = [struct.unpack_from('<8I', wdt['MAID'], n * 32) for n in range(4096)] if wdt['MAID'] else []
    stand = {m[:2]: m for m in modf(wdt['MODF'])}
    for d in many([f[1] for f in files if f[1]], build=build).values():
        for k, v in chunks(d):
            if k == 'MODF': stand.update((m[:2], m) for m in modf(v))
    return [(f[7], n % 64, n // 64) for n, f in enumerate(files) if f[7]], stand
def numbers(c, build=BUILD):              # the numbers of the rooms of a model
    fs = struct.unpack_from(f'<{len(c["MOGI"]) // 32}I', c['GFID'])
    heads = many(list(fs), True, build)
    return [struct.unpack_from('<I', heads[f], 20 + 56)[0] for f in fs]
def same(a, b):                           # the share of the space of two rooms that they have in common
    v = lambda l, h: math.prod(max(0, q - p) for p, q in zip(l, h))
    both = v(map(max, a[:3], b[:3]), map(min, a[3:], b[3:]))
    return both / (v(a[:3], a[3:]) + v(b[:3], b[3:]) - both or 1)

result = {}
for iid in FLOORS:
    land, stand = placed(iid)
    earlier = None
    roots = many(sorted({m[0] for m in stand.values()}))
    buildings, seen = [], set()
    for root, at, scale in stand.values():
        c = dict(chunks(roots[root]))
        if 'GFID' not in c: continue
        wmo, n = struct.unpack_from('<I', c['MOHD'], 32)[0], len(c['MOGI']) // 32
        if n < 3 and wmo not in pictures: continue
        groups = [struct.unpack_from('<6f', c['MOGI'], o + 4) for o in range(0, n * 32, 32)]
        ids = numbers(c)
        if not any((iid, g) in named for g in ids):
            # A model that was saved anew has other numbers. The earlier one stood in the same place: the same room is the one that
            # fills the same space.
            earlier = earlier or placed(iid, BEFORE)[1]
            for other, there, _ in earlier.values():
                if max(abs(p - q) for p, q in zip(there, at)) > .1: continue
                d = dict(chunks(get(other, build=BEFORE)))
                was = [struct.unpack_from('<6f', d['MOGI'], o + 4) for o in range(0, len(d['MOGI']), 32)]
                if len(was) < 9 or struct.unpack_from('<I', d['MOHD'], 32)[0] == wmo: continue
                before = numbers(d, BEFORE)
                best = [max((same(g, w), k) for k, w in enumerate(was)) for g in groups]
                ids = [before[k] if v > .25 else 0 for v, k in best]
                print(iid, wmo, f'{n} rooms, {sum(v > .25 for v, _ in best)} known from before, {sum(v > .8 for v, _ in best)} unchanged')
        if not any((iid, g) in named for g in ids): continue
        # A building that is the whole world stands in its middle.
        place = (ZERO - at[2], ZERO - at[0], at[1]) if any(at[:3]) else (0, 0, 0)
        place += (math.radians(at[4]),)
        place += (math.cos(place[3]), math.sin(place[3]), scale)
        rooms = []
        for g, b in zip(ids, groups):
            cuts = sorted(named.get((iid, g), ()))
            for z in sorted({z for z, _ in cuts}):
                top = min([q for q, _ in cuts if q > z] or [1e9])
                lo, hi = max(b[2], (z - place[2]) / scale), min(b[5], (top - place[2]) / scale)
                if lo < hi: rooms.append(((*b[:2], lo, *b[3:5], hi), sorted({p for q, p in cuts if q == z})))
        pics = []
        for r in pictures[wmo]:
            g, f = int(r['GroupNum']), int(r['FileDataID'])
            if g < n: pics.append((f, groups[g], int(r['BlockX']) * 128, int(r['BlockY']) * 128))
        buildings.append((place, rooms, pics, wmo))
    result[iid] = buildings, land
need = sorted({p[0] for b, _ in result.values() for _, _, pics, _ in b for p in pics})
size = {f: struct.unpack_from('<II', d, 12) if len(d) > 20 else None for f, d in many(need).items()}

# What the minimap shows at a height, for choosing the heights to draw: rooms as rectangles in the world.
def shown(buildings):
    o = []
    for place, _, pics, _ in buildings:
        for b in {p[1] for p in pics}:
            c = [world(place, x, y) for x in (b[0], b[3]) for y in (b[1], b[4])]
            o.append((min(q[0] for q in c), min(q[1] for q in c), max(q[0] for q in c), max(q[1] for q in c), place[2] + place[6] * b[2], place[2] + place[6] * b[5]))
    return o
def heights(buildings, page, box):
    all_, spots = shown(buildings), []
    for place, rooms, _, _ in buildings:
        for b, pages in rooms:
            if page not in pages: continue
            for k, share in ((0, 3), (.35, 2), (.7, 1)):
                x, y = world(place, (b[0] + b[3]) / 2, (b[1] + b[4]) / 2)
                z = place[2] + place[6] * (b[2] + min(3, (b[5] - b[2]) / 2) + k * (b[5] - b[2]))
                spots.append((x, y, z, share * math.sqrt((b[3] - b[0]) * (b[4] - b[1]))))
    if not spots: return []
    sees = []
    for x, y, z, _ in spots:
        part = lambda r: max(0, min(r[2], x + VIEW) - max(r[0], x - VIEW)) * max(0, min(r[3], y + VIEW) - max(r[1], y - VIEW))
        sees.append([part(r) for r in all_])
    at = lambda z: [r[4] - 1 <= z <= r[5] + 1 for r in all_]
    tries = {round(s[2], 1): at(round(s[2], 1)) for s in spots}
    like = {}
    for z, on in tries.items():
        like[z] = []
        for s, see in zip(spots, sees):
            own = at(s[2])
            both, either = sum(v for v, a, b in zip(see, on, own) if a and b), sum(v for v, a, b in zip(see, on, own) if a or b)
            like[z].append(both / either if either else 0)
    have, got, total = [0] * len(spots), [], sum(s[3] for s in spots)
    while len(got) < 9:
        gain = {z: sum(s[3] * max(0, l - h) for s, l, h in zip(spots, v, have)) / total for z, v in like.items()}
        z = max(gain, key=gain.get)
        if gain[z] < .015: break
        got.append(z); have = [max(h, l) for h, l in zip(have, like[z])]
    return sorted(got), sum(s[3] * h for s, h in zip(spots, have)) / total

out = ['-- GENERATED by tools/build_rooms.py from the files of the game client: the rooms of the old dungeons and the minimap pictures of them.', '',
       'local _, ns = ...', '', '-- Buildings as in Places.lua: x, y, z, how it is turned; its rooms: smallest and largest x, y, z, then the floors.', 'local buildings = {']
for iid, (buildings, land) in result.items():
    if len(FLOORS[iid]) < 2: continue
    out.append(f'\t[{iid}] = {{')
    for p, rooms, _, _ in buildings:
        out.append(f'\t\t{{ {num(p[0])}, {num(p[1])}, {num(p[2])}, {p[3]:.6f}, rooms = {{')
        for b, pages in rooms:
            pages = [q for q, first in again[iid].items() if first in pages]
            out.append('\t\t\t{ ' + ', '.join(num(v * p[6]) for v in b) + ', ' + ', '.join(map(str, pages)) + ' },')
        out.append('\t\t} },')
    out.append('\t},')
out += ['}', 'for iid, list in pairs(buildings) do ns.Dungeons[iid].buildings = list end', '',
        '-- The minimap pictures. land: picture, column and row of the world. Then for every building: x, y, z, how it is turned, and its',
        '-- pictures, low ones first: picture, lowest x and y, width and height in yards, and from where to where its room reaches up.', 'local pictures = {']
used = {}
for iid, (buildings, land) in result.items():
    near = [b for (i, _), b in boxes.items() if i == iid]
    land = [t for t in land if any(ZERO - t[1] * TILE > b[3] and ZERO - (t[1] + 1) * TILE < b[1] and ZERO - t[2] * TILE > b[2] and ZERO - (t[2] + 1) * TILE < b[0] for b in near)]
    used[iid] = land
    out.append(f'\t[{iid}] = {{')
    if land: out.append('\t\tland = { ' + ', '.join('{ %d, %d, %d }' % t for t in land) + ' },')
    for p, _, pics, _ in buildings:
        rows = []
        for f, b, bx, by in pics:
            if not size[f]: continue
            w, h = size[f][0] / 2, size[f][1] / 2
            if b[0] + bx > b[3] or b[1] + by > b[4]: continue
            rows.append((b[5], f, b[0] + bx, b[1] + by, w, h, b[2]))
        out.append(f'\t\t{{ {num(p[0])}, {num(p[1])}, {num(p[2])}, {p[3]:.6f},')
        for z1, f, x, y, w, h, z0 in sorted(rows):
            out.append('\t\t\t{ %d, %s },' % (f, ', '.join(num(v * p[6]) for v in (x, y, w, h, z0, z1))))
        out.append('\t\t},')
    out.append('\t},')
out += ['}', 'for iid, list in pairs(pictures) do ns.Dungeons[iid].pictures = list end', '',
        '-- What to draw for a floor: "land" and the heights.', 'local slices = {']
for iid, (buildings, land) in result.items():
    line = []
    for page, first in again[iid].items():
        b = boxes[iid, first]; got = heights(buildings, first, b)
        here = [t for t in used[iid] if ZERO - t[1] * TILE > b[3] and ZERO - (t[1] + 1) * TILE < b[1] and ZERO - t[2] * TILE > b[2] and ZERO - (t[2] + 1) * TILE < b[0]]
        z, fit = got if got else ([], 0)
        if here: z = ['"land"'] + z[:8]
        line.append('{ ' + ', '.join(q if isinstance(q, str) else num(q) for q in z) + ' }')
        print(iid, maps[iid]['MapName_lang'], page, 'size %d x %d' % (b[1] - b[3], b[0] - b[2]), 'heights', z, 'fit %.2f' % fit)
    out.append(f'\t[{iid}] = {{ ' + ', '.join(line) + ' },')
out += ['}', 'for iid, list in pairs(slices) do', '\tfor page, s in ipairs(list) do ns.Dungeons[iid].pages[page].slices = s end', 'end', '']
if len(sys.argv) > 5: out.insert(out.index('local _, ns = ...') + 1, f'if (GetBuildInfo and select(4, GetBuildInfo()) or 0) < {int(sys.argv[5])} then return end')
open(OUT, 'w', encoding='utf8').write('\n'.join(out))
