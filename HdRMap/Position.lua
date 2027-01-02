-- HdR Map: the live position inside dungeons, worked out by this addon itself.
--
-- In instances the game answers nothing to "where is the player", but its own tracking arrow still points at a tracked
-- flight master or landmark, however far away. Where the arrow stands on the screen tells in which direction that flight master is.
-- This file tracks the flight masters of Markers.lua one after another (the arrow itself is kept invisible), and a Kalman
-- filter turns the directions into the place of the player and the camera. Only documented addon functions are used: no
-- memory reading, no key presses. What the player was tracking is put back when this stops.

local _, ns = ...
local Live = {}
ns.Live = Live

local sin, cos, atan2, sqrt, abs, pi = math.sin, math.cos, math.atan2, math.sqrt, math.abs, math.pi
local HEAD = 2              -- the camera looks at a point this far above the feet, in yards
local NOISE = 0.25          -- how exactly an arrow is read, in pixels
local FRESH = 0.6           -- readings older than this are not used for a first fix, in seconds
local STALE = 1.2           -- without a good reading for this long the position counts as old
local EDGE = 0.02           -- part of the screen at its borders that is not trusted

local function Plain(v)
    if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
    return v
end

local function Ask(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b = pcall(fn, ...)
    if ok then return Plain(a), Plain(b) end
end

-- Screen --------------------------------------------------------------------------------------------------------------

local lens = {}             -- w, h: pixels of the game; f: focal length in pixels
local function ReadLens()
    local w, h = Ask(GetPhysicalScreenSize)
    if not (w and h) or w <= 0 or h <= 0 then return false end
    local fov = C_CVar and tonumber((Ask(C_CVar.GetCVar, "cameraFov"))) or 90
    lens.w, lens.h = w, h
    lens.f = h / 2 / math.tan(math.rad(fov) * 0.3)   -- 90 in the settings is 54 degrees from top to bottom
    return true
end

local function Zoom() return tonumber((Ask(GetCameraZoom))) or 0 end

-- A pose is { x, y, z, yaw, pitch, vx, vy, turn, tilt }: feet of the player, camera angles, and how fast they change.
-- Where a marker is on the screen for a pose, and how that changes with the first five numbers. ahead <= 0: behind us.
local gu, gv = {}, {}
local function Project(p, m, zoom, slopes)
    local cy, sy, cp, sp = cos(p[4]), sin(p[4]), cos(p[5]), sin(p[5])
    local qx, qy, qz = m.x - p[1], m.y - p[2], m.z - p[3] - HEAD
    local flat = qx * cy + qy * sy
    local right = qx * sy - qy * cy
    local up = qz * cp - flat * sp
    local depth = flat * cp + qz * sp
    local ahead = depth + zoom
    if slopes and ahead ~= 0 then
        local k = lens.f / ahead
        local a, b = right / ahead, up / ahead
        gu[1], gv[1] = k * (-sy + a * cy * cp), k * (cy * sp + b * cy * cp)
        gu[2], gv[2] = k * (cy + a * sy * cp), k * (sy * sp + b * sy * cp)
        gu[3], gv[3] = k * a * sp, k * (-cp + b * sp)
        gu[4], gv[4] = k * (flat + a * cp * right), k * (sp * right + b * cp * right)
        gu[5], gv[5] = -k * a * up, k * (-depth - b * up)
    end
    return lens.w / 2 + lens.f * right / ahead, lens.h / 2 + lens.f * up / ahead, ahead, right
end

-- Markers behind the camera: the game slides the arrow along the bottom of the screen, by the angle to the marker. How
-- many pixels one radian is depends on the screen, so it is measured while the position is known and then remembered.
local slide                 -- pixels per radian, once known
local slideTries = {}
local function Behind(right, ahead)
    local angle = atan2(right, ahead)
    return angle >= 0 and pi - angle or -pi - angle
end

local function SlideKey() return ("%dx%d:%d"):format(lens.w, lens.h, lens.f) end
local function LoadSlide()
    local s = HdRMapModDB and HdRMapModDB.slide
    slide = type(s) == "table" and s.key == SlideKey() and tonumber(s.k) or nil
end

local function LearnSlide(u, angle)
    if abs(angle) < 0.3 or abs(u - lens.w / 2) < 60 then return end
    slideTries[#slideTries + 1] = (u - lens.w / 2) / angle
    if #slideTries < 9 then return end
    table.sort(slideTries)
    local middle = slideTries[5]
    if middle > 0 and slideTries[8] - slideTries[2] < 0.01 * middle then
        slide = middle
        HdRMapModDB = HdRMapModDB or {}
        HdRMapModDB.slide = { key = SlideKey(), k = middle }
    end
    slideTries = {}
end

-- Markers in front of us but outside of the screen: the game keeps their arrow at the border. Two ways to do that are likely:
-- 1: each direction by itself (at the top, left and right still count), 2: along the line from the middle of the screen. Which
-- one it is gets measured while the position is known, and then these arrows help as well: the camera often looks down.
local law
local lawTries = {}
local function LoadLaw()
    local s = HdRMapModDB and HdRMapModDB.border
    law = type(s) == "table" and s.key == SlideKey() and tonumber(s.law) or nil
    lawTries = {}
end

-- a * u + b * v = c for the place (u, v) on an endless screen, when the arrow is at x, y of the border.
local function BorderLine(which, x, y)
    local w, h = lens.w, lens.h
    if which == 2 then
        local dx, dy = x - w / 2, y - h / 2
        local d = sqrt(dx * dx + dy * dy)
        return dy / d, -dx / d, (dy * w / 2 - dx * h / 2) / d
    end
    local low = h * 0.03
    local atSide, atEnd = x < w * 0.03 or x > w * 0.97, y < low or y > h - low
    if atSide == atEnd then return end
    if atEnd then return 1, 0, x end
    return 0, 1, y
end

local function LearnLaw(x, y, u, v)
    local miss = {}
    for i = 1, 2 do
        local a, b, c = BorderLine(i, x, y)
        if not a then return end
        miss[i] = abs(a * u + b * v - c)
    end
    if abs(miss[1] - miss[2]) < 20 then return end     -- says nothing about which one it is
    lawTries[#lawTries + 1] = miss[1] < 6 and 1 or miss[2] < 6 and 2 or 0
    HdRMapModDB = HdRMapModDB or {}
    local all = HdRMapModDB.borders or {}               -- a few examples, to look at if it is neither
    HdRMapModDB.borders = all
    if #all < 80 then all[#all + 1] = ("%dx%d %.1f %.1f %.1f %.1f"):format(lens.w, lens.h, x, y, u, v) end
    if #lawTries < 15 then return end
    local n = { [0] = 0, 0, 0 }
    for _, k in ipairs(lawTries) do n[k] = n[k] + 1 end
    for i = 1, 2 do if n[i] >= 13 then law = i; HdRMapModDB.border = { key = SlideKey(), law = i } end end
    lawTries = {}
end

-- Small linear algebra ------------------------------------------------------------------------------------------------

-- Solves A x = b for a symmetric positive A of size n (Cholesky). A and b are overwritten; nil when it cannot be done.
local function SolveSymmetric(A, b, n)
    for j = 1, n do
        local d = A[j][j]
        for k = 1, j - 1 do d = d - A[j][k] ^ 2 end
        if not (d > 1e-14) then return end
        d = sqrt(d)
        A[j][j] = d
        for i = j + 1, n do
            local s = A[i][j]
            for k = 1, j - 1 do s = s - A[i][k] * A[j][k] end
            A[i][j] = s / d
        end
    end
    for i = 1, n do
        local s = b[i]
        for k = 1, i - 1 do s = s - A[i][k] * b[k] end
        b[i] = s / A[i][i]
    end
    for i = n, 1, -1 do
        local s = b[i]
        for k = i + 1, n do s = s - A[k][i] * b[k] end
        b[i] = s / A[i][i]
    end
    return b
end

-- First fix -----------------------------------------------------------------------------------------------------------

-- Which pose explains a set of readings best. Readings are taken one per frame, so n = 9 also fits the movement.
local at = {}
local function PoseAt(p, n, dt)
    for i = 1, 5 do at[i] = p[i] end
    if n > 5 then
        at[1], at[2] = p[1] + p[6] * dt, p[2] + p[7] * dt
        at[4], at[5] = p[4] + p[8] * dt, p[5] + p[9] * dt
    end
    return at
end

local BACK = 0.25           -- how much an arrow at the bottom of the screen counts: its place is known less exactly
local function Misfit(p, n, list, now)
    local sum = 0
    for _, r in ipairs(list) do
        local u, v, ahead, right = Project(PoseAt(p, n, r.time - now), r.m, r.zoom)
        if r.a then sum = sum + (ahead > 1 and math.min(4e6, BACK * (r.a * u + r.b * v - r.c) ^ 2) or 4e6)
        elseif r.back then sum = sum + (ahead < 0 and BACK * (lens.w / 2 + slide * Behind(right, ahead) - r.u) ^ 2 or 4e6)
        elseif ahead < 1 then sum = sum + 4e6
        else sum = sum + math.min(4e6, (u - r.u) ^ 2 + (v - r.v) ^ 2) end
    end
    return sum
end

-- hold: how strongly each number of the pose stays near the middle (x, y, z), or near where it starts.
local FREE = { 0, 0, 0, 0, 0, 1e-3, 1e-3, 1e-2, 1e-2 }
local STILL = { 0, 0, 0, 0, 0, 100, 100, 1e-2, 1e-2 }          -- the player stands, the camera may turn
local function Fit(start, n, list, now, rounds, hold, middle)
    local p, from, damp = {}, {}, 1e-3
    hold = hold or FREE
    for i = 1, 9 do p[i] = i <= n and start[i] or 0; from[i] = i <= 5 and p[i] or 0 end
    local function Cost(q)
        local c = Misfit(q, n, list, now)
        for i = 1, n do c = c + hold[i] * (q[i] - from[i]) ^ 2 end
        return c
    end
    for i = 1, middle and 3 or 0 do from[i] = middle[i] end
    local cost = Cost(p)
    local row = {}
    local A, b
    for _ = 1, rounds do
        A, b = {}, {}
        for i = 1, n do
            A[i], b[i] = {}, hold[i] * (from[i] - p[i])
            for j = 1, n do A[i][j] = i == j and hold[i] or 0 end
        end
        local function Add(slope, miss, dt)
            for i = 1, 5 do row[i] = slope[i] end
            if n > 5 then row[6], row[7], row[8], row[9] = slope[1] * dt, slope[2] * dt, slope[4] * dt, slope[5] * dt end
            for i = 1, n do
                b[i] = b[i] + row[i] * miss
                for j = 1, i do A[i][j] = A[i][j] + row[i] * row[j] end
            end
        end
        for _, r in ipairs(list) do
            local dt = r.time - now
            local u, v, ahead, right = Project(PoseAt(p, n, dt), r.m, r.zoom, true)
            if r.a then
                if ahead > 1 then
                    local w = sqrt(BACK)
                    for i = 1, 5 do gu[i] = (r.a * gu[i] + r.b * gv[i]) * w end
                    Add(gu, (r.c - r.a * u - r.b * v) * w, dt)
                end
            elseif r.back then
                if ahead < 0 then
                    -- u = middle + slide * angle; the slope of the angle follows from the slope of right / ahead.
                    local w = sqrt(BACK)
                    local k = -slide / (1 + (right / ahead) ^ 2) / lens.f * w
                    for i = 1, 5 do gu[i] = gu[i] * k end
                    Add(gu, (r.u - lens.w / 2 - slide * Behind(right, ahead)) * w, dt)
                end
            elseif ahead >= 1 then
                Add(gu, r.u - u, dt)
                Add(gv, r.v - v, dt)
            end
        end
        local better = false
        for _ = 1, 6 do
            local M, d = {}, {}
            for i = 1, n do
                M[i], d[i] = {}, b[i]
                for j = 1, i do M[i][j] = A[i][j] end
                M[i][i] = M[i][i] * (1 + damp) + 1e-12
            end
            d = SolveSymmetric(M, d, n)
            if d then
                local q = {}
                for i = 1, 9 do q[i] = p[i] + (d[i] or 0) end
                local c = Cost(q)
                if c < cost then
                    better = cost - c > 1e-6 * (1 + cost)
                    p, cost, damp = q, c, math.max(damp / 5, 1e-9)
                    break
                end
            end
            damp = damp * 8
        end
        if not better then break end
    end
    return p, cost, A
end
Live.Fit, Live.Project, Live.lens = Fit, Project, lens   -- for the tests

-- Filter --------------------------------------------------------------------------------------------------------------

local pose, P               -- what we believe, and how sure we are (9 x 9 covariance)
local N = 9
local RATE = { [1] = 6, [2] = 7, [4] = 8, [5] = 9 }   -- where the speed of each number of the pose is

-- A: how sharply the readings of the fit hold each number (its normal matrix); turned around it is how unsure we still are.
local function Unsure(A)
    local all = {}
    for i = 1, N do
        local M, e = {}, {}
        for k = 1, N do
            M[k], e[k] = {}, k == i and 1 or 0
            for j = 1, k do M[k][j] = A[k][j] end
        end
        all[i] = SolveSymmetric(M, e, N)
        if not all[i] then return end
        for j = 1, N do all[i][j] = all[i][j] * NOISE ^ 2 * 3 end
    end
    return all
end

local function StartFilter(p, unsure)
    pose, P = {}, {}
    for i = 1, N do pose[i] = p[i] or 0 end
    local spread = { 100, 100, 100, 1e-2, 1e-2, 50, 50, 4, 4 }
    local little = { 4, 4, 4, 1e-4, 1e-4, 50, 50, 4, 4 }
    for i = 1, N do
        P[i] = {}
        for j = 1, N do P[i][j] = unsure and unsure[i][j] or 0 end
        P[i][i] = unsure and P[i][i] + little[i] or spread[i]
    end
end

-- A reading of any numbers of the pose: slope[i] for i = from .. to. Above limit it is not used. Returns how surprising it
-- was (1 = as expected).
local function Learn(slope, from, to, miss, noise, limit)
    local PH, s = {}, noise
    for a = 1, N do
        local v = 0
        for i = from, to do v = v + P[a][i] * slope[i] end
        PH[a] = v
    end
    for i = from, to do s = s + slope[i] * PH[i] end
    local surprise = miss * miss / s
    if surprise > limit then return surprise end
    for a = 1, N do
        local gain = PH[a] / s
        pose[a] = pose[a] + gain * miss
        for b = 1, N do P[a][b] = P[a][b] - gain * PH[b] end
    end
    return surprise
end

-- Time passes: move along, and become less sure. speed: what the game says about our pace, nil when it does not.
local wasSpeed
local line = {}
local function Predict(dt, speed)
    if dt <= 0 then return end
    if speed and wasSpeed and (speed > 0) ~= (wasSpeed > 0) then
        -- We just started or stopped: the old speed says nothing any more.
        for i = 6, 7 do
            for j = 1, N do P[i][j], P[j][i] = 0, 0 end
            pose[i], P[i][i] = 0, speed * speed / 2 + 0.01
        end
    end
    wasSpeed = speed
    for i, r in pairs(RATE) do pose[i] = pose[i] + pose[r] * dt end
    local bend = 0
    if speed ~= 0 then
        -- Who turns while walking mostly walks in a curve (and when only the camera turns, the noise allows for it).
        local a, vx, vy = pose[8] * dt, pose[6], pose[7]
        pose[6], pose[7] = vx * cos(a) - vy * sin(a), vx * sin(a) + vy * cos(a)
        bend = (vx * vx + vy * vy) * pose[8] ^ 2 * 0.1
    end
    -- P = F P F' with F = 1 + dt on the speeds
    for i, r in pairs(RATE) do for j = 1, N do P[i][j] = P[i][j] + dt * P[r][j] end end
    for i, r in pairs(RATE) do for j = 1, N do P[j][i] = P[j][i] + dt * P[j][r] end end
    -- Frames are not perfectly even: what moves fast is a little less certain.
    for i, r in pairs(RATE) do P[i][i] = P[i][i] + (0.04 * pose[r] * dt) ^ 2 end
    local still = speed == 0
    local walk = still and 0 or 30 + bend
    P[1][1], P[2][2], P[3][3] = P[1][1] + 0.05 * dt, P[2][2] + 0.05 * dt, P[3][3] + (still and 0.5 or 25) * dt
    P[4][4], P[5][5] = P[4][4] + 1e-6 * dt, P[5][5] + 1e-6 * dt
    P[6][6], P[7][7] = P[6][6] + walk * dt, P[7][7] + walk * dt
    P[8][8], P[9][9] = P[8][8] + 0.3 * dt, P[9][9] + 0.3 * dt
    if still then
        line[6], line[7] = 1, 0
        Learn(line, 6, 7, -pose[6], 0.01, 1e9)
        line[6], line[7] = 0, 1
        Learn(line, 6, 7, -pose[7], 0.01, 1e9)
    elseif speed then
        local v = sqrt(pose[6] ^ 2 + pose[7] ^ 2)
        if v > speed * 0.4 then
            line[6], line[7] = pose[6] / v, pose[7] / v
            Learn(line, 6, 7, speed - v, 0.25, 1e9)
        end
    end
end

-- The mouse turned the camera faster than we thought: be much less sure about the angles.
local function Loosen()
    P[4][4], P[5][5] = P[4][4] + 0.01, P[5][5] + 0.01
    P[8][8], P[9][9] = P[8][8] + 25, P[9][9] + 25
end

local LIMIT = 25
local function Use(r)
    local u, v, ahead, right = Project(pose, r.m, r.zoom, true)
    if r.a then
        if ahead < 1 then return false end
        for i = 1, 5 do gu[i] = r.a * gu[i] + r.b * gv[i] end
        return Learn(gu, 1, 5, r.c - r.a * u - r.b * v, 1 + (0.003 * (abs(u - lens.w / 2) + abs(v - lens.h / 2))) ^ 2, LIMIT) <= LIMIT
    end
    if r.back then
        if ahead >= 0 then return false end
        local k = -slide / (1 + (right / ahead) ^ 2) / lens.f
        for i = 1, 5 do gu[i] = gu[i] * k end
        return Learn(gu, 1, 5, r.u - lens.w / 2 - slide * Behind(right, ahead), 1 + (0.004 * (r.u - lens.w / 2)) ^ 2, LIMIT) <= LIMIT
    end
    if ahead < 1 then return false end
    local du, dv = r.u - u, r.v - v
    if abs(du) > lens.h / 3 or abs(dv) > lens.h / 3 then return false end
    -- Is it far outside of what we expect? Then the camera jumped, not the player.
    local function Expected(slope)
        local s = 0
        for i = 1, 5 do for j = 1, 5 do s = s + slope[i] * slope[j] * P[i][j] end end
        return s + NOISE ^ 2
    end
    local surprised = du * du > 9 * Expected(gu) or dv * dv > 9 * Expected(gv)
    if surprised then Loosen() end
    local a = Learn(gu, 1, 5, du, NOISE ^ 2, LIMIT)
    -- The first number already moved the pose: look again for the second.
    u, v, ahead = Project(pose, r.m, r.zoom, true)
    if ahead < 1 then return false end
    local b = Learn(gv, 1, 5, r.v - v, NOISE ^ 2, LIMIT)
    return a <= LIMIT and b <= LIMIT, surprised
end

-- Where the feet go ---------------------------------------------------------------------------------------------------------

-- The keys for walking, as the player set them, only to read whether they are down.
local WAYS = { f = "MOVEFORWARD", b = "MOVEBACKWARD", l = "STRAFELEFT", r = "STRAFERIGHT", tl = "TURNLEFT", tr = "TURNRIGHT" }
local function Down(way)
    if type(GetBindingKey) ~= "function" or type(IsKeyDown) ~= "function" then return false end
    local ok, one, two = pcall(GetBindingKey, WAYS[way])
    if not ok then return false end
    for _, key in pairs({ one, two }) do if Ask(IsKeyDown, key:match("[^%-]+$") or key) then return true end end
    return false
end
local function Mouse(button) return type(IsMouseButtonDown) == "function" and Ask(IsMouseButtonDown, button) or false end

-- In which direction we walk, as an angle in the world, and how far that may be off. camera: where the camera looks.
local body
local function Way(camera, dt)
    local left, right = Mouse("LeftButton"), Mouse("RightButton")
    local tl, tr = Down("tl"), Down("tr")
    if left and not right and body then
        -- The left button turns only the camera.
        body = body + ((tl and 1 or 0) - (tr and 1 or 0)) * pi * dt
    elseif camera then body = camera end
    if not body then return end
    local ahead = ((Down("f") or left and right) and 1 or 0) - (Down("b") and 1 or 0)
    local aside = ((Down("l") or right and tl) and 1 or 0) - ((Down("r") or right and tr) and 1 or 0)
    if ahead == 0 and aside == 0 then return body, 0.5 end      -- running by itself, following somebody, or no keys known
    return body + atan2(aside, ahead), 0.2
end

-- The filter learns from it that we do not drift sideways.
local function Steer(dt, speed, way, loose)
    if dt <= 0 or not way or not speed or speed <= 0 then return end
    local c, s = cos(way), sin(way)
    local noise = (loose * speed) ^ 2 * 0.5 / dt
    line[6], line[7] = -s, c
    Learn(line, 6, 7, pose[6] * s - pose[7] * c, noise, 1e9)
    line[6], line[7] = c, s
    Learn(line, 6, 7, speed - pose[6] * c - pose[7] * s, noise, 1e9)
end

-- Tracking ------------------------------------------------------------------------------------------------------------

local PIN = { taxi = Enum and Enum.SuperTrackingMapPinType and Enum.SuperTrackingMapPinType.TaxiNode or 2,
    poi = Enum and Enum.SuperTrackingMapPinType and Enum.SuperTrackingMapPinType.AreaPOI or 0 }
local running = false
local current               -- the marker tracked now
local setFrames = 0         -- frames since it was tracked
local settle = 1            -- frames the game needs until its arrow stands right
local before                -- what the player was tracking
local foreign, blocked = 0, nil   -- another addon does the same thing: then we leave it alone

local function Arrow() return _G.SuperTrackedFrame end
local function HideArrow()
    local a = Arrow()
    if a and a.SetAlpha and (Ask(a.GetAlpha, a) or 1) > 0 then a:SetAlpha(0) end
end

local function Remember()
    if before then return end
    before = {}
    local T = C_SuperTrack
    local kind, id = Ask(T.GetSuperTrackedMapPin)
    -- After a crash or a /reload our own last marker can still be tracked: that is not the player's.
    local ours = HdRMapModDB and HdRMapModDB.tracking
    if kind and id and not (ours and kind == PIN.taxi) then before.kind, before.id = kind, id end
    local quest = Ask(T.GetSuperTrackedQuestID)
    if quest and quest ~= 0 then before.quest = quest end
    if Ask(T.IsSuperTrackingUserWaypoint) then before.waypoint = true end
    HdRMapModDB = HdRMapModDB or {}
    HdRMapModDB.tracking = true
end

local function PutBack()
    if not before then return end
    local T, b = C_SuperTrack, before
    before, current = nil, nil
    if T.ClearSuperTrackedMapPin then Ask(T.ClearSuperTrackedMapPin) end
    if b.quest then Ask(T.SetSuperTrackedQuestID, b.quest)
    elseif b.waypoint then Ask(T.SetSuperTrackedUserWaypoint, true)
    elseif b.kind then Ask(T.SetSuperTrackedMapPin, b.kind, b.id) end
    local a = Arrow()
    if a and a.SetAlpha then a:SetAlpha(1) end
    if HdRMapModDB then HdRMapModDB.tracking = nil end
end

local function Track(m)
    current, setFrames = m, 0
    Ask(C_SuperTrack.SetSuperTrackedMapPin, m.poi and PIN.poi or PIN.taxi, m.id)
end

-- Is our marker still the tracked one? The player may have clicked a quest: remember it for later and go on. Something
-- that changes flight masters all the time is another addon with its own live position.
local function StillOurs()
    local kind, id = Ask(C_SuperTrack.GetSuperTrackedMapPin)
    if not current or (id == current.id and kind == (current.poi and PIN.poi or PIN.taxi)) then
        foreign = math.max(0, foreign - 0.05)
        return true
    end
    if kind == PIN.taxi or kind == PIN.poi then
        foreign = foreign + 1
        if foreign > 60 then blocked = true end
    else
        local quest = Ask(C_SuperTrack.GetSuperTrackedQuestID)
        if quest and quest ~= 0 then before = { quest = quest }
        elseif Ask(C_SuperTrack.IsSuperTrackingUserWaypoint) then before = { waypoint = true } end
    end
    return false
end

-- Where the arrow stands, in pixels from the bottom left of the game. back: it slides along the bottom.
local function ReadArrow()
    local N_ = C_Navigation
    if not Ask(N_.HasValidScreenPosition) then return end
    local frame = select(2, pcall(N_.GetFrame))
    if type(frame) ~= "table" and type(frame) ~= "userdata" then return end
    local okC, clamped = pcall(N_.WasClampedToScreen)
    if not okC or (issecretvalue and issecretvalue(clamped)) then return end
    local x, y = Ask(frame.GetCenter, frame)
    if not (x and y) then return end
    local k = (Ask(frame.GetEffectiveScale, frame) or 1) * lens.h / 768
    x, y = x * k, y * k
    local w, h = lens.w, lens.h
    if clamped then
        return x, y, "edge", y < h * 0.03 and x > w * 0.04 and x < w * 0.96
    end
    if x < w * EDGE or x > w * (1 - EDGE) or y < h * EDGE or y > h * (1 - EDGE) then return x, y, "edge" end
    return x, y, "seen"
end

-- Choosing the next marker --------------------------------------------------------------------------------------------

local marks                 -- our own list: { id, x, y, z, poi, used, seen, bad }
local function Marks()
    if marks then return marks end
    marks = {}
    for i, m in ipairs(ns.Markers or {}) do
        marks[i] = { id = m[1], x = m[2], y = m[3], z = m[4], poi = m[5], used = -1e9, seen = -1e9, hit = -1e9, bad = 0 }
    end
    return marks
end

local homes = { { 0, 0, 100 } }  -- where to start looking: the middle of this dungeon, and of any part far from it
-- Where we think we are: { x, y, z, time = when it was last measured, wide, high = how far off it may be by now, camera = where the
-- camera looks, away = it turned out to be wrong }. Between two measurements it moves along with our steps.
local result
local turn = 0
local lastHit, lastBehind  -- the marker that was read last, and whether it is behind us
local function Next(now)
    turn = turn + 1
    local zoom = Zoom()
    local seen, seenAt, other, otherAt, back, backAt, count = nil, -1, nil, -1, nil, -1, 0
    for _, m in ipairs(Marks()) do
        if m.bad < 5 and m ~= current then
            local visible, behind, beside
            local wait = now - m.used        -- the one that waited longest is next
            if (m.blank or 0) >= 2 then wait = wait * 0.02 end   -- the game never shows an arrow for this one
            if pose then
                local u, v, ahead, right = Project(pose, m, zoom)
                visible = ahead > 30 and u > lens.w * 0.04 and u < lens.w * 0.96 and v > lens.h * 0.05 and v < lens.h * 0.95
                beside = law and not visible and ahead > 30
                behind = ahead < 0 and abs(Behind(right, ahead)) < 1.1
                wait = math.min(wait, 5) * (1 + 3000 / (abs(ahead) + 300))   -- near ones say more about the place
            else
                visible = now - m.hit < 1.5
                if lastHit and not visible then
                    -- Look first next to one that was in front of us, or opposite to one that was behind.
                    local at = result or homes[1]
                    local ax, ay, bx, by = m.x - (at.x or at[1]), m.y - (at.y or at[2]), lastHit.x - (at.x or at[1]), lastHit.y - (at.y or at[2])
                    if lastBehind then bx, by = -bx, -by end
                    if now - m.used > 1 and ax * bx + ay * by > 0.85 * sqrt((ax * ax + ay * ay) * (bx * bx + by * by)) then wait = math.min(wait, 1e3) * 1e7 end
                end
            end
            if visible then
                count = count + 1
                if wait > seenAt then seen, seenAt = m, wait end
            elseif (behind or beside) and wait > backAt then back, backAt = m, wait
            elseif wait > otherAt then other, otherAt = m, wait end
        end
    end
    local pick = seen or other
    if pose then
        -- Few of them in front of us (the camera looks down steeply): those behind help, once slide is known.
        if back and (slide or law) and (count < 4 and turn % 2 == 0 or not seen) then pick = back
        elseif back and not slide and count >= 5 and turn % 12 == 0 then pick = back
        elseif other and count < 3 and turn % 3 == 0 then pick = other end
    elseif other and (count < 8 and turn % 3 ~= 0 or turn % 4 == 0) then pick = other end
    return pick or current
end

-- One frame -----------------------------------------------------------------------------------------------------------

local readings = {}         -- the last ones, for a first fix
local goodAt, misses, lastX, lastY, lastStep = -1e9, 0, nil, nil, nil
local try, best, bestCost, tries = 0, nil, nil, 0
local doubt = 0             -- how often the arrows surprise the filter lately, 0..1
local calm, rest = 0, nil   -- standing still: nothing is switched until the arrow moves

local function Lose()
    pose, P, misses, calm, rest, doubt = nil, nil, 0, 0, nil, 0
    try, best, bestCost, readings = 0, nil, nil, {}
end

local function Standing()
    local speed = Ask(GetUnitSpeed, "player")
    if type(speed) ~= "number" then return nil, nil end
    return speed == 0, speed
end

-- The newest reading of every marker, how many numbers that makes, and how many of them are in front of us. Those behind
-- alone do not say how the camera is tilted, and then the place is wrong too.
local function Recent(now, age)
    local list, numbers, known, seen = {}, 0, {}, 0
    for i = #readings, 1, -1 do
        local r = readings[i]
        if now - r.time > FRESH then table.remove(readings, i)
        elseif now - r.time <= (age or FRESH) and not known[r.m] then
            known[r.m] = true
            list[#list + 1] = r
            numbers = numbers + ((r.back or r.a) and 1 or 2)
            if not (r.back or r.a) then seen = seen + 1 end
        end
    end
    return list, numbers, seen
end

-- Looks for a fix, a few starting directions per frame so that the game does not stutter. Around where we were a moment ago, or
-- around the middle of the dungeon: the closer that is known, the fewer arrows are enough.
local ground                -- ground(x, y): how high the floor is there, and how far off that may be; nil when it is not known
local function Ground(x, y)
    if ground then return ground(x, y) end
end

local settledAt, settled = 0, false    -- when settle was last changed, and whether it gave a position already
local function OtherSettle(now)
    settledAt, settle, readings = now, settle == 1 and 2 or 1, {}
    for _, m in ipairs(Marks()) do m.bad = 0 end
end

local function Search(now, standing)
    if not settled and now - settledAt > 5 then OtherSettle(now); return end
    local near = result and not result.away
    local list, numbers, seen = Recent(now)
    if numbers < (near and 3 or 7) or not near and seen < (homes[1][5] and 2 or 3) and numbers < 12 then return end
    local wide = near and math.max(1, result.wide) or 700
    local high = near and math.max(1, result.high) or 1000
    local floor, off
    if near then floor, off = Ground(result.x, result.y) end
    if floor and off < high then high = off else floor = nil end
    local move = standing and 100 or 1e-3
    for _ = 1, 3 do
        local k = try % 16
        local home = homes[math.floor(try / 16) % #homes + 1]
        if near then home = { result.x, result.y, floor or result.z } end
        try = try + 1
        if not near then wide, high = home[4] or 700, home[5] or 1000 end
        local hold = { (NOISE / wide) ^ 2, (NOISE / wide) ^ 2, (NOISE / high) ^ 2, 0, 0.05, move, move, 1e-2, 1e-2 }
        local start = { home[1], home[2], home[3], (k % 8) * pi / 4, k < 8 and -0.25 or 0.05, 0, 0, 0, 0 }
        if near and result.camera then start[4] = result.camera + (k + 1 - k % 2) / 2 * (k % 2 * 2 - 1) * pi / 8 end
        local p, cost, A = Fit(start, 5, list, now, 12, hold)
        if cost < 1e6 then p, cost, A = Fit(p, 9, list, now, 8, hold, home) end
        if cost < 100 * numbers then p, cost, A = Fit(p, 9, list, now, 60, hold, home) end   -- to the very bottom
        if not bestCost or cost < bestCost then best, bestCost = p, cost end
        local off = sqrt((p[1] - home[1]) ^ 2 + (p[2] - home[2]) ^ 2)
        -- Arrows at the bottom alone can also fit a camera that looks up: only a perfect fit counts then.
        if sqrt(cost / numbers) < (seen < 2 and 0.2 or 0.8) and p[5] > -1.4 and p[5] < (seen < 2 and 0.1 or 1) and off < 3 * wide and abs(p[3] - home[3]) < 4 * high then
            local unsure = Unsure(A)
            if near and unsure and unsure[4][4] < 0.03 then result.camera = p[4] end
            if unsure and unsure[1][1] + unsure[2][2] < math.max(2500, near and 4 * wide * wide or 0) then
                StartFilter(p, unsure)
                misses, tries, doubt, settled = 0, 0, 0, true
                return
            end
        end
        if try % (16 * (near and 1 or #homes)) == 0 then
            -- One marker may not be where we think: the one that fits worst is used less and less.
            local worst, far
            for _, r in ipairs(list) do
                local m = Misfit(best, 9, { r }, now)
                if not far or m > far then worst, far = r.m, m end
            end
            if bestCost < 1e6 and seen > 6 then worst.bad = worst.bad + 2 end
            tries, best, bestCost = tries + 1, nil, nil
            if near and seen >= 4 and tries >= 1 then result.away = true; tries = 0 end   -- not here any more: look everywhere
            -- Never a fix: maybe this client needs one frame more to place its arrow.
            if tries % 6 == 0 then OtherSettle(now); return end
        end
    end
end

-- The filter trusts itself. When the arrows keep surprising it (an elevator, a teleport), the last readings alone say
-- where we are: if that is somewhere else, it starts again from there.
local checkedAt = 0
local function Check(now, standing)
    if now - checkedAt < (doubt < 0.25 and 2 or 0.3) then return end
    checkedAt = now
    local list, numbers, seen = Recent(now)
    local n = numbers >= 15 and 9 or 5
    if numbers < (seen < 4 and 12 or 10) or seen < 2 or n == 5 and not standing then
        if doubt > 0.6 then Lose() end
        return
    end
    local p, cost = Fit(pose, n, list, now, 30, standing and STILL or FREE)
    if sqrt(cost / numbers) < 0.8 then
        if (p[1] - pose[1]) ^ 2 + (p[2] - pose[2]) ^ 2 > math.max(4, 9 * (P[1][1] + P[2][2])) then StartFilter(p); doubt = 0 end
    elseif doubt > 0.6 then Lose() end
end

local function Paused()
    -- Changing what is tracked closes the quest the player is reading on the map.
    local q = _G.QuestMapFrame
    local d = q and q.DetailsFrame
    return d and d.IsVisible and d:IsVisible() or false
end

local function Step(now)
    if blocked or not ReadLens() or Paused() then lastStep = nil; return end
    HideArrow()
    if not current then Track(Next(now)); return end
    if not StillOurs() then if not blocked then Track(current) end return end
    setFrames = setFrames + 1
    if setFrames < settle then return end

    local standing, speed = Standing()
    local x, y, where, slid = ReadArrow()
    if rest then
        if x and where == "seen" and standing ~= false and abs(x - rest.x) < 0.6 and abs(y - rest.y) < 0.6 then
            goodAt, lastStep = now, now
            result.time = now
            return
        end
        rest, calm = nil, 0
    end
    local dt = math.min(now - (lastStep or now), 0.25)
    lastStep = now
    local pace = speed or (Ask(IsPlayerMoving) and 7 or 0)
    local way, loose = Way(pose and pose[4] or result and result.camera, dt)
    if pose then Predict(dt, speed); Steer(dt, pace, way, loose or 1) end
    if result and now - result.time > 0.3 and pace > 0 then
        -- Not measured right now: go along with the steps.
        local d = pace * dt
        if way then result.x, result.y = result.x + d * cos(way), result.y + d * sin(way) end
        result.wide, result.high = result.wide + d * (way and loose or 1), result.high + d * 0.3
    end
    local m = current
    m.used = now
    if x and x == lastX and y == lastY and not pose then x = nil end   -- the arrow has not moved to this marker yet
    lastX, lastY = x or lastX, y or lastY
    if x then m.blank = 0 else m.blank = (m.blank or 0) + 1 end
    local a, b, c
    local side = x and where == "edge" and not slid
    if side then
        if pose and law ~= 0 and now - goodAt < 0.1 and P[1][1] + P[2][2] < 50 and P[4][4] + P[5][5] < 1e-3 then
            local u, v, ahead = Project(pose, m, Zoom())
            if ahead > 30 and not law then LearnLaw(x, y, u, v) end
        end
        if law then a, b, c = BorderLine(law, x, y) end
        if not a then side = false end
    end
    if x and (where == "seen" or side or slid and slide) then
        m.hit = now
        if where == "seen" or lastBehind ~= false or not lastHit or now - lastHit.hit > 1.5 then lastHit, lastBehind = m, where ~= "seen" end
    elseif not pose and m == lastHit then lastHit = nil end
    if x and (where == "seen" or slid or side) then
        if #readings > 90 then table.remove(readings, 1) end
        local r = { m = m, u = x, v = y, time = now, zoom = Zoom() }
        if where == "seen" then m.seen = now elseif side then r.a, r.b, r.c = a, b, c else r.back = true end
        if r.back and not slide then
            if pose and now - goodAt < 0.1 then
                local _, _, ahead, right = Project(pose, m, r.zoom)
                if ahead < 0 then LearnSlide(x, Behind(right, ahead)) end
            end
        elseif pose then
            readings[#readings + 1] = r
            local good, surprised = Use(r)
            if not (r.back or r.a) then doubt = doubt + (((surprised or not good) and 1 or 0) - doubt) * 0.06 end
            if good then
                goodAt, misses, m.bad = now, math.max(0, misses - 1), 0
                calm = not surprised and standing and calm + 1 or 0
            else
                misses, calm = misses + 1, 0
                if misses < 4 then m.bad = m.bad + 1 end
                if misses > 8 then Lose() end
            end
        else
            readings[#readings + 1] = r
        end
    end
    if pose and now - goodAt > 4 then Lose() end
    -- Nothing in front of us to hold the tilt, and it says that the camera looks up: it slipped.
    if pose and pose[5] > 0.15 and select(3, Recent(now)) == 0 then Lose() end
    if pose and select(3, Recent(now)) < 3 then
        -- Few arrows in front: how high the floor is helps.
        local floor, off = Ground(pose[1], pose[2])
        if floor then line[3] = 1; Learn(line, 3, 3, floor - pose[3], off * off * 0.5 / math.max(dt, 0.005), 1e9); line[3] = nil end
    end
    if pose then Check(now, standing) else Search(now, standing) end
    if pose then
        local sure = P[1][1] + P[2][2]
        if now - goodAt < 0.3 and doubt < 0.6 and (sure < 250 or result and not result.away and sure < 4 * result.wide ^ 2) then
            result = result or {}
            result.x, result.y, result.z, result.camera, result.away = pose[1], pose[2], pose[3], pose[4], nil
            result.wide, result.high = sqrt(sure / 2), sqrt(P[3][3])
            if sure < 250 then result.time, result.found = now, true end
        end
        if sure < 0.25 and calm > 90 and where == "seen" then
            -- Everything agrees and nothing moves: watch this one arrow only.
            rest = { x = x, y = y }
            return
        end
    end
    Track(Next(now))
end

-- For the rest of the addon -------------------------------------------------------------------------------------------

local driver = CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", function() Step(GetTime()) end)

function Live.Available()
    return not blocked and ns.Markers ~= nil and #ns.Markers > 0 and type(C_SuperTrack) == "table" and type(C_SuperTrack.SetSuperTrackedMapPin) == "function"
        and type(C_Navigation) == "table" and type(C_Navigation.GetFrame) == "function"
        and type(C_Navigation.HasValidScreenPosition) == "function" and type(C_Navigation.WasClampedToScreen) == "function"
end

-- list: places { x, y, z, wide, high } (the last three may be missing) to start looking, such as the middle of the dungeon. from: { x, y, z, wide, high }, where we should be now (the
-- entrance, or where we were a moment ago) and how far off that may be, nil when it is not known; a sixth value: only a guess, look everywhere. floor: see Ground.
function Live.Start(list, from, floor)
    if running or not Live.Available() or not ReadLens() then return end
    running, result, body = true, nil, nil
    homes, ground = {}, floor
    for i, at in ipairs(list or {}) do homes[i] = { at[1], at[2], at[3] or 100, at[4] and math.min(700, math.max(150, at[4])), at[5] } end
    if #homes == 0 then homes[1] = { 0, 0, 100 } end
    if from then result = { x = from[1], y = from[2], z = from[3] or 0, wide = from[4] or 25, high = from[5] or (from[3] and 20 or 400), time = -1e9, away = from[6] } end
    try, tries, best, bestCost, settledAt, settled = 0, 0, nil, nil, GetTime(), false
    for _, m in ipairs(Marks()) do m.used, m.seen, m.hit, m.bad = m.poi and -1e8 or -1e9, -1e9, -1e9, 0 end
    lastHit = nil
    Lose()
    LoadSlide()
    LoadLaw()
    Remember()
    driver:Show()
end

function Live.Stop()
    if not running then return end
    running, result = false, nil
    driver:Hide()
    Lose()
    PutBack()
end

-- Feet of the player in the coordinates of the instance, whether that is only reckoned from our steps, how many yards it may be
-- off, and whether it was ever measured here. nil: not known.
function Live.Get()
    if not result then return end
    return result.x, result.y, result.z, result.away or GetTime() - result.time > STALE and result.wide > 2 or false, result.wide, result.found
end

function Live.Running() return running end
function Live.Blocked() return blocked or false end

-- One line for /hdrmap status.
function Live.Status()
    if blocked then return "another addon is already working out the position, so this one leaves it alone" end
    if not Live.Available() then return "this version of the game does not offer what the live position needs" end
    if not running then return "the live position is resting" end
    local seen, now = 0, GetTime()
    for _, m in ipairs(Marks()) do if now - m.seen < 2 then seen = seen + 1 end end
    return ("live position %s, %d markers in view%s"):format(pose and "found" or "being looked for", seen,
        not pose and seen < 5 and " (too few: look a little more towards the horizon)" or "")
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGOUT")
events:SetScript("OnEvent", function() Live.Stop() end)
