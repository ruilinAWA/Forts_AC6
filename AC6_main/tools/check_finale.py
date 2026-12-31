"""Exercise both M01 endings, presentation and session rewards in Lua 5.1."""
from pathlib import Path
import os, sys
base=Path('tools/check.py').read_text().split("snap('launch')")[0]
base=base.replace('AC6Menu.home=function() AC6Music.startMatch() end','')
if '--release' in sys.argv: os.chdir('../.build/AC6_main')
exec(base)
lua.execute("""
local M,R,W=AC6Menu,AC6Sortie,AC6Weapons
local step=W.step
function W.step(p,k,scene) pilot=p step(p,k,scene) end
function tap(...)
    for _,k in ipairs({...}) do OnKey(k,true) OnKey(k,false) run(2) end
end
function Log(msg) if not msg:find("playing") and not msg:find("draw=") then error(msg) end end
audio={}
function StartStream(path)
    audio[#audio+1]=path
    return #audio
end
run(4)
tap('mouse left','enter','enter','enter','enter','space','enter','enter','enter','enter')
run(310) tap("enter") run(16)
assert(pilot and not M.page and not R.save)
for i=1,3 do
    local s=pilot.weapons
    for j=1,#s.targets do
        local o=s.targets[j]
        if o.required and o.health>0 then assert(W.damage(pilot,o,10,'player',false,j%3)) end
    end
    run(2)
    if i<3 then assert(not R.save and not s.finale) end
end
save=R.save
E,F=AC6Debrief,AC6Finale
do
    local q={}
    AC6Bay.reset(q)
    W.reset(q)
    local t=q.weapons.targets
    assert(not W.damage(q,t[1],1,'player',false,1))
    assert(W.damage(q,t[1],10,'ally'))
    assert(not W.damage(q,t[1],10,'player',false,1))
    assert(W.damage(q,t[2],10,'player',false,0))
    assert(W.damage(q,t[3],10,'skip'))
    W.respawn(q)
    local a=F.results(q.weapons)
    assert(a.own==1 and a.team==1 and a.points==200 and a.types[0]==1 and a.types[1]==0)
    assert(a.tally[t[2].model].n==1 and q.weapons.charge==.5 and q.score==400)
    W.reset(q)
    assert(not q.weapons.summary and F.results(q.weapons).own==0)
end
function hold()
    s=pilot.weapons
    f=s.finale
    assert(save==R.save and f.phase=="hold" and s.remaining==0)
    f.time=959
    run(3)
    assert(E.phase=="film")
    local tick=s.tick
    run(2)
    assert(tick==s.tick)
end
hold()
assert(active('finale/nimbus0'))
assert(audio[#audio]:find('/finale/nimbus.mp3',1,true))
tap('enter')
run(3)
assert(not E.phase and f.phase=="nimbus" and #f.zones==1 and #f.zones[1].shots==6)
assert(not active("finale/zhavoid") and active("finale/zone"))
for _,file in ipairs(audio) do assert(not file:find('/warning.mp3',1,true)) end
""")
snap('danger')
lua.execute("""
tap('enter')
local t=f.time
run(5)
assert(active("menu/ui/zh/survive") and f.time==t)
tap('enter')
local a=f.zones[1].shots[1]
pilot.x,pilot.y,pilot.z=a.x,a.y,a.z
local d=pilot.damage
f.time=a.at-1
run(2)
assert(pilot.damage==d+s.missileDamage)
assert(audio[#audio]:find('burst'))
run(18)
""")
snap("shock")
lua.execute("""
function evacuate()
    local before=#s.targets
    f.time=7199
    run(3)
    assert(#s.targets==before+8 and s.interceptor=="strigon")
    assert(not active("finale/zhreinforce"))
    for i=before+1,#s.targets do
        assert(s.targets[i].model=="su33" and not s.targets[i].required)
    end
    f.time=12239
    run(4)
    assert(f.phase=="escape" and pilot.remainingTicks==f.left and f.left<=36000 and f.left>35980)
    assert(not active('finale/zhwest') and active('finale/update') and AC6Sortie.save==save)
end
evacuate()
local function checkEdge(west,guide,dash)
    local m=AC6Region.overview
    local lines={}
    AC6Radar.perimeter(f,258,258,m.x,m.z,1,0,516/m.span,516,false,
        function(_,x,y,w,h) lines[#lines+1]={x=x,y=y,w=w,h=h} end)
    assert(math.abs(lines[1].x-west)<.2 and math.abs(lines[4].y-west)<.2)
    assert(lines[2].x==457 and lines[3].y==457 and (#lines>5)==dash)
    assert(lines[5] and f.returnX==F.west)
    for i=5,#lines do
        local a=lines[i]
        assert(math.abs(a.x-guide)<.1 and a.y>=lines[4].y-.01 and a.y+a.h<=458.01 and a.x>lines[1].x)
    end
end
checkEdge(102,123.5,true)
run(92)
checkEdge(102,123.5,true)
local n=0
AC6Radar.perimeter(f,144,144,F.west,0,.8,.6,288/4000,288,false,
    function(_,x,y,w,h)
        assert(x>=0 and y>=0 and x+w<=288 and y+h<=288)
        n=n+1
    end)
assert(n>5 and n<=24,"return line must use clipped segments, not pixels")
local function arrows(mode,heading,dir)
    local radar,angle=s.radar,pilot.heading
    s.radar,pilot.heading=mode,heading
    AC6Draw.begin() AC6Radar.hud(pilot) AC6Draw.finish()
    local a=active("hud_r_withdraw"..dir)
    assert(a and a.show)
    s.radar,pilot.heading=radar,angle
end
arrows(1,270,0)
arrows(1,90,18)
arrows(2,180,27)
arrows(3,0,27)
tap('r','r') run(15)
assert(active("hud_r_withdraw27"))
""")
snap("evac")
lua.execute("""
f.left=1
run(3)
assert(E.phase=="timeout" and active('finale/zhtimeout'))
tap('enter')
run(3)
assert(AC6Hangar.credits==0 and pilot.weapons.finale.phase=='hold')
function PlayMovie(parent,id,file)
    assert(controls[id] and file:find('/media/finale/nimbus'))
    filmId=id
end
function EndMovie(parent,id) assert(filmId==id) filmId=nil end
function GetMovieTime() return movieTime or 0 end
hold()
assert(filmId)
movieTime=3.2
run(2)
assert(audio[#audio]:find('/finale/nimbus.mp3',1,true))
local count=#audio
function GetMovieProgress() return 1 end
run(40)
assert(filmId and E.time==3.2)
local progress=3.9
function GetMovieProgress() return progress/55.46667 end
for j=1,55 do progress=progress+1/60 run(1) end
assert(filmId and E.time>4.5 and not E.fallback and #audio==count)
GetMovieProgress=nil
local settings=AC6Settings
local locale,subs=settings.locale,settings.subtitles
local times={4.4,5.9,9.6,11.9,23.5,26,28.5,30.4,31.6,32.6,33.6,34.6,35.6,37,49.5,51.9}
for i,t in ipairs(times) do
    movieTime=t
    for index,lang in ipairs({'ru','zh','en','ru'}) do
        settings.locale,settings.subtitles='ru',index
        run(1)
        assert(active('finale/'..lang..'film'..i),i)
    end
    settings.subtitles=5
    run(1)
    assert(not active('finale/rufilm'..i) and #audio==count)
end
settings.locale,settings.subtitles=locale,subs
movieTime=55.46667
run(4)
assert(not filmId and not E.phase and f.phase=="nimbus")
PlayMovie=nil
evacuate()
run(92)
local b=AC6Region.bounds
assert(F.extension==4800 and f.westLimit==b.west-F.extension and f.northLimit==b.north+F.extension)
assert(F.west==b.west-500 and f.returnX==F.west)
assert(AC6Region.inside(b.west-450,b.north+4800,f))
assert(not AC6Region.inside(b.west-450,b.north+4800))
assert(not AC6Region.inside(b.west,b.north+4801,f))
assert(not AC6Region.inside(b.east+1,0,f) and not AC6Region.inside(0,b.south-1,f))
pilot.x=b.west-490
F.step(s,pilot)
assert(f.phase=="escape","the original west edge must not end the mission")
assert(E.gradeFor(233*120)=="B" and E.gradeFor(180*120)=="S" and E.gradeFor(421*120)=="D")
pilot.x=F.west+0.01
pilot.fx,pilot.fy,pilot.fz=-1,0,0
pilot.rx,pilot.ry,pilot.rz=0,0,1
pilot.ux,pilot.uy,pilot.uz=0,1,0
pilot.trackX=nil
s.tick=233*120-1
local score,kills=pilot.score,s.summary.total
local wing=s.friends[s.wingman]
run(5)
assert(#s.targets==0 and #s.salvo==0 and not s.selected and #s.friends==13 and #s.shots==0)
assert(s.friends[s.wingman]==wing and wing.role=='wing')
for i,o in ipairs(s.friends) do assert(o.kind=='air' and o.id==i) end
assert(#s.airMissiles==0 and #s.enemyMissiles==0 and #s.candidates==0)
assert(score==pilot.score and s.summary.total==kills)
for j=0,35 do assert(not active("hud_r_withdraw"..j)) end
assert(not E.phase and f.phase=="egress" and active("finale/clear"))
local strikes=0
for _,file in ipairs(audio) do
    if file:find("/finale/mission_clear.mp3",1,true) then strikes=strikes+1 end
end
assert(strikes==1)
assert(AC6Hangar.credits==0 and AC6Sortie.save==save)
assert(f.endTick and f.score>=4600 and F.results(s).own>0)
""")
snap('accomplished')
lua.execute("""
local at,points,x,z=f.endTick,pilot.score,pilot.x,pilot.z
assert(at==233*120)
local straight={}
for key,value in pairs(pilot) do straight[key]=value end
local exited=false
for i=1,f.exitLeft do
    if AC6Bay.step(straight,{},1/120) then exited=true break end
end
assert(not exited and straight.x>f.westLimit and straight.x<x-1900,"Insufficient turning room at cruise")
local left=f.exitLeft
tap('enter') run(3)
assert(f.exitLeft==left)
tap('enter')
OnKey("q",true) run(55) OnKey("q",false)
assert(math.abs(pilot.fz)>.03 and pilot.x<x and math.abs(pilot.z-z)>1 and not pilot.autoPilot)
assert(f.endTick==at and f.exitLeft>0 and pilot.score==points)
assert(not F.frozen(s) and not E.phase)
local edge={x=f.westLimit-1,y=1000,z=0,weapons=s}
assert(AC6Bay.step(edge,{},1/120))
f.exitLeft=5
run(5)
assert(E.phase=="report" and active('finale/zhpanel') and active('finale/zhcampaign'))
local a=E.stats
local record=AC6Gallery.log.missions[1]
assert(record.grade==E.grade and record.ticks==f.endTick and record.score==f.score)
assert(record.damage==E.damage and record.share==a.share and record.level==s.level)
assert(record.weapons~=a.weapons and record.weapons[1]==a.weapons[1])
assert(a.points==200*a.own and a.own+a.team==s.summary.total)
assert(a.weapons[0]+a.weapons[1]+a.weapons[2]==100)
assert(AC6Hangar.credits==f.score and not AC6Sortie.save)
assert(active('finale/grade'..E.gradeFor(at)))
assert(active('finale/missing') and active('finale/zhadvance') and not E.done)
stopped={}
function StopStream(id) stopped[id]=true end
run(179)
assert(E.line==1 and active("finale/zhreport0"))
local first=#audio
assert(audio[first]:find("report0.mp3",1,true))
tap('mouse left')
assert(E.phase=='report' and E.line==2 and active('finale/zhreport1'))
assert(stopped[first] and not stopped[first-1] and audio[#audio]:find('report1.mp3',1,true))
local at=E.time
paused=true run(6)
assert(E.line==2 and E.time==at)
paused=false run(2)
""")
snap('narration')
lua.execute("""
local s=AC6Settings
local old=s.subtitles
s.subtitles=5
tap('mouse left')
assert(E.line==3 and not active('finale/zhreport2') and audio[#audio]:find('report2.mp3',1,true))
s.subtitles=old
run(211)
assert(E.line==4 and active('finale/zhreport3'))
for i=4,8 do
    tap('mouse left')
    assert(active('finale/zhreport'..i) and audio[#audio]:find('report'..i..'.mp3',1,true))
end
tap('mouse left')
assert(E.done and E.phase=='report' and stopped[#audio])
tap('x')
assert(not active("finale/zhpanel"))
tap('x','space')
assert(active("finale/zhpanel") and active("finale/zhreport8") and active("finale/gradeB"))
""")
snap('debrief')
for locale in ('en','ru'):
    g.AC6Settings.locale=locale
    g.AC6Menu.free=True
    g.run(2)
    assert g.active('finale/'+locale+'free')
    assert g.AC6Debrief.key('mouseleft')=='complete'
    snap('debrief_'+locale)
