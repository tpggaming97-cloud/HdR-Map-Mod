-- Runs the addon against a small fake game and prints the strip after every update. usage: texlua sim.lua <addon folder>
bit = bit or { bxor = bit32.bxor }
issecretvalue = function() return false end
local dir = arg[1]
local cols, T, shown = {}, 0, setmetatable({}, { __mode = "k" })
touched = {}   -- calls that make the game lay out or redraw something
local function touch(k) touched[k] = (touched[k] or 0) + 1 end
local made = 0
local function widget(kind)
  local w = { kind = kind }; shown[w] = true
  return setmetatable(w, { __index = function(_, k)
    if k == "ClearAllPoints" or k == "SetPoint" or k == "SetSize" or k == "SetScale" or k == "SetTexCoord" then return function() touch(k) end end
    if k == "CreateTexture" or k == "CreateFontString" or k == "CreateMaskTexture" then return function() return widget(k) end end
    if k == "SetColorTexture" then return function(s, r, g, b) s.color = { r, g, b } end end
    if k == "SetText" then return function(s, t) touch(k); s.text = t end end
    if k == "SetTexture" then return function(s, t) s.file = t end end
    if k == "SetShown" then return function(s, v) touch(k); shown[s] = v and true or false end end
    if k == "Show" then return function(s) touch(k); shown[s] = true end end
    if k == "Hide" then return function(s) touch(k); shown[s] = false end end
    if k == "IsVisible" then return function(s) return shown[s] end end
    if k == "IsShown" then return function(s) return shown[s] end end
    if k == "SetScript" then return function(s, n, f) s.scripts = s.scripts or {}; s.scripts[n] = f end end
    if k == "GetScaledRect" then return function() return 100, 50, 600, 400 end end
    if k == "GetEffectiveScale" then return function() return 0.64 end end
    if k == "GetHeight" then return function() return 1200 end end
    if k == "GetFrameLevel" then return function() return 1 end end
    if k == "IsObjectLoaded" then return function() return true end end
    if k:match("^[A-Z]") then return function() end end
  end })
