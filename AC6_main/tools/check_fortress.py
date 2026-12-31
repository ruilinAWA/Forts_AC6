"""Fly Bartolomeo in an isolated Lua 5.1 process. No Forts saves or profiles are written."""
from pathlib import Path
import os
import sys

dev = Path.cwd()
base = (dev/'tools/check.py').read_text(encoding='utf8').split("snap('launch')")[0]
if '--release' in sys.argv:
    os.chdir(dev.parent/'.build/AC6_main')
exec(base.replace("AC6Menu.home=function() AC6Music.startMatch() end", ""))
lua.execute("""
P,W,O,F,M=AC6Bartolomeo,AC6Weapons,AC6Fortress,AC6Finale,AC6Menu
R,B=AC6Sortie,AC6Resupply
function make(point,level,practice)
    M.mission,M.startPoint,M.level=4,point or 1,level or 2
    M.plane,M.slot,M.wingPlane,M.wingSlot,M.weapon=1,1,1,1,1
    R.start()
    p={mission=4,startPoint=point or 1,practice=practice}
    P.reset(p)
    W.reset(p)
    W.configureDifficulty(p,level or 2)
    p.score,p.remainingTicks=0,P.minutes*7200
    s=p.weapons
    a=s.sipli
    AC6Radio.reset()
end
function advance(ticks)
    local keys={}
    for n=1,ticks do
        W.step(p,keys,P)
        p.remainingTicks=p.remainingTicks-1
        F.step(s,p)
        if s.finale then return end
    end
end
function clear(id)
    local start=s.remaining
    for wave=1,2 do
        for _,o in ipairs(s.targets) do
            if o.zone==id and o.required and o.health>0 and not o.reserve then
                assert(W.damage(p,o,99,'player',false,1),o.model)
            end
        end
    end
    assert(start>s.remaining,id)
    if id<=3 then
        assert(a.zones[id].success and a.zones[id].left==0 and a.zones[id].first==0)
        assert(s.operation==0)
        for _,o in ipairs(s.targets) do
            if o.zone==id and not o.railway then assert(o.health==0 and not o.visible) end
        end
    else assert(s.remaining==0) end
end
for i=1,3 do
    make(i)
    local x,z=P.position(i)
    assert(x==p.x and z==p.z and p.y>P.surface(x,z)+500 and p.mission==4)
    assert(math.abs(AC6Flight.altitude(p.y,p)-P.starts[i].alt)<1 and p.fy<0 and p.fz>.97)
    assert(p.remainingTicks==40*7200 and #s.targets==126 and #s.friends==54)
    assert(a.start==i and s.solo and a.barto and a.cleared==0 and a.failed==0)
    assert(a.zones[1].total==16 and a.zones[2].total==19 and a.zones[3].total==8)
    assert(s.remaining==43 and s.objectives==43 and s.operation==0 and #s.stations==3)
    assert(s.friends[s.wingman].role=='wing' and a.snake==s.stations[3])
    assert(AC6Brillante.level(s,a.snake.x,a.snake.z)>0)
    local hidden,required,pending=0,0,0
    for j,t in ipairs(s.targets) do
        assert(t.id==j and t.y>P.height(t.x,t.z) and P.clearance(t.x,t.z)>0,t.model)
        if t.reserve then
            hidden=hidden+1
            assert(t.unmarked and not W.damage(p,t,50,'player',false,2))
        end
        if t.required then required=required+1 end
        if t.nextWave then assert(not t.required and t.check==2) pending=pending+1 end
    end
    assert(hidden==12 and required==23 and pending==20)
    advance(3)
    assert(s.selected and not s.selected.unmarked)
    make(i,6,true)
    assert(not a and #s.targets==0 and not s.finale and p.practice)
    advance(8)
    assert(not s.finale)
end
-- Four independently led two-ships, including the delayed second wave.
do
    make(3)
    local teams={}
    for _,o in ipairs(s.targets) do
        if o.zone==3 and o.required then
            assert(o.pair and o.pair>=1 and o.pair<=4 and (o.slot==1 or o.slot==2))
            local group=teams[o.pair] or {}
            assert(not group[o.slot])
            group[o.slot]=o
            teams[o.pair]=group
        end
    end
    for i=1,4 do
        local lead,wing=unpack(teams[i])
        assert(lead and wing.lead==lead and wing.model==lead.model)
        assert(lead.model==(i<=2 and 'f14' or 'f18'))
        assert((not lead.reserve)==(i<=2) and lead.reserve==wing.reserve)
        assert(wing.z-lead.z==165 and (wing.x-lead.x)*wing.side==-135)
    end
    advance(50*120)
    local row=a.track[#a.track]
    for i,n in ipairs({9,16,10,17}) do
        local lead,wing=unpack(teams[i])
        assert(row[3*n-1] and not lead.unmarked and not wing.unmarked)
        local dx,dy,dz=wing.x-lead.x,wing.y-lead.y,wing.z-lead.z
        local gap=math.sqrt(dx*dx+dy*dy+dz*dz)
        assert(gap>160 and gap<280 and dx*lead.vx+dz*lead.vz<0,gap)
        for j=1,i-1 do
            local other=teams[j][1]
            assert((lead.x-other.x)^2+(lead.z-other.z)^2>900^2)
        end
    end
    clear(1)
    R.advance(p,2)
    local lead,wing=unpack(teams[1])
    assert(R.save and R.save.pilot.weapons.targets[wing.id].lead==R.save.pilot.weapons.targets[lead.id])
    assert(W.damage(p,lead,99,'player',false,1))
    advance(4)
    assert(wing.health>0 and not wing.lead and wing.slot==1 and wing.pair==1)
    assert(teams[2][2].lead==teams[2][1] and a.zones[3].left==7)
end
print("M04 four ESM raiding pairs, approach spacing, independent tracks and leader loss passed")

-- Changing the operation must not fade either ESM colour, transmitter,
-- bracket or airborne relay. A normal out-of-sector target still fades.
do
    make(3)
    local D=AC6Draw
    local ground,relay,snake=s.stations[1],s.enemyStations[1],a.snake
    s.friends,s.targets,s.stations,s.enemyStations={ground,snake},{relay},{ground,snake},{relay}
    s.selected,s.wingman=nil,nil
    s.tick=155
    p.x,p.z=0,0
    ground.x,ground.z,relay.x,relay.z,snake.x,snake.z=-960,590,900,1200,-220,-735
    local function paint(id)
        s.operation=id
        D.begin(false,true)
        AC6Radar.hud(p,false,false,0)
        D.finish()
    end
    local function ink(id)
        paint(id)
        local values={}
        for _,o in pairs(controls) do
            if o.show and o.file and o.color then
                local r,g,b,alpha=unpack(o.color)
                if (r==17 and g==121) or (r==233 and g==63) or (r==47 and g==240)
                    or (r==89 and g==192) or (r==54 and g==161) then
                    values[#values+1]=o.file..':'..table.concat(o.color,',')
                end
            end
        end
        table.sort(values)
        return table.concat(values,'|')
    end
    for mode=1,3 do
        s.radar=mode
        local all=ink(0)
        assert(all:find("47,240,89,255") and all:find("89,192,255,255"))
        if mode<3 then
            assert(all:find("233,63,35,") and all:find("17,121,248,") and all:find("esm_bracket"))
        end
        for zone=1,3 do assert(ink(zone)==all,mode) end
    end
    s.targets[2]={kind="ground",model="tank",x=145,z=600,zone=1,health=1}
    assert(ink(2):find("47,240,89,76") and not ink(0):find("47,240,89,76"))
end
print("M04 friendly and hostile ESM visibility through ALL, A, B and C on all radar scales passed")

-- The second line exists and can be hit, but never receives a TGT marker
-- until every live first-line objective on this route is down.
for id=1,2 do
    for _,preempt in ipairs({false,true}) do
        make(id)
        local first,later={},{}
        for _,o in ipairs(s.targets) do
            if o.zone==id then
                if o.required then first[#first+1]=o end
                if o.nextWave then later[#later+1]=o end
            end
        end
        assert(#first==(id==1 and 8 or 7) and #later==(id==1 and 8 or 12))
        -- Even past the timed helo deployment the second batch stays untagged.
        s.tick=201*120
        advance(2)
        if preempt then assert(W.damage(p,later[1],99,'player',false,2)) end
        for _,o in ipairs(first) do
            assert(not a.zones[id].gate)
            for _,b in ipairs(later) do assert(not b.required) end
            assert(W.damage(p,o,99,'player',false,1))
        end
        assert(a.zones[id].gate and not a.zones[3-id].gate)
        assert(a.zones[id].left==#later-(preempt and 1 or 0))
        for _,b in ipairs(later) do
            assert(not b.nextWave and b.required==(b.health>0))
        end
        clear(id)
        assert(a.cleared==1 and s.remaining==43-#first-#later)
    end
end
print("M04 independent two-step TGT, early strikes and timed reinforcement passed")
-- Every ordering must survive real damage, the regroup, a checkpoint,
-- phase reset and a victory while a player shot is still in the air.
for first=1,3 do
  for second=1,3 do
    if first~=second then
        make(first)
        local idle=6-first-second
        advance(10)
        local obsolete=s.targets[1]
        s.operation=first
        W.step(p,{tap=true},P)
        assert(#s.shots>0 and #s.replay.shots==1)
        s.tick=8100
        clear(first)
        F.step(s,p)
        R.advance(p,2)
        local snap=R.save.pilot
        assert(R.save.cleared==1 and snap.weapons.sipli.zones[first].success)
        assert(snap.weapons.sipli.snake==snap.weapons.stations[3])
        local health=a.snake.health
        a.snake.health=1
        local b,mode=R.restore(false)
        assert(b.weapons.sipli.snake.health==health and mode==2 and b.startPoint==first)
        assert(b.weapons.sipli.snake~=a.snake and b.weapons.sipli.snake==b.weapons.stations[3])
        assert(b.weapons.shots[1].path==b.weapons.replay.shots[1])
        p,s,a=b,b.weapons,b.weapons.sipli
        s.tick=s.tick+9000
        s.operation=second
        clear(second)
        F.step(s,p)
        R.advance(p,3)
        assert(R.save.cleared==2 and a.cleared==2 and a.complete==s.tick)
        assert(a.winners[1]==first and a.winners[2]==second)
        assert(not O.skip(s,p,idle))
        local score=p.score
        s.tick=a.complete+539 F.step(s,p)
        assert(not a.regroup and #s.targets==126)
        s.tick=s.tick+1 F.step(s,p)
        assert(a.regroup and #s.targets==0 and #s.shots==0 and #s.airMissiles==0 and not s.selected)
        s.tick=a.complete+1199 F.step(s,p)
        assert(not a.sweepTick)
        s.tick=s.tick+1 F.step(s,p)
        assert(a.sweepTick==s.tick and s.operation==0 and s.remaining==30 and s.objectives==30)
        assert(#s.targets==76 and p.remainingTicks==20*7200 and #s.stations==2)
        assert(p.score==score and not W.damage(p,obsolete,90,"player",false,1))
        assert(not O.skip(s,p,idle))
        R.advance(p,2)
        assert(R.save.cleared==3)
        local held={}
        for i,o in ipairs(s.friends) do
            if o.zone==idle then
                assert(o.hold)
                held[i]={o.x,o.y,o.z}
            elseif o.zone then assert(not o.hold and o.assistZone==4) end
        end
        for _,o in ipairs(s.stations) do assert(o.zone~=idle and not o.hold) end
        for i,o in ipairs(s.targets) do assert(o.zone==4 and o.id==i and o.health>0) end
        advance(72)
        assert(not a.strigonAt)
        for i,v in pairs(held) do
            local o=s.friends[i]
            assert(o.x==v[1] and o.y==v[2] and o.z==v[3])
        end
        p=R.restore(false)
        s=p.weapons a=s.sipli
        assert(p.remainingTicks==20*7200 and s.tick==a.sweepTick)
        s.tick=a.sweepTick+1439 F.step(s,p)
        assert(not a.strigonAt)
        s.tick=s.tick+1 F.step(s,p)
        assert(a.strigonAt==s.tick and #s.targets==78 and not s.targets[78].required and s.targets[78].ace)
        if first==2 then
            for _,o in ipairs(s.targets) do if o.ace then assert(W.damage(p,o,15,"player",false,1)) end end
        end
        advance(20)
        W.step(p,{tap=true},P)
        clear(4)
        F.step(s,p)
        local f=s.finale
        assert(f and f.phase=="egress" and f.barto and f.sipli and f.exitLeft>0)
        assert(a.events.weakened and a.events.weak and a.events.capture)
        assert(f.score==F.results(s).points+6500 and f.score>6500)
        assert(s.replay.closed and #s.replay.shots==2 and #f.track>3)
        assert((f.returnCalls[#f.returnCalls][2]=="btRetreat")== (first~=2))
        local finalPoints=p.score
        advance(1)
        s.gun=0
        local count=#s.shots
        W.step(p,{tap=true},P)
        assert(#s.shots>count and #s.replay.shots==2)
        for _,o in ipairs(s.targets) do if o.health>0 then W.damage(p,o,99,"player",false,1) end end
        assert(p.score==finalPoints and f.score==F.results(s).points+6500)
        for t=1,f.exitLeft do F.step(s,p) end
        assert(f.phase=="clear")
    end
  end
end
print("M04 all three starts, practice, six operation orders, checkpoints, Strigon, return and payout passed")
""")

