-- The program is given the places of Dungeons.lua: what Places.lua changes must be written there too. usage: luajit places.lua <addon folder>
local d=arg[1].."/" local a,b={},{}
assert(loadfile(d.."Dungeons.lua"))("x",a) assert(loadfile(d.."Dungeons.lua"))("x",b) b.Markers=b.Markers or {}
for _,f in ipairs{"Markers.lua","Places.lua"} do assert(loadfile(d..f))("x",b) end
local n,bad=0,0
for id,D in pairs(a.Dungeons) do for p,P in ipairs(D.pages) do local Q=b.Dungeons[id].pages[p]
 for i,x in ipairs(P.bosses) do n=n+1 local y=Q.bosses[i] if math.abs(x[2]-y[2])>.01 or math.abs(x[3]-y[3])>.01 then bad=bad+1 print(id,p,x[4]) end end
 for i,x in ipairs(P.doors or {}) do local y=(Q.doors or {})[i] if not y or math.abs(x[1]-y[1])>.0001 or math.abs(x[2]-y[2])>.0001 then bad=bad+1 print("door",id,p) end end end end
print(n,"bad",bad)
assert(bad == 0, "the program and the addon disagree") print("places: ok")
