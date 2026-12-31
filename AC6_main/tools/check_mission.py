"""Run M01 at the normal 120 Hz physics rate, with no Forts process."""
from pathlib import Path
import os, sys
fixture=Path("tools/check.py").read_text().split("tex={}")[0]
if "--release" in sys.argv: os.chdir("../.build/AC6_main")
exec(fixture)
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
for i=1,4 do
    local lead,second=s.friends[i],s.friends[20+i]
    assert(second.formation==lead.formation)
    close(lead.x-second.x,115) close(lead.y-second.y,20) close(lead.z-second.z,115)
end
local initial=#s.targets
assert(initial==43 and s.remaining==15)
local sea={}
for i=38,43 do
    local o=s.targets[i]
    assert(not o.required and not o.unmarked and o.kind=="air")
    assert(o.z<s.friends[20].z-4000 and not b.isLand(o.x,o.z))
    sea[o.formation]=(sea[o.formation] or 0)+1
end
assert(sea[33]==4 and sea[34]==1 and sea[35]==1)
-- Count by local chart position, including contacts beyond the north
-- edge that would be pinned to it. An isolated aircraft has 1.8 km clear.
local function distribution(left,middle,right,minimum)
    local n={0,0,0}
    local singles=0
    for _,o in ipairs(s.targets) do
        if not o.unmarked and o.health>0 and o.kind=="air" then
            local u,v=(o.x-m.centreX)/64+258,(m.centreZ-o.z)/64+258
            if v<130 then
                local j=u<172 and 1 or u<344 and 2 or 3
                n[j]=n[j]+1
            elseif u>100 and u<415 and v>135 and v<382 then
                local isolated=true
                for _,t in ipairs(s.targets) do
                    if t~=o and not t.unmarked and t.health>0 and (t.x-o.x)^2+(t.z-o.z)^2<=1800^2 then
                        isolated=false break
                    end
                end
                if isolated then singles=singles+1 end
            end
        end
    end
    assert(n[1]<=left and n[2]<=middle and n[3]<=right and singles>=minimum)
end
distribution(1,4,2,6)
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
checkPoint(s.targets[1],401,176)
checkPoint(s.targets[2],408,224)
checkPoint(s.targets[4],154,206)
checkPoint(s.targets[6],414,253)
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
assert(groups.air==13 and groups.ship==14 and groups.base==114)
assert(s.friends[s.wingman].callsign=="Garuda2")
local function formations(rows,required)
    local ids,n={},0
    for _,o in ipairs(rows) do
        assert(o.formation)
        if (not required or o.required) and not ids[o.formation] then
            ids[o.formation]=true n=n+1
        end
    end
    return n
