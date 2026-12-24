"""Run the rendered M01 briefing and input handlers with simulated Forts streams."""
from pathlib import Path
import os, sys, subprocess, re
from PIL import Image
base=Path('tools/check.py').read_text().split('tex={}')[0]
base=base.replace('AC6Menu.home=function() AC6Music.startMatch() end','')
if '--release' in sys.argv: os.chdir('../.build/AC6_main')
exec(base)
lua.execute("""
local S,M,B=AC6Settings,AC6Menu,AC6Briefing
function Log(s) if not s:find("playing") and not s:find("loaded") and not s:find("draw=") then error(s) end end
local player,starts,stops,pauses=nil,0,0,0
local canPan=true
local actions={}
function EnableCameraControls(value) canPan=value end
function EnableKey(key,value) actions[key]=value end
local function video(parent,name)
    assert(frame==0 and player and parent==player.parent and name==player.name)
    return player
end
function PlayMovie(parent,name,file)
    assert(not player and frame==0 and controls[name].parent==parent and controls[name].show)
    assert(not locked and not canPan and actions.FireWeapon==false and actions.Delete==false)
    assert(controls[name].file:find('/m01/screen.png',1,true))
    starts=starts+1
    player={parent=parent,name=name,file=file,started=now,elapsed=0}
end
function GetMovieTime(parent,name)
    local p=video(parent,name)
    if locked then return 0 end -- Forts freezes controls under the global input lock.
    return p.elapsed+(p.pause and 0 or now-p.started)
end
function PauseMovie(parent,name,pause)
    local p=video(parent,name)
    pauses=pauses+1
    p.elapsed,p.started,p.pause=GetMovieTime(parent,name),now,pause
end
function EndMovie(parent,name)
    video(parent,name)
    stops=stops+1
    player=nil
end
local function size(w,h,x,y)
    local v=controls[player.name]
    assert(math.abs(v.size.x-w)<.01 and math.abs(v.size.y-h)<.01)
    assert(math.abs(v.pos.x-x)<.01 and math.abs(v.pos.y-y)<.01)
end
local streams,id,lines={},0,{}
local function tracks()
    local ui,voice,score
    for i,file in pairs(streams) do
        if file:find('/m01/') then assert(not voice) voice=i
        elseif file:match('/media/menu/%a+%.mp3$') then assert(not ui) ui=i
        else assert(not score) score=i end
    end
    return score,voice
end
function StartStream(file,v)
    assert(v>0 and v<=1)
    id=id+1
    streams[id]=file
    tracks()
    local n=file:match('/m01/line(%d)')
    if n then lines[#lines+1]=n end
    return id
end
function StopStream(i)
    assert(streams[i])
    streams[i]=nil
    OnStreamComplete(i,false)
end
local function tap(...)
    for _,k in ipairs({...}) do OnKey(k,true) OnKey(k,false) run(2) end
end
local function visible(name) return active('menu/m01/'..name) end
Load(true) run(4)
tap('enter','enter','enter')
assert(M.page=='intro')
run(122)
assert(M.page=='brief' and player.file:find('/report') and B.line==0)
size(1280,720,0,0)
screenW,screenH=2560,1080 run(2) size(1920,1080,320,0)
screenW,screenH=1440,1080 run(2) size(1440,810,0,135)
screenW,screenH=1920,1080 run(2) size(1920,1080,0,0)
local score=tracks()
assert(streams[score]:find('music/27.mp3'))
run(150)
assert(visible('zh/c1_6'))
local t=B.time
paused=true run(90) paused=false
assert(t==B.time and player.pause and pauses==1)
run(210)
assert(visible('zh/c2_16') and visible('zh/campaign') and not player.pause and pauses==2)
run(244)
assert(visible('zh/c3_9') and starts==1)
run(182)
assert(visible('zh/c4_9') and tracks()==score)
-- A slow UI callback must not send a spurious pause/resume to the decoder.
local before,playing=B.position,player
run(1,.42) run(2)
assert(B.position>before+.4 and pauses==2 and playing==player and tracks()==score)
run(524)
assert(visible('zh/ready') and B.clip=='deploy' and M.page=='brief')
run(500)
assert(B.clip=='orbit' and player.file:find('/orbit'))
local initial=starts
run(1440)
assert(B.clip=='orbit' and starts==initial+1 and tracks()==score)
assert(table.concat(lines)=='01234')
tap('mouse left')
assert(B.exit and table.concat(lines)=='012345' and player.file:find('/outro'))
run(129)
assert(M.page=='prep' and not B.time and streams[tracks()]:find('music/41.mp3') and starts==stops)
assert(locked and canPan and not actions.FireWeapon)
S.locale='en' S.subtitles=4
tap('down','down','enter','enter','d','mouse left','a') run(16)
assert(B.line==4 and visible('ru/c4_9') and B.position<.5 and B.clip=='report')
assert(starts==initial+3)
assert(table.concat(lines)=='01234501234')
tap('enter') run(80)
assert(visible('en/ready') and not B.exit)
tap('mouse right','backspace','b')
assert(M.page=='brief' and B.time and not B.exit)
tap('space')
assert(M.page=='prep' and M.row==3 and not B.time)
assert(locked and canPan and not actions.Delete)
S.subtitles=5 S.locale='ru'
tap('enter','enter','enter') run(40)
assert(B.line==2 and visible('ru/c2_16') and select(2,tracks()))
assert(S.subtitles==5 and S.caption({ru='optional dialogue'})==nil)
run(300) assert(visible('ru/goal') and visible('ru/c3_9'))
tap('space')
-- A build resolving explicit filenames must recover, without opening
-- another narrator, then clean up if a subsequent play lacks video APIs.
local native=PlayMovie
function PlayMovie(parent,name,file)
    if not file:find('.ogv',1,true) then return false end
    return native(parent,name,file)
end
tap('enter') run(20)
assert(player.file:find('.ogv',1,true))
tap('b','backspace','mouse right')
assert(M.page=='brief' and player and B.clip=='report')
tap('space')
-- A native player may accept a file yet never advance either clock.
local clock=GetMovieTime
PlayMovie=native
GetMovieTime=function() return 0 end
GetMovieProgress=GetMovieTime
local opened=starts
tap('enter') run(86)
assert(not player and starts==stops and starts==opened+2 and B.position>.3)
assert(locked and canPan)
local function background()
    local scale=math.min(screenW/1920,screenH/1080)
    for _,c in pairs(controls) do
        if c.show and c.file and c.file:find('/m01/still_') then
            assert(math.abs(c.size.x-1920*scale)<.01 and math.abs(c.size.y-1080*scale)<.01)
            assert(math.abs(2*c.pos.x+c.size.x-screenW)<.01 and math.abs(2*c.pos.y+c.size.y-screenH)<.01)
            return c.file
        end
    end
    error('no fallback picture')
end
local picture=background()
local frozen=B.position
paused=true run(90) paused=false
assert(picture==background() and frozen==B.position)
screenW,screenH=1440,1080
run(150) assert(picture~=background())
screenW,screenH=2560,1080 run(1) background()
screenW,screenH=1920,1080
tap('space')
GetMovieTime,GetMovieProgress=clock,nil
-- Some players stop the clock on the last sample instead of reporting 18.0.
GetMovieTime=function(parent,name) return math.min(18-1/30,clock(parent,name)) end
tap('enter') run(1082)
assert(B.clip=='deploy' and player.file:find('/deploy') and not locked)
tap('space')
GetMovieTime=clock
-- A decoding failure must preserve the current line and return the lock.
tap('enter') run(153)
local stalled=now-player.started
local lastTime,voice=B.position,select(2,tracks())
GetMovieTime=function() return stalled end
run(45)
assert(not player and starts==stops and B.position>lastTime and B.position<lastTime+1)
assert(locked and canPan and B.line==1 and select(2,tracks())==voice and visible('ru/c1_6'))
assert(visible('still_focus'))
tap('space')
-- Older builds expose only normalized progress.
GetMovieTime=nil
GetMovieProgress=function(parent,name) return clock(parent,name)/18 end
tap('enter') run(140)
assert(B.line==1 and B.position>2 and not locked and not canPan)
tap('space')
GetMovieProgress=nil
-- An immediate failure must also leave no input/camera changes behind.
GetMovieTime=clock
PlayMovie=function() error('unsupported file') end
tap('enter') run(30)
assert(not player and locked and canPan and visible('still_world'))
tap('space')
PlayMovie=nil
S.subtitles=1 S.fxVolume=0
tap('enter','enter') run(19)
assert(visible('ru/c1_6') and not select(2,tracks()) and background())
run(380) assert(visible('still_forces'))
run(360) assert(visible('still_bridge'))
run(350) assert(B.clip=='deploy')
run(2100) assert(B.clip=='orbit' and visible('ru/ready'))
tap('mouse left') run(130)
assert(M.page=='prep' and M.row==3)
S.fxVolume=70
PlayMovie=native
tap('enter') run(30)
OnExit()
assert(not B.time and not next(streams) and not next(controls) and not player and starts==stops)
assert(not locked and canPan and actions.FireWeapon and actions.Delete)
function textures()
    for i=1,32 do
        local k,v=debug.getupvalue(AC6Draw.sprite,i)
        if k=="images" then return v end
    end
end
""")
for _,file in g.textures().items():assert Path(file).is_file(),file
assert not any('/motion/' in file for _,file in g.textures().items())
if '--release' in sys.argv:
    assert not any(Path('media/menu/m01/motion').glob('*'))
