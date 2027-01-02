-- HdR Map: the window (/hdrmap, the minimap button or a key), the quick menu and the welcome on the first login.
-- Look: three colors only (graphite, warm white, orange), hairlines instead of boxes. Green and red mean on and off.

local _, ns = ...
local DIR = "Interface\\AddOns\\HdRMap\\"
local LOGO = "logo_w"   -- minimap (the addon list takes its picture from the .toc); the window has the flat one, "logo_b"
local LINK = "https://github.com/tpggaming97-cloud/HdR-Map"
local LIGHT, REGULAR, MEDIUM = DIR .. "fonts\\Outfit-Light.ttf", DIR .. "fonts\\Outfit-Regular.ttf", DIR .. "fonts\\Outfit-Medium.ttf"
local BACK, PLATE, LINE, HAIR = { 0.075, 0.078, 0.090 }, { 0.102, 0.110, 0.125 }, { 0.173, 0.184, 0.208 }, { 0.141, 0.153, 0.173 }
local INK, GREY, DIM, ORANGE = { 0.925, 0.922, 0.906 }, { 0.604, 0.616, 0.647 }, { 0.43, 0.45, 0.48 }, { 0.949, 0.631, 0.329 }
local ON, OFF, LIVE, MISS = { 0.310, 0.659, 0.451 }, { 0.663, 0.314, 0.302 }, { 0.424, 0.780, 0.565 }, { 0.910, 0.435, 0.408 }

local function DB()
    HdRMapModDB = HdRMapModDB or {}
    return HdRMapModDB
end
local function Run(text) SlashCmdList.HDRMAPMOD(text) end
local refreshers = {}
local function Refresh() for _, fn in ipairs(refreshers) do fn() end end
local function OnRefresh(fn) refreshers[#refreshers + 1] = fn end

-- Building blocks -----------------------------------------------------------------------------------------------------

local function Text(parent, size, text, color, font)
    local t = parent:CreateFontString(nil, "OVERLAY")
    if not t:SetFont(font or REGULAR, size, "") then t:SetFont(STANDARD_TEXT_FONT, size - 2, "") end
    t:SetJustifyH("LEFT")
    local c = color or INK
    t:SetTextColor(c[1], c[2], c[3])
    t:SetText(text or "")
    return t
end

local function Fill(parent, layer, c, a)
    local t = parent:CreateTexture(nil, layer)
    t:SetColorTexture(c[1], c[2], c[3], a or 1)
    return t
end

-- Never ask a picture for the "TRILINEAR" filter: on the Forever client it can crash the whole game.
local function Picture(parent, file, size, color, layer)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetTexture(DIR .. file)
    t:SetSize(size, size)
    local c = color or INK
    t:SetVertexColor(c[1], c[2], c[3])
    return t
end

-- A line under something, across its whole width
local function Under(f, color)
    local l = Fill(f, "ARTWORK", color or HAIR)
    l:SetPoint("BOTTOMLEFT")
    l:SetPoint("BOTTOMRIGHT")
    l:SetHeight(1)
    return l
end

-- A rounded box of any size: one picture cut in nine, so the corners stay round.
local function Rounded(parent, layer, file, sub)
    local C, U, all = 12, 16 / 64, {}
    local cut = { { 0, U }, { U, 1 - U }, { 1 - U, 1 } }
    for y = 1, 3 do
        for x = 1, 3 do
            local s = parent:CreateTexture(nil, layer, nil, sub or 0)
            s:SetTexture(DIR .. file)
            s:SetTexCoord(cut[x][1], cut[x][2], cut[y][1], cut[y][2])
            local left, right = x == 3 and "RIGHT" or "LEFT", x == 1 and "LEFT" or "RIGHT"
            local top, bottom = y == 3 and "BOTTOM" or "TOP", y == 1 and "TOP" or "BOTTOM"
            s:SetPoint("TOPLEFT", parent, top .. left, x == 1 and 0 or x == 2 and C or -C, y == 1 and 0 or y == 2 and -C or C)
            s:SetPoint("BOTTOMRIGHT", parent, bottom .. right, x == 1 and C or x == 2 and -C or 0, y == 1 and -C or y == 2 and C or 0)
            all[#all + 1] = s
        end
    end
    return function(c, alpha)
        for _, s in ipairs(all) do s:SetVertexColor(c[1], c[2], c[3], alpha or 1) end
    end
end

-- Words that work like a button: they turn white under the mouse.
local function Link(parent, text, color, click, size)
    local b = CreateFrame("Button", nil, parent)
    b.label = Text(b, size or 14, "", color)
    b.label:SetPoint("CENTER")
    function b.Set(s)
        b.label:SetText(s)
        local w = b.label:GetStringWidth()
        b:SetSize((type(w) == "number" and w or 40) + 12, 28)
    end
    b.Set(text)
    b:SetScript("OnEnter", function() b.label:SetTextColor(1, 1, 1) end)
    b:SetScript("OnLeave", function() b.label:SetTextColor(color[1], color[2], color[3]) end)
    b:SetScript("OnClick", click)
    return b
end

local function Switch(parent, get, set)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(42, 22)
    local fill = b:CreateTexture(nil, "BACKGROUND")
    fill:SetTexture(DIR .. "v_pill")
    fill:SetAllPoints()
    local knob = Picture(b, "v_dot", 14, { 1, 1, 1 }, "OVERLAY")
    b:SetScript("OnClick", function() set(not get()); Refresh() end)
    OnRefresh(function()
        local on = get() and true or false
        local c = on and ON or OFF
        fill:SetVertexColor(c[1], c[2], c[3])
        knob:ClearAllPoints()
        knob:SetPoint(on and "RIGHT" or "LEFT", on and -4 or 4, 0)
    end)
    return b
end

-- The tracker is drawn with the same blocks.
ns.UI = { Text = Text, Fill = Fill, Picture = Picture, Rounded = Rounded, LIGHT = LIGHT, REGULAR = REGULAR, MEDIUM = MEDIUM,
    BACK = BACK, LINE = LINE, INK = INK, GREY = GREY, DIM = DIM, ORANGE = ORANGE, LIVE = LIVE, MISS = MISS }

-- Two words, one of them chosen
local function Choice(parent, list, get, set)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(10, 30)
    local x = 0
    for _, v in ipairs(list) do
        local b = CreateFrame("Button", nil, f)
        local t = Text(b, 13, v[2])
        t:SetPoint("CENTER")
        local w = t:GetStringWidth()
        w = (type(w) == "number" and w or 50) + 24
        b:SetSize(w, 28)
        b:SetPoint("LEFT", x, 0)
        x = x + w
        local back = Rounded(b, "BACKGROUND", "r_fill")
        local function Paint()
            local on = get() == v[1]
            back(LINE, on and 1 or 0)
            local c = (on or b.over) and INK or GREY
            t:SetTextColor(c[1], c[2], c[3])
        end
        OnRefresh(Paint)
        b:SetScript("OnEnter", function() b.over = true Paint() end)
        b:SetScript("OnLeave", function() b.over = false Paint() end)
        b:SetScript("OnClick", function() set(v[1]) Refresh() end)
    end
    f:SetWidth(x)
    return f
end

local function Slide(parent, wide, low, high, step, get, set)
    local s = CreateFrame("Slider", nil, parent)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(wide, 20)
    local rail = Fill(s, "BACKGROUND", LINE)
    rail:SetPoint("LEFT")
    rail:SetPoint("RIGHT")
    rail:SetHeight(3)
    local done = Fill(s, "BORDER", ORANGE)
    done:SetPoint("LEFT")
    done:SetHeight(3)
    s:SetThumbTexture(DIR .. "v_dot")
    local thumb = s:GetThumbTexture()
    if thumb then thumb:SetSize(13, 13) thumb:SetVertexColor(ORANGE[1], ORANGE[2], ORANGE[3]) end
    s:SetMinMaxValues(low, high)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)
    local own = false
    local function Give(v)
        v = math.max(low, math.min(high, math.floor(v / step + 0.5) * step))
        if math.abs(v - get()) > step / 100 then set(v) end
    end
    s:SetScript("OnValueChanged", function(_, v) if not own then Give(v) end end)
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(_, d) Give(get() + d * step) end)
    OnRefresh(function()
        own = true
        s:SetValue(get())
        own = false
        done:SetWidth(math.max(1, (get() - low) / (high - low) * (wide - 13) + 6))
    end)
    return s