end
assert(formations(s.friends)==22 and formations(s.targets)==27 and formations(s.targets,true)==8)
local delayed,escorts,bombers,cargo=0,0,0,0
local carriers={}
for i,o in ipairs(s.targets) do
    if o.unmarked then
        delayed=delayed+1
        if o.required then
            assert(o.model=="b52")
            bombers=bombers+1
        elseif o.model=="c17" then
            carriers[#carriers+1]=i
            cargo=cargo+o.cargo
        else
            assert(o.area=="north" and o.member)
            escorts=escorts+1
        end
    end
end
assert(delayed==16 and escorts==2 and bombers==6 and #carriers==8 and cargo==8)
local contact=s.targets[19]
local startZ=contact.z
for i=8,9 do
    local h=s.targets[i]
    assert(h.model=="ah64" and h.required and s.friends[h.base].kind=="base")
end
advance(3360)
for i=8,9 do
    local f=s.friends[s.targets[i].base]
    assert(f.health<30 and f.health>0,"no ground attacks")
end
assert(contact.z~=startZ and not contact.visible and contact.unmarked)
for i,o in ipairs(s.targets) do
    assert(o.id==i and (o.unmarked or AC6Region.inside(o.x,o.z)))
end
checkPoint(s.targets[22],292-2*s.targets[22].vx/64,187+2*s.targets[22].vz/64)
local x=s.targets[22].x
local groundHealth=s.friends[s.targets[8].base].health
w.respawn(p)
s=p.weapons
assert(s.tick==3360 and #s.targets==initial and s.targets[22].x==x)
assert(s.friends[s.targets[8].base].health==groundHealth)
local late=s.targets[22]
advance(239)
assert(late.x<x and not late.physical and late.unmarked and not late.visible and not late.ahead)
advance(1)
checkPoint(late,292,187)
assert(s.targets[22]==late and not late.unmarked and late.visible and #s.targets==initial)
for _,o in ipairs(s.targets) do assert(not o.unmarked and AC6Region.inside(o.x,o.z),o.id) end
distribution(1,4,10,4)
-- Check all three inbound groups are inside the tactical sheet as
-- aircraft, without pinned edge dots or extra columns over the sea.
local flights={0,0,0}
for _,id in ipairs(carriers) do
    local o=s.targets[id]
    local u,v=(o.x-m.centreX)/64+258,(m.centreZ-o.z)/64+258
    assert(u>370 and u<507 and v>9-1e-6 and v<24 and o.vz<0)
    local j=u<400 and 1 or u<470 and 2 or 3
    flights[j]=flights[j]+1
end
assert(flights[1]==3 and flights[2]==3 and flights[3]==2)
for _,o in ipairs(s.targets) do
    if sea[o.formation] then assert(not b.isLand(o.x,o.z))
    else assert((m.centreZ-o.z)/64+258<320,"unexpected southern flight") end
end
print("M01 charts, patrols, fleet, delayed contacts and respawn passed")

p.score=0
w.reset(p)
s=p.weapons
for _,o in ipairs(s.targets) do if o.required and not o.unmarked then w.damage(p,o,4,"player") end end
assert(not s.awaitingRetreat and s.remaining==6)
advance(400)
w.respawn(p)
s=p.weapons
assert(s.remaining==6 and s.targets[22].unmarked and s.tick==400)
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
assert(s.awaitingRetreat and not s.grade and s.objectives==23)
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
        advance(1)
        assert(o.ahead==(offset<=0) and not o.locked,"one-tick cone transition")
        advance(36)
        assert(s.selected==o and o.locked==(offset<=0))
    end
end
print("Cone edges, independent designation and F-16 loadout passed")

-- Four contacts must be within 8 km to exercise staggered rails.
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
local physical={4,3,6,5}
for tick=0,60 do
    if tick==4 then w.press(p,{},"1") end
    p.x=p.x+1
    w.step(p,{launch=(tick==0 or tick==2) and 2 or nil},b)
    local n=1+math.floor(tick/20)
    assert(#s.shots==n and #s.queue==4-n and s.racks[2].ammo==40-n)
    for i=1,n do
        local a=s.shots[i]
        assert(a.age==tick-(i-1)*20 and a.target==planned[i])
        assert(s.racks[2][i]==960-a.age and not s.loaded[physical[i]])
        if a.age==0 then
            local m=AC6Mesh.mounts[physical[i]]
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
print("XMA4 releases at 0/20/40/60 ticks, independent stations, switch and reset passed")

-- Only surplus rounds can refill a station. Check every partial magazine,
-- including the last two XMA4 rounds and the gap between release ticks.
for stock=0,8 do
    fourContacts()
    local rack=s.racks[2]
    rack.ammo=stock
    w.syncMounts(s)
    for tick=0,1020 do
        w.step(p,{launch=tick==0 and 2 or nil},b)
        local loaded,loading=0,0
        for j=1,4 do
            if s.loaded[physical[j]] then loaded=loaded+1 end
            if rack[j]>0 then loading=loading+1 end
            assert(s.loaded[physical[j]]==(rack[j]==0))
        end
        assert(loaded+loading==math.min(4,rack.ammo))
        if tick==60 then
            assert(rack.ammo==math.max(0,stock-4) and loading==rack.ammo)
        elseif tick==360 then
            local d=AC6Draw
            d.begin() w.hud(p,AC6Camera.view(p,1)) d.finish()
            local gauges={}
            for _,o in pairs(controls) do
                if o.show and o.file=="./media/hud_w_empty.png" then gauges[#gauges+1]=o end
            end
            assert(#gauges==4)
            table.sort(gauges,function(a,b) return a.pos.x<b.pos.x end)
            for i,icon in ipairs(gauges) do
                local fill=0
                for _,c in pairs(controls) do
                    if c.show and c.file and c.file:find("/hud_reload/mssl%d+%.png$")
                        and c.pos.x==icon.pos.x and c.pos.y==icon.pos.y then
                        assert(c.size.x==icon.size.x and c.size.y==icon.size.y)
                        local level=math.floor(48*(1-rack[i]/rack.delay)+.5)
                        assert(c.file=="./media/hud_reload/mssl"..level..".png")
                        fill=fill+1
                    end
                end
                assert(fill==(rack[i]>0 and 1 or 0),"wrong XMA4 station refilling at stock "..stock)
            end
        elseif tick==1020 then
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
