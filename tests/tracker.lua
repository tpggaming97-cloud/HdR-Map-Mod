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
local purse, ghost, fight = 5000, false, true
GetMoney = function() return purse end; UnitIsGhost = function() return ghost end; InCombatLockdown = function() return fight end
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
-- the clock waits for the first kill; a rat outside a fight is none
tick(60); fight = false; fire("PARTY_KILL", SECRET, SECRET); tick(); assert(win.clock.text == "0:00" and not run().start, win.clock.text)
fight = true; fire("PARTY_KILL", SECRET, SECRET); tick(5); assert(win.clock.text == "0:05", win.clock.text)
-- a won fight, a lost one, one called otherwise than on the plan, and one known only by who was in it
fire("ENCOUNTER_END", 3475, "Var'Taka", 1, 5, 0, {}); tick(); is("Var'Taka", "-")
fire("ENCOUNTER_END", 3475, "Var'Taka", 1, 5, 1, {}); fire("BOSS_KILL", 3475, "Var'Taka"); tick(); is("Var'Taka", "dead")
fire("ENCOUNTER_END", 3478, "Deathless Guardians", 1, 5, 1, {}); tick(); is("Deathless Marrow", "dead")
fire("ENCOUNTER_END", 9999, "?", 1, 5, 1, { { creatureID = 258905, creatureName = "x" } }); tick(); is("Zul'Alai", "dead")
fire("ENCOUNTER_END", SECRET, SECRET, 1, 5, 1, SECRET); tick()
assert(ns.Killed[1] and ns.Killed[2] and ns.Killed[4] and not ns.Killed[3], "the second monitor is told wrong")
-- XP, loot, money
fire("CHAT_MSG_COMBAT_XP_GAIN", "Drowned Thrall dies, you gain 1250 experience. (+120 exp Rested bonus)"); fire("CHAT_MSG_COMBAT_XP_GAIN", "Big One dies, you gain 1,000 experience.")
fire("CHAT_MSG_COMBAT_XP_GAIN", "You gain 900 experience."); fire("CHAT_MSG_COMBAT_XP_GAIN", SECRET)
fire("CHAT_MSG_LOOT", "You receive loot: |cff9d9d9d|Hitem:1::::|h[Old Boot]|h|r."); fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:2::::|h[Linen]|h|rx3.")
fire("CHAT_MSG_LOOT", "Someone receives loot: |Hitem:1::::|h[Old Boot]|h|r."); fire("CHAT_MSG_LOOT", "You receive loot: |Hitem:3::::|h[Late]|h|r.")
purse = purse + 10203; fire("PLAYER_MONEY"); tick()
-- a vendor, a repair, and a quest (its money is no loot) in both orders
fire("MERCHANT_SHOW"); purse = purse + 777; fire("PLAYER_MONEY"); purse = purse - 500; fire("PLAYER_MONEY"); fire("MERCHANT_CLOSED")
purse = purse + 300; fire("PLAYER_MONEY"); fire("QUEST_TURNED_IN", 1, 50, 300); fire("QUEST_TURNED_IN", 1, 50, 400); purse = purse + 400; fire("PLAYER_MONEY"); tick() prices["item:3"] = 1000; tick(2)
assert(run().xp == 2250, "xp " .. run().xp); assert(run().loot == 120 + 21 + 10203 + 1000, "loot " .. run().loot)
assert(win.xp.text:find("2,250$") and win.loot.text:gsub("|T.-UI%-(%a+)Icon.-|t", "%1") == "1Gold 13Silver 44Copper", win.loot.text)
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
local b = face("Captain Dreadrise"); b.scripts.OnEnter(b); assert(not b.scripts.OnClick, "a click changes something")
-- the last one dies: the clock stands still
fire("ENCOUNTER_END", 3476, "", 1, 5, 1, {}); tick(); assert(not win.done)
fire("ENCOUNTER_END", 3479, "", 1, 5, 1, {}); tick(); local stood = win.clock.text; tick(90); assert(win.done and win.clock.text == stood, "the clock runs on")
is("Primeval Elemental", "-"); fire("ENCOUNTER_END", 3511, "", 1, 5, 1, {}); tick(); assert(win.done and win.clock.text ~= stood, "one that can be walked past")
-- a short walk outside keeps the run; a long one, a reset of the dungeon and the button start a new one
local old = run(); iid = nil; tick(300); assert(not shown[win] and ns.Killed == nil); iid = 2970; tick(); assert(run() == old and shown[win]); is("Var'Taka", "dead")
-- done, left and back in: the next kill begins a new run; before the end it does not, nor after running back as a ghost
fire("CHAT_MSG_COMBAT_XP_GAIN", "A dies, you gain 5 experience."); tick(); assert(run() ~= old and run().xp == 5 and ns.Killed == run().dead and not next(ns.Killed))
old = run(); iid = nil; tick(); iid = 2970; tick(); fire("CHAT_MSG_COMBAT_XP_GAIN", "A dies, you gain 5 experience."); assert(run() == old and old.xp == 10)
fire("ENCOUNTER_END", 3475, "", 1, 5, 1, {})
-- reset: two clicks; leaving the button in between forgets the first
local reset = win.again; assert(reset.alpha ~= 0, "the button is hidden")
reset.scripts.OnClick(reset); tick(); assert(run() == old); reset.scripts.OnLeave(reset); reset.scripts.OnClick(reset); assert(run() == old)
reset.scripts.OnClick(reset); tick(); assert(run() ~= old and run().xp == 0 and win.clock.text == "0:00" and not next(ns.Killed)); old = run(); fire("PARTY_KILL"); tick()
-- the key: closes, stays closed after a walk, opens; outside it shows the last run, standing still
local key = function() HdRMapTrackerButton.scripts.OnClick(nil, "LeftButton", true); HdRMapTrackerButton.scripts.OnClick(nil, "LeftButton", false); tick() end
key(); assert(not shown[win]); iid = nil; tick(); assert(not shown[win]); iid = 2970; tick(); assert(run() == old and not shown[win]); key(); assert(shown[win])
iid = nil; tick(); assert(not shown[win]); key(); stood = win.clock.text; tick(50); assert(shown[win] and win.clock.text == stood and ns.Killed == nil); fire("CHAT_MSG_COMBAT_XP_GAIN", "A dies, you gain 5 experience."); assert(old.xp == 0)
key(); assert(not shown[win]); iid = 2970; tick(); assert(shown[win] and run() == old)
fire("ENCOUNTER_END", 3475, "", 1, 5, 1, {}); tick()
iid = nil; tick(); fire("CHAT_MSG_SYSTEM", "Place 2970 has been reset."); iid = 2970; tick(); assert(run() ~= old and not next(ns.Killed)); is("Var'Taka", "-")
old = run(); iid = nil; tick(5500); iid = 2970; tick(); assert(run() ~= old, "an old run is kept")
-- the example on the settings page touches nothing real
old = run(); iid = nil; tick(); ns.TrackerTry(true); tick(); assert(shown[win] and win.place.text == "The Drowned City" and ns.Killed == nil and run() == old, "the example")
is("Zul'Alai", "dead"); fire("CHAT_MSG_COMBAT_XP_GAIN", "A dies, you gain 5 experience."); ns.TrackerTry(false); tick(); assert(not shown[win] and run() == old and old.xp ~= 12480)
-- not by itself: only the key opens it
HdRMapModDB.noTracker, HdRMapModDB.run = true, nil; iid = 2970; tick(); assert(not shown[win] and run()); key(); assert(shown[win]); HdRMapModDB.noTracker = nil
-- the parts of Scarlet Monastery each have an end, and the clock goes on in the next
iid = 189; tick(); fire("PARTY_KILL"); tick(9); fire("ENCOUNTER_END", 9998, "Interrogator Vishas", 1, 5, 1, {}); tick(); assert(not win.done)
fire("ENCOUNTER_END", 9998, "Bloodmage Thalnos", 1, 5, 1, {}); tick(); assert(win.done); tick(9); fire("ENCOUNTER_END", 9998, "Houndmaster Loksey", 1, 5, 1, {}); tick(); assert(not win.done)
iid = 289; tick(); fire("PARTY_KILL"); fire("ENCOUNTER_END", 2805, "Kirtonos", 1, 5, 1, {}); fire("ENCOUNTER_END", 2810, "Ras Frostwhisperer", 1, 5, 1, {}); tick()
is("Kirtonos the Herald", "dead"); is("Ras Frostwhisper", "dead"); assert(not win.done); fire("ENCOUNTER_END", 2801, "Darkmaster Gandling", 1, 5, 1, {}); tick(); assert(win.done)
-- a boss that players call: shown once he is met, and he counts for nothing
assert(win.count.text:find("^3|") and win.count.text:find("/ 13|"), win.count.text); assert(not pcall(face, "Kormok"))
stood = win.clock.text; fire("ENCOUNTER_START", 3055, "Kormok", 1, 5); tick(); is("Kormok", "-"); fire("ENCOUNTER_END", 3055, "Kormok", 1, 5, 1, {}); tick(); is("Kormok", "dead")
assert(win.count.text:find("^3|") and win.clock.text == stood and ns.Killed[14])
-- every dungeon can be drawn, in every shape and look
for _, shape in ipairs({ "panel", "list", "bar" }) do for _, look in ipairs({ "hdr", "blizzard" }) do
  HdRMapModDB.trackerShape, HdRMapModDB.trackerLook = shape, look
  for id, d in pairs(ns.Dungeons) do iid = id; tick(1); assert(shown[win], d.name); assert(win.height > 50 and win.height < 720 and win.width > 200 and win.width < 1250, shape .. " " .. d.name .. " " .. win.width .. "x" .. win.height) end
