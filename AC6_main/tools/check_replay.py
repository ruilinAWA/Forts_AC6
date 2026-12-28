"""Check live M01/M02 flight and projectile histories, checkpoints and debrief layers."""
from pathlib import Path
exec(Path('tools/check.py').read_text(encoding='utf8').split("snap('launch')")[0])

lua.execute("""
local E,F,W,R=AC6Debrief,AC6Finale,AC6Weapons,AC6Sortie
function exercise(mission)
    E.reset()
    AC6Menu.mission=mission
    R.start()
    local scene=mission==2 and AC6Vitoze or AC6Bay
    local p={score=0,remainingTicks=144000}
    scene.reset(p)
    p.runway,p.gear,p.speed=nil,nil,430
    p.x,p.y,p.z=0,1280,0
    W.reset(p)
    local s=p.weapons
    local history=s.replay
    assert(#history.frames==1 and #history.shots==0)
    for i=1,1200 do
        local t=i/120
        p.x,p.y,p.z=2400*math.sin(.23*t),1280+190*math.sin(t),t*255
        p.fx,p.fy,p.fz=math.cos(.23*t),0,math.sin(.23*t)
        p.rx,p.ry,p.rz=p.fz,0,-p.fx
        p.ux,p.uy,p.uz=0,1,0
        W.step(p,{tap=i==414,launch=i==90 and 1 or i==365 and 2 or nil},scene)
        if i==180 and mission==1 then
            local old=s.remaining
            s.remaining,s.awaitingRetreat=0,true
            R.advance(p,1)
            s.remaining,s.awaitingRetreat=old,false
            assert(R.save)
        end
    end
    assert(#history.frames==11 and #history.shots==3)
    assert(history.shots[1].kind==1 and #history.shots[1]>12)
    assert(history.shots[2].kind==2 and #history.shots[2]>12)
    assert(history.shots[3].kind==0 and #history.shots[3]==8)
    if mission==1 then
        local retry=R.restore(false)
        local a=retry.weapons
        assert(#a.replay.frames==2 and #a.replay.shots==1)
        assert(a.shots[1].path==a.replay.shots[1] and a.replay~=history)
        assert(#a.shots[1].path<#history.shots[1])
        a.tick=240
        F.positionSample(retry,true)
        assert(a.replay.frames[3].cut and #history.frames==11)
        s.finale={phase="clear",bonus=2000,endTick=s.tick,damage=0,score=2000}
    else
        local live=#s.shots
        AC6VitozeRaid.finish(s,p)
        assert(live>0 and #s.shots==live and #history.frames==11 and history.closed)
        for _,a in ipairs(s.shots) do assert(not a.path and not a.target) end
        local last=history.shots[2]
        assert(last[#last-3]==s.tick)
        local count,ammo=#last,s.racks[1].ammo
        W.step(p,{tap=true,launch=1},scene)
        assert(s.gun>0 and s.racks[1].ammo==ammo-1)
        assert(#last==count and #history.shots==3 and #history.frames==11)
        s.finale.phase="clear"
    end
    E.update(p,0,false)
    assert(E.mission==mission and E.replay==history)
    E.update(p,E.narration.finish*.72,false)
    local tag=active('finale/track_garuda1')
    local panel=active('finale/'..AC6Settings.locale..'panel')
    local grid=active('finale/grid')
    assert(grid and tag and panel and grid.serial<tag.serial and tag.serial<panel.serial)
    local function visibleShots()
        local count=0
        for _,c in pairs(controls) do
            if c.show and c.color and c.color[1]==255 and c.color[2]==196 and c.color[3]==97 then
                assert(c.serial>grid.serial and c.serial<tag.serial)
                count=count+1
            end
        end
        return count
    end
    assert(visibleShots()>2)
    local t=E.time
    E.update(p,1,true)
    assert(t==E.time)
    E.key("x")
    E.update(p,.05,false)
    assert(visibleShots()>2 and active('finale/track_garuda1') and not active('finale/'..AC6Settings.locale..'panel'))
    E.key("x")
    E.update(p,.05,false)
end
""")
for mission in [1, 2]:
    g.exercise(mission)
    snap("flight-report-"+str(mission))
g.AC6Debrief.reset()
assert g.AC6Debrief.replay is None
print("M01/M02 flight, gun, MSSL, XMA4, checkpoint, pause and results layers passed")
