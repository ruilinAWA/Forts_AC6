"""World-space, radar and multi-pilot checks using the actual AC6 Lua renderer."""
from pathlib import Path
import os,sys
base=Path('tools/check.py').read_text().split("snap('launch')")[0]
if '--release' in sys.argv: os.chdir('../.build/AC6_main')
exec(base)
g.snapshot=snap
lua.execute("""
local D,F,E,W=AC6Draw,AC6Finale,AC6Debrief,AC6Weapons
local p={}
AC6Bay.reset(p)
W.reset(p)
local s=p.weapons
s.friends,s.targets,s.remaining,s.wave,s.awaitingRetreat={},{},0,2,true
s.finale={phase='film'}
F.afterFilm(s)
F.step(s,p)
local f=s.finale
local function check(g)
    assert(#g.shots==6)
    for i,o in ipairs(g.shots) do
        local x,y,z=F.centre(g,o.at)
        assert(o.x==x and o.y==y and o.z==z)
        if i>1 then
            local prev=g.shots[i-1]
            local d=math.sqrt((o.x-prev.x)^2+(o.z-prev.z)^2)
            assert(math.abs(d-25)<.001 and o.at-prev.at==66)
        end
    end
end
assert(#f.zones==1)
local g=f.zones[1]
check(g)
local group=g.shots
local a=group[1]
assert(a.launch<=f.time and a.at-f.time==F.warningTicks)
assert(F.position(a,a.at)==nil and F.position(a,a.launch-1)==nil)
local x,y,z=F.position(a,a.at-120)
assert(math.abs(math.sqrt(a.vx^2+a.vy^2+a.vz^2)-1500)<.001)
assert(x==a.x-a.vx and y==a.y-a.vy and z==a.z-a.vz)
local function frame(mode,t)
    f.time=t
    s.radar=mode
    D.begin()
    AC6Radar.hud(p)
    D.finish()
    local missile
    local shots,zones=0,0
    for _,o in pairs(controls) do
        if o.show and o.file and o.file:find('finale/zone') then zones=zones+1 end
        if o.show and o.file and o.file:find('hud_r_missile') then
            shots=shots+1
            assert(o.color[2]>o.color[1])
            missile=o.pos.x
        end
    end
    return missile,shots,zones
end
g.shots={a}
p.x,p.y,p.z,p.heading=a.x,a.y,a.z,0
for m=1,3 do
    -- Early tracks are several kilometres outside the heading-up scope.
    assert((frame(m,a.at-F.warningTicks-1)~=nil)==(m~=1) and not active('finale/zone'))
    assert((frame(m,a.at-F.warningTicks)~=nil)==(m~=1) and active('finale/zone'))
    local diameter=active('finale/zone').size.x
    assert(frame(m,a.at-60) and active('finale/zone').size.x>=diameter)
    if m==1 then assert(active('finale/zone').size.x>diameter) end
    assert(not frame(m,a.at) and active('finale/zone'))
end
assert(frame(1,a.at-100)>frame(1,a.at-10))
frame(1,a.at+1)
assert(active('hud_r_scope_wide'))
assert(math.abs(active('finale/zone').size.x-2*F.radius*288*D.h/(9600*1080))<=1)
g.shots=group
local _,shots,zones=frame(1,a.at-1)
assert(shots==6 and zones==1)
local _,all=frame(3,a.at-1)
assert(all==6)
frame(1,a.at-1)
local left=active('finale/zone').pos.x
local _,last,markers=frame(1,group[6].at)
assert(last==0 and markers==1 and active('finale/zone').pos.x>left)
frame(1,group[6].at+1)
assert(not active('finale/zone'))

local function render(roll,t,save)
    f.time=a.at+t
    local co,si=math.cos(roll),math.sin(roll)
    local c={x=a.x,y=a.y,z=a.z-1180,fx=0,fy=0,fz=1,rx=co,ry=si,rz=0,ux=-si,uy=co,uz=0}
    D.begin()
    D.sprite(1,0,0,D.w,D.h,0,Colour(103,144,180,255))
    W.world(p,c)
    D.finish()
    if save then snapshot(save) end
    local points={}
    for id,o in pairs(controls) do
        if o.show and o.file and (o.file:find('crash/glow') or o.file:find('finale/puff') or o.file:find('finale/ember')) then
            points[id]={o.pos.x+o.size.x/2-D.cx,o.pos.y+o.size.y/2-D.cy,tonumber(o.file:match('puff(%d+)')),tonumber(o.file:match('ember(%d+)'))}
        end
    end
    return points
end
local up=render(0,64,'nimbus_world')
local rolled=render(math.pi/2,64,'nimbus_roll')
local n=0
for id,v in pairs(up) do
    local u=rolled[id]
    assert(math.abs(v[1]-u[2])<=2 and math.abs(v[2]+u[1])<=2)
    if v[3] then assert(u[3]==(v[3]+12)%48) end
    if v[4] then assert(u[4]==(v[4]+6)%24) end
    n=n+1
end
assert(n>20)
render(0,172,'nimbus_second')

local function pilot(x,y,z)
    return {x=a.x+x,y=a.y+y,z=a.z+z,damage=0,weapons={missileDamage=24}}
end
assert(F.warningTicks>=600 and F.radius==380)
local q={[0]=pilot(0,F.radius,0),pilot(0,F.radius+1,0),pilot(270,270,0),pilot(0,0,F.radius+1),pilot(0,0,0)}
q[4].inMenu=true
local room={pilots=q,world=s}
local function step(age)
    f.time=a.at+age-1
    F.step(s,q[0],room)
end
step(-1)
assert(q[0].damage==0)
step(0)
assert(q[0].damage==24 and q[1].damage==0 and q[2].damage==0 and q[3].damage==0 and q[4].damage==0)
q[1].y=a.y
step(1) assert(q[1].damage==0)
q[0].y,q[1].y=a.y+800,a.y+800
q[2].weapons.missileDamage=10
for i=2,6 do
    local b=group[i]
    q[2].x,q[2].y,q[2].z=b.x,b.y,b.z
    step(b.at-a.at-1)
    assert(q[2].damage==10*(i-2))
    step(b.at-a.at)
    assert(q[2].damage==10*(i-1) and q[0].damage==24 and q[1].damage==0)
end
step(group[6].at-a.at+F.smokeTicks) assert(#f.zones==0)

-- Two independent simultaneous salvos, one pilot at each location.
local lead=q[0]
lead.x,lead.y,lead.z,lead.fx,lead.fy,lead.fz,lead.speed=p.x,p.y,p.z,0,0,1,330
step(15*120-a.at)
assert(#f.zones==2 and f.round==3)
local l,r=f.zones[1],f.zones[2]
check(l) check(r)
assert(math.abs(r.x-l.x-2550)<.01 and r.at-l.at==33)
assert(l.x<lead.x-1000 and r.x>lead.x+1000)
p.x,p.y,p.z=(l.x+r.x)/2,l.y,l.z
local _,incoming,circles=frame(1,l.at-1)
assert(incoming==12 and circles==2,incoming)
snapshot('nimbus_pair')
local _,all,markers=frame(3,l.at-1)
assert(all==12 and markers==2)
local function place(o,b)
    o.x,o.y,o.z=b.x,b.y,b.z
    o.damage,o.weapons.missileDamage=0,10
end
place(q[0],l) place(q[1],r)
for i=1,6 do
    step(l.shots[i].at-a.at)
    assert(q[0].damage==10*i and q[1].damage==10*(i-1))
    step(r.shots[i].at-a.at)
    assert(q[1].damage==10*i and f.burstTick==r.shots[i].at)
end
step(l.shots[6].at-a.at+F.smokeTicks)
assert(#f.zones==1 and f.zones[1]==r)
step(r.shots[6].at-a.at+F.smokeTicks)
assert(#f.zones==0)
lead.x=AC6Mission.centreX+10000
step(88*120-a.at)
assert(#f.zones==1 and f.zones[1].x==AC6Mission.centreX and f.zones[1].z==AC6Mission.centreZ)
""")
print("Nimbus six-shot drift, 12 incoming tracks, two radar circles, world-space roll, spherical hits per pilot and independent expiry passed")
