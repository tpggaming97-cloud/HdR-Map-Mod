-- HdR Map: the tracker, a small window in the game while you are in a dungeon: how long you are in, the XP from monsters, what the
-- loot is worth at a vendor, and the faces of the bosses and the rare ones, with an X on the dead. The dead bosses go to the
-- window on the second monitor too, through ns.Killed.
-- What the game keeps secret from addons (names of monsters, on some clients) is treated as missing. A rare one is then known
-- only as "a rare monster", which the game does tell; its face is drawn by the game itself.

local _, ns = ...
local U = ns.UI
local INK, GREY, LINE, BACK, ORANGE, LIVE, MISS = U.INK, U.GREY, U.LINE, U.BACK, U.ORANGE, U.LIVE, U.MISS
local DIR = "Interface\\AddOns\\HdRMap\\"
local WIDTH, PAD, GAP = 318, 16, 9
local AWAY = 1800          -- seconds outside after which the same dungeon counts as a new run

local function DB()
    HdRMapModDB = HdRMapModDB or {}
    return HdRMapModDB
end
local function Plain(v) if v ~= nil and not (issecretvalue and issecretvalue(v)) then return v end end
local function Words(v) v = Plain(v) return type(v) == "string" and v or nil end

-- The run --------------------------------------------------------------------------------------------------------------

-- HdRMapModDB.run = { map, start, seen, xp, loot, dead = { [boss] = seconds }, rare = { [place in the list or 0] = "up" or seconds } }
-- Kept in the saved settings, so a /reload, a death or a lost connection changes nothing.
local run, bosses, rares, byName, byId   -- of the dungeon you are in; nil outside
local dirty                              -- the window has to be drawn again

local function NewRun(iid)
    DB().run = { map = iid, start = time(), seen = time(), xp = 0, loot = 0, dead = {}, rare = {} }
    return DB().run
end