lua.execute("""
-- Reinforcements, loss of the ESM aircraft, and loss of a second force.
for lost=1,3 do
    make(lost)
    s.operation=lost
    for _,o in ipairs(s.friends) do
        if o.zone==lost and (o.kind=="ground" or o==a.snake) then o.health=0 end
    end
    advance(3)
    assert(s.operation==0 and a.failed==1 and a.zones[lost].failed and not s.finale)
    assert(a.message==7+lost and s.remaining==43-a.zones[lost].total)
    AC6Draw.begin()
    AC6Debrief.hud(p) AC6Radar.hud(p,false,false,1/60)
    AC6Draw.finish()
    assert(active("hud_w_barto_lost"..lost) and active("hud_r_barto_lost"..lost))
    for j=1,5 do AC6Orders.input(p,{},"right",true) assert(s.operation~=lost) end
    assert(not O.skip(s,p,lost))
    s.operation=0
    for id=1,3 do if id~=lost then clear(id) end end
    s.tick=a.complete+1200 F.step(s,p)
    assert(s.remaining==30 and a.sweepTick and not s.finale)
end
make(2)
a.snake.health=0
for _,o in ipairs(s.friends) do if o.zone==1 and o.kind=='ground' then o.health=0 end end
advance(2)
assert(s.finale and s.finale.lostOperations and s.finale.phase=="timeout")
assert(not O.skip(s,p,5) and not R.save)

-- Crossing the return line does not fast-forward combat. The report must
-- not draw a line across the map between landing and rejoining.
for phase=1,2 do
    make(1)
    advance(5)
    if phase==2 then assert(O.skip(s,p,4)) end
    p.x,p.z=-22111,P.returnLine(s)-.01
    local t,hp,time=s.tick,a.snake.health,p.remainingTicks
    s.racks[1].ammo=0
    p.damage=55
    assert(B.stepLine(p,p.z+1,1))
    local field=p.service.pilot
    assert(field.atBase and field.mission==4 and not field.weapons.sipli)
    B.key(p,"space") B.key(p,"enter") B.key(p,"space")
    B.update(p,{},0,1)
    assert(not p.service and s.sipli==a and p.mission==4 and s.tick==t and time==p.remainingTicks)
    assert(p.x==-22111 and p.z==P.returnLine(s)+1800 and p.y>=P.surface(p.x,p.z)+499)
    assert(p.damage==0 and s.racks[1].ammo>0 and a.snake.health==hp)
    assert(a.rejoined)
    advance(1)
    assert(a.track[#a.track].cut and not a.rejoined)
    assert((not not a.sweepTick)==(phase==2))
end
make(2)
s.tick=94*120
advance(2)
assert(a.interceptors and not a.rotors)
s.tick=201*120
advance(2)
assert(a.rotors)
local gunships=0
for _,o in ipairs(s.targets) do
    assert(not o.reserve and not o.unmarked)
    if o.rotor then gunships=gunships+1 end
end
assert(gunships==8)
for i=1,3 do
    make(i)
    assert(O.skip(s,p,i) and a.zones[i].success)
    assert(not O.skip(s,p,i) and p.score==0)
    assert(O.skip(s,p,4) and s.remaining==30)
    assert(O.skip(s,p,5) and #s.targets==0 and s.remaining==0 and s.finale.phase=='egress')
    assert(F.results(s).points==0 and p.score==0 and #a.fires==0 and #s.replay.events==0)
end
print("Failed fronts, surviving routes, service in both phases, reinforcement triggers and console jumps passed")
""")

