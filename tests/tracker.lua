-- Plays a dungeon in front of the tracker. usage: luajit tracker.lua <addon folder>
local dir = arg[1]
local src = assert(io.open((arg[0]:gsub("tracker%.lua$", "menu.lua")))):read("*a")
-- the fake game of menu.lua, up to the first event
assert(loadstring(src:sub(1, src:find("local function event(e)", 1, true) - 1) .. "\nG = { ns = ns, shown = shown, all = all, at = function(t) now = t end, log = log, echo = echo }", "menu.lua"))(dir)
local ns, shown, echo = G.ns, G.shown, G.echo
local clock, iid, kind = 1000, 2970, "party"
time = function() return clock end
IsInInstance = function() return iid ~= nil, iid and kind or "none" end
GetInstanceInfo = function() return "Place " .. tostring(iid), kind, 1, "", 5, 0, false, iid end
local SECRET = {}
issecretvalue = function(v) return v == SECRET end
local units, prices, models, strange = {}, { ["item:1"] = 120, ["item:2"] = 7 }, 0, 0
UnitExists = function(u) return units[u] ~= nil end
UnitGUID = function(u) return units[u].guid end; UnitName = function(u) return units[u].name end
UnitClassification = function(u) return units[u].kind or "elite" end
UnitIsDead = function(u) return units[u].dead or false end; UnitPlayerControlled = function() return false end
C_Item = { GetItemInfo = function(i) local p = prices[i:match("^item:%d+")]; if p then return "x", i, 1, 1, 1, "", "", 1, "", 1, p end end }
SetPortraitTextureFromCreatureDisplayID = function(_, id) assert(type(id) == "number" and id > 0) models = models + 1 end
SetPortraitTexture = function(_, u) assert(units[u], "portrait of nobody") strange = strange + 1 end
HdRMapModDB = {}
local host = HdRMapTrackerHost
local function tick(s) for _ = 1, (s or 1) * 4 do clock = clock + 0.25; G.at(clock); host.scripts.OnUpdate(host, 0.25) end end
local function fire(...) host.scripts.OnEvent(host, ...) end
local function run() return HdRMapModDB.run end
local function face(name) for _, w in ipairs(G.all) do if w.o and w.o.name == name and shown[w] then return w end end error("no face: " .. name) end
local function state(name) local b = face(name) return shown[b.x] and "dead" or shown[b.edge] and "up" or "-" end
local function is(name, want) assert(state(name) == want, name .. " is " .. state(name) .. ", not " .. want) end