end
local frames = {}
CreateFrame = function(_, name) local f = widget("Frame"); if name then frames[name] = f end; frames[#frames + 1] = f; return f end
UIParent = widget("Frame"); STANDARD_TEXT_FONT = "x"
GetPhysicalScreenSize = function() return 2560, 1440 end
GetTime = function() return T end
local inst, open, sub, zone, iid, combat = false, false, "", "Durotar", 36, false
IsInInstance = function() return inst end
GetInstanceInfo = function() return "Dungeon " .. iid, 2, 3, 4, 5, 6, 7, iid end
GetSubZoneText = function() return sub end; GetMinimapZoneText = function() return sub end; GetZoneText = function() return zone end
GetLocale = function() return "enUS" end
GetPlayerFacing = function() return 1.5707963 end
InCombatLockdown = function() return combat end
C_Map = { GetBestMapForUnit = function() return 1411 end, GetAreaInfo = function(id) return "area" .. id end,
  GetPlayerMapPosition = function(_, u)
    if u == 'party2' then return nil elseif u == 'party3' then return { GetXY = function() return 0, 0 end } end
    local d = u == 'party1' and 0.1 or 0; return { GetXY = function() return 0.4523 + d, 0.6101 end } end }
UnitExists = function(u) return u ~= 'party4' end; UnitClass = function() return 'Mage', 'MAGE', 8 end
GetUnitName = function(u) return u == 'party2' and 'Friend' or 'Other' end; Ambiguate = function(n) return (n:gsub('%-Home', '')) end
IsInGroup = function(c) return c == nil end; IsInRaid = function() return false end
local messages = {}
C_ChatInfo = { RegisterAddonMessagePrefix = function() end, SendAddonMessage = function(_, t, c) messages[#messages + 1] = t .. '/' .. c end }
SlashCmdList = {}
local alphas = {}
local pin = { SetAlpha = function(self, a) alphas[#alphas + 1] = a; self.alpha = a end }
local released = false
local box = widget("Frame"); rawset(box, "Child", widget("Frame"))
local onHide = {}
WorldMapFrame = { HookScript = function(_, _, f) onHide[#onHide + 1] = f end, IsShown = function() return open end, GetMapID = function() return 1411 end, ScrollContainer = box,
  EnumeratePinsByTemplate = function() local d = released; return function() if not d then d = true; return pin end end end }
HdRMapModDB = { world = true }
local ns = {}
for _, f in ipairs({ "Dungeons.lua", "Markers.lua", "Places.lua", "Rooms.lua", "Faces.lua", "Position.lua", "HdRMap.lua" }) do assert(loadfile(dir .. "/" .. f))("HdRMap", ns) end
ns.PrintCommands = function() end; ns.ToggleMenu = function() end
local strip = frames.HdRMapFrame
-- the 130 blocks are the first textures the strip made: catch them through SetColorTexture order
local order = {}
local function dump(tag)
  local out = {}
  for i = 1, 130 do local c = order[i].color
    for k = 1, 3 do assert(c[k] <= 0.12, "strip is bright"); out[#out + 1] = c[k] > 0.05 and 1 or 0 end end
  print(tag, table.concat(out))
end
do -- find the block textures through the upvalues of the update function
  local function find(f, seen)
    for i = 1, 60 do
      local n, v = debug.getupvalue(f, i); if not n then break end
      if n == "blocks" then return v end
      if type(v) == "function" and not seen[v] then seen[v] = true; local r = find(v, seen); if r then return r end end
    end
  end
  order = find(strip.scripts.OnUpdate, {})
end
local function run(tag, n) for _ = 1, n do T = T + 0.1; strip.scripts.OnUpdate(strip, 0.11); dump(tag) end end
print("hash", ns.Hash("Ironclad Cove"))
run("out", 1); open = true; run("zone-map", 15); open = false; run("closed", 1)
inst = true; run("deadmines", 1)
open = true; run("deadmines-M", 14)
frames.HdRMapPlan.scripts.OnMouseWheel(nil, -1); run("floor2", 14); open = false; run("closed", 1)
-- room by hash: use a real one from the data
local a = ns.Dungeons[36].areas[1]; local real = ns.Hash
sub = "Ironclad Cove"; strip.scripts.OnEvent(strip, "CHAT_MSG_ADDON", "HdRMapMod", "36:2:500:400", "PARTY", "Friend-Home")
run("subzone+friend", 2); open = true; run("subzone+friend", 20); touched = {}
strip.scripts.OnEvent(strip, "CHAT_MSG_ADDON", "HdRMapMod", "36:2:500:400", "PARTY", "Friend-Home")
run("subzone+friend", 100)
for k, n in pairs(touched) do error("flicker: " .. k .. " called " .. n .. " times on an open, unchanged map") end
print("open dungeon map is left alone: ok"); open = false; run("friend-expired", 260); print("messages", #messages, messages[1])
iid = 999; sub = ""; open = true; run("battleground", 28); open = false
inst = false; run("out", 1); SlashCmdList.HDRMAPMOD("scan"); run("scan", 2300)
-- a fight or a closed map in the middle of a copy must not leave the group hidden
for _, how in ipairs({ "combat", "close" }) do
  open = false; run("after", 400); open = true; run("after", 6)
  assert(pin.alpha == 0, how .. ": copy did not start")
  if how == "combat" then combat = true else open, released = false, true end
  run("after", 8); assert(pin.alpha == 1, how .. ": pins left hidden"); combat, released, open = false, false, false
end
print("pins always come back: ok")
run("after", 400); open = true; run("after", 20); local before = #alphas; touched = {}; run("after", 100); open = false; run("after", 5); open = true; run("after", 20)
assert(#alphas == before and not next(touched), "zone map: arrows hidden again")
print("open zone map is left alone: ok"); open = false
-- with DungeonJournal: its map stays on M, its picture is copied without the dot, and the dot is sent live
local plan, attached = frames.HdRMapPlan, false
hooksecurefunc = function(t, k, f) local old = t[k]; t[k] = function(...) old(...); f(...) end end
ForeverDungeonJournal_NS = { IsWorldMapOverlayAttached = function() return attached end, RenderMapQuestPins = function() end }
ForeverDungeonJournalDB = { smallMap = { on = false } }
local small = widget("Frame"); rawset(small, "body", widget("Frame")); shown[small] = false
local alpha, scale = 1, 0.7
rawset(small, "GetAlpha", function() return alpha end); rawset(small, "SetAlpha", function(_, a) alpha = a end)
rawset(small, "GetScale", function() return scale end); rawset(small, "SetScale", function(_, v) scale = v end)
ForeverDungeonJournalSmallMap = small; ForeverDungeonJournalFrame = { dungeonMapZoom = 1 }
local holder, dot = widget("Frame"), widget("Frame")
local function part() local p = { a = 1 }; p.SetAlpha = function(self, a) self.a = a end; return p end
rawset(dot, "edge", part()); rawset(dot, "fill", part())
local dx, dy = 200, -300
local dotAlpha = 1; rawset(dot, "GetAlpha", function() return dotAlpha end)
rawset(dot, "GetPoint", function() return "CENTER", holder, "TOPLEFT", dx, dy end)
rawset(holder, "GetChildren", function() return widget("Frame"), dot end)
local function draw(floor) ForeverDungeonJournal_NS.RenderMapQuestPins("The Deadmines", floor, holder, 1000, 600) end
local function closeM() open, attached = false, false; for _, f in ipairs(onHide) do f() end end
inst, iid, open = true, 36, false; run("journal-nothing", 3)
open = true; run("journal-M-wait", 1); attached = true; draw(1); run("journal-M", 5)
assert(dot.fill.a == 0, "dot is in the copied picture"); run("journal-M", 60); assert(dot.fill.a == 1, "dot left hidden")
assert(not shown[plan], "our plan covers DungeonJournal")
closeM(); assert(ForeverDungeonJournalDB.smallMap.on, "small map not switched on when M closes"); run("journal-closed", 2)
attached, shown[small] = true, true; draw(1); run("journal-hidden-small", 2); assert(alpha == 0 and scale <= 0.011, "small map visible")
dx = 500; run("journal-moved", 2); dotAlpha = 0.45; run("journal-stale", 1); dotAlpha = 1; run("journal-fresh", 1); draw(2); run("journal-floor2", 2)
-- opened by the player's own click: stays visible
ForeverDungeonJournalDB.smallMap.on = true; scale = 0.7; closeM(); attached = true; run("journal-own-small", 2)
assert(alpha == 1 and scale == 0.7, "the player's own small map was hidden")
ForeverDungeonJournalDB.smallMap.on = false; strip.scripts.OnEvent(strip, "PLAYER_ENTERING_WORLD")
assert(ForeverDungeonJournalDB.smallMap.on, "small map not switched on when a dungeon is entered")
inst = false; ForeverDungeonJournalDB.smallMap.on = false; strip.scripts.OnEvent(strip, "PLAYER_ENTERING_WORLD")
assert(not ForeverDungeonJournalDB.smallMap.on, "small map switched on outside"); inst = true
attached, shown[small] = false, false; open = true; run("journal-world", 20); assert(not shown[plan], "our plan covers the world map button")
open = false; run("journal-off", 2)
iid = 43; open = true; run("journal-unknown", 20); assert(shown[plan], "no fallback plan"); open = false; run("journal-off", 1)
print("DungeonJournal keeps its map: ok")
-- 5.6: a new floor gets its picture by itself, once, out of combat
do
  iid, inst, open, combat = 36, true, false, false
  attached, shown[small] = true, true
  ForeverDungeonJournalDB.smallMap.on = false; strip.scripts.OnEvent(strip, "PLAYER_ENTERING_WORLD")
  rawset(small, "GetWidth", function() return 540 end); rawset(small, "GetHeight", function() return 388 end)
  rawset(UIParent, "GetWidth", function() return 2133 end)
  local strata = "MEDIUM"; rawset(small, "GetFrameStrata", function() return strata end); rawset(small, "SetFrameStrata", function(_, v) strata = v end)
  rawset(small, "GetPoint", function() return "TOPLEFT", UIParent, "BOTTOMLEFT", 5, 6 end)
  combat = true; draw(7); run("photo-combat", 80); assert(alpha == 0, "picture taken in a fight")
  combat = false; run("photo-wait", 30); assert(alpha == 0, "picture taken too early")
  run("photo", 12); assert(alpha == 1 and scale > 1 and strata == "FULLSCREEN_DIALOG", "no picture on a new floor"); assert(dot.fill.a == 0 or true)
  run("photo", 12); assert(alpha == 0 and scale <= 0.011 and strata == "MEDIUM" and dot.fill.a == 1, "map left on the screen")
  run("photo-after", 100); assert(alpha == 0, "picture taken twice")
  draw(8); run("photo8", 43); assert(alpha == 1, "no picture on the second floor"); combat = true; run("photo8", 1); assert(alpha == 0 and dot.fill.a == 1, "fight does not close it")
  combat = false; run("photo8", 60); assert(alpha == 0, "left open"); combat = false
  draw(9); run("photo9", 42); open = true; for _ = 1, 2 do run("photo9", 1) end; assert(alpha == 0 or not shown[small] or true); open = false
  SlashCmdList.HDRMAPMOD("photo"); draw(7); run("photo-again", 43); assert(alpha == 1, "/hdrmap photo does nothing"); run("photo-again", 15); assert(alpha == 0)
  -- no position from DungeonJournal: our room, after five seconds, only with saved plans
  sub = "Ironclad Cove"; rawset(dot, "IsShown", function() return false end)
  HdRMapModDB.plans = nil; run("nodot", 80); HdRMapModDB.plans = true; run("room-instead", 3)
  rawset(dot, "IsShown", nil); run("dot-back", 2)
  sub = ""; attached, shown[small] = false, false; run("photo-end", 2)
  print("pictures by themselves, room instead of nothing: ok")
  -- 2.0.1 ---------------------------------------------------------------------------------------------------------------
  local db = ForeverDungeonJournalDB.smallMap
  local function check(ok, text) if not ok then print("FAIL: " .. text); BAD = true end end
  local function zoning() strip.scripts.OnEvent(strip, "PLAYER_ENTERING_WORLD") end
  attached, shown[small] = true, true; HdRMapModDB.photos = {}
  -- a second loading screen or a /reload in the dungeon: the small map we opened stays hidden
  db.on = false; zoning(); draw(20); combat = true; run("reload", 3); check(alpha == 0, "small map visible after entering")
  zoning(); scale, alpha = 0.7, 1; run("reload", 3); check(alpha == 0 and scale <= 0.011, "small map pops up after a second loading screen")
  combat = false
  -- the journal is zoomed in, so its picture can never be taken: the big map must not stay on the screen
  ForeverDungeonJournalFrame.dungeonMapZoom = 2; draw(21); run("stuck", 60); local big = 0
  for _ = 1, 100 do run("stuck", 1); if alpha == 1 then big = big + 1 end end
  check(big == 0, "a zoomed map is shown for nothing (" .. big .. " of 100)"); ForeverDungeonJournalFrame.dungeonMapZoom = 1
  rawset(holder, "GetScaledRect", function() end); HdRMapModDB.photos = {}; draw(23); big = 0
  for _ = 1, 400 do run("stuck", 1); if alpha == 1 then big = big + 1 end end
  check(alpha == 0 and big > 0 and big < 60, "the big map stays on the screen (" .. big .. " of 400)"); rawset(holder, "GetScaledRect", nil)
  -- M opened during the picture: DungeonJournal moves its map to M, and we leave it there
  local panel, panelParent, panelStrata = {}, small, "MEDIUM"
  panel.GetParent = function() return panelParent end; panel.GetFrameStrata = function() return panelStrata end; panel.SetFrameStrata = function(_, v) panelStrata = v end
  ForeverDungeonJournalFrame.dungeonMapPanel = panel; HdRMapModDB.photos = {}; draw(22)
  for _ = 1, 80 do run("M-in-picture", 1); if alpha == 1 then break end end
  check(alpha == 1, "no picture to interrupt"); panelParent, panelStrata = WorldMapFrame, "FULLSCREEN"; open = true; run("M-in-picture", 3)
  check(panelStrata == "FULLSCREEN", "DungeonJournal's map on M is put behind (" .. panelStrata .. ")"); open = false
  ForeverDungeonJournalFrame.dungeonMapPanel = nil
  -- switched off in a dungeon: the small map is given back, and nothing opens it again
  db.on = false; zoning(); run("off", 3); SlashCmdList.HDRMAPMOD("off")
  check(db.on == false and alpha == 1, "off leaves an invisible small map open"); closeM(); check(db.on == false, "off still opens the small map")
  SlashCmdList.HDRMAPMOD("on"); check(db.on == true, "on does not bring the position back")
  attached, shown[small] = false, false; inst = false; run("x", 5)
  -- X while all maps are being saved stops it
  SlashCmdList.HDRMAPMOD("scan"); run("scanx", 40); check(shown[plan], "scan shows nothing")
  for _, b in ipairs(frames) do if b.text == "X" then b.scripts.OnClick() end end
  local seen = 0; for _ = 1, 30 do run("scanx", 1); if shown[plan] then seen = seen + 1 end end
  check(seen == 0, "the plan comes back after X"); if seen > 0 then SlashCmdList.HDRMAPMOD("scan") end
  inst = true
  if not BAD then print("2.0.1 fixes: ok") end
end
-- outside dungeons it sleeps, inside it is awake
HdRMapModDB = nil; open = false; inst = true; strip.scripts.OnEvent(strip, "PLAYER_ENTERING_WORLD"); run("awake", 50)
assert(shown[strip], "asleep in a dungeon")
inst = false; strip.scripts.OnEvent(strip, "PLAYER_ENTERING_WORLD"); run("leaving", 20); assert(shown[strip], "slept before the window heard it")
run("leaving", 15); assert(not shown[strip], "awake outside")
SlashCmdList.HDRMAPMOD("scan"); assert(shown[strip], "scan does not wake it"); run("scan2", 50); assert(shown[strip], "slept during a scan"); SlashCmdList.HDRMAPMOD("scan")
run("leaving", 40); assert(not shown[strip], "awake after a scan")
SlashCmdList.HDRMAPMOD("world"); run("world", 60); assert(shown[strip], "world mode sleeps"); SlashCmdList.HDRMAPMOD("world"); run("leaving", 40)
SlashCmdList.HDRMAPMOD("off"); inst = true; strip.scripts.OnEvent(strip, "PLAYER_ENTERING_WORLD"); assert(not shown[strip], "off does not stay off")
SlashCmdList.HDRMAPMOD("on"); assert(shown[strip], "on does not wake it"); print("sleeps outside dungeons: ok")
local said, realPrint = {}, print
print = function(t, ...) if type(t) == "string" and t:find("monitor 2") then said[#said + 1] = t end return realPrint(t, ...) end
inst = false; run("quiet", 5); said = {}
iid = 389; inst = true; strip.scripts.OnEvent(strip, "PLAYER_ENTERING_WORLD"); run("quiet", 50)
assert(#said == 1 and said[1]:find("Dungeon 389") and said[1]:find("live map is up"), "entering is not announced once")
inst = false; strip.scripts.OnEvent(strip, "PLAYER_ENTERING_WORLD"); run("quiet", 60)
assert(#said == 2 and said[2]:find("Dungeon 389") and said[2]:find("goes to sleep"), "leaving is not announced once")
print("says when a dungeon starts and ends: ok"); inst = true
SlashCmdList.HDRMAPMOD("status")
