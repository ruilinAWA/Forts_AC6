"""Run M01 at the normal 120 Hz physics rate, with no Forts process."""
from pathlib import Path
exec(Path("tools/check.py").read_text().split("tex={}")[0])
lua.execute("""
local w,m,b=AC6Weapons,AC6Mission,AC6Bay
local p={score=0}
b.reset(p)
w.reset(p)
local s=p.weapons
local function advance(n)
    for i=1,n do w.step(p,{},b) end
end
local function close(a,c)
    assert(math.abs(a-c)<.0001,tostring(a).." vs "..c)
end
local function checkPoint(o,u,v)
    close((o.x-m.centreX)/64+258,u)
    close((m.centreZ-o.z)/64+258,v)
end
close(p.heading,69)
checkPoint(p,258,258)
assert(#s.targets==48 and s.targets[37].unmarked and s.remaining==16)
checkPoint(s.targets[1],156,207)
checkPoint(s.targets[7],424,265)
local groups={air=0,base=0,ship=0}
for _,o in ipairs(s.friends) do
    groups[o.kind]=groups[o.kind]+1
    if o.kind~="air" then assert(b.isLand(o.x,o.z)==(o.kind=="base")) end
end
assert(groups.air==6 and groups.ship==8 and groups.base==22)
local flights={0,0,0}
for _,o in ipairs(s.targets) do
    if o.flight then
        assert(o.unmarked)
        flights[o.flight]=flights[o.flight]+1
    end
end
for _,count in ipairs(flights) do assert(count==4) end
local contact=s.targets[22]
local initial=contact.z
local helis={0,0,0}
for i=43,48 do
    local h=s.targets[i]
    assert(h.model=="uh9" and h.required and s.friends[h.base].site==h.site)
    helis[h.site]=helis[h.site]+1
end
for _,count in ipairs(helis) do assert(count==2) end
advance(4560)
for _,f in ipairs(s.friends) do
    if f.site then assert(f.health<30 and f.health>0,"no ground attacks") end
end
assert(contact.z~=initial and not contact.visible and contact.unmarked)
for i,o in ipairs(s.targets) do
    assert(o.id==i and AC6Region.inside(o.x,o.z))
end
checkPoint(s.targets[1],173-8,200+8)
checkPoint(s.targets[38],276-8,210+8)
checkPoint(s.friends[1],224-8,199+8)
local x=s.targets[38].x
local groundHealth=s.friends[s.targets[43].base].health
w.respawn(p)
s=p.weapons
assert(s.tick==4560 and #s.targets==48 and s.targets[38].x==x)
assert(s.friends[s.targets[43].base].health==groundHealth)
local late=s.targets[38]
advance(239)
assert(late.x>x and late.physical and late.unmarked and not late.visible and not late.ahead)
advance(1)
assert(s.targets[38]==late and not late.unmarked and late.visible and #s.targets==48)
for _,o in ipairs(s.targets) do assert(not o.unmarked) end
print("M01 charts, patrols, fleet, delayed contacts and respawn passed")

w.reset(p)
s=p.weapons
for _,o in ipairs(s.targets) do if o.required and not o.unmarked then w.damage(p,o,4,"player") end end
assert(not s.awaitingRetreat and s.remaining==3)
advance(400)
w.respawn(p)
s=p.weapons
assert(s.remaining==3 and s.targets[38].unmarked and s.tick==400)
advance(4400)
for i=1,48 do local o=s.targets[i] if o.required then w.damage(p,o,4,"player") end end
for wave,model in ipairs({"f18","rafale"}) do
    local last=48+4*wave
    assert(not s.awaitingRetreat and #s.targets==last and s.wave==wave and s.remaining==4)
    for i=last-3,last do
        local o=s.targets[i]
        assert(o.model==model and o.required and o.wave==wave and AC6Region.inside(o.x,o.z))
        assert(w.damage(p,o,4,"player"))
        if i==last-3 then
            w.respawn(p) s=p.weapons
            assert(s.wave==wave and s.targets[i].health==0 and s.remaining==3)
        end
    end
end
assert(s.awaitingRetreat and not s.grade and p.score==4800 and s.objectives==24)
for _,o in ipairs(s.targets) do w.damage(p,o,4,"player") end
assert(s.awaitingRetreat and not s.grade and p.score==11200)
w.respawn(p)
assert(p.weapons.awaitingRetreat and p.weapons.remaining==0)
print("No early clear, duplicate score or resurrected TGT")

for name,angle in pairs({MSSL=60,XMA4=50,QAAM=120}) do
    for _,sign in ipairs({-1,1}) do
        for _,delta in ipairs({-.01,0,.01}) do
            local dot=math.cos(math.rad(sign*(angle+delta)))
            assert(w.inCone(name,dot,1,true)==(delta<=0))
        end
    end
end
assert(not w.inCone("QAAM",1,1,false) and not w.inCone("XMA4",1,1,false))
assert(w.inCone("MSSL",1,1,false))
w.reset(p)
s=p.weapons
w.press(p,{},"3")
assert(#s.racks==2 and s.mode==1)
for mode,half in ipairs({60,50}) do
    w.reset(p)
    s=p.weapons
    s.mode=mode
    local o=s.targets[1]
    s.targets={o}
    o.vx,o.vz=0,0
    for _,offset in ipairs({0,.01,-.01}) do
        local angle=math.rad(p.heading+half+offset)
        o.x,o.y,o.z=p.x+3000*math.sin(angle),p.y,p.z+3000*math.cos(angle)
        advance(40)
        assert(s.selected==o and o.locked==(offset<=0))
    end
end
print("Cone edges, independent designation and F-16 loadout passed")

w.reset(p)
s=p.weapons
w.press(p,{},"2")
advance(64)
assert(#s.salvo==4)
local planned={unpack(s.salvo)}
for tick=0,36 do
    if tick==4 then w.press(p,{},"1") end
    p.x=p.x+1
    w.step(p,{launch=(tick==0 or tick==2) and 2 or nil},b)
    local n=1+math.floor(tick/12)
    assert(#s.shots==n and #s.queue==4-n and s.racks[2].ammo==40-n)
    for i=1,n do
        local a=s.shots[i]
        assert(a.age==tick-(i-1)*12 and a.target==planned[i])
        assert(s.racks[2][i]==720-a.age and not s.loaded[2+i])
        if a.age==0 then
            local m=AC6Mesh.mounts[2+i]
            close(a.x,p.x+p.fx*m.z+p.rx*m.x+p.ux*m.y)
            close(a.y,p.y+p.fy*m.z+p.ry*m.x+p.uy*m.y)
            close(a.z,p.z+p.fz*m.z+p.rz*m.x+p.uz*m.y)
            assert(not a.lit and a.samples==0)
        end
    end
end
assert(s.mode==1 and s.mountMask==3)
w.reset(p)
s=p.weapons
s.mode=2
advance(64)
w.step(p,{launch=2},b)
assert(#s.queue==3)
w.respawn(p)
advance(48)
assert(#p.weapons.shots==0 and p.weapons.mountMask==63)
print("XMA4 releases at 0/12/24/36 ticks, independent stations, switch and reset passed")

-- Fly straight from the actual spawn. The reduced turn rate should still
-- permit a hit on the incoming crossing fighter, without scripted damage.
for mode=1,2 do
    b.reset(p)
    p.score=0
    w.reset(p)
    s=p.weapons
    for i=1,1200 do
        if i==90 then w.press(p,{},tostring(mode)) end
        assert(not b.step(p,{},1/120))
        w.step(p,{launch=i==190 and mode or nil},b)
        if i==190 then assert(s.shots[1].target==s.selected) end
    end
    assert(s.targets[17].health==0 and p.score>=200)
end
print("Both launch modes can hit the opening crossing patrol")
""")