# Use the press handler, sight, actual stores, AI, collisions and payout.
# Only the initial approach poses are supplied by this fixture.
lua.execute("""
local function attack(zone,model,plane,slot,range,alt,lowRun)
    make(zone<4 and zone or 1)
    if zone==4 then AC6Fortress.skip(s,p,4) end
    local mode=slot==0 and 1 or 2
    W.equip(s,math.max(1,slot),plane)
    W.press(p,{},tostring(mode))
    local rack=s.racks[mode]
    local o
    for _,enemy in ipairs(s.targets) do
        if enemy.model==model and enemy.zone==zone and not enemy.reserve then o=enemy break end
    end
    assert(o,model)
    p.x,p.y,p.z,p.speed=o.x,o.y+alt,o.z-range,530
    -- Both F-14 elements must fit the XMA4 cone. Aim down the gap
    -- between their two leaders, before they converge over Snake Pit.
    if model=="f14" and slot==1 then
        local other
        for _,t in ipairs(s.targets) do
            if t.pair==2 and t.slot==1 then other=t end
        end
        p.x=(o.x+other.x)/2
    end
    local tilt=math.atan(alt/range)-(rack.code=='RCL' and math.atan(.102) or 0)
    -- Level release leaves room for the horizontal leg and overhead turn.
    -- The new front SAM is slightly nearer than the tower. A steep dive
    -- should reach both, but bury the longer shots at the rear AAA and flak.
    local overhead=rack.code=="XAGM" or rack.code=="GPB" or rack.code=="LASM"
    if overhead and not lowRun then tilt=0 end
    p.fy,p.fz=-math.sin(tilt),math.cos(tilt)
    p.uy,p.uz=p.fz,-p.fy
    if rack.profile.bomb and rack.code~="GPB" then
        p.fy,p.fz,p.uy,p.uz=0,1,1,0
        if zone==1 then
            local x,y,z=p.x,p.y,p.z
            p.x,p.z=-17300,-250
            p.y=P.height(p.x,p.z)+215
            AC6Strike.sight(p,s,P,false)
            assert(p.y>P.height(p.x,p.z) and s.solution.iz-p.z<760)
            p.x,p.y,p.z=x,y,z
        end
        for i=1,5 do
            AC6Strike.sight(p,s,P,false)
            p.z=p.z+o.z-s.solution.iz
        end
        assert(math.abs(o.z-s.solution.iz)<18)
    end
    s.designate=o.id
    for i=1,50 do W.step(p,{},P) AC6Finale.step(s,p) end
    local lock=o.locked
    local expected=#s.salvo
    local targets={}
    for _,t in ipairs(s.salvo) do targets[t.model]=t end
    local ammo=rack.ammo
    local pressed={}
    W.press(p,pressed,"mouseright")
    W.step(p,pressed,P)
    local tag="OK"
    for i=1,2650 do
        if P.step(p,{},1/120) then tag="crash" break end
        W.step(p,{},P) AC6Finale.step(s,p)
        if #s.shots==0 and #s.queue==0 and not s.burst then break end
    end
    local a=AC6Finale.results(s)
    assert(tag=="OK" and o.health==0 and a.own>=1 and a.points>=o.points,model.."/"..rack.code)
    assert(ammo-rack.ammo==math.max(1,expected),rack.code)
    if rack.profile.locktime>0 then assert(lock,rack.code) end
    if o.kind=="ground" then assert(#s.sipli.fires>0) end
    if rack.code=="RCL" then assert(#s.replay.shots==(plane==3 and 24 or 12)) end
    if rack.code=="XMA4" or rack.code=="XAGM" then assert(expected==4 and a.own==(lowRun and 2 or 4)) end
    if lowRun then
        assert(targets.sam.health==0 and targets.gunpost.health==0)
        assert(targets.aaa.health>0 and targets.flak.health>0)
    end
    assert(#s.replay.events==a.own+a.team)
end
attack(1,"pillbox",1,2,4680,1500)
attack(1,"train",2,1,2000,390)
attack(1,"apc",1,3,1530,270)
attack(2,"tank",3,1,1660,514)
attack(2,"gate",3,2,1800,390)
attack(4,"armory",2,3,1900,720)
attack(4,"howitzer",2,4,1600,360)
attack(4,"gunpost",3,3,1900,710)
attack(4,"gunpost",3,3,1900,710,true)
attack(3,"f14",1,1,3860,50)
attack(3,"f14",1,0,1470,25)
print("M04 live passes: guns and train sites, high saddle CCIP, ripple, glide, area and four-target intercepts passed")
""")

