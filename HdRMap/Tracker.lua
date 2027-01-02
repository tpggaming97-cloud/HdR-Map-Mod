-- HdR Map: the tracker, a small window in the game while you are in a dungeon: how long the run takes, the XP from monsters, what the
-- loot is worth at a vendor, and the faces of the bosses and the rare ones, with an X on the dead. The dead bosses go to the
-- window on the second monitor too, through ns.Killed.
-- What the game keeps secret from addons (names of monsters, on some clients) is treated as missing. A rare one is then known
-- only as "a rare monster", which the game does tell; its face is drawn by the game itself.

local _, ns = ...
local U = ns.UI
local INK, GREY, LINE, BACK, ORANGE, LIVE, MISS = U.INK, U.GREY, U.LINE, U.BACK, U.ORANGE, U.LIVE, U.MISS
local DIR = "Interface\\AddOns\\HdRMap\\"
local PAD = 16
local AWAY = 5400          -- seconds outside after which the same dungeon counts as a new run
-- The last boss of a dungeon, or of each of its parts (by the numbers on our plans): with it dead the clock stops. Where
-- nothing is written, all bosses have to be dead.
local ENDS = {
    [33] = { 7 }, [34] = { 5 }, [36] = { 7 }, [43] = { 8 }, [47] = { 5 }, [48] = { 7 }, [70] = { 8 }, [90] = { 5 }, [109] = { 3 },
    [129] = { 4 }, [189] = { 2, 4, 5, 8 }, [209] = { 8 }, [229] = { 9, 14 }, [230] = { 19 }, [289] = { 13 }, [309] = { 10 }, [329] = { 8, 14 },
    [349] = { 8 }, [409] = { 10 }, [429] = { 5, 10, 17 }, [469] = { 8 }, [509] = { 6 }, [531] = { 9 }, [533] = { 15 },
}
-- Bosses that only come when players call them, or that nobody has to kill: they are in the tracker from the moment you meet
-- them, and count neither for the clock nor in "3 / 14".
local EXTRA = { [229] = { 15, 16 }, [230] = { 21, 22 }, [289] = { 14, 15 }, [329] = { 15, 16, 17 }, [429] = { 18, 19 }, [3052] = { 9 } }
-- Bosses that stand there like the others but can be walked past: the clock does not wait for them.
local SKIP = { [2959] = { 2 }, [2970] = { 5 }, [2998] = { 3 }, [2999] = { 3, 4 }, [3001] = { 1, 2, 5, 9 }, [3039] = { 4, 5 } }

local function DB()
    HdRMapModDB = HdRMapModDB or {}
    return HdRMapModDB
end
local function Plain(v) if v ~= nil and not (issecretvalue and issecretvalue(v)) then return v end end
local function Words(v) v = Plain(v) return type(v) == "string" and v or nil end

-- The run --------------------------------------------------------------------------------------------------------------

-- HdRMapModDB.run = { map, start (the first kill; nil before), seen, xp, loot, open, over (done, and you went out), dead = { [boss] = seconds }, met = { [extra boss] = true }, rare = { [place in the list or 0] = "up" or seconds } }
-- Kept in the saved settings, so a /reload, a death or a lost connection changes nothing.
local run, bosses, rares, byName, byId   -- of the dungeon you are in; nil outside
local view                               -- what stands there is not being played: "sample" or "last", your last run, outside
local dirty                              -- the window has to be drawn again
local purse, shop                        -- your money, and whether a vendor is open

local function NewRun(iid)
    DB().run = { map = iid, seen = time(), xp = 0, loot = 0, dead = {}, rare = {} }
    return DB().run
end

local function Enter(iid, how, sample)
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
    for _, b in ipairs(bosses) do
        for _, n in ipairs(EXTRA[iid] or {}) do if b.n == n then b.extra = true end end
        for _, n in ipairs(SKIP[iid] or {}) do if b.n == n then b.skip = true end end
    end
    table.sort(bosses, function(a, b) return a.n < b.n end)
    for i, r in ipairs(ns.Rares[iid] or {}) do rares[i] = { n = -i, name = r[2], id = r[1] } end
    for _, list in ipairs({ bosses, rares }) do
        for _, o in ipairs(list) do
            byName[o.name:lower()] = o.n
            local id = o.id or ns.Faces and ns.Faces[iid] and ns.Faces[iid][o.n]
            if o.id then byId[id] = o.n elseif id and id < 0 then byId[-id] = o.n end
        end
    end
    dirty, view = true, how
    run = sample or DB().run
    if view then return end
    purse, shop = Plain(GetMoney()), false
    if not run or run.map ~= iid or time() - run.seen > AWAY then run = NewRun(iid) end
    ns.Killed = run.dead
end

-- Seconds the run took, once it is done: until the last boss that died.
local function Done()
    local last, when, all = nil, -1, true
    for _, b in ipairs(bosses) do
        local at = run.dead[b.n]
        if b.extra then at = nil elseif not at and not b.skip then all = false end
        if at and at >= when then last, when = b.n, at end
    end
    if not run.start or not last then return nil end
    if all then return when end
    local ends, finish = ENDS[run.map], nil
    if not ends then return nil end
    for i = #ends, 1, -1 do if not finish or ends[i] >= last then finish = ends[i] end end
    return run.dead[finish] and when or nil
