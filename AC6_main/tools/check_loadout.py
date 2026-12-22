"""Weapon changes, per-slot rendering and chart registration in Lua 5.1."""
from pathlib import Path
exec(Path("tools/check.py").read_text().split("tex={}")[0])
lua.execute('dofile("tools/training.lua") OnRestart() run(1)')
lua.execute("""
local W,D=AC6Weapons,AC6Draw
local p={score=0}
local free={shot=function() return 1 end}
local function fresh()
    AC6Flight.reset(p)
    W.reset(p)
    return p.weapons
end
local function step(n)
    for i=1,n do W.step(p,{},free) end
end
local s=fresh()
local group=s.targets
s.targets={}
local fired=0
for i=1,1200 do
    W.step(p,{mouseleft=true},free)
    if s.gun==15 then
        assert(i==1+15*fired)
        fired=fired+1
    end
end
assert(fired==80 and s.gunAmmo==720)
for i=1,15*720+420 do W.step(p,{mouseleft=true},free) end
assert(s.gunAmmo==0 and s.gun==0 and #s.shots==0)
W.step(p,{tap=true},free)
assert(s.gunAmmo==0 and #s.shots==0)
s.targets=group
W.respawn(p)
assert(p.weapons.gunAmmo==800)
for mode,feet in ipairs({7200,22000}) do
    local r=feet*.3048
    s=fresh()
    s.mode=mode
    local o=s.targets[1]
    s.targets={o}
    o.vx,o.vz,o.z=0,0,r+.3048
    step(32)
    assert(not o.locked and not o.inRange)
    o.z=r
    step(40)
    assert(o.locked and o.inRange)
    o.z=r+.3048
    W.step(p,{launch=mode},free)
    local a=s.shots[1]
    local ttl=(mode==1 and 10 or 15)*120
    assert(not a.target and a.lifetime==ttl and a.top==1500)
    o.x=8000
    step(ttl-1)
    assert(#s.shots==1 and a.age==ttl-1 and a.speed==1500 and a.travel>r)
    step(1)
    assert(#s.shots==0 and a.age==ttl and o.health==4)
    o.x,o.z=0,r
    step(40)
    W.step(p,{launch=mode},free)
    assert(s.shots[1].target==o)
    o.z=r+500
    step(ttl)
    assert(o.health==(mode==1 and 1 or 0))
end
print("80 rounds in 10s, 800 round limit, range thresholds, distant hits and exact expiry passed")
local calls,stops=0,0
function StartStream(file,volume)
    if file:find("/media/weapons/") then return -1 end
    calls=calls+1
    assert(file=="./media/switch_"..(calls==1 and "xma4" or "mssl")..".mp3")
    assert(volume>0)
    return calls+100
end
function StopStream(id) assert(id==101) stops=stops+1 end
s=fresh()
step(40)
W.press(p,{},"1")
assert(calls==0)
W.press(p,{},"tab")
W.press(p,{},"2")
step(30)
assert(calls==1 and s.switchTicks==90)
local function chase()
    D.begin() D.jet(p,AC6Camera.view(p,1)) W.hud(p,AC6Camera.view(p,1)) D.finish()
    for i=1,6 do assert((active("f16/store"..i)~=nil)==s.loaded[i]) end
end
chase()
assert(active("hud_w_wpn2"))
local function orbit()
    D.begin()
    D.jet(p,{sa=.8,ca=.6,sb=0,cb=1,mix=1})
    D.finish()
    return AC6Mesh.visible
end
local full=orbit()
W.step(p,{launch=2},free)
assert(s.mountMask==59 and orbit()==full-1)
step(36)
assert(s.mountMask==3 and orbit()==full-4)
chase()
W.press(p,{},"1")
W.step(p,{launch=1},free)
assert(calls==2 and stops==1 and s.mountMask==2)
chase()
assert(active("hud_w_wpn1") and not active("hud_w_wpn2"))
W.step(p,{launch=1},free)
assert(s.mountMask==0 and orbit()==full-6)
chase()
step(286)
assert(s.mountMask==0)
step(1) assert(s.mountMask==1)
step(1) assert(s.mountMask==3)
step(430) assert(s.mountMask==63)
chase()
assert(not active("hud_w_wpn1"))
s.racks[1].ammo=1
W.step(p,{launch=1},free)
step(290)
assert(s.mountMask==60 and not s.loaded[1] and not s.loaded[2])
print("Switch cues, chase, orbit cache, cooldowns and exhausted racks passed")
local R=AC6Region
for _,v in ipairs({{237,265},{275,265},{131,129},{462,460},{254,246}}) do
    local x,z=R.fromRadar(v[1],v[2])
    local u,w=R.toRadar(x,z)
    assert(u==v[1] and w==v[2] and R.inside(x,z))
end
assert(R.fromRadar(275,265)==AC6Bay.length)
assert(R.bounds.east-R.bounds.west==R.bounds.north-R.bounds.south)
local west,north=R.fromOverview(126,126)
local east,south=R.fromOverview(457,457)
assert(west==R.bounds.west and east==R.bounds.east and south==R.bounds.south and north==R.bounds.north)
for _,v in ipairs({{252,240,false},{265,260,false},{312,205,false},{192,169,false},
                    {250,220,true},{268,210,true},{303,258,true},{199,301,false}}) do
    local x,z=R.fromRadar(v[1],v[2])
    assert(AC6Bay.isLand(x,z)==v[3],"shore "..v[1].."/"..v[2])
end
assert(AC6Bay.isLand(5530,45) and not AC6Bay.isLand(-1500,165))
print("Battle bounds, bridge, water and enemy placement coordinates passed")
""")
