-- HdR Map Mod: draws a strip of 59 x 3 px blocks in the top-left corner of the game.
-- The HdR Map Mod window reads that strip from the screen. Nothing else leaves the game.
-- Outdoors it sends the position the game gives to addons. In instances the game gives none, and none is sent.

local BLOCK, BLOCKS = 3, 59
local INTERVAL = 0.1          -- 10 updates per second

local frame = CreateFrame("Frame", "HdRMapModFrame")
frame:SetFrameStrata("TOOLTIP")
frame:SetFrameLevel(9000)
frame:EnableMouse(false)

local blocks = {}
for i = 1, BLOCKS do
    local t = frame:CreateTexture(nil, "OVERLAY")
    if t.SetSnapToPixelGrid then
        t:SetSnapToPixelGrid(false)
        t:SetTexelSnappingBias(0)
    end
    t:SetSize(BLOCK, BLOCK)
    t:SetPoint("TOPLEFT", frame, "TOPLEFT", (i - 1) * BLOCK, 0)
    blocks[i] = t
end

local screenH = 768
local function Layout()
    local _, h = GetPhysicalScreenSize()
    if not h or h <= 0 then return end
    screenH = h
    frame:SetScale(768 / h)   -- 1 unit = 1 real pixel
    frame:SetSize(BLOCKS * BLOCK, BLOCK)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", nil, "TOPLEFT", 0, 0)
end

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

-- Bits, most significant first.
local bits, count = {}, 0
local function Put(value, n)
    for i = n - 1, 0, -1 do
        count = count + 1
        bits[count] = math.floor(value / 2 ^ i) % 2
    end
end

local function Send(s)
    count = 0
    Put(0xA5C, 12); Put(1, 4)
    Put((s.hasPos and 1 or 0) + (s.instance and 2 or 0) + (s.capture and 4 or 0) + (s.facing and 8 or 0), 8)
    Put(s.map or 0, 16)
    Put(Clamp((s.x or 0) * 65535, 65535), 16)
    Put(Clamp((s.y or 0) * 65535, 65535), 16)
    Put(Clamp((s.facing or 0) / (2 * math.pi) * 1024, 65535) % 1024, 10)
    Put(s.shown or 0, 16)
    Put(s.left or 0, 13); Put(s.top or 0, 13); Put(s.width or 0, 13); Put(s.height or 0, 13)
    Put(s.seq % 256, 8)
    while count < 160 do Put(0, 1) end
    local sum = 7
    for w = 0, 9 do
        local v = 0
        for i = 1, 16 do v = v * 2 + bits[w * 16 + i] end
        sum = (sum * 31 + v) % 65536
    end
    Put(sum, 16); Put(0, 1)
    for i = 1, BLOCKS do
        local k = (i - 1) * 3
        blocks[i]:SetColorTexture(bits[k + 1], bits[k + 2], bits[k + 3], 1)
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

-- Your own arrow is hidden for half a second while the zone map is copied, so no old arrow stays in the picture.
local hidden = false
local function HidePlayer(hide)
    if hide == hidden then return end
    hidden = hide
    pcall(function()
        for pin in WorldMapFrame:EnumeratePinsByTemplate("GroupMembersPinTemplate") do
            pin:SetAlpha(hide and 0 or 1)
        end
    end)
end

local state = { seq = 0 }
local openKey, openTime, phase, phaseTime = nil, 0, "idle", 0

local function MapRect(instance)
    local box = WorldMapFrame.ScrollContainer
    if not box then return end
    local l, t, w, h = PixelRect(box)
    if not l or w < 100 or h < 100 then return end
    if not instance and box.Child then
        -- The zone map is copied only when it is not zoomed in.
        local cl, ct, cw, ch = PixelRect(box.Child)
        if not cl or cw > w * 1.02 or ch > h * 1.02 then return end
        l, t, w, h = cl, ct, cw, ch
    end
    return l, t, w, h
end

local function UpdateCapture(now, instance, instanceID)
    state.capture = false
    local open = WorldMapFrame and WorldMapFrame:IsShown()
    local shown = open and (instance and instanceID or Plain(WorldMapFrame:GetMapID())) or nil
    if not shown or shown == 0 then
        HidePlayer(false)
        openKey, phase = nil, "idle"
        return
    end
    local key = (instance and "i" or "m") .. shown
    if key ~= openKey then
        HidePlayer(false)
        openKey, openTime, phase = key, now, "wait"
    end
    if phase == "wait" and now - openTime >= 0.35 then
        if not instance and InCombatLockdown() then return end
        if not MapRect(instance) then return end
        if not instance then HidePlayer(true) end
        phase, phaseTime = "settle", now
    elseif phase == "settle" and now - phaseTime >= 0.15 then
        local l, t, w, h = MapRect(instance)
        if not l then HidePlayer(false); phase = "wait"; return end
        state.left, state.top = Clamp(l, 8191), Clamp(t, 8191)
        state.width, state.height = Clamp(w, 8191), Clamp(h, 8191)
        state.shown = shown
        state.seq = state.seq + 1
        state.capture = true
        phase, phaseTime = "copy", now
    elseif phase == "copy" then
        if now - phaseTime < 0.4 then
            state.capture = true
        else
            HidePlayer(false)
            -- In instances copy again every second, so the last floor you looked at stays.
            if instance then phase, openTime = "wait", now + 0.3 else phase = "done" end
        end
    end
end

local function Update()
    local now = GetTime()
    local inInstance = IsInInstance() and true or false
    local instanceID = inInstance and Plain((select(8, GetInstanceInfo()))) or nil
    state.instance = inInstance
    state.hasPos, state.facing = false, nil
    if inInstance then
        state.map = instanceID
    else
        local map = Plain(C_Map.GetBestMapForUnit("player"))
        state.map = map
        local pos = map and C_Map.GetPlayerMapPosition(map, "player")
        if pos then
            local x, y = pos:GetXY()
            x, y = Plain(x), Plain(y)
            if x and y then state.hasPos, state.x, state.y = true, x, y end
        end
        state.facing = Plain(GetPlayerFacing())
    end
    UpdateCapture(now, inInstance, instanceID)
    Send(state)
end

local elapsed = 0
frame:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if elapsed < INTERVAL then return end
    elapsed = 0
    Update()
end)
frame:SetScript("OnEvent", Layout)
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("DISPLAY_SIZE_CHANGED")
frame:RegisterEvent("UI_SCALE_CHANGED")
Layout()

SLASH_HDRMAPMOD1 = "/hdrmap"
SlashCmdList.HDRMAPMOD = function(msg)
    if msg == "off" then
        HidePlayer(false); frame:Hide()
    elseif msg == "on" then
        frame:Show()
    end
    print(("|cfff6a24eHdR Map Mod|r: %s, map %s, %s. Commands: /hdrmap on, /hdrmap off"):format(
        frame:IsShown() and "on" or "off", tostring(state.map),
        state.instance and "in instance" or (state.hasPos and ("%.1f, %.1f"):format(state.x * 100, state.y * 100) or "no position")))
end
