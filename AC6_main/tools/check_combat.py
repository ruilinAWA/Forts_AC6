"""Offline flight-assist and combat checks using the same Lua 5.1 game mocks."""
from pathlib import Path
exec(Path("tools/check.py").read_text().split("tex={}")[0])
lua.execute("""
local f,w,d,c=AC6Flight,AC6Weapons,AC6Draw,AC6Camera
local p={score=0}
local free={shot=function() return 1 end}
local function fly(keys,n)
    for i=1,n do f.step(p,keys,1/120) end
end
local function display()
    local camera=c.view(p,3)
    d.begin()
    c.hud(p,camera,3)
    if p.weapons then w.hud(p,camera) end
    d.finish()
end
local function zero(v) assert(math.abs(v)<1e-6,tostring(v)) end
-- Stick carry-over can still turn the nose as the assist engages.
-- Once it has settled, the horizon servo itself never steers in azimuth.
f.reset(p)
fly({d=true},128)
fly({s=true},42)
assert(p.uy<0 and p.fy<0)
local assist={q=true,e=true}
local oldPitch=p.pitch
fly(assist,1)
assert(p.pitch>oldPitch*.90 and p.levelRoll<0 and p.levelRoll>-.25)
fly(assist,239)
assert(math.abs(p.ry)<.01 and math.abs(p.fy)<.001)
local bearing=math.atan2(p.fx,p.fz)
fly(assist,240)
display()
assert(active("hud_w_level") and p.autoPilot and p.uy>.99999)
zero(p.ry) zero(p.fy) zero(bearing-math.atan2(p.fx,p.fz))
fly({q=true},8)
assert(not p.autoPilot and p.yaw<0)
f.reset(p)
fly({s=true},36)
local pitch=p.fy
f.reset(p)
fly({s=true,lctrl=true,rightshift=true},36)
display()
assert(p.fy>pitch and p.speed<332 and p.highG and active("hud_w_high_g"))
fly({shift=true},1)
assert(not p.highG)
-- Assistance opposes deflection without ignoring stick or throttles.
for _,key in ipairs({"w","s","a","d"}) do
    local function deviation(assisted)
        f.reset(p)
        local k={[key]=true,q=assisted,e=assisted}
        fly(k,55)
        if key=="w" or key=="s" then return math.abs(p.fy) end
        return math.abs(p.ry)
    end
    local free=deviation(false)
    local held=deviation(true)
    assert(held>.07 and held<free*.9,key)
    local rate=p.levelRoll+p.levelPitch
    fly({},1)
    assert(math.abs(p.levelRoll+p.levelPitch)>.80*math.abs(rate))
end
f.reset(p)
fly({},12) fly({s=true},40)
assert(p.trackY>0 and p.trackY<p.fy)
local previous=p.trackY
fly({},1)
assert(p.trackY>previous)
f.reset(p)
local chord={shift=true,ctrl=true}
fly(chord,180)
assert(p.highG and p.speed>385 and p.afterburner)
local speed=p.speed
fly({shift=true,ctrl=true,d=true},60)
assert(p.speed>speed)
speed=p.speed
fly({shift=true,ctrl=true,s=true},60)
assert(p.speed<speed)
speed=p.speed
fly(chord,60)
assert(p.speed>speed)
fly({shift=true,ctrl=true,q=true,e=true},10)
display()
assert(p.highG and p.autoPilot and active("hud_w_level") and active("hud_w_high_g"))
assert(active("hud_w_level").pos.y<active("hud_w_high_g").pos.y)
-- Sample on both sides of each strict threshold, without accelerating.
for _,v in ipairs({200,199,120,119}) do
    f.reset(p)
    p.speed=v
    f.step(p,{},0)
    display()
    assert(p.stalled==(v<200) and (active("hud_stall")~=nil)==p.stalled)
    assert((active("nose")~=nil)==p.stalled and active("vee"))
    if v<200 then assert(active("nose").pos.y>active("vee").pos.y) end
end
f.reset(p)
p.speed=170
fly({ctrl=true},15)
assert(p.y<340 and p.fy==0)
p.speed=119
fly({ctrl=true,s=true},40)
assert(p.fy<-.15 and p.speed<120)
fly({shift=true,q=true,e=true},300)
assert(not p.stalled and p.uy>.999 and math.abs(p.fy)<.001)
print("Heading hold, inverted recovery, high G, stall and nose drop passed")

local function setup(x,z,v)
    f.reset(p) w.reset(p)
    local s=p.weapons
    local o=s.targets[1]
    s.targets={o}
    o.x,o.y,o.z,o.vx,o.vz,o.turn=x,p.y,z,v or 0,0,nil
    return s,o
end
local function fire(x,z,scene)
    local s,o=setup(x,z)
    w.step(p,{tap=true},scene)
    local a=s.shots[1]
    for i=1,410 do w.step(p,{},scene) end
    assert(#s.shots==0 and a.age<=180)
    return o.health,a.travel
end
assert(fire(0,4000*.3048,free)==2)
assert(fire(0,1350,free)==2)
assert(fire(0,1750,free)==2)
local health,travel=fire(0,1950,free)
assert(health==4) zero(travel-1255*1.5)
-- Muzzle x = -1.55. The extra tolerance is for one aircraft, not a blast.
assert(fire(12,900,free)==2 and fire(20,900,free)==2 and fire(21,900,free)==4)
local wall={shot=function(x,y,z,u,v,dz)
    if z<900 and z+dz>=900 then return (900-z)/dz end
    return 1
end}
assert(fire(0,902,wall)==4)
-- Place a crossing target so the compensated ring and its box coincide.
local s,o=setup(-1.55-100*.6,3.3+1255*.6,100)
o.y=p.y+.16
w.step(p,{},free) display()
local cc=active("hud_w_gunsight")
assert(cc and math.abs(cc.pos.x+cc.size.x/2-o.hx)<3)
w.step(p,{tap=true},free)
for i=1,85 do w.step(p,{},free) end
assert(o.health==2,"ring over the aircraft should hit")
s,o=setup(0,4100)
w.step(p,{},free) display()
assert(not active("hud_w_gunsight"))
o.z,o.vx=1000,100
w.step(p,{},free) display()
assert(not active("hud_w_gunsight"))
o.z=999
w.step(p,{},free) display()
local a=active("hud_w_gunsight")
assert(a and a.pos.x<d.cx)
o.vx=-100
w.step(p,{},free) display()
assert(active("hud_w_gunsight").pos.x>d.cx)
s.gunAmmo=0 display()
assert(not active("hud_w_gunsight"))
local first=w.targetColor(o)
local initialTag=active("hud_w_tgt").color
for _,bank in ipairs({0,.7,-1.3}) do
    p.rx,p.ry,p.ux,p.uy=math.cos(bank),-math.sin(bank),math.sin(bank),math.cos(bank)
    display()
    local tag,model=active("hud_w_tgt"),active("hud_w_b52")
    assert(tag.pos.x+tag.size.x<o.hx and tag.pos.y<o.hy)
    assert(model.pos.x>o.hx and model.pos.y<o.hy)
end
local hit,square
for i=1,30 do w.step(p,{},free) end
display()
square=active("hud_w_lock").color
assert(not w.damage(p,o,3,"player") and o.health==1)
display()
assert(active("hud_w_tgt").color==initialTag and active("hud_w_lock").color==square)
assert(active("hud_w_hit") and s.notice==360)
for i=1,359 do w.step(p,{},free) end
assert(s.notice==1)
w.step(p,{},free)
assert(s.notice==0)
local last=w.targetColor(o)
assert(last[1]==first[1] and last[2]>first[2] and last[3]>first[3])
w.respawn(p)
assert(p.weapons.targets[1].health==1)
w.reset(p)
s=p.weapons
assert(not w.damage(p,s.targets[1],1,"player"))
assert(w.damage(p,s.targets[1],3,"player"))
for i=1,35 do w.step(p,{},free) end
assert(not w.damage(p,s.targets[2],1,"player"))
display()
assert(active("hud_w_kill") and not active("hud_w_hit") and s.notice==325)
for i=1,325 do w.step(p,{},free) end
assert(s.notice==0)
print("Gun lifetime beyond 4000 ft, proximity hit, obstruction, moving reticle and TGT tint passed")
""")
