"""Exercise Sipli in the dev tree or split Workshop build (--release), with mocked Forts IO."""
from pathlib import Path
import os,sys,subprocess

exec(Path('tools/check_render.py').read_text(encoding='utf8').split('scene = """')[0])
base=(dev/'tools/check.py').read_text(encoding='utf8').split("snap('launch')")[0]
base=base.replace('AC6Menu.home=function() AC6Music.startMatch() end','')
exec(base)
preview='--preview' in sys.argv
lua.execute("""
local baseLog=Log
function Log(s) if not s:find("playing") then baseLog(s) end end
local step=AC6Weapons.step
function AC6Weapons.step(a,k,scene) p=a step(a,k,scene) end
function tap(...)
    for _,k in ipairs({...}) do OnKey(k,true) OnKey(k,false) run(2) end
end
function hover(x,y)
    function GetMousePos() return Vec3(x*screenW/1920,y*screenH/1080) end
    run(1) GetMousePos=nil
end
local num=0
local lines={}
function StartStream(file,gain)
    num=num+1
    local n=file:match('/m03/line(%d+)')
    if n then lines[#lines+1]=n end
    return num
end
function StopStream(i) OnStreamComplete(i,false) end
function PlayMovie(parent,key,file)
    assert(not movie and frame==0 and not locked)
    assert(controls[key].file==AC6Media('menu/m03/screen')..'.png')
    movie={key=key,file=file,t=now,value=0}
end
function GetMovieTime(parent,key)
    assert(key==movie.key and frame==0)
    local last=({report=962,deploy=131,orbit=719,outro=62})[movie.file:match('m03/(%a+)')]
    return math.min(last/30,movie.value+(movie.paused and 0 or now-movie.t))
end
function PauseMovie(parent,key,pause)
    movie.value,movie.paused,movie.t=GetMovieTime(parent,key),pause,now
end
function EndMovie(parent,key)
    assert(key==movie.key and frame==0)
    movie=nil
end
P,M,B,W=AC6Sipli,AC6Menu,AC6Briefing,AC6Weapons
run(5)
tap('enter','down','enter','enter','d','d')
assert(M.page=='map' and M.row==3 and active('menu/m03/zh/hint'))
tap('enter')
assert(M.page=='intro' and active('menu/m03/intro'))
run(122)
assert(M.page=='brief' and movie.file:match('m03/report') and B.line==0)
run(180,1/30)
local t=B.position
paused=true run(10) assert(movie.paused and B.position==t and B.line==1)
paused=false run(830,1/30)
assert(B.clip=='deploy' and B.line==6 and movie.file:match('m03/deploy'))
run(120,1/30)
local orbit=movie
assert(B.clip=='orbit' and B.line==7)
run(880,1/30)
assert(movie~=orbit and B.clip=='orbit' and B.line==12 and active('menu/m03/zh/c12'))
assert(table.concat(lines,',')=='1,2,3,4,5,6,7,8,9,10,11,12')
tap('enter')
assert(movie.file:match('m03/outro') and lines[13]=='13')
run(66,1/30)
assert(M.page=='prep' and active('menu/m03/zh/prep2') and not movie)
-- The fallback and the skip key do not require a working movie API.
PlayMovie=nil
tap('down','down','enter')
assert(active('menu/m03/world'))
run(356,1/30)
assert(active('menu/m03/plain') and active('menu/m03/zh/c2'))
tap('space','up','up','enter','enter','enter') run(15)
assert(M.page=='wingplane')
tap('enter','enter')
assert(M.standby and active('menu/m03/zh/standby'))
tap('enter')
assert(not AC6Departure.ready and not active('menu/m03/start1'))
run(210)
assert(AC6Departure.ready and M.row==1 and active('menu/m03/start1'))
tap('up') assert(M.row==3 and active('menu/m03/start3'))
tap('a') assert(M.row==2)
tap('left','1') assert(M.row==1)
tap('numpad2') assert(M.row==2)
tap('numpad3') assert(M.row==3)
hover(1448,569) assert(M.row==2)
hover(203,385) assert(M.row==1)
tap('down','down')
assert(M.page=='departure' and M.row==3 and active('menu/m03/start3'))
""")
if preview: snap('sipli-select')
lua.execute("""
function GetMousePos() return Vec3(screenW*.46,screenH*.34) end
tap("mouse left") GetMousePos=nil run(3)
function airborne(point)
    local x,z=P.position(point)
    assert(not M.page and p.mission==3 and p.startPoint==point)
    assert(p.x==x and math.abs(p.z-z)<60 and not p.gear and not p.runway)
    assert(AC6Camera.scene==P and p.heading==0 and math.abs(AC6Flight.altitude(p.y,p)-4477)<1)
    local s=p.weapons
    assert(s.solo and not s.raid and not s.finale)
    assert(not s.awaitingRetreat)
    if p.practice then
        assert(#s.friends==1 and #s.targets==0 and not s.sipli and s.friends[s.wingman].role=="wing" and not s.stations and s.objectives==0)
    else
        assert(s.sipli and #s.targets==120 and #s.friends==28 and s.objectives==57)
        local wing=s.friends[s.wingman]
        assert(wing and wing.role=="wing" and wing.name=="SHAMROCK" and wing.callsign=="Garuda2")
        assert(wing.z<p.z and s.wing=="cover")
        assert(s.remaining==57 and s.operation==0 and s.sipli.cleared==0)
        assert(s.selected and s.selected.model=="f4e")
        if point==3 then
            local t=s.selected
            local distance=math.sqrt((p.x-t.x)^2+(p.y-t.y)^2+(p.z-t.z)^2)
            assert(math.abs(distance*AC6Flight.feetPerMetre-38580)<220,distance)
        end
        local ground,air,required={0,0},{0,0},{0,0,0}
        for side,group in ipairs({s.targets,s.friends}) do
            for id,t in ipairs(group) do
                assert((t==wing or t.zone>=1 and t.zone<=3) and t.id==id and t.health==t.maxHealth)
                assert((t.role~="wing" or t==wing) and t.role~="windhover")
                if t.kind=="ground" then
                    assert(P.isLand(t.x,t.z) and t.y==P.surface(t.x,t.z)+1.5,t.model.." at "..t.x.."/"..t.z)
                    assert(not W.eligible(t,2) and W.eligible(t,1))
                    ground[side]=ground[side]+1
                else
                    assert(t.kind=="air" and t.y>P.height(t.x,t.z)+70)
                    air[side]=air[side]+1
                end
                if t.required then required[t.zone]=required[t.zone]+1 end
            end
        end
        local airTgt,landTgt,counts=0,0,{}
        for _,t in ipairs(s.targets) do
            local label=t.zone..t.model
            counts[label]=(counts[label] or 0)+1
            if t.required then
                if t.kind=="air" then airTgt=airTgt+1 else landTgt=landTgt+1 end
            end
        end
        assert(airTgt==16 and landTgt==41)
        assert(counts["1howitzer"]==8 and counts["2ah64"]==8 and counts["3launcher"]==8)
        assert(counts["3tower"]==2 and counts["3sub"]==1 and counts["1apc"]==9)
        assert(ground[1]==100 and ground[2]==18 and air[1]==20 and air[2]==10)
        for zone,n in ipairs({45,34,41}) do
            local enemies,allies=0,0
            for _,t in ipairs(s.targets) do if t.zone==zone then enemies=enemies+1 end end
            for _,t in ipairs(s.friends) do if t.zone==zone then allies=allies+1 end end
            assert(enemies==n and allies==({12,6,9})[zone])
        end
        for i=77,100 do
            local t=s.targets[i]
            assert(t.kind=="ground" and not t.required and t.z>({7500,7000,8500})[t.zone])
            for _,u in ipairs(s.targets) do
                if u~=t and u.kind=="ground" then assert((u.x-t.x)^2+(u.z-t.z)^2>250^2) end
            end
        end
        assert(counts["1mir"]==4 and counts["3mir"]==4 and not counts["2mir"])
        for _,t in ipairs(s.targets) do
            if t.model=="mir" or t.model=="ah64" then assert(t.required) end
        end
        assert(#s.stations==2 and s.esmRadius==1250)
        for i,dish in ipairs(s.stations) do
            assert(dish.model=="esm" and dish==s.friends[dish.id] and dish.zone==i+1)
            local level=AC6Brillante.level(s,dish.x,dish.z)
            assert(level>=1)
            dish.health=0
            assert(AC6Brillante.level(s,dish.x,dish.z)==level-1)
            dish.health=dish.maxHealth
        end
        for i,n in ipairs({20,20,17}) do
            local zone=s.sipli.zones[i]
            assert(zone.left==n and zone.total==n and required[i]==n)
        end
    end
    assert(p.remainingTicks<=30*60*120 and p.remainingTicks>29*60*120)
end
airborne(3)
""")
if preview: snap('sipli-west')
lua.execute("""
tap('right') assert(p.weapons.operation==1)
tap('enter')
for _,op in ipairs({2,3,0,1}) do
    tap('right')
    assert(M.page=='pause' and p.weapons.operation==op and active('menu/m03/zh/objective'..op))
end
tap('left','enter') assert(p.weapons.operation==0 and not M.page)
p.weapons.radar=2 run(2)
assert(not active('bay/vitoze/overview'))
for _,name in ipairs({'warlock','quox','steel'}) do assert(not active("hud_w_"..name)) end
p.weapons.radar=3 run(2)
assert(active('bay/sipli/overview') and not active('bay/vitoze/overview'))
p.weapons.radar=1 run(2)
local savedZ=p.z
tap('enter','down','down','down','enter')
assert(M.page=='prep' and M.mission==3 and AC6Sortie.saved)
tap('up','enter','enter') run(3)
assert(p.z>=savedZ and p.startPoint==3)
tap('enter','down','down','enter') run(3)
airborne(3)
-- Real retry input after completing A. Mutate both sides, then make sure
-- even a second retry uses a fresh copy of the original world.
do
    local S=AC6Sortie
    local s=p.weapons
    local id
    for _,o in ipairs(s.targets) do
        if o.zone==2 and o.model=="tank" then id=o.id end
        if o.zone==1 and o.required then W.damage(p,o,50,"player",false,1) end
    end
    local target=s.targets[id]
    target.health=target.health-1
    s.friends[14].health=3
    s.friends[15].health=0
    s.racks[1].ammo=42
    s.operation=2
    p.damage=27
    run(3)
    local saved=assert(S.save).pilot
    local frozen=saved.weapons
    assert(S.save.cleared==1 and frozen.sipli.zones[1].cleared)
    assert(frozen~=s and frozen.targets[id]~=target and frozen.friends[14]~=s.friends[14])
    assert(frozen.stations[1]==frozen.friends[frozen.stations[1].id])
    assert(not frozen.selected or frozen.targets[frozen.selected.id]==frozen.selected)
    local kills=M.stats[3]
    for attempt=1,2 do
        W.damage(p,s.targets[id],10,"player",false,2)
        s.friends[14].health=0
        s.friends[14].x=-6300
        s.racks[1].ammo=15
        if attempt==1 then p.damage=100 else p.y=0 end
        run(3)
        assert(AC6Crash.active)
        run(115,1/30)
        tap("enter")
        run(3)
        assert(not AC6Crash.active and p~=saved and p.weapons~=s)
        s=p.weapons
        assert(s.sipli.cleared==1 and s.sipli.zones[1].left==0 and s.operation==2)
        assert(active("hud_r_sipli_done1") and not active("hud_r_sipli_done2"))
        for _,t in ipairs(s.targets) do if t.zone==1 then assert(t.health==0) end end
        tap("left") assert(s.operation==0)
        tap("right") assert(s.operation==2)
        assert(s.tick>=frozen.tick and s.tick<frozen.tick+50 and p.damage==27)
        assert(s.targets[id].health==frozen.targets[id].health and s.targets[id].health>0)
        assert(s.friends[14].health==3 and s.friends[15].health==0)
        assert(math.abs(s.friends[14].x-frozen.friends[14].x)<5)
        assert(s.racks[1].ammo==42 and M.stats[3]==kills and saved.score==p.score)
        assert(s.summary.total==frozen.summary.total and s.summary~=frozen.summary)
    end
    for _,o in ipairs(s.targets) do
        if o.zone==3 and o.required then W.damage(p,o,50,"player",false,1) end
    end
    run(2)
    assert(S.save.cleared==2 and S.save.pilot~=saved and S.save.pilot.weapons.sipli.complete)
    assert(AC6SipliOps.skip(s,p,4))
    run(3)
    tap("enter","down","enter")
    run(3)
    assert(p.weapons.sipli.complete and not p.weapons.sipli.sweepTick)
    tap("enter","down","down","enter")
    run(3)
    assert(not S.save and not p.weapons.sipli.complete)
end
-- Independently verify an air start from each point and each pair of operations.
for point=1,3 do
    local a={score=0,mission=3,startPoint=point}
    P.reset(a) W.reset(a)
    local s=a.weapons
    local home=point==1 and s.friends[1] or s.stations[point-1]
    a.x,a.z=home.x,home.z
    for j=1,12 do W.step(a,{},P) end
    assert(s.esm==(point==1 and 0 or 1) and s.sipli.message==point+4)
    assert(not W.damage(a,s.targets[1],0,"ally"))
    for i=1,3 do
        local op=(point+i-2)%3+1
        local extra
        for _,t in ipairs(s.targets) do
            if t.zone==op and not t.required and t.health>0 then extra=t break end
        end
        assert(extra)
        s.operation,s.selected,s.manual=op,extra,true
        extra.visible,extra.locked,extra.secondary=true,true,true
        s.queue={{target=extra,slot=2,due=s.tick+1}}
        s.candidates,s.salvo={extra},{extra}
        local total=(s.summary and s.summary.total or 0)
        local score=a.score
        for _,t in ipairs(s.targets) do
            if t.zone==op and t.required then
                total,score=total+1,score+t.points
                assert(W.damage(a,t,10,i==1 and "ally" or "player"))
                assert(not W.damage(a,t,10,"player"))
            end
        end
        assert(s.sipli.cleared==i and s.sipli.zones[op].left==0)
        assert(s.operation==0 and not s.selected and not s.manual)
        assert(not extra.locked and not extra.visible and not extra.secondary)
        assert(#s.salvo+#s.queue+#s.candidates==0)
        assert(a.score==score and s.summary.total==total)
        for _,t in ipairs(s.targets) do
            assert((t.health<=0)==(s.sipli.zones[t.zone].cleared~=nil))
        end
        for _,dir in ipairs({"left","right"}) do
            local step=dir=="right" and 1 or -1
            local expect=0
            repeat
                repeat expect=(expect+step)%4 until expect==0 or not s.sipli.zones[expect].cleared
                AC6Orders.input(a,{},dir,true)
                assert(s.operation==expect)
            until expect==0
        end
        for mode=1,3 do
            s.radar=mode
            AC6Draw.begin() AC6Radar.hud(a,mode==2) AC6Draw.finish()
            assert(active(mode==2 and "hud_r_alert_sipli0" or "hud_r_sipli0"))
            for id,zone in ipairs(s.sipli.zones) do
                assert((active("hud_r_sipli_done"..id)~=nil)==(zone.cleared~=nil))
            end
        end
        if i==1 then assert(not s.sipli.complete)
        elseif i==2 then assert(s.sipli.complete and s.remaining>0)
        else assert(s.remaining==0 and not s.awaitingRetreat) end
        W.step(a,{},P)
        AC6Finale.step(s,a)
        assert(#s.targets==120 and not s.finale and not s.raid)
    end
end
-- A blast clearing A still scores an escort caught in that same explosion.
-- An untouched escort is withdrawn, and the pilot's selection of B survives.
do
    local a={score=0,mission=3}
    P.reset(a) W.reset(a)
    local s=a.weapons
    local last,extra
    for _,t in ipairs(s.targets) do
        if t.zone==1 then
            if t.required then
                if not last then last=t else W.damage(a,t,t.health,"skip") end
            elseif not extra then extra=t end
        end
    end
    s.operation=2
    extra.x,extra.y,extra.z=last.x+1,last.y,last.z
    local bomb={kind=2,x=last.x,y=last.y,z=last.z,profile={radius=25,damage=6}}
    assert(W.splash(a,bomb,nil,P))
    assert(s.operation==2 and s.sipli.zones[1].cleared and s.summary.total==2)
    assert(a.score==last.points+extra.points and not s.lastMissileHit)
    for _,t in ipairs(s.targets) do assert((t.health==0)==(t.zone==1)) end
end
-- Move through the west radar, enter C once, clear C, let the column
-- respond, and clear A. Redrawing a frozen frame must not replay audio.
do
    local a={score=0,mission=3,startPoint=3}
    P.reset(a) W.reset(a)
    local s=a.weapons
    local dish=s.stations[2]
    local lead
    for _,o in ipairs(s.friends) do if o.callsign=="steel" then lead=o end end
    assert(lead and lead.zone==3)
    local fx={}
    local original=StartStream
    function StartStream(file,volume)
        local cue=file:match('/finale/(.-)%.mp3')
        if cue and volume>0 then fx[#fx+1]=cue end
        return original(file,volume)
    end
    local function hud()
        for i=1,3 do AC6Draw.begin() AC6Debrief.hud(a) AC6Draw.finish() end
    end
    local function clear(op)
        for _,t in ipairs(s.targets) do
            if t.zone==op and t.required then W.damage(a,t,10,"player") end
        end
    end
    a.x,a.z=dish.x,dish.z
    for i=1,12 do W.step(a,{},P) end
    assert(s.esm==1 and s.sipli.message==7)
    hud()
    assert(active('hud_w_sipli7') and #fx==0)
    assert(AC6Brillante.level(s,dish.x-1250,dish.z)==1)
    assert(AC6Brillante.level(s,dish.x-1251,dish.z)==0)
    clear(3) hud()
    assert(active('hud_w_sipli3') and #fx==1 and fx[1]=='mission_clear')
    for i=1,1199 do W.step(a,{},P) end
    assert(not lead.assistZone)
    local x=lead.x
    for i=1,60 do W.step(a,{},P) end
    assert(lead.assistZone==1 and lead.x>x+3 and not dish.assistZone)
    clear(1) hud()
    assert(#fx==2 and fx[2]=='mission_clear')
    s.tick=s.sipli.complete+1607
    hud()
    assert(#fx==2 and not active('finale/update'))
    s.tick=s.tick+1
    AC6Finale.step(s,a)
    hud()
    assert(#fx==3 and fx[3]=='update' and active('finale/update'))
    s.tick=s.tick+360
    hud()
    assert(#fx==3 and not active('finale/update') and not s.finale)
    StartStream=original
end
-- Put all three lanes inside the same launch cone. Both the seeker and
-- pad selection must ignore the other two, while HUD contacts stay live.
for mode=1,2 do
    local a={score=0,mission=3,startPoint=3}
    P.reset(a) W.reset(a)
    local s=a.weapons
    local wing=s.friends[s.wingman]
    local keys,first={},{}
    local n=0
    for _,t in ipairs(s.targets) do
        if t.required and t.kind=="air" then
            n=n+1
            t.x,t.y,t.z=a.x+13*(n-8),a.y,a.z+1580
            first[t.zone]=first[t.zone] or t
        end
    end
    s.selected=first[1]
    s.mode=mode
    for i=1,80 do W.step(a,keys,P) end
    assert(s.selected.locked and s.selected.zone==1)
    local function turn(key)
        AC6Orders.input(a,keys,key,true)
        AC6Orders.input(a,keys,key,false)
    end
    turn("left")
    assert(s.operation==3 and not s.selected and #s.salvo==0)
    for _,t in ipairs(s.targets) do
        if t.zone~=3 then assert(not t.locked and not t.secondary and not t.since) end
    end
    s.designate=first[2].id
    for i=1,80 do W.step(a,keys,P) end
    assert(s.selected.zone==3 and s.selected.locked and first[2].visible)
    assert(#s.salvo==(mode==2 and 4 or 1))
    for _,t in ipairs(s.salvo) do assert(t.zone==3) end
    turn("up") W.step(a,keys,P)
    assert(wing.tactic=="attack" and s.targets[wing.focus].zone==3)
    turn("down") W.step(a,keys,P)
    assert(wing.tactic=="formation" and s.wing=="cover")
    for i=1,6 do
        W.press(a,keys,"x") W.step(a,keys,P)
        assert(s.selected.zone==3)
    end
    if mode==2 then
        -- Cycling uses the moving contacts' screen positions. The last
        -- pick can be an out-of-range F-4E instead of a close Mirage.
        -- Designate a member of the four-ship group for the salvo test.
        local escort
        for _,o in ipairs(s.targets) do
            if o.zone==3 and o.model=="f4e" then escort=o break end
        end
        s.designate,s.scan=escort.id,0
        W.step(a,keys,P)
        assert(s.selected==escort and not escort.inRange and #s.salvo==0)
        s.designate,s.scan=first[3].id,0
        for i=1,84 do W.step(a,keys,P) end
        assert(s.selected==first[3] and #s.salvo==4)
        s.racks[2].profile.interval=12
        W.step(a,{launch=2},P)
        assert(#s.queue==3)
    end
    turn("left")
    assert(s.operation==2 and #s.queue==0 and #s.salvo==0)
    for i=1,80 do W.step(a,keys,P) end
    assert(s.selected and s.selected.zone==2 and s.selected.locked)
    if mode==2 then assert(#s.shots==1 and s.shots[1].target.zone==3) end
    turn("right") turn("right")
    assert(s.operation==0)
    s.designate=first[1].id
    W.step(a,keys,P)
    assert(s.selected.zone==1)
end
-- Pull the opening pair south, then return to the fight. Fixed-wing
-- defenders should turn back under their own power, even if a pursuing
-- friendly offers a target outside the assigned operation.
do
    local centres={{-1200,5400},{2230,4800},{-3720,7050},{-1500,10100}}
    for _,zone in ipairs({1,3,4}) do
        local a={score=0,mission=3}
        P.reset(a) W.reset(a)
        local s,c=a.weapons,centres[zone]
        if zone==4 then assert(AC6SipliOps.skip(s,a,4)) end
        local jets,returned,intercepted={},false,false
        for _,t in ipairs(s.targets) do
            if t.role and t.zone==zone then
                jets[#jets+1]=t
                t.nextShot=999999
            else t.health=0 end
        end
        for _,t in ipairs(s.friends) do t.health=0 end
        assert(#jets>=6)
        local bait=s.friends[1]
        bait.kind,bait.zone,bait.health,bait.model="air",zone,9,"f16"
        bait.x,bait.y,bait.z=c[1],1410,c[2]-4400
        bait.route,bait.leg={},1 -- stationary target with no flight AI
        for tick=1,100*120 do
            s.tick=tick
            if tick<60*120 then
                a.z,a.fz=-7400-180*tick/120,-1
            else
                a.x,a.y,a.z,a.fz=c[1],1420,c[2]-500,1
            end
            W.advanceMission(s,P,a)
            for _,t in ipairs(jets) do
                if t.prevX then assert((t.x-t.prevX)^2+(t.z-t.prevZ)^2<=5.01^2) end
                t.prevX,t.prevZ=t.x,t.z
                local radius2=(t.x-c[1])^2+(t.z-c[2])^2
                -- Some Mirages enter from north of the patrol perimeter.
                if tick>12*120 then assert(radius2<2700^2,t.model.." left zone "..zone) end
                if t.returning then returned=true end
                if tick>60*120 and (t.tactic=="headOn" or t.tactic=="six") then intercepted=true end
            end
        end
        assert(returned and intercepted)
    end
end
-- A nearer aircraft outside the patrol must not suppress a legal attack.
do
    local a={score=0,mission=3}
    P.reset(a) W.reset(a)
    local s=a.weapons
    local guard
    for _,t in ipairs(s.targets) do
        if t.zone==1 and t.model=="mir" and t.slot==2 then guard=t end
    end
    guard.x,guard.z,guard.vx,guard.vz=-1200+2000,5400,-220,0
    local function decoy(id,x)
        local t=s.friends[id]
        t.kind,t.model,t.zone,t.health="air","f16",1,9
        t.x,t.y,t.z=-1200+x,guard.y,5400
        t.route,t.leg={},1
    end
    decoy(1,2600)
    decoy(2,300)
    s.tick=1
    W.advanceMission(s,P,a)
    assert(guard.engage==2)
end
-- Switching to an incompatible weapon must leave every objective marked,
-- even for a stale primary and several distant vehicles in one formation.
do
    local D=AC6Draw
    local a={score=0,mission=3,remainingTicks=216000}
    P.reset(a) W.reset(a)
    local s=a.weapons
    local t,u=s.targets[1],s.targets[2]
    assert(t.required and u.required and t.kind=="ground" and u.kind=="ground")
    s.mode,s.friends,s.wingman,s.targets,s.selected=2,{},nil,{t,u},t
    W.equip(s,1)
    t.x,t.y,t.z,t.visible=a.x,a.y,a.z+1000,true
    u.visible=false
    local function render()
        D.begin()
        W.hud(a,a)
        D.finish()
        return active("hud_w_blocked"),active("hud_w_tgt")
    end
    local x,tag=render()
    local k=math.min(D.h/1080,D.w/1580)
    assert(x and tag and x.size.x==math.floor(32*k+.5) and x.size.y==x.size.x)
    assert(x.color[4]==132 and tag.color[4]==250 and not W.eligible(t,2,s))
    assert(tag.pos.x<x.pos.x and tag.pos.y<x.pos.y)
    s.selected=nil
    local behind=D.behindPanel
    D.behindPanel=function() return true end
    x,tag=render()
    D.behindPanel=behind
    assert(x.color[4]==66 and tag.color[4]==125)
    s.operation=2
    x,tag=render()
    assert(x.color[4]==40 and tag.color[4]==75)
    s.operation=0
    t.z=a.z+6200
    u.x,u.y,u.z,u.visible,u.formation=a.x+510,a.y,t.z,true,t.formation
    assert(t.formation)
    x,tag=render()
    assert(x.color[4]>0 and x.color[4]<132 and tag.color[4]==250)
    local function count(file)
        local n=0
        for _,q in pairs(controls) do
            if q.show and q.file==AC6Media(file)..".png" then n=n+1 end
        end
        return n
    end
    assert(count("hud_w_blocked")==2 and count("hud_w_tgt")==2)
    t.required,u.required=false,false
    x,tag=render()
    assert(x and not tag and count("hud_w_blocked")==2)
    s.mode=1
    render()
    assert(count("hud_w_ground")==2)
    s.mode=2
    u.visible=false
    t.kind,t.model,t.required="air","mir",true
    W.equip(s,2)
    x,tag=render()
    assert(x and tag and not W.eligible(t,2,s))
    W.equip(s,3)
    x,tag=render()
    assert(not x and tag and W.eligible(t,2,s))
    s.mode=1
    x,tag=render()
    assert(not x and tag)
end
-- Fire one real MSSL at the first tank, then call a separate B operation.
do
    local a={score=0,mission=3}
    P.reset(a) W.reset(a)
    local s=a.weapons
    local t=s.targets[1]
    a.x,a.y,a.z=t.x,t.y+180,t.z-1750
    local r=math.sqrt(180^2+1750^2)
    a.fx,a.fy,a.fz=0,-180/r,1750/r
    a.ux,a.uy,a.uz=0,a.fz,-a.fy
    s.selected=t
    for i=1,120 do W.step(a,{},P) end
    assert(t.locked)
    W.step(a,{launch=1},P)
    for i=1,500 do W.step(a,{},P) end
    assert(t.health==0 and a.score==150 and s.sipli.zones[1].left==19)
    s.operation,s.charge=2,1
    local keys={}
    AC6Orders.input(a,keys,"up",true)
    for i=1,75 do W.step(a,keys,P) end
    assert(s.support and #s.support.targets==4 and s.charge<1)
    for _,id in ipairs(s.support.targets) do assert(s.targets[id].zone==2) end
end
-- Let the columns fight without intervention. Check both bridge decks,
-- two Apache flights, and live engagements on the far side of the river.
do
    local a={score=0,mission=3}
    P.reset(a) W.reset(a)
    local s=a.weapons
    local moved,damaged,attack={},{},{}
    local crossed,engaged,helis={},{},{}
    for i=1,480*120 do
        s.tick=i
        W.advanceMission(s,P,a)
        if i==46*120 then
            for _,t in ipairs(s.targets) do
                if t.health>0 then assert(not t.intercept) end
            end
        end
        if i%120==0 then
            for _,shot in ipairs(s.sipli.shells) do
                if not shot.player then
                    local unit=(shot.ally and s.targets or s.friends)[shot.target]
                    attack[(shot.ally and "F" or "E")..unit.zone]=true
                    local firer=s.targets[shot.source]
                    if not shot.ally and firer.flight then
                        assert(unit.kind=="ground" and unit.zone==2)
                        helis[firer.id]=firer.flight
                    elseif not shot.ally and crossed[firer.id] and firer.leg>2 then
                        engaged[firer.zone]=true
                    end
                end
            end
            for side,list in ipairs({s.targets,s.friends}) do
                for _,t in ipairs(list) do
                    if t.kind=="ground" then
                        assert(t.y==P.surface(t.x,t.z)+1.5)
                        if not P.isLand(t.x,t.z) then
                            assert(t.route and t.leg==2 and t.model=="tank" and t.y==13.5)
                            local deck=P.crossings[t.zone==2 and 2 or 1]
                            assert(math.abs(t.x-deck[1])<19)
                            crossed[t.id]=true
                        end
                        if t.z>t.homeZ+100 then moved[t.zone]=true end
                    end
                    if t.health<t.maxHealth then damaged[side]=true end
                end
            end
        end
    end
    local total={0,0}
    for _,flight in pairs(helis) do total[flight]=total[flight]+1 end
    assert(total[1]==4 and total[2]==4)
    assert(engaged[1] and engaged[2] and engaged[3])
    assert(not s.sipli.complete)
    for z=1,3 do assert(attack["E"..z] and attack["F"..z],z) end
    assert(moved[1] and moved[2] and moved[3] and damaged[1] and damaged[2])
    assert(#s.targets==120 and #s.friends==28 and not s.finale and not s.raid)
end
-- Win each pair in both orders without the console. The remaining force
-- withdraws before the clock changes. Reuse player inventory, not target IDs.
do
    local F=AC6Finale
    for first=1,3 do
        for second=1,3 do
            if first~=second then
                local a={score=0,mission=3,startPoint=first}
                P.reset(a) W.reset(a)
                local s=a.weapons
                local ops=s.sipli
                a.damage,a.remainingTicks=31,45678
                s.racks[1].ammo=63
                local wing=s.friends[s.wingman]
                wing.health=2
                local function clear(zone)
                    for _,o in ipairs(s.targets) do
                        if o.zone==zone and o.required then W.damage(a,o,50,"player",false,1) end
                    end
                end
                s.tick=9120
                clear(first)
                F.step(s,a)
                assert(ops.cleared==1 and not ops.complete)
                s.tick=s.tick+10320
                clear(second)
                assert(ops.cleared==2 and ops.complete==s.tick)
                local score,charge,summary=a.score,s.charge,s.summary.total
                s.operation=6-first-second
                local old=s.targets[1]
                s.queue={{target=old}} s.shots={{}} s.airMissiles={{}} ops.shells={{}} s.support={mode="attack"}
                s.tick=ops.complete+599 F.step(s,a)
                assert(#s.targets==120 and not ops.regroup)
                s.tick=s.tick+1 F.step(s,a)
                assert(not s.support and ops.regroup and #s.queue==0 and #s.targets==0)
                assert(#s.shots+#s.airMissiles+#ops.shells==0 and not s.selected)
                s.tick=ops.complete+1607 F.step(s,a)
                assert(not ops.sweepTick and a.remainingTicks==45678)
                s.tick=s.tick+1 F.step(s,a)
                assert(ops.sweepTick==s.tick and a.remainingTicks==144000 and s.operation==0)
                assert(a.damage==31 and a.score==score and s.racks[1].ammo==63 and s.charge==charge)
                assert(s.friends[s.wingman]==wing and wing.health==2 and s.summary.total==summary)
                local stopped={}
                local back=6-first-second
                for _,o in ipairs(s.friends) do
                    if o.zone==back then
                        assert(o.hold and o.vx==0 and o.vy==0 and o.vz==0 and not o.assistZone)
                        stopped[o.id]={o.x,o.y,o.z,o.reload,o.nextShot}
                    elseif o.zone then
                        assert(not o.hold and o.assistZone==4)
                        if o.kind=="ground" then assert(o.route and o.leg==1) end
                    end
                end
                assert(#s.stations==(back==1 and 2 or 1))
                for _,dish in ipairs(s.stations) do assert(not dish.hold and dish.zone~=back) end
                local plan={mode="attack",operation=0,started=s.tick}
                AC6CombatAI.attackPlan(s,a,plan)
                for id in pairs(plan.assignments) do assert(not stopped[id]) end
                local cnt={}
                assert(#s.targets==41)
                for i,o in ipairs(s.targets) do
                    assert(o.zone==4 and o.id==i and o.health>0 and o.z>8200)
                    if i>=26 and i<=33 then
                        assert(not o.required and o.kind=="ground" and o.z>11000)
                        for _,u in ipairs(s.targets) do
                            if u~=o and u.kind=="ground" then assert((u.x-o.x)^2+(u.z-o.z)^2>300^2) end
                        end
                    end
                    if o.required then cnt[o.model]=(cnt[o.model] or 0)+1 end
                    if o.kind=="ground" then
                        assert(P.isLand(o.x,o.z) and o.y==P.surface(o.x,o.z)+1.5)
                        assert(W.eligible(o,1,s) and not W.eligible(o,2,s))
                    end
                end
                assert(cnt.mir==4 and cnt.container==6 and cnt.tent==3 and cnt.vehicle==2 and cnt.storage==1)
                assert(s.objectives==16 and s.remaining==16 and not s.finale)
                assert(not AC6SipliOps.skip(s,a,first))
                assert(not W.damage(a,old,99,"player",false,1))
                for i=1,30 do W.step(a,{},P) F.step(s,a) end
                for i=1,7 do W.damage(a,s.targets[i],10,'player',false,0) end
                assert(not ops.halfAt)
                W.damage(a,s.targets[8],10,'ally')
                assert(ops.halfAt==s.tick and s.remaining==8)
                local half=ops.halfAt
                s.tick=s.tick+180
                for _,o in ipairs(s.targets) do
                    if o.required and o.health>0 then
                        assert(not s.finale)
                        W.damage(a,o,99,"player",false,o.kind=="air" and 2 or 1)
                        F.step(s,a)
                    end
                end
                assert(ops.halfAt==half and s.remaining==0 and s.finale.phase=="egress")
                assert(s.finale.bonus==5200 and s.finale.wing and s.finale.damage==31)
                assert(s.finale.score==F.results(s).points+5200 and s.finale.operations[6-first-second].cleared==nil)
                assert(F.clock(s,1)==a.remainingTicks)
                local z=wing.z
                local points,stock=a.score,s.racks[1].ammo
                for i=1,45 do W.step(a,{launch=i==1 and 1 or nil,mouseleft=true},P) F.step(s,a) end
                assert(wing.z~=z and #s.shots>1 and #s.airMissiles==0 and s.racks[1].ammo==stock-1)
                assert(a.score==points and s.finale.score==F.results(s).points+5200)
                for id,b in pairs(stopped) do
                    local o=s.friends[id]
                    assert(o.x==b[1] and o.y==b[2] and o.z==b[3] and o.reload==b[4] and o.nextShot==b[5])
                end
                s.finale.exitLeft=1 F.step(s,a)
                assert(s.finale.phase=="clear")
            end
        end
    end
end
-- Let the columns cross both decks and check for ground fire from the
-- far bank. Disable incoming fire so every surviving route can be tested.
do
    local function noop() return false end
    for back=1,3 do
        local a={score=0,mission=3,startPoint=1}
        P.reset(a) W.reset(a)
        local s=a.weapons
        -- Begin at the friendly hold line or after the C detachment has
        -- moved to reinforce Warlock.
        for _,o in ipairs(s.targets) do
            o.reload=9999999
            if o.zone~=back and o.required then W.damage(a,o,99,"skip") end
        end
        for i=1,120*126 do
            s.tick=i
            AC6SipliOps.step(s,a,noop,noop,noop,noop,noop,noop)
        end
        assert(AC6SipliOps.skip(s,a,4))
        for _,o in ipairs(s.targets) do o.health,o.reload=999,9999999 end
        local fired={}
        for i=1,120*520 do
            s.tick=s.tick+1
            AC6SipliOps.step(s,a,noop,noop,noop,noop,noop,noop)
            for _,shot in ipairs(s.sipli.shells) do
                if shot.ally and shot.age==1 then
                    local o=s.friends[shot.source]
                    assert(o.zone~=back and not o.hold)
                    if o.kind=="ground" then fired[o.zone]=true end
                end
            end
        end
        for _,o in ipairs(s.friends) do
            if o.kind=="ground" and not o.hold then
                assert(o.leg>#o.route and o.z>9000 and fired[o.zone],o.id)
                assert(P.isLand(o.x,o.z) and o.y==P.surface(o.x,o.z)+1.5)
            end
        end
    end
end
-- Walk the actual radio scheduler. Menus and extra redraws do not count
-- as extra calls. First and second winners may be any pair of zones.
do
    local a={score=0,mission=3,startPoint=1}
    local voice,old={},StartStream
    local D,R=AC6Draw,AC6Radio
    local s
    function StartStream(file,gain)
        local name=file:match('/radio/(%w+)%.mp3')
        if name then
            assert(not AC6RadioClips[name].textOnly)
            voice[name]=(voice[name] or 0)+1
        end
        return 83
    end
    local function at(time)
        s.tick=math.floor(time*120+.5)
        for n=1,2 do D.begin() R.hud(a,{}) D.finish() end
    end
    for id=1,3 do
        R.reset() P.reset(a) W.reset(a)
        s,voice=a.weapons,{}
        s.operation=id
        local z=s.sipli.zones[id]
        z.started=3600
        for i=1,850 do at(i/10) end
        for _,name in ipairs({"spGhost","spCenter","spWest","spEast","spProtect","spPick","spOdds","spForces","spBet","spSurround","spID"}) do
            assert(voice[name]==1,name)
        end
        assert(voice[({"spBridge","spQuoxCall","spWestCall"})[id]]==1)
        z.left=4
        local brief=false
        for i=851,1100 do
            at(i/10)
            if id==1 and active("radio/zh_spWarlockPush1") then brief=true end
        end
        if id==1 then assert(brief and voice.spWarlockPush==1)
        elseif id==2 then assert(voice.spQuoxCharge==1)
        else assert(voice.spSteelHalf==1 and voice.spYellow==1 and voice.spStrike==1) end
        z.left=z.total
        assert(AC6SipliOps.skip(s,a,id))
        at(110.5)
        -- B and C still have a speaker on the air at victory. Check both
        -- sides of the handoff instead of requiring an immediate cut.
        local won=({"spWarlockWon","spQuoxWon","spSteelWon"})[id]
        if id==1 then assert(active("radio/zh_"..won.."1"))
        else
            local prev=id==2 and "spQuoxCover1" or "spHowitzers2"
            assert(not voice[won] and active("radio/zh_"..prev))
        end
        local showed=false
        for i=1106,1399 do
            at(i/10)
            if active("radio/zh_"..won.."1") then showed=true end
        end
        assert(voice[won]==1 and showed)
        assert(voice[id==2 and "spQuoxRedirect" or "spRedirect"]==1 and voice.spRequest==1)
        if id==1 then assert(voice.spWarlockWon==1 and voice.spWarlockSplit==1) end
        local other=id%3+1
        assert(AC6SipliOps.skip(s,a,other))
        at(140.5)
        assert(active("radio/zh_"..({"spWarlockWon","spQuoxWon","spSteelWon"})[other].."1"))
    end
    R.reset() P.reset(a) W.reset(a)
    s=a.weapons
    s.friends[s.wingman].health=0
    for _,o in ipairs(s.friends) do if o.callsign=="windhover" then o.health=0 end end
    assert(AC6SipliOps.skip(s,a,5))
    assert(#s.finale.returnCalls==1 and s.finale.exitTicks<8*120)
    StartStream=old
end
-- Sweep and egress use their own radio clocks. Trigger halfway at a
-- different time than the recording and draw each frame twice.
do
    local a={score=0,mission=3,startPoint=2}
    P.reset(a) W.reset(a)
    local s,D,R=a.weapons,AC6Draw,AC6Radio
    local original=StartStream
    local played={}
    local busy=0
    function StartStream(file,volume)
        local cue=file:match('/radio/(sipli%a+)%.mp3')
        if cue then
            assert(volume>0 and s.tick>=busy and not played[cue],cue)
            busy=s.tick+AC6RadioClips[cue].length*120
            played[cue]=true
        end
        return 100
    end
    local function frame()
        D.begin() R.hud(a,{}) D.finish()
    end
    local function advance(seconds)
        for i=1,seconds*10 do
            for j=1,12 do s.tick=s.tick+1 AC6Finale.step(s,a) end
            frame() frame()
        end
    end
    AC6SipliOps.skip(s,a,3) AC6SipliOps.skip(s,a,2)
    advance(14)
    assert(played.sipliQuox and s.sipli.sweepTick)
    advance(1)
    assert(played.sipliOrders and active("radio/zh_sipliOrders1"))
    AC6Settings.subtitles=3 frame() assert(active("radio/en_sipliOrders1"))
    AC6Settings.subtitles=4 frame() assert(active("radio/ru_sipliOrders1"))
    AC6Settings.subtitles=5 frame() assert(not active("radio/ru_sipliOrders1"))
    AC6Settings.subtitles=1
    advance(76)
    assert(played.sipliSupport and played.sipliGunners and not played.sipliHalf)
    for i=1,8 do W.damage(a,s.targets[i],10,"player",false,1) end
    advance(4)
    assert(played.sipliHalf and played.sipliHalfReply)
    for i=9,12 do W.damage(a,s.targets[i],10,"player",false,1) end
    advance(12)
    assert(played.sipliLast)
    for _,o in ipairs(s.targets) do if o.required then W.damage(a,o,10,"player",false,2) end end
    AC6Finale.step(s,a)
    advance(22)
    for name in pairs(AC6RadioClips) do
        if name:find("^sipli") then assert(played[name],name) end
    end
    R.reset()
    -- Early multi-kills must not lose the halfway call behind the intro
    -- and support tutorial. The optional tutorial yields to the update.
    P.reset(a) W.reset(a)
    s,played,busy=a.weapons,{},0
    AC6SipliOps.skip(s,a,4)
    advance(4)
    for i=1,8 do W.damage(a,s.targets[i],10,"player",false,1) end
    advance(16)
    assert(played.sipliOrders and played.sipliPursue and played.sipliHalf and played.sipliHalfReply)
    assert(not played.sipliSupport)
    R.reset()
    StartStream=original
end
-- Free flight skips the briefing, keeps both loadouts and all three starts.
for point=1,3 do
    Load(true) run(4)
    tap('enter','down','enter','up','up','enter','right','right','enter')
    assert(M.page=='hangar')
    tap('enter','enter','enter','enter','enter') run(105,1/30)
    assert(M.page=='departure' and M.level==6 and AC6Departure.ready)
    tap('mouse right') assert(M.page=='wingloadout')
    tap('enter','enter') run(105,1/30)
    if point==2 then
        function GetMousePos() return Vec3(1448*screenW/1920,569*screenH/1080) end
        tap("mouse left") GetMousePos=nil
    else
        tap(tostring(point),'enter')
    end
    run(3)
    airborne(point)
    assert(p.practice)
end
local a,b=P.position(1)
local c,d=P.position(2)
local e,f=P.position(3)
assert(a==-1600 and b==-7400 and c==500 and d==b and e==-3400 and f==-7100)
assert(P.clearance(a,b)>11000 and P.clearance(-24000,0)<0)
assert(P.height(-1700,5670)==0 and not P.isLand(-1700,5670))
assert(P.isLand(-1700,5300) and P.height(-1700,5300)>6)
assert(P.shot(-1700,30,5670,0,-30,0)<.65)
assert(P.shot(-1600,30,5670,0,-30,0)>.95)
assert(P.shot(-1600,30,5670,0,100,0)==1)
local h=P.height(-2250,-3616.5)
assert(P.shot(-2250,h+80,-3616.5,0,-80,0)>.99)
for x=-23000,23000,500 do
    for z=-23000,23000,500 do
        local h=P.height(x,z)
        assert(h>=0 and h<1900)
        assert(math.abs(h-P.height(x+.01,z+.01))<.1)
    end
end
-- No timed mission 01 reinforcements, raid events or mission completion.
local s=p.weapons
for i=1,180*120 do W.step(p,{},P) end
assert(#s.targets==0 and #s.friends==1 and s.friends[s.wingman].role=="wing" and not s.finale and not s.raid and not s.awaitingRetreat)
print('Sipli 12 briefing cues, 3 air starts, continue, restart, operations A/B/C, repeated checkpoint retries, all sweep routes, radio calls, combat, free flight with wingman, ground and bridges passed')
""")
root=Path(g.AC6Media('menu/m03/report')).parent
ff=os.environ.get('FFMPEG','ffmpeg')
for name,n in [('report',963),('deploy',132),('orbit',720),('outro',63)]:
    # Theora stores a repeated static image as an empty packet. Check
    # presentation frames, including those repeats, against the Lua timeline.
    frames=subprocess.check_output([ff,'-v','error','-xerror','-i',str(root/(name+'.ogv')),
        '-vf','scale=1:1','-r','30','-vsync','cfr','-pix_fmt','gray','-f','rawvideo','-'])
    assert len(frames)==n,(name,len(frames))
