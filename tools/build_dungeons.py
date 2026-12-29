"""Builds HdRMapMod/Dungeons.lua from DungeonPlanner's MIT data. Reads it as text/JSON only.
usage: python3 -I build.py <DungeonPlanner folder> <output.lua>"""
import json, re, glob, os, sys
R, OUT = sys.argv[1], sys.argv[2]
W, H = 1002.0, 668.0
def fl(d, n, k): return [f"{d}\\{n}{i}_" for i in range(1, k + 1)]
SM = lambda i: [f"ScarletMonastery\\ScarletMonastery{i}_"]
DM = lambda *a: [f"DireMaul\\DireMaul{i}_" for i in a]
# Map tile names in the game client (ForeverPlusPlus, MIT, through DungeonPlanner's Data/GameFiles.lua).
TILES = {
 'ragefire-chasm': fl('Ragefire','Ragefire',1), 'wailing-caverns': fl('WailingCaverns','WailingCaverns',1),
 'the-deadmines': fl('TheDeadmines','TheDeadmines',2), 'shadowfang-keep': fl('ShadowfangKeep','ShadowfangKeep',7),
 'the-stockade': fl('TheStockade','TheStockade',1), 'blackfathom-deeps': fl('BlackFathomDeeps','BlackFathomDeeps',3),
 'gnomeregan': fl('Gnomeregan','Gnomeregan',4), 'razorfen-kraul': fl('RazorfenKraul','RazorfenKraul',1),
 'razorfen-downs': fl('RazorfenDowns','RazorfenDowns',1), 'scarlet-monastery-graveyard': SM(1),
 'scarlet-monastery-library': SM(2), 'scarlet-monastery-armory': SM(3), 'scarlet-monastery-cathedral': SM(4),
 'uldaman': fl('Uldaman','Uldaman',2), 'zulfarrak': ['ZulFarrak\\ZulFarrak'], 'maraudon': fl('Maraudon','Maraudon',2),
 'temple-of-atalhakkar': fl('TheTempleOfAtalHakkar','TheTempleOfAtalHakkar',1), 'blackrock-depths': fl('BlackrockDepths','BlackrockDepths',2),
 'lower-blackrock-spire': fl('BlackrockSpire','BlackrockSpire',6), 'upper-blackrock-spire': fl('BlackrockSpire','BlackrockSpire',7),
 'dire-maul-east': DM(5,6), 'dire-maul-west': DM(2,3,4), 'dire-maul-north': DM(1),
 'stratholme-live': fl('Stratholme','Stratholme',2), 'stratholme-undead': fl('Stratholme','Stratholme',2),
 'molten-core': fl('MoltenCore','MoltenCore',1), 'blackwing-lair': fl('BlackwingLair','BlackwingLair',4),
 'onyxias-lair': fl('OnyxiasLair','OnyxiasLair',1), 'zulgurub': ['ZulGurub\\ZulGurub'],
 'ruins-of-ahnqiraj': ['RuinsofAhnQiraj\\RuinsofAhnQiraj'], 'temple-of-ahnqiraj': fl('AhnQiraj','AhnQiraj',3),
 'naxxramas': fl('Naxxramas','Naxxramas',6) }
NAMES = {189:'Scarlet Monastery', 229:'Blackrock Spire', 429:'Dire Maul', 329:'Stratholme'}
ORDER = ['scarlet-monastery-graveyard','scarlet-monastery-library','scarlet-monastery-armory','scarlet-monastery-cathedral',
         'dire-maul-east','dire-maul-west','dire-maul-north','lower-blackrock-spire','upper-blackrock-spire']
S = r'"((?:\\.|[^"\\])*)"'
un = lambda s: re.sub(r'\\(.)', r'\1', s)
q = lambda s: '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'
num = lambda v: ('%.4f' % v).rstrip('0').rstrip('.') if v else '0'

mini = {}
key = page = None
for line in open(R + '/Data/MinimapArtData.lua', encoding='utf8'):
    if m := re.match(r'\t(\w+) = \{', line): key = m[1]; mini[key] = {}
    elif m := re.match(r'\t\t\[(\d+)\] = \{ w = ([\d.]+), h = ([\d.]+)', line): page = mini[key][int(m[1])] = dict(w=float(m[2]), h=float(m[3]), p=[])
    elif key and page is not None and (m := re.match(r'\t+xf = \{(.*)\}', line)): page['xf'] = [float(v) for v in m[1].split(',')]
    elif key and page is not None and (m := re.match(r'\t+\{ ([\d., e+-]+) \},', line)):
        v = [float(x) for x in m[1].split(',')]; assert len(v) == 13; page['p'].append(v)

