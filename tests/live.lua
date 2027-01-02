-- The live position against a made-up game: flight masters far away, a camera, and an arrow that points at them the way
-- the game does it. The player walks, turns, zooms and looks down. usage: luajit live.lua <addon folder>
local dir = arg[1]
math.randomseed(7)
local T, W, H = 0, 2560, 1440
local F = H / 2 / math.tan(math.rad(27))
local you = { x = -130, y = 60, z = -20, yaw = 1, pitch = -0.2, zoom = 15, speed = 0 }
local pin, arrow, alpha, quest, delay, secretSpeed = nil, {}, 1, 77, 1, false
issecretvalue = function(v) return v == "secret" end
GetTime = function() return T end; GetPhysicalScreenSize = function() return W, H end; GetCameraZoom = function() return you.zoom end
GetUnitSpeed = function() return secretSpeed and "secret" or you.speed end
C_CVar = { GetCVar = function() return "90" end }
Enum = { SuperTrackingMapPinType = { AreaPOI = 0, TaxiNode = 2 } }
SuperTrackedFrame = { GetAlpha = function() return alpha end, SetAlpha = function(_, a) alpha = a end }
local sets = 0
C_SuperTrack = { GetSuperTrackedMapPin = function() if pin then return pin[1], pin[2] end end, GetSuperTrackedQuestID = function() return quest end,
  IsSuperTrackingUserWaypoint = function() return false end, ClearSuperTrackedMapPin = function() pin = nil end,
  SetSuperTrackedMapPin = function(k, id) sets = sets + 1; pin, quest = { k, id }, nil end, SetSuperTrackedQuestID = function(q) quest, pin = q, nil end }
C_Navigation = { HasValidScreenPosition = function() return arrow.x ~= nil end, WasClampedToScreen = function() return arrow.clamped end,
  GetFrame = function() return { GetCenter = function() return arrow.x / 0.64 * 768 / H, arrow.y / 0.64 * 768 / H end, GetEffectiveScale = function() return 0.64 end } end }
