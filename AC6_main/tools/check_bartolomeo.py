"""Mission 04 is a playable campaign sortie. Exercise both decoder and no-video paths."""
from pathlib import Path
import subprocess, os, re, sys
base=Path('tools/check.py').read_text(encoding='utf8').split('tex={}')[0]
base=base.replace('AC6Menu.home=function() AC6Music.startMatch() end','')
exec(base)
m=Path('media/menu/m04')
visuals=Path(g.AC6Media('menu/m04/report')).parent
for code in ('zh','en','ru'):
    for i,steps in enumerate((9,13,8,13,18,25,17,12,17,21,13,15),1):
        for n in range(1,steps+1):
            suffix='' if n==steps else '_'+str(n)
            with Image.open(m/code/f'c{i}{suffix}.png') as im:
                assert im.size==(1580,158 if i==6 else 110 if i in (5,7,9,10) else 62)
                assert im.getbbox()[2]<1580
                assert im.getpixel((0,0))[3]==0
    for file in ('brief','hint') if code=='zh' else ('info','date','weather','forces','brief','campaignBrief','hint'):
        assert (m/code/(file+'.png')).is_file(),file
    if code!='zh':
        for key,h in [('weather',275),('forces',273)]:
            with Image.open(m/code/(key+'.png')) as im:
                assert im.size==(472,h)
for key in ('world','ridge','grid','forces','fortress','orbit','outro','ready','screen'):
    assert (visuals/f'{key}.png').is_file()
for j in range(1,13):
    assert (m/f'line{j}.mp3').stat().st_size>22000
if '--decode' in sys.argv:
    ff=os.environ.get('FFMPEG','ffmpeg')
    for name,n in [('report',1005),('deploy',90),('orbit',720),('outro',63)]:
        r=subprocess.run([ff,'-nostdin','-v','error','-i',str(visuals/(name+'.ogv')),'-map','0:v:0','-vf','fps=30','-progress','pipe:1','-f','null','-'],check=True,capture_output=True)
        assert int(re.findall(rb'frame=(\d+)',r.stdout)[-1])==n,(name,r.stdout[-500:])
    cuts=[282,377,499,608,713,963,1300,1466,1610,1807,1982,2088,2229]
    for i,(a,b) in enumerate(zip(cuts,cuts[1:]),1):
        pcm=subprocess.check_output([ff,'-nostdin','-v','error','-i',str(m/f'line{i}.mp3'),'-ac','1','-ar','44100','-f','s16le','-'])
        assert abs(len(pcm)/88200-(b-a)/30)<.06
    print('All four 30 Hz clips decoded, all 12 narration durations match.')
lua.execute("""
local M,B,H=AC6Menu,AC6Briefing,AC6Hangar
local lines,clips,movie,id={},{},nil,0
function Log(s) if not (s:find('playing') or s:find('loaded') or s:find('draw=')) then error(s) end end
function StartStream(file,volume)
    id=id+1
    local line=file:match('/m04/line(%d+)%.mp3')
    if line then lines[#lines+1]=tonumber(line) end
    return id
end
function StopStream(id) end
function PlayMovie(parent,name,file)
    assert(not movie and frame==0 and not locked)
    assert(controls[name].file:find('/m04/screen.png',1,true))
    clips[#clips+1]=file:match('/m04/(%a+)')
    movie={start=now,elapsed=0,id=name}
end
function GetMovieTime(parent,name)
    assert(movie and movie.id==name and not locked)
    return movie.elapsed+(movie.pause and 0 or now-movie.start)
end
function PauseMovie(parent,name,paused)
    movie.elapsed,movie.start,movie.pause=GetMovieTime(parent,name),now,paused
end
function EndMovie(parent,name) assert(movie.id==name) movie=nil end
local function tap(name) OnKey(name,true) OnKey(name,false) run(2) end
M.free=true
M.missionMenu(3,false,true)
run(5) tap("right") tap("enter")
assert(M.page=="intro" and M.mission==4)
tap("enter")
assert(M.page=="brief" and M.mission==4)
run(540)
assert(B.line==1 and #lines==1 and movie)
paused=true run(2)
local at=B.time
run(90) assert(B.time==at)
paused=false
run(60*68)
assert(B.line==12 and #lines==12 and B.clip=="orbit",B.line.." "..#lines.." "..B.clip)
for j=1,12 do assert(lines[j]==j) end
assert(table.concat(clips,"/"):find("report/deploy/orbit/orbit",1,true))
assert(active("menu/m04/zh/c12") and active("menu/m01/zh/ready"))
tap("enter") run(145)
assert(M.page=="prep" and M.row==1 and M.mission==4 and not movie and #lines==12)
assert(clips[#clips]=="outro" and not B.time)
assert(AC6Gallery.count()==4 and not AC6Sortie.saved and not AC6Sortie.save)
for _,i in ipairs({2,3}) do assert(H.aircraftState(H.planes[i].code)=="locked") end
PlayMovie=nil
for _,code in ipairs({"zh","en","ru"}) do
    AC6Settings.locale=code
    M.missionMenu(4,true) run(745)
    assert(active("menu/m04/forces") and B.line==2)
    assert(active("menu/m04/"..code.."/brief"))
    if code~="zh" then assert(active("menu/m04/"..code.."/weather")) end
    run(720) assert(active("menu/m04/fortress"))
    tap("space")
    assert(M.page=="prep" and M.mission==4 and active("menu/m04/"..code.."/prep2"))
end
M.missionMenu(4,false,true) run(3)
tap("right") tap("enter") assert(M.page=="map" and M.row==5 and M.status==13)
print("Mission 04 briefing, decoder clock, pause, loop, audio, still fallback, locales and no unlock passed")
-- The campaign award is a store permission. No purchases, free-flight awards or earlier clears.
local function checkAccess(state)
    for i=2,3 do
        assert(H.aircraftState(H.planes[i].code)==state and not H.inventory[i])
    end
    assert(H.credits==0 and H.aircraftState(H.planes[4].code)=="locked")
end
local p={weapons={level=2,aircraftCode="F-16C"}}
local report={grade="A",damage=0,stats={own=0,weapons={}}}
local f={score=12345,endTick=400,wing=true}
AC6Gallery.report(4,p,f,report)
checkAccess("locked")
M.free=false
p.practice=true
AC6Gallery.report(4,p,f,report)
checkAccess("locked")
p.practice=false
AC6Gallery.report(3,p,f,report)
checkAccess("locked")
AC6Gallery.report(4,p,f,report)
AC6Gallery.report(4,p,f,report)
checkAccess("available")
print("Only campaign M04 clear makes both aircraft available for purchase")
""")