end

-- Every command, once: Home, the quick menu and /hdrmap help are made from this.
-- { command, name, what it does, short text for the chat, picture, word of the button, state(), command from the new state, short name }
ns.Commands = {
    { "on", "HdR Map", "Turns the whole addon on or off until you log in again", "turns the addon on or off", "i_on", nil,
        function() return ns.Info().on end, function(v) return v and "on" or "off" end, "HdR Map" },
    { "world", "Outside dungeons", "Live zone map in the open world too", "live zone map outside dungeons too", "i_world", nil,
        function() return ns.Info().world end, nil, "Outside" },
    { "small", "Small map", "The dungeon map on this screen too", "a small dungeon map on your screen", "i_small", nil,
        function() return ns.Info().small end, nil, "Small map" },
    { "names", "Boss names", "On M, in the game. On monitor 2 press N", "shows or hides the boss names on M (on monitor 2 press N)", "i_names", nil,
        function() return ns.Info().names end, nil, "Boss names" },
    { "scan", "Save all maps", "In a city, about four minutes", "saves all dungeon maps (in a city, four minutes)", "i_scan", "Start", nil, nil, "Save maps" },
    { "photo", "New pictures", "If a map is missing or looks wrong", "takes the map pictures again", "i_photo", "Reset", nil, nil, "Pictures" },
    { "status", "Status in chat", "What the addon sees right now", "what the addon sees right now", "i_status", "Show", nil, nil, "Status" },
    { "tracker", "Tracker", "Time, XP, loot and bosses in dungeons", "opens or closes the tracker (outside a dungeon: your last run)", "i_tracker", nil,
        function() return ns.TrackerOn() end, nil, "Tracker" },
}
local FULL = { "menu", "This window", "Home, quick menu, keys and guide", "", "i_menu", "Open", nil, nil, "Window" }

-- /hdrmap help: every command on its own row.
function ns.PrintCommands()
    print("   |cfff2a154/hdrmap|r - opens the window")
    for _, c in ipairs(ns.Commands) do
        print("   |cfff2a154" .. (c[1] == "on" and "/hdrmap on, /hdrmap off" or "/hdrmap " .. c[1]) .. "|r - " .. c[4])
    end
end
local function Use(c) Run(c[8] and c[8](not c[7]()) or c[1]) end

-- The keys: for this window, the quick menu and the tracker --------------------------------------------------------------

local menu, Toggle, QuickToggle, QuickKey
local KEYS = { key = "HdRMapMenuButton", quickKey = "HdRMapQuickButton", trackerKey = "HdRMapTrackerButton" }
local owner = {}
for name, frame in pairs(KEYS) do
    local b = CreateFrame("Button", frame, UIParent)
    b:RegisterForClicks("AnyDown", "AnyUp")
    b:SetScript("OnClick", function(_, _, down)
        if name == "key" then if not down then Toggle() end
        elseif name == "trackerKey" then if not down then ns.TrackerToggle() end
        elseif down == nil then QuickToggle() else QuickKey(down) end
    end)
    owner[name] = b
end

local bindLater = false   -- the keys changed, or were asked for, in a fight
local function Bind()
    bindLater = InCombatLockdown() and true or false
    if bindLater then return end
    for name, b in pairs(owner) do
        ClearOverrideBindings(b)
        local key = DB()[name]
        if key then SetOverrideBindingClick(b, true, key, KEYS[name], "LeftButton") end
    end
end

-- What the game itself does with that key, so nobody loses one without knowing.
local function UsedBy(key)
    local action = GetBindingAction and GetBindingAction(key)
    if not action or action == "" then return nil end
    return GetBindingName and GetBindingName(action) or action
end

-- The quick menu ------------------------------------------------------------------------------------------------------

-- One key opens it. "Hold the key" (on by default): it stays only while the key is down, and letting go over a tile uses
-- that tile; letting go anywhere else just closes it. Opened any other way, one click does it. Drag it from anywhere.
local quick
local PAD = 9
local QUICK = { "quickList", "quickStyle", "quickDown", "quickScale", "quickGap", "quickPerRow", "quickAlpha", "quickNoNames",
    "quickNoInfo", "quickHold", "quickMouse", "quickX", "quickY" }

local function HoldMode()
    local key = DB().quickKey
    return DB().quickHold ~= false and not (key and key:find("MOUSEWHEEL"))  -- a wheel can't be held
end