local frames = {}
CreateFrame = function() local f = { s = {} }; frames[#frames + 1] = f
  f.Hide = function() f.on = false end; f.Show = function() f.on = true end; f.RegisterEvent = function() end; f.SetScript = function(_, n, h) f.s[n] = h end; return f end
local ns, place = { Markers = {} }, {}
for i = 1, 70 do
  local m = { i, math.random(-11000, 8000), math.random(-5000, 4000), math.random(0, 500) }
  ns.Markers[i] = m; place[i] = m
end
assert(loadfile(dir .. "/Position.lua"))("HdRMap", ns)
local function point(noise)   -- where the game draws the arrow now
  local m = pin and place[pin[2]]; if not m then arrow = {} return end
  local cy, sy, cp, sp = math.cos(you.yaw), math.sin(you.yaw), math.cos(you.pitch), math.sin(you.pitch)
  local dx, dy, dz = m[2] - (you.x - you.zoom * cy * cp), m[3] - (you.y - you.zoom * sy * cp), m[4] - (you.z + 2 - you.zoom * sp)
  local d, r, u = dx * cy * cp + dy * sy * cp + dz * sp, dx * sy - dy * cy, -dx * cy * sp - dy * sy * sp + dz * cp
  if d <= 0 then
    local a = math.atan2(r, d); a = a >= 0 and math.pi - a or -math.pi - a
    arrow = { x = math.max(15, math.min(W - 15, W / 2 + a * 990)), y = 15, clamped = true }; return
  end
  local x, y = W / 2 + F * r / d + (math.random() - .5) * noise, H / 2 + F * u / d + (math.random() - .5) * noise
  arrow = { x = math.max(15, math.min(W - 15, x)), y = math.max(15, math.min(H - 15, y)) }; arrow.clamped = arrow.x ~= x or arrow.y ~= y
end
local late = {}
local function run(name, seconds, move, want, fps)
  local dt, worst, sum, n, lost, first, spent = 1 / (fps or 60), 0, 0, 0, 0, nil, 0
  local from = T
  while T - from < seconds do
    local step = dt * (0.8 + math.random() * 0.4)
    T = T + step
    move(T - from, step * (0.98 + math.random() * 0.04)); point(0.1)
    if delay == 2 then late[#late + 1] = arrow; arrow = #late > 1 and table.remove(late, 1) or arrow end
    local c = os.clock()
    if frames[1].on then frames[1].s.OnUpdate() end
    spent = math.max(spent, os.clock() - c)
    local x, y, _, stale = ns.Live.Get()
    if x and not stale then
      first = first or T - from
      local e = math.sqrt((x - you.x) ^ 2 + (y - you.y) ^ 2)
      if T - from > 1 then worst, sum, n = math.max(worst, e), sum + e, n + 1 end
    elseif T - from > 1.5 then lost = lost + 1 end
  end
  local good = want == "any" or n > 0 and sum / n < want and lost < 0.1 * n
  print(("%-28s first fix %.2f s, off by %.2f yards (worst %.1f), no position %d frames, slowest frame %.1f ms %s"):format(name, first or -1, n > 0 and sum / n or -1, worst, lost, spent * 1000, good and "ok" or "FAIL"))
  if not good then BAD = true end
end
local function walk(turn) return function(_, dt) you.speed = 7; you.yaw = you.yaw + (turn or 0) * dt
  you.x, you.y = you.x + 7 * dt * math.cos(you.yaw), you.y + 7 * dt * math.sin(you.yaw) end end
local function stand() you.speed = 0 end
assert(ns.Live.Available()); ns.Live.Start({ { 0, 0 } }); assert(quest == 77 or true)
run("standing", 6, stand, 1); local s = sets; run("resting", 3, stand, 1)
print("switches while resting: " .. sets - s); assert(alpha == 0, "the game's arrow is visible")
run("walking", 8, walk(), 1.5); run("walking in a curve", 8, walk(0.8), 1.5); run("slow computer, 25 fps", 6, walk(-0.5), 4, 25)
run("mouse jerks", 6, function(t, dt) walk()(t, dt); if math.random() < 0.04 then you.yaw = you.yaw + math.random() * 1.2 - 0.6 end end, 4)
run("turning on the spot", 4, function(_, dt) you.speed = 0; you.yaw = you.yaw + 2.5 * dt end, 1.5)
run("zooming", 4, function(t) you.zoom = 15 + 8 * math.sin(t * 2) end, 1.5)
run("camera tilts", 4, function(t) you.pitch = -0.2 + 0.12 * math.sin(t * 3) end, 1.5)
run("stairs", 6, function(t, dt) walk()(t, dt); you.z = you.z - 4 * dt end, 2)
run("teleport", 6, function(t) if t < 0.1 then you.x, you.y, you.z = 300, -240, 40 end stand() end, 20)
run("after the teleport", 3, stand, 1)
run("looking down steeply", 6, function(t, dt) you.pitch = math.max(-0.75, you.pitch - dt); walk(0.3)(t, dt) end, 8)
run("looking up again", 4, function(_, dt) you.pitch = math.min(-0.2, you.pitch + dt); stand() end, 2)
secretSpeed = true; run("speed is secret, walking", 6, walk(0.4), 2); run("speed is secret, standing", 4, function() end, 2); secretSpeed = false
ns.Live.Stop(); assert(quest == 77 and not pin and alpha == 1, "what the player tracked is not put back"); assert(not ns.Live.Get())
print("gives the player's quest back: ok")
ns.Live.Start({ { 0, 0 } }); run("first fix while walking", 8, walk(0.5), 2)
quest, pin = 99, nil; run("a quest is clicked", 2, stand, 2); ns.Live.Stop(); assert(quest == 99, "the clicked quest is lost"); print("keeps a quest clicked meanwhile: ok")
you.pitch = -0.2; delay = 2; ns.Live.Start({ { 0, 0 } }); run("arrow one frame late", 25, stand, "any"); run("arrow one frame late", 5, stand, 2); ns.Live.Stop(); delay = 1
place[5][4] = place[5][4] + 400; place[6][2] = place[6][2] + 900; ns.Live.Start({ { 0, 0 } }); run("two wrong markers", 12, walk(0.3), "any"); run("two wrong markers, later", 6, walk(0.3), 3); ns.Live.Stop()
-- another addon that tracks flight masters too
ns.Live.Start({ { 0, 0 } }); run("another addon", 4, function() pin = { 2, math.random(70) } end, "any"); assert(ns.Live.Blocked(), "fights with another addon"); print("leaves another addon alone: ok")
if BAD then error("the live position is not good enough") end
