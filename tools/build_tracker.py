"""Makes HdRMap/Bosses.lua: what the tracker has to know. The game tells which fight was won by a number; here is the boss it belongs to.
Also the rare monsters of every dungeon, and the bosses of Scholomance, which has none on its plans.
usage: python3 build_tracker.py <DungeonEncounter.csv of the client, from wago.tools>"""
import csv, pathlib, re, sys
root = pathlib.Path(__file__).resolve().parent.parent / 'HdRMap'
# Rare monsters: { number of the creature, name }
RARES = {
    33: [(3872, "Deathsworn Captain")], 34: [(1720, "Bruegal Ironknuckle")], 36: [(3586, "Miner Johnson")],
    43: [(5912, "Deviate Faerie Dragon")], 47: [(4425, "Blind Hunter"), (4842, "Earthcaller Halmgar")],
    90: [(6228, "Dark Iron Ambassador")], 129: [(7354, "Ragglesnout")],
    189: [(6488, "Fallen Champion"), (6489, "Ironspine"), (6490, "Azshir the Sleepless")],
    209: [(10080, "Sandarr Dunereaver"), (10081, "Dustwraith"), (10082, "Zerillis")],
    229: [(9217, "Spirestone Lord Magus"), (9218, "Spirestone Battle Lord"), (9219, "Spirestone Butcher"), (9596, "Bannok Grimaxe"),
          (9718, "Ghok Bashguud"), (9736, "Quartermaster Zigris"), (10263, "Burning Felguard"), (10376, "Crystal Fang"), (10509, "Jed Runewatcher")],
    230: [(8923, "Panzor the Invincible")],
    329: [(10393, "Skul"), (10558, "Hearthsinger Forresten"), (10809, "Stonespine")], 349: [(12237, "Meshlok the Harvester")],
    429: [(11467, "Tsu'zee")],
    2970: [(260468, '"Pyromancer" Braxton'), (264172, "Umbra"), (264177, "Gill")], 2999: [(255699, "Lordaeron Captain")],
    3001: [(261993, "King Op")], 3039: [(262716, "Kroog")],
}
# Dungeons where a boss itself counts as rare for the game: there "a rare one" alone does not say who it is.
MIXED = {229, 230, 329, 2959}
# Fights the game calls by another name than the plans: fight = the bosses in it
OTHER = {2742: ["Sneed's Shredder / Sneed"], 2955: ["Dreamscythe", "Weaver"], 2957: ["Jammal'an the Prophet"],
    2958: ["Morphaz", "Hazzas"], 3478: ["Deathless Marrow"], 3337: ["Bandalar"], 3340: ["Sylvestris Dusksong"], 3451: ["Overlord Mugg"],
    3453: ["War Handler Ashka"], 3485: ["Ravus and Darlissa"], 3495: ["Magmatus"]}
SCHOLO = {"Kirtonos": ("Kirtonos the Herald", 10506), "Jandice Barov": (None, 10503), "Rattlegore": (None, 11622), "Marduk Blackpool": (None, 10433),
    "Vectus": (None, 10432), "Ras Frostwhisperer": ("Ras Frostwhisper", 10508), "Instructor Malicia": (None, 10505), "Doctor Theolen Krastinov": (None, 11261),
    "Lorekeeper Polkelt": (None, 10901), "The Ravenian": (None, 10507), "Lord Alexei Barov": (None, 10504), "Lady Illucia Barov": (None, 10502),
    "Darkmaster Gandling": (None, 1853)}

plans, here = {}, None
for l in open(root / 'Dungeons.lua', encoding='utf8'):
    if m := re.match(r'\t\[(\d+)\] = \{ name = "([^"]+)"', l): here = plans.setdefault(int(m[1]), {})
    elif m := re.match(r'\s*\{ (\d+), [\d.-]+, [\d.-]+, "([^"]+)"', l): here[m[2]] = int(m[1])
fights = {}
for r in csv.DictReader(open(sys.argv[1], encoding='utf8')): fights.setdefault(int(r['MapID']), {})[int(r['ID'])] = r['Name_lang']
boss_names = {n for p in plans.values() for n in p}
for iid, l in RARES.items():
    l[:] = [x for x in l if x[1] not in plans[iid]]          # already a boss on the plan
q = lambda s: '"' + s.replace('"', '\\"') + '"'
o = ["-- Made by tools/build_tracker.py, for Tracker.lua.", "local _, ns = ...",
     "-- [fight, as the game numbers it] = { the bosses in it }; below zero: a rare one, by its place in ns.Rares", "ns.Fights = {"]
used = set()
for iid in sorted(plans):
    low = {n.lower(): i for n, i in plans[iid].items()}
    rare = {n.lower(): -i for i, (_, n) in enumerate(RARES.get(iid, []), 1)}
    sch = {n.lower(): i for i, n in enumerate(SCHOLO, 1)} if iid == 289 else {}
    row = []
    for f, name in sorted(fights.get(iid, {}).items()):
        who = [low[n.lower()] for n in OTHER.get(f, []) if n.lower() in low] or [v for v in [low.get(name.lower()) or rare.get(name.lower()) or sch.get(name.lower())] if v]
        if f in OTHER and len(who) != len(OTHER[f]): print('not on the plan:', f, name, OTHER[f])
        if who: row.append(f'[{f}] = {{ {", ".join(map(str, who))} }}'); used |= {(iid, w) for w in who}
    if row: o.append('\t' + ', '.join(row) + ',')
o += ["}", "-- [dungeon] = { { number of the creature, name }, ... }; mixed: some of its bosses count as rare for the game too", "ns.Rares = {"]
for iid in sorted(RARES):
    if RARES[iid]: o.append(f'\t[{iid}] = {{ ' + ', '.join(f'{{ {i}, {q(n)} }}' for i, n in RARES[iid]) + (', mixed = true' if iid in MIXED else '') + ' },')
for iid in sorted(MIXED - set(k for k in RARES if RARES[k])): o.append(f'\t[{iid}] = {{ mixed = true }},')
o += ["}", "-- Bosses of a dungeon that has none on its plans", "ns.Unplanned = {", '\t[289] = { ' + ', '.join(f'{{ {i}, {q(n or k)} }}' for k, (n, i) in SCHOLO.items()) + ' },', "}"]
open(root / 'Bosses.lua', 'w', encoding='utf8', newline='\n').write('\n'.join(o) + '\n')
for iid in sorted(plans):
    left = [n for n, i in plans[iid].items() if (iid, i) not in used]
    if left: print(iid, 'no fight number, recognised by name:', left)
