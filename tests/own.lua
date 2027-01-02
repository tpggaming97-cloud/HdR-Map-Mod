-- The addon without DungeonJournal, with a made-up live position. usage: luajit own.lua <addon folder>
local dir = arg[1]
local src = assert(io.open((arg[0]:gsub("own%.lua$", "sim.lua")))):read("*a")
-- the fake game of sim.lua, up to the first run
local head = src:sub(1, src:find('print("hash"', 1, true) - 1)
head = head:gsub('for _, f in ipairs%({ "Dungeons.lua", "Markers.lua", "Places.lua", "Rooms.lua", "Faces.lua", "Position.lua", "HdRMap.lua" }%) do', function()
  return [[IsAltKeyDown = function() return true end; GetCursorPosition = function() return cursor[1], cursor[2] end
for _, f in ipairs({ "Dungeons.lua", "Markers.lua", "Places.lua", "Rooms.lua", "Faces.lua", "Position.lua", "HdRMap.lua" }) do]] end)
head = head:gsub("dump%(tag%) end end", "dump(tag); count = (count or 0) + 1 end end")
local body = [[
time, date = os.time, os.date
local live, calls = nil, { start = 0, stop = 0 }
local on = false
ns.Live.Available = function() return true end; ns.Live.Running = function() return on end
ns.Live.Start = function(list, from) began = { list, from }; if not on then calls.start = calls.start + 1 end on = true end
ns.Live.Stop = function() if on then calls.stop = calls.stop + 1 end on = false end
ns.Live.Get = function() if live and on then return live[1], live[2], live[3], live.old end end; ns.Live.Status = function() return "fine" end
assert(ns.Dungeons[36].pages[1].box, "Markers.lua gives no borders")
ns.Dungeons[36].buildings = nil
ns.Dungeons[36].pages[1].box, ns.Dungeons[36].pages[2].box = { 100, 200, -200, -250 }, { 0, 0, -300, -450 }
print = (function(p) return function(...) local a = ... if type(a) == "string" and a:find("HdR Map") then said = (said or "") .. a .. "\n" end return p(...) end end)(print)
local cover = frames.HdRMapPlan
inst, iid, open = true, 36, false; strip.scripts.OnEvent(strip, "PLAYER_ENTERING_WORLD")
run("A-searching", 3); assert(on, "not started in a dungeon")
live = { -50, -25, 0 }; run("B-exact", 3)
run("C-wait", 30); run("C-picture", 65); assert(not shown[cover], "the plan is left on the screen")
run("D-after", 60); assert(HdRMapModDB.photos["36:1"] and HdRMapModDB.photos["r36:1"], "no picture")
live.old = true; run("E-old", 2)
live.old = nil
live = { -50, 190, 0 }; run("F-walked", 3)
live = { -250, -400, 0 }; run("G-other-floor", 3)
run("G-picture", 80); combat = true; live = nil; run("H-lost", 3); combat = false
live = { -50, -25, 0 }; run("I-back", 3)
open = true; run("J-M", 30); assert(shown[cover], "no plan on M"); open = false; run("J-closed", 2); assert(not shown[cover])
SlashCmdList.HDRMAPMOD("small"); run("K-small", 2); assert(shown[cover], "no small map"); SlashCmdList.HDRMAPMOD("small"); run("K-small", 2); assert(not shown[cover], "small map stays")
SlashCmdList.HDRMAPMOD("status")
-- a new dungeon: the picture's borders come from Places.lua, and the player can still put it right
iid = 2970; live = { -13500, 2700, 0 }; combat = true; run("L-new", 3); open = true; run("L-new", 2)
local c; for _, f in ipairs(frames) do if f.scripts and f.scripts.OnMouseUp then c = f end end
cursor = { 100 + 600 * 0.25, 50 + 400 * 0.75 }; c.scripts.OnMouseUp(c, "LeftButton"); run("M-one-place", 2)
live = { -13600, 2600, 0 }; run("M-one-place", 2); cursor = { 100 + 600 * 0.45, 50 + 400 * 0.45 }; c.scripts.OnMouseUp(c, "LeftButton"); run("N-two-places", 2)
live = { -13550, 2650, 0 }; run("O-between", 2); open = false
local function find(f, name, seen)
  seen = seen or {}; if seen[f] then return end; seen[f] = true
  for i = 1, 250 do
    local n, v = debug.getupvalue(f, i); if not n then return end
    if n == name then return v end
    if type(v) == "function" then local r = find(v, name, seen); if r then return r end end
  end
end
local state = assert(find(strip.scripts.OnUpdate, "state"))
do  -- the window hears where the minimap is, only where it has a picture to compare it with
  local iidWas, liveWas = iid, live
  Minimap = frames.HdRMapPlan and setmetatable({ IsVisible = function() return true end, GetZoom = function() return 0 end }, { __index = frames.HdRMapPlan })
  local photos = HdRMapModDB.photos
  iid = 36; live = { -50, -25, 0 }; HdRMapModDB.photos = {}; run("mini-old", 2); assert(not state.mini, "minimap sent for a drawn plan")
  HdRMapModDB.photos = photos; run("mini-old", 2); assert(state.mini, "minimap not sent though the drawing for it was photographed")
  assert(state.floor == nil or state.map2 == 36 and state.floorHigh == 600 and state.planHigh == 600, "wrong floor sent")
  iid = 2970; live = { -13500, 2700, 0 }; run("mini-new", 2); assert(state.mini and state.liveW == 297 and state.liveH > 50, "minimap not sent")
  live = nil; run("mini-lost", 2); assert(state.mini and not state.hasPos, "minimap not sent without a position")
  Minimap = nil; iid, live = iidWas, liveWas; run("mini-gone", 2); assert(not state.mini)
end
do  -- reckoned, and off the plan: the point stays at the border
  local iidWas, liveWas = iid, live
  iid = 36; live = { -50, -25, 0 }; run("reckon", 2); live = { -50, 260, 0, old = true }; run("reckon", 2)
  assert(state.hasPos and state.x == 0, "a reckoned point off the plan is gone"); iid, live = iidWas, liveWas
end
-- the floors of the new dungeons: known places of Scholomance, then every room's middle
local function floor(want, x, y, z)
  live = { x, y, z }; run("floor", 1)
  assert(state.page == want and state.hasPos, ("floor %s, not %s, at %s %s %s in %s"):format(tostring(state.page), want, x, y, z, iid))
end
do
  iid = 289; floor(1, 196.4, 127, 134.9); floor(3, 180.7, -5.4, 75.5)
  iid = 2981; floor(1, -5000, 4700, 1150); floor(2, -4900, 4500, 400); floor(4, -4800, 14300, 1000)
  local rooms = 0
  for id, d in pairs(ns.Dungeons) do for _, b in ipairs(d.buildings or {}) do for _, r in ipairs(b.rooms) do
    local x, y, c, e = (r[1] + r[4]) / 2, (r[2] + r[5]) / 2, math.cos(b[4]), math.sin(b[4])
    iid = id; live = { b[1] - (c * x - e * y), b[2] - (c * y + e * x), b[3] + (r[3] + r[6]) / 2 }; run("room", 2)
    local found; for i = 7, #r do found = found or r[i] == state.page end
    rooms = rooms + 1; if not found then print("another floor in the middle of a room", id, r[7], state.page, r[1], r[2]) end
    assert(state.hasPos, "no point in a room of " .. id)
  end end end
  print("rooms: " .. rooms)
end
combat = false
-- leaving, switching off
inst = false; strip.scripts.OnEvent(strip, "PLAYER_ENTERING_WORLD"); run("P-out", 60); assert(not on, "still tracking outside")
inst, iid = true, 36; strip.scripts.OnEvent(strip, "PLAYER_ENTERING_WORLD"); local cameIn = HdRMapModDB.entries["36"][1]; run("Q-in", 2); assert(on); assert(began[2] and began[2][1] == cameIn, "does not start where we came in last time"); SlashCmdList.HDRMAPMOD("off"); assert(not on, "off still tracks"); SlashCmdList.HDRMAPMOD("on")
-- DungeonJournal is there: it does the work, unless its live position is switched off
ForeverDungeonJournal_NS = { IsWorldMapOverlayAttached = function() return false end }; ForeverDungeonJournalDB = { smallMap = { on = false } }
run("R-journal", 2); assert(not on, "both track"); ForeverDungeonJournalDB.livePositionOff = true; run("S-journal-off", 2); assert(on, "nobody tracks")
assert(#HdRMapModDB.trace > 5 and HdRMapModDB.trace[#HdRMapModDB.trace]:find("measured"), "no trace")
-- DungeonJournal is there but shows no position: after a while we do it, and its own tracking stops until we leave
do
  local dj, changed = ForeverDungeonJournal_NS, 0; ForeverDungeonJournalDB.livePositionOff = nil
  local function off() return ForeverDungeonJournalDB.livePositionOff == true end
  dj.LivePositionOff = off; dj.DungeonPosLiveChanged = function() changed = changed + 1 end
  run("T-wait", 50); assert(not on, "taken over too early")
  live = { -50, -25, 0 }; run("T-take", 80); assert(on and state.hasPos and dj.LivePositionOff() and changed == 1, "not taken over")
  assert(not ForeverDungeonJournalDB.livePositionOff, "its settings were changed")
  inst = false; strip.scripts.OnEvent(strip, "PLAYER_ENTERING_WORLD"); run("T-out", 60)
  assert(not on and dj.LivePositionOff == off and changed == 2, "not given back")
  inst = true; strip.scripts.OnEvent(strip, "PLAYER_ENTERING_WORLD"); run("T-again", 30); assert(not on, "taken over at once")
end
-- the game closes its arrow to addons (1.60.2): every floor gets its pictures and the window finds us by the minimap alone
do
  inst = false; strip.scripts.OnEvent(strip, "PLAYER_ENTERING_WORLD"); run("U-out", 60)
  ForeverDungeonJournal_NS = nil; live, combat, open = nil, false, false
  ns.Live.Available = function() return false end; ns.Live.Start = function() error("started") end
  HdRMapModDB.photos = {}; HdRMapModDB.trace = nil; sub = ""
  Minimap = setmetatable({ IsVisible = function() return true end, GetZoom = function() return 0 end }, { __index = frames.HdRMapPlan })
  for _, id in ipairs({ 389, 36, 2970 }) do
    inst, iid = false, id; run("U-out", 60); inst = true; strip.scripts.OnEvent(strip, "PLAYER_ENTERING_WORLD")
    run("U-photo", 200)
    local key = id .. ":" .. state.page
    assert(HdRMapModDB.photos[key], "no picture of " .. key); assert(not ns.Dungeons[id].pages[state.page].slices or HdRMapModDB.photos["r" .. key], "no sheet of " .. key)
    assert(state.mini, "minimap not sent in " .. id)
  end
  SlashCmdList.HDRMAPMOD("status")
  print("without the arrow, by the minimap alone: ok")
end
print("DungeonJournal and our own position do not meet: ok")
do  -- the faces of the bosses: asked from the game once, then the plan is photographed with them
  local model, drawnLooks, was = nil, {}, CreateFrame
  CreateFrame = function(kind, ...) local f = was(kind, ...); if kind == "PlayerModel" then model = f
    rawset(f, "SetCreature", function(_, id) local from = T; f.look = function() return T - from > 1 and id or f.before or 0 end; f.id = id end); rawset(f, "ClearModel", function() f.id = nil end); rawset(f, "GetDisplayInfo", function() local id = f.look and f.look() or f.unit or 0; if id ~= 0 then f.before = id end return id ~= 258924 and id % 1000 or 0 end); rawset(f, "SetUnit", function() f.unit = 7777 end) end return f end
  SetPortraitTextureFromCreatureDisplayID = function(t, look) assert(t and look > 0); drawnLooks[look] = true end
  UnitName = function() return "Nobody" end
  HdRMapModDB.photos = { ["2970:1"] = true, ["r2970:1"] = true }; HdRMapModDB.look, HdRMapModDB.faces = nil, nil
  iid = 2970; live = nil; combat = false; open = false; run("faces", 160)
  local n = 0; for _ in pairs(HdRMapModDB.faces) do n = n + 1 end
  local two = {}; for _, v in pairs(HdRMapModDB.faces) do assert(not two[v], "two bosses with one face"); two[v] = true end
  assert(n == 5 and HdRMapModDB.faces["2970:1"] == 905 and not HdRMapModDB.faces["2970:2"], "faces learned " .. n)
  assert(drawnLooks[905] and drawnLooks[42], "faces not drawn"); assert(HdRMapModDB.photos["2970:1"] and HdRMapModDB.photos.f2970, "no new pictures")
  UnitName = function() return "Var'Taka" end; run("faces", 160)
  assert(HdRMapModDB.faces["2970:2"] == 777 and HdRMapModDB.photos.f2970, "not learned from the target")
  SlashCmdList.HDRMAPMOD("names"); assert(HdRMapModDB.noNames and HdRMapModDB.photos["2970:1"]); SlashCmdList.HDRMAPMOD("names"); assert(not HdRMapModDB.noNames); CreateFrame = was
  ns.Killed = { [1] = true, [3] = true }; run("killed", 3); ns.Killed = nil
  print("faces of the bosses: ok")
end
]]
assert(loadstring(head .. body, "=own"))(dir)
