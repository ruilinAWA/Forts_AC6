"""Verify actual HUD sprites, slant range and same-tick lock boundaries."""
from pathlib import Path
import os
import sys

base = Path("tools/check.py").read_text().split("tex={}")[0]
if "--release" in sys.argv:
    os.chdir("../.build/AC6_main")
exec(base)
lua.execute("""
local w,d,p=AC6Weapons,AC6Draw,{score=0}
local clear={shot=function() return 1 end}
AC6Bay.reset(p)
p.x,p.z=3000,1200
p.fx,p.fy,p.fz=0,0,1
p.ux,p.uy,p.uz=0,1,0
p.rx,p.ry,p.rz=1,0,0
w.reset(p)
local s=p.weapons
s.friends,s.wingman,s.targets={},nil,{}
-- Hold contacts at known positions while exercising the normal weapon update.
w.advanceMission=function() end
local function step(n) for i=1,n do w.step(p,{},clear) end end
local function contact()
    local o={kind="air",model="b52",health=4,vx=0,vy=0,vz=0,id=#s.targets+1}
    s.targets[o.id]=o
    return o
end
local function place(o,feet,sine)
    local r=feet*.3048
    o.x,o.y,o.z=p.x+r*sine,p.y,p.z+r*math.sqrt(1-sine*sine)
end
local function read(...)
    local digits,draw={},d.sprite
    function d.sprite(id,x,y,width,height)
        if id>=220 and id<=229 and height==math.floor(22*d.h/1080+.5) then
            digits[#digits+1]=id-220
        end
    end
    w.hud(p,p)
    d.sprite=draw
    local pos=0
    for _,value in ipairs({...}) do
        local got,n=0,value>=100000 and 6 or 5
        for j=n,1,-1 do got=got*10+digits[pos+j] end
        pos=pos+n
        assert(got==value,got.." ft, expected "..value)
    end
    assert(pos==#digits)
end
local a=contact()
-- The original overview at 516 px spans 200 m per pixel. A level
-- contact 53.196744 px north should read 34906 feet on the HUD.
p.x,p.z=AC6Region.fromOverview(250,263)
a.x,a.z=AC6Region.fromOverview(250,263-53.196744)
a.y=p.y
step(32)
assert(s.selected==a and not a.locked)
read(34906)
a.z=p.z+12048
read(39528)
a.z=p.z+31000
read(101707)
a.z,a.y=p.z+12000*.3048,p.y+5000*.3048
read(13000)
for mode,metres in ipairs({2500,8000}) do
    local limit=metres/.3048
    s.mode,s.scan=mode,0
    place(a,limit,0)
    step(33)
    assert(a.locked and a.inRange and #s.salvo==1)
    read(math.ceil(limit))
    place(a,limit+1,0)
    step(1)
    assert(not a.locked and not a.inRange and #s.salvo==0)
    read(math.ceil(limit+1))
end
local b,c,e=contact(),contact(),contact()
place(a,12000,0)
place(b,26246,.1)
place(c,19234,-.2)
place(e,12345,.3)
step(65)
assert(a.locked and b.secondary and c.secondary and e.secondary)
read(12000,26246,19234,12345)
place(b,26247,.1)
step(1)
assert(a.locked and not b.secondary and #s.salvo==3)
read(12000,19234,12345)
assert(w.ranges[0]==nil and w.lifeTicks[0]==180)
print("HUD slant distances, MSSL/XMA4 inclusive limits and all four lock readouts passed")
""")
