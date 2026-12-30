"""Mission 01 radio, sound routing and both reinforcement branches, without Forts."""
from pathlib import Path
import os, re, sys
from radio_media import measure
for line in Path("tools/radio_lines.txt").read_text("utf8").splitlines():
    if "|" in line:
        _,zh,en,ru=line.split("|")
        for callsign in re.findall(r"\b(?:Number|Garuda|Strigon) \d+\b",en):
            assert zh.count(callsign)==en.count(callsign),line
base = Path("tools/check.py").read_text().split("tex={}")[0]
if "--release" in sys.argv:
    os.chdir("../.build/AC6_main")
exec(base)
lua.execute("""
local W,B,F,C,R=AC6Weapons,AC6Bay,AC6Finale,AC6Coop,AC6Sortie
local limit=AC6Mission.reinforcementSeconds*120
assert(limit==28800)
local function clear(p,room)
    local s=room and room.world or p.weapons
    for i=1,#s.targets do
        local o=s.targets[i]
        if o.required and o.health>0 then
            if room then assert(C.damage(room,p,i,10,p,1))
            else assert(W.damage(p,o,10,"player",false,1)) end
        end
    end
end
for _,delta in ipairs({-1,0,1}) do
    local p={score=0}
    B.reset(p) W.reset(p) R.start()
    local s=p.weapons
    local initial=#s.targets
    s.tick=limit+delta
    clear(p)
    if delta<=0 then
        assert(s.wave==1 and s.remaining==4 and not R.final(s))
        s.tick=limit+20000
        clear(p)
        assert(s.wave==2 and s.remaining==4 and not R.final(s))
        clear(p)
        assert(s.objectives==23 and p.score==4600)
    else
        assert(s.wave==0 and #s.targets==initial and s.objectives==15)
        assert(p.score==3000 and F.results(s).own==15)
    end
    F.step(s,p) R.advance(p,1)
    assert(R.final(s) and s.finale.phase=="hold" and R.save)
    local restored=R.restore(false)
    assert(restored.weapons.wave==s.wave and R.final(restored.weapons))
    s.finale.time=959 F.step(s,p)
    assert(s.finale.phase=="film")
    F.afterFilm(s)
    s.finale.time=F.strigonTick-2 F.step(s,p)
    assert(not s.finale.strigonAt and s.interceptor~="strigon")
    F.step(s,p)
    assert(s.finale.strigonAt==F.strigonTick)
    local D=AC6Draw
    D.begin() AC6Radio.hud(p,{}) D.finish()
    assert(active("radio/zh_strigon1"))
    F.step(s,p)
    assert(s.interceptor=="strigon" and #s.targets==initial+(delta<=0 and 8 or 0)+8)
end
function GetGameMode() return 'Multiplayer' end
function GetLocalClientIndex() return 0 end
function SendScriptEvent() end
for _,delta in ipairs({0,1}) do
    C.start(true)
    for i=0,1 do AC6FlightInput(i,1,0,1,0,0,0) end
    local room=data.ac6Flight
    local world=room.world
    local initial=#world.targets
    world.tick=limit+delta
    clear(room.pilots[1],room)
    if delta==0 then
        assert(world.wave==1 and not room.checkpoint)
        world.tick=limit+999
        clear(room.pilots[0],room)
        assert(world.wave==2 and not room.checkpoint)
        clear(room.pilots[1],room)
    else
        assert(#world.targets==initial and room.score==3000 and world.wave==0)
    end
    F.step(world,room.pilots[0],room)
    for i=0,1 do assert(room.checkpoint[i] and R.final(room.pilots[i].weapons)) end
    assert(world.finale.phase=="hold")
    C.stop()
end

local A,S,D,H=AC6Music,AC6Settings,AC6Draw,AC6Radio
A.stop()
local files,levels,paused,stopped={},{},{},{}
function Log() end
function StartStream(file,gain)
    files[#files+1]=file
    levels[#files]=gain
    return #files
end
function AdjustStreamVolume(id,dt,vol) levels[id]=vol end
function PauseStream(id,flag) paused[id]=flag end
function StopStream(id) stopped[id]=true OnStreamComplete(id,false) end
assert(A.startMatch())
local p={score=0}
B.reset(p) W.reset(p)
local s=p.weapons
local cam={mix=0}
local function show(t)
    s.tick=math.floor(120*t+.5)
    D.begin() H.hud(p,cam) D.finish()
end
local function last(key) return files[#files]:find("/radio/"..key..".mp3",1,true) end
show(8)
assert(last("ghost") and active("radio/zh_ghost1") and active("radio/motion/awacs1"))
show(8.3)
assert(active("radio/motion/awacs5") and not active("radio/motion/awacs1"))
local function window(frame)
    local o=active("radio/motion/awacs"..frame)
    for _,v in ipairs({o.pos.x,o.pos.y,o.size.x,o.size.y}) do assert(v==math.floor(v)) end
    return table.concat({o.pos.x,o.pos.y,o.size.x,o.size.y},",")
end
local bounds=window(5)
local y=active("radio/zh_ghost1").pos.y
cam.chase,cam.mix=true,1
show(8.3) assert(active("radio/zh_ghost1").pos.y==y and window(5)==bounds)
for mode=2,3 do
    cam=AC6Camera.view(p,mode)
    assert(cam.mix==0)
    show(8.3)
    assert(active("radio/zh_ghost1").pos.y==y and window(5)==bounds)
end
local voice=#files
assert(math.abs(levels[voice]-.7)<.001 and math.abs(levels[1]-.434)<.001)
A.switchWeapon(2) A.launch(1,1) A.missionEffect("burst")
assert(not stopped[voice])
A.pauseBrief(true) assert(paused[voice])
A.pauseBrief(false) assert(not paused[voice])
S.fxVolume=30 A.apply("fxVolume") assert(levels[voice]==.3)
S.musicVolume=50 A.apply("musicVolume") assert(levels[1]==.31)
S.subtitles=4 show(8.4) assert(active("radio/ru_ghost1"))
S.subtitles=3 show(8.5) assert(active("radio/en_ghost1"))
S.subtitles=5 show(8.6) assert(not active("radio/en_ghost1") and active("radio/motion/awacs10"))
assert(window(10)==bounds)
OnStreamComplete(voice,false)
assert(levels[1]==.5)
S.fxVolume=0 S.subtitles=2
local total=#files
show(13)
assert(#files==total and active("radio/zh_orders1"))
S.fxVolume=70
show(240)
s.selected={locked=true}
show(241)
assert(last("lock"))
show(242) show(243)
cam.alert=true show(243.05)
assert(last("lock"))
cam.missileAlert=true show(243.1) show(244) show(245) show(245.59)
assert(last("lock"))
-- Garuda 1's eight-second interval outlasts the usual three-second gap.
for i=246,248 do show(i) end
show(248.99) assert(last("lock"))
show(249) assert(last("warning"))
cam.alert,cam.missileAlert=false,false
for i=250,257 do show(i) end
W.damage(p,s.targets[1],10,"player")
show(257.1) assert(last("down"))
H.reset()
s.friends[s.wingman].health=0
total=#files show(21.5) assert(#files==total)
s.friends[s.wingman].health=4
s.objectives=0 show(8) assert(#files==total)
s.objectives=12
H.reset()
seen={}
for _,phase in ipairs({"opening","hold","nimbus","escape","egress"}) do
    local duration=({opening=335,hold=8,nimbus=102,escape=115,egress=15})[phase]
    if phase~="opening" then s.finale={phase=phase} end
    local untilTime=0
    for frame=0,duration*10-1 do
        local t=frame/10
        local f=s.finale
        if f then f.time,f.left,f.exitLeft=t*120,F.escapeTicks-t*120,F.exitTicks-t*120 end
        if phase=="nimbus" and f.time==F.strigonTick then f.strigonAt=f.time end
        local prev=#files
        show(t)
        if phase=="egress" and frame==26 then assert(active("radio/zh_clear1")) end
        if phase=="egress" and frame==30 then assert(active("radio/zh_clear2") and last("clear")) end
        if prev~=#files then
            local name=files[#files]:match("radio/(%w+).mp3")
            assert(name and t+.001>=untilTime,phase.." "..tostring(name))
            untilTime=t+AC6RadioClips[name].length
            assert(untilTime<=duration,name)
            assert(not seen[name],name)
            seen[name]=true
        end
    end
end
for _,key in ipairs({"ghost","roger","turning","missiles","strigon","attack","evacuate","protest","clear","promise"}) do
    assert(seen[key],key)
end
for _,name in ipairs({"fleetcheck","sectorcall","goodwork","evacdone","needammo","shelter","holdline","citysaved","fleetfire"}) do
    assert(seen[name],name)
end
local function setup()
    H.reset()
    B.reset(p) W.reset(p)
    s=p.weapons
    show(230)
end
setup()
s.support={mode="attack",started=s.tick}
show(230.1) assert(last("takeone"))
setup()
s.lastLaunch,s.lastRack=s.tick,2
s.racks[2].ammo=4
show(230.1) assert(last("lowxma"))
setup()
s.selected={visible=true,kind="air",x=p.x+500*p.fx,y=p.y,z=p.z+500*p.fz}
show(230.1) assert(last("gunsrange"))
setup()
for _,o in ipairs(s.targets) do if o.model=="c17" then o.cargo=0 end end
s.targets[#s.targets+1]={carrier=27,health=1,kind="ground"}
show(230.1) assert(not last("dropclear"))
s.targets[#s.targets].health=0
show(231) show(231.2)
assert(last("dropclear") and active("radio/zh_dropclear1"))
setup()
W.damage(p,s.targets[8],4,"player")
show(230.5) show(231)
-- Kill after the initial one-second quiet period.
W.damage(p,s.targets[9],4,"player")
show(231.1) assert(last("chopper"))
setup()
s.lastLaunch,s.lastRack=s.tick,1
show(230.1) assert(last("foxtwo"))
setup()
s.lastLaunch,s.lastRack=s.tick,2
show(230.1) assert(last("foxthree"))
A.stop()
print("Solo, coop, checkpoint, radio timelines, captions, tactical calls, pause and mixing passed")
""")
assets=Path("media/radio")
levels=[]
for name,clip in g.AC6RadioClips.items():
    mp3=assets/(name+".mp3")
    assert (not mp3.is_file())==bool(clip.textOnly),name
    for i in range(1,len(clip)+1):
        for lang in ("zh","ru","en"):
            with Image.open(assets/(lang+"_"+clip[i][2]+".png")) as im:
                assert im.size==(1152,140)
                im.verify()
    if clip.textOnly: continue
    loudness,peak=measure("-i",mp3)
    assert -16.6<=loudness<=-15.4 and peak<=-2,(name,loudness,peak)
    levels.append((loudness,peak))
from radio_motion import takes
for key,(_,_,count) in takes.items():
    frames=set()
    border=None
    for i in range(1,count+1):
        file=assets/"motion"/f"{key}{i}.png"
        with Image.open(file) as im:
            assert im.size==(316,220)
            rgb=im.convert("RGB")
            edge=tuple(rgb.crop(box).tobytes() for box in (
                (0,0,316,6),(0,214,316,220),(0,6,6,214),(310,6,316,214)))
            if border is None: border=edge
            assert edge==border,file
        frames.add(file.read_bytes())
    assert len(frames)>count*.5,key
assert len(levels)==len(list(assets.glob("*.mp3")))
print(len(levels),"radio clips,",min(levels)[0],"to",max(levels)[0],"LUFS, peak",max(p for _,p in levels),"dBTP")