g.AC6Settings.locale='zh'
g.AC6Menu.free=False
lua.execute("""
local streams=#audio
OnKey('enter',true) run(2)
OnKey('enter',true) run(2)
OnKey('enter',false)
local M=AC6Menu
assert(not E.phase and M.page=="brief" and M.mission==2 and M.profile.mission==2 and not M.free and not AC6Sortie.saved)
assert(not active("finale/zhthanks") and not active("finale/zhreport8"))
assert(stopped[streams] and AC6Hangar.credits==f.score)
run(145)
assert(AC6Briefing.line==1 and active("menu/m02/zh/campaignBrief") and active("menu/m02/zh/c1"))
assert(audio[#audio]:find("/m02/line1.mp3",1,true))
""")
snap('campaign02-brief')
lua.execute("""
local M=AC6Menu
tap('space') run(12)
assert(M.page=="prep" and M.row==1 and M.level==2 and M.mission==2 and not M.free)
assert(active('menu/m02/zh/campaign2') and not active('menu/m02/zh/prep2'))
""")
snap('campaign02-prep')
lua.execute("""
local M=AC6Menu
tap("enter","enter","enter")
assert(M.page=="wingplane" and AC6Hangar.wing)
tap("enter","enter")
assert(M.standby and active("menu/m02/zh/standby"))
tap("enter")
run(210)
assert(AC6Departure.ready and active("menu/m02/zh/campaignHead"))
""")
snap('campaign02-deploy')
lua.execute("""
tap("enter") run(5)
assert(not AC6Menu.page and pilot.mission==2 and pilot.weapons.raid and pilot.runway)
assert(pilot.weapons.mode==1 and pilot.weapons.remaining==10 and not AC6Menu.free)
local s=pilot.weapons
local previous=AC6Hangar.credits
s.remaining=0
AC6VitozeRaid.finish(s,pilot)
s.finale.exitLeft=1
run(78)
assert(E.phase=="report" and not E.done and E.line==0)
local record=AC6Gallery.log.missions[2]
assert(record.grade==E.grade and record.score==s.finale.score and record.ticks==s.finale.endTick)
assert(record.aircraft=="F-16C" and record.damage==E.damage and record.wing==true)
tap('mouse left')
assert(active("finale/zhvreport0") and audio[#audio]:find('vreport0.mp3',1,true))
local cue=#audio
local t=E.time
paused=true run(6) assert(E.time==t)
paused=false run(2)
AC6Settings.subtitles=3
tap('mouse left')
assert(active("finale/envreport1") and stopped[cue] and not stopped[cue-1])
AC6Settings.subtitles=5
tap('mouse left')
assert(not active("finale/zhvreport2") and audio[#audio]:find('vreport2.mp3',1,true))
AC6Settings.subtitles=4
tap('space')
assert(active("finale/ruvreport2") and E.done and stopped[#audio])
AC6Settings.subtitles=2
run(4)
assert(active("finale/zhvreport2") and active("finale/zhvitoze") and active("finale/zhcampaign"))
assert(AC6Hangar.credits==previous+s.finale.score)
expectedCredits=AC6Hangar.credits
""")
snap('campaign02-report')
lua.execute("""
local M=AC6Menu
tap('mouse left')
assert(not E.phase and M.page=='brief' and M.mission==3 and M.profile.mission==3 and not M.free)
assert(not active('finale/zhthanks') and not active('finale/zhvreport2'))
assert(M.level==2 and not AC6Sortie.saved and AC6Hangar.credits==expectedCredits)
run(350)
assert(AC6Briefing.line==1 and active("menu/m03/zh/campaignBrief") and active("menu/m03/zh/c1"))
assert(audio[#audio]:find("/m03/line1.mp3",1,true))
""")
snap('campaign03-brief')
lua.execute("""
local M=AC6Menu
tap("space") run(12)
assert(M.page=="prep" and M.mission==3 and M.level==2 and M.row==1 and not M.free)
assert(active("menu/m03/zh/campaign2") and not active("menu/m03/zh/prep2"))
for _,locale in ipairs({"en","ru","zh"}) do
    AC6Settings.locale=locale
    run(3)
    assert(active("menu/m03/"..locale.."/campaign2"))
end
""")
snap('campaign03-prep')
lua.execute("""
local M=AC6Menu
tap("enter","enter","enter")
assert(M.page=="wingplane" and AC6Hangar.wing)
tap("enter","enter")
assert(M.standby and active("menu/m03/zh/standby"))
tap("enter") run(210)
assert(AC6Departure.ready and active("menu/m03/zh/campaignHead") and active("menu/m03/start1"))
for i,locale in ipairs({"en","ru","zh"}) do
    AC6Settings.locale=locale
    tap(tostring(i))
    assert(active("menu/m03/"..locale.."/campaignHead") and active("menu/m03/start"..i))
end
""")
snap('campaign03-deploy')
lua.execute("""
local M=AC6Menu
tap("enter") run(5)
local s=pilot.weapons
assert(not M.page and pilot.mission==3 and not M.free and pilot.startPoint==3 and s.sipli and s.wingman)
assert(s.mode==1 and AC6Hangar.credits==expectedCredits and AC6Sortie.mission==3)
assert(AC6SipliOps.skip(s,pilot,3) and AC6SipliOps.skip(s,pilot,2))
assert(AC6SipliOps.skip(s,pilot,4))
AC6Weapons.damage(pilot,s.targets[1],10,"player",false,1)
assert(AC6SipliOps.skip(s,pilot,5))
s.finale.exitLeft=1
run(78)
assert(E.phase=="report" and E.mission==3 and active("finale/zhsipli") and active("finale/zhcampaign"))
local record=AC6Gallery.log.missions[3]
assert(record.score==s.finale.score and record.ticks==s.finale.endTick and record.grade==E.grade)
assert(record.ranks~=E.ranks and record.ranks[4] and record.wing==s.finale.wing)
for i=1,4 do assert(record.ranks[i]==E.ranks[i]) end
assert(not active("finale/zhthanks") and not active("finale/zhfree"))
assert(AC6Hangar.credits==expectedCredits+s.finale.score)
expectedCredits=AC6Hangar.credits
tap("space") run(2)
assert(active("finale/zhsreport4") and E.done)
""")
snap('campaign03-report')
lua.execute("""
local M=AC6Menu
tap('mouse left')
assert(not E.phase and M.page=="brief" and M.mission==4 and M.profile.mission==4 and not M.free)
assert(not active("finale/zhthanks") and not active("finale/zhsreport4"))
tap("space")
assert(M.page=="prep" and active("menu/m04/zh/campaign2"))
tap("enter","enter","enter","enter","enter")
assert(M.standby and active("menu/m04/zh/standby"))
tap("enter") run(210)
assert(AC6Departure.ready and active("menu/m04/start1"))
tap("2","enter") run(8)
local b=pilot.weapons
assert(b.sipli and b.sipli.barto and pilot.mission==4 and pilot.startPoint==2 and b.wingman)
assert(AC6Fortress.skip(b,pilot,4))
run(4)
assert(AC6Fortress.skip(b,pilot,5))
b.finale.exitLeft=1
run(80)
assert(E.phase=="report" and E.mission==4 and active("finale/zhbarto") and active("finale/zhbreport0"))
assert(AC6Hangar.credits==expectedCredits+b.finale.score)
expectedCredits=AC6Hangar.credits
assert(AC6Gallery.log.missions[4].score==b.finale.score and M.profile.mission==5)
assert(AC6Hangar.aircraftState("Mirage2000-5")=="available" and AC6Hangar.aircraftState("A-10A")=="available")
tap('space')
assert(E.done and active("finale/zhbreport2"))
tap('mouse left')
assert(E.phase=="licenses" and active("finale/zhlicenses"))
local streams=#audio
tap('mouse left')
assert(E.phase=="thanks" and #audio==streams and active("finale/zhthanks"))
assert(not active("finale/zhbreport2") and not active("finale/zhproceed"))
assert(not E.key('x') and not E.hidden and E.key('space')=='complete' and E.key('enter')=='complete')
""")
snap('thanks')
for locale in ('en','ru','zh'):
    g.AC6Settings.locale=locale
    g.run(3)
    assert g.active('finale/'+locale+'thanks')
    if locale!='zh': snap('thanks_'+locale)