local function Enter(iid)
    bosses, rares, byName, byId = {}, {}, {}, {}
    local seen = {}
    for _, p in ipairs(ns.Dungeons[iid].pages) do
        for _, b in ipairs(p.bosses) do
            if not seen[b[1]] then
                seen[b[1]] = true
                bosses[#bosses + 1] = { n = b[1], name = b[4] }
            end
        end
    end
    table.sort(bosses, function(a, b) return a.n < b.n end)
    if #bosses == 0 then
        for n, b in ipairs(ns.Unplanned[iid] or {}) do bosses[n] = { n = n, name = b[2], id = b[1] } end
    end
    for i, r in ipairs(ns.Rares[iid] or {}) do rares[i] = { n = -i, name = r[2], id = r[1] } end
    for _, list in ipairs({ bosses, rares }) do
        for _, o in ipairs(list) do
            byName[o.name:lower()] = o.n
            local id = o.id or ns.Faces and ns.Faces[iid] and ns.Faces[iid][o.n]
            if o.id then byId[id] = o.n elseif id and id < 0 then byId[-id] = o.n end
        end
    end
    run = DB().run
    if not run or run.map ~= iid or time() - run.seen > AWAY then run = NewRun(iid) end
    ns.Killed = run.dead
    dirty = true
end

local function Leave()
    run, bosses, rares, byName, byId, ns.Killed = nil, nil, nil, nil, nil, nil
    dirty = true
end

-- n: a boss by its number on the plan, a rare one below zero, 0 for a rare one nobody knows by name
local function Kill(n)
    local list, k = n > 0 and run.dead or run.rare, math.abs(n)
    if type(list[k]) == "number" then return end
    list[k] = time() - run.start
    dirty = true
end
local function Spawned(n)
    if n > 0 or run.rare[-n] then return end
    run.rare[-n] = "up"
    dirty = true
end
local function KillName(name)
    local n = name and byName[name:lower()]
    if n then Kill(n) end
    return n ~= nil
end

-- A fight was won: by its number, and by the names of those who were in it.
local function Won(fight, name, units)
    fight = Plain(fight)
    for _, n in ipairs(fight and ns.Fights[fight] or {}) do
        if n < 0 and not rares[-n] then n = nil end
        if n then Kill(n) end
    end
    KillName(Words(name))
    units = Plain(units)
    if type(units) ~= "table" or canaccesstable and not canaccesstable(units) then return end
    for _, u in ipairs(units) do
        local id = Plain(u.creatureID)
        if id and byId[id] then Kill(byId[id]) else KillName(Words(u.creatureName)) end
    end
end

-- Who is near: what you point at, what you chose, and everything with a name bar.
local UNITS = { "target", "mouseover" }
for i = 1, 40 do UNITS[#UNITS + 1] = "nameplate" .. i end
local stranger             -- the unit whose face belongs to the rare one without a name
local function Look(unit)
    if not Plain(UnitExists(unit)) then return end
    local guid, name = Words(UnitGUID(unit)), Words(UnitName(unit))
    local id = guid and tonumber(guid:match("^Creature%-.-%-(%d+)%-%x+$"))
    local n = id and byId[id] or name and byName[name:lower()]
    if not n then
        if name or id then return end                            -- known, and nobody on our lists
        local kind = Words(UnitClassification(unit))
        if kind ~= "rare" and kind ~= "rareelite" or Plain(UnitPlayerControlled(unit)) then return end
        if ns.Rares[run.map] and ns.Rares[run.map].mixed then return end
        n = #rares == 1 and -1 or 0
    end
    if Plain(UnitIsDead(unit)) then
        if n ~= 0 or run.rare[0] then Kill(n) end
    else
        if n == 0 and stranger == nil then stranger, dirty = unit, true end
        Spawned(n)
    end
end

-- Loot and XP ----------------------------------------------------------------------------------------------------------

-- A sentence of the game ("You receive loot: %sx%d.") as a pattern, in every language. Only its first `keep` blanks are needed.
local function Pattern(text, keep)
    if type(text) ~= "string" then return nil end
    text = text:gsub("%%%d%$", "%%")                             -- %1$s
    if keep then
        local at = 0
        for _ = 1, keep do at = select(2, text:find("%%[sd]", at + 1)) or #text end
        text = text:sub(1, at)
    end
    text = text:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.-)"):gsub("%%d", "(%%d+)")
    return "^" .. text .. (keep and "" or "$")
end
local XP = Pattern(COMBATLOG_XPGAIN_FIRSTPERSON or "%s dies, you gain %d experience.", 2)
local MANY = Pattern(LOOT_ITEM_SELF_MULTIPLE or "You receive loot: %sx%d.")
local ONE = Pattern(LOOT_ITEM_SELF or "You receive loot: %s.")
local COINS = { { GOLD_AMOUNT or "%d Gold", 10000 }, { SILVER_AMOUNT or "%d Silver", 100 }, { COPPER_AMOUNT or "%d Copper", 1 } }
for _, c in ipairs(COINS) do c[1] = Pattern(c[1]):sub(2, -2) end

local waiting = {}         -- things whose price the game has not loaded yet
local function Price(item, count)
    local price = Plain((select(11, C_Item.GetItemInfo(item))))
    if not price then return false end
    run.loot = run.loot + price * count
    dirty = true
    return true
end

local function Loot(text)
    if not text then return end
    local item, count = text:match(MANY)
    if not item then item = text:match(ONE) end
    item = item and item:match("item:[%-%d:]+")
    if item and not Price(item, tonumber(count) or 1) then waiting[#waiting + 1] = { item, tonumber(count) or 1, GetTime() } end
end

local function Money(text)
    if not text then return end
    for _, c in ipairs(COINS) do run.loot = run.loot + (tonumber(text:match(c[1])) or 0) * c[2] end
    dirty = true
end

local function Monster(text)
    if not text then return end
    local name, xp = text:match(XP)
    if not xp then return end                                    -- a quest or a new place, not a monster
    run.xp = run.xp + tonumber(xp)
    dirty = true
    KillName(name)
end

-- The window -----------------------------------------------------------------------------------------------------------

local function Clock(s)
    s = math.max(0, math.floor(s))
    if s >= 3600 then return ("%d:%02d:%02d"):format(s / 3600, s / 60 % 60, s % 60) end
    return ("%d:%02d"):format(s / 60, s % 60)
end
local function Thousands(v)
    local s, n = tostring(math.floor(v)), 1
    while n > 0 do s, n = s:gsub("^(%d+)(%d%d%d)", "%1,%2") end
    return s
end
local function Coins(v)
    local out = {}
    for _, c in ipairs({ { 10000, "g", "f2c94c" }, { 100, "s", "b9bdc6" }, { 1, "c", "d08a5a" } }) do
        local k = math.floor(v / c[1])
        v = v % c[1]
        if k > 0 and #out < 2 then out[#out + 1] = k .. "|cff" .. c[3] .. c[2] .. "|r" end
    end
    return #out > 0 and table.concat(out, " ") or "0"
end

-- Faces of creatures we know by number only, asked from the game with a model nobody sees and kept (like LearnFaces in HdRMap.lua).
local learner, asking, askedAt, asked = nil, nil, 0, {}
local function FaceOf(o)
    local known = ns.Look and not o.id and ns.Look(run.map, o.n)
    if known then return known end
    DB().npcFaces = DB().npcFaces or {}
    return o.id and DB().npcFaces[o.id] or nil
end
local function Learn(now)
    if asking then
        local ok, look = pcall(learner.GetDisplayInfo, learner)
        look = ok and Plain(look)
        if type(look) == "number" and look > 0 and now - askedAt > 0.2 then
            DB().npcFaces[asking] = look
            dirty = true
        elseif now - askedAt < 2 then return end
        asking = nil
        learner:Hide()
    end
    if InCombatLockdown() then return end
    for _, list in ipairs({ bosses, rares }) do
        for _, o in ipairs(list) do
            if o.id and not asked[o.id] and not FaceOf(o) then
                if not learner then
                    learner = CreateFrame("PlayerModel", nil, UIParent)
                    learner:SetSize(1, 1)
                    learner:SetPoint("TOPLEFT")
                    learner:SetAlpha(0)
                end
                asked[o.id], asking, askedAt = true, o.id, now
                learner:Show()
                pcall(learner.ClearModel, learner)
                pcall(learner.SetCreature, learner, o.id)
                return
            end
        end
    end
end

local win
local faces = {}

local function Status(o)
    local v
    if o.n > 0 then v = run.dead[o.n] else v = run.rare[-o.n] end
    return v == "up" and "up" or v and "dead" or o.n > 0 and "alive" or "unseen", v
end

local function Tip(b)
    local o = b.o
    if not o or not run then return end
    local s, at = Status(o)
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    GameTooltip:SetText(o.name, 1, 1, 1)
    GameTooltip:AddLine(s == "dead" and "Killed at " .. Clock(at) or s == "up" and "Spawned: seen in this run" or s == "alive" and "Alive"
        or "Not seen yet. Shows up when it is near you, with enemy nameplates on.", GREY[1], GREY[2], GREY[3], true)
    GameTooltip:AddLine("Right-click: " .. (s == "dead" and "not dead" or "dead"), ORANGE[1], ORANGE[2], ORANGE[3])
    GameTooltip:Show()
end

local function Circle(parent, size, layer, sub)
    local t = parent:CreateTexture(nil, layer, nil, sub)
    t:SetSize(size, size)
    t:SetPoint("CENTER")
    local mask = parent:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(t)
    t:AddMaskTexture(mask)
    return t
end

local function Face(i)
    local b = faces[i]
    if b then return b end
    b = CreateFrame("Button", nil, win)
    faces[i] = b
    b.ring = Circle(b, 10, "BACKGROUND", 0)                      -- green: a rare one that is here
    b.ring:SetColorTexture(LIVE[1], LIVE[2], LIVE[3])
    b.edge = Circle(b, 10, "BACKGROUND", 1)
    b.edge:SetColorTexture(BACK[1], BACK[2], BACK[3])
    b.back = Circle(b, 10, "BACKGROUND", 2)
    b.back:SetColorTexture(0, 0, 0)
    b.skull = b:CreateTexture(nil, "BORDER")
    b.skull:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
    b.skull:SetPoint("CENTER")
    b.pic = Circle(b, 10, "ARTWORK", 0)
    b.dark = Circle(b, 10, "ARTWORK", 1)
    b.dark:SetColorTexture(0, 0, 0, 0.65)
    b.x = b:CreateTexture(nil, "OVERLAY")
    b.x:SetTexture(DIR .. "i_dead")
    b.x:SetVertexColor(MISS[1], MISS[2], MISS[3])
    b.x:SetPoint("CENTER")
    b:RegisterForClicks("RightButtonUp")
    b:SetScript("OnClick", function()
        if not run or not b.o then return end
        local n = b.o.n
        if Status(b.o) ~= "dead" then Kill(n)
        elseif n > 0 then run.dead[n] = nil
        else run.rare[-n] = nil end
        dirty = true
        Tip(b)
    end)
    b:SetScript("OnEnter", Tip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    win.Drag(b)
    return b
end

local function Paint(b, o, size)
    b.o = o
    b:SetSize(size, size)
    b.ring:SetSize(size + 8, size + 8)
    b.edge:SetSize(size + 4, size + 4)
    b.skull:SetSize(size * 0.55, size * 0.55)
    b.x:SetSize(size * 0.72, size * 0.72)
    for _, t in ipairs({ b.back, b.pic, b.dark }) do t:SetSize(size, size) end
    local s = Status(o)
    local look = o.n ~= 0 and FaceOf(o)
    if look ~= b.look or o.n ~= b.n then
        b.look, b.n = look, o.n
        b.has = look and SetPortraitTextureFromCreatureDisplayID and pcall(SetPortraitTextureFromCreatureDisplayID, b.pic, look) or false
    end
    if o.n == 0 and stranger then
        b.has = pcall(SetPortraitTexture, b.pic, stranger)
        stranger = false                                         -- once is enough, the picture stays
    end
    b.pic:SetShown(b.has)
    b.skull:SetShown(not b.has)
    b.pic:SetDesaturated(s == "unseen")
    b.pic:SetAlpha(s == "unseen" and 0.4 or 1)
    b.skull:SetAlpha(s == "unseen" and 0.3 or 0.8)
    b.ring:SetShown(s == "up")
    b.edge:SetShown(s == "up")
    b.dark:SetShown(s == "dead")
    b.x:SetShown(s == "dead")
    b:Show()
end

local UNKNOWN = { n = 0, name = "A rare monster" }
local function Draw()
    dirty = false
    win.title:SetText(win.place or ns.Dungeons[run.map].name)
    win.xp:SetText(Thousands(run.xp))
    win.loot:SetText(Coins(run.loot))
    local many = #bosses > 10
    local size, per = many and 40 or 49, many and 6 or 5
    local used, y = 0, 100
    local function Rows(list)
        for i, o in ipairs(list) do
            used = used + 1
            local b = Face(used)
            Paint(b, o, size)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", PAD + (i - 1) % per * (size + GAP), -y - math.floor((i - 1) / per) * (size + GAP))
        end
        y = y + math.ceil(#list / per) * (size + GAP)
    end
    Rows(bosses)
    local extra = {}
    for i, r in ipairs(rares) do extra[i] = r end
    if run.rare[0] then extra[#extra + 1] = UNKNOWN end
    win.rare:SetShown(#extra > 0)
    if #extra > 0 then
        win.rare:ClearAllPoints()
        win.rare:SetPoint("TOPLEFT", PAD, -y - 3)
        y = y + 28
        Rows(extra)
    end
    for i = used + 1, #faces do faces[i]:Hide() end
    win:SetHeight(y - GAP + PAD)
end

-- The window on the second monitor looks at the minimap on this screen: nothing may lie on it.
local function OffMinimap()
    if not Minimap or not Plain(Minimap:IsVisible()) then return end
    local l, b, w, h = Minimap:GetScaledRect()
    local l2, b2, w2, h2 = win:GetScaledRect()
    l, b, w, h, l2, b2, w2, h2 = Plain(l), Plain(b), Plain(w), Plain(h), Plain(l2), Plain(b2), Plain(w2), Plain(h2)
    if not (l and b and w and h and l2 and b2 and w2 and h2) then return end
    if l2 >= l + w or l2 + w2 <= l or b2 >= b + h or b2 + h2 <= b then return end
    local s = UIParent:GetEffectiveScale()
    local x = l - w2 - 12 >= 0 and l - w2 - 12 or l + w + 12     -- to the left of it, or to the right where there is no room
    DB().trackerX, DB().trackerY = x / s, (b2 + h2) / s
    win.Place()
end

local function Build()
    local f = CreateFrame("Frame", "HdRMapTracker", UIParent)
    win = f
    f:Hide()
    f:SetFrameStrata("LOW")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetSize(WIDTH, 200)
    U.Rounded(f, "BACKGROUND", "r_fill", -8)(BACK, 0.94)
    U.Rounded(f, "BORDER", "r_line")(LINE)
    function f.Place()
        local s = DB().trackerScale or 1
        f:SetScale(s)
        f:ClearAllPoints()
        if DB().trackerX then f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", DB().trackerX / s, DB().trackerY / s)
        else f:SetPoint("LEFT", UIParent, "LEFT", 24, 80) end
    end
    local function Keep()
        local s = f:GetScale()
        local x, y = Plain(f:GetLeft()), Plain(f:GetTop())
        if x and y then DB().trackerX, DB().trackerY = x * s, y * s end
    end
    function f.Drag(b)
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnDragStart", function() f:StartMoving() end)
        b:SetScript("OnDragStop", function()
            f:StopMovingOrSizing()
            f:SetUserPlaced(false)
            Keep()
            f.Place()
            OffMinimap()
        end)
    end
    f.Drag(f)
    f.title = U.Text(f, 16, "", INK, U.MEDIUM)
    f.title:SetPoint("TOPLEFT", PAD, -14)
    f.title:SetWidth(WIDTH - PAD * 2 - 56)
    f.title:SetWordWrap(false)
    local function Button(icon, x, tip, click)
        local b = CreateFrame("Button", nil, f)
        b:SetSize(26, 26)
        b:SetPoint("TOPRIGHT", x, -9)
        local t = U.Picture(b, icon, 14, GREY)
        t:SetPoint("CENTER")
        b:SetScript("OnEnter", function()
            t:SetVertexColor(1, 1, 1)
            GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
            GameTooltip:SetText(tip, 1, 1, 1)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() t:SetVertexColor(GREY[1], GREY[2], GREY[3]) GameTooltip:Hide() end)
        b:SetScript("OnClick", click)
    end
    Button("i_reset", -36, "Start again from zero", function()
        if not run then return end
        run = NewRun(run.map)
        ns.Killed, stranger, dirty = run.dead, nil, true
    end)
    Button("i_close", -10, "Hide. /hdrmap tracker brings it back", function() SlashCmdList.HDRMAPMOD("tracker") end)
    for _, v in ipairs({ { "clock", "Time", 0 }, { "xp", "Mobs XP", 92 }, { "loot", "Loot value", 190 } }) do
        U.Text(f, 13, v[2], GREY):SetPoint("TOPLEFT", PAD + v[3], -40)
        f[v[1]] = U.Text(f, 20, "0", INK, U.LIGHT)
        f[v[1]]:SetPoint("TOPLEFT", PAD + v[3], -56)
    end
    local line = U.Fill(f, "ARTWORK", LINE)
    line:SetPoint("TOPLEFT", PAD, -88)
    line:SetPoint("TOPRIGHT", -PAD, -88)
    line:SetHeight(1)
    f.rare = U.Text(f, 13, "Rare", GREY)
    -- the corner: pull it to make the window bigger or smaller
    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -3, 3)
    local t = grip:CreateTexture(nil, "ARTWORK")
    t:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    t:SetAllPoints()
    t:SetAlpha(0.5)
    grip:SetScript("OnMouseDown", function()
        Keep()
        local left = (DB().trackerX or 0) * UIParent:GetEffectiveScale()
        grip:SetScript("OnUpdate", function()
            local wide = ((GetCursorPosition()) - left) / UIParent:GetEffectiveScale()
            DB().trackerScale = math.max(0.6, math.min(1.6, wide / WIDTH))
            f.Place()
        end)
    end)
    local function Stop() grip:SetScript("OnUpdate", nil) end
    grip:SetScript("OnMouseUp", function() Stop() OffMinimap() end)
    grip:SetScript("OnHide", Stop)
    f.Place()
end

-- On and off -----------------------------------------------------------------------------------------------------------

function ns.TrackerOn() return not DB().noTracker end
function ns.TrackerToggle()
    DB().noTracker = not DB().noTracker or nil
    dirty = true
    print("|cfff2a154HdR Map|r: the tracker is " .. (ns.TrackerOn() and "on. It shows in dungeons." or "hidden. /hdrmap tracker brings it back."))
end
local Commands = SlashCmdList.HDRMAPMOD
SlashCmdList.HDRMAPMOD = function(msg)
    if (msg or ""):lower():match("^%s*(.-)%s*$") == "tracker" then ns.TrackerToggle() else Commands(msg) end
end

local EVENTS = {
    ENCOUNTER_END = function(id, name, _, _, success, units) if Plain(success) == 1 then Won(id, name, units) end end,
    BOSS_KILL = function(id, name) Won(id, name) end,
    CHAT_MSG_COMBAT_XP_GAIN = function(text) Monster(Words(text)) end,
    CHAT_MSG_LOOT = function(text) Loot(Words(text)) end,
    CHAT_MSG_MONEY = function(text) Money(Words(text)) end,
}
local RESET = Pattern(INSTANCE_RESET_SUCCESS or "%s has been reset.")
local host = CreateFrame("Frame", "HdRMapTrackerHost")
for e in pairs(EVENTS) do host:RegisterEvent(e) end
host:RegisterEvent("CHAT_MSG_SYSTEM")
host:SetScript("OnEvent", function(_, event, ...)
    if event == "CHAT_MSG_SYSTEM" then
        local text, old = Words((...)), DB().run
        local name = text and old and not run and text:match(RESET)
        -- the name the game gave the dungeon when you were in it, in your language
        if name and name == old.place then DB().run = nil end
    elseif run then EVENTS[event](...) end
end)

local function Here()
    local inside, kind = IsInInstance()
    if not Plain(inside) or kind ~= "party" and kind ~= "raid" then return nil end
    local name, _, _, _, _, _, _, iid = GetInstanceInfo()
    iid = Plain(iid)
    if not iid or not ns.Dungeons[iid] then return nil end
    return iid, Words(name)
end

local last, lookAt, shown = 0, 0, nil
host:SetScript("OnUpdate", function(_, dt)
    last = last + dt
    if last < 0.2 then return end
    last = 0
    local now = GetTime()
    local iid, place = Here()
    if (run and run.map) ~= iid then
        if run then Leave() end
        stranger = nil
        if iid then Enter(iid) end
    end
    if run then
        run.seen, run.place = time(), place or run.place
        if now >= lookAt then
            lookAt = now + 0.4
            for _, u in ipairs(UNITS) do Look(u) end
            for i = #waiting, 1, -1 do
                local w = waiting[i]
                if Price(w[1], w[2]) or now - w[3] > 20 then table.remove(waiting, i) end
            end
        end
    end
    -- The maps are copied from the screen: the tracker steps aside while M is open.
    local show = run and ns.TrackerOn() and ns.Info().on and not (WorldMapFrame and WorldMapFrame:IsShown()) or false
    if show and not win then Build() end
    if show ~= shown and win then
        shown = show
        if show then win.place, dirty = place, true end
        win:SetShown(show)
    end
    if not show then return end
    Learn(now)
    if dirty then
        Draw()
        OffMinimap()
    end
    local clock = Clock(time() - run.start)
    if clock ~= win.now then
        win.now = clock
        win.clock:SetText(clock)
    end
end)