tick(2); local win = HdRMapTracker
assert(shown[win] and win.place.text == "Place 2970", "no window")
is("Zul'Alai", "-"); is("Umbra", "-")
-- a won fight, a lost one, one called otherwise than on the plan, and one known only by who was in it
fire("ENCOUNTER_END", 3475, "Var'Taka", 1, 5, 0, {}); tick(); is("Var'Taka", "-")
fire("ENCOUNTER_END", 3475, "Var'Taka", 1, 5, 1, {}); fire("BOSS_KILL", 3475, "Var'Taka"); tick(); is("Var'Taka", "dead")
fire("ENCOUNTER_END", 3478, "Deathless Guardians", 1, 5, 1, {}); tick(); is("Deathless Marrow", "dead")
fire("ENCOUNTER_END", 9999, "?", 1, 5, 1, { { creatureID = 258905, creatureName = "x" } }); tick(); is("Zul'Alai", "dead")
fire("ENCOUNTER_END", SECRET, SECRET, 1, 5, 1, SECRET); tick()
assert(ns.Killed[1] and ns.Killed[2] and ns.Killed[4] and not ns.Killed[3], "the second monitor is told wrong")
-- XP, loot, money
fire("CHAT_MSG_COMBAT_XP_GAIN", "Drowned Thrall dies, you gain 1250 experience. (+120 exp Rested bonus)")
fire("CHAT_MSG_COMBAT_XP_GAIN", "You gain 900 experience."); fire("CHAT_MSG_COMBAT_XP_GAIN", SECRET)
fire("CHAT_MSG_LOOT", "You receive loot: |cff9d9d9d|Hitem:1::::|h[Old Boot]|h|r."); fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:2::::|h[Linen]|h|rx3.")
fire("CHAT_MSG_LOOT", "Someone receives loot: |Hitem:1::::|h[Old Boot]|h|r."); fire("CHAT_MSG_LOOT", "You receive loot: |Hitem:3::::|h[Late]|h|r.")
fire("CHAT_MSG_MONEY", "You loot 1 Gold, 2 Silver, 3 Copper"); tick(); prices["item:3"] = 1000; tick(2)
assert(run().xp == 1250, "xp " .. run().xp); assert(run().loot == 120 + 21 + 10203 + 1000, "loot " .. run().loot)
assert(win.xp.text:find("1,250$") and win.loot.text:gsub("|T.-UI%-(%a+)Icon.-|t", "%1") == "1Gold 13Silver 44Copper", win.loot.text)
assert(win.count.text:find("^3|"), win.count.text)
-- rare ones: by name, by number, and when the game hides both
units.nameplate3 = { name = "Umbra", guid = SECRET, kind = "rareelite" }; tick(); is("Umbra", "up")
units.nameplate3.dead = true; tick(); is("Umbra", "dead"); units.nameplate3 = nil
units.target = { name = SECRET, guid = "Creature-0-1-2970-7-264177-0000ABCDEF", kind = "rareelite" }; tick(); is("Gill", "up")
units.target = { name = SECRET, guid = SECRET, kind = "elite" }; tick(); assert(not run().rare[0], "a common one taken for a rare one")
units.target = { name = SECRET, guid = SECRET, kind = "rareelite" }; tick(3); is("A rare monster", "up"); assert(strange == 1, "portrait drawn " .. strange .. " times")
units.target.dead = true; tick(); is("A rare monster", "dead"); units.target = nil
fire("CHAT_MSG_COMBAT_XP_GAIN", "\"Pyromancer\" Braxton dies, you gain 10 experience."); tick(); is("\"Pyromancer\" Braxton", "dead")
-- M, off, on, the right button
shown[WorldMapFrame] = true; tick(); assert(not shown[win], "over the map"); shown[WorldMapFrame] = false; tick(); assert(shown[win])
SlashCmdList.HDRMAPMOD("tracker"); tick(); assert(not shown[win]); SlashCmdList.HDRMAPMOD(" Tracker "); tick(); assert(shown[win])
local b = face("Captain Dreadrise"); b.scripts.OnEnter(b); b.scripts.OnClick(b, "RightButton"); tick(); is("Captain Dreadrise", "dead")
b.scripts.OnClick(b, "RightButton"); tick(); is("Captain Dreadrise", "-")
-- a short walk outside keeps the run; a long one, a reset of the dungeon and the button start a new one
local old = run(); iid = nil; tick(300); assert(not shown[win] and ns.Killed == nil); iid = 2970; tick(); assert(run() == old and shown[win]); is("Var'Taka", "dead")
iid = nil; tick(); fire("CHAT_MSG_SYSTEM", "Place 2970 has been reset."); iid = 2970; tick(); assert(run() ~= old and not next(ns.Killed)); is("Var'Taka", "-")
old = run(); iid = nil; tick(1900); iid = 2970; tick(); assert(run() ~= old, "an old run is kept")
-- the example on the settings page touches nothing real
old = run(); iid = nil; tick(); ns.TrackerTry(true); tick(); assert(shown[win] and win.place.text == "The Drowned City" and ns.Killed == nil and run() == old, "the example")
is("Zul'Alai", "dead"); fire("CHAT_MSG_COMBAT_XP_GAIN", "A dies, you gain 5 experience."); ns.TrackerTry(false); tick(); assert(not shown[win] and run() == old and old.xp ~= 12480)
-- every dungeon can be drawn, in every shape and look
for _, shape in ipairs({ "panel", "list", "bar" }) do for _, look in ipairs({ "hdr", "blizzard" }) do
  HdRMapModDB.trackerShape, HdRMapModDB.trackerLook = shape, look
  for id, d in pairs(ns.Dungeons) do iid = id; tick(1); assert(shown[win], d.name); assert(win.height > 50 and win.height < 720 and win.width > 200 and win.width < 1250, shape .. " " .. d.name .. " " .. win.width .. "x" .. win.height) end
end end
iid, kind = 2970, "pvp"; tick(); assert(not shown[win], "in a battleground")
echo("tracker: ok, faces " .. models)