# Keep the production radio and mission-update logic. Stream completion is
# deliberately delivered 0.2 s late. The 30 Hz HUD misses some 120 Hz ticks.
lua.execute("""
local D,C,A,H=AC6Draw,AC6Radio,AC6Music,AC6Debrief
local baseLog=Log
function Log(msg) if not msg:find("playing") then baseLog(msg) end end
local num,previous,current=0
local calls,when={},{}
local function radioSetup()
    current,previous=nil,nil
    calls,when={},{}
    C.reset() H.reset() A.stop()
    AC6Settings.subtitles,AC6Settings.fxVolume=2,70
end
function StartStream(file)
    num=num+1
    local tag=file:match("/radio/(%w+)%.mp3")
    if tag then
        assert(not current,"overlap: "..tostring(current and current.name).." and "..tag)
        local t=s.tick
        if previous then assert(t-previous.finish>=14,tag.." has no trailing buffer") end
        current={id=num,name=tag,start=t,finish=t+math.ceil(AC6RadioClips[tag].length*120)}
        calls[#calls+1]=tag
        when[tag]=t
    end
    return num
end
local stopped
function StopStream(id)
    if current and current.id==id then stopped=current.name end
    OnStreamComplete(id,false)
end
local function frame()
    if current and s.tick>=current.finish+24 then
        OnStreamComplete(current.id,false)
        previous,current=current,nil
    end
    D.begin() H.hud(p) C.hud(p,{}) D.finish()
    assert(not stopped,stopped)
end
local function step(seconds)
    for i=1,math.floor(seconds*120) do
        s.tick=s.tick+1
        if not C.waitForTail(s) then F.step(s,p) end
        if F.frozen(s) then assert(not current) return end
        if i%4==0 then frame() end
    end
end
local function check(...)
    local i=0
    for _,name in ipairs({...}) do
        repeat i=i+1 until i>#calls or calls[i]==name
        assert(i<=#calls,"missing or out of order: "..name.." in "..table.concat(calls,","))
    end
end
make(1) radioSetup()
frame() step(43)
check("btGhost","btWest","btEast","btSnake","btStart","btID")
s.lastRack,s.lastLaunch,s.racks[2].code=2,s.tick,"FAEB"
step(1)
assert(when.btFAEB,table.concat(calls,","))
s.lastLaunch=s.tick s.racks[2].code="RCL"
step(10.5)
assert(not when.btRockets)
s.lastLaunch=s.tick
step(6)
assert(when.btRockets and when.btRockets-when.btFAEB>=960,table.concat(calls,","))
a.zones[1].started=s.tick a.events.warlockStart=s.tick
step(22)
check("btWestFirst","btWestTask","btRail")
clear(1) step(8)
a.zones[2].started=s.tick a.events.quoxStart=s.tick
step(29)
clear(2) step(45)
check("btWestWin","btEastTask","btEastWin","btEastReport","btAssault","btSweep","btUnknown","btStrigon","btEmblem","btWind")
local function bombard(limit)
    for _,o in ipairs(s.targets) do
        if s.remaining<=limit then return end
        if o.required then W.damage(p,o,80,"player",false,2) end
    end
end
bombard(18) step(12)
bombard(8) step(12)
bombard(3) step(2)
clear(4) step(34)
assert(s.finale.phase=="clear")
check("btWeakened","btWeak","btCapture","btVictory","btThanks","btRetreat")
assert(when.btVictory>s.finale.endTick)
print("M04 ordered voice, cooldown, assault, victory and late callback: "..table.concat(calls,","))
StartStream,StopStream=nil,nil
H.reset() C.reset() A.stop()

-- Check the new escort audio and the fallback caption sprites,
-- including the aircraft being shot down
-- after a warning, a checkpoint resume, and both possible land losses.
local function window(n)
    for i=1,n do
        s.tick=s.tick+4 F.step(s,p)
        D.begin() C.hud(p,{}) D.finish()
    end
end
local function shows(tag)
    local _,lang=AC6Settings.dialogue()
    return active("radio/"..lang.."_"..AC6RadioClips[tag][1][2])
end
local function loss(z)
    for _,o in ipairs(s.friends) do
        if o.zone==z and (o.kind=="ground" or o==a.snake) then o.health=0 end
    end
    s.tick=math.ceil(s.tick/24)*24
    advance(1) window(8)
    assert(a.zones[z].failed)
    assert(shows(({"btWestLost","btEastLost","btSnakeLost"})[z]),z)
    window(110)
    assert(not shows("btSnakeWin"))
end
for lang=2,4 do
    AC6Settings.subtitles=lang
    make(3)
    s.tick=120*64
    a.zones[3].started=s.tick a.events.snakeStart=s.tick a.events.snakeApproach=s.tick
    window(17)
    assert(shows("btSnakeInbound"))
    window(239)
    assert(shows("btSnakeTask"))
    window(162)
    a.events.snakeFire=s.tick
    window(14)
    assert(shows("btSnakeFire"))
    window(326) -- let the follow-up patrol order finish
    a.snake.health=7
    s.tick=math.ceil(s.tick/24)*24
    advance(1) window(14)
    assert(shows("btSnakeHurt"))
    window(111)
    loss(3)
    make(3)
    s.tick=120*72
    clear(3)
    R.advance(p,1)
    window(14)
    assert(shows("btSnakeWin"))
    window(152)
    assert(not shows("btSnakeWin") and shows("btSnakeReport"))
    p=R.restore(false)
    s=p.weapons a=s.sipli
    C.reset()
    window(13)
    assert(shows("btSnakeWin"))
    window(305)
    assert(not shows("btSnakeFire"))
    loss(1)
    make(2)
    s.tick=120*73
    loss(2)
end
H.reset() C.reset() A.stop() AC6Settings.subtitles=2
print("M04 escort success, losses, checkpoint and all three subtitle languages passed")
""")