for i in range(6):
    subprocess.run([os.environ.get('FFMPEG','ffmpeg'),'-v','error','-i',f'media/menu/m01/line{i}.mp3','-f','null','-'],check=True)
root=Path(g.AC6Media('menu/m01/screen')).parent
for name,n in [('report',540),('deploy',340),('orbit',720),('outro',63)]:
    decode=subprocess.run([os.environ.get('FFMPEG','ffmpeg'),'-hide_banner','-nostdin','-xerror','-i',str(root/(name+'.ogv')),
        '-an','-vsync','0','-f','null','-'],check=True,capture_output=True)
    info=decode.stderr.decode('utf8','replace')
    # With no audio stream this bundled FFmpeg may print the rate as tbr.
    assert re.search(r'Video: theora, yuv420p, 1920x1080 \[SAR 1:1 DAR 16:9\], 30 (fps|tbr)',info),info
    assert 'Audio:' not in info,info
    assert not any(msg in info for msg in ('Broken file','Error','Coefficient index overflow')),info
    assert int(re.findall(r'frame=\s*(\d+)',info)[-1])==n,info
with Image.open(root/'screen.png') as im:
    assert im.size==(1920,1080)
    im.verify()
for stage in ('world','focus','forces','bay','bridge','deploy','orbit','outro'):
    with Image.open(root/f'still_{stage}.png') as im:
        assert im.size==(1920,1080)
        im.verify()
print('Theora 1920x1080 at 30 fps, 1663 decoded frames, no audio track or frame sequence')
print('M01 briefing: frame fit, movie clock, 24 s loop, skip, pause, captions, off override, control lock, fallback and cleanup passed')