for i in range(1,14):
    sound=Path(f'media/menu/m03/line{i}.mp3')
    assert sound.stat().st_size>3000
    subprocess.run([ff,'-v','error','-xerror','-i',str(sound),'-f','null','-'],check=True)
for cue,duration in [('update',.384),('mission_clear',.700)]:
    samples=subprocess.check_output([ff,'-v','error','-xerror','-i','media/finale/'+cue+'.mp3',
        '-ar','48000','-ac','1','-f','s16le','-'])
    assert abs(len(samples)/96000-duration)<.002,(cue,len(samples))
print('Sipli 1,878 frames, 12 voices, transition and two recorded mission effects decoded')

# Compare the Workshop sprite registry to direct drawing, including
# inverted, low and over-the-shoulder views. No native game is required.

def renderer(hooks):
    env={}
    exec(base.replace('Load(true)', 'swaps=0 changes=0\n'+hooks+'\nLoad(true)'),env)
    return env['lua'].execute("""
        local D,C,P=AC6Draw,AC6Camera,AC6Sipli
        C.scene=P C.reset()
        local p={score=0,remainingTicks=216000}
        P.reset(p) AC6Weapons.reset(p)
        AC6Settings.instruments=2
        return function(i)
            local a,b,r=i*.051,-.34+.56*math.sin(i*.078),i*.09
            local u,v,c,s=math.sin(a),math.cos(a),math.cos(b),math.sin(b)
            local t,h=math.sin(r),math.cos(r)
            p.x,p.z=-1710+math.cos(a)*320,2460+i*39
            p.y=P.height(p.x,p.z)+120+920*(.5+.5*math.cos(i*.10))
            p.rx,p.ry,p.rz=v*h+u*s*t,-c*t,-u*h+v*s*t
            p.fx,p.fy,p.fz=u*c,s,v*c
            p.ux,p.uy,p.uz=v*t-u*s*h,c*h,-u*t-v*s*h
            p.weapons.radar=1+math.floor(i/11)%3
            p.weapons.operation=math.floor(i/8)%4
            p.weapons.scan=0
            AC6Weapons.step(p,{},P)
            local mode=1+math.floor(i/17)%3
            D.begin()
            local cam=C.view(p,mode)
            P.draw(cam,i%40<20)
            AC6Weapons.world(p,cam)
            if mode==1 then D.jet(p,cam) else D.airspace() end
            C.hud(p,cam,mode)
            AC6Weapons.hud(p,cam)
            AC6Debrief.hud(p)
            AC6Radar.hud(p,cam.alert,cam.scopeLevel,1/60)
            D.finish()
            local rows={}
            for j=1,D.count() do
                local q=controls['ac6_slot_'..j]
                if q.show then
                    assert(q.size.x>0 and q.size.y>0 and q.size.x<300000 and q.size.y<300000)
                    rows[#rows+1]=table.concat({j,q.file,q.pos.x,q.pos.y,q.size.x,q.size.y,unpack(q.color)},',')
                end
            end
            return table.concat(rows,'|')
        end
    """)
direct,registered=renderer(''),renderer(native)
for i in range(144): assert direct(i)==registered(i),i
print('Sipli 144 matching frames across flight views, rolls, radar, canopy and both terrain settings')