end end
-- pulled to any width and height: it takes that size, or the smallest its faces fit in, and nothing sticks out or overlaps
HdRMapModDB.trackerLook = nil
for _, shape in ipairs({ "panel", "list", "bar" }) do
  HdRMapModDB.trackerShape = shape
  for _, v in ipairs({ { 200, 58 }, { 300, 600 }, { 900, 150 }, { 420, 420 }, { 1400, 1000 } }) do
    HdRMapModDB.trackerSize = { [shape] = v }
    for id, d in pairs(ns.Dungeons) do
      iid = id; tick(1); local what = shape .. " " .. d.name .. " " .. v[1] .. "x" .. v[2] .. " -> " .. win.width .. "x" .. win.height
      assert(win.width >= v[1] and win.height >= v[2], what)
      if v[1] == 1400 then assert(win.width == 1400 and win.height == 1000, what) end
      local box = {}
      for _, w in ipairs(G.all) do if w.o and shown[w] and w.at then
        local x, y = w.at[2], -w.at[3]
        assert(x >= 0 and y >= 0 and x + w.width <= win.width and y + w.height <= win.height, "sticks out: " .. what)
        for _, o in ipairs(box) do assert(x >= o[1] + o[3] or o[1] >= x + w.width or y >= o[2] + o[3] or o[2] >= y + w.width, "overlap: " .. what) end
        box[#box + 1] = { x, y, w.width }
      end end
      assert(#box > 0, "no faces measured")
    end
  end
end
HdRMapModDB.trackerSize = nil
iid, kind = 2970, "pvp"; tick(); assert(not shown[win], "in a battleground")
echo("tracker: ok, faces " .. models)
