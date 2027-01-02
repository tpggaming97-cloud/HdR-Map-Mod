-- HdR Map
-- 1. Draws a thin, almost black strip in the top-left corner of the game. The HdR Map window reads it from the
--    screen. Nothing else leaves the game.
-- 2. Inside a dungeon, M shows the dungeon's floor plan with its bosses (Dungeons.lua).
-- Outdoors it sends the position the game gives to addons. In instances the game gives none: there Position.lua works it
-- out. Where that is not possible, it only knows the room, from the area name the game shows, and marks the middle of that
-- room. Group members outdoors come from the game too; in a dungeon only those who also run this addon are shown.
-- 3. DungeonJournal is not needed. When it is installed, it keeps its map on M and its position is used instead of ours.

local _, ns = ...
local BLOCK, BLOCKS = 3, 130   -- 2 blocks that show "off" and "on", then 128 blocks of 3 bits
local LEVEL, HEIGHT = 0.11, 2     -- how bright "on" is, and how many pixels tall the strip is
local INTERVAL = 0.03         -- about 30 updates per second, so the dot follows without a visible delay
local W, H = 1002, 668        -- canvas of a floor plan

-- Values the game marks as secret are treated as missing.
local function Plain(v)
    if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
    return v
end

local function Clamp(v, max)
    v = math.floor(v + 0.5)
    if v < 0 then return 0 elseif v > max then return max end
    return v
end

-- Everything below runs many times a second. Touching a frame that did not change makes the game lay it out again, and the
-- map and the mouse cursor flicker: so frames are changed only when something really is different.
local function SetVisible(region, visible)
    visible = visible and true or false
    if region:IsShown() ~= visible then region:SetShown(visible) end
end

local function Say(text) print("|cfff2a154HdR Map|r: " .. text) end

-- Strip ---------------------------------------------------------------------------------------------------------------

local strip = CreateFrame("Frame", "HdRMapFrame")
strip:SetFrameStrata("TOOLTIP")
strip:SetFrameLevel(9000)
strip:EnableMouse(false)

local blocks = {}
for i = 1, BLOCKS do
    local t = strip:CreateTexture(nil, "OVERLAY")
    if t.SetSnapToPixelGrid then
        t:SetSnapToPixelGrid(false)
        t:SetTexelSnappingBias(0)
    end
    t:SetSize(BLOCK, HEIGHT)
    t:SetPoint("TOPLEFT", strip, "TOPLEFT", (i - 1) * BLOCK, 0)
    blocks[i] = t
end

local screenH = 768
local function Layout()
    local _, h = GetPhysicalScreenSize()
    if not h or h <= 0 then return end
    screenH = h
    strip:SetScale(768 / h)   -- 1 unit = 1 real pixel
    strip:SetSize(BLOCKS * BLOCK, HEIGHT)
    strip:ClearAllPoints()
    strip:SetPoint("TOPLEFT", nil, "TOPLEFT", 0, 0)
end

-- What is sent, as whole numbers with their width in bits. The strip is worked out again only when one of them changed.
local values, widths, fields, changed = {}, {}, 0, false
local function Put(value, n)
    fields = fields + 1
    if values[fields] ~= value then
        values[fields], widths[fields] = value, n
        changed = true
    end
end

-- The same as bits, most significant first.
local bits = {}
local function ToBits()
    local count = 0
    for f = 1, fields do
        local value, n = values[f], widths[f]
        for k = count + n, count + 1, -1 do
            local bit = value % 2
            bits[k] = bit
            value = (value - bit) / 2
        end
        count = count + n
    end
    return count
end

local state = { seq = 0, page = 0 }
local enabled = true               -- /hdrmap on, /hdrmap off
local slowAt = 0                   -- when the place is looked at again (see Update)
local party = { {}, {}, {}, {} }   -- party1..4: class (0 = not shown), x, y on the map being sent

local function Send(s)
    fields, changed = 0, false
    Put(0xA5C, 12); Put(5, 4)
    Put((s.hasPos and 1 or 0) + (s.instance and 2 or 0) + (s.capture and 4 or 0) + (s.facing and 8 or 0)
        + (s.instance and s.hasPos and s.page ~= 31 and 16 or 0) + (s.shownInstance and 32 or 0)
        + (s.scan and 64 or 0) + (s.liveBig and s.liveW and 128 or 0), 8)
    Put(s.map or 0, 16); Put(s.instance and s.page or 0, 5)
    Put(Clamp((s.x or 0) * 65535, 65535), 16)
    Put(Clamp((s.y or 0) * 65535, 65535), 16)
    -- While all maps are being saved, the facing field carries the progress in percent. On DungeonJournal's map there is
    -- no facing: there 1 means that the position is old.
    Put(s.scan or s.stale and 1 or Clamp((s.facing or 0) / (2 * math.pi) * 1024, 65535) % 1024, 10)
    -- Which picture is being taken; else, in a dungeon, its dead bosses: a bit for each, boss 1 first (ns.Killed = { [boss] = true }). Boss 22 is in the last field.
    local dead = s.instance and not s.capture and ns.Killed and next(ns.Killed) ~= nil
    if dead then
        local all = 0
        for n = 1, 21 do all = all * 2 + (ns.Killed[n] and 1 or 0) end
        Put(math.floor(all / 32), 16); Put(all % 32, 5)
    else Put(s.shown or 0, 16); Put(s.shownPage or 0, 5) end
    -- Without a picture to take, those four tell the window about the floors, one after the other: the dungeon, a floor, how many yards
    -- high its plan is and how many the one we are on (x 2). When the minimap does not fit ours, it looks on the others.
    local floors = s.liveW and s.mini and s.floor and not s.capture
    if floors then Put(s.map2, 13); Put(s.floor, 13); Put(s.floorHigh, 13); Put(s.planHigh, 13)
    else Put(s.left or 0, 13); Put(s.top or 0, 13); Put(s.width or 0, 13); Put(s.height or 0, 13) end
    Put(s.seq % 256, 8)
    for i = 1, 4 do
        local p = party[i]
        local class = not s.noParty and p.class or 0
        Put(class, 4)
        Put(class > 0 and Clamp(p.x * 65535, 65535) or 0, 16)
        Put(class > 0 and Clamp(p.y * 65535, 65535) or 0, 16)
    end
    -- Where a live dungeon map of another addon is on the screen; width 0 = there is none.
    Put(s.liveW and s.liveL or 0, 13); Put(s.liveW and s.liveT or 0, 13); Put(s.liveW or 0, 13); Put(s.liveW and s.liveH or 0, 13)
    -- 1: those four say where the minimap is instead: its middle, its radius as a part of the plan's height (x 2000), its width.
    -- 3: and the picture's four are about a floor.
    Put((floors and 3 or s.liveW and s.mini and 1 or 0) + (dead and 8 + (ns.Killed[22] and 4 or 0) or 0), 4)
    if not changed then return end
    for i = ToBits() + 1, 368 do bits[i] = 0 end
    local sum = 7
    for w = 0, 22 do
        local v = 0
        for i = 1, 16 do v = v * 2 + bits[w * 16 + i] end
        sum = (sum * 31 + v) % 65536
    end
    for i = 384, 369, -1 do
        bits[i] = sum % 2
        sum = (sum - bits[i]) / 2
    end
    for i = 1, BLOCKS do
        local k = (i - 3) * 3
        local r, g, b = 0, 0, 0
        if i == 2 then r, g, b = 1, 1, 1 elseif i > 2 then r, g, b = bits[k + 1], bits[k + 2], bits[k + 3] end
        local color = r * 4 + g * 2 + b
        if blocks[i].sent ~= color then
            blocks[i].sent = color
            blocks[i]:SetColorTexture(r * LEVEL, g * LEVEL, b * LEVEL, 1)
        end
    end
end

-- Rectangle of a frame in real pixels, from the top-left of the game.
local function PixelRect(f)
    local l, b, w, h = f:GetScaledRect()
    l, b, w, h = Plain(l), Plain(b), Plain(w), Plain(h)
    if not (l and b and w and h) then return end
    local k = screenH / 768
    return l * k, screenH - (b + h) * k, w * k, h * k
end

-- Floor plan ----------------------------------------------------------------------------------------------------------

local cover = CreateFrame("Frame", "HdRMapPlan", UIParent)
cover:SetFrameStrata("FULLSCREEN_DIALOG")
cover:EnableMouse(true)
cover:Hide()
local back = cover:CreateTexture(nil, "BACKGROUND")
back:SetAllPoints()
back:SetColorTexture(0.07, 0.07, 0.08, 1)

local canvas = CreateFrame("Frame", nil, cover)
canvas:SetSize(W, H)
canvas:SetClipsChildren(true)
local paper = canvas:CreateTexture(nil, "BACKGROUND")
paper:SetAllPoints()
paper:SetColorTexture(0.1, 0.1, 0.11, 1)
local art = CreateFrame("Frame", nil, canvas)
art:SetAllPoints()
local marks = CreateFrame("Frame", nil, canvas)
marks:SetAllPoints()
marks:SetFrameLevel(art:GetFrameLevel() + 5)

local function Text(parent, size)
    local t = parent:CreateFontString(nil, "OVERLAY")
    t:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
    return t
end

local function Disc(parent, size, r, g, b, layer)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetSize(size, size)
    t:SetColorTexture(r, g, b, 1)
    local mask = parent:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(t)
    t:AddMaskTexture(mask)
    return t
end

local title = Text(marks, 18)
title:SetPoint("TOPLEFT", 10, -8)
title:SetTextColor(1, 0.82, 0.24)

local tiles, pins, doors = {}, {}, {}
local function Tile(i)
    tiles[i] = tiles[i] or art:CreateTexture(nil, "ARTWORK")
    local t = tiles[i]
    t:ClearAllPoints()
    if t.turned then
        for k = 1, 4 do t:SetVertexOffset(k, 0, 0) end
        t.turned = nil
    end
    return t
