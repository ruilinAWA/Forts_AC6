"""Run Mission 02 with actual AC6 updates and mocked Forts controls, audio and movie time."""
from pathlib import Path
import os,sys,re,subprocess
from array import array

base=Path('tools/check.py').read_text().split("snap('launch')")[0]
base=base.replace('AC6Menu.home=function() AC6Music.startMatch() end','')
if '--release' in sys.argv: os.chdir('../.build/AC6_main')
exec(base)
preview='--preview' in sys.argv
lua.execute("""
local baseLog=Log
function Log(s) if not s:find("playing") then baseLog(s) end end
local update=AC6Weapons.step
function AC6Weapons.step(a,k,scene) p=a update(a,k,scene) end
function tap(...)
    for _,k in ipairs({...}) do OnKey(k,true) OnKey(k,false) run(2) end
end
-- The last gear tick releases the wing, including at low altitude and
-- partway through a bank. No time, circuit or distance threshold.
do
    local p={}
    AC6Vitoze.reset(p)
    AC6Weapons.reset(p)
    local s=p.weapons
    local wing=s.friends[s.wingman]
    for i=1,20*120 do
        local extended=p.gear
        assert(not AC6Vitoze.step(p,{shift=true},1/120))
        s.tick=i
        AC6Weapons.advanceMission(s,AC6Vitoze,p)
        if extended and not p.gear then
            assert(p.z<2500 and not wing.circle and not wing.afterburner)
            assert(wing.tactic=="formation" or wing.tactic=="rejoin")
            break
        end
        assert(wing.tactic=="takeoff" or wing.tactic=="climb")
    end
    assert(not p.gear)
end
for _,height in ipairs({400,2100}) do
    local pilot={}
    AC6Vitoze.reset(pilot)
    AC6Weapons.reset(pilot)
    local state=pilot.weapons
    local wing=state.friends[state.wingman]
    state.targets={}
    for tick=1,125*120 do
        state.tick=tick
        if tick>20*120 then
            pilot.runway,pilot.gear,pilot.y,pilot.speed=nil,nil,height,340
            pilot.z=pilot.z+pilot.speed*AC6Flight.speedScale/120
        end
        AC6Weapons.advanceMission(state,AC6Vitoze,pilot)
        if tick==20*120 then assert(wing.tactic=="hold" and wing.circle<1) end
        if tick==20*120+1 then assert(wing.tactic=="rejoin") end
        if tick==60*120 then assert(wing.tactic=="formation" and wing.bank==0) end
    end
    assert(wing.tactic=="formation" and math.abs(wing.z-pilot.z+210)<5)
    assert(math.abs(wing.y-pilot.y-22)<5 and math.abs(wing.x-pilot.x-145)<5)
end
local num=0
local movie
local lines={}
resultLines={}
strikes=0
function StartStream(file,gain)
    if file:find("/finale/mission_clear.mp3",1,true) then strikes=strikes+1 end
    num=num+1
    local cue=file:match('/finale/vreport(%d)')
    if cue then resultLines[#resultLines+1]=cue end
    local n=file:match('/m02/line(%d)')
    if n then lines[#lines+1]=n end
    return num
end
function StopStream(i) OnStreamComplete(i,false) end
function PlayMovie(parent,key,file)
    assert(not movie and frame==0 and not locked)
    assert(controls[key].file==AC6Media('menu/m02/screen')..'.png')
    movie={key=key,file=file,t=now,value=0}
end
function GetMovieTime(parent,key)
    assert(key==movie.key and frame==0)
    local last=({report=521,deploy=95,orbit=1235,outro=62})[movie.file:match('m02/(%a+)')]
    return math.min(last/30,movie.value+(movie.paused and 0 or now-movie.t))
end
function PauseMovie(parent,key,pause)
    movie.value,movie.paused,movie.t=GetMovieTime(parent,key),pause,now
end
function EndMovie(parent,key)
    assert(key==movie.key and frame==0)
    movie=nil
end
M,V,W,B,E=AC6Menu,AC6Vitoze,AC6Weapons,AC6Briefing,AC6Debrief
run(5)
tap('enter','down','enter','enter','d')
assert(M.page=='map' and M.row==2 and active('menu/m02/zh/hint'))
tap('enter')
assert(M.page=='intro' and active('menu/m02/intro'))
run(122)
assert(M.page=='brief' and movie.file:match('m02/report') and B.line==0)
run(80,1/30)
local t=B.position
paused=true run(12)
assert(movie.paused and B.position==t and B.line==1)
paused=false run(1180,1/30)
assert(movie and B.clip=='orbit' and active('menu/m01/zh/ready') and active('menu/m02/zh/c6'))
local orbit=movie
run(646,1/30)
assert(movie and movie~=orbit and B.clip=='orbit' and table.concat(lines)=='123456')
tap('enter')
assert(movie.file:match('m02/outro') and table.concat(lines)=='1234567')
run(66,1/30)
assert(M.page=='prep' and active('menu/m02/zh/prep2') and not movie)
-- Manual advance and a build without native playback.
tap('down','down','enter')
local handle,pos=movie,B.position
tap('enter')
assert(B.line==1 and movie==handle and B.position>pos and B.position<.3)
assert(active('menu/m02/screen') and not active('menu/m02/world'))
run(12)
assert(active('menu/m02/zh/c1'))
tap('d','d','d','d','d')
run(22)
assert(B.line==6 and active('menu/m02/zh/c6') and movie==handle and B.position<1.5)
tap('enter')
assert(B.clip=='deploy' and movie.file:match('m02/deploy'))
tap('space')
-- Normalized progress can keep moving even if the timestamp stalls.
local clock=GetMovieTime
GetMovieTime=function() return 0 end
GetMovieProgress=function(parent,key) return clock(parent,key)/17.4 end
tap('enter')
handle=movie
run(140)
assert(B.line==1 and movie==handle and B.position>2.2)
local previous=B.position
run(1)
assert(B.position>previous)
GetMovieTime,GetMovieProgress=clock,nil
run(18*30,1/30)
assert(B.clip=='deploy' and B.line==4)
run(60,1/30)
handle,pos=movie,B.position
tap('mouseleft')
assert(movie==handle and B.clip=='orbit' and B.line==5 and B.position>pos)
tap('space')
PlayMovie=nil
tap('enter')
assert(M.page=='brief' and active('menu/m02/world'))
run(276,1/30)
assert(B.line==2 and active('menu/m02/city'))
run(300,1/30)
assert(B.line==4 and active('menu/m02/grid') and active('menu/m02/zh/c4'))
tap('space','up','up')
assert(M.page=='prep' and M.row==1)
run(12)
""")
if preview: snap('vitoze-prep')
lua.execute("""
tap('enter','enter','enter')
assert(M.page=='wingplane')
tap('enter','enter')
run(15)
assert(M.standby and active('menu/m02/zh/standby'))
""")
if preview: snap('vitoze-hangar')
lua.execute("""
tap('enter')
run(170)
assert(AC6Departure.ready and active('menu/m02/departure'))
""")
if preview: snap('vitoze-deploy')
lua.execute("""
tap('enter') run(5)
assert(not M.page and p.mission==2 and AC6Camera.scene==V and p.runway)
s=p.weapons
assert(s.solo and s.raid==1 and s.wingman==62 and #s.friends==62 and #s.stations==12)
assert(#s.targets==8 and s.remaining==10 and s.objectives==10 and not s.finale)
local wing=s.friends[s.wingman]
assert(wing.role=="wing" and wing.name=="SHAMROCK" and wing.visible)
assert(wing.x==0 and wing.z>p.z and wing.y==p.y and wing.vz>0)
local coords={{188,209},{247,255},{180,193},{305,195},{265,145},{269,160}}
local chart=V.overview
for i,o in ipairs(s.targets) do
    local u,v=258+(o.x-chart.x)*516/chart.span,258-(o.z-chart.z)*516/chart.span
    if i<=6 then
        assert(math.abs(u-coords[i][1])<1 and math.abs(v-coords[i][2])<1)
    else
        assert(o.model=="mir" and o.strike==s.stations[1].id)
        assert(s.stations[1].z<o.z and o.visible and not o.locked)
        assert(o.x^2+o.z^2<AC6Brillante.wide^2)
    end
    assert(o.id==i and o.required==(i==1) and not o.unmarked and o.health>0)
end
s.radar=3 run(2)
""")
if preview: snap('vitoze-opening')
lua.execute("""
tap('enter')
assert(M.page=='pause' and active('menu/m02/zh/objective'))
tap('enter')
p.remainingTicks=1 run(4)
assert(E.phase=='timeout')
tap('enter') run(4)
assert(p.runway and p.remainingTicks>143900 and #p.weapons.targets==8 and p.weapons.stations[1].health==1)
-- Intercept the first bomber using the actual lock and two launches.
s=p.weapons
p.runway,p.gear,p.y,p.speed=nil,nil,3600,470
local lead=s.targets[1]
lead.x,lead.z,lead.y,lead.homeY,lead.vx,lead.vz=0,1550,3600,3600,0,168
s.selected,s.scan=lead,0
run(46)
assert(lead.locked)
tap('space') run(9) tap('space')
assert(#s.shots==2)
run(300)
assert(lead.health==0 and s.remaining==9 and p.score==800 and not s.finale)
-- Place an escort in a head-on pass. It should track, fire and hit.
local escort=s.targets[2]
escort.x,escort.z,escort.y,escort.vx,escort.vz,escort.nextShot=0,p.z+1400,p.y,0,-240,0
local tracked,fired
for i=1,550 do
    W.step(p,{},V)
    if p.incoming then tracked=true end
    if #s.airMissiles>0 then fired=true end
end
assert(tracked and fired and p.damage>0 and not s.finale)
W.damage(p,escort,10,'player',false,1)
assert(p.score==1200 and s.remaining==9)
tap('enter','down','down','down','enter')
assert(M.page=='prep' and M.mission==2 and AC6Sortie.saved and active('menu/m02/zh/prep2'))
tap('up','enter','enter')
assert(not M.page and p.mission==2 and p.score==1200 and p.weapons.remaining==9)
tap('enter','down','down','enter')
s=p.weapons
assert(p.runway and #s.targets==8 and p.score==0 and s.remaining==10 and s.stations[1].health==1)
-- Run every simulation tick on the airfield. Check the opening route
-- and remove all but one bomber before the last escort wave.
local lead=s.targets[1]
local x0,z0=lead.x,lead.z
local site=s.stations[1]
local wing=s.friends[s.wingman]
while s.tick<10*120 do W.step(p,{},V) end
assert(wing.z>500 and wing.y==p.y and wing.tactic=="takeoff" and wing.gear==1)
while s.tick<12*120 do W.step(p,{},V) end
assert(wing.y>10 and wing.vy>0 and wing.tactic=="climb" and p.runway)
while s.tick<20*120 do W.step(p,{},V) end
assert(wing.tactic=="hold" and wing.x>0 and wing.bank>0 and wing.ry<0 and not wing.gear)
assert(site.health==1 and #s.airMissiles==2 and not p.incoming)
for i,a in ipairs(s.airMissiles) do
    assert(a.target==site.id and a.source==6+i and not a.ally and not a.player)
end
-- Pause in flight, then resume without spawning a second pair or salvo.
tap('enter')
local frozen=s.tick
run(15)
assert(M.page=='pause' and frozen==s.tick and site.health==1)
tap('enter')
while s.tick<22*120 do W.step(p,{},V) end
assert(site.health==0 and not site.visible and p.score==0 and s.remaining==10)
for i=2,#s.friends do assert(s.friends[i].health>0) end
while s.tick<62*120 do W.step(p,{},V) end
assert(wing.tactic=="hold" and wing.circle>4.8 and wing.y>940 and p.runway)
assert(math.abs(wing.fx*wing.ux+wing.fy*wing.uy+wing.fz*wing.uz)<.001)
-- Larger map, same inbound heading. Measure motion in metres.
assert(lead.x>x0 and lead.z<z0)
assert(math.abs(math.sqrt((lead.x-x0)^2+(lead.z-z0)^2)-62*220)<100)
local function destroy(keep)
    for _,o in ipairs(s.targets) do
        if o.required and o.health>0 and not keep then W.damage(p,o,10,'player',false,1) end
    end
    AC6Finale.step(s,p)
end
destroy()
local n=8
for i,event in ipairs({{108,14,7},{140,23,1},{172,29,1},{252,32,0}}) do
    while s.tick<event[1]*120-1 do W.step(p,{},V) end
    assert(#s.targets==n and not s.finale and #s.airMissiles==0 and s.wave==i-1)
    W.step(p,{},V)
    n=event[2]
    assert(wing.tactic=="hold" and wing.y>949 and wing.x^2+wing.z^2<4000^2)
    assert(#s.targets==n and s.wave==i and not s.finale)
    for j,o in ipairs(s.targets) do
        assert(o.id==j and not o.unmarked and o.kind=='air' and V.clearance(o.x,o.z)>0)
    end
    destroy(i==3)
    assert(s.remaining==event[3])
end
assert(s.finale.phase=='egress' and not s.awaitingRetreat and p.score==8000)
run(90,1/30)
assert(s.finale.phase=='egress' and active('radio/zh_vhome2') and strikes==1)
tap('space') run(42,1/30)
assert(E.phase=='report' and not E.done and E.f.score==10000 and E.stats.tally.b52.n==10)
assert(active('finale/zhvitoze') and E.line==0 and #resultLines==0)
run(91,1/30)
assert(active('finale/zhvreport0') and not active('finale/zhreport0'))
run(210,1/30)
assert(active('finale/zhvreport1'))
run(153,1/30)
assert(active('finale/zhvreport2'))
run(75,1/30)
assert(E.done and active('finale/zhvreport2') and table.concat(resultLines)=='012')
assert(not active('finale/zhthanks'))
""")
if preview: snap('vitoze-results')
lua.execute("""
tap('enter')
assert(M.page=='main' and not AC6Sortie.saved)
print('M02 briefing, playback, fallback, opening, locks, player & enemy hits, retry, resume, four waves and victory passed')
""")
ff=[os.environ.get('FFMPEG','ffmpeg'),'-hide_banner','-nostdin','-xerror']
folder=Path('media/menu/m02')
charts=Path(g.AC6Media('menu/m02/screen')).parent
with Image.open(charts/'screen.png') as surface:
    assert surface.size==(1280,720)
