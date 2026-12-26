"""Exercise real scheduler edges with a native stream that finishes late."""
from pathlib import Path

exec(Path("tools/check.py").read_text("utf8").split("tex={}")[0])
lua.execute("""
local W,R,D,C,F,A,E=AC6Weapons,AC6Radio,AC6Draw,AC6Camera,AC6Finale,AC6Music,AC6Debrief
local p,s,current,failed,events,serial
local function reset(mission,t)
    current=nil
    E.reset() R.reset() A.stop()
    serial,events,failed=0,{},nil
    p={score=0,mission=mission,startPoint=1}
    local scene=({AC6Bay,AC6Vitoze,AC6Sipli})[mission]
    scene.reset(p) W.reset(p)
    s=p.weapons
    s.tick,s.selected=t*120,nil
    AC6Settings.subtitles,AC6Settings.fxVolume=2,70
end
function StartStream(file)
    serial=serial+1
    local name=file:match("/radio/(%w+)%.mp3")
    if name then
        if current then failed=current.name.." overlapped by "..name end
        local finish=s.tick+math.ceil(AC6RadioClips[name].length*120)
        current={name=name,id=serial,start=s.tick,finish=finish}
        events[#events+1]=current
    end
    return serial
end
function StopStream(id)
    if current and current.id==id then failed=current.name.." stopped at "..s.tick end
    OnStreamComplete(id,false)
end
local function frame()
    if current and s.tick>=current.finish+24 then
        OnStreamComplete(current.id,false)
        current=nil
    end
    C.beforeStep(p)
    for i=1,2 do
        -- The same aircraft can be painted as a different table. Include
        -- two paints of a tick at a rate switch, and no draws on some ticks.
        local v=math.floor((s.tick+i)/60)%2==0 and C.presentation(p,.5) or p
        D.begin() E.hud(v) R.hud(v,{}) D.finish()
        assert(not failed,failed)
    end
end
local function step(ticks)
    for i=1,ticks do
        s.tick=s.tick+1
        if not R.waitForTail(s) then F.step(s,p) end
        if F.frozen(s) then
            assert(s.network or not current,"transition before end of "..(current and current.name or "?"))
            return
        end
        if i%6==0 or i==ticks then frame() end
    end
end
local function spoken(index,name)
    local e=events[index]
    assert(e and e.name==name,name.." expected, got "..(e and e.name or "-"))
    if index>1 then
        local gap=e.start-events[index-1].finish
        assert(gap>=24 and gap<=48,name.." gap "..gap)
    end
end

-- Warlock is speaking when the last target in A is destroyed.
reset(3,98)
s.operation=1
local a=s.sipli.zones[1]
a.started,a.left=3600,4
frame() spoken(1,"spWarlockPush")
step(84)
a.left=a.total
assert(AC6SipliOps.skip(s,p,1))
step(260)
assert(#events==1 and active("radio/zh_spWarlockPush1"))
step(120)
spoken(2,"spWarlockWon")
assert(active("radio/zh_spWarlockWon1"))
step(6*120+120)
spoken(3,"spWarlockSplit")
assert(#events==3)

-- Clear B while the A victory response is on air, then continue into
-- the sweep while the first phase's last line is still playing.
reset(3,90)
assert(AC6SipliOps.skip(s,p,1))
step(70) spoken(1,"spWarlockWon")
assert(AC6SipliOps.skip(s,p,2))
step(120)
assert(active("radio/zh_spWarlockWon1") and #events==1)
step(6*120)
spoken(2,"spQuoxWon")
step(5*120)
spoken(3,"sipliQuox")
step(4*120)
spoken(4,"sipliOrders")
assert(#events==4)

-- Finishing early cannot let the success chime, a phase reset or the
-- report take away the last words. Exercise both return timelines.
reset(3,80)
assert(AC6SipliOps.skip(s,p,4))
step(150) spoken(1,"sipliOrders")
assert(AC6SipliOps.skip(s,p,5))
step(270)
assert(active("radio/zh_sipliOrders1") and #events==1)
step(31*120)
spoken(2,"sipliClear")
assert(s.finale.phase=="clear" and events[#events].name=="sipliHome")
reset(2,32)
frame() spoken(1,"vorders")
step(120)
s.remaining=0
step(4*120)
assert(active("radio/zh_vorders2") and #events==1)
step(32*120)
spoken(2,"vhome")
assert(#events==2 and s.finale.phase=="clear")

-- The last TGT may disappear during the opening chatter of Mission 01.
reset(1,13)
frame() spoken(1,"orders")
step(90)
s.remaining,s.awaitingRetreat=0,true
step(17*120)
spoken(2,"turning")
assert(#events==2 and s.finale.phase=="film")
-- A network movie starts on its original frame. Finish the last two
-- seconds locally over the opening without pausing the other pilots.
reset(1,3)
s.network=true
frame() spoken(1,"alert")
step(60)
s.remaining,s.awaitingRetreat=0,true
local before=s.tick
step(F.holdTicks)
assert(s.tick==before+F.holdTicks and s.finale.phase=="film")
spoken(2,"turning")
assert(current and current.name=="turning")
local frozen=s.tick
for i=1,60 do
    if current and frozen+6*i>=current.finish+24 then
        OnStreamComplete(current.id,false)
        current=nil
    end
    E.update(p,.05,false,{world=s})
    assert(not failed and s.tick==frozen)
    if i==1 then assert(E.tail and A.radioActive()) end
end
assert(not current and not E.tail and not A.radioActive() and #events==2)
print("Radio rate switches, delayed callbacks, A/B victories, regroup, sweep, solo/network film and both return calls passed")
""")