inst = {}
slugs = sorted((os.path.basename(p)[:-4] for p in glob.glob(R + '/Data/Plans/*.lua')), key=lambda s: (ORDER.index(s) if s in ORDER else 99, s))
missing = []
for slug in slugs:
    t = open(f'{R}/Data/Plans/{slug}.lua', encoding='utf8').read()
    iid = json.load(open(f'{R}/data-src/dungeons/{slug}.json'))['instanceMapID']
    name = un(re.search(r'instance = \{ name = ' + S, t)[1])
    D = inst.setdefault(iid, dict(name=NAMES.get(iid, name), pages=[], areas=[], n=0))
    floors = [un(m[1]) for m in re.finditer(r'\{ (?:uiMapID = \d+, )?name = ' + S, re.search(r'\n\tfloors = \{\n(.*?)\n\t\},', t, re.S)[1])]
    mk = re.sub(r'\W|^the-|^temple-of-(?=x)', '', slug.replace('the-', '', 1) if slug.startswith('the-') else slug)
    local = {}
    for i, fn in enumerate(floors, 1):
        if not fn: continue
        P = dict(name=fn, bosses=[], doors=[], fit=lambda x, y: (x, y))
        if slug in TILES:
            P['tiles'] = TILES[slug][i - 1]
            same = [n for n, o in enumerate(D['pages']) if o.get('tiles') == P['tiles']]
            if same: local[i] = same[0]; continue
        else:
            m = mini[mk].get(i)
            if not m:   # no picture of this floor in the game: positions on a plain background
                P['noart'] = True; print('no art', slug, i); local[i] = len(D['pages']); D['pages'].append(P); continue
            s = min(W / m['w'], H / m['h']); ox, oy = (W - m['w'] * s) / 2, (H - m['h'] * s) / 2
            a = m['xf']
            P['pieces'] = [[int(v[0]), ox + v[1] * s, oy + v[2] * s, v[3] * s, v[4] * s] + v[5:] for v in m['p']]
            P['fit'] = lambda x, y, a=a, m=m, s=s, ox=ox, oy=oy: ((ox + (a[0]*x + a[1]*y + a[2]) * m['w'] * s) / W, (oy + (a[3]*x + a[4]*y + a[5]) * m['h'] * s) / H)
        local[i] = len(D['pages']); D['pages'].append(P)
    for m in re.finditer(r'^\t\t\{ id = "m\d+", floor = (\d+), x = ([\d.]+), y = ([\d.]+), kind = "(boss|entrance)"(?:, label = ' + S + ')?', t, re.M):
        if int(m[1]) not in local: continue
        P = D['pages'][local[int(m[1])]]; x, y = P['fit'](float(m[2]), float(m[3]))
        if not (-0.01 <= x <= 1.01 and -0.01 <= y <= 1.01): print('outside', slug, m[5], x, y); continue
        if m[4] == 'entrance': P['doors'].append((x, y))
        else: D['n'] += 1; P['bosses'].append([D['n'], x, y, un(m[5] or '?')])
    if not any(P['bosses'] for P in D['pages']): missing.append(slug)
    sp = f'{R}/data-src/subzones/{slug}.json'
    if os.path.exists(sp):
        for a in json.load(open(sp))['areas']:
            at = []
            for p in a.get('at') or []:
                if p['floor'] in local:
                    x, y = D['pages'][local[p['floor']]]['fit'](p['x'], p['y']); at.append((local[p['floor']] + 1, x, y))
            if at: D['areas'].append((a.get('area'), a.get('hashes'), at))

def place(P):
    pins = [(b[1] * W, b[2] * H) for b in P['bosses']]
    used = [(x - 12, y - 12, x + 12, y + 12) for x, y in pins] + [(x*W - 12, y*H - 12, x*W + 12, y*H + 12) for x, y in P['doors']]
    for b, (px, py) in zip(P['bosses'], pins):
        w, h = 7.6 * (len(b[3]) + 3) + 4, 17; best = None
        for r in (0, 14, 28, 44, 62):
            for dx, dy in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (-1, 1), (1, -1), (-1, -1)):
                cx = min(max(px + dx * (w / 2 + 13) , w / 2 + 2), W - w / 2 - 2); cy = min(max(py + dy * (21 + r) + (r if not dy else 0), h / 2 + 2), H - h / 2 - 2)
                box = (cx - w/2, cy - h/2, cx + w/2, cy + h/2)
                over = sum(max(0, min(box[2], u[2]) - max(box[0], u[0])) * max(0, min(box[3], u[3]) - max(box[1], u[1])) for u in used)
                cost = over * 10 + r
                if best is None or cost < best[0]: best = (cost, cx, cy, box, over)
        b += [best[1], best[2]]; used.append(best[3]); P['over'] = P.get('over', 0) + best[4]

