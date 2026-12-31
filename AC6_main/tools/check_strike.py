"""F-16C SP selection, CCIP, salvo timing, ground effects and replay isolation."""
from pathlib import Path
exec(Path("tools/check.py").read_text(encoding="utf8").split("snap('launch')")[0])

# Both stores share the ring. Check that its centre is opaque, centred
# between the middle four pixels and still changes colour with warnings.
for red in (False,True):
    with Image.open("media/hud_w_"+("alert_" if red else "")+"ccip.png") as im:
        assert im.size==(252,252)
        cx,cy=im.width//2,im.height//2
        for x in (cx-1,cx):
            for y in (cy-1,cy):
                r,g,b,a=im.getpixel((x,y))
                assert a>=230 and (r>g if red else g>r)
        assert im.getpixel((cx+12,cy))[3]==0

lua.execute("""
local W,M,H,R=AC6Weapons,AC6Menu,AC6Hangar,AC6Sortie
local function near(a,b,e) assert(math.abs(a-b)<e,a.." vs "..b) end
local function plane(height,gradient)
    return {shot=function(x,y,z,dx,dy,dz)
        local a=y-height-z*gradient
        if a<=0 then return 0 end
        local drop=gradient*dz-dy
        if drop>a then return a/drop end
        return 1
    end}
end
local flat=plane(0,0)
local function spawn(slot,level)
    local p={score=0,practice=true}
    AC6Sipli.reset(p)
    p.x,p.y,p.z,p.speed=0,800,0,710
    W.reset(p)
    M.slot,M.mission,M.weapon,M.level=slot,3,1,level or 2
    M.configure(p)
    local s=p.weapons
    s.replay={frames={},shots={},next=100000}
    assert(s.mode==1 and s.racks[1].code=="MSSL")
    assert(s.racks[2].code==H.planes[1].weapons[slot].code)
    W.press(p,{},"tab")
    return p,s,s.racks[2]
end
local function contact(s,x,y,z,kind)
    local o={x=x,y=y,z=z,kind=kind or "ground",id=#s.targets+1,health=3,maxHealth=3,points=150,model="tank"}
    s.targets[o.id]=o
    return o
end
local function step(p,n,scene)
    for i=1,n do W.step(p,{},scene or flat) end
end
local function fire(p,scene)
    local keys={}
    W.press(p,keys,"mouseright")
    W.step(p,keys,scene or flat)
    assert(not keys.launch)
end
local function tracks(p,count,nearCount)
    local old=p.weapons.radar
    for _,view in ipairs({{1,2,nearCount or count},{1,3,count},{2,3,count},{3,3,count}}) do
        local mode,zoom,expected=unpack(view)
        p.weapons.radar=mode
        AC6Draw.begin() AC6Radar.hud(p,false,zoom) AC6Draw.finish()
        local seen=0
        for _,o in pairs(controls) do
            if o.show and o.file and o.file:find("/hud_r_missile") then
                local c=o.color
                assert(c[1]==255 and c[2]==255 and c[3]==255)
                seen=seen+1
            end
        end
        assert(seen==expected,"radar "..mode..": "..seen.." white tracks, expected "..expected)
    end
    p.weapons.radar=old
end

-- The starter still requires purchases for both optional racks.
H.enter(1,2) assert(H.slot==1)
for _,code in ipairs({"UGB","RCL"}) do H.inventory[1][code]=true end
for i=1,3 do
    H.enter(1,i)
    assert(H.slot==i and H.key("enter")=="confirm")
end
local p,s,r=spawn(2)
assert(#r==4 and r.ammo==30 and r.delay==480)
local air=contact(s,0,800,600,"air")
local tank=contact(s,0,2,700)
step(p,30)
assert(s.selected==tank and not tank.locked and not air.locked and #s.salvo==0)
local sol=s.solution
local x,y,z,t=sol.ix,sol.iy,sol.iz,sol.time
local expected=(-3+math.sqrt(9+2*9.81*sol.oy))/9.81
near(t,expected/1.5,.001)
near(sol.vy,-4.5,.001)
near(y,0,.001)
near(z,sol.oz+t*p.speed*AC6Flight.speedScale*1.5,.001)
tank.x,tank.z=x,z
local other=contact(s,x+148,y,z)
local damaged=contact(s,x+149,y,z)
local outer=contact(s,x+270,y,z)
local half=contact(s,x+148.5,y,z)
local far=contact(s,x,y,z+222.75)
local edge=contact(s,x+297,y,z)
local outside=contact(s,x+297.01,y,z)
local hidden=contact(s,x,y,z)
hidden.unmarked=true
half.health,far.health=8,8
assert(r.profile.radius==297 and r.profile.damage==6)
local friend=contact({targets=s.friends},x,2,z)
fire(p)
local bomb=s.shots[1]
assert(bomb.store=="UGB" and not bomb.target and not bomb.lit and r.ammo==29 and r[1]==480)
near(bomb.time,t,1e-8)
W.press(p,{},"1")
p.x,p.z,p.speed=1000,-900,340
step(p,math.ceil(t*120)-2)
assert(tank.health==3 and other.health==3 and not s.solution)
step(p,2)
near(bomb.x,x,1e-6) near(bomb.y,y,1e-6) near(bomb.z,z,1e-6)
assert(p.score==300 and tank.health==0 and other.health==0 and outside.health==3 and friend.health==3)
near(half.health,5,1e-7) near(far.health,6.5,1e-7)
near(damaged.health,3-6*(1-149/297),1e-7) near(outer.health,3-6*(1-270/297),1e-7)
assert(edge.health==3 and hidden.health==3 and not s.lastMissileHit)
assert(#s.shots==0 and #s.feed==2 and s.replay.shots[1].hit and #s.replay.shots[1]>12)
tracks(p,0)
fire(p)
assert(not s.shots[1].store and s.shots[1].kind==1 and s.racks[1].ammo==98)
print("UGB: predicted impact, damage, score, replay and recycled missile OK")

-- The first rocket crosses the ground at the origin. Check 3D distance,
-- the zero-damage boundary and the credit for the single lethal hit.
do
    local pilot,state,rack=spawn(3)
    assert(rack.profile.radius==153 and rack.profile.damage==4)
    fire(pilot)
    local rocket=state.shots[1]
    rocket.x,rocket.y,rocket.z=0,1,0
    rocket.fx,rocket.fy,rocket.fz=0,-1,0
    local nearTarget=contact(state,38.25,0,0)
    local damaged=contact(state,39,0,0)
    local outer=contact(state,140,0,0)
    local middle=contact(state,0,76.5,0,"air")
    local farTarget=contact(state,0,0,114.75)
    local edge=contact(state,153,0,0)
    local beyond=contact(state,153.01,0,0)
    edge.health,beyond.health=10,10
    step(pilot,1)
    assert(#state.shots==0 and edge.health==10 and beyond.health==10)
    assert(nearTarget.health==0 and middle.health==1 and farTarget.health==2)
    near(damaged.health,3-4*(1-39/153),1e-7) near(outer.health,3-4*(1-140/153),1e-7)
    assert(pilot.score==150 and state.replay.shots[1].hit and not state.lastMissileHit)
end

-- A cannon shell can hit the ground between contacts, or touch one contact
-- directly. Air contacts and ground splash are separate.
do
    local pilot,state=spawn(2)
    pilot.x,pilot.y,pilot.z=1.55,50,-.16
    pilot.fx,pilot.fy,pilot.fz=0,-1,0
    pilot.ux,pilot.uy,pilot.uz=0,0,1
    local close=contact(state,54,0,0)
    local far=contact(state,0,0,67.5)
    local safe=contact(state,90,0,0)
    local low=contact(state,26,10,0,"air")
    W.step(pilot,{tap=true},flat) step(pilot,7)
    assert(#state.shots==0 and state.replay.shots[1].hit)
    near(close.health,2.2,1e-7) near(far.health,2.5,1e-7)
    assert(safe.health==3 and low.health==3 and pilot.score==0)
    step(pilot,8)
    W.step(pilot,{tap=true},flat) step(pilot,7)
    near(close.health,1.4,1e-7) near(far.health,2,1e-7)
    -- A barrier on the positive X side protects just the first contact.
    W.splash(pilot,{kind=0,x=0,y=0,z=0,fx=0,fy=-1,fz=0},nil,
        {shot=function(x,y,z,dx,dy,dz) return dx>20 and 20/dx or 1 end})
    near(close.health,1.4,1e-7) near(far.health,1.5,1e-7)

    -- Use the real first two vehicles and terrain with the AI held still.
    local P=AC6Sipli
    local original={mission=3,score=0}
    P.reset(original) W.reset(original)
    local a,b=original.weapons.targets[1],original.weapons.targets[2]
    local mx,mz=(a.x+b.x)*.5,(a.z+b.z)*.5
    pilot,state=spawn(2)
    pilot.x,pilot.y,pilot.z=mx+1.55,P.surface(mx,mz)+50,mz-.16
    pilot.fx,pilot.fy,pilot.fz=0,-1,0
    pilot.ux,pilot.uy,pilot.uz=0,0,1
    local one=contact(state,a.x,a.y,a.z)
    local two=contact(state,b.x,b.y,b.z)
    W.step(pilot,{tap=true},P) step(pilot,7,P)
    print("Sipli midpoint: HP left",one.health,two.health)
    assert(one.health>2.4 and one.health<2.65 and two.health>2.4 and two.health<2.65)

    pilot,state=spawn(2)
    pilot.x,pilot.y=1.55,800-.16
    local body=contact(state,21,800,50,"air")
    local neighbor=contact(state,18,800,60,"air")
    local friend=contact({targets=state.friends},0,800,35,"air")
    W.step(pilot,{tap=true},flat) step(pilot,7)
    assert(body.health==1 and friend.health==3)
    assert(neighbor.health==3)
end
print("UGB, RCL and cannon: linear splash, contact, ground, friendlies and boundary OK")

p,s,r=spawn(2)
for i=1,5 do fire(p) end
assert(r.ammo==26 and #s.shots==4 and not s.loaded[3] and not s.loaded[6])
tracks(p,4)
step(p,475)
assert(r[1]==1 and r[4]==4)
fire(p) assert(r.ammo==25 and r[1]==480 and r[2]==1)
local slope=plane(120,.08)
step(p,2,slope)
local uphill=s.solution.iz
p.trackX,p.trackY,p.trackZ=.6,0,.8
p.rx,p.ry,p.ux,p.uy=0,1,-1,0
step(p,1,slope)
assert(s.solution.ix>900 and s.solution.iz<z and uphill<z)
near(s.solution.iy,120+.08*s.solution.iz,.001)
step(p,2,{shot=function() return 1 end})
assert(not s.solution.time)
p,s,r=spawn(2,5)
assert(r.ammo==22 and r.delay==600)
r.ammo=1 W.syncMounts(s)
fire(p) fire(p)
assert(r.ammo==0 and #s.shots==1 and s.mountMask==3 and not s.solution)

p,s,r=spawn(3)
assert(#r==1 and r.ammo==20 and s.loaded[5] and s.loaded[6] and not s.loaded[3])
local a=contact(s,0,800,800,"air")
step(p,30)
assert(not a.locked and #s.salvo==0 and W.eligible(a,2,s))
fire(p)
assert(r.ammo==19 and #s.shots==1 and s.shots[1].x<0 and s.shots[1].fy<0)
fire(p) step(p,22) assert(#s.shots==1)
p.fx,p.fz,p.rx,p.rz=1,0,0,-1
W.press(p,{},"1")
step(p,1)
assert(#s.shots==2 and s.shots[2].fx>.9 and s.shots[1].fz>.9)
step(p,240)
assert(r.ammo==19 and not s.burst and #s.shots==12 and #s.replay.shots==12)
-- Four early rockets have crossed 1600 m + the 200 m edge margin.
assert(s.shots[4].x-p.x>1800 and s.shots[5].x-p.x<1800)
tracks(p,12,8)
for i,b in ipairs(s.shots) do
    assert(b.store=="RCL" and not b.target and b.born==31+(i-1)*24)
end
assert(s.loaded[5] and s.loaded[6])
step(p,479)
W.press(p,{},"2")
assert(r[1]==1)
fire(p) assert(r.ammo==18 and r[1]==480)
s.finale={phase="egress"}
step(p,25) assert(s.burst and s.burst.index==3)
step(p,242) assert(not s.burst and r.ammo==18)
print("RCL: 12 alternating unassisted releases, live aim, single debit, cooldown and victory ripple OK")

p,s,r=spawn(3)
local target=contact(s,AC6Mesh.mounts[5].x,800+AC6Mesh.mounts[5].y-102,1000+AC6Mesh.mounts[5].z,"air")
target.health,target.maxHealth=4,4
fire(p) step(p,103)
assert(target.health==0 and p.score==150)
R.start()
s.sipli={cleared=1}
R.advance(p,2)
local left=s.burst.index
r.ammo=0 s.shots={} s.burst=nil
local pilot,view=R.restore(false)
assert(pilot.weapons.racks[2].ammo==19 and pilot.weapons.burst.index==left and view==2)
W.equip(pilot.weapons,2)
assert(not pilot.weapons.burst and pilot.weapons.racks[2].ammo==30)
W.equip(pilot.weapons,3) assert(pilot.weapons.racks[2].ammo==19)
W.respawn(pilot) assert(pilot.weapons.racks[2].code=="RCL" and pilot.weapons.racks[2].ammo==20)

-- Exercise all real collision maps, including mountain passes and bridges.
local worst=0
for _,scene in ipairs({AC6Bay,AC6Vitoze,AC6Sipli,AC6Bartolomeo}) do
    for j=1,12 do
        local q={score=0}
        scene.reset(q)
        q.runway,q.gear=nil,nil
        q.y,q.speed=930+j*145,300+j*46
        q.x=q.x+(j-6)*365
        local u=(j%6-3)*.14
        q.fx,q.fy,q.fz=0,math.sin(u),math.cos(u)
        q.ux,q.uy,q.uz=0,q.fz,-q.fy
        W.reset(q) W.equip(q.weapons,2)
        q.weapons.mode=2
        AC6Strike.sight(q,q.weapons,scene,false)
        local b=q.weapons.solution
        assert(b.time and b.time>=0 and b.time<120)
        local y0,x0,z0=b.oy,b.ox,b.oz
        for tick=1,14400 do
            local t=tick/120
            local x1,y1,z1=b.ox+t*b.vx,b.oy+(b.vy-4.905*1.5^2*t)*t,b.oz+t*b.vz
            local f=scene.shot(x0,y0,z0,x1-x0,y1-y0,z1-z0)
            if f<1 then
                worst=math.max(worst,math.abs(b.time-(tick-1+f)/120)*q.speed*AC6Flight.speedScale*1.5)
                break
            end
            x0,y0,z0=x1,y1,z1
        end
    end
end
print("Worst terrain deviation vs 120Hz sweep (metres):",worst)
assert(worst<4)
-- Sandbox loadouts and the two projection paths must preserve the
-- player's saved stock and the identity of ordnance already in flight.
function GetGameMode() return "Sandbox" end
local baseLog=Log
function Log(line) if not line:find("Sandbox console HUD") then baseLog(line) end end
local C=AC6CreateConsole()
local function command(line,staging)
    if not C.open then
        C.key("CtrlShiftAltInsert",true)
        C.key("CtrlShiftAltInsert",false)
    end
    for i=1,#line do C.key(line:sub(i,i),true) end
    C.key("enter",true)
    C.update(p,staging)
end
p,s,r=spawn(1)
command("sp ugb")
assert(s.slot==2 and s.racks[2].ammo==30)
command("ugb ammo 12")
assert(s.racks[2].ammo==12)
command("sp rcl")
assert(s.slot==3 and s.racks[2].ammo==20)
command("sp ugb")
assert(s.racks[2].ammo==12)
command("refill sp")
assert(s.slot==2 and s.racks[2].ammo==30)
command("reset all")
assert(s.racks[2].code=="UGB" and s.mode==2)
C.close()
W.press(p,{},"1")
W.press(p,{},"2")
step(p,1)
local function hud(code,warning,esm)
    local D=AC6Draw
    D.begin()
    local cam=AC6Camera.view(p,3)
    cam.alert=warning
    s.esm=esm
    W.hud(p,cam)
    D.finish()
    local prefix=warning and "hud_w_alert_" or "hud_w_"
    assert(active(prefix..code.."_switch") and active(prefix.."ccip"))
    assert(active(prefix..(esm>0 and "esm_" or "")..code.."_sp"))
    if code=="ugb" then
        local aim=s.solution
        local ring=active(prefix.."ccip")
        near(ring.pos.x+ring.size.x*.5,D.cx+D.focal*(aim.ix-cam.x)/(aim.iz-cam.z),1.5)
        near(ring.pos.y+ring.size.y*.5,D.cy-D.focal*(aim.iy-cam.y)/(aim.iz-cam.z),1.5)
    end
end
hud("ugb",false,0) hud("ugb",true,2)
fire(p) fire(p)
assert(not s.loaded[3] and not s.loaded[5] and s.loaded[6] and s.loaded[4])
local savedBomb=s.shots[1]
W.equip(s,3)
step(p,1)
hud("rcl",false,2) hud("rcl",true,0)
assert(savedBomb.store=="UGB" and savedBomb.age>0 and not savedBomb.lit)
local prev=AC6Music.launch
local voices=0
AC6Music.launch=function(mode,slot,code)
    assert(mode==2 and code=="RCL" and slot==voices%4+1)
    voices=voices+1
end
fire(p) step(p,264)
assert(voices==12)
AC6Music.launch=prev
M.slot=3
R.start()
R.leave(p,3,false)
M.slot=1
R.prepare()
assert(M.slot==3)
local resumed=R.restore(true)
assert(resumed.weapons.racks[2].ammo==19 and resumed.weapons.racks[2].code=="RCL")
print("Sandbox SP switching, ammo edits, alert/ESM plates, CCIP projection, mount order, audio and saves OK")

""")