end

local function Leave()
    if not view and Done() and not Plain(UnitIsGhost("player")) then run.over = true end
    view = nil
    run, bosses, rares, byName, byId, ns.Killed = nil, nil, nil, nil, nil, nil
    dirty = true
end

-- Something died: the clock runs from the first one. After a run that was done and left, it belongs to a new run.
local function Begin()
    if run.over then
        local old = run
        run = NewRun(old.map)
        run.place, run.open, ns.Killed, dirty = old.place, old.open, run.dead, true
    end
    run.start = run.start or time()
end

-- n: a boss by its number on the plan, a rare one below zero, 0 for a rare one nobody knows by name
local function Kill(n)
    local list, k = n > 0 and run.dead or run.rare, math.abs(n)
    if type(list[k]) == "number" then return end
    if n < 0 and run.rare[0] == "up" then run.rare[0] = nil end  -- now we know who that was
    list[k] = run.start and time() - run.start or 0
    dirty = true
end
local function Spawned(n)
    if n > 0 then
        run.met = run.met or {}
        if not run.met[n] then run.met[n], dirty = true, true end
        return
    end
    if run.rare[-n] then return end
    run.rare[-n] = "up"
    dirty = true
end
local function Met(fight, name)
    for _, n in ipairs(Plain(fight) and ns.Fights[fight] or {}) do if n > 0 then Spawned(n) end end
    local n = Words(name) and byName[name:lower()]
    if n then Spawned(n) end
end
local function KillName(name)
    local n = name and byName[name:lower()]
    if n then Kill(n) end
    return n ~= nil
end

-- A fight was won: by its number, and by the names of those who were in it.
local function Won(fight, name, units)
    Begin()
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
    text = text:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.-)"):gsub("%%d", "(%%d[%%d.,]*)")
    return "^" .. text .. (keep and "" or "$")
