"""Regression test for local input, HUD, ammo, score and projectile sweeps."""
from pathlib import Path
exec(Path('tools/check.py').read_text().split("snap('launch')")[0])
lua.execute('dofile("tools/training.lua") OnRestart() run(1)')
lua.execute("""
local step=AC6Weapons.step
function AC6Weapons.step(p,k,scene)
    pilot=p
    step(p,k,scene)
end
function tap(name)
    assert(OnKey(name,true))
    assert(OnKey(name,false))
    run(2)
end
local function count(s,kind)
    local n=0
    for _,a in ipairs(s.shots) do if a.kind==kind then n=n+1 end end
    return n
end
local function fresh()
    OnRestart() run(22)
    return pilot.weapons
end
local function shown(name)
    local n=0
    for _,o in pairs(controls) do
        if name=="target" then
            if o.show and o.file=="./media/solid.png" and o.color[1]==0 and o.color[2]==255
                and o.color[3]==0 and o.size.x>o.size.y then n=n+.5 end
        elseif o.show and o.file=='./media/hud_w_'..name..'.png' then n=n+1 end
    end
    return n
end
run(2)
local s=pilot.weapons
assert(OnKey("M",true) and OnKey("B",true))
assert(s.remaining==2 and not s.awaitingRetreat and #s.salvo==0)
assert(shown("tgt")==2 and shown("b52")==1 and shown("mir")==0)
assert(shown("target")==4 and shown("lock")==0)
tap("space")
assert(not s.shots[1].target,"prelock should fire straight")
s=fresh()
assert(shown("lock")==1 and shown("special")==0 and s.selected==s.targets[1])
local start=pilot.x
OnKey("X",true) OnKey("X",true) run(2)
assert(pilot.x>start and pilot.x-start<9 and s==pilot.weapons)
assert(s.selected==s.targets[3] and #s.salvo==0 and shown("target")>0)
run(16) OnKey("X",false)
assert(s.selected==s.targets[3])
tap("x") run(16)
assert(s.salvo[1]==s.targets[2] and #s.salvo==1)
tap("space")
assert(s.shots[1].target==s.targets[2])
run(240)
assert(s.targets[2].health==0,"progressive turn should reach the nearby fighter")
assert(pilot.score==200 and s.remaining==2 and not s.awaitingRetreat)
assert(AC6Finale.results(s).types[1]==1)
s=fresh()
tap("space") run(178)
assert(s.targets[1].health==1 and pilot.score==0 and s.remaining==2)
assert(not s.summary)
tap("space") run(178)
assert(s.remaining==1 and pilot.score==200 and active("hud_w_kill"))
run(16) assert(s.selected==s.targets[3] and #s.salvo==1)
assert(AC6Weapons.damage(pilot,s.targets[3],4,"player")) run(55)
assert(s.awaitingRetreat and s.remaining==0 and pilot.score==400 and not s.grade)
assert(s.targets[2].health>0 and s.targets[4].health>0)
run(126)
assert(active("hud_simple_retreat") and not active("hud_w_clear") and not active("hud_w_rank_b") and shown("tgt")==0)
AC6Bay.reset(pilot) AC6Weapons.respawn(pilot) run(20)
assert(pilot.weapons.awaitingRetreat and pilot.weapons.targets[1].health<=0 and pilot.score==400)
assert(AC6Weapons.damage(pilot,pilot.weapons.targets[2],3,"player")) run(129)
assert(pilot.score==600 and pilot.weapons.awaitingRetreat and not pilot.weapons.grade)
s=fresh()
assert(s.mode==1 and s.racks[1].ammo==99 and s.racks[2].ammo==40)
assert(active("hud_w_mssl") and active("hud_w_ready"))
OnKey("Tab",true) OnKey("Tab",true) run(2)
assert(s.mode==2 and active("hud_w_xma4"))
OnKey("Tab",false) tap("1") assert(s.mode==1)
tap("2") assert(s.mode==2)
run(18) assert(shown("special")==1 and shown("secondary")==3 and shown("lock")==0)
tap("x") assert(#s.salvo==0 and active("hud_w_primary") and not active("hud_w_secondary"))
run(14) assert(#s.salvo==3 and s.selected.locked)
run(15) assert(#s.salvo==4 and s.salvo[1]==s.targets[3])
for _,o in ipairs(s.targets) do
    assert(o.locked==(o==s.selected) and o.secondary==(o~=s.selected))
end
-- Four five-digit ranges, three ammo counts, DMG and just one model.
do
    local d=AC6Draw
    local old=d.sprite
    local digits=0
    d.sprite=function(id) if id>=220 and id<=229 then digits=digits+1 end end
    AC6Weapons.hud(pilot,AC6Camera.view(pilot,3))
    d.sprite=old
    assert(digits==20+12+3,"four ranges, ammunition and live damage")
    assert(shown("b52")+shown("mir")==1,"only show primary aircraft model")
end
tap("Space")
assert(count(s,2)==1 and #s.queue==3)
run(30)
assert(count(s,2)==4 and s.racks[2].ammo==36 and active("hud_w_empty"))
local locked={}
for _,a in ipairs(s.shots) do
    assert(a.target and not locked[a.target]) locked[a.target]=true
end
tap("mouse right") assert(s.racks[2].ammo==36)
run(130)
assert(pilot.score==200 and not s.awaitingRetreat)
for _,o in ipairs(s.targets) do AC6Weapons.damage(pilot,o,4,"ally") end
assert(pilot.score==800 and s.awaitingRetreat and not s.grade)
local record=AC6Finale.results(s)
assert(record.types[2]==1 and record.points==200 and record.own==1 and record.team==3)
local model,row=next(record.tally)
assert(row.n==1 and row.value==200 and not next(record.tally,model))
run(340)
assert(s.racks[2][1]==0 and active("hud_w_ready"))
s=fresh()
local score=pilot.score
tap("mouse right") tap("space") tap("space")
assert(count(s,1)==2 and s.racks[1].ammo==97)
run(241)
assert(pilot.score==score+200 and s.racks[1][2]==0)
s=fresh()
score=pilot.score
tap("mouse left")
assert(count(s,0)==1 and active("hud_w_spark"))
run(19)
assert(count(s,0)==1 and s.shots[1].travel>310 and not active("hud_w_spark"))
run(22)
assert(s.targets[1].health==2 and active("hud_w_hit"))
s=fresh()
tap("mouse left")
OnKey("left mouse",true)
run(98)
assert(s.gunAmmo==786 and count(s,0)==12 and pilot.score==score+200)
assert(AC6Finale.results(s).types[0]==1)
assert(s.racks[1].ammo==99 and s.racks[2].ammo==40)
OnKey("left mouse",false)
run(210)
assert(#s.shots==0)
s=fresh()
tap("2") s.racks[2].ammo=2 run(17)
assert(shown("special")==1 and shown("secondary")==1 and shown("target")==2)
tap("spacebar") run(10)
assert(count(s,2)==2 and s.racks[2].ammo==0)
tap("right mouse")
assert(count(s,2)==2 and s.racks[2].ammo==0)
tap("V") assert(active("cockpit") and active("hud_w_xma4"))
tap("V") assert(active("hud_full") and active("hud_w_xma4"))
tap("V") assert(active("hud_simple") and active("hud_w_xma4"))
OnKey("c",true) run(20) assert(active("hud_w_xma4") and active("hud_simple") and not active("hud_orbit"))
OnKey("c",false) run(22)
s=fresh()
for _,o in ipairs(s.targets) do o.health=0 end
tap("2") tap(" ")
assert(count(s,2)==1 and not s.shots[1].target)
paused=true run(40) paused=false
assert(s.shots[1].age<=6)
tap("x") assert(#pilot.weapons.shots==1 and not s.selected)
assert(AC6Bay.shot(1700,90,-42,0,0,80)<1)
assert(AC6Bay.shot(4350,90,-42,0,0,80)==1)
assert(AC6Bay.shot(2100,8,900,0,-10,0)<1)
assert(AC6Islands.shot(-660,75,720,0,0,1040)<1)
s=fresh()
tap("mouse right")
assert(s.racks[1].ammo==98)
OnKey("f",true) OnKey("f",false) run(1)
assert(locked and pilot.weapons==s and s.racks[1].ammo==98)
s=fresh()
OnKey("mouse left",true)
local peak=0
for i=1,600 do
    if i%30==1 then tap("tab") tap("space") end
    run(1)
    peak=math.max(peak,#pilot.weapons.shots)
end
OnKey("mouse left",false)
assert(peak<=38 and active(pilot.weapons.awaitingRetreat and "hud_simple_retreat" or "hud_simple"))
-- Manual selection stays attached to one airframe, including behind the pilot.
do
    local w,p=AC6Weapons,{score=0}
    AC6Bay.reset(p) w.reset(p)
    local state=p.weapons
    local function advance()
        for i=1,32 do w.step(p,{},AC6Bay) end
    end
    advance()
    local first=state.selected
    p.fx,p.fz,p.rx,p.rz=-p.fx,-p.fz,-p.rx,-p.rz
    advance()
    assert(state.selected==first and not first.locked)
    local d=AC6Draw
    local tri,sprite=d.tri,d.sprite
    d.sprite=function() end
    local count=0
    d.tri=function(x,y,bx,by,cx,cy)
        count=count+1
        assert(x<d.cx and y>d.cy and x<(bx+cx)*.5 and y>(by+cy)*.5)
    end
    local cam={x=first.x+150,y=first.y+75,z=first.z+25,fx=0,fy=0,fz=1,
        rx=1,ry=0,rz=0,ux=0,uy=1,uz=0}
    w.hud(p,cam)
    assert(count==1,"single bearing, behind-left")
    d.tri,d.sprite=tri,sprite
    w.press(p,{},"2") advance()
    assert(state.selected==first and not first.locked and #state.salvo==0)
    state.camera=p
    w.press(p,{},"x") advance()
    assert(state.selected==first and not first.locked,"X must reject behind-camera targets")
    p.y=23000 advance()
    assert(state.selected==first and #state.salvo==0)
    state.racks[1].ammo=0
    w.press(p,{},"1") advance()
    assert(state.selected==first and #state.salvo==0 and not first.locked)
end
-- The real update loop must use the normal death path at the boundary.
s=fresh()
tap("space") tap("space") run(188)
assert(pilot.score==200)
pilot.x=AC6Bay.bounds.east-.01
run(2)
assert(AC6Crash.active and pilot.weapons==s and pilot.score==200)
run(230)
tap("enter")
assert(not AC6Crash.active and pilot.weapons~=s and pilot.x< -3300 and pilot.score==0)
assert(pilot.weapons.remaining==2 and pilot.weapons.racks[1].ammo==99)
-- Delayed guidance, acceleration, bounded angular step and normalised heading.
for mode=1,2 do
    local p={score=0}
    AC6Bay.reset(p) AC6Weapons.reset(p)
    local w=AC6Weapons
    local state=p.weapons
    state.mode=mode
    w.press(p,{},"x")
    for i=1,32 do w.step(p,{},AC6Bay) end
    state.targets[1].health=0 -- keep the straight flight path unobstructed
    local t=state.targets[3]
    w.step(p,{launch=mode},AC6Bay)
    local a=state.shots[1]
    assert(a.target==state.targets[3])
    -- Move the target clear after release to inspect the entire turn ramp.
    t.x,t.y,t.z=p.x+5*(t.x-p.x),p.y+5*(t.y-p.y),p.z+5*(t.z-p.z)
    local freeze=mode==1 and 0 or 60
    local full=mode==1 and 120 or 240
    local ignite=mode==1 and 0 or 24
    assert(a.age==0 and a.authority==0 and a.lit==(mode==1))
    local lateral=mode==1 and 420 or 360
    local rate=mode==1 and .91 or .79
    for i=1,540 do
        local u,v,z,speed=a.fx,a.fy,a.fz,a.speed
        w.step(p,{},AC6Bay)
        assert(a.speed>=speed and a.speed<=a.top)
        local ramp=math.min(1,math.max(0,(i-freeze)/(full-freeze)))
        assert(math.abs(a.authority-ramp)<1e-9)
        assert(a.lit==(i>=ignite))
        if i<=ignite then assert(a.speed==speed) else assert(a.speed>speed or a.speed==a.top) end
        if i==ignite+120 then assert(a.speed<320,"first second of thrust too fast") end
        if i<=freeze then assert(a.fx==p.fx and a.fy==p.fy and a.fz==p.fz)
        elseif i==freeze+1 then assert(a.fy>0) end
        local dot=u*a.fx+v*a.fy+z*a.fz
        assert(dot>=math.cos(ramp*math.min(rate,lateral/a.speed)/120)-1e-9)
        assert(math.abs(a.fx^2+a.fy^2+a.fz^2-1)<1e-8)
    end
    assert(a.top==1500 and a.speed>1100 and a.speed<a.top)
end
print("Weapon HUD, input, cooldowns, bounds, obstacles, impacts and scoring passed. Peak shots",peak)
""")