lua.execute("""
run(510)
assert(E.phase=='thanks' and not AC6Menu.page)
tap('mouse left')
run(3)
assert(not E.phase and AC6Menu.page=="main" and not AC6Sortie.saved and AC6Hangar.credits==expectedCredits)
-- Revisit the actual reports through the main menu after the campaign.
local G,M=AC6Gallery,AC6Menu
local log=G.log
assert(G.count()==4 and log.sorties>=4 and log.ticks>0)
local ticks,sorties=log.ticks,log.sorties
tap("enter")
assert(active("menu/ui/zh/campaign2line") and active("menu/ui/zh/campaign6")
    and not active("menu/ui/zh/campaign1") and not active("menu/ui/zh/campaign1line"))
tap("up","enter","enter")
assert(M.page=="results" and active("menu/logbook/zh/results"))
run(30)
assert(log.ticks==ticks and log.sorties==sorties)
""")
snap("gallery-totals")
lua.execute("""
local G,M=AC6Gallery,AC6Menu
tap("b","down","enter")
for i=4,1,-1 do
    local record=G.log.missions[i]
    assert(M.page=="battle" and M.row==i and record.ticks and record.grade and record.score)
    assert(active("menu/logbook/zh/title"..i) and active("menu/logbook/pick"..i))
    assert(active("menu/logbook/zh/level"..record.level))
    if i>=3 then assert(active("menu/logbook/zh/ops") and active("menu/logbook/route4")) end
    if i>1 then tap("left") end
end
""")
snap("gallery-campaign")
lua.execute("""
tap("b","b","b")
assert(AC6Menu.page=="main" and AC6Hangar.credits==expectedCredits)
-- Full-duration evasion and withdrawal with the real flight model and AI.
local sim=save.pilot
local s=sim.weapons
s.finale.phase="film"
F.afterFilm(s)
local k={shift=true}
sim.speed=950
local function fly()
    assert(not AC6Bay.step(sim,k,1/120))
    AC6Weapons.step(sim,k,AC6Bay)
    F.step(s,sim)
    assert(sim.damage<100)
end
local impacts={}
-- Hold enough rudder for the same ~177 degree weave at the current yaw rate.
local rudderTicks=math.floor(math.rad(177)*120/AC6Flight.aircraft(sim).yawRate)
for i=1,12240 do
    k.e=i%1440<rudderTicks
    fly()
    for _,g in ipairs(s.finale.zones) do
        assert(#g.shots==6)
        for _,a in ipairs(g.shots) do
            if s.finale.time==a.at then
                impacts[a.seed]=(impacts[a.seed] or 0)+1
            end
        end
    end
end
for i=1,48 do assert(impacts[i]==1,i) end
assert(s.finale.round==8 and s.finale.phase=='escape' and s.finale.left==36000)
assert(not s.logbook and s.summary)
while s.finale.phase=='escape' do
    k.q=sim.fz>.01 k.e=sim.fz<-.01
    fly()
end
assert(s.finale.phase=="egress" and sim.x<=F.west)
local at=s.finale.endTick
k.shift,k.e,k.q=false,false,true
for i=1,1800 do
    if sim.fx>.95 then k.q=false end
    fly()
    assert(F.frozen(s)==(i==1800))
end
assert(s.finale.phase=="clear" and s.finale.endTick==at and sim.x>F.west)
print("Evacuated with damage",sim.damage,"seconds remaining",s.finale.left/120)
""")
print("M01 checkpoint and evacuation, campaign 01 to 02 to 03 to 04, briefings, sorties, reports and completion passed")