for lang in ('zh','en','ru'):
    for i,(steps,h) in enumerate(zip((7,10,16,16,10,20),(62,62,110,110,62,158)),1):
        count=0
        for phase in range(1,steps+1):
            name=f'c{i}' if phase==steps else f'c{i}_{phase}'
            with Image.open(folder/lang/(name+'.png')) as caption:
                assert caption.size==(1580,h)
                alpha=caption.getchannel('A')
                covered=1580*h-alpha.histogram()[0]
                assert count<=covered<1580*h*.2 and covered>0,(lang,name,covered)
                count=covered
for key,frames in [('report',522),('deploy',96),('orbit',1236),('outro',63)]:
    check=subprocess.run(ff+['-i',str(charts/(key+'.ogv')),'-vsync','0','-f','null','-'],
                         capture_output=True,check=True)
    text=check.stderr.decode('utf8','replace')
    assert re.search(r'Video: theora.*1280x720.*30 (tbr|fps)',text) and 'Audio:' not in text
    assert int(re.findall(r'frame=\s*(\d+)',text)[-1])==frames
for i in range(1,8):
    cue=subprocess.check_output(ff+['-v','error','-i',f'media/menu/m02/line{i}.mp3','-f','s16le','-'])
    peak=max(map(abs,array('h',cue)))
    assert 3200<peak<32760,(i,peak)
print('M02 decoded 1,917 silent Theora frames, 237 transparent caption sprites and 7 separate, unclipped audio cues')