lua.execute("""
-- Inspect every M04 mesh at five aspect ratios. The captured mesh has
-- exactly the same local axes and bank as the target in the world.
local D,rad=AC6Draw,AC6Radar
local triangle=D.tri
local left,top,right,bottom,seen
local function optical(alert)
    D.begin()
    rad.hud(p,alert,false,1/60)
    D.finish()
    return active("hud_r_barto_monitor")
end
-- The current build must never show the identification pod, including on a hit.
assert(not rad.optics)
make(1)
advance(8)
s.selected,s.manual=s.targets[1],true
s.selected.visible=true
assert(not optical())
W.damage(p,s.selected,1,"player",false,2,true)
assert(not optical() and not a.impactId)
-- Still exercise the dormant renderer so the optional view can be re-enabled.
rad.optics=true
local function inspect(x)
    assert(x.maxHealth and x.maxHealth>0)
    s.selected,s.manual=x,true
    x.visible,x.physical,x.unmarked,x.reserve=true,true,false,nil
    for j=0,3 do
        local theta=j*math.pi/2+.21
        p.x,p.z,p.y=x.x+math.cos(theta)*1650,x.z+math.sin(theta)*1650,x.y+j*625
        s.tick=s.tick+12
        seen=0
        assert(optical(j==1),x.model)
        assert(active("hud_r_"..x.model) and seen>=4,x.model)
    end
end
function D.tri(a,b,c,d,e,f,z,col)
    if z==-70 then
        assert(math.min(a,c,e)>=left and math.max(a,c,e)<=right,s.selected.model)
        assert(math.min(b,d,f)>=top and math.max(b,d,f)<=bottom,s.selected.model)
        seen=seen+1
    end
    return triangle(a,b,c,d,e,f,z,col)
end
local width,height=screenW,screenH
for _,res in ipairs({{1024,768},{1280,720},{1920,1080},{2560,1080},{3840,2160}}) do
    screenW,screenH=res[1],res[2]
    D.resize()
    local k=math.min(screenH/1080,screenW/1720)
    left,top,right,bottom=140*k,48*k,454*k,249*k
    local types={}
    make(1)
    advance(12)
    for phase=1,2 do
        if phase==2 then
            O.skip(s,p,4)
            s.tick=s.tick+1440 F.step(s,p)
            advance(12)
        end
        for _,o in ipairs(s.targets) do
            if not types[o.model] then
                inspect(o)
                types[o.model]=true
            end
        end
    end
    assert(types.train and types.ah64 and types.f4e and types.f14 and types.f18 and types.su33 and types.gunpost)
end
D.tri=triangle
screenW,screenH=width,height
D.resize()
make(1)
advance(8)
local primary,secondary
for _,o in ipairs(s.targets) do
    if o.model=="pillbox" then primary=o elseif o.model=="apc" then secondary=o end
end
s.manual,s.selected=true,primary
primary.visible=true
assert(optical())
s.tick=s.tick+480
assert(not optical())
W.damage(p,primary,1,"player",false,2,true)
W.damage(p,secondary,1,"player",false,2,true)
assert(a.impactId==primary.id and primary.health==primary.maxHealth-1)
assert(optical() and active("hud_r_pillbox"))
s.selected=secondary secondary.visible=true
s.tick=s.tick+34
assert(optical() and active("hud_r_pillbox"))
s.tick=s.tick+48
assert(optical() and active("hud_r_apc"))
AC6Camera.external=true
assert(not optical())
AC6Camera.external=false
O.skip(s,p,4)
assert(not a.impactId)
rad.optics=false
print("M04 optical inset hidden by default; optional mesh and viewport checks passed")

""")

