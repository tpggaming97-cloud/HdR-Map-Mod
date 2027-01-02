-- The addon without DungeonJournal, with a made-up live position. usage: luajit own.lua <addon folder>
local dir = arg[1]
local src = assert(io.open((arg[0]:gsub("own%.lua$", "sim.lua")))):read("*a")
-- the fake game of sim.lua, up to the first run
local head = src:sub(1, src:find('print("hash"', 1, true) - 1)
head = head:gsub('for _, f in ipairs%({ "Dungeons.lua", "Markers.lua", "Position.lua", "HdRMap.lua" }%) do', function()
  return [[IsAltKeyDown = function() return true end; GetCursorPosition = function() return cursor[1], cursor[2] end
for _, f in ipairs({ "Dungeons.lua", "Markers.lua", "Position.lua", "HdRMap.lua" }) do]] end)
head = head:gsub("dump%(tag%) end end", "dump(tag); count = (count or 0) + 1 end end")
local body = [[
local live, calls = nil, { start = 0, stop = 0 }
local on = false
ns.Live.Available = function() return true end; ns.Live.Running = function() return on end
ns.Live.Start = function() if not on then calls.start = calls.start + 1 end on = true end
ns.Live.Stop = function() if on then calls.stop = calls.stop + 1 end on = false end
ns.Live.Get = function() if live and on then return live[1], live[2], live[3], live.old end end; ns.Live.Status = function() return "fine" end
assert(ns.Dungeons[36].pages[1].box, "Markers.lua gives no borders")
ns.Dungeons[36].pages[1].box, ns.Dungeons[36].pages[2].box = { 100, 200, -200, -250 }, { 0, 0, -300, -450 }
print = (function(p) return function(...) local a = ... if type(a) == "string" and a:find("HdR Map") then said = (said or "") .. a .. "\n" end return p(...) end end)(print)
local cover = frames.HdRMapPlan
inst, iid, open = true, 36, false; strip.scripts.OnEvent(strip, "PLAYER_ENTERING_WORLD")
run("A-searching", 3); assert(on, "not started in a dungeon")
live = { -50, -25, 0 }; run("B-exact", 3)
run("C-wait", 30); run("C-picture", 30); assert(not shown[cover], "the plan is left on the screen")
run("D-after", 60); assert(HdRMapModDB.photos["36:1"], "no picture")
live.old = true; run("E-old", 2); live.old = nil
live = { -50, 190, 0 }; run("F-walked", 3)
live = { -250, -400, 0 }; run("G-other-floor", 3)
run("G-picture", 80); combat = true; live = nil; run("H-lost", 3); combat = false
live = { -50, -25, 0 }; run("I-back", 3)
open = true; run("J-M", 30); assert(shown[cover], "no plan on M"); open = false; run("J-closed", 2); assert(not shown[cover])
SlashCmdList.HDRMAPMOD("small"); run("K-small", 2); assert(shown[cover], "no small map"); SlashCmdList.HDRMAPMOD("small"); run("K-small", 2); assert(not shown[cover], "small map stays")
SlashCmdList.HDRMAPMOD("status")
-- a new dungeon without a map in the game: two places shown by the player
iid = 2970; live = { -13500, 2700, 0 }; combat = true; run("L-new", 3); open = true; run("L-new", 2)
local c; for _, f in ipairs(frames) do if f.scripts and f.scripts.OnMouseUp then c = f end end
cursor = { 100 + 600 * 0.25, 50 + 400 * 0.75 }; c.scripts.OnMouseUp(c, "LeftButton"); run("M-one-place", 2)
live = { -13600, 2600, 0 }; run("M-one-place", 2); cursor = { 100 + 600 * 0.45, 50 + 400 * 0.45 }; c.scripts.OnMouseUp(c, "LeftButton"); run("N-two-places", 2)
live = { -13550, 2650, 0 }; run("O-between", 2); open, combat = false, false
-- leaving, switching off
inst = false; strip.scripts.OnEvent(strip, "PLAYER_ENTERING_WORLD"); run("P-out", 60); assert(not on, "still tracking outside")
inst, iid = true, 36; strip.scripts.OnEvent(strip, "PLAYER_ENTERING_WORLD"); run("Q-in", 2); assert(on); SlashCmdList.HDRMAPMOD("off"); assert(not on, "off still tracks"); SlashCmdList.HDRMAPMOD("on")
-- DungeonJournal is there: it does the work, unless its live position is switched off
ForeverDungeonJournal_NS = { IsWorldMapOverlayAttached = function() return false end }; ForeverDungeonJournalDB = { smallMap = { on = false } }
run("R-journal", 2); assert(not on, "both track"); ForeverDungeonJournalDB.livePositionOff = true; run("S-journal-off", 2); assert(on, "nobody tracks")
print("DungeonJournal and our own position do not meet: ok")
]]
assert(load and loadstring(head .. body, "=own"))(dir)