out = ['-- GENERATED by tools/build_dungeons.py from DungeonPlanner (MIT, https://github.com/xdk78/DungeonPlanner).',
 '-- Credits and licenses: LICENSES.txt. Pictures are the game\'s own files, drawn by the game; none is included here.',
 '-- Positions are approximate. Units: a 1002 x 668 canvas; doors and areas are 0..1 on it.', '',
 'local _, ns = ...', 'ns.Locales = { "enUS", "deDE", "esES", "esMX", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }', 'ns.Dungeons = {']
for iid, D in sorted(inst.items()):
    out.append(f'\t[{iid}] = {{ name = {q(D["name"])},\n\t\tpages = {{')
    for P in D['pages']:
        place(P)
        out.append(f'\t\t\t{{ name = {q(P["name"])},' + (f' tiles = {q(P["tiles"])},' if 'tiles' in P else '') + (' noart = true,' if 'noart' in P else ''))
        if 'pieces' in P:
            out.append('\t\t\t\tpieces = {'); out += ['\t\t\t\t\t{ ' + ', '.join([str(v[0])] + [num(x) for x in v[1:]]) + ' },' for v in P['pieces']]; out.append('\t\t\t\t},')
        out.append('\t\t\t\tbosses = {'); out += [f'\t\t\t\t\t{{ {b[0]}, {num(b[1]*W)}, {num(b[2]*H)}, {q(b[3])}, {num(b[4])}, {num(b[5])} }},' for b in P['bosses']]
        out.append('\t\t\t\t},\n\t\t\t\tdoors = { ' + ' '.join(f'{{ {num(x)}, {num(y)} }},' for x, y in P['doors']) + ' } },')
    out.append('\t\t},\n\t\tareas = {')
    for a, h, at in D['areas']:
        hs = '' if not h else ', h = { ' + ', '.join('{ ' + ', '.join(map(str, v)) + ' }' if isinstance(v, list) else str(v or 0) for v in h) + ' }'
        out.append('\t\t\t{ ' + (f'a = {a}, ' if a else '') + 'at = { ' + ' '.join(f'{{ {p}, {num(x)}, {num(y)} }},' for p, x, y in at) + ' }' + hs + ' },')
    out.append('\t\t} },')
out.append('}\n')
open(OUT, 'w', encoding='utf8').write('\n'.join(out))
print('instances', len(inst), 'pages', sum(len(D['pages']) for D in inst.values()), 'bosses', sum(D['n'] for D in inst.values()), 'areas', sum(len(D['areas']) for D in inst.values()), 'no bosses', missing)
print('label overlap', [(D['name'], P['name'], round(P['over'])) for D in inst.values() for P in D['pages'] if P.get('over', 0) > 1])
if len(sys.argv) > 3:
    from PIL import Image, ImageDraw, ImageFont
    f = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed.ttf', 14)
    for iid in map(int, sys.argv[3].split(',')):
        for i, P in enumerate(inst[iid]['pages'], 1):
            im = Image.new('RGB', (1002, 668), '#3a3020'); d = ImageDraw.Draw(im)
            for v in P.get('pieces', []): d.rectangle((v[1], v[2], v[1]+v[3], v[2]+v[4]), outline='#776644')
            for p, x, y in [t for a in inst[iid]['areas'] for t in a[2]]:
                if p == i: d.ellipse((x*W-6, y*H-6, x*W+6, y*H+6), outline='#42d0f6')
            for x, y in P['doors']: d.rectangle((x*W-8, y*H-8, x*W+8, y*H+8), fill='#40c060')
            for b in P['bosses']:
                d.ellipse((b[1]*W-11, b[2]*H-11, b[1]*W+11, b[2]*H+11), fill='#f6a24e'); d.text((b[1]*W, b[2]*H), str(b[0]), fill='black', font=f, anchor='mm'); d.text((b[4], b[5]), b[3], fill='white', font=f, anchor='mm')
            im.save(f'p{iid}-{i}.png')