end
local function Number(v) return v and tonumber((v:gsub("%D", ""))) end  -- "1,250" too
local XP = Pattern(COMBATLOG_XPGAIN_FIRSTPERSON or "%s dies, you gain %d experience.", 2)
local MANY = Pattern(LOOT_ITEM_SELF_MULTIPLE or "You receive loot: %sx%d.")
local ONE = Pattern(LOOT_ITEM_SELF or "You receive loot: %s.")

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
    if item and not Price(item, Number(count) or 1) then waiting[#waiting + 1] = { item, Number(count) or 1, GetTime() } end
end

-- Every coin that comes in, except from a vendor; what a quest pays is taken out again (its event can come before or after).
local function Money()
    local had = purse
    purse = Plain(GetMoney())
    if shop or not had or not purse or purse <= had then return end
    run.loot, dirty = run.loot + purse - had, true
end

local function Monster(text)
    if not text then return end
    local name, xp = text:match(XP)
    if not xp then return end                                    -- a quest or a new place, not a monster
    Begin()
    run.xp = run.xp + Number(xp)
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
-- With the game's own coins
local function Coins(v)
    local out = {}
    v = math.max(0, v)
    for _, c in ipairs({ { 10000, "Gold" }, { 100, "Silver" }, { 1, "Copper" } }) do
        local k = math.floor(v / c[1])
        v = v % c[1]
        if k > 0 or c[1] == 1 and #out == 0 then out[#out + 1] = k .. "|TInterface\\MoneyFrame\\UI-" .. c[2] .. "Icon:12:12:2:0|t" end
    end
    return table.concat(out, " ")
end

-- Faces of creatures we know by number only, asked from the game with models nobody sees and kept. Each has a model of its own,
-- because a model keeps its old look until the new one has come; the first time the game often has to ask the server, so again.
local models = {}
local hungry               -- a boss still has no face
local function FaceOf(o)
    local known = ns.Look and not o.id and ns.Look(run.map, o.n)
    if known then return known end
    if not o.id then hungry = true end                           -- the game may still be looking for it
    DB().npcLooks = DB().npcLooks or {}
    return o.id and DB().npcLooks[o.id] or nil
end
local function Learn(now)
    for _, list in ipairs({ bosses, rares }) do
        for _, o in ipairs(list) do
            local m = o.id and models[o.id]
            if o.id and not FaceOf(o) then
                if not m then
                    m = { frame = CreateFrame("PlayerModel", nil, UIParent), tries = 0, at = 0 }
                    m.frame:SetSize(1, 1)
                    m.frame:SetPoint("TOPLEFT")
                    m.frame:SetAlpha(0)
                    models[o.id] = m
                end
                local ok, seen = pcall(m.frame.GetDisplayInfo, m.frame)
                seen = ok and Plain(seen)
                if m.tries > 0 and type(seen) == "number" and seen > 0 then
                    DB().npcLooks[o.id], dirty = seen, true
                    m.frame:Hide()
                elseif m.tries < 10 and now >= m.at then
                    m.tries, m.at = m.tries + 1, now + 1 + m.tries * 2
                    pcall(m.frame.SetCreature, m.frame, o.id)
                end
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
    GameTooltip:Show()
end

-- Two looks. "hdr": the map of the HdR Map window, the bosses are stops on a road. "blizzard": the game's own frame, and the
-- letters come from the game too, so an addon that changes those changes the tracker with them.
local GOLD, WHITE, SOFT = { 1, 0.82, 0 }, { 1, 1, 1 }, { 0.75, 0.75, 0.75 }
local LOOKS = {
    hdr = { road = true, ring = LINE, place = GREY, value = INK, label = GREY, count = ORANGE, done = U.DIM, icon = GREY },
    blizzard = { ring = { 0.55, 0.45, 0.25 }, place = GOLD, value = WHITE, label = GOLD, count = WHITE, done = { 0.5, 0.5, 0.5 }, icon = SOFT },
}
local SHAPES = { panel = true, list = true, bar = true }
local function Skin() return LOOKS[DB().trackerLook] and DB().trackerLook or "hdr" end
local function Shape() return SHAPES[DB().trackerShape] and DB().trackerShape or "panel" end
local look

local function Letters(t, size, color, font)
    local game = not look.road and GameFontNormal and GameFontNormal.GetFont and GameFontNormal:GetFont()
    if game then t:SetFont(game, math.max(10, size > 20 and size - 6 or size - 1), "") t:SetShadowColor(0, 0, 0, 1) t:SetShadowOffset(1, -1)
    else
        if not t:SetFont(font or U.REGULAR, size, "") then t:SetFont(STANDARD_TEXT_FONT, size - 2, "") end
        t:SetShadowOffset(0, 0)
    end
    t:SetTextColor(color[1], color[2], color[3])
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
    b = CreateFrame("Button", nil, win.body)
    faces[i] = b
    b.ring = Circle(b, 10, "BACKGROUND", 0)                      -- green and apart from the face: a rare one that is here
    b.edge = Circle(b, 10, "BACKGROUND", 1)
    b.edge:SetColorTexture(BACK[1], BACK[2], BACK[3])
    b.back = Circle(b, 10, "BACKGROUND", 2)
    b.back:SetColorTexture(0, 0, 0)
    b.skull = b:CreateTexture(nil, "BORDER")
    b.skull:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
    b.skull:SetPoint("CENTER")
    b.pic = Circle(b, 10, "ARTWORK", 0)
    b.dark = Circle(b, 10, "ARTWORK", 1)
    b.dark:SetColorTexture(0, 0, 0, 0.6)
    b.x = b:CreateTexture(nil, "OVERLAY")
    b.x:SetTexture(DIR .. "i_dead")
    b.x:SetVertexColor(MISS[1], MISS[2], MISS[3])
    b.x:SetPoint("CENTER")
    b.name, b.note = U.Text(b, 14), U.Text(b, 12)                -- only in the list
    b.name:SetPoint("LEFT", b, "RIGHT", 10, 0)
    b.name:SetWordWrap(false)
    b:SetScript("OnEnter", Tip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    win.Drag(b)
    return b
end

local function Paint(b, o, size)
    b.o = o
    b:SetSize(size, size)
    b.skull:SetSize(size * 0.55, size * 0.55)
    b.x:SetSize(size * 0.66, size * 0.66)
    for _, t in ipairs({ b.back, b.pic, b.dark }) do t:SetSize(size, size) end
    local s, at = Status(o)
    local known = o.n ~= 0 and FaceOf(o)
    if known ~= b.known or o.n ~= b.n then
        b.known, b.n = known, o.n
        b.has = known and SetPortraitTextureFromCreatureDisplayID and pcall(SetPortraitTextureFromCreatureDisplayID, b.pic, known) or false
    end
    if o.n == 0 and stranger then
        b.has = pcall(SetPortraitTexture, b.pic, stranger)
        stranger = false                                         -- once is enough, the picture stays
    end
    b.pic:SetShown(b.has)
    b.skull:SetShown(not b.has)
    b.pic:SetDesaturated(s == "unseen" or s == "dead")
    b.pic:SetAlpha(s == "unseen" and 0.4 or 1)
    b.skull:SetAlpha(s == "unseen" and 0.3 or 0.8)
    local ring = s == "up" and LIVE or look.ring
    b.ring:SetColorTexture(ring[1], ring[2], ring[3])
    b.ring:SetSize(size + (s == "up" and 7 or 4), size + (s == "up" and 7 or 4))
    b.edge:SetSize(size + 3, size + 3)
    b.edge:SetShown(s == "up")
    b.dark:SetShown(s == "dead")
    b.x:SetShown(s == "dead")
    b.name:Hide()
    b.note:Hide()
    b:Show()
    return s, at
end

-- A piece of the road between two stops: orange behind you
local roads, paved = {}, 0
local function Road(x, y, w, h, done)
    if not look.road then return end
    paved = paved + 1
    local t = roads[paved] or win.body:CreateTexture(nil, "BACKGROUND")
    roads[paved] = t
    local c = done and ORANGE or LINE
    t:SetColorTexture(c[1], c[2], c[3], done and 0.85 or 1)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", x, -y)
    t:SetSize(w, h)
    t:Show()
end

local used = 0
local function Stop(o, x, y, size)
    used = used + 1
    local b = Face(used)
    local s, at = Paint(b, o, size)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", x, -y)
    return b, s, at
end

-- Stops in rows. With a road it turns at the end of a row and comes back, like a path on a map. Returns the height.
local function Trail(list, x, y, size, gap, per, road)
    road = road and look.road
    for i, o in ipairs(list) do
        local row, col = math.floor((i - 1) / per), (i - 1) % per
        if road and row % 2 == 1 then col = per - 1 - col end
        local px, py = x + col * (size + gap), y + row * (size + gap)
        local _, s = Stop(o, px, py, size)
        if road and list[i + 1] then
            local mid = size / 2 - 1
            if i % per == 0 then Road(px + mid, py + size, 2, gap, s == "dead")
            else Road(row % 2 == 1 and px - gap or px + size, py + mid, gap, 2, s == "dead") end
        end
    end
    return math.ceil(#list / per) * (size + gap) - gap
end

local function At(t, point, x, y)
    t:ClearAllPoints()
    t:SetPoint(point, x, y)
    t:Show()
end
local function WidthOf(t)
    local w = Plain(t:GetStringWidth())
    return type(w) == "number" and w or 60
end
local function Hair(i, x, y, w, h)
    At(win.hairs[i], "TOPLEFT", x, -y)
    win.hairs[i]:SetSize(w, h)
end

-- The top of the panel and of the list: the place and the time, on a piece of map. Returns where the rest begins.
local function Top(w, high, size)
    Letters(win.place, 13, look.place, U.MEDIUM)
    Letters(win.clock, size, look.value, U.LIGHT)
    Letters(win.count, 18, look.count, U.LIGHT)
    At(win.place, "TOPLEFT", PAD, -13)
    win.place:SetWidth(w - PAD * 2 - 58)                         -- the buttons come there
    At(win.clock, "TOPLEFT", PAD - 1, -28)
    At(win.count, "TOPRIGHT", -PAD, -high + 27)
    Hair(1, 1, high, w - 2, 1)
    if look.road then
        win.land:SetSize(w - 2, high - 1)
        local tall = 0.746 * high / (w * 0.29)                   -- of the picture; a narrow window takes less of its width
        win.land:SetTexCoord(0, 0.882 * math.min(1, 0.75 / tall), 0.25, 0.25 + math.min(0.75, tall))
        win.land:Show()
        for i, t in ipairs(win.ticks) do
            local k = (i - 1) % 9 + 1
            At(t, "TOPLEFT", w * k / 10, i > 9 and -high + (k == 5 and 8 or 5) or -1)
            t:SetSize(1, k == 5 and 8 or 5)
        end
    end
    if DB().trackerNoStats then return high end
    At(win.xp, "TOPLEFT", PAD, -high - 9)
    At(win.loot, "TOPRIGHT", -PAD, -high - 9)
    Hair(2, PAD, high + 33, w - PAD * 2, 1)
    return high + 34
end

local UNKNOWN = { n = 0, name = "A rare monster" }
-- Every shape draws itself in the width and height you gave it (nil: its usual ones) and returns what it took. The faces get as
-- big as the room allows; where even the smallest do not fit, the window stays bigger than you pulled it.
local BIG, SMALL = 90, 18
local function Fit(fits)
    for size = BIG, SMALL + 1, -1 do if fits(size) then return size end end
    return SMALL
end
local function Gap(size) return math.max(5, math.floor(size * 0.27 + 0.5)) end
local stops = {}           -- the bosses in the window: all but the extra ones you have not met
local DRAW = {}
function DRAW.panel(rare, w, h)
    local many, own = #stops > 10, w
    w = math.max(220, w or 300)
    local top, room = Top(w, 76, 34) + 14, w - PAD * 2
    local function Per(size, gap, wide) return math.max(1, math.floor((wide + gap) / (size + gap))) end
    local function Rows(list, size, gap, wide) return math.ceil(#list / Per(size, gap, wide)) * (size + gap) - gap end
    local size, gap = many and 36 or 44, many and 10.4 or 12
    local small, apart = 34, 12
    if own then
        local function Sizes(v) return v, Gap(v), math.max(SMALL, math.floor(v * 0.77 + 0.5)) end
        local function Tall(v)
            local a, g, c = Sizes(v)
            return top + Rows(stops, a, g, room) + (#rare > 0 and 18 + Rows(rare, c, Gap(c), room - 48) or 0) + PAD
        end
        size, gap, small = Sizes(Fit(function(v) return v <= room - 48 and Tall(v) <= h end))
        apart = Gap(small)
    end
    local y = top + Trail(stops, PAD, top, size, gap, Per(size, gap, room), true)
    if #rare > 0 then
        At(win.rare, "TOPLEFT", PAD, -y - 18 - small / 2 + 7)
        y = y + 18 + Trail(rare, PAD + 48, y + 18, small, apart, Per(small, apart, room - 48))
    end
    return w, math.max(h or 0, y + PAD)
end

function DRAW.list(rare, w, h)
    local many = #stops > 10
    w = math.max(220, w or 268)
    local y, size, step = Top(w, 64, 26) + 10, many and 20 or 26, many and 25 or 34
    if h then
        step = math.floor((h - y - 6 - (#rare > 0 and 11 or 0)) / (#stops + #rare))
        step = math.max(SMALL + 4, math.min(60, step))
        size = math.floor(step * 0.78)
    end
    local letters = h and math.max(12, math.min(18, math.floor(step * 0.42))) or many and 13 or 14
    local function Rows(list, road)
        for i, o in ipairs(list) do
            local b, s, at = Stop(o, PAD, y, size)
            local c = (s == "dead" or s == "unseen") and look.done or look.value
            Letters(b.name, letters, c)
            b.name:SetText(o.name)
            b.name:Show()
            local word = s == "dead" and Clock(at) or s == "up" and "spawned" or s == "unseen" and "not seen" or ""
            Letters(b.note, 12, s == "up" and LIVE or look.done)
            b.note:SetText(word)
            b.name:SetWidth(w - PAD * 2 - size - 10 - (word == "" and 0 or WidthOf(b.note) + 8))
            b.note:ClearAllPoints()
            b.note:SetPoint("RIGHT", b, "LEFT", w - PAD * 2, 0)
            b.note:Show()
            if road and list[i + 1] then Road(PAD + size / 2 - 1, y + size, 2, step - size, s == "dead") end
            y = y + step
        end
    end
    Rows(stops, true)
    if #rare > 0 then
        Hair(3, PAD, y + 1, w - PAD * 2, 1)
        y = y + 11
        Rows(rare)
    end
    return w, math.max(h or 0, y + 6)
end

function DRAW.bar(rare, w, h)
    local size, gap, per, few = 34, 10, 10, 5
    Letters(win.clock, 26, look.value, U.LIGHT)
    Letters(win.count, 16, look.count, U.LIGHT)
    local long = math.max(90, WidthOf(win.clock) + 12)
    local left = math.max(128, long + WidthOf(win.count))        -- after an hour the clock is longer
    local stats = DB().trackerNoStats and 0 or 14 + math.max(74, WidthOf(win.xp), WidthOf(win.loot)) + PAD
    if h then
        h = math.max(58, h)
        local room = w - (PAD + left + 14) - 10 - stats
        -- as many rows as the height holds, and then as few faces in each as that allows
        local function Lines(v)
            local g = Gap(v)
            local rows = math.max(1, math.floor((h - 14 + g) / (v + g)))
            return g, math.max(1, math.ceil(#stops / rows)), math.max(1, math.ceil(#rare / rows))
        end
        local function Wide(v)
            local g, a, b = Lines(v)
            return 30 + a * (v + g) - g + (#rare > 0 and 30 + b * (v + g) - g or 0)
        end
        size = Fit(function(v) return v <= h - 14 and Wide(v) <= room end)
        gap, per, few = Lines(size)
    else
        h = math.max(58, math.max(1, math.ceil(#stops / per), math.ceil(#rare / few)) * (size + gap) + 14)
    end
    Letters(win.place, 12, look.place, U.MEDIUM)
    win.place:SetWidth(left)
    At(win.place, "LEFT", PAD, 15)
    At(win.clock, "LEFT", PAD - 1, -7)
    At(win.count, "LEFT", PAD + long, -9)
    local x = PAD + left + 14
    Hair(1, x, 12, 1, h - 24)
    x = x + 15
    local function Part(list, cut, road)
        local rows = math.ceil(#list / cut)
        Trail(list, x, (h - rows * (size + gap) + gap) / 2, size, gap, cut, road)
        x = x + math.min(cut, #list) * (size + gap) - gap + 15
    end
    Part(stops, per, true)
    if #rare > 0 then
        Hair(2, x, 12, 1, h - 24)
        x = x + 15
        Part(rare, few)
    end
    if stats > 0 then
        x = math.max(x, (w or 0) - 10 - stats)                   -- at the right end of a longer bar
        Hair(3, x, 12, 1, h - 24)
        At(win.xp, "LEFT", x + 14, 10)
        At(win.loot, "LEFT", x + 14, -10)
        x = x + stats
    end
    return math.max(w or 0, x + 10), h                           -- 10: the buttons stand in that corner
end

-- Your own width and height, of every shape
local function Sizes()
    DB().trackerSize = DB().trackerSize or {}
    return DB().trackerSize
end

local function Draw()
    dirty, hungry = false, false
    look = LOOKS[Skin()]
    local f, clear = win, DB().trackerBack or 0.95
    f.fill(BACK, look.road and clear or 0)
    f.rim(LINE, look.road and clear or 0)
    f.game:SetShown(not look.road)
    if f.game.SetBackdropColor then
        f.game:SetBackdropColor(0.06, 0.06, 0.07, clear)
        f.game:SetBackdropBorderColor(0.8, 0.75, 0.6, clear)
    end
    f.land:Hide()
    for _, t in ipairs(f.ticks) do t:Hide() end
    for _, t in ipairs(f.hairs) do
        t:Hide()
        local c = look.road and LINE or look.ring
        t:SetColorTexture(c[1], c[2], c[3], look.road and 1 or 0.6)
    end
    for _, t in ipairs({ f.xp, f.loot, f.rare }) do t:Hide() end
    for _, b in ipairs(f.buttons) do b.Paint() end
    Letters(f.xp, 14, look.value)
    Letters(f.loot, 14, look.value)
    Letters(f.rare, 13, look.label)
    f.place:SetText(run.place or ns.Dungeons[run.map].name)
    local c = look.label
    f.xp:SetText(("|cff%02x%02x%02xXP|r "):format(c[1] * 255, c[2] * 255, c[3] * 255) .. Thousands(run.xp))
    f.loot:SetText(Coins(run.loot))
    local down, of = 0, 0
    stops = {}
    for _, b in ipairs(bosses) do
        if not b.extra then of, down = of + 1, down + (run.dead[b.n] and 1 or 0) end
        if not b.extra or run.dead[b.n] or run.met and run.met[b.n] then stops[#stops + 1] = b end
    end
    f.done = Done()
    if f.done then f.clock:SetTextColor(LIVE[1], LIVE[2], LIVE[3]) end
    f.count:SetText(down .. "|cff8a8d95 / " .. of .. "|r")
    local rare = {}
    if not DB().trackerNoRare then
        for i, r in ipairs(rares) do rare[i] = r end
        if run.rare[0] then rare[#rare + 1] = UNKNOWN end
    end
    used, paved = 0, 0
    local own = Sizes()[Shape()] or {}
    f:SetSize(DRAW[Shape()](rare, own[1], own[2]))
    for i = used + 1, #faces do faces[i]:Hide() end
    for i = paved + 1, #roads do roads[i]:Hide() end
    f.Place()
end

-- The window on the second monitor looks at the minimap on this screen: nothing may lie on it.
local function Spot()                                            -- every shape has its own place
    DB().trackerAt = DB().trackerAt or {}
    return DB().trackerAt
end
local function OffMinimap()
    if not Minimap or not Plain(Minimap:IsVisible()) then return end
    local l, b, w, h = Minimap:GetScaledRect()
    local l2, b2, w2, h2 = win:GetScaledRect()
    l, b, w, h, l2, b2, w2, h2 = Plain(l), Plain(b), Plain(w), Plain(h), Plain(l2), Plain(b2), Plain(w2), Plain(h2)
    if not (l and b and w and h and l2 and b2 and w2 and h2) then return end
    if l2 >= l + w or l2 + w2 <= l or b2 >= b + h or b2 + h2 <= b then return end
    local s = UIParent:GetEffectiveScale()
    local x = l - w2 - 12 >= 0 and l - w2 - 12 or l + w + 12     -- to the left of it, or to the right where there is no room
    Spot()[Shape()] = { x / s, (b2 + h2) / s }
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
    f:SetSize(300, 200)
    f.fill = U.Rounded(f, "BACKGROUND", "r_fill", -8)
    f.rim = U.Rounded(f, "BORDER", "r_line")
    f.game = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f.game:SetAllPoints()
    f.game:SetFrameLevel(f:GetFrameLevel() + 1)
    if f.game.SetBackdrop then
        f.game:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
    end
    local body = CreateFrame("Frame", nil, f)
    f.body = body
    body:SetAllPoints()
    body:SetFrameLevel(f:GetFrameLevel() + 2)
    f.land = body:CreateTexture(nil, "BACKGROUND")
    f.land:SetTexture(DIR .. "v_land")
    f.land:SetPoint("TOPLEFT", 1, -1)
    f.land:SetVertexColor(INK[1], INK[2], INK[3], 0.12)
    f.ticks, f.hairs, f.buttons = {}, {}, {}
    for i = 1, 18 do f.ticks[i] = U.Fill(body, "ARTWORK", INK, 0.28) end
    for i = 1, 3 do f.hairs[i] = U.Fill(body, "ARTWORK", LINE) end
    for _, k in ipairs({ "place", "clock", "count", "xp", "loot" }) do f[k] = U.Text(body, 14) end
    f.rare = U.Text(body, 13, "Rare")
    f.place:SetWordWrap(false)
    function f.Place()
        local s, at = DB().trackerScale or 1, Spot()[Shape()]
        f:SetScale(s)
        if f.moving then return end
        f:ClearAllPoints()
        if at then f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at[1] / s, at[2] / s)
        elseif Shape() == "bar" then f:SetPoint("TOP", UIParent, "TOP", 0, -90 / s)
        else f:SetPoint("LEFT", UIParent, "LEFT", 24 / s, 60 / s) end
    end
    local function Keep()
        local s = f:GetScale()
        local x, y = Plain(f:GetLeft()), Plain(f:GetTop())
        if x and y then Spot()[Shape()] = { x * s, y * s } end
    end
    function f.Drag(b)
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnDragStart", function() f.moving = true f:StartMoving() end)
        b:SetScript("OnDragStop", function()
            f.moving = false
            f:StopMovingOrSizing()
            f:SetUserPlaced(false)
            Keep()
            f.Place()
            OffMinimap()
        end)
    end
    f.Drag(f)
    -- "start again" is always there; the other buttons and the corner only while the mouse is on the tracker
    local function Button(icon, x, tip, click)
        local b = CreateFrame("Button", nil, body)
        b:SetSize(20, 20)
        b:SetPoint("TOPRIGHT", x, -7)
        b:SetFrameLevel(body:GetFrameLevel() + 6)
        local t = U.Picture(b, icon, 12, GREY)
        t:SetPoint("CENTER")
        function b.Paint() local c = b.over and WHITE or look.icon t:SetVertexColor(c[1], c[2], c[3]) end
        function b.Tip(words)
            GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
            GameTooltip:SetText(words, 1, 1, 1)
            GameTooltip:Show()
        end
        b:SetScript("OnEnter", function() b.over = true b.Paint() b.Tip(tip) end)
        b:SetScript("OnLeave", function() b.over, b.sure = false, false b.Paint() GameTooltip:Hide() end)
        b:SetScript("OnClick", click)
        f.buttons[#f.buttons + 1] = b
        return b, t
    end
    local again, arrow = Button("i_reset", -8, "Reset: start a new run from zero", function(b)
        if not run or view then return end
        if not b.sure then                                       -- a stray click must not cost you the run
            b.sure = true
            b.Paint()
            b.Tip("Click again to reset time, XP, loot and bosses")
            return
        end
        b.sure = false
        b.Paint()
        GameTooltip:Hide()
        local old = run
        run = NewRun(old.map)
        run.place, run.open = old.place, old.open
        ns.Killed, stranger, dirty = run.dead, nil, true
    end)
    f.again = again
    local plain = again.Paint
    function again.Paint() if again.sure then arrow:SetVertexColor(ORANGE[1], ORANGE[2], ORANGE[3]) else plain() end end
    Button("i_close", -27, "Close. Your key or /hdrmap tracker opens it", function() ns.TrackerToggle() end)
    Button("i_menu", -46, "How it looks", function() ns.OpenMenu("tracker") end)
    -- the corner: pull it, width and height are free; the size of everything together is on the settings page
    local grip = CreateFrame("Button", nil, body)
    f.buttons[#f.buttons + 1] = grip
    function grip.Paint() end
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", -3, 3)
    grip:SetFrameLevel(body:GetFrameLevel() + 6)
    local t = grip:CreateTexture(nil, "ARTWORK")
    t:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    t:SetAllPoints()
    t:SetAlpha(0.6)
    grip:SetScript("OnMouseDown", function()
        Keep()
        local at = Spot()[Shape()]
        if not at then return end
        grip:SetScript("OnUpdate", function()
            local u, s = UIParent:GetEffectiveScale(), DB().trackerScale or 1
            local x, y = GetCursorPosition()
            local w, h = math.floor((x / u - at[1]) / s), math.floor((at[2] - y / u) / s)
            w, h = math.max(200, math.min(1400, w)), math.max(58, math.min(1000, h))
            local old = Sizes()[Shape()]
            if not run or old and old[1] == w and old[2] == h then return end
            Sizes()[Shape()] = { w, h }
            Draw()
        end)
    end)
    grip:SetScript("OnEnter", function()
        GameTooltip:SetOwner(grip, "ANCHOR_RIGHT")
        GameTooltip:SetText("Drag: any width and height", 1, 1, 1)
        GameTooltip:AddLine("Double-click: the usual size", GREY[1], GREY[2], GREY[3])
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local function Stop() grip:SetScript("OnUpdate", nil) end
    grip:SetScript("OnMouseUp", function() Stop() OffMinimap() end)
    grip:SetScript("OnHide", Stop)
    grip:SetScript("OnDoubleClick", function() Stop() Sizes()[Shape()] = nil dirty = true end)
    function f.Hover()
        local over = f:IsMouseOver() and true or false
        if over == f.over then return end
        f.over = over
        for _, b in ipairs(f.buttons) do b:SetAlpha((over or b == f.again) and 1 or 0) end
        f.xp:SetAlpha(over and Shape() == "bar" and 0 or 1)          -- in the bar the buttons come over it
    end
    f.Hover()
end

-- On and off -----------------------------------------------------------------------------------------------------------

-- Open or closed is remembered with the run; a new run opens by itself, unless that is switched off (noTracker).
local peeking = false      -- outside a dungeon: your last run is open
function ns.TrackerAuto() return not DB().noTracker end
function ns.TrackerOn()
    if not run or view then return peeking end
    if run.open ~= nil then return run.open end
    return ns.TrackerAuto()
end
-- For its page in the window: after a setting changed, and while that page is open, when a made-up run stands on the screen.
ns.TrackerShape, ns.TrackerLook = Shape, Skin
function ns.TrackerChanged() dirty = true end
local sample, trying = nil, false
function ns.TrackerTry(on) trying = on end
local function Sample()
    sample = sample or { map = 2970, place = "The Drowned City", xp = 12480, loot = 18420, dead = { [1] = 372, [2] = 880 }, rare = { [1] = 640, [2] = "up" }, sample = true }
    sample.start, sample.seen = time() - 1121, time()
    return sample
end
function ns.TrackerToggle()
    local last = DB().run
    if not ns.Info().on then print("|cfff2a154HdR Map|r: is off. /hdrmap on turns it on.")
    elseif run and not view then run.open = not ns.TrackerOn()
    elseif peeking then peeking = false
    elseif last and ns.Dungeons[last.map] then peeking = true
    else print("|cfff2a154HdR Map|r: the tracker has no run to show yet. It starts when you enter a dungeon.") end
end
local Commands = SlashCmdList.HDRMAPMOD
SlashCmdList.HDRMAPMOD = function(msg)
    if (msg or ""):lower():match("^%s*(.-)%s*$") == "tracker" then ns.TrackerToggle() else Commands(msg) end
end

local EVENTS = {
    ENCOUNTER_START = Met,
    ENCOUNTER_END = function(id, name, _, _, success, units) if Plain(success) == 1 then Won(id, name, units) end end,
    BOSS_KILL = function(id, name) Won(id, name) end,
    CHAT_MSG_COMBAT_XP_GAIN = function(text) Monster(Words(text)) end,
    CHAT_MSG_LOOT = function(text) Loot(Words(text)) end,
    PLAYER_MONEY = Money,
    MERCHANT_SHOW = function() shop = true end,
    MERCHANT_CLOSED = function() shop = false end,
    QUEST_TURNED_IN = function(_, _, paid) run.loot, dirty = run.loot - (tonumber(Plain(paid)) or 0), true end,
    PARTY_KILL = function() if InCombatLockdown() then Begin() end end,  -- out of a fight it was a rat
}
local RESET = Pattern(INSTANCE_RESET_SUCCESS or "%s has been reset.")
local host = CreateFrame("Frame", "HdRMapTrackerHost")
for e in pairs(EVENTS) do pcall(host.RegisterEvent, host, e) end
host:RegisterEvent("CHAT_MSG_SYSTEM")
host:SetScript("OnEvent", function(_, event, ...)
    if event == "CHAT_MSG_SYSTEM" then
        local text, old = Words((...)), DB().run
        local name = text and old and (not run or view) and text:match(RESET)
        -- the name the game gave the dungeon when you were in it, in your language
        if name and name == old.place then DB().run, peeking = nil, false end
    elseif run and not view then EVENTS[event](...) end
end)

local function Here()
    local inside, kind = IsInInstance()
    if not Plain(inside) or kind ~= "party" and kind ~= "raid" then return nil end
    local name, _, _, _, _, _, _, iid = GetInstanceInfo()
    iid = Plain(iid)
    if not iid or not ns.Dungeons[iid] then return nil end
    return iid, Words(name)
end

local last, lookAt, hungryAt, shown = 0, 0, 0, nil
host:SetScript("OnUpdate", function(_, dt)
    last = last + dt
    if last < 0.2 then return end
    last = 0
    local now = GetTime()
    local iid, place = Here()
    if iid then peeking = false end
    local how = not iid and (trying and "sample" or peeking and "last") or nil
    local map = iid or how == "sample" and 2970 or how and DB().run.map or nil
    if (run and run.map) ~= map or view ~= how then
        if run then Leave() end
        stranger = nil
        if map then Enter(map, how, how == "sample" and Sample()) end
    end
    if iid then
        if place and run.place ~= place then run.place, dirty = place, true end
        run.seen = time()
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
    local show = run and (trying or ns.TrackerOn()) and ns.Info().on and not (WorldMapFrame and WorldMapFrame:IsShown()) or false
    if show and not win then Build() end
    if show ~= shown and win then
        shown = show
        if show then dirty = true end
        win:SetShown(show)
    end
    if not show then return end
    local strata = trying and "DIALOG" or "LOW"              -- the example stands over the settings
    if win.strata ~= strata then win.strata = strata win:SetFrameStrata(strata) end
    win.Hover()
    Learn(now)
    if hungry and now >= hungryAt then hungryAt, dirty = now + 2, true end
    if dirty then
        Draw()
        OffMinimap()
    end
    local clock = Clock(win.done or run.start and (view == "last" and run.seen or time()) - run.start or 0)
    if clock ~= win.now then
        win.now = clock
        if #clock ~= #(win.clock:GetText() or "") then dirty = true end   -- the bar makes room for a longer one
        win.clock:SetText(clock)
    end
end)