-- What is in it, in the order you picked it: DB().quickList holds the command names; nil means all of them.
local function Everything()
    local all = {}
    for _, c in ipairs(ns.Commands) do all[#all + 1] = c end
    all[#all + 1] = FULL
    return all
end
local function Picked()
    local all, list = Everything(), {}
    if type(DB().quickList) ~= "table" then return all end
    for _, id in ipairs(DB().quickList) do
        for _, c in ipairs(all) do if c[1] == id then list[#list + 1] = c end end
    end
    return #list > 0 and list or all
end
local function Pick(id)
    local list, had = {}, false
    for _, c in ipairs(Picked()) do
        if c[1] == id then had = true else list[#list + 1] = c[1] end
    end
    if had and #list == 0 then return end  -- the last one stays
    if not had then list[#list + 1] = id end
    DB().quickList = list
end

-- The tiles themselves, in f: used by the real one and by the picture of it on the page. Returns Layout() -> width, height.
local function Tiles(f, each)
    local panel = CreateFrame("Frame", nil, f)
    panel:SetAllPoints()
    panel:SetFrameLevel(f:GetFrameLevel())
    Rounded(panel, "BACKGROUND", "r_fill")(BACK, 0.98)
    Rounded(panel, "BORDER", "r_line")(LINE)
    local tiles = {}
    for _, c in ipairs(Everything()) do
        local state = c[7]
        local b = CreateFrame("Button", nil, f)
        b:SetFrameLevel(f:GetFrameLevel() + 2)
        tiles[c[1]] = b
        local back, edge = Rounded(b, "BACKGROUND", "r_fill"), Rounded(b, "BORDER", "r_line")
        local icon = Picture(b, c[5], 28)
        local name = Text(b, 12, c[9])
        name:SetPoint("BOTTOM", 0, 14)
        function b.Paint()
            local on = state and state()
            local c1 = state and (on and LIVE or GREY) or b.over and ORANGE or INK
            back(b.over and LINE or BACK, (b.over or b.alone) and 0.98 or 0)
            edge(b.over and ORANGE or LINE, (b.over or b.alone) and 1 or 0)
            icon:SetVertexColor(c1[1], c1[2], c1[3])
        end
        function b.Place(names, alone)
            b.alone = alone
            b:SetSize(names and 88 or 54, names and 78 or 54)
            icon:ClearAllPoints()
            icon:SetPoint("CENTER", 0, names and 10 or 0)
            name:SetShown(names)
        end
        OnRefresh(b.Paint)
        each(b, c)
    end
    return function()
        local d = DB()
        local alone, names, down = d.quickStyle == "tiles", not d.quickNoNames, d.quickDown
        local list, gap = Picked(), d.quickGap or 6
        local per = math.max(1, math.min(d.quickPerRow or 7, #list))
        local w, h = names and 88 or 54, names and 78 or 54
        local pad = alone and 0 or PAD
        for _, b in pairs(tiles) do b:Hide() end
        local lines = math.ceil(#list / per)
        local nx, ny = down and lines or per, down and per or lines
        local wide, high = nx * w + (nx - 1) * gap, ny * h + (ny - 1) * gap
        for i, c in ipairs(list) do
            local b, line, at = tiles[c[1]], math.floor((i - 1) / per), (i - 1) % per
            local here = math.min(per, #list - line * per)  -- a last line that is not full sits in the middle
            local x, y = down and line or at, down and at or line
            local sx = down and 0 or (wide - here * w - (here - 1) * gap) / 2
            local sy = down and (high - here * h - (here - 1) * gap) / 2 or 0
            b.Place(names, alone)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", pad + sx + x * (w + gap), -pad - sy - y * (h + gap))
            b:Show()
        end
        panel:SetShown(not alone)
        return wide + pad * 2, high + pad * 2
    end
end

local function BuildQuick()
    local f = CreateFrame("Frame", "HdRMapQuick", UIParent)
    quick = f
    f:Hide()
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    local function Drag(self)
        self:RegisterForDrag("LeftButton")
        self:SetScript("OnDragStart", function() f:StartMoving() end)
        self:SetScript("OnDragStop", function()
            f:StopMovingOrSizing()
            f:SetUserPlaced(false)
            local x, y = f:GetCenter()
            local ux, uy = UIParent:GetCenter()
            local s = f:GetScale()
            if x and ux then DB().quickX, DB().quickY = math.floor(x * s - ux + 0.5), math.floor(y * s - uy + 0.5) end
        end)
    end
    Drag(f)
    if UISpecialFrames then table.insert(UISpecialFrames, "HdRMapQuick") end
    -- what the tile under the mouse does, on its own small box below, only while there is something to say
    local say = CreateFrame("Frame", nil, f)
    say:SetFrameLevel(f:GetFrameLevel() + 4)
    say:SetHeight(28)
    say:SetPoint("TOP", f, "BOTTOM", 0, -6)
    Rounded(say, "BACKGROUND", "r_fill")(BACK, 0.98)
    Rounded(say, "BORDER", "r_line")(LINE)
    local what = Text(say, 12, "", INK)
    what:SetPoint("CENTER")
    say:Hide()
    local Layout = Tiles(f, function(b, c)
        function b.Use()
            f:Hide()
            if c == FULL then if not (menu and menu:IsShown()) then Toggle() end return end
            Use(c)
            Refresh()
        end
        b:SetScript("OnEnter", function()
            b.over = true
            f.tile = b
            b.Paint()
            if DB().quickNoInfo then return end
            what:SetText(c[3])
            local w = what:GetStringWidth()
            say:SetWidth((type(w) == "number" and w or 200) + 28)
            say:Show()
        end)
        b:SetScript("OnLeave", function()
            b.over = false
            if f.tile == b then f.tile = nil say:Hide() end
            b.Paint()
        end)
        b:SetScript("OnHide", function() b.over = false b.Paint() end)
        b:SetScript("OnClick", b.Use)
        Drag(b)
    end)
    function f.Layout()
        local d = DB()
        local s = d.quickScale or 1
        f:SetSize(Layout())
        f:SetScale(s)
        f.full = d.quickAlpha or 1
        f:SetAlpha(f.full)
        f:ClearAllPoints()
        if f.atMouse then  -- it hangs under the mouse, so nothing is picked until you move
            f:SetPoint("TOP", UIParent, "BOTTOMLEFT", f.atMouse[1] / s, f.atMouse[2] / s - 12)
        else
            f:SetPoint("CENTER", UIParent, "CENTER", (d.quickX or 0) / s, (d.quickY or 120) / s)
        end
        Refresh()
    end
    f:SetScript("OnShow", function()
        f.age, f.seen = 0, false
        f.x, f.y = GetCursorPosition()
        f:SetAlpha(0)
        say:Hide()
    end)
    f:SetScript("OnHide", function() f.held, f.tile = false, nil end)
    f:SetScript("OnUpdate", function(_, dt)
        f.age = f.age + dt
        if f.age < 0.3 then f:SetAlpha(math.min(1, f.age / 0.12) * f.full) end
        -- The key went up without the game telling us (another window came in front): close it, use nothing.
        if f.held and IsKeyDown then
            local down = IsKeyDown((DB().quickKey or ""):match("[^%-]+$") or "-")
            if down then f.seen = true elseif f.seen and down == false then f:Hide() end
        end
    end)
end

local function QuickShow(held)
    if not quick then BuildQuick() end
    quick.atMouse = nil
    if DB().quickMouse then
        local x, y = GetCursorPosition()
        local s = UIParent:GetEffectiveScale()
        quick.atMouse = { x / s, y / s }
    end
    quick.held = held
    quick:Show()
    quick.Layout()
    quick:SetAlpha(0)
end

QuickToggle = function()
    if quick and quick:IsShown() then quick:Hide() else QuickShow(false) end
end

QuickKey = function(down)
    if not HoldMode() then
        if not down then QuickToggle() end
    elseif down then
        QuickShow(true)
    elseif quick and quick:IsShown() and quick.held then
        local tile = quick.tile
        -- A tap that happens to open it under a still mouse uses nothing.
        local x, y = GetCursorPosition()
        local moved = math.abs(x - (quick.x or x)) + math.abs(y - (quick.y or y)) > 4
        if tile and (moved or (quick.age > 0.4 and not quick.atMouse)) then tile.Use() else quick:Hide() end
    end
end

-- The window ----------------------------------------------------------------------------------------------------------

local W, H, TOP, SIDE, TALL = 760, 580, 60, 24, 214   -- TOP: the bar with the tabs; TALL: the lighter plate under it
local IN = W - SIDE * 2
local HALF = (IN - 40) / 2
local pages, page = {}, "home"
local TABS = { { "home", "Home" }, { "quick", "Quick menu" }, { "tracker", "Tracker" }, { "keys", "Keys" }, { "guide", "Guide" } }

local function Page(id)
    local f = CreateFrame("Frame", nil, menu)
    f:SetPoint("TOPLEFT", 1, -TOP)
    f:SetPoint("BOTTOMRIGHT", -1, 1)
    local top = Fill(f, "ARTWORK", LINE)
    top:SetPoint("TOPLEFT")
    top:SetPoint("TOPRIGHT")
    top:SetHeight(1)
    pages[id] = f
    return f
end

-- The lighter plate at the top of a page, edge to edge
local function Plate(f)
    local p = CreateFrame("Frame", nil, f)
    p:SetPoint("TOPLEFT", 0, -1)
    p:SetPoint("TOPRIGHT", 0, -1)
    p:SetHeight(TALL)
    Fill(p, "BACKGROUND", PLATE):SetAllPoints()
    Under(p, LINE)
    return p
end

local function Two(parent, title, about, x, size)  -- a name and, under it, what it is; both on the middle of the row
    local n = Text(parent, size or 15, title)
    n:SetPoint("BOTTOMLEFT", parent, "LEFT", x, 1)
    local a = Text(parent, 13, about, GREY)
    a:SetPoint("TOPLEFT", parent, "LEFT", x, -2)
    return n, a
end

-- Where you are, from the game itself: name of the place and 0..1 on its map
local function Plain(v) if v ~= nil and not (issecretvalue and issecretvalue(v)) then return v end end
local function Where()
    local name = GetRealZoneText and Plain(GetRealZoneText())
    local x, y
    if C_Map and C_Map.GetBestMapForUnit then
        local ok, id = pcall(C_Map.GetBestMapForUnit, "player")
        id = ok and Plain(id)
        if id then
            local good, pos = pcall(C_Map.GetPlayerMapPosition, id, "player")
            if good and pos then x, y = Plain(pos.x), Plain(pos.y) end
        end
    end
    return type(name) == "string" and name ~= "" and name or "Azeroth", x, y
end

-- Found / Not found, Saved / Not saved: green when it is there, red when it is not
local function State(t, what, yes, no)
    OnRefresh(function()
        local ok = ns.Info()[what]
        local c = ok and LIVE or MISS
        t:SetText(ok and yes or no)
        t:SetTextColor(c[1], c[2], c[3])
    end)
end

local function HomePage()
    local f = Page("home")
    local p = Plate(f)
    local land = p:CreateTexture(nil, "BORDER")
    land:SetTexture(DIR .. "v_land")
    land:SetTexCoord(0, 0.882, 0, 0.996)
    land:SetAllPoints()
    land:SetVertexColor(INK[1], INK[2], INK[3], 0.10)
    for i = 1, 9 do  -- marks along the edges, like the frame of a map
        for _, side in ipairs({ "TOP", "BOTTOM" }) do
            local t = Fill(p, "ARTWORK", INK, 0.28)
            t:SetSize(1, i == 5 and 10 or 6)
            t:SetPoint(side, p, side .. "LEFT", (W - 2) * i / 10, 0)
        end
    end
    local ring, dot = Picture(p, "v_ring", 30, ORANGE), Picture(p, "v_dot", 10, ORANGE, "OVERLAY")
    ring:SetAlpha(0.45)
    ring:SetPoint("CENTER", dot, "CENTER")
    Text(p, 15, "You are in", GREY):SetPoint("TOPLEFT", SIDE - 1, -32)
    local place = Text(p, 48, "", INK, LIGHT)
    place:SetPoint("TOPLEFT", SIDE - 3, -54)
    place:SetWidth(W - SIDE * 2)
    place:SetWordWrap(false)
    local spot = Text(p, 16, "")
    spot:SetPoint("TOPLEFT", SIDE - 1, -116)
    local main = Switch(p, ns.Commands[1][7], function() Use(ns.Commands[1]) end)
    main:SetPoint("BOTTOMLEFT", SIDE - 1, 24)
    local words = Text(p, 15, "")
    words:SetPoint("LEFT", main, "RIGHT", 14, 0)
    local shown
    OnRefresh(function()
        if not f:IsVisible() then return end
        local s, name, x, y = ns.Info(), Where()
        if s.inside and s.place then name = s.place end
        if name ~= shown then  -- long names get smaller letters, so they stay on one row
            shown = name
            local size = #name > 26 and 30 or #name > 18 and 38 or 48
            if not place:SetFont(LIGHT, size, "") then place:SetFont(STANDARD_TEXT_FONT, size - 8, "") end
            place:SetText(name)
        end
        spot:SetText(x and y and ("%.1f, %.1f"):format(x * 100, y * 100)
            or s.inside and (s.exact and (s.own and "Exact position" or "Exact position, from DungeonJournal") or s.mini and "Found by the minimap, on monitor 2" or s.room and "The room you are in" or (s.own and "Looking for your position..." or "No position yet: open and close the map (M) once"))
            or "No position here")
        dot:SetShown(x ~= nil and y ~= nil)
        ring:SetShown(x ~= nil and y ~= nil)
        if x and y then
            dot:ClearAllPoints()
            dot:SetPoint("CENTER", p, "TOPLEFT", 420 + math.max(0, math.min(1, x)) * 300, -24 - math.max(0, math.min(1, y)) * 166)
        end
        words:SetText(not s.on and "Off until you log in again" or s.inside and "On, live on your second monitor"
            or s.world and "On, showing the live zone map" or "On, asleep until you enter a dungeon")
    end)

    local ROW = 66
    local function Row(kind, i, right, last)
        local r = CreateFrame(kind, nil, f)
        r:SetSize(HALF, ROW)
        r:SetPoint("TOPLEFT", SIDE - 1 + (right and HALF + 40 or 0), -TALL - 14 - (i - 1) * ROW)
        if not last then Under(r) end
        return r
    end
    for i = 1, 3 do
        local c = ns.Commands[i + 1]
        local r = Row("Frame", i)
        Picture(r, c[5], 24):SetPoint("LEFT")
        Two(r, c[2], c[3], 38)
        Switch(r, c[7], function() Use(c) end):SetPoint("RIGHT")
    end
    local r = Row("Frame", 4, false, true)
    for i, v in ipairs({ { "Live position", "ready", "Ready", "Not available" }, { "Dungeon maps", "plans", "Saved", "Not saved yet" } }) do
        local x = (i - 1) * HALF / 2
        Text(r, 13, v[1], GREY):SetPoint("BOTTOMLEFT", r, "LEFT", x, 1)
        local t = Text(r, 15, "")
        t:SetPoint("TOPLEFT", r, "LEFT", x, -2)
        State(t, v[2], v[3], v[4])
    end
    for i = 1, 3 do
        local c = ns.Commands[i + 4]
        local b = Row("Button", i, true, i == 3)
        local icon = Picture(b, c[5], 24)
        icon:SetPoint("LEFT")
        Two(b, c[2], c[3], 38)
        local verb = Text(b, 15, c[6], ORANGE)
        verb:SetPoint("RIGHT")
        b:SetScript("OnEnter", function() icon:SetVertexColor(ORANGE[1], ORANGE[2], ORANGE[3]) verb:SetTextColor(1, 1, 1) end)
        b:SetScript("OnLeave", function() icon:SetVertexColor(INK[1], INK[2], INK[3]) verb:SetTextColor(ORANGE[1], ORANGE[2], ORANGE[3]) end)
        b:SetScript("OnClick", function()
            if c[1] == "scan" then menu:Hide() end
            Use(c)
            Refresh()
        end)
    end
end

local function QuickPage()
    local f = Page("quick")
    local p = Plate(f)
    -- the same tiles, as you set them; smaller when they don't fit here
    local look = CreateFrame("Frame", nil, p)
    look:SetFrameLevel(p:GetFrameLevel() + 2)
    local Layout = Tiles(look, function(b)
        b:SetScript("OnEnter", function() b.over = true b.Paint() end)
        b:SetScript("OnLeave", function() b.over = false b.Paint() end)
    end)
    local note = Text(p, 12, "", GREY)
    note:SetPoint("BOTTOMLEFT", SIDE - 1, 10)
    local function Changed()
        local w, h = Layout()
        local s = DB().quickScale or 1
        local fit = math.min(s, 158 / h, (IN - 40) / w)
        look:SetSize(w, h)
        look:SetScale(fit)
        look:SetAlpha(DB().quickAlpha or 1)
        look:ClearAllPoints()
        look:SetPoint("CENTER", p, "CENTER", 0, 10)
        note:SetText(fit < s - 0.01 and "Shown smaller here, so it fits" or "")
        if quick then quick.Layout() end
        Refresh()
    end
    f:SetScript("OnShow", Changed)
    local reset = Link(p, "Reset", GREY, function()
        for _, k in ipairs(QUICK) do DB()[k] = nil end
        if quick then quick.atMouse = nil end
        Changed()
    end, 13)
    reset:SetPoint("BOTTOMRIGHT", -SIDE + 7, 4)
    local show = Link(p, "Show it", ORANGE, function() QuickToggle() Refresh() end, 13)
    show:SetPoint("RIGHT", reset, "LEFT", -8, 0)
    OnRefresh(function() show.Set(quick and quick:IsShown() and "Hide it" or "Show it") end)

    -- what is in it
    local bar = CreateFrame("Frame", nil, f)
    bar:SetPoint("TOPLEFT", SIDE - 1, -TALL - 8)
    bar:SetSize(IN, 58)
    Under(bar)
    local all = Everything()
    local title = Text(bar, 15, "In the menu")
    title:SetPoint("LEFT")
    local about = Text(bar, 13, "", GREY)
    about:SetPoint("LEFT", title, "RIGHT", 12, 0)
    local REST = "click to add or remove"
    about:SetText(REST)
    for i, c in ipairs(all) do
        local b = CreateFrame("Button", nil, bar)
        b:SetSize(40, 40)
        b:SetPoint("RIGHT", -(#all - i) * 45, 0)
        local edge = Rounded(b, "BORDER", "r_line")
        local icon = Picture(b, c[5], 22)
        icon:SetPoint("CENTER")
        local n = Text(b, 10, "", ORANGE)
        n:SetPoint("BOTTOMRIGHT", -4, 3)
        local function Paint()
            local place
            for k, q in ipairs(Picked()) do if q[1] == c[1] then place = k end end
            edge(place and ORANGE or LINE, (place or b.over) and 1 or 0.8)
            local col = (place or b.over) and INK or DIM
            icon:SetVertexColor(col[1], col[2], col[3])
            n:SetText(place or "")
        end
        OnRefresh(Paint)
        b:SetScript("OnEnter", function() b.over = true about:SetText(c[2]) Paint() end)
        b:SetScript("OnLeave", function() b.over = false about:SetText(REST) Paint() end)
        b:SetScript("OnClick", function() Pick(c[1]) Changed() end)
    end

    local ROW = 45
    local function Row(i, right, name)
        local r = CreateFrame("Frame", nil, f)
        r:SetSize(HALF, ROW)
        r:SetPoint("TOPLEFT", SIDE - 1 + (right and HALF + 40 or 0), -TALL - 66 - (i - 1) * ROW)
        if i < 5 then Under(r) end
        r.name = Text(r, 15, name)
        r.name:SetPoint("LEFT")
        return r
    end
    Choice(Row(1, false, "Style"), { { "panel", "Panel" }, { "tiles", "Only tiles" } }, function() return DB().quickStyle or "panel" end,
        function(v) DB().quickStyle = v == "tiles" and v or nil Changed() end):SetPoint("RIGHT")
    Choice(Row(1, true, "Direction"), { { "across", "Horizontal" }, { "down", "Vertical" } }, function() return DB().quickDown and "down" or "across" end,
        function(v) DB().quickDown = v == "down" or nil Changed() end):SetPoint("RIGHT")
    local function Line(i, name, key, low, high, step, usual, say)
        local r = Row(i, false, name)
        local value = Text(r, 14, "", GREY)
        value:SetPoint("RIGHT")
        Slide(r, 168, low, high, step, function() return DB()[key] or usual end, function(v) DB()[key] = v Changed() end):SetPoint("RIGHT", -56, 0)
        OnRefresh(function() value:SetText(say(DB()[key] or usual)) end)
        return r
    end
    local function Percent(v) return math.floor(v * 100 + 0.5) .. "%" end
    local function Whole(v) return tostring(math.floor(v + 0.5)) end
    Line(2, "Size", "quickScale", 0.5, 1.5, 0.05, 1, Percent)
    Line(3, "Spacing", "quickGap", 0, 40, 2, 6, Whole)
    local per = Line(4, "In a row", "quickPerRow", 1, #all, 1, 7, Whole)
    OnRefresh(function() per.name:SetText(DB().quickDown and "In a column" or "In a row") end)
    Line(5, "Opacity", "quickAlpha", 0.2, 1, 0.05, 1, Percent)
    for i, v in ipairs({
        { "Names under the icons", function() return not DB().quickNoNames end, function(v) DB().quickNoNames = not v or nil end },
        { "Explain the one under the mouse", function() return not DB().quickNoInfo end, function(v) DB().quickNoInfo = not v or nil end },
        { "Hold the key, let go to use", function() return DB().quickHold ~= false end, function(v) if v then DB().quickHold = nil else DB().quickHold = false end end },
        { "Open at the mouse", function() return DB().quickMouse end, function(v) DB().quickMouse = v or nil if quick then quick.atMouse = nil end end },
    }) do
        Switch(Row(i + 1, true, v[1]), v[2], function(on) v[3](on) Changed() end):SetPoint("RIGHT")
    end
end

local function TrackerPage()
    local f = Page("tracker")
    local ROW = 58
    local function Row(i, title, about, last)
        local r = CreateFrame("Frame", nil, f)
        r:SetSize(IN, ROW)
        r:SetPoint("TOPLEFT", SIDE - 1, -10 - (i - 1) * ROW)
        if not last then Under(r) end
        Two(r, title, about, 0)
        return r
    end
    local function Set(key, v) DB()[key] = v ns.TrackerChanged() end
    Switch(Row(1, "Open automatically", "When you enter a dungeon. Your own key for it: see Keys"), ns.TrackerAuto,
        function(on) Set("noTracker", not on or nil) end):SetPoint("RIGHT")
    Choice(Row(2, "Shape", "Each one remembers where you put it"), { { "panel", "Panel" }, { "list", "List" }, { "bar", "Bar" } }, ns.TrackerShape,
        function(v) Set("trackerShape", v ~= "panel" and v or nil) end):SetPoint("RIGHT")
    Choice(Row(3, "Look", "Like this window, or like the game's own"), { { "hdr", "HdR Map" }, { "blizzard", "Blizzard" } }, ns.TrackerLook,
        function(v) Set("trackerLook", v ~= "hdr" and v or nil) end):SetPoint("RIGHT")
    local function Line(i, title, about, key, low, high, usual)
        local r = Row(i, title, about)
        local value = Text(r, 14, "", GREY)
        value:SetPoint("RIGHT")
        Slide(r, 220, low, high, 0.05, function() return DB()[key] or usual end, function(v) Set(key, v) end):SetPoint("RIGHT", -56, 0)
        OnRefresh(function() value:SetText(math.floor((DB()[key] or usual) * 100 + 0.5) .. "%") end)
    end
    Line(4, "Size", "Of everything. For width and height, pull its lower right corner", "trackerScale", 0.6, 1.6, 1)
    Line(5, "Background", "How much of the game shows through", "trackerBack", 0, 1, 0.95)
    Switch(Row(6, "Rare monsters", "Green ring: one is near you"), function() return not DB().trackerNoRare end,
        function(on) Set("trackerNoRare", not on or nil) end):SetPoint("RIGHT")
    Switch(Row(7, "XP and loot", "XP from monsters, and what the loot sells for at a vendor", true), function() return not DB().trackerNoStats end,
        function(on) Set("trackerNoStats", not on or nil) end):SetPoint("RIGHT")
    Text(f, 13, "The tracker is on the screen while this page is open. Drag it where you like.", GREY):SetPoint("BOTTOMLEFT", SIDE - 1, 22)
    Link(f, "Reset", GREY, function()
        for _, k in ipairs({ "trackerShape", "trackerLook", "trackerScale", "trackerBack", "trackerNoRare", "trackerNoStats", "trackerAt", "trackerSize", "noTracker" }) do DB()[k] = nil end
        ns.TrackerChanged()
        Refresh()
    end, 13):SetPoint("BOTTOMRIGHT", -SIDE + 7, 16)
    f:SetScript("OnShow", function() ns.TrackerTry(true) end)
    f:SetScript("OnHide", function() ns.TrackerTry(false) end)
end

local function KeysPage()
    local f = Page("keys")
    local HELP = "Click a key, then press the new one. Ctrl, Alt and Shift work too. Esc cancels."
    local note = Text(f, 13, HELP, GREY)
    note:SetPoint("BOTTOMLEFT", SIDE - 1, 22)
    local ROW = 102
    local function Row(i, last)
        local r = CreateFrame("Frame", nil, f)
        r:SetSize(IN, ROW)
        r:SetPoint("TOPLEFT", SIDE - 1, -20 - (i - 1) * ROW)
        if not last then Under(r) end
        return r
    end
    local function Key(i, name, title, about)
        local r = Row(i)
        local b = CreateFrame("Button", nil, r)
        b:SetSize(84, 76)
        b:SetPoint("LEFT")
        Rounded(b, "BACKGROUND", "r_fill")(PLATE)
        local edge = Rounded(b, "BORDER", "r_line")
        b.label = Text(b, 24, "", INK, LIGHT)
        b.label:SetPoint("CENTER")
        local n, a = Two(r, title, about, 0, 18)
        n:ClearAllPoints()
        n:SetPoint("BOTTOMLEFT", b, "RIGHT", 20, 1)
        a:ClearAllPoints()
        a:SetPoint("TOPLEFT", b, "RIGHT", 20, -3)
        local function Paint()
            local key = DB()[name]
            local s = b.on and "Press a key" or key and key:gsub("ALT%-", "Alt "):gsub("CTRL%-", "Ctrl "):gsub("SHIFT%-", "Shift ") or "Not set"
            local size = #s > 3 and 17 or 24
            if not b.label:SetFont(LIGHT, size, "") then b.label:SetFont(STANDARD_TEXT_FONT, size - 3, "") end
            b.label:SetText(s)
            local c = (key or b.on) and INK or GREY
            b.label:SetTextColor(c[1], c[2], c[3])
            local w = b.label:GetStringWidth()
            b:SetWidth(math.max(84, (type(w) == "number" and w or 40) + 36))
            edge((b.on or b.over) and ORANGE or LINE)
        end
        local function Stop()
            b.on = false
            b:SetScript("OnKeyDown", nil)
            b:EnableKeyboard(false)
            ns.StopKey = nil
            Refresh()
        end
        b:EnableKeyboard(false)
        b:SetScript("OnEnter", function() b.over = true Paint() end)
        b:SetScript("OnLeave", function() b.over = false Paint() end)
        b:SetScript("OnHide", function() if b.on then Stop() end note:SetText(HELP) end)
        b:SetScript("OnClick", function()
            if InCombatLockdown() then note:SetText("Not possible in combat.") return end
            if b.on then Stop() return end
            if ns.StopKey then ns.StopKey() end   -- only one key at a time
            b.on = true
            ns.StopKey = Stop
            note:SetText(HELP)
            Paint()
            b:EnableKeyboard(true)
            b:SetPropagateKeyboardInput(false)
            b:SetScript("OnKeyDown", function(_, k)
                if k == "UNKNOWN" or k:match("SHIFT$") or k:match("CTRL$") or k:match("ALT$") or k:match("META$") then return end
                if k ~= "ESCAPE" then
                    k = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "") .. k
                    local used = UsedBy(k)
                    for other in pairs(KEYS) do if DB()[other] == k then DB()[other] = nil end end
                    DB()[name] = k
                    Bind()
                    if used then note:SetText("This key was \"" .. used .. "\". It opens this now; Clear gives it back.") end
                end
                Stop()
            end)
        end)
        local clear = Link(r, "Clear", GREY, function()
            if InCombatLockdown() then note:SetText("Not possible in combat.") return end
            DB()[name] = nil
            Bind()
            note:SetText(HELP)
            Refresh()
        end)
        clear:SetPoint("RIGHT", 6, 0)
        OnRefresh(function() Paint() clear:SetShown(DB()[name] ~= nil) return a end)
        return a
    end
    local about = Key(1, "quickKey", "Quick menu", "")
    OnRefresh(function() about:SetText(HoldMode() and "Hold it, move to a command, let go." or "Opens and closes it; one click uses a command.") end)
    Key(2, "key", "This window", "Opens and closes it.")
    Key(3, "trackerKey", "Tracker", "Opens and closes it. Outside a dungeon it shows your last run.")
    local r = Row(4, true)
    Two(r, "Button on the minimap", "Left click opens this window, right click opens the quick menu.", 0, 18)
    Switch(r, function() return not DB().noButton end, function(v) DB().noButton = not v or nil ns.MinimapButton() end):SetPoint("RIGHT")
end

local function GuidePage()
    local f = Page("guide")
    local ROW = 78
    for i, v in ipairs({
        { "Open the program", "HdR Map.exe, from the link below. Once after every PC start." },
        { "Set the display", "Windowed or Windowed (Fullscreen), in the game options." },
        { "Turn on \"Open by itself in dungeons\"", "In the program. It waits by the clock and shows up by itself." },
        { "Your exact position", "Found by itself. Look around for a moment when you enter.", "ready", "Ready", "Not available" },
        { "Save all maps, once", "In a city, with the program on MAP.", "plans", "Saved", "Not saved yet" },
    }) do
        local r = CreateFrame("Frame", nil, f)
        r:SetSize(IN, ROW)
        r:SetPoint("TOPLEFT", SIDE - 1, -12 - (i - 1) * ROW)
        if i < 5 then Under(r) end
        Text(r, 32, tostring(i), ORANGE, LIGHT):SetPoint("LEFT")
        Two(r, v[1], v[2], 54, 17)
        if v[3] then
            local t = Text(r, 13, "", GREY)
            t:SetPoint("RIGHT")
            State(t, v[3], v[4], v[5])
        end
    end
    local t = Text(f, 15, "Stay up to date", GREY)
    t:SetPoint("BOTTOMLEFT", SIDE - 1, 33)
    local box = CreateFrame("EditBox", nil, f)
    box:SetPoint("BOTTOMRIGHT", -SIDE + 1, 22)
    box:SetPoint("LEFT", t, "RIGHT", 14, 0)
    box:SetHeight(40)
    Rounded(box, "BACKGROUND", "r_fill")(PLATE)
    local edge = Rounded(box, "BORDER", "r_line")
    edge(LINE)
    if not box:SetFont(REGULAR, 15, "") then box:SetFont(STANDARD_TEXT_FONT, 13, "") end
    box:SetTextColor(INK[1], INK[2], INK[3])
    box:SetTextInsets(14, 10, 0, 0)
    box:SetAutoFocus(false)
    box:SetText(LINK)
    box:SetScript("OnTextChanged", function(self) if self:GetText() ~= LINK then self:SetText(LINK) end end)
    box:SetScript("OnEditFocusGained", function(self) self:HighlightText() edge(ORANGE) t:SetText("Ctrl+C to copy") end)
    box:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) edge(LINE) t:SetText("Stay up to date") end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
end

local function Build()
    local f = CreateFrame("Frame", "HdRMapMenu", UIParent)
    menu = f
    f:Hide()
    f:SetSize(W, H)
    f:SetPoint("CENTER")
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    Rounded(f, "BACKGROUND", "r_fill")(BACK)
    if UISpecialFrames then table.insert(UISpecialFrames, "HdRMapMenu") end
    Picture(f, "logo_b_s", 34, { 1, 1, 1 }):SetPoint("LEFT", f, "TOPLEFT", SIDE - 6, -TOP / 2)
    local name = Text(f, 16, "HdR Map", INK, MEDIUM)
    name:SetPoint("LEFT", f, "TOPLEFT", SIDE + 38, -TOP / 2)
    local get = C_AddOns and C_AddOns.GetAddOnMetadata
    local version = Text(f, 13, tostring(get and get("HdRMap", "Version") or ""), GREY)
    version:SetPoint("LEFT", name, "RIGHT", 10, -1)
    local close = CreateFrame("Button", nil, f)
    close:SetSize(36, 36)
    close:SetPoint("CENTER", f, "TOPRIGHT", -SIDE - 7, -TOP / 2)
    local x = Picture(close, "i_close", 18, GREY)
    x:SetPoint("CENTER")
    close:SetScript("OnEnter", function() x:SetVertexColor(1, 1, 1) end)
    close:SetScript("OnLeave", function() x:SetVertexColor(GREY[1], GREY[2], GREY[3]) end)
    close:SetScript("OnClick", function() f:Hide() end)
    HomePage() QuickPage() TrackerPage() KeysPage() GuidePage()
    -- the tabs, in the middle of the bar; an orange line under the open one
    local tabs, wide = {}, 0
    for i, t in ipairs(TABS) do
        local b = CreateFrame("Button", nil, f)
        b:SetFrameLevel(f:GetFrameLevel() + 6)
        b.label = Text(b, 15, t[2])
        b.label:SetPoint("CENTER")
        local w = b.label:GetStringWidth()
        b.w = type(w) == "number" and w or 60
        b:SetSize(b.w, TOP)
        local mark = Fill(b, "OVERLAY", ORANGE)
        mark:SetPoint("BOTTOMLEFT", 0, -1)
        mark:SetPoint("BOTTOMRIGHT", 0, -1)
        mark:SetHeight(2)
        local function Paint()
            local on = page == t[1]
            local c = (on or b.over) and INK or GREY
            mark:SetShown(on)
            b.label:SetTextColor(c[1], c[2], c[3])
        end
        OnRefresh(Paint)
        b:SetScript("OnEnter", function() b.over = true Paint() end)
        b:SetScript("OnLeave", function() b.over = false Paint() end)
        b:SetScript("OnClick", function()
            page = t[1]
            for id, p in pairs(pages) do p:SetShown(id == page) end
            Refresh()
        end)
        tabs[i], wide = b, wide + b.w + (i > 1 and 28 or 0)
    end
    local function Wide(t) local w = Plain(t:GetStringWidth()) return type(w) == "number" and w or 90 end
    local at = math.max((W - wide) / 2 + 14, SIDE + 38 + Wide(name) + 10 + Wide(version) + 30)  -- clear of the version
    for _, b in ipairs(tabs) do b:SetPoint("TOPLEFT", at, 0) at = at + b.w + 28 end
    -- the edge goes last, over the plates
    local rim = CreateFrame("Frame", nil, f)
    rim:SetAllPoints()
    rim:SetFrameLevel(f:GetFrameLevel() + 8)
    Rounded(rim, "BORDER", "r_line")(LINE)
    -- The page follows what happens while the window is open.
    local wait = 0
    f:SetScript("OnUpdate", function(_, dt)
        wait = wait + dt
        if wait < 0.25 then return end
        wait = 0
        Refresh()
    end)
end

local function Open(id)
    if not menu then Build() end
    page = id or page
    for k, p in pairs(pages) do p:SetShown(k == page) end
    menu:Show()
    Refresh()
end
Toggle = function() if menu and menu:IsShown() then menu:Hide() else Open() end end
ns.ToggleMenu = Toggle
ns.OpenMenu = function(id) Open(id) end
ns.ToggleQuick = QuickToggle
function HdRMap_Toggle() Toggle() end   -- the game's own addon list next to the minimap

-- Minimap -------------------------------------------------------------------------------------------------------------

-- Interfaces that collect minimap buttons (DaylightUI, for one) find it by its name; otherwise it sits on the edge.
local button
local function PlaceButton()
    if not button or button:GetParent() ~= Minimap then return end
    local a = math.rad(DB().angle or 225)
    local r = (Minimap:GetWidth() or 140) / 2 + 8
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function MakeButton()
    if button or not Minimap then return end
    local b = CreateFrame("Button", "HdRMapMinimapButton", Minimap)
    button = b
    b:SetSize(32, 32)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 8)
    b.background = b:CreateTexture(nil, "BACKGROUND")
    b.background:SetSize(20, 20)
    b.background:SetPoint("CENTER")
    b.background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(22, 22)
    b.icon:SetPoint("CENTER")
    b.icon:SetTexture(DIR .. LOGO .. "_mm")
    b.border = b:CreateTexture(nil, "OVERLAY")
    b.border:SetSize(54, 54)
    b.border:SetPoint("TOPLEFT")
    b.border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    b:RegisterForClicks("AnyUp")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnClick", function(_, mouse) if mouse == "RightButton" then QuickToggle() else Toggle() end end)
    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local x, y = GetCursorPosition()
            local s = Minimap:GetEffectiveScale()
            if mx and s then DB().angle = math.deg(math.atan2(y / s - my, x / s - mx)); PlaceButton() end
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("HdR Map", ORANGE[1], ORANGE[2], ORANGE[3])
        GameTooltip:AddLine("Left click: the window", 0.9, 0.9, 0.9)
        GameTooltip:AddLine("Right click: the quick menu", 0.9, 0.9, 0.9)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function ns.MinimapButton()
    MakeButton()
    if not button then return end
    button:SetShown(not DB().noButton)
    PlaceButton()
end
MakeButton()   -- early, so collectors that look at login find it

-- Login ---------------------------------------------------------------------------------------------------------------

local function Welcome()
    if DB().welcome then return end
    if InCombatLockdown() then C_Timer.After(5, Welcome); return end
    DB().welcome = 1
    print("|cfff2a154HdR Map|r is installed. Type |cfff2a154/hdrmap|r or click its button on the minimap to see how to use it.")
    Open("guide")
end

-- Until 0.2.0.2 the folder was called HdRMapMod. If it is still there, the game loads it first (OptionalDeps), so its
-- settings are already in HdRMapModDB and get saved under the new name too. Then the old one is turned off.
local function LeaveOldFolder()
    local a = C_AddOns
    if not (a and a.IsAddOnLoaded and a.DisableAddOn and a.IsAddOnLoaded("HdRMapMod")) then return end
    a.DisableAddOn("HdRMapMod")
    print("|cfff2a154HdR Map|r: your settings moved to the new folder, HdRMap. Type |cfff2a154/reload|r now. After that you can delete the old folder, HdRMapMod.")
end

local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_REGEN_DISABLED")
login:RegisterEvent("PLAYER_LOGIN")
login:RegisterEvent("PLAYER_REGEN_ENABLED")
login:SetScript("OnEvent", function(_, event)
    -- A fight starts while a page waits for a new key: give the keyboard back at once.
    if event == "PLAYER_REGEN_DISABLED" then if ns.StopKey then ns.StopKey() end return end
    if event == "PLAYER_LOGIN" or bindLater then Bind() end
    if event == "PLAYER_LOGIN" then
        LeaveOldFolder()
        if HdRMapModDB then HdRMapModDB.trace = nil end       -- what the trial version wrote down
        ns.MinimapButton()
        C_Timer.After(5, Welcome)
    end
end)