end
-- A piece of a plan: where it lies, and the points of its picture that come in the corners of that place. Every piece is OVER
-- bigger on each side, with the edge of its picture going on there; side by side they would leave thin black lines.
local OVER = 0.75
function tiles.Piece(i, c)
    local t = Tile(i)
    local x, y, w, h, u, v = c[2], c[3], c[4], c[5], c[6], c[7]
    local ux, vx, uy, vy = (c[10] - u) / w, (c[11] - v) / w, (c[8] - u) / h, (c[9] - v) / h      -- over the picture, for each unit right and down
    local whole = true
    for k = 6, 13 do whole = whole and c[k] > -0.001 and c[k] < 1.001 end
    if whole then
        t:SetTexture(c[1], "CLAMP", "CLAMP")
        local function At(px, py) return u + ux * px + uy * py, v + vx * px + vy * py end
        local a, b = At(-OVER, -OVER)
        local d, e = At(-OVER, h + OVER)
        local f, g = At(w + OVER, -OVER)
        t:SetTexCoord(a, b, d, e, f, g, At(w + OVER, h + OVER))
        t:SetPoint("TOPLEFT", x - OVER, OVER - y)
        t:SetSize(w + 2 * OVER, h + 2 * OVER)
    elseif t.SetVertexOffset then
        -- A turned picture: the texture itself is turned, by its corners.
        t:SetTexture(c[1], "CLAMP", "CLAMP")
        local det = ux * vy - uy * vx
        local rx, ry, dx, dy = vy / det, -vx / det, -uy / det, ux / det        -- its upper and its left side, on the canvas
        local x0, y0 = x - u * rx - v * dx, y - u * ry - v * dy
        local eu, ev = OVER / math.sqrt(rx * rx + ry * ry), OVER / math.sqrt(dx * dx + dy * dy)
        t:SetTexCoord(-eu, -ev, -eu, 1 + ev, 1 + eu, -ev, 1 + eu, 1 + ev)
        t:SetPoint("TOPLEFT", x, -y)
        t:SetSize(w, h)
        local function Corner(k, cu, cv, bx, by)
            t:SetVertexOffset(k, x0 + cu * rx + cv * dx - bx, by - (y0 + cu * ry + cv * dy))
        end
        Corner(1, -eu, -ev, x, y)
        Corner(2, -eu, 1 + ev, x, y + h)
        Corner(3, 1 + eu, -ev, x + w, y)
        Corner(4, 1 + eu, 1 + ev, x + w, y + h)
        t.turned = true
    else
        t:SetTexture(c[1], "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        t:SetTexCoord(u, v, c[8], c[9], c[10], c[11], c[12], c[13])
        t:SetPoint("TOPLEFT", x, -y)
        t:SetSize(w, h)
    end
    return t
end

local function Pin(i)
    local p = pins[i]
    if not p then
        -- An orange ring and the boss in it; a skull where the game gives no face.
        p = { Disc(marks, 34, 0.965, 0.635, 0.306, "BORDER"), Disc(marks, 32, 0.07, 0.07, 0.08), Disc(marks, 32, 0, 0, 0), Text(marks, 12) }
        p[3]:SetDrawLayer("ARTWORK", 2)
        p.skull = marks:CreateTexture(nil, "ARTWORK")
        p.skull:SetDrawLayer("ARTWORK", 1)
        p.skull:SetSize(18, 18)
        p.skull:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
        p.skull:SetPoint("CENTER", p[2])
        pins[i] = p
    end
    return p
end

-- "You are in this room" ring, only in the game; the window draws its own.
local here = Disc(marks, 30, 0.26, 0.82, 0.965, "BORDER")
here:SetAlpha(0.6)
local hereText = Text(marks, 13)
hereText:SetText("YOU")
hereText:SetPoint("CENTER", here)
hereText:SetTextColor(1, 1, 1)

local drawn            -- "iid:page" now on the canvas
local faced = 0        -- when a face was last put on it: the game draws it a moment later
-- The number of a boss's look in the game: known, or learned from the game (see LearnFaces).
local function Look(iid, n)
    local v = ns.Faces and ns.Faces[iid] and ns.Faces[iid][n]
    local learned = HdRMapModDB and HdRMapModDB.faces
    return v and v > 0 and v or learned and learned[iid .. ":" .. n] or nil
end
ns.Look = Look
local used = 0
local cells = {}       -- see DrawSheet
local heads = CreateFrame("Frame", nil, canvas)   -- see heads.Draw
heads:SetAllPoints()
heads:Hide()
local function DrawPage(iid, page)
    local key = iid .. ":" .. page
    if drawn == key then return end
    drawn = key
    for _, c in ipairs(cells) do c:Hide() end
    art:Show(); marks:Show(); heads:Hide()
    local dungeon = ns.Dungeons[iid]
    local p = dungeon.pages[page]
    used = 0
    if p.tiles then
        -- 4 x 3 tiles of 256 px; the last column uses 234 px and the last row 156 px.
        for i = 1, 12 do
            local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
            local w, h = math.min(256, W - col * 256), math.min(256, H - row * 256)
            local t = tiles.Piece(i, { "Interface\\WorldMap\\" .. p.tiles .. i, col * 256, row * 256, w, h, 0, 0, 0, h / 256, w / 256, 0, w / 256, h / 256 })
            t:SetVertexColor(1, 1, 1)
            t:Show()
        end
        used = 12
    elseif p.pieces then
        for i, c in ipairs(p.pieces) do
            local t = tiles.Piece(i, c)
            t:SetVertexColor(p.tint or 1, p.tint or 1, p.tint or 1)
            t:Show()
        end
        used = #p.pieces
    end
    for i = used + 1, #tiles do tiles[i]:Hide() end

    for i = 1, math.max(#pins, #p.bosses) do
        local b, pin = p.bosses[i], Pin(i)
        for _, part in ipairs(pin) do part:SetShown(b ~= nil) end
        pin.skull:SetShown(b ~= nil)
        if b then
            for k = 1, 3 do
                pin[k]:ClearAllPoints()
                pin[k]:SetPoint("CENTER", marks, "TOPLEFT", b[2], -b[3])
            end
            -- Two bosses close to each other get smaller circles.
            local size = 34
            for _, o in ipairs(p.bosses) do if o ~= b then size = math.max(20, math.min(size, math.sqrt((o[2] - b[2]) ^ 2 + (o[3] - b[3]) ^ 2))) end end
            pin[1]:SetSize(size, size); pin[2]:SetSize(size - 2, size - 2); pin[3]:SetSize(size - 2, size - 2)
            local look = Look(iid, b[1])
            if look and SetPortraitTextureFromCreatureDisplayID and pcall(SetPortraitTextureFromCreatureDisplayID, pin[3], look) then
                faced = GetTime()
            else pin[3]:Hide() end
            pin[4]:ClearAllPoints()
            pin[4]:SetPoint("CENTER", marks, "TOPLEFT", b[5], -b[3] - (b[6] - b[3]) * 1.15)
            pin[4]:SetText(b[4])
            pin[4]:SetShown(not (HdRMapModDB and HdRMapModDB.noNames))
        end
    end
    for i = 1, math.max(#doors, #p.doors) do
        if not doors[i] then
            doors[i] = marks:CreateTexture(nil, "ARTWORK")
            doors[i]:SetSize(20, 20)
            doors[i]:SetTexture("Interface\\AddOns\\HdRMap\\i_entrance")
        end
        local d = p.doors[i]
        doors[i]:SetShown(d ~= nil)
        if d then
            doors[i]:ClearAllPoints()
            doors[i]:SetPoint("CENTER", marks, "TOPLEFT", d[1] * W, -d[2] * H)
        end
    end
    local name = dungeon.name
    if p.name ~= name then name = name .. " - " .. p.name end
    if #dungeon.pages > 1 then name = name .. "  (" .. page .. "/" .. #dungeon.pages .. ")" end
    if p.noart then name = name .. "  - the game has no picture of this floor" end
    title:SetText(name)
end

-- What the minimap shows on a floor of an old dungeon, whose plan is a drawn map (Rooms.lua). Inside, the minimap shows the rooms
-- that are as high as the player, so there is a drawing for a few heights, next to each other: 1, 4 or 9 on the canvas, each with
-- the borders of the plan. The window takes a picture of it once and looks for the minimap there.
local TILE = 1600 / 3
local function SheetSide(p) return math.ceil(math.sqrt(#p.slices)) end
local function DrawSheet(iid, page)
    local key = iid .. ":" .. page .. ":sheet"
    if drawn == key then return end
    drawn = key
    local dungeon = ns.Dungeons[iid]
    local p = dungeon.pages[page]
    local side, b = SheetSide(p), p.box
    local k = W / side / (b[2] - b[4])         -- canvas units per yard
    art:Hide(); marks:Hide(); heads:Hide()
    for i = 1, math.max(#cells, #p.slices) do
        local height, cell = p.slices[i], cells[i]
        if height and not cell then
            cell = CreateFrame("Frame", nil, canvas)
            cell:SetClipsChildren(true)
            cell.back = cell:CreateTexture(nil, "BACKGROUND")
            cell.back:SetAllPoints()
            cell.back:SetColorTexture(0, 0, 0, 1)
            cell.pics = {}
            cells[i] = cell
        end
        if cell then cell:SetShown(height ~= nil); cell.used = 0 end
        if height then
            local w, h = W / side, H / side
            cell:ClearAllPoints()
            cell:SetPoint("TOPLEFT", (i - 1) % side * w, -math.floor((i - 1) / side) * h)
            cell:SetSize(w, h)
            -- A picture: its upper left corner, where its right and its lower edge lead from there, all on the cell.
            local function Show(file, x, y, rx, ry, dx, dy)
                local left, top = x + math.min(0, rx, dx, rx + dx), y + math.min(0, ry, dy, ry + dy)
                local right, low = x + math.max(0, rx, dx, rx + dx), y + math.max(0, ry, dy, ry + dy)
                if right <= 0 or low <= 0 or left >= w or top >= h then return end
                cell.used = cell.used + 1
                local t = cell.pics[cell.used] or cell:CreateTexture(nil, "ARTWORK")
                cell.pics[cell.used] = t
                t:SetDrawLayer("ARTWORK", 0)
                t:SetTexture(file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
                local d = rx * dy - dx * ry
                local function U(u, v) return ((u - x) * dy - dx * (v - y)) / d end
                local function V(u, v) return (rx * (v - y) - (u - x) * ry) / d end
                t:SetTexCoord(U(left, top), V(left, top), U(left, low), V(left, low), U(right, top), V(right, top), U(right, low), V(right, low))
                t:ClearAllPoints()
                t:SetPoint("TOPLEFT", left, -top)
                t:SetSize(right - left, low - top)
                t:Show()
            end
            if height == "land" then
                for _, q in ipairs(dungeon.pictures.land) do
                    Show(q[1], (b[2] - 32 * TILE + q[2] * TILE) * k, (b[1] - 32 * TILE + q[3] * TILE) * k, TILE * k, 0, 0, TILE * k)
                end
            else
                local pics = {}
                for _, a in ipairs(dungeon.pictures) do
                    for n = 5, #a do
                        local q = a[n]
                        if height >= a[3] + q[6] - 1 and height <= a[3] + q[7] + 1 then pics[#pics + 1] = { a[3] + q[7], #pics, q, a } end
                    end
                end
                table.sort(pics, function(m, n) if m[1] ~= n[1] then return m[1] < n[1] end return m[2] < n[2] end)
                for n, one in ipairs(pics) do
                    local q, a = one[3], one[4]
                    local c, e = math.cos(a[4]), math.sin(a[4])
                    -- The upper left corner of a picture is its lowest x and highest y in the building.
                    local x, y = q[2], q[3] + q[5]
                    local east, south = -a[2] + c * y + e * x, -a[1] - e * y + c * x
                    Show(q[1], (b[2] + east) * k, (b[1] + south) * k, e * q[4] * k, c * q[4] * k, -c * q[5] * k, e * q[5] * k)
                    if cell.used > 0 then cell.pics[cell.used]:SetDrawLayer("ARTWORK", math.min(7, math.floor(n / #pics * 15) - 8)) end
                end
            end
        end
        if cell then for n = cell.used + 1, #cell.pics do cell.pics[n]:Hide() end end
    end
end

-- The faces of all the bosses of a dungeon, in rows of 6, boss 1 first. The window cuts them out of one picture and draws them on
-- its map, so their size can be changed there.
heads.page = 24        -- the page number of this picture
function heads.Draw(iid)
    local key = iid .. ":faces"
    if drawn == key then return end
    drawn = key
    art:Hide(); marks:Hide(); heads:Show()
    for _, c in ipairs(cells) do c:Hide() end
    for n = 1, 24 do
        local one = rawget(heads, n)
        if one then one.back:Hide(); one.skull:Hide(); one.face:Hide() end
    end
    for _, p in ipairs(ns.Dungeons[iid].pages) do
        for _, b in ipairs(p.bosses) do
            local n = b[1]
            local one = rawget(heads, n)
            if not one then
                one = { back = Disc(heads, 154, 0.07, 0.07, 0.08, "BORDER"), face = Disc(heads, 154, 0, 0, 0), skull = heads:CreateTexture(nil, "BORDER") }
                one.skull:SetDrawLayer("BORDER", 1)
                one.skull:SetSize(90, 90)
                one.skull:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
                for _, part in pairs(one) do part:SetPoint("CENTER", heads, "TOPLEFT", ((n - 1) % 6 + 0.5) * W / 6, -(math.floor((n - 1) / 6) + 0.5) * H / 4) end
                heads[n] = one
            end
            local look = Look(iid, n)
            one.back:Show(); one.skull:Show()
            one.face:SetShown(look and SetPortraitTextureFromCreatureDisplayID and pcall(SetPortraitTextureFromCreatureDisplayID, one.face, look) or false)
        end
    end
    faced = GetTime()
end

-- Are the pictures of the drawn page loaded? The game loads them in the background.
local function Loaded(list, count)
    for i = 1, count do
        local t = list[i]
        if t.IsObjectLoaded and Plain(t:IsObjectLoaded()) == false then return false end
    end
    return true
end
local function PageLoaded()
    if heads:IsShown() then return GetTime() - faced > 1 end
    if art:IsShown() then return Loaded(tiles, used) end
    for _, c in ipairs(cells) do if c:IsShown() and not Loaded(c.pics, c.used) then return false end end
    return true
end

-- Group members on the plan, in the game.
local mates = {}
for i = 1, 4 do
    mates[i] = Disc(marks, 14, 1, 1, 1, "OVERLAY")
    mates[i]:Hide()
end

-- Which room ----------------------------------------------------------------------------------------------------------

-- 32-bit FNV-1a, as the room names in Dungeons.lua are stored.
local function Hash(text)
    local h = 2166136261
    for i = 1, #text do
        h = bit.bxor(h, text:byte(i)) % 4294967296
        h = (h * 16777216 % 4294967296 + h * 403) % 4294967296
    end
    return h
end
ns.Hash = Hash

local language
local function IsArea(a, text, hash)
    if a.a and C_Map.GetAreaInfo and Plain(C_Map.GetAreaInfo(a.a)) == text then return true end
    if not language then
        local l = GetLocale()
        if l == "enGB" then l = "enUS" end
        language = 0
        for i, name in ipairs(ns.Locales) do if name == l then language = i end end
    end
    local h = a.h and a.h[language]
    if type(h) == "table" then
        for _, v in ipairs(h) do if v == hash then return true end end
        return false
    end
    return h == hash
end

local function Trim(v)
    v = Plain(v)
    return type(v) == "string" and v:match("^%s*(.-)%s*$") or ""
end

local roomText, roomSpots, roomInstance
local function UpdateRoom(iid, dungeon)
    if roomInstance ~= iid then
        roomInstance, roomText, roomSpots = iid, nil, nil
        state.page = 1
    end
    local text = Trim(GetSubZoneText())
    if text == "" then text = Trim(GetMinimapZoneText()) end
    if text ~= roomText then
        roomText, roomSpots = text, nil
        if text ~= "" and text ~= Trim(GetZoneText()) then
            local hash = Hash(text)
            for _, a in ipairs(dungeon.areas) do
                if IsArea(a, text, hash) then
                    roomSpots = roomSpots or {}
                    for _, spot in ipairs(a.at) do roomSpots[#roomSpots + 1] = spot end
                end
            end
            local onPage = false
            for _, spot in ipairs(roomSpots or {}) do onPage = onPage or spot[1] == state.page end
            if roomSpots and not onPage then state.page = roomSpots[1][1] end
        end
    end
    for _, spot in ipairs(roomSpots or {}) do
        if spot[1] == state.page then return spot[2], spot[3] end
    end
end

-- Live position on our own plans ---------------------------------------------------------------------------------------

-- Position.lua gives yards in the instance; here they become a place on a plan. Markers.lua and Places.lua say which yards
-- the borders of every plan are (box). A plan that is still off can be put right: the player shows two places on it once
-- (Alt + click on the plan, standing there), and that is remembered.
local exact                 -- { x, y (0..1 on the plan), old } while we have a position of our own

-- Places the player showed: a picture that is moved, turned and resized until they fit best (least squares). On the plan
-- right is -y and down is -x of the game.
local function Shown(iid, page)
    local all = HdRMapModDB and HdRMapModDB.places
    return all and all[iid .. ":" .. page]
end
local fits = {}
local function FitOf(iid, page)
    local key = iid .. ":" .. page
    if fits[key] ~= nil then return fits[key] end
    local list, f = Shown(iid, page), false
    if list and #list >= 2 then
        local n, mx, my, mu, mv = #list, 0, 0, 0, 0
        for _, p in ipairs(list) do mx, my, mu, mv = mx - p[2] / n, my - p[1] / n, mu + p[3] * W / n, mv + p[4] * H / n end
        local a, b, size = 0, 0, 0
        for _, p in ipairs(list) do
            local x, y, u, v = -p[2] - mx, -p[1] - my, p[3] * W - mu, p[4] * H - mv
            a, b, size = a + x * u + y * v, b + x * v - y * u, size + x * x + y * y
        end
        if size > 1 then
            a, b = a / size, b / size
            f = { a, b, mu - a * mx + b * my, mv - b * mx - a * my }
        end
    end
    fits[key] = f
    return f
end

local function OnPlan(iid, page, x, y)
    local f = FitOf(iid, page)
    if f then return (f[1] * -y - f[2] * -x + f[3]) / W, (f[2] * -y + f[1] * -x + f[4]) / H end
    local b = ns.Dungeons[iid].pages[page].box   -- top, left, bottom, right
    if b then return (b[2] - y) / (b[2] - b[4]), (b[1] - x) / (b[1] - b[3]) end
end

local function Inside(u, v) return u and u >= 0 and u <= 1 and v >= 0 and v <= 1 end

-- Which floor, where the rooms themselves are known (Places.lua, Rooms.lua: buildings): the floor of the room we are in. Where rooms are
-- inside each other the smallest counts. Near a room but in none, we are in a doorway. Otherwise outside, on a floor without rooms.
local function FloorOfRoom(d, x, y, z)
    local best, size, near, far
    local indoors = {}
    for _, b in ipairs(d.buildings) do
        local c, s = math.cos(b[4]), math.sin(b[4])
        local east, south, up = b[2] - y, b[1] - x, z - b[3]
        local rx, ry = s * east + c * south, c * east - s * south
        for _, r in ipairs(b.rooms) do
            local page = r[7]
            for i = 7, #r do indoors[r[i]] = true; if r[i] == state.page then page = r[i] end end
            local ox = math.max(r[1] - rx, rx - r[4], 0)
            local oy = math.max(r[2] - ry, ry - r[5], 0)
            local oz = math.max(r[3] - up, up - r[6], 0)
            local out = math.sqrt(ox * ox + oy * oy + oz * oz)
            if out == 0 then
                local v = (r[4] - r[1]) * (r[5] - r[2]) * (r[6] - r[3])
                if not best or v < size then best, size = page, v end
            elseif out < (page == state.page and 10 or 3) and (not near or out < far) then
                near, far = page, out
            end
        end
    end
    if best or near then return best or near end
    for i = 1, #d.pages do
        if d.pages[i].box and not indoors[i] then
            local u, v = OnPlan(state.map, i, x, y)
            if Inside(u, v) then return i end
        end
    end
end

local heldUntil = 0         -- the player turned to another floor with the mouse wheel: leave it there for a while
local function FloorStep(iid, d, x, y, z, roomPage)
    if #d.pages < 2 then return end
    if roomPage then return roomPage end
    if d.buildings then return FloorOfRoom(d, x, y, z) end
    -- The floor we are on if its picture contains this place, then any other that does.
    if Inside(OnPlan(iid, state.page, x, y)) then return state.page end
    for i = 1, #d.pages do if Inside(OnPlan(iid, i, x, y)) then return i end end
end

-- Alt + click on the plan: the player is standing there.
local function ShowPlace(u, v)
    local x, y, _, old = ns.Live.Get()
    if not x or old then Say("there is no live position right now. Look around for a moment and try again."); return end
    HdRMapModDB = HdRMapModDB or {}
    HdRMapModDB.places = HdRMapModDB.places or {}
    local key = state.map .. ":" .. state.page
    local list = HdRMapModDB.places[key] or {}
    HdRMapModDB.places[key] = list
    -- A click near an older one replaces it.
    for i = #list, 1, -1 do if (list[i][1] - x) ^ 2 + (list[i][2] - y) ^ 2 < 400 then table.remove(list, i) end end
    list[#list + 1] = { x, y, u, v }
    fits[key] = nil
    Say(#list < 2 and "got it. Now walk to another place, far from here, and Alt + click there on the map too."
        or ("this floor now has its live position, from %d places. More Alt + clicks make it more exact."):format(#list))
end

-- Copying a map to the window -----------------------------------------------------------------------------------------

-- One copy: wait until the map is drawn, hide what should not be in the picture, hold still for 0.4 s.
local copy = { phase = "idle" }
local copied = {}      -- [key] = when it was last copied

local function CopyStop()
    if copy.hide and copy.hidden then copy.hide(false) end
    copy = { phase = "idle" }
end

local function CopyStart(now, key, instance, id, page, rect, ready, hide)
    CopyStop()
    copy = { phase = "wait", key = key, instance = instance, id = id, page = page, rect = rect, ready = ready, hide = hide, time = now }
end

local function CopyStep(now)
    local c = copy
    state.capture = false
    if c.phase == "wait" and now - c.time >= 0.3 then
        if not c.rect() or (c.ready and not c.ready() and now - c.time < 3) then return end
        if c.hide then c.hide(true); c.hidden = true end
        c.phase, c.time = "settle", now
    elseif c.phase == "settle" and now - c.time >= 0.15 then
        local l, t, w, h = c.rect()
        if not l then
            CopyStart(now, c.key, c.instance, c.id, c.page, c.rect, c.ready, c.hide)
            copy.photo = c.photo
            return
        end
        state.left, state.top = Clamp(l, 8191), Clamp(t, 8191)
        state.width, state.height = Clamp(w, 8191), Clamp(h, 8191)
        state.shown, state.shownPage, state.shownInstance = c.id, c.page, c.instance
        state.seq = state.seq + 1
        state.capture = true
        c.phase, c.time = "copy", now
    elseif c.phase == "copy" then
        if now - c.time < 0.4 then
            state.capture = true
        else
            if c.hide then c.hide(false); c.hidden = false end
            c.phase, c.time = "done", now
            copied[c.key] = now
        end
    end
end

-- The game's own arrow and the group's on the zone map. The hidden pins are remembered, so they always come back:
-- also when a fight starts or the map is closed in the middle of a copy.
local hiddenPins = {}
local function HidePlayers(hide)
    for pin in pairs(hiddenPins) do pin:SetAlpha(1) end
    hiddenPins = {}
    if not hide then return end
    pcall(function()
        for pin in WorldMapFrame:EnumeratePinsByTemplate("GroupMembersPinTemplate") do
            hiddenPins[pin] = true
            pin:SetAlpha(0)
        end
    end)
end

local hereWanted = false
local function HideHere(hide)
    SetVisible(here, hereWanted and not hide)
    SetVisible(hereText, hereWanted and not hide)
    for i, m in ipairs(mates) do SetVisible(m, not hide and state.instance and (party[i].class or 0) > 0) end
end

local function ZoneRect()
    local box = WorldMapFrame.ScrollContainer
    if InCombatLockdown() or not (box and box.Child) then return end
    local _, _, w, h = PixelRect(box)
    local l, t, cw, ch = PixelRect(box.Child)
    -- The zone map is copied only when it is not zoomed in.
    if not (w and l) or w < 100 or cw > w * 1.02 or ch > h * 1.02 then return end
    return l, t, cw, ch
end

local function BoxRect()
    local box = WorldMapFrame.ScrollContainer
    if box then return PixelRect(box) end
end

local function CanvasRect() return PixelRect(canvas) end

-- DungeonJournal -------------------------------------------------------------------------------------------------------

-- When the player also runs DungeonJournal, its own dungeon map (with bosses and its live position) stays on M, and the
-- window mirrors it from the screen. We only ask it whether that map is showing, and look where it is.
local journalMap = {}  -- [instance] = true once DungeonJournal has put its map on M there
local function Journal()
    local dj = _G.ForeverDungeonJournal_NS
    return type(dj) == "table" and type(dj.IsWorldMapOverlayAttached) == "function" and dj or nil
end

-- Can we measure the position here? From 1.60.2 on the game keeps the tracking arrow to itself (C_Navigation is closed to addons): then
-- the window finds us by the minimap alone.
local function CanMeasure() return ns.Live and ns.Live.Available() or false end

-- Do we work out the position ourselves? Not where DungeonJournal does it: two addons would fight over the same arrow.
local takenOver           -- DungeonJournal is there, but we do the position in this dungeon
local function Own()
    if not Journal() or takenOver then return true end
    local db = _G.ForeverDungeonJournalDB
    return type(db) == "table" and db.livePositionOff == true
end

-- DungeonJournal shows no position here (a place it cannot measure, or a game version it does not know): after a while we do it, until
-- the player leaves. Its tracking stops meanwhile, as with the switch in its own settings, but those settings stay as they are.
local TAKE_OVER = 10
local lastDot, journalIsOff
local function GiveBack()
    lastDot = nil
    if not takenOver then return end
    takenOver = nil
    local dj = Journal()
    if dj and journalIsOff then dj.LivePositionOff = journalIsOff end
    journalIsOff = nil
    if dj and type(dj.DungeonPosLiveChanged) == "function" then pcall(dj.DungeonPosLiveChanged) end
end
-- dot: nil for none, "old" for one that DungeonJournal has faded because it has no fresh position.
local function TakeOver(now, dot)
    if Own() or not enabled or dot == "fresh" then lastDot = now; return end
    lastDot = lastDot or now
    if now - lastDot < (dot and 3 or 1) * TAKE_OVER then return end
    local dj = Journal()
    takenOver = state.map
    if dj and type(dj.LivePositionOff) == "function" then
        journalIsOff = dj.LivePositionOff
        dj.LivePositionOff = function() return true end
        if type(dj.DungeonPosLiveChanged) == "function" then pcall(dj.DungeonPosLiveChanged) end
    end
    Say("DungeonJournal shows no position here, so HdR Map works it out itself.")
end

-- DungeonJournal works out the live position only while one of its maps is up, and switches its small map off every time M
-- is opened. We switch it on again (what its own button does) when M closes and when a dungeon is entered. Opened by us it
-- is kept invisible: the window draws the big map from M, and only needs to know where the dot is. Opened by the player's
-- own click it stays as it is.
local smallMode = "hidden"    -- /hdrmap small: "hidden" or "shown"
local smallIsOurs = false
local shot                    -- the small map while it is shown big for its picture (see TakeShot)
local function SetOurs(ours)
    smallIsOurs = ours
    HdRMapModDB = HdRMapModDB or {}
    HdRMapModDB.smallOurs = ours or nil   -- a /reload inside a dungeon must not forget it: the map would pop up
end

-- clicked: a window of the game or of DungeonJournal was just closed. Both switch the small map off when they open, so if it
-- is on now, the player asked for it. On a loading screen "on" only means that it was on before, whoever did it.
local function WantSmallMap(clicked)
    if not (enabled and Journal() and not Own() and IsInInstance()) then return end
    local db = _G.ForeverDungeonJournalDB
    if type(db) ~= "table" then return end
    if type(db.smallMap) ~= "table" then db.smallMap = {} end
    if not db.smallMap.on then SetOurs(true)
    elseif clicked then SetOurs(false)
    else smallIsOurs = HdRMapModDB and HdRMapModDB.smallOurs or false end
    db.smallMap.on = true
end

-- The addon is switched off: give the small map back as DungeonJournal made it, closed.
local function ReleaseSmallMap()
    if not smallIsOurs then return end
    SetOurs(false)
    local db = _G.ForeverDungeonJournalDB
    if type(db) == "table" and type(db.smallMap) == "table" then db.smallMap.on = false end
    local small = _G.ForeverDungeonJournalSmallMap
    if small then small:SetAlpha(1) end
end

-- DungeonJournal's current map: its picture frame, dungeon and floor. It tells every module when it draws one.
local view, viewHooked
local function HookJournal()
    local dj = Journal()
    if viewHooked or not dj or type(dj.RenderMapQuestPins) ~= "function" then return end
    viewHooked = true
    hooksecurefunc(dj, "RenderMapQuestPins", function(name, floor, holder, w, h)
        if type(name) == "string" and holder and type(w) == "number" and type(h) == "number" and w > 0 and h > 0 then
            view = { holder = holder, w = w, h = h, id = 32768 + Hash(name .. "|" .. tostring(floor or 1)) % 32767 }
        end
    end)
end

-- DungeonJournal's own window also switches the small map off, and its position stops with it: on again when it closes.
local journalFrameHooked = false
local function HookJournalWindow()
    local f = _G.ForeverDungeonJournalFrame
    if journalFrameHooked or type(f) ~= "table" or type(f.HookScript) ~= "function" then return end
    journalFrameHooked = true
    f:HookScript("OnHide", function()
        if not (WorldMapFrame and WorldMapFrame:IsShown()) then WantSmallMap(true) end
    end)
end

local mapHooked = false
local function HookMap()
    HookJournal()
    HookJournalWindow()
    if mapHooked or not (WorldMapFrame and WorldMapFrame.HookScript) then return end
    mapHooked = true
    WorldMapFrame:HookScript("OnHide", function()
        if state.map and journalMap[state.map] then WantSmallMap(true) end
    end)
end

-- The dot DungeonJournal puts on its map, 0..1 on the picture.
local dotFrame, dotSearched = nil, 0
local function DotAt(child)
    if not child:IsShown() then return end
    local _, anchor, _, x, y = child:GetPoint(1)
    x, y = Plain(x), Plain(y)
    if anchor ~= view.holder or not (x and y) then return end
    x, y = x / view.w, -y / view.h
    if x >= 0 and x <= 1 and y >= 0 and y <= 1 then return x, y end
end

local function JournalDot()
    -- DungeonJournal fades its dot while it has no fresh position.
    if dotFrame then
        local x, y = DotAt(dotFrame)
        if x then return x, y, (Plain(dotFrame:GetAlpha()) or 1) < 0.9 end
    end
    -- Looking through all pins of the map is slow: not on every update.
    if GetTime() - dotSearched < 0.2 then return end
    dotSearched = GetTime()
    for _, child in ipairs({ view.holder:GetChildren() }) do
        if child.edge and child.fill then
            local x, y = DotAt(child)
            if x then dotFrame = child; return x, y, (Plain(child:GetAlpha()) or 1) < 0.9 end
        end
    end
end

-- The dot is left out of the picture we copy.
local hiddenDots = {}
local function HideDot(hide)
    for part in pairs(hiddenDots) do part:SetAlpha(1) end
    hiddenDots = {}
    if not hide or not view then return end
    for _, child in ipairs({ view.holder:GetChildren() }) do
        if child.edge and child.fill then
            for _, part in ipairs({ child.edge, child.fill }) do hiddenDots[part] = true; part:SetAlpha(0) end
        end
    end
end

local function ZoomedIn()
    local journal = _G.ForeverDungeonJournalFrame
    return journal and (Plain(journal.dungeonMapZoom) or 1) > 1.001
end

-- The picture on M, when all of it is showing (not zoomed in).
local function PictureRect()
    if not view or ZoomedIn() then return end
    local l, t, w, h = PixelRect(view.holder)
    if l and w >= 100 and h >= 100 and l > -1 and t > -1 then return l, t, w, h end
end

local JOURNAL_PAGE = 31   -- page number that means "a picture of DungeonJournal's map"
local SHEET = 20          -- 21, 22, 23: "what the minimap shows on this floor", 1, 2 or 3 drawings in a row (DrawSheet)
local journalOnMap = false
local here31              -- { instance, id, x, y } of DungeonJournal's map, or of our own plan, for the place we are in
-- The number under which the window keeps the picture of one of our plans with an exact position on it.
local function PlanId(iid, page) return 32768 + Hash("plan|" .. iid .. "|" .. page) % 32767 end

local function Photos()
    HdRMapModDB = HdRMapModDB or {}
    HdRMapModDB.photos = HdRMapModDB.photos or {}
    return HdRMapModDB.photos
end

-- What the plans look like changed: take the pictures of them again. The sheets for the minimap stay.
local planTries = {}
local function PlansAgain()
    for key in pairs(Photos()) do
        if type(key) == "string" and key:find("^%d+:") then
            Photos()[key], planTries[key] = nil, nil
            copied["o" .. key], copied["p" .. key] = nil, nil
        end
    end
    drawn = nil
end

-- The looks we do not know, asked from the game with a model nobody sees: by the number of the creature, or from the boss itself
-- when it is your target. Kept, so every boss is asked for once.
local LearnFaces
do
local LOOK = 4         -- 2: pictures without the bosses on them; 3: every look asked with a model of its own; 4: no lines between the pieces
local models = {}      -- [dungeon:boss] = the model that asks, and since when
local function Learned(iid, n, look)
    HdRMapModDB.faces = HdRMapModDB.faces or {}
    HdRMapModDB.faces[iid .. ":" .. n] = look
    Photos()["f" .. iid], copied["f" .. iid] = nil, nil
    for page in ipairs(ns.Dungeons[iid].pages) do planTries[iid .. ":" .. page] = nil end
    drawn = nil
end
-- A model keeps the look of the creature before until the next one has come, so every boss has his own.
local function Ask(way, what, now)
    local m = CreateFrame("PlayerModel", nil, UIParent)
    m:SetSize(1, 1)
    m:SetPoint("TOPLEFT")
    m:SetAlpha(0)
    pcall(m[way], m, what)
    return { frame = m, from = now }
end
local function Answer(m)
    local ok, look = pcall(m.frame.GetDisplayInfo, m.frame)
    look = ok and Plain(look)
    return type(look) == "number" and look > 0 and look or nil
end
-- True while it waits for the game; then the picture of the faces waits too.
function LearnFaces(now)
    HdRMapModDB = HdRMapModDB or {}
    local db = HdRMapModDB
    if ns.Faces and db.look ~= LOOK then
        PlansAgain()
        if (db.look or 0) < 3 then db.faces = nil end
        db.look = LOOK
        for key in pairs(Photos()) do if type(key) == "string" and key:find("^f%d") then Photos()[key], copied[key] = nil, nil end end
        planTries, drawn = {}, nil
    end
    local iid = state.instance and state.map
    local d = iid and ns.Dungeons[iid]
    if not d or not SetPortraitTextureFromCreatureDisplayID or InCombatLockdown() then return false end
    local target = UnitExists("target") and Plain(UnitName("target"))
    local waits = false
    for _, p in ipairs(d.pages) do
        for _, b in ipairs(p.bosses) do
            local n = b[1]
            if not Look(iid, n) then
                local key, who = iid .. ":" .. n, ns.Faces and ns.Faces[iid] and ns.Faces[iid][n]
                if who and not models[key] then models[key] = Ask("SetCreature", -who, now) end
                if target == b[4] and not models["t" .. key] then models["t" .. key] = Ask("SetUnit", "target", now) end
                for _, k in ipairs({ key, "t" .. key }) do
                    local m = models[k]
                    local look = m and now - m.from > 0.2 and Answer(m)
                    if look then
                        Learned(iid, n, look)
                        m.frame:Hide()
                        break
                    elseif m and now - m.from < 4 then waits = true end
                end
            end
        end
    end
    return waits
end
end

-- The plans of the new dungeons are made of the game's minimap pictures; for the old ones the window has DrawSheet's picture. So
-- it can look for what the minimap shows there, and the middle of the minimap is where we are. Here: where the minimap is on the screen and how much of the plan it shows.
local MinimapOnPlan
do
local RADIUS = { [0] = 700 / 3, 200, 500 / 3, 400 / 3, 100, 200 / 3 }   -- yards by zoom, outdoors and indoors; the window tries others too
local INDOORS = { [0] = 150, 120, 90, 60, 40, 25 }
function MinimapOnPlan()
    local d, m = ns.Dungeons[state.map], _G.Minimap
    local p = d and d.pages[state.page]
    if not (p and p.box and m and m.IsVisible and m:IsVisible()) then return end
    if not p.pieces and not Photos()["r" .. state.map .. ":" .. state.page] then return end
    if C_CVar and Plain(C_CVar.GetCVar("rotateMinimap")) == "1" then return end
    local ok, yards = pcall(C_Minimap and C_Minimap.GetViewRadius or error)
    yards = ok and Plain(yards)
    if type(yards) ~= "number" or yards < 10 or yards > 500 then
        local zooms = IsIndoors and Plain(IsIndoors()) and INDOORS or RADIUS
        yards = zooms[Plain(m:GetZoom()) or 0] or zooms[0]
    end
    local l, t, w, h = PixelRect(m)
    if not l or w < 50 or l < 0 or t < 0 then return end
    local part = Clamp(yards / (p.box[1] - p.box[3]) * 2000, 8191)
    if part < 20 then return end
    return Clamp(l + w / 2, 8191), Clamp(t + h / 2, 8191), part, Clamp(w, 8191)
end
end

local function FindLiveMap(open)
    state.liveW, state.liveBig, state.mini, journalOnMap = nil, nil, nil, false
    if Own() then
        here31 = nil
        if state.instance and state.map and exact then
            here31 = { own = true, instance = state.map, id = PlanId(state.map, state.page), x = exact.x, y = exact.y, stale = exact.old }
        elseif state.instance and state.map and not (state.hasPos and CanMeasure()) and MinimapOnPlan() then
            here31 = { own = true, instance = state.map, id = PlanId(state.map, state.page) }   -- the window can find us by the minimap
        end
        local x, y, part, wide
        if here31 then x, y, part, wide = MinimapOnPlan() end
        state.floor = nil
        if x then
            state.mini, state.liveL, state.liveT, state.liveW, state.liveH = true, x, y, part, wide
            local pages = ns.Dungeons[state.map].pages
            local page = math.floor(GetTime() * 2) % #pages + 1
            local p, own = pages[page], pages[state.page]
            if p.box and (p.pieces or Photos()["r" .. state.map .. ":" .. page]) then
                state.map2, state.floor = state.map, page
                state.floorHigh, state.planHigh = Clamp((p.box[1] - p.box[3]) * 2, 8191), Clamp((own.box[1] - own.box[3]) * 2, 8191)
            end
        end
        if open and state.map and Journal() then
            local ok, attached = pcall(Journal().IsWorldMapOverlayAttached)
            if ok and attached then journalMap[state.map] = true end
        end
        return
    end
    if here31 and here31.own then here31 = nil end
    if here31 and here31.instance ~= state.map then here31 = nil end
    if here31 then here31.x = nil end
    local dj = state.instance and state.map and Journal()
    if not dj then return end
    local ok, attached = pcall(dj.IsWorldMapOverlayAttached)
    if not (ok and attached) then return end
    if view and view.holder:IsVisible() then
        if not here31 or here31.id ~= view.id then here31 = { instance = state.map, id = view.id } end
        here31.x, here31.y, here31.stale = JournalDot()
    end
    local l, t, w, h
    if open then
        journalMap[state.map] = true
        journalOnMap = here31 ~= nil
        state.liveBig = true
        l, t, w, h = BoxRect()
    else
        local small = _G.ForeverDungeonJournalSmallMap
        if small and small:IsVisible() then
            local hide = smallIsOurs and smallMode == "hidden"
            if shot then
                -- its picture is being taken: leave it big
            elseif hide then
                if small:GetAlpha() > 0 then small:SetAlpha(0) end
                if small:GetScale() > 0.011 then small:SetScale(0.01) end
            else
                if small:GetAlpha() < 1 then small:SetAlpha(1) end
                l, t, w, h = PixelRect(small.body or small)
            end
        end
    end
    if l and w >= 60 and h >= 60 and l > -1 and t > -1 then
        state.liveL, state.liveT = Clamp(l, 8191), Clamp(t, 8191)
        state.liveW, state.liveH = Clamp(w, 8191), Clamp(h, 8191)
    end
end

-- The picture of a map used to need M once on every floor; until then the window had nothing to put the player on. Now
-- the hidden small map is shown big in the middle of the screen for about a second, once per floor and never in a fight,
-- and copied from there. HdRMapModDB.photos remembers which floors are done.
local function ShotEnd()
    local s = shot
    if not s then return end
    shot = nil
    s.small:SetAlpha(0)
    s.small:SetScale(0.01)
    s.small:SetFrameStrata(s.strata or "MEDIUM")
    -- When M was opened in the meantime, DungeonJournal has already moved its map there: then it is no longer ours to set.
    if s.panel and s.panel:GetParent() == s.parent then s.panel:SetFrameStrata(s.panelStrata or "MEDIUM") end
    if s.point[1] then
        s.small:ClearAllPoints()
        s.small:SetPoint(unpack(s.point, 1, 5))
    end
end

local function ShotStart(small, id)
    local w, h = Plain(small:GetWidth()), Plain(small:GetHeight())
    if not (w and h) or w < 50 or h < 50 then return false end
    local journal = _G.ForeverDungeonJournalFrame
    local panel = journal and journal.dungeonMapPanel
    shot = { small = small, id = id, time = GetTime(), panel = panel, parent = panel and panel:GetParent(), strata = small:GetFrameStrata(),
        panelStrata = panel and panel:GetFrameStrata(), point = { small:GetPoint(1) } }
    small:SetFrameStrata("FULLSCREEN_DIALOG")
    if panel then panel:SetFrameStrata("FULLSCREEN_DIALOG") end
    small:SetScale(math.min(UIParent:GetHeight() * 0.8 / h, UIParent:GetWidth() * 0.8 / w))
    small:ClearAllPoints()
    small:SetPoint("CENTER", UIParent, "CENTER")
    small:SetAlpha(1)
    return true
end

local shotId, shotSince, shotTries = nil, 0, {}
-- true while the map is ready to be copied; the caller copies it like any other map.
local function TakeShot(now, open)
    local small = _G.ForeverDungeonJournalSmallMap
    local id = here31 and here31.id
    local fine = id and not open and not InCombatLockdown() and small and small:IsVisible() and view and view.id == id
        and smallIsOurs and smallMode == "hidden"
    if not fine or (shot and shot.id ~= id) then ShotEnd(); shotId = nil; return false end
    -- The picture could not be taken (the map was zoomed in meanwhile, for example): never leave the big map standing on the screen.
    if shot and now - shot.time > 2.5 then ShotEnd(); shotId = nil; return false end
    if shot then return true end
    if Photos()[id] or (shotTries[id] or 0) >= 2 or ZoomedIn() then return false end
    -- The window needs a moment after we enter; a floor that only flashes by is not worth a picture.
    if shotId ~= id then shotId, shotSince = id, now end
    if now - shotSince < 4 then return false end
    shotTries[id] = (shotTries[id] or 0) + 1
    if not ShotStart(small, id) then return false end
    Say("taking a picture of this map for monitor 2. Only once per floor.")
    return true
end

-- The same for our own plans: without DungeonJournal every floor is shown once for two seconds and its picture is taken,
-- so M is never needed. planShot is the floor being shown.
local planShot, planSince, planKey = nil, 0, nil
local function PlanShot(now, open, dungeon)
    local key = state.instance and dungeon and Own() and not open and not InCombatLockdown() and not dungeon.pages[state.page].noart
        and state.map .. ":" .. state.page
    if not key or planShot and (planShot.key ~= key or now - planShot.time > 12) then
        if planShot then planShot = nil; CopyStop() end
        planKey = nil
        return false
    end
    if planShot then return true end
    local done = Photos()[key]
    if done and (Photos()["r" .. key] or not dungeon.pages[state.page].slices) and (Photos()["f" .. state.map] or not ns.Faces) or (planTries[key] or 0) >= 2 then return false end
    if planKey ~= key then planKey, planSince = key, now end
    if now - planSince < 4 then return false end
    planTries[key] = (planTries[key] or 0) + 1
    planShot = { key = key, time = now }
    copied["o" .. key], copied["p" .. key], copied["r" .. key] = done and now, done and now, Photos()["r" .. key] and now or nil
    copied["f" .. state.map] = nil
    Say("taking a picture of this map for monitor 2. Only once per floor.")
    return true
end

-- Showing the plan ----------------------------------------------------------------------------------------------------

local BAR = 30
local bar = CreateFrame("Frame", nil, cover)
bar:SetPoint("TOPLEFT"); bar:SetPoint("TOPRIGHT")
bar:SetHeight(BAR)
local barText = Text(bar, 13)
barText:SetPoint("LEFT", 10, 0)
barText:SetTextColor(0.65, 0.65, 0.68)
barText:SetText("HdR Map")

local closed = false   -- closed with x until the map is opened again
local function Flip(by)
    local d = state.map and ns.Dungeons[state.map]
    if d and state.instance then state.page = (state.page - 1 + by) % #d.pages + 1; slowAt, heldUntil = 0, GetTime() + 10 end
end
local function BarButton(text, width, right, click)
    local b = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetPoint("RIGHT", right, 0)
    b:SetText(text)
    b:SetScript("OnClick", click)
    return b
end
local scan, ScanStop
BarButton("X", 26, -4, function()
    if scan then ScanStop("stopped. Type /hdrmap scan to start again."); return end
    closed = true
    cover:Hide()
end)
cover:SetScript("OnMouseUp", function(_, button)
    if button ~= "LeftButton" or scan or not (IsAltKeyDown() and state.instance and Own()) then return end
    local l, b, w, h = canvas:GetScaledRect()
    local x, y = GetCursorPosition()
    l, b, w, h, x, y = Plain(l), Plain(b), Plain(w), Plain(h), Plain(x), Plain(y)
    if not (l and w and h and x and y) or w <= 0 or h <= 0 then return end
    local u, v = (x - l) / w, 1 - (y - b) / h
    if Inside(u, v) then ShowPlace(u, v) end
end)
cover:SetMovable(true)
cover:RegisterForDrag("LeftButton")
cover:SetScript("OnDragStart", function() if cover.small then cover:StartMoving() end end)
local nextButton = BarButton(">", 34, -36, function() Flip(1) end)
local prevButton = BarButton("<", 34, -74, function() Flip(-1) end)
cover:EnableMouseWheel(true)
cover:SetScript("OnMouseWheel", function(_, delta) Flip(delta > 0 and -1 or 1) end)

-- Our own small map, for /hdrmap small without DungeonJournal: in a corner, drag it where you like.
local SMALL = 330
cover:SetScript("OnDragStop", function()
    cover:StopMovingOrSizing()
    local l, b = Plain(cover:GetLeft()), Plain(cover:GetBottom())
    if cover.small and l and b then
        HdRMapModDB = HdRMapModDB or {}
        HdRMapModDB.smallAt = { l, b }
    end
end)
local placed = {}
local function PlaceSmall()
    if placed.anchor == "small" then return true end
    placed.anchor, cover.small = "small", true
    cover:SetFrameStrata("MEDIUM")
    cover:ClearAllPoints()
    local p = HdRMapModDB and HdRMapModDB.smallAt
    if p then cover:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", p[1], p[2])
    else cover:SetPoint("RIGHT", UIParent, "RIGHT", -20, 60) end
    cover:SetSize(SMALL, SMALL * H / W)
    canvas:SetScale(SMALL / W)
    canvas:ClearAllPoints()
    canvas:SetPoint("BOTTOM", cover, "BOTTOM")
    bar:Hide()
    return true
end

-- Over the game's map (box) or, while saving all maps, in the middle of the screen (box = nil).
local function PlacePlan(box)
    local e = UIParent:GetEffectiveScale()
    local w, h
    if box then
        local _, _, bw, bh = box:GetScaledRect()
        w, h = Plain(bw), Plain(bh)
        if not (w and h) or w < 50 or h < 50 then return false end
        w, h = w / e, h / e
    else
        h = UIParent:GetHeight() * 0.86
        w = (h - BAR) * W / H
    end
    local anchor = box or UIParent
    if placed.anchor == anchor and not cover.small and math.abs(placed.w - w) < 0.5 and math.abs(placed.h - h) < 0.5 then return true end
    if cover.small then cover.small = nil; cover:SetFrameStrata("FULLSCREEN_DIALOG"); bar:Show() end
    placed.anchor, placed.w, placed.h = anchor, w, h
    cover:ClearAllPoints()
    cover:SetPoint("CENTER", anchor, "CENTER")
    cover:SetSize(w, h)
    canvas:SetScale(math.min(w / W, (h - BAR) / H))
    canvas:ClearAllPoints()
    canvas:SetPoint("BOTTOM", cover, "BOTTOM")
    return true
end

-- The pictures for the window are of the plan alone: it draws the bosses, the names and you over it.
local function HidePins(hide)
    HideHere(hide)
    marks:SetShown(not hide and art:IsShown())
end
local function ShowHere(x, y)
    hereWanted = x ~= nil
    if x and not (here.x and math.abs(here.x - x) * W < 0.7 and math.abs(here.y - y) * H < 0.7) then
        here.x, here.y = x, y
        here:ClearAllPoints()
        here:SetPoint("CENTER", marks, "TOPLEFT", x * W, -y * H)
    end
    for i, m in ipairs(mates) do
        local p = party[i]
        if (p.class or 0) > 0 and (m.x ~= p.x or m.y ~= p.y or m.class ~= p.class) then
            m.x, m.y, m.class = p.x, p.y, p.class
            -- A room has one spot for everybody in it: spread the dots around it.
            -- With an exact position everybody has their own.
            local angle, apart = math.pi * (i / 2 - 0.25), exact and 0 or 22
            local c = p.color
            m:SetColorTexture(c and c.r or 1, c and c.g or 1, c and c.b or 1, 1)
            m:ClearAllPoints()
            m:SetPoint("CENTER", marks, "TOPLEFT", p.x * W + apart * math.cos(angle), -p.y * H + apart * math.sin(angle))
        end
    end
    HideHere(copy.hidden)
end

-- Group ---------------------------------------------------------------------------------------------------------------

local PREFIX = "HdRMapMod"   -- the old name on purpose: group members with an older version still understand it
local rooms = {}       -- [full name] = { iid, page, x, y, time } as members with this addon sent it
local sentText, sentTime = nil, 0
local groupBlocked = false   -- the game refuses messages between addons here
local groupSaid = false      -- already told in this dungeon

-- What the game answered to a message: sent, refused by its lockdown, or anything else (sent too often...).
local function SendAnswer(ok, result)
    if not ok then return "failed" end
    result = Plain(result)
    if result == nil or result == true or result == 0 then return "sent" end
    local codes = Enum and Enum.SendAddonMessageResult
    if result == (codes and codes.AddOnMessageLockdown or 11) then return "blocked" end
    return "failed"
end

-- Tell the group which room we are in: when it changes, and every 10 seconds.
local function SendRoom(now)
    if not (state.instance and state.hasPos) or not IsInGroup() then sentText, groupBlocked = nil, false; return end
    local text = ("%d:%d:%d:%d"):format(state.map, state.page, Clamp(state.x * 1000, 1000), Clamp(state.y * 1000, 1000))
    if now - sentTime < (text == sentText and 10 or exact and 2 or 1) then return end
    sentText, sentTime = text, now
    local channel = IsInGroup(LE_PARTY_CATEGORY_INSTANCE or 2) and "INSTANCE_CHAT" or IsInRaid() and "RAID" or "PARTY"
    local answer = SendAnswer(pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, channel))
    groupBlocked = answer == "blocked"
    if answer == "failed" then sentText = nil end   -- try again in a second
    -- With DungeonJournal's map up the group is not shown anyway.
    if groupBlocked and not groupSaid and not here31 then
        groupSaid = true
        Say("the game blocks messages between addons here, so your group cannot be shown on the map. Your own room still works, and the group comes back by itself if the game allows it again.")
    end
end

local function ReadRoom(prefix, text, _, sender)
    prefix, text, sender = Plain(prefix), Plain(text), Plain(sender)
    if prefix ~= PREFIX or type(text) ~= "string" or type(sender) ~= "string" then return end
    local iid, page, x, y = text:match("^(%d+):(%d+):(%d+):(%d+)$")
    if not iid then return end
    x, y = tonumber(x) / 1000, tonumber(y) / 1000
    if x > 1 or y > 1 then return end
    rooms[Ambiguate(sender, "none")] = { tonumber(iid), tonumber(page), x, y, GetTime() }
end

local function UpdateParty(now)
    for i = 1, 4 do
        local p, unit = party[i], "party" .. i
        p.class = 0
        if UnitExists(unit) then
            local x, y
            if state.instance then
                local name = Plain(GetUnitName(unit, true))
                local r = name and rooms[name]
                if r and r[1] == state.map and r[2] == state.page and now - r[5] < 25 then x, y = r[3], r[4] end
            elseif state.map then
                local pos = C_Map.GetPlayerMapPosition(state.map, unit)
                if pos then
                    x, y = pos:GetXY()
                    x, y = Plain(x), Plain(y)
                end
            end
            -- 0, 0 is what the game answers for somebody who is not on this map.
            if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 and (x > 0 or y > 0) then
                local _, file, id = UnitClass(unit)
                id, file = Plain(id), Plain(file)
                p.class = type(id) == "number" and id >= 1 and id <= 13 and id or 14
                p.color = file and RAID_CLASS_COLORS and RAID_CLASS_COLORS[file]
                p.x, p.y = x, y
            end
        end
    end
end

-- Saving all maps -----------------------------------------------------------------------------------------------------

function ScanStop(text)
    scan, state.scan = nil, nil
    CopyStop()
    cover:Hide()
    Say(text)
end

local function ScanStart()
    if scan then ScanStop("stopped."); return end
    if InCombatLockdown() or state.instance then Say("start this outside dungeons and out of combat."); return end
    scan = { at = 0, list = {}, from = GetTime() + 2 }   -- the window needs a moment to open its map
    local ids = {}
    for iid in pairs(ns.Dungeons) do ids[#ids + 1] = iid end
    table.sort(ids)
    for _, iid in ipairs(ids) do
        for page, p in ipairs(ns.Dungeons[iid].pages) do
            scan.list[#scan.list + 1] = { iid, page }
            if p.slices then scan.list[#scan.list + 1] = { iid, page, true } end
        end
        if ns.Faces and ns.Faces[iid] then scan.list[#scan.list + 1] = { iid, 1, "faces" } end
    end
    CopyStop()
    Say("saving " .. #scan.list .. " pictures of the dungeon maps, about four minutes. Keep the HdR Map program open (it switches to the map by itself) and do not cover the game. Type /hdrmap scan again to stop.")
end

local function ScanStep(now)
    if InCombatLockdown() then ScanStop("stopped, you are in combat. Type /hdrmap scan to start again."); return end
    if now < scan.from then state.scan, state.capture = 0, false; return end
    if copy.phase == "idle" or copy.phase == "done" then
        scan.at = scan.at + 1
        local item = scan.list[scan.at]
        if not item then
            HdRMapModDB = HdRMapModDB or {}
            HdRMapModDB.plans = true
            for _, one in ipairs(scan.list) do if one[3] == true then Photos()["r" .. one[1] .. ":" .. one[2]] = true end end
            ScanStop("all dungeon maps are saved.")
            return
        end
        state.scan = math.floor((scan.at - 1) * 100 / #scan.list)
        PlacePlan(nil)
        if item[3] == "faces" then heads.Draw(item[1]) elseif item[3] then DrawSheet(item[1], item[2]) else DrawPage(item[1], item[2]) end
        ShowHere(nil)
        prevButton:Hide(); nextButton:Hide()
        barText.now = nil
        barText:SetText("Saving dungeon maps " .. scan.at .. " / " .. #scan.list)
        cover:Show()
        if item[3] == "faces" then CopyStart(now, "scan" .. scan.at, true, item[1], heads.page, CanvasRect, PageLoaded, nil)
        elseif item[3] then CopyStart(now, "scan" .. scan.at, true, PlanId(item[1], item[2]), SHEET + SheetSide(ns.Dungeons[item[1]].pages[item[2]]), CanvasRect, PageLoaded, nil)
        else CopyStart(now, "scan" .. scan.at, true, item[1], item[2], CanvasRect, PageLoaded, HidePins) end
    end
    CopyStep(now)
end

-- Updates -------------------------------------------------------------------------------------------------------------

local openedAt
local function UpdateMap(now, dungeon)
    local open = WorldMapFrame and WorldMapFrame:IsShown()
    if not open then closed, openedAt = false, nil end
    if open and not openedAt then openedAt = now end
    HookMap()
    FindLiveMap(open)
    -- Give DungeonJournal a moment to put its map on M. Where it does, ours stays away.
    local yield = Journal() and (journalMap[state.map or 0] or now - (openedAt or now) < 0.5)
    local planned = open and dungeon and not closed and not yield and PlacePlan(WorldMapFrame.ScrollContainer)
    if planned then
        DrawPage(state.map, state.page)
        ShowHere(state.hasPos and state.x or nil, state.y)
        SetVisible(prevButton, #dungeon.pages > 1); SetVisible(nextButton, #dungeon.pages > 1)
        local text = "HdR Map" .. (#dungeon.pages > 1 and "  -  mouse wheel: other floor" or "")
        if barText.now ~= text then barText.now = text; barText:SetText(text) end
    end
    local learning = dungeon and LearnFaces(now)
    local pictured = not planned and not learning and PlanShot(now, open, dungeon)
    if pictured then
        PlacePlan(nil)
        local floor = state.map .. ":" .. state.page
        local plain = copied["o" .. floor] and copied["p" .. floor]
        if plain and dungeon.pages[state.page].slices and not copied["r" .. floor] then DrawSheet(state.map, state.page)
        elseif plain and ns.Faces then heads.Draw(state.map)
        else DrawPage(state.map, state.page) end
        ShowHere(nil)
        SetVisible(prevButton, false); SetVisible(nextButton, false)
        if barText.now ~= "shot" then barText.now = "shot"; barText:SetText("HdR Map  -  a picture for monitor 2") end
    end
    local little = not planned and not pictured and not open and dungeon and smallMode == "shown" and Own() and PlaceSmall()
    if little then
        DrawPage(state.map, state.page)
        ShowHere(state.hasPos and state.x or nil, state.y)
    end
    SetVisible(cover, planned or pictured or little)

    if copy.phase == "done" and copy.photo then
        Photos()[copy.photo] = true
        copy.photo = nil
        ShotEnd()
    end
    local key, id
    if TakeShot(now, open) then key, id = "j" .. here31.id, here31.id
    elseif journalOnMap then key, id = "j" .. here31.id, here31.id
    elseif planned or pictured then
        -- Two pictures of the same plan: one for the exact position and one for the room, the window keeps them apart.
        local floor = state.map .. ":" .. state.page
        key, id = "p" .. floor, state.map
        if Own() and not (copied["o" .. floor] and now - copied["o" .. floor] < 300) then key, id = "o" .. floor, PlanId(state.map, state.page) end
        if copied["o" .. floor] and copied["p" .. floor] then Photos()[floor] = true end
        if copied["r" .. floor] then Photos()["r" .. floor] = true end
        local sheet = pictured and dungeon.pages[state.page].slices
        if copied["f" .. state.map] then Photos()["f" .. state.map] = true end
        sheet = sheet and not copied["r" .. floor]
        local faces = pictured and ns.Faces and not copied["f" .. state.map]
        if pictured and Photos()[floor] and sheet then key, id = "r" .. floor, PlanId(state.map, state.page)
        elseif pictured and Photos()[floor] and faces then key, id = "f" .. state.map, state.map end
        if pictured and Photos()[floor] and not sheet and not faces then
            planShot = nil
            cover:Hide()
            CopyStop()
            state.capture = false
            return
        end
    elseif open and state.instance and not dungeon then key, id = "i" .. (state.map or 0), state.map
    elseif open and not state.instance then id = Plain(WorldMapFrame:GetMapID()); key = id and "m" .. id end
    if not key or not id or id == 0 then
        if copy.phase ~= "idle" then CopyStop() end
        state.capture = false
        return
    end
    -- A map that was copied a moment ago is not copied (and its arrows not hidden) again.
    -- An instance without a plan of ours (battlegrounds): copy what the map shows, again every 3 seconds.
    local kind = key:sub(1, 1)
    if key ~= copy.key or (copy.phase == "done" and kind == "i" and now - copy.time >= 3) then
        local last = copied[key]
        if kind == "j" and (shot or not (last and now - last < 30)) then
            CopyStart(now, key, true, id, JOURNAL_PAGE, PictureRect, nil, HideDot)
            copy.photo = id
        elseif last and kind ~= "i" and now - last < (planned and 300 or 30) then
            CopyStop()
            copy = { phase = "done", key = key, time = now }
        elseif kind == "r" then CopyStart(now, key, true, id, SHEET + SheetSide(dungeon.pages[state.page]), CanvasRect, PageLoaded)
        elseif kind == "f" then CopyStart(now, key, true, id, heads.page, CanvasRect, PageLoaded)
        elseif kind == "o" then CopyStart(now, key, true, id, JOURNAL_PAGE, CanvasRect, PageLoaded, HidePins)
        elseif planned or pictured then CopyStart(now, key, true, id, state.page, CanvasRect, PageLoaded, HidePins)
        elseif state.instance then CopyStart(now, key, true, id, 0, BoxRect)
        else CopyStart(now, key, false, id, 0, ZoneRect, nil, HidePlayers) end
    end
    CopyStep(now)
end

-- Outside dungeons the addon sleeps: no strip, no updates. /hdrmap world keeps it awake there too (live zone maps).
local outsideSince
local function StaysAwake() return HdRMapModDB and HdRMapModDB.world or false end

local function Wake()
    outsideSince = nil
    if enabled then strip:Show() end
end

local function Sleep()
    GiveBack()
    if ns.Live then ns.Live.Stop() end
    exact, planShot = nil, nil
    CopyStop()
    ShotEnd()
    state.capture = false
    cover:Hide()
    strip:Hide()
end

-- One line in the chat when a dungeon starts and when it ends.
local GOLD, GREEN, GREY = "|cffffd23c%s|r", "|cff66f27a%s|r", "|cffa6a6ac%s|r"
local announced        -- name of the dungeon we said we entered
local function Announce()
    if state.instance then
        local name = Plain((GetInstanceInfo()))
        if type(name) ~= "string" or name == "" or name == announced then return end
        announced = name
        Say(GOLD:format(name) .. " - " .. GREEN:format("live map is up on monitor 2. Good luck!"))
    elseif announced then
        Say(GOLD:format(announced) .. " - " .. GREY:format(StaysAwake() and "you left, monitor 2 is back to the zone map."
            or "you left, monitor 2 goes to sleep until the next dungeon."))
        announced = nil
    end
end

-- The place (instance, room, group in a dungeon) comes from names and messages: ten looks a second are enough.
-- The position outdoors, DungeonJournal's dot and the maps stay at the full rate.
local SLOW = 0.1
local dungeon
local FindExact
local liveIn               -- the instance the live position was started in

-- DungeonJournal has a map here but no position (it cannot measure every place): after a few seconds the window gets our
-- plan with the room you are in, if the plans were saved with /hdrmap scan. The live dot takes over as soon as it is back.
local dotAt = {}
local function RoomInstead(now)
    if here31.own then return false end
    if here31.x or here31.instance ~= dotAt.instance then dotAt = { instance = here31.instance, time = now } end
    return not here31.x and now - dotAt.time > 5 and state.hasPos and dungeon and HdRMapModDB and HdRMapModDB.plans and not shot
end

-- Where we most likely are when a dungeon starts: where we were before a /reload, where we came in last time, the door on the plan, or
-- the room. Returns { x, y, z, wide, high, guess }, see Live.Start, and the floor. The live position starts from there.
local ENTRY = { [289] = { 196.4, 127, 134.9 } }    -- Scholomance: no door on its plans
local cameIn = true        -- through the entrance, not with a /reload
local cameAt = 0
local function OffPlan(page, u, v)
    local b = dungeon.pages[page].box
    return b[1] - v * (b[1] - b[3]), b[2] - u * (b[2] - b[4])
end
local function GroundAt(x, y)
    local p = dungeon and dungeon.pages[state.page]
    if not (p and p.ground and p.box) then return end
    local b = p.box
    local col, row = math.floor((b[2] - y) / (b[2] - b[4]) * 24), math.floor((b[1] - x) / (b[1] - b[3]) * 16)
    if col < 0 or col > 23 or row < 0 or row > 15 then return end
    return p.ground[row * 24 + col + 1], 40
end
local function Before(u, v)
    local db = HdRMapModDB or {}
    local last, entry = db.last, db.entries and db.entries[tostring(state.map)]
    if not cameIn and type(last) == "table" and last.map == state.map and time() - (last.time or 0) < 1800 and dungeon.pages[last.page or 1] then
        return { last.x, last.y, last.z, 15, 10 }, last.page
    end
    if type(entry) == "table" and dungeon.pages[entry[4] or 1] then return { entry[1], entry[2], entry[3], 25, 15 }, entry[4] end
    entry = ENTRY[state.map]
    if entry then return { entry[1], entry[2], entry[3], 25, 20 } end
    local x, y, page, guess
    for i, p in ipairs(dungeon.pages) do
        for _, d in ipairs(p.box and p.doors or {}) do
            local dx, dy = OffPlan(i, d[1], d[2])
            if not x then x, y, page = dx, dy, i
            elseif (dx - x) ^ 2 + (dy - y) ^ 2 > 80 ^ 2 then
                guess = true                            -- several entrances: the one on this floor, and look everywhere
                if i == state.page and page ~= i then x, y, page = dx, dy, i end
            end
        end
    end
    if guess and page ~= state.page then x = nil end
    if x then return { x, y, nil, 25, nil, guess }, page end
    if u and dungeon.pages[state.page] and dungeon.pages[state.page].box then
        x, y = OffPlan(state.page, u, v)
        return { x, y, nil, 60 }
    end
end

-- A place on the floor we are on. A position that is only reckoned, or a little off the plan, stays at its border: seen is better
-- than gone, and the window draws it faint.
local function Put01(x, y, old)
    local u, v = OnPlan(state.map, state.page, x, y)
    if not u then return end
    if not Inside(u, v) then
        if not old and (u < -0.3 or u > 1.3 or v < -0.3 or v > 1.3) then return end
        u, v, old = math.max(0, math.min(1, u)), math.max(0, math.min(1, v)), true
    end
    return u, v, old
end

-- Only in the trial version: twice a second where we think the player is, and how the minimap stands, into the saved settings. Next
-- to the game's own combat log and a screenshot that shows how far off the position really is.
local tracedAt, tracedMap = 0, nil
local function Trace(now, x, y, z, old)
    if now - tracedAt < 0.5 then return end
    tracedAt = now
    HdRMapModDB = HdRMapModDB or {}
    local t = HdRMapModDB.trace or {}
    HdRMapModDB.trace = t
    if #t >= 12000 then return end
    local m = _G.Minimap
    if m and m.GetZoom then
        local cx, cy = m:GetCenter()
        local yards = C_Minimap and C_Minimap.GetViewRadius and Plain(C_Minimap.GetViewRadius())
        local turns = C_CVar and Plain(C_CVar.GetCVar("rotateMinimap"))
        local line = ("minimap zoom %s yards %s turns %s at %.1f %.1f wide %.1f scale %.4f"):format(tostring(Plain(m:GetZoom())), tostring(yards), tostring(turns),
            cx or 0, cy or 0, m:GetWidth() or 0, m:GetEffectiveScale() or 0)
        if line ~= tracedMap then tracedMap = line; t[#t + 1] = line end
    end
    t[#t + 1] = ("%s %.2f %d %d %.1f %.1f %.1f %s"):format(date("%m/%d %H:%M:%S"), now, state.map, state.page, x, y, z or 0, old and "estimated" or "measured")
end

-- Our own live position: started in a dungeon we have a plan of, and used wherever it lands on the plan.
function FindExact(now, roomU, roomV)
    exact = nil
    if not (enabled and Own()) then ns.Live.Stop(); return end
    if not CanMeasure() then
        if liveIn ~= state.map then
            liveIn = state.map
            local _, page = Before(roomU, roomV)
            if page and not roomU and now >= heldUntil then state.page = page end
        end
        return
    end
    if liveIn ~= state.map then liveIn = state.map; ns.Live.Stop() end
    if not ns.Live.Running() then
        local at = {}
        for _, p in ipairs(dungeon.pages) do
            local b, new = p.box, true
            if b then
                local x, y = (b[1] + b[3]) / 2, (b[2] + b[4]) / 2
                for _, a in ipairs(at) do if (a[1] - x) ^ 2 + (a[2] - y) ^ 2 < 3000 ^ 2 and not p.ground then new = false end end
                if new then
                    local z, low, high
                    for _, g in ipairs(p.ground or {}) do z, low, high = (z or 0) + g / #p.ground, math.min(low or g, g), math.max(high or g, g) end
                    at[#at + 1] = { x, y, z, math.max(b[1] - b[3], b[2] - b[4]) / 2, z and math.max(30, (high - low) / 2) }
                end
            end
        end
        local from, page = Before(roomU, roomV)
        if page and not roomU and now >= heldUntil then state.page = page end
        ns.Live.Start(at, from, GroundAt)
        cameAt = now
    end
    local x, y, z, old = ns.Live.Get()
    if not x then return end
    pcall(Trace, now, x, y, z, old)
    if now >= heldUntil and not old then
        state.page = FloorStep(state.map, dungeon, x, y, z, roomU and state.page) or state.page
    end
    if not old then
        HdRMapModDB = HdRMapModDB or {}
        local last = HdRMapModDB.last or {}
        HdRMapModDB.last = last
        last.map, last.page, last.x, last.y, last.z, last.time = state.map, state.page, x, y, z, time()
        if cameIn and now - cameAt < 15 then
            HdRMapModDB.entries = HdRMapModDB.entries or {}
            HdRMapModDB.entries[tostring(state.map)] = { x, y, z, state.page }
        end
        cameIn = false
    end
    local u, v, faint = Put01(x, y, old)
    if u then
        exact = { x = u, y = v, old = faint }
        state.hasPos, state.x, state.y = true, u, v
    end
end

local function Update()
    local now = GetTime()
    local slow = now >= slowAt
    if slow then
        slowAt = now + SLOW
        local inside = IsInInstance() and true or false
        if inside ~= state.instance then groupSaid, groupBlocked = false, false end
        state.instance = inside
        Announce()
    end
    if state.instance or scan or StaysAwake() then
        outsideSince = nil
    else
        -- Three more seconds, so the window hears that we left and hides.
        outsideSince = outsideSince or now
        if now - outsideSince > 3 then Sleep(); return end
    end
    if state.instance then
        if slow then
            state.hasPos, state.facing = false, nil
            state.map = Plain((select(8, GetInstanceInfo())))
            dungeon = state.map and ns.Dungeons[state.map]
            if dungeon then
                local held = state.page
                local x, y = UpdateRoom(state.map, dungeon)
                if now < heldUntil then
                    state.page = held
                    x = nil
                    for _, spot in ipairs(roomSpots or {}) do if spot[1] == held then x, y = spot[2], spot[3] end end
                end
                if x then state.hasPos, state.x, state.y = true, x, y end
                if takenOver and takenOver ~= state.map then GiveBack() end
                TakeOver(now, here31 and here31.instance == state.map and here31.x and (here31.stale and "old" or "fresh"))
                FindExact(now, x, y)
            else
                GiveBack()
                state.page = 0
            end
        end
        -- Between two slow looks only the exact position moves on.
        if not slow and exact then
            local x, y, _, old = ns.Live.Get()
            local u, v
            if x then u, v, old = Put01(x, y, old) end
            if u then exact.x, exact.y, exact.old, state.x, state.y = u, v, old, u, v end
        end
        if not dungeon and ns.Live then exact = nil; ns.Live.Stop() end
    else
        if ns.Live then ns.Live.Stop() end
        GiveBack()
        exact = nil
        state.hasPos, state.facing, dungeon = false, nil, nil
        roomInstance = nil
        state.map = Plain(C_Map.GetBestMapForUnit("player"))
        local pos = state.map and C_Map.GetPlayerMapPosition(state.map, "player")
        if pos then
            local x, y = pos:GetXY()
            x, y = Plain(x), Plain(y)
            if x and y then state.hasPos, state.x, state.y = true, x, y end
        end
        state.facing = Plain(GetPlayerFacing())
    end
    if slow or not state.instance then UpdateParty(now) end
    if slow then SendRoom(now) end
    if scan and state.instance then ScanStop("stopped, you entered an instance.") end
    if scan then state.liveW = nil; ScanStep(now) else UpdateMap(now, dungeon) end
    -- Where DungeonJournal has a map, the window shows its picture with its dot instead of our plan and room.
    local map, page, hasPos, x, y = state.map, state.page, state.hasPos, state.x, state.y
    if state.instance and here31 and not scan and not RoomInstead(now) then
        state.map, state.page, state.hasPos = here31.id, JOURNAL_PAGE, here31.x ~= nil
        state.x, state.y = here31.x or x, here31.y or y
        state.stale = here31.x and here31.stale
        state.noParty = not here31.own
    end
    Send(state)
    state.map, state.page, state.hasPos, state.x, state.y, state.stale, state.noParty = map, page, hasPos, x, y, nil, nil
end

local elapsed = 0
strip:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if elapsed < INTERVAL then return end
    elapsed = 0
    Update()
end)
strip:SetScript("OnEvent", function(_, event, ...)
    if event == "CHAT_MSG_ADDON" then ReadRoom(...); return end
    slowAt = 0
    if event == "PLAYER_ENTERING_WORLD" then
        local login, reload = ...
        cameIn = not (login or reload)
        if cameIn and ns.Live then ns.Live.Stop() end       -- through a door: start from there
        HookJournal(); WantSmallMap(); Wake() end
    Layout()
end)
strip:RegisterEvent("CHAT_MSG_ADDON")
C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
strip:RegisterEvent("PLAYER_ENTERING_WORLD")
strip:RegisterEvent("DISPLAY_SIZE_CHANGED")
strip:RegisterEvent("UI_SCALE_CHANGED")
Layout()

-- What the menu shows.
function ns.Info()
    local name = state.instance and Plain((GetInstanceInfo())) or nil
    return { on = enabled, world = StaysAwake(), small = smallMode == "shown", names = not (HdRMapModDB and HdRMapModDB.noNames), inside = state.instance, place = type(name) == "string" and name or nil,
        exact = here31 ~= nil and here31.x ~= nil, room = state.hasPos and not here31, own = Own(), ready = Own() or Journal() ~= nil, mini = here31 ~= nil and here31.own and not here31.x,
        plans = HdRMapModDB and HdRMapModDB.plans or false }
end

SLASH_HDRMAPMOD1 = "/hdrmap"
SlashCmdList.HDRMAPMOD = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if (msg == "scan" or msg == "world") and not enabled then
        enabled = true
        Say("was off, now it is on again.")
    end
    if msg == "" or msg == "menu" then ns.ToggleMenu(); return end
    if msg == "quick" then ns.ToggleQuick(); return end
    if msg == "help" then Say("commands:"); ns.PrintCommands(); return end
    if msg == "scan" then ScanStart(); Wake(); return end
    if msg == "world" then
        HdRMapModDB = HdRMapModDB or {}
        HdRMapModDB.world = not HdRMapModDB.world
        Wake()
        Say(HdRMapModDB.world and "awake everywhere, with live zone maps." or "sleeps outside dungeons.")
        return
    end
    if msg == "photo" then
        HdRMapModDB = HdRMapModDB or {}
        HdRMapModDB.photos = {}
        shotTries, shotId, planTries, planKey = {}, nil, {}, nil
        Say("the pictures of the dungeon maps will be taken again, a few seconds after you enter each floor.")
        return
    end
    if msg == "names" then
        HdRMapModDB = HdRMapModDB or {}
        HdRMapModDB.noNames = not HdRMapModDB.noNames or nil
        drawn = nil
        Say((HdRMapModDB.noNames and "boss names are hidden" or "boss names are shown") .. " on the map in the game (M). On monitor 2 press N.")
        return
    end
    if msg == "small" then
        smallMode = smallMode == "hidden" and "shown" or "hidden"
        if Own() then
            Say(smallMode == "hidden" and "the small map is hidden in the game." or "the small map stays on the screen in dungeons. Drag it where you like.")
            return
        end
        Say(smallMode == "hidden" and "DungeonJournal's small map is hidden in the game."
            or "DungeonJournal's small map stays on the screen. Open and close the map (M) once.")
        return
    end
    if msg == "off" then
        scan, state.scan = nil, nil
        Sleep()
        ReleaseSmallMap()
        enabled = false
    elseif msg == "on" then
        enabled = true
        WantSmallMap()
        Wake()
    end
    local seen = 0
    for i = 1, 4 do if not (state.instance and here31 and not here31.own) and (party[i].class or 0) > 0 then seen = seen + 1 end end
    if state.instance and groupBlocked and not here31 then
        Say("your group is not shown: the game blocks messages between addons here right now.")
    end
    if state.instance then
        if Own() then
            Say(here31 and here31.x and ("live position %.1f, %.1f%s."):format(here31.x * 100, here31.y * 100, here31.stale and " (estimated)" or "") or "showing the plan and your room.")
            Say(CanMeasure() and ns.Live.Status() .. "."
                or state.mini and "the HdR Map window finds you by the minimap. Keep it on the screen, uncovered, with Rotate Minimap off."
                or Photos()[state.map .. ":" .. state.page] and "the minimap cannot be used now: show it, and switch Rotate Minimap off."
                or "the HdR Map window finds you by the minimap, once this floor has its picture: stand still out of combat for a few seconds.")
            local d = ns.Dungeons[state.map or 0]
            if d and not here31 and ns.Live.Get() and not OnPlan(state.map, state.page, 0, 0) then
                Say("this map does not know yet where you are on it. Open M, hold Alt and click on the spot where you stand, then do it again from a second place far away. Only once per floor.")
            end
        else
        Say(here31 and ("DungeonJournal's map is on the second monitor, %s."):format(
                here31.x and ("live position %.1f, %.1f"):format(here31.x * 100, here31.y * 100) or "but DungeonJournal shows no position now")
            or Journal() and "DungeonJournal found, but it has not shown a map here yet. Open and close the map (M) once."
            or "DungeonJournal not found: showing the plan and your room.")
        local db = _G.ForeverDungeonJournalDB
        if Journal() and type(db) == "table" and db.livePositionOff == true then
            Say("the live position is switched off in DungeonJournal's settings. Switch it on there.")
        end
        if not (HdRMapModDB and HdRMapModDB.plans) then
            Say("for places where DungeonJournal has no position, type /hdrmap scan once in a city, with the HdR Map window on MAP.")
        end
        end
    end
    Say(("%s, map %s%s, %s, %d group members on this map."):format(
        strip:IsShown() and "on" or enabled and "sleeping until you enter a dungeon" or "off", tostring(state.map), state.instance and "/" .. state.page or "",
        state.instance and "area '" .. (roomText or "") .. "' " .. (state.hasPos and "known" or "unknown")
            or (state.hasPos and ("%.1f, %.1f"):format(state.x * 100, state.y * 100) or "no position"), seen))
end
