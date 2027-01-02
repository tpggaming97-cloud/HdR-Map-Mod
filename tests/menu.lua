-- Opens the window, the quick menu and every page, and clicks, hovers and drags everything on them. usage: texlua menu.lua <addon folder>
bit = bit or { bxor = bit32.bxor }; unpack = unpack or table.unpack; math.atan2 = math.atan2 or math.atan
local dir, all, shown, combat, log = arg[1], {}, {}, false, {}
local anchors = { TOP=1,BOTTOM=1,LEFT=1,RIGHT=1,CENTER=1,TOPLEFT=1,TOPRIGHT=1,BOTTOMLEFT=1,BOTTOMRIGHT=1 }
local function widget(kind, parent, name)
  local w = { kind = kind, parent = parent, scripts = {}, hooks = {}, name = name, width = 100, height = 30, scale = 1, alpha = 1, font = true }
  shown[w] = true; all[#all + 1] = w
  return setmetatable(w, { __index = function(_, k)
    local m = {
      CreateTexture = function(s) return widget("Texture", s) end, CreateFontString = function(s) return widget("Font", s) end, CreateMaskTexture = function(s) return widget("Mask", s) end,
      SetScript = function(s, n, f) s.scripts[n] = f end, GetScript = function(s, n) return s.scripts[n] end, HookScript = function() end,
      Show = function(s) if not shown[s] then shown[s] = true; if s.scripts.OnShow then s.scripts.OnShow(s) end end end,
      Hide = function(s) if shown[s] then shown[s] = false; if s.scripts.OnHide then s.scripts.OnHide(s) end end end,
      IsShown = function(s) return shown[s] end, IsVisible = function(s) while s do if not shown[s] then return false end s = s.parent end return true end,
      SetFont = function(s, f, size) assert(type(f) == "string" and size > 0) return true end,
      SetText = function(s, t) assert(s.kind ~= "Font" or t == nil or type(t) == "string" or type(t) == "number", "SetText " .. type(t)); s.text = tostring(t) if s.kind == "EditBox" and s.scripts.OnTextChanged then s.scripts.OnTextChanged(s) end end, GetText = function(s) return s.text end,
      GetStringWidth = function(s) return #(s.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") * 7 end, GetWidth = function(s) return s.width end, GetHeight = function(s) return s.height end,
      SetSize = function(s, a, b) assert(a > 0 and b > 0, "size"); s.width, s.height = a, b end, SetWidth = function(s, a) assert(a > 0 and a < 5000, "width") s.width = a end, SetHeight = function(s, a) assert(a > 0) s.height = a end,
      SetScale = function(s, a) assert(a > 0, "scale") s.scale = a end, GetScale = function(s) return s.scale end, GetEffectiveScale = function() return 0.64 end,
      SetAlpha = function(s, a) assert(a >= 0 and a <= 1, "alpha") s.alpha = a end, GetAlpha = function(s) return s.alpha end, GetCenter = function() return 500, 400 end, GetParent = function(s) return s.parent end,
      GetFrameLevel = function() return 3 end, SetFrameLevel = function(_, l) assert(l >= 0 and l < 10000) end, GetFrameStrata = function() return "MEDIUM" end,
      SetPoint = function(s, p, x, y) assert(anchors[p], "anchor " .. tostring(p)) if type(x) == "number" then s.at = { p, x, y } end end, GetThumbTexture = function(s) return widget("Texture", s) end,
      SetValue = function(s, v) assert(type(v) == "number") if s.v ~= v then s.v = v if s.scripts.OnValueChanged then s.scripts.OnValueChanged(s, v) end end end,
      SetTexture = function(s, f) if type(f) == "string" and f:find("AddOns") then files[f:match("([^\\]+)$")] = true end end,
      EnableKeyboard = function(s, on) s.keys = on end, SetPropagateKeyboardInput = function() assert(not combat, "blocked in combat") end, GetScaledRect = function() return 1, 1, 600, 400 end,
    }
    if k == "SetShown" then return function(s, v) if v then s:Show() else s:Hide() end end end
    if m[k] then return m[k] end
    if type(k) == "string" and k:match("^%u%l") then return function() end end
  end })
end
files = {}
CreateFrame = function(kind, name, parent) local f = widget(kind, parent, name) if name then _G[name] = f end return f end
UIParent, Minimap, WorldMapFrame, GameTooltip = widget("Frame"), widget("Frame"), widget("Frame"), widget("Frame"); shown[WorldMapFrame] = false
STANDARD_TEXT_FONT, SlashCmdList, UISpecialFrames = "x", {}, {}
local binds, now, down = 0, 0, nil
SetOverrideBindingClick = function() assert(not combat, "binding in combat") binds = binds + 1 end; ClearOverrideBindings = function() assert(not combat, "binding in combat") end
GetBindingAction = function(k) return k == "ALT-J" and "TOGGLEJOURNAL" or "" end; GetBindingName = function(a) return a end
GetPhysicalScreenSize = function() return 2560, 1440 end; GetTime = function() return now end; issecretvalue = function() return false end; hooksecurefunc = function() end
IsInInstance = function() return false end; GetInstanceInfo = function() return "Durotar", "none", 0, "", 0, 0, false, 1 end
GetSubZoneText = function() return "" end; GetMinimapZoneText, GetZoneText = GetSubZoneText, GetSubZoneText; GetRealZoneText = function() return "Blackrock Mountain and Searing Gorge" end; GetLocale = function() return "enUS" end
GetPlayerFacing = function() return 1 end; InCombatLockdown = function() return combat end; IsInGroup = function() return false end; IsInRaid = IsInGroup; UnitExists = IsInGroup
IsAltKeyDown = function() return true end; IsControlKeyDown = function() return false end; IsShiftKeyDown = IsControlKeyDown
local cx = 600; GetCursorPosition = function() cx = cx + 9 return cx, 300 end; IsKeyDown = function() return down end
local timers = {}; C_Timer = { After = function(_, f) timers[#timers + 1] = f end }
C_AddOns = { GetAddOnMetadata = function() return "2" end }; C_ChatInfo = { RegisterAddonMessagePrefix = function() end, SendAddonMessage = function() return 0 end }
C_Map = { GetBestMapForUnit = function() return 1411 end, GetAreaInfo = function() end, GetPlayerMapPosition = function() return { x = 0.4, y = 0.6, GetXY = function() return 0.4, 0.6 end } end }
local echo = print; print = function(...) log[#log + 1] = table.concat({ ... }, " ") end
local ns = {}
for _, f in ipairs({ "Dungeons.lua", "Markers.lua", "Places.lua", "Rooms.lua", "Faces.lua", "Position.lua", "HdRMap.lua", "Bosses.lua", "Menu.lua", "Tracker.lua" }) do assert(loadfile(dir .. "/" .. f))("HdRMap", ns) end
local function event(e) for _, w in ipairs(all) do if w.scripts.OnEvent and w ~= HdRMapFrame then w.scripts.OnEvent(w, e) end end end
local off = {}
C_AddOns.IsAddOnLoaded = function(n) return n == "HdRMapMod" and not off[n] end; C_AddOns.DisableAddOn = function(n) off[n] = true end
HdRMapModDB = { quickKey = "ALT-K" }   -- what the old folder left behind
event("PLAYER_LOGIN"); HdRMapFrame.scripts.OnEvent(HdRMapFrame, "PLAYER_ENTERING_WORLD"); for _, f in ipairs(timers) do f() end
assert(off.HdRMapMod and not off.HdRMap and HdRMapModDB.quickKey == "ALT-K" and table.concat(log):find("/reload"), "the old folder is not left behind")
assert(HdRMapMenu and shown[HdRMapMenu], "no welcome on the first login")
local function under(w, root) while w do if w == root then return true end w = w.parent end end
local clicks = 0
local function everything()   -- three rounds over whatever can be used now
  for _ = 1, 3 do
    for i = 1, #all do
      local w = all[i]
      if under(w, HdRMapMenu) or HdRMapQuick and under(w, HdRMapQuick) or w == HdRMapMinimapButton then
        for _, s in ipairs({ "OnEnter", "OnMouseWheel", "OnValueChanged", "OnDragStart", "OnDragStop", "OnEditFocusGained", "OnEditFocusLost", "OnClick", "OnKeyDown", "OnLeave" }) do
          local f = w.scripts[s]
          if f then clicks = clicks + 1; f(w, s == "OnKeyDown" and "J" or s == "OnClick" and (clicks % 2 == 0 and "RightButton" or "LeftButton") or clicks % 3 - 1) end
        end
      end
    end
    for _, w in ipairs(all) do if w.scripts.OnUpdate and w ~= HdRMapFrame and shown[w] then w.scripts.OnUpdate(w, 0.3) end end
    HdRMapMenu:Show()
  end
end
everything(); combat = true; everything(); combat = false
-- the key of the quick menu, held and tapped
HdRMapModDB.quickHold = nil; HdRMapModDB.quickKey = "ALT-J"; HdRMapModDB.quickMouse = nil
local quick = HdRMapQuickButton.scripts.OnClick
if HdRMapQuick then HdRMapQuick:Hide() end
quick(nil, nil, true); assert(shown[HdRMapQuick], "hold does not open"); quick(nil, nil, false); assert(not shown[HdRMapQuick], "let go does not close")
quick(nil, nil, true); down = true; HdRMapQuick.scripts.OnUpdate(HdRMapQuick, 0.1); down = false; HdRMapQuick.scripts.OnUpdate(HdRMapQuick, 0.1); assert(not shown[HdRMapQuick], "stays open when the key is lost")
-- fights: keys are bound again only when that was asked for in a fight
local b = binds; event("PLAYER_REGEN_ENABLED"); echo(binds == b and "keys are left alone after a fight: ok" or "FAIL: keys are bound again after every fight")
-- a fight while a key is being chosen
local waiting
for _, w in ipairs(all) do if w.kind == "Button" and w.label and w.scripts.OnClick and under(w, HdRMapMenu) then
  w.scripts.OnClick(w, "LeftButton"); if w.on then waiting = w break end end end
assert(waiting and waiting.keys, "no key page"); combat = true; event("PLAYER_REGEN_DISABLED"); combat = false
echo(waiting.keys and "FAIL: the keyboard stays taken in a fight" or "the keyboard is given back in a fight: ok")
echo("menu: " .. clicks .. " actions without an error"); for f in pairs(files) do echo("file " .. f) end