lua.execute("""
-- Fly over the actual Sipli artillery battery with live AI, score and HUD.
for _,slot in ipairs({2,3}) do
    local W,P=AC6Weapons,AC6Sipli
    local p={score=0,remainingTicks=216000}
    P.reset(p) W.reset(p)
    local s=p.weapons
    W.equip(s,slot)
    W.press(p,{},"2")
    local target
    for _,o in ipairs(s.targets) do
        if o.model=="howitzer" and o.zone==1 then target=o break end
    end
    assert(target)
    p.speed,p.x,p.y=710,target.x+4,target.y+350
    local z=target.z
    if slot==2 then
        p.z=z-3000
        for j=1,4 do
            AC6Strike.sight(p,s,P,false)
            p.z=p.z+z-s.solution.iz
        end
        assert(math.abs(s.solution.iz-z)<10)
    else
        p.z=z-350/.102+4
    end
    W.step(p,{launch=2},P)
    local ammo=s.racks[2].ammo
    W.press(p,{},"1")
    for j=1,1200 do
        assert(not P.step(p,{},1/120))
        W.step(p,{},P)
        if target.health==0 then break end
    end
    print(s.racks[2].code,target.health,s.tick,p.score,#s.feed,ammo)
    assert(target.health==0 and p.score>=target.points and #s.feed>0 and s.feed[1].weapon==2 and not s.feed[1].ally)
end
""")