lua.execute("""
-- A surveyed ridge blocks the first gate on Warlock's approach. Compare
-- the final Forts tint values at an identical range, including the XMA4 X.
do
    make(1)
    local D=AC6Draw
    local gate
    for _,o in ipairs(s.targets) do
        if o.model=="gate" and o.zone==1 and o.check==1 then gate=o end
    end
    p.x,p.y,p.z=-21830,975,-2070
    advance(13)
    assert(gate.visible and gate.physical==false and not gate.locked and not gate.inRange)
    local dx,dz=gate.x-p.x,gate.z-p.z
    local r=math.sqrt(dx*dx+dz*dz)
    local cam={x=p.x,y=p.y,z=p.z,fx=dx/r,fy=0,fz=dz/r,rx=dz/r,ry=0,rz=-dx/r,ux=0,uy=1,uz=0,mode=3}
    s.selected,s.manual=gate,true
    for _,o in ipairs(s.targets) do o.visible=o==gate end
    for _,o in ipairs(s.friends) do o.visible=false end
    local function show(clear,mode)
        s.mode=mode
        gate.physical=clear
        D.begin() W.hud(p,cam) D.finish()
        local t={}
        for _,c in pairs(controls) do
            if c.show and c.file and c.parent and c.file:match("/hud_w_") then
                t[c.file:match("hud_w_(%w+)%.png$") or c.file]=c.color[4]
            end
        end
        return t
    end
    for mode=1,2 do
        local low=show(false,mode)
        local clear=show(true,mode)
        for _,name in ipairs(mode==1 and {"tgt","gate","primary","ground"} or {"tgt","blocked"}) do
            assert(low[name]>0 and math.abs(low[name]-clear[name]*.4)<.6,name)
        end
    end
end
-- Landmarks measured on the 516 px north-up radar. The larger inset
-- follows the aircraft, so use relative positions there. Do not make
-- individual vehicles chase a subpixel cluster fit.
do
    make(1)
    local map=P.overview
    local function check(x,y,u,v,tolerance)
        assert((x-u)^2+(y-v)^2<=tolerance^2,"radar drift: "..x..", "..y)
    end
    local function overview(x,z,u,v,tolerance)
        check(258+(x-map.x)*516/map.span,258+(map.z-z)*516/map.span,u,v,tolerance)
    end
    overview(P.bounds.west,P.bounds.north,64,64,1)
    overview(P.bounds.east,P.bounds.south,429,418,1)
    local function line(y)
        assert(math.abs(258+(map.z-P.returnLine(s))*516/map.span-y)<1)
    end
    local function centre(id,gate,group,n)
        local x,z,k=0,0,0
        for _,o in ipairs(s.targets) do
            if o.kind=="ground" and o.zone==id and o.check==gate and (o.required or o.nextWave)
                and (not group or o.formation==group) then
                x,z,k=x+o.x,z+o.z,k+1
            end
        end
        assert(k==n)
        return x/n,z/n
    end
    -- 04:36. The two Quox lines include the supporting artillery.
    line(366)
    for _,v in ipairs({{1,1,8,184.6,259.5},{2,1,7,306.6,250.3},{1,2,8,207.3,229.7},{2,2,8,287.5,222.1}}) do
        local x,z=centre(v[1],v[2],nil,v[3])
        overview(x,z,v[4],v[5],3)
    end
    -- 09:01. Western gun position as origin. Second return line at 09:03.
    O.skip(s,p,4)
    line(270)
    local x0,z0=centre(4,0,403,10)
    for _,v in ipairs({{405,10,47.5,23.5},{407,4,79.3,-29.2},{409,6,47.2,-51.3}}) do
        local x,z=centre(4,0,v[1],v[2])
        check((x-x0)*516/P.medium,(z0-z)*516/P.medium,v[3],v[4],4)
    end
end
-- Count units independently of reserve visibility, before any damage.
do
    make(1)
    local ground,air,marked,hostiles,stations,groundTGT=0,0,0,{},0,0
    for _,o in ipairs(s.friends) do
        if o.kind=="ground" then ground=ground+1 else air=air+1 end
    end
    assert(ground==34 and air==20)
    ground,air=0,0
    for phase=1,2 do
        if phase==2 then
            O.skip(s,p,4)
            s.tick=s.tick+12*120 F.step(s,p)
        end
        for _,o in ipairs(s.targets) do
            if o.kind=="ground" then ground=ground+1 else air=air+1 end
            if o.required or o.nextWave then
                marked=marked+1
                if o.kind=="ground" then groundTGT=groundTGT+1 end
            end
            if o.model=="radar4" then stations=stations+1 end
            if o.zone==3 and o.required then
                assert(o.model=="f14" and o.points==500 or o.model=="f18" and o.points==340)
                hostiles[o.model]=(hostiles[o.model] or 0)+1
            end
        end
        if phase==1 then assert(stations==4 and hostiles.f14==4 and hostiles.f18==4) end
    end
    assert(ground==162 and air==42 and marked==73 and groundTGT==61 and stations==5)
end
do
    make(1)
    local junction
    for _,o in ipairs(s.targets) do if o.model=="bridge" then junction=o end end
    local t=a.cars[1]
    clear(1)
    assert(junction.health>0 and t.health>0)
    local x=t.x
    advance(120)
    assert(math.abs(t.x-x)>12)
    assert(W.damage(p,junction,50,"player",false,1))
    x=t.x
    advance(120)
    assert(a.railStopped and t.health>0 and t.vx==0 and t.x==x)
end
print("M04 terrain-dimmed HUD, 54/204 combatants, four radar sites and rail interdiction passed")
-- Towers, bridge piers and deck are separate solid objects. The open
-- space below a span and both flanking roads have to remain navigable.
make(1)
local function visible(x,y,z)
    return P.shot(x,4600,z,0,y-4600,0)>=1
end
local bridge=P.viaduct
local pier=bridge.halfSpan/bridge.spans
local px,pz=bridge.point(pier,-80)
local y=bridge.y-24
local q=1/math.sqrt(2)
assert(y>P.height(px,pz)+5)
assert(P.shot(px,y,pz,160*q,0,160*q)<.5)
local x,z=bridge.point(0,-80)
assert(P.shot(x,y,z,160*q,0,160*q)==1)
-- The AI approach envelope must protect both ends as well as the centre.
-- Player sweeps below use the actual narrow pillars, including on exit.
for i=0,bridge.spans do
    for offset=-80,80,10 do
        local a,b=bridge.point(bridge.halfSpan*(2*i/bridge.spans-1),offset)
        assert(P.flightFloor(a,b)>=bridge.y+7)
    end
end
x,z=bridge.point(0,0)
assert(P.height(x,z)<bridge.y-600)
assert(P.shot(x,bridge.y+120,z,0,-150,0)<.82)
assert(P.arm({x=x,y=bridge.y+120,z=z},0,-150,0)<.82)
local function bridgeCrashTick(u,y,dir)
    local jet={mission=4}
    P.reset(jet)
    jet.x,jet.z=bridge.point(u,-dir*240)
    jet.y,jet.speed=y,430
    jet.fx,jet.fy,jet.fz=dir*q,0,dir*q
    jet.rx,jet.ry,jet.rz=dir*q,0,-dir*q
    jet.ux,jet.uy,jet.uz=0,1,0
    for i=1,480 do
        if P.step(jet,{},1/120) then return i end
        if (jet.x-x+jet.z-z)*dir*q>=225 then return false end
    end
    error("aircraft did not cross the span")
end
for _,dir in ipairs({1,-1}) do
    assert(not bridgeCrashTick(0,y,dir))
    assert(not bridgeCrashTick(pier+17,y,dir))
    assert(not bridgeCrashTick(pier,bridge.y+32,dir))
    for _,v in ipairs({{pier,y},{pier+11,y},{0,bridge.y-3}}) do
        local tick=bridgeCrashTick(v[1],v[2],dir)
        assert(tick and tick>90 and tick<165,"wrong contact point on the viaduct")
    end
end
local top=P.height(-840,21630)
assert(P.shot(-840,top+52,21400,0,0,400)<.6)
assert(P.shot(-840,top+200,21400,0,0,400)==1)
for i,lane in ipairs(P.lanes) do
    for j=2,#lane do
        for side=-1,1 do
            local lastHeight
            for d=lane[j-1].arc,lane[j].arc,6 do
                local x,z=P.vehicle(lane,j,d,side*26)
                local y=P.height(x,z)
                assert(not lastHeight or math.abs(y-lastHeight)<=6*.17,"steep route "..i.."/"..j.." at "..x..", "..z)
                lastHeight=y
                assert(P.shot(x,y+7,z,0,-6,0)==1,"blocked route "..i.."/"..j.." at "..x..", "..z)
            end
        end
    end
end
for i=1,2 do
    if i==2 then O.skip(s,p,4) end
    for _,o in ipairs(s.targets) do
        if o.kind=='ground' then
            assert(visible(o.x,o.y,o.z),"covered target "..o.model.." at "..o.x..", "..o.z)
        end
    end
end
-- A full shuttle sweep on the rails, including both bridge abutments.
for travel=-P.shuttle.reach-132,P.shuttle.reach,4 do
    local x,y,z,u,v=P.train(P.shuttle.mid+travel)
    assert(math.abs(u*u+v*v-1)<1e-6 and y+1e-6>=P.surface(x,z)+1.9)
    assert(math.abs(y-bridge.y-2)<.01)
    assert(visible(x,y,z),"blocked rail at "..x..", "..z)
end
for i=1,1600 do
    local x,z=math.cos(i*.51)*28300,math.sin(i*2.11)*28200
    local y=P.height(x,z)
    assert(y>0 and y<=P.highest)
    local t=P.shot(x,y+250,z,0,-500,0)
    assert(t>0 and t<=.5)
end
print("M04 navigable roads, TGT lines of sight, viaduct, train, mountain surface and camera probes passed")
""")

