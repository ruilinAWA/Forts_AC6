"""Run with Lua 5.1 from the AC6 directory. No Forts game process required."""
from pathlib import Path
exec(Path('tools/check.py').read_text().split("snap('launch')")[0])
lua.execute('dofile("tools/training.lua") OnRestart() run(1)')
lua.execute("""
local w,d=AC6Weapons,AC6Draw
local step=w.step
function w.step(p,k,scene)
    pilot=p
    step(p,k,scene)
end
local function tap(k)
    assert(OnKey(k,true)) assert(OnKey(k,false)) run(2)
end
run(20)
local s=pilot.weapons
assert(active("hud_r_scope") and active("hud_r_mission") and active("hud_r_charge"))
assert(active("hud_r_standby") and active("hud_r_destroyed"))
local function tactical()
    for _,c in pairs(controls) do
        if c.show and c.color and c.color[4]==222 and c.color[1]==1 and c.color[2]==12 then return c end
    end
    error("tactical chart missing")
end
local function meter(value,full,last,r,g,b)
    s.charge=value
    d.begin() AC6Radar.hud(pilot) d.finish()
    local base=active("hud_r_charge")
    local cells={}
    for _,o in pairs(controls) do
        if o.show and o.file=="./media/solid.png" and o.color[4]==142 and o.pos.y>base.pos.y
            and o.pos.y<base.pos.y+base.size.y then
            assert(o.color[1]==r and o.color[2]==g and o.color[3]==b)
            cells[#cells+1]=o.size.x
        end
    end
    table.sort(cells)
    assert(#cells==full+(last>0 and 1 or 0))
    if last>0 then assert(math.abs(cells[1]-54*last*base.size.x/290)<1) end
end
meter(.4,0,.4,45,236,92)
meter(1.7,1,.7,255,239,49)
meter(3.3,3,.3,25,229,255)
meter(5,5,0,54,255,113)
local credit={charge=0}
for j=1,5 do AC6Orders.credit(credit,{model="f16"},false) end
assert(credit.charge==1)
for j=1,100 do AC6Orders.credit(credit,{model="mir"},true) end
assert(credit.charge==5)
s.charge=0 run(2)
local small=active("hud_r_scope").size.x
do
    local friends,targets,selected=s.friends,s.targets,s.selected
    s.selected=nil
    s.friends={{kind="base",x=pilot.x+350,z=pilot.z+50},{kind="ship",x=pilot.x-350,z=pilot.z}}
    s.targets={{kind="ground",x=pilot.x,z=pilot.z+300,health=1}}
    for mode=1,3 do
        s.radar=mode
        d.begin() AC6Radar.hud(pilot,false,2) d.finish()
        local k=math.min(d.h/1080,d.w/1720)*({1,1.12,.58})[mode]
        local land=math.floor((mode==1 and 9 or 12)*k+.5)
        local ship=math.floor(12*k+.5)
        local allied,hostile={},{}
        for _,o in pairs(controls) do
            if o.show and o.file=="./media/solid.png" and o.size.x==o.size.y then
                if o.color[1]==89 and o.color[2]==192 then allied[#allied+1]=o.size.x end
                if o.color[1]==47 and o.color[2]==240 then hostile[#hostile+1]=o.size.x end
            end
        end
        table.sort(allied)
        assert(#allied==2 and allied[1]==land and allied[2]==ship)
        assert(#hostile==1 and hostile[1]==land)
    end
    s.friends,s.targets,s.selected,s.radar=friends,targets,selected,1
end
OnKey("R",true) OnKey("R",true) run(3)
assert(s.radar==2 and tactical().size.x>small)
OnKey("R",false)
tap("R") assert(s.radar==3 and active("hud_r_overview"))
tap("R") assert(s.radar==1 and active("hud_r_scope"))
tap("v") assert(active("hud_r_scope"))
tap("v") assert(active("hud_r_scope"))
tap("v")
local a=s.targets[1]
assert(w.damage(pilot,a,4,"player") and not w.damage(pilot,a,3,"ally"))
assert(pilot.score==200 and s.charge==.4 and not s.feed[1].ally)
assert(not w.damage(pilot,s.targets[2],1,"player"))
assert(w.damage(pilot,s.targets[2],2,"ally"))
s.friends={{x=pilot.x+100,z=pilot.z+400,vx=40,vz=0}}
s.wing="cover"
run(2)
local player,ally=active("hud_r_b52"),active("hud_r_mir")
assert(player.color[2]>player.color[3] and ally.color[3]>ally.color[2])
assert(active("hud_r_cover") and s.charge==.45 and #s.feed==2 and pilot.score==400)
assert(ally.pos.y<player.pos.y)
tap("r")
AC6Bay.reset(pilot) w.respawn(pilot)
s=pilot.weapons
assert(s.radar==2 and s.charge==.45 and #s.feed==2)
assert(not w.damage(pilot,a,3,"ally"))
run(425) assert(#s.feed==0 and s.charge==.45 and not active("hud_r_mir"))
OnRestart() run(20)
s=pilot.weapons
assert(s.radar==1 and s.charge==0 and pilot.score==0)
for _,id in ipairs({3,2,4,1}) do
    tap("X")
    assert(s.selected.id==id,"wrong nearest unused target")
end
print("Radar cycle, score, charge, kill sources, lifecycle and switch history passed")
do
    local training=AC6Mission
    dofile('scripts/mission01.lua')
    local p={score=0}
    AC6Bay.reset(p) w.reset(p)
    local s=p.weapons
    local clear={shot=function() return 1 end}
    -- Exercise the real rack and AH-64 launch paths, then isolate the view.
    w.step(p,{tap=true,launch=1},clear)
    w.step(p,{launch=2},clear)
    assert(#s.shots==3)
    local h=s.targets[8]
    assert(h.model=="ah64")
    s.tick=h.offset
    AC6Mission.attack(h,s,clear)
    assert(#s.enemyMissiles==1)
    local a=s.enemyMissiles[1]
    local function render(mode)
        s.radar=mode
        d.begin() AC6Radar.hud(p) d.finish()
        local white,green=0,0
        local map=mode==2 and tactical() or active(mode==1 and "hud_r_scope_wide" or "hud_r_overview")
        assert(map)
        for _,o in pairs(controls) do
            if o.show and o.file and o.file:find("/hud_r_missile") then
                local c=o.color
                if c[1]==255 and c[2]==255 and c[3]==255 then white=white+1
                else assert(c[2]>c[1] and c[2]>c[3]) green=green+1 end
                assert(o.pos.x>=map.pos.x and o.pos.y>=map.pos.y)
                assert(o.pos.x+o.size.x<=map.pos.x+map.size.x and o.pos.y+o.size.y<=map.pos.y+map.size.y)
            end
        end
        assert(white==2 and green==(mode==1 and 0 or #s.enemyMissiles))
    end
    for mode=1,3 do
        render(mode)
        s.airMissiles={{x=p.x+80,z=p.z+50,dx=1,dz=0,ally=true}}
        p.squad={{x=p.x+40,z=p.z+50,vx=1,vz=0,weapons={shots={{x=p.x+120,z=p.z+40,fx=0,fz=1,kind=1}}}}}
        p.client=0
        d.begin() AC6Radar.hud(p) d.finish()
        local blue=0
        for _,o in pairs(controls) do
            if o.show and o.file and o.file:find("/hud_r_missile") and o.color[3]>o.color[2] then blue=blue+1 end
        end
        assert(blue==2)
        p.squad,p.client,s.airMissiles=nil,nil,{}
    end
    local x,z=p.x,p.z
    s.radar=2
    for _,shift in ipairs({0,9900,10100,22000,-19000}) do
        p.x,p.z=x+shift,z-shift*.45
        d.begin() AC6Radar.hud(p) d.finish()
        local panel=tactical()
        local centered=false
        for _,c in pairs(controls) do
            if c.show and c.file and c.file:find("hud_r_jet") and c.color[1]==255 and c.color[2]==255 and c.size.x==math.floor(18*panel.size.x/516+.5) then
                assert(math.abs(c.pos.x+c.size.x*.5-panel.pos.x-panel.size.x*.5)<=1)
                assert(math.abs(c.pos.y+c.size.y*.5-panel.pos.y-panel.size.y*.5)<=1)
                centered=true
            end
        end
        assert(centered)
    end
    p.x,p.z=x,z
    print("Tactical chart stays centered across former sheet edges")
    s.tick=s.tick+a.duration/2 AC6Mission.updateMissiles(s)
    assert(math.abs(a.x-a.ox-.5*a.dx)<.00001 and math.abs(a.z-a.oz-.5*a.dz)<.00001)
    s.tick=s.tick+a.duration/2 AC6Mission.updateMissiles(s)
    assert(#s.enemyMissiles==0)
    s.shots[1].fx,s.shots[1].fz=0,1
    s.shots[3].fx,s.shots[3].fz=0,1
    p.heading=90
    render(1) assert(active("hud_r_missile9"))
    render(2) assert(active("hud_r_missile0"))
    w.respawn(p)
    assert(#p.weapons.shots==0 and #p.weapons.enemyMissiles==0)
    AC6Mission=training
    print("Player/hostile missile contacts, cannon exclusion, orientation, map edges and lifetime passed")
end

-- Feed X a camera facing +Z with targets deliberately in a different
-- distance order in world space, at the reticle and at true screen centre.
local p={score=0}
AC6Flight.reset(p)
w.reset(p)
s=p.weapons
local scene={shot=function() return 1 end}
local function place(i,u,v,dist)
    local t=s.targets[i]
    t.x,t.y,t.z=u*d.h*dist/d.focal,p.y+((d.cy-d.h*.5)-v*d.h)*dist/d.focal,dist
    t.vx,t.vz=0,0
end
local function advance(n)
    for i=1,n do w.step(p,{},scene) end
end
local function cycle()
    w.press(p,{},"x") advance(1)
end
place(1,0,0,600)
place(2,0,-.035,450)
place(3,0,.005,1900)
place(4,.95,0,1100)
advance(28) assert(s.selected.id==1)
cycle() assert(s.selected.id==3)
cycle() assert(s.selected.id==2)
cycle() assert(s.selected.id==1)
place(2,0,0,-500)
place(3,0,0,33000)
cycle() assert(s.selected.id==1)
place(4,.7,0,11000)
cycle() assert(s.selected.id==4 and s.selected.visible and not s.selected.inRange and not s.selected.locked)
-- In-range auxiliaries cannot acquire when the primary is out of range.
w.press(p,{},"2")
place(4,0,0,(w.rangeFeet[2]+1)*.3048) advance(60)
assert(s.selected.id==4 and #s.salvo==0 and not s.targets[1].secondary)
place(4,0,0,950)
advance(4) assert(#s.salvo==0 and not s.targets[1].secondary)
advance(28) assert(#s.salvo==2 and s.salvo[1]==s.selected and s.targets[1].secondary)
place(4,0,0,(w.rangeFeet[2]+1)*.3048) advance(8)
assert(#s.salvo==0 and not s.targets[1].secondary)
print("True centre, full-screen selection, distance independence and primary lock gating passed")
-- A distant target at the HUD edge is selectable before reaching MSSL range.
w.reset(p) s=p.weapons
place(1,0,0,2000) place(2,.7,0,12500)
place(3,0,0,-1000) place(4,0,0,-900)
advance(32) cycle() advance(40)
assert(s.selected.id==2 and not s.selected.locked)
place(2,.7,0,4000*.3048) advance(40)
assert(s.selected.id==2 and s.selected.locked)
-- Reverse both table and range order. Mix pitch and yaw, and put a
-- seventh contact right on the nose but outside the weapon envelope.
w.reset(p) s=p.weapons
for i=5,7 do s.targets[i]={id=i,health=3,kind="air"} end
local function at(i,angle,range,vertical)
    local t=s.targets[i]
    range=range*.3048
    local h=math.rad(angle)
    t.x=vertical and 0 or range*math.sin(h)
    t.y=p.y+(vertical and range*math.sin(h) or 0)
    t.z=range*math.cos(h)
    t.vx,t.vz=0,0
end
for i=1,6 do at(i,7-i,3000*i,i%2==0) end
at(7,0,w.rangeFeet[2]+500)
w.press(p,{},"2") advance(70)
for j=1,4 do assert(s.salvo[j].id==7-j) end
for i=1,6 do at(i,7-i,3000*(7-i),i%2==0) end
advance(70)
for j=1,4 do assert(s.salvo[j].id==7-j) end
at(1,1.5,21000,false)
advance(36)
assert(s.salvo[1].id==6 and s.salvo[2].id==1 and not s.targets[3].secondary)
cycle() advance(60)
assert(s.manual and s.selected.id==7 and #s.salvo==0)
at(7,9,18000,false) advance(64)
assert(s.salvo[1].id==7 and s.salvo[2].id==6 and s.salvo[3].id==1 and s.salvo[4].id==5)
print("MSSL preselection and XMA4 angular priority, range reversal and manual primary passed")
""")
