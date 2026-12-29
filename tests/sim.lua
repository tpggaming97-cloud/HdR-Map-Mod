-- Runs the addon against a small fake game and prints the strip after every update. usage: texlua sim.lua <addon folder>
bit = bit or { bxor = bit32.bxor }
issecretvalue = function() return false end
local dir = arg[1]
local cols, T, shown = {}, 0, setmetatable({}, { __mode = "k" })
local bounds = {}
local made = 0
local function widget(kind)
  local w = { kind = kind }; shown[w] = true
  return setmetatable(w, { __index = function(_, k)
    if k == "CreateTexture" or k == "CreateFontString" or k == "CreateMaskTexture" then return function() return widget(k) end end
    if k == "SetColorTexture" then return function(s, r, g, b) s.color = { r, g, b } end end
    if k == "SetText" then return function(s, t) s.text = t end end
    if k == "SetTexture" then return function(s, t) s.file = t end end
    if k == "SetShown" then return function(s, v) shown[s] = v and true or false end end
    if k == "Show" then return function(s) shown[s] = true end end
    if k == "Hide" then return function(s) shown[s] = false end end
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
GetInstanceInfo = function() return 1, 2, 3, 4, 5, 6, 7, iid end
GetSubZoneText = function() return sub end; GetMinimapZoneText = function() return sub end; GetZoneText = function() return zone end
GetLocale = function() return "enUS" end
GetPlayerFacing = function() return 1.5707963 end
InCombatLockdown = function() return combat end
C_Map = { GetBestMapForUnit = function() return 1411 end, GetAreaInfo = function(id) return "area" .. id end,
  GetPlayerMapPosition = function() return { GetXY = function() return 0.4523, 0.6101 end } end }
SlashCmdList = {}
local alphas = {}
local pin = { SetAlpha = function(_, a) alphas[#alphas + 1] = a end }
local box = widget("Frame"); rawset(box, "Child", widget("Frame"))
WorldMapFrame = { IsShown = function() return open end, GetMapID = function() return 1411 end, ScrollContainer = box,
  EnumeratePinsByTemplate = function() local d; return function() if not d then d = true; return pin end end end }
local ns = {}
for _, f in ipairs({ "Dungeons.lua", "HdRMapMod.lua" }) do assert(loadfile(dir .. "/" .. f))("HdRMapMod", ns) end
local strip = frames.HdRMapModFrame
-- the 64 blocks are the first textures the strip made: catch them through SetColorTexture order
local order = {}
local function dump(tag)
  local out = {}
  for i = 1, 64 do local c = order[i].color; out[i] = c[1] .. c[2] .. c[3] end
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
frames.HdRMapModPlan.scripts.OnMouseWheel(nil, -1); run("floor2", 14); open = false; run("closed", 1)
-- room by hash: use a real one from the data
local a = ns.Dungeons[36].areas[1]; local real = ns.Hash
sub = "Ironclad Cove"; run("subzone", 2)
iid = 999; sub = ""; open = true; run("battleground", 28); open = false
inst = false; run("out", 1); SlashCmdList.HDRMAPMOD("scan"); run("scan", 1000)
print("alphas", table.concat(alphas, ","))
SlashCmdList.HDRMAPMOD("")