# Exercise the actual menu, keys and rendering through the Forts callbacks.
def capture(name):
    for _,c in g.controls.items():
        if c.show and c.file and c.parent:
            assert Path(c.file).is_file(), c.file
    if '--preview' in sys.argv:
        snap('m04-'+name)


lua.execute("""
M.free=false M.level=2 M.missionMenu(4,false)
local step=AC6Weapons.step
function AC6Weapons.step(a,k,scene) pilot=a step(a,k,scene) end
function tap(...)
    for _,k in ipairs({...}) do OnKey(k,true) OnKey(k,false) run(2) end
end
run(3)
assert(M.page=='prep')
tap('enter','enter','enter')
assert(M.page=='wingplane')
tap('enter','enter')
assert(M.standby)
tap('enter') run(115,1/30)
assert(M.page=='departure' and AC6Departure.ready)
""")
for n in (2,3,1):
    g.tap(str(n))
    assert g.M.row==n and g.active(f'menu/m04/start{n}')
    capture('choice'+str(n))

lua.execute("""
tap('enter') run(6)
assert(pilot.mission==4 and not M.page and pilot.weapons.sipli.barto)
assert(pilot.startPoint==1 and AC6Camera.scene==P)
s=pilot.weapons a=s.sipli
tap("right") assert(s.operation==1)
tap("enter")
for _,op in ipairs({2,3,0,1}) do
    tap("right")
    assert(M.page=="pause" and s.operation==op and active("menu/m04/zh/objective"..op))
end
tap("left","enter")
s.radar=3 run(4)
assert(active('bay/barto/overview') and not active('bay/sipli/overview'))
""")
capture('overview')
lua.execute("""
s.radar=2 run(4)
assert(not active("bay/sipli/overview"))
s.radar=1 run(110,1/30)
assert(active('radio/zh_btGhost1'))
""")
capture('opening')
lua.execute("""
-- The slots for all ground types, their death feed, radar and markers
-- must be real project files, not UI-only labels or missing paths.
for _,name in ipairs({'watch','gate','pillbox','armory','barracks','antenna','water','train','gunpost','radar4'}) do
    assert(AC6Bartolomeo.sizes[name])
end
assert(O.skip(s,pilot,1)) run(6)
assert(AC6Sortie.save and AC6Sortie.save.cleared==1)
assert(active('hud_r_sipli_done1'))
assert(O.skip(s,pilot,2))
run(309,1/30)
assert(a.sweepTick and s.remaining==30 and AC6Sortie.save.cleared==3)
assert(active("finale/update"))
tap("enter")
assert(active("menu/m04/zh/objective4"))
tap("enter")
""")
capture('assault')
lua.execute("""
run(370,1/30)
assert(a.strigonAt)
for _,o in ipairs(s.targets) do
    if o.model=="mir" or o.model=="f16" or o.model=="sam" or o.model=="armory" then
        W.damage(pilot,o,25,'player',false,2)
    end
end
W.step(pilot,{tap=true},P)
-- Clear only the TGTs, leaving Strigon present for its retreat line.
for _,o in ipairs(s.targets) do
    if o.required and o.health>0 then assert(W.damage(pilot,o,55,'player',false,2)) end
end
run(4)
assert(s.finale.phase=="egress" and active("finale/clear"))
""")
capture('clear')
lua.execute("""
run(550,1/30)
assert(s.finale.phase=="egress")
assert(active('radio/zh_btRetreat1') or active('radio/zh_btRetreat2'))
""")
capture('retreat')
lua.execute("""
run(245,1/30)
E=AC6Debrief
assert(E.phase=='report' and E.mission==4 and E.replay==s.replay and E.f.track==a.track)
assert(active("finale/zhbarto") and active("finale/zhpanel4"))
assert(E.at<E.f.endTick and not active("finale/row_grounds"))
assert(E.timeline.own==0 and E.timeline.points==0 and #s.replay.events>0)
assert(E.stats.own>0 and E.f.score==E.stats.points+6500)
""")
capture('report_start')
lua.execute("""
local paid=AC6Hangar.credits
tap("x") assert(E.hidden)
tap("x") assert(not E.hidden)
run(580,1/30)
assert(E.done and E.at==E.f.endTick and AC6Hangar.credits==paid)
assert(active("finale/row_mir") and active("finale/row_f16") and active("finale/row_grounds"))
local stat=AC6Finale.replayStats(s.replay.events,E.f.endTick)
assert(stat.own==E.stats.own and stat.team==E.stats.team and stat.points==E.stats.points)
assert(AC6Finale.replayStats(s.replay.events,0,stat).own==0)
for m,row in pairs(stat.tally) do
    assert(row.n==E.stats.tally[m].n and row.value==E.stats.tally[m].value)
end
for i=0,3 do assert(stat.types[i]==E.stats.types[i]) end
""")
capture('report')
lua.execute("""
assert(AC6Hangar.aircraftState("Mirage2000-5")~="locked" and AC6Hangar.aircraftState("A-10A")~="locked")
tap("enter")
assert(E.phase=="licenses" and active("finale/zhlicenses"))
""")
capture('licenses')
lua.execute("""
tap("enter")
assert(E.phase=="thanks" and active("finale/zhthanks"))
tap("enter") run(4)
assert(M.page and not E.phase)
print("M04 in-menu wingman, deployment, pause goals, terrain, postbattle calls, report, licenses and exit passed")
""")
