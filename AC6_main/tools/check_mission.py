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
local initial=#s.targets
assert(initial==36 and s.remaining==12)
-- Fixed contacts in the original tactical image and the separate
-- north-up overview crop. Check the independent capture, not the fit.
checkPoint(s.friends[5],73,216)
checkPoint(s.friends[11],306,83)
checkPoint(s.friends[16],456,187)
checkPoint(s.friends[17],230,210)
local function overview(o,u,v,tolerance)
    local x,z=AC6Region.fromOverview(u,v-5)
    assert(math.abs(o.x-x)<=tolerance*200 and math.abs(o.z-z)<=tolerance*200)
end
overview(p,252,269,1)
overview(s.friends[5],194,256,3)
overview(s.friends[9],234,232,5)
overview(s.friends[11],266,217,5)
overview(s.friends[15],309,245,6)
assert(math.abs(s.targets[1].x-27434)<1 and math.abs(s.targets[1].z-21412)<1)
for i=1,18 do
    local o=s.targets[i]
    assert(AC6Region.inside(o.x,o.z))
end
local groups={air=0,base=0,ship=0}
for _,o in ipairs(s.friends) do
    groups[o.kind]=groups[o.kind]+1
    if o.kind~="air" then assert(b.isLand(o.x,o.z)==(o.kind=="base")) end
    assert(AC6Region.inside(o.x,o.z))
end
assert(groups.air==13 and groups.ship==4 and groups.base==12)
assert(s.friends[s.wingman].callsign=="Garuda2")
local flights={0,0,0}
local totals={b52=3,ac130=4,ah64=2,f4e=4,mir=4,f16=1}
local delayed=0
for i,o in ipairs(s.targets) do
    if o.unmarked then delayed=delayed+1
    else totals[o.model]=totals[o.model]-1 end
    if o.flight then
        assert(o.unmarked)
        flights[o.flight]=flights[o.flight]+1
    end
end
assert(delayed==18)
for _,count in ipairs(flights) do assert(count==4) end
for _,count in pairs(totals) do assert(count==0) end
local contact=s.targets[19]
local startZ=contact.z
for i=8,9 do
    local h=s.targets[i]
    assert(h.model=="ah64" and h.required and s.friends[h.base].kind=="base")
end
advance(4560)
for i=8,9 do
    local f=s.friends[s.targets[i].base]
    assert(f.health<30 and f.health>0,"no ground attacks")
end
assert(contact.z~=startZ and not contact.visible and contact.unmarked)
for i,o in ipairs(s.targets) do
    assert(o.id==i and AC6Region.inside(o.x,o.z))
end
checkPoint(s.targets[32],276-8,210+8)
local x=s.targets[32].x
local groundHealth=s.friends[s.targets[8].base].health
w.respawn(p)
s=p.weapons
assert(s.tick==4560 and #s.targets==initial and s.targets[32].x==x)
assert(s.friends[s.targets[8].base].health==groundHealth)
local late=s.targets[32]
advance(239)
assert(late.x>x and late.physical and late.unmarked and not late.visible and not late.ahead)
advance(1)
assert(s.targets[32]==late and not late.unmarked and late.visible and #s.targets==initial)
for _,o in ipairs(s.targets) do assert(not o.unmarked) end
print("M01 charts, patrols, fleet, delayed contacts and respawn passed")

p.score=0
w.reset(p)
s=p.weapons
for _,o in ipairs(s.targets) do if o.required and not o.unmarked then w.damage(p,o,4,"player") end end
assert(not s.awaitingRetreat and s.remaining==3)
advance(400)
w.respawn(p)
s=p.weapons
assert(s.remaining==3 and s.targets[32].unmarked and s.tick==400)
advance(4400)
for i=1,initial do local o=s.targets[i] if o.required then w.damage(p,o,4,"player") end end
for wave,model in ipairs({"f18","rafale"}) do
    local last=initial+4*wave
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
local incidental=0
for _,o in ipairs(s.targets) do
    if not o.required and o.health==0 then incidental=incidental+1 end
end
assert(s.awaitingRetreat and not s.grade and s.objectives==20)
assert(p.score==200*(s.objectives+incidental))
for _,o in ipairs(s.targets) do w.damage(p,o,4,"player") end
assert(s.awaitingRetreat and not s.grade and p.score==200*(initial+8))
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
        o.x,o.y,o.z=p.x+1800*math.sin(angle),p.y,p.z+1800*math.cos(angle)
        advance(40)
        assert(s.selected==o and o.locked==(offset<=0))
    end
end
print("Cone edges, independent designation and F-16 loadout passed")

-- Four contacts must be within 22000 feet to exercise staggered rails.
-- The opening raid now has fewer than four inside the cone.
local function fourContacts()
    w.reset(p)
    s=p.weapons
    for i=1,4 do
        local o=s.targets[i]
        o.vx,o.vz=0,0
        local angle=math.rad(p.heading+i*3)
        o.x,o.y,o.z=p.x+3800*math.sin(angle),p.y,p.z+3800*math.cos(angle)
    end
    w.press(p,{},"2")
    advance(64)
end
fourContacts()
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
fourContacts()
w.step(p,{launch=2},b)
assert(#s.queue==3)
w.respawn(p)
advance(48)
assert(#p.weapons.shots==0 and p.weapons.mountMask==63)
print("XMA4 releases at 0/12/24/36 ticks, independent stations, switch and reset passed")

-- Only surplus rounds can refill a station. Check every partial magazine,
-- including the last two XMA4 rounds and the gap between release ticks.
for stock=0,8 do
    fourContacts()
    local rack=s.racks[2]
    rack.ammo=stock
    w.syncMounts(s)
    for tick=0,760 do
        w.step(p,{launch=tick==0 and 2 or nil},b)
        local loaded,loading=0,0
        for j=1,4 do
            if s.loaded[j+2] then loaded=loaded+1 end
            if rack[j]>0 then loading=loading+1 end
            assert(s.loaded[j+2]==(rack[j]==0))
        end
        assert(loaded+loading==math.min(4,rack.ammo))
        if tick==40 then
            assert(rack.ammo==math.max(0,stock-4) and loading==rack.ammo)
        elseif tick==360 then
            local d=AC6Draw
            d.begin() w.hud(p,AC6Camera.view(p,1)) d.finish()
            local bars=0
            local k=math.min(d.h/1080,d.w/1580)
            for _,c in pairs(controls) do
                if c.show and c.file=="./media/solid.png" and c.pos.y>d.h-255*k
                    and c.size.x==math.floor(4*k+.5) and c.size.y>20*k then bars=bars+1 end
            end
            assert(bars==loading,"wrong number of XMA4 reload indicators")
        elseif tick==760 then
            assert(loaded==rack.ammo and loading==0)
        end
    end
end
print("All partial XMA4 loadouts reserve only the actual remaining rounds")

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
    assert(s.targets[16].health==0 and p.score>=200)
end
print("Both launch modes can hit the opening crossing patrol")
""")
