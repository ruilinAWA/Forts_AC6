"""Sandbox purchase unlock, deployment, checkpoint and return-line loadout tests."""
from pathlib import Path

base=Path('tools/check.py').read_text(encoding="utf8").split("snap('launch')")[0]
exec(base.replace('AC6Menu.home=function() AC6Music.startMatch() end',''))
lua.execute("""
local W,M,H,R,B=AC6Weapons,AC6Menu,AC6Hangar,AC6Sortie,AC6Resupply
local original=Log
function Log(message)
    if not message:find("Sandbox console HUD") and not message:find("M03 return") then original(message) end
end
function GetGameMode() return 'Sandbox' end
local pilot
local old=W.step
function W.step(p,...) pilot=p old(p,...) end
local function keys(...)
    for _,k in ipairs({...}) do OnKey(k,true) OnKey(k,false) run(2) end
end
local function command(txt)
    keys('Ctrl+Shift+Alt+Ins')
    assert(AC6Console.open)
    for j=1,#txt do
        local k=txt:sub(j,j)
        OnKey(k,true) OnKey(k,false)
    end
    keys("enter","Ctrl+Shift+Alt+Ins")
    assert(not AC6Console.open)
end
Load(true) run(3)
local function status(i) return H.aircraftState(H.planes[i].code) end
assert(status(2)=="locked" and status(3)=="locked")
M.missionMenu(3,false) run(2)
keys("down","enter","down")
assert(H.index==2 and active('menu/m03/zh/unknown'))
command("unlock 4")
assert(status(2)=="available" and status(3)=="available" and status(4)=="locked")
assert(H.credits==0 and not H.inventory[2] and not H.inventory[3])
keys("enter","enter")
assert(H.notice=="funds" and not H.inventory[2])
command("money +150000")
keys("enter","enter","enter")
assert(H.credits==100500 and status(2)=="owned" and H.owned(2,1) and not H.owned(2,2))
keys("enter","down","enter","enter","enter","d","enter","enter","d","enter","enter")
assert(H.owned(2,2) and H.owned(2,3) and H.owned(2,4))
keys("b","down","enter","enter","enter")
assert(status(3)=="owned" and H.owned(3,1))
keys("enter","down","enter","enter","enter","d","enter","enter")
assert(H.owned(3,2) and H.owned(3,3) and H.credits==5500,H.credits)
keys("b","b","up","enter","down","enter","a")
assert(M.page=="loadout" and H.index==2 and H.slot==4)
keys("enter","down","down","enter","a","enter")
assert(M.standby and M.plane==2 and M.slot==4 and M.wingPlane==3 and M.wingSlot==3)
assert(active("menu/hangar_ui/shortSFFS") and active("menu/hangar_ui/shortXAGM"))
run(30)
keys("enter")
assert(M.page=="departure")
run(122,1/30)
assert(AC6Departure.ready)
keys("enter")
run(30)
assert(pilot and pilot.mission==3)
local p,s=pilot,pilot.weapons
local wing=s.friends[s.wingman]
assert(s.plane==2 and s.racks[2].code=="SFFS" and s.racks[2].ammo==12)
assert(wing.plane==3 and wing.model=="a10" and wing.specialWeapon=="XAGM" and wing.specialAmmo==56)
assert(active("mir/body") and not active("f16/body"))
print("M04 shop and mixed flight entered Sipli")
s.racks[2].ammo=3 wing.specialAmmo=7
R.leave(p,1,false)
R.prepare()
local restored=R.restore(true)
assert(restored.weapons.plane==2 and restored.weapons.racks[2].ammo==3)
assert(restored.weapons.friends[s.wingman].specialAmmo==7 and M.slot==4)
p.damage=35
B.enter(p,1)
assert(p.service.pilot.weapons.plane==2)
B.key(p,"space")
local b=p.service
assert(b.phase=="service" and b.pilot.damage==0 and b.pilot.weapons.racks[1].ammo==110)
local function service(...)
    for _,k in ipairs({...}) do assert(B.key(p,k)) end
end
service("down","enter")
assert(#b.options==4 and b.options[b.pick].code=="SFFS")
service("left","enter","down","enter")
assert(b.slot==3 and #b.options==3 and b.options[b.pick].code=="XAGM")
service("left","enter","down","enter","space")
assert(B.update(p,{},1/60,1,false))
assert(not p.service and s.plane==2 and s.slot==3 and s.racks[2].code=="GPB" and s.racks[2].ammo==20)
assert(wing.plane==3 and wing.strikeRack.code=="FAEB" and wing.specialAmmo==25)
assert(p.damage==0)
print("Resupply restored both types without altering mission progress")
-- Replay a genuine mission checkpoint after changing the live loadout.
s.sipli.cleared=1
s.racks[2].ammo=9
R.start() R.advance(p,3)
W.service(p,4)
restored=R.restore(false)
assert(restored.weapons.plane==2 and restored.weapons.slot==3 and restored.weapons.racks[2].ammo==9)
assert(M.slot==3 and M.plane==2 and M.wingPlane==3 and M.wingSlot==2)
print("PASS mission 3 checkpoint with GPB and FAEB")
-- Test the actual order path with everything except Garuda 2 stationary.
local function attack(plane,slot,code,nTargets)
    local p=R.restore(false)
    M.wingPlane,M.wingSlot=plane,slot
    R.wingPlane,R.wingSlot=plane,slot
    local s=p.weapons
    M.configureWing(s)
    local o=s.friends[s.wingman]
    assert(o.specialWeapon==code)
    for _,v in ipairs(s.friends) do v.hold=v~=o end
    local air=code=="XMA4"
    local n=0
    for _,t in ipairs(s.targets) do
        t.hold,t.health=true,0
        if n<nTargets and t.kind==(air and "air" or "ground") then
            n=n+1
            t.required,t.zone,t.unmarked=false,n==2 and 2 or 1,false
            t.x,t.z=((n-1)%3-1)*340,1200+math.floor((n-1)/3)*390
            t.y=air and 900 or AC6Sipli.surface(t.x,t.z)+1.5
            t.vx,t.vy,t.vz=0,0,0
            t.health,t.maxHealth=air and 1 or 4,4
            if n==1 then s.selected=t end
        end
    end
    s.operation=1
    s.replay={frames={},shots={}}
    o.x,o.y,o.z=0,900,-3600
    o.vx,o.vy,o.vz=0,0,320
    o.wingMSSL=math.huge
    local k={}
    AC6Orders.input(p,k,"up",true) AC6Orders.input(p,k,"up",false)
    return p,o,s
end
local function intercept(plane,slot,code,want)
    local p,o,s=attack(plane,slot,code,6)
    assert(o.guidedRack and not o.strikeRack)
    local ammo,player=o.specialAmmo,s.racks[2].ammo
    local category=code=="XMA4" and "wingAir" or "wingGround"
    local kills,initial=AC6Gallery.log.kills[category],M.stats[3]
    local seen,first,total={},nil,0
    for i=1,1200 do
        s.tick=s.tick+1
        AC6CombatAI.sipli(s,AC6Sipli,p)
        for _,a in ipairs(s.airMissiles) do
            if a.age==1 and a.source==o.id and a.ally then
                assert(a.weapon==code and a.wingGuided and a.profile.code==code and a.esm==0)
                assert(s.targets[a.target].zone==1 and not seen[a.target])
                assert(not first or s.tick==first+total*a.profile.interval)
                seen[a.target],first,total=true,first or s.tick,total+1
            end
        end
        if i==2 then
            R.leave(p,1,false) R.prepare() p=R.restore(true) s=p.weapons o=s.friends[s.wingman]
            assert(o.specialAmmo==ammo-1 and #s.airMissiles==1,code..": "..o.specialAmmo.." left, "..#s.airMissiles.." fired")
        end
        if total==want and #s.airMissiles==0 then break end
    end
    assert(total==want and o.specialAmmo==ammo-want and o.guidedRack.ammo==o.specialAmmo)
    for id in pairs(seen) do assert(s.targets[id].health==0,code.." missed #"..id) end
    assert(s.racks[2].ammo==player and #s.replay.shots==0 and initial==M.stats[3])
    assert(AC6Gallery.log.kills[category]==kills+want)
    print("PASS wing "..code.." guided rounds, kills and saved inventory",total)
end
intercept(1,1,"XMA4",4)
intercept(2,2,"XMA4",4)
intercept(3,3,"XAGM",4)
intercept(2,1,"LASM",1)
local function bombing(plane,slot,code)
    local p,o,s=attack(plane,slot,code,1)
    assert(o.strikeRack and not o.guidedRack)
    local t=s.selected
    t.health,t.maxHealth=2,2
    o.x,o.y,o.z=t.x,t.y+500,t.z-6000
    local ammo,kills=o.specialAmmo,AC6Gallery.log.kills.wingGround
    local launched,split,ignited,resumed=0,0,false,false
    for i=1,4200 do
        s.tick=s.tick+1
        AC6CombatAI.sipli(s,AC6Sipli,p)
        for _,a in ipairs(s.airMissiles) do
            assert(a.ally and a.source==o.id and a.store==code)
            if a.age==1 then
                if a.fragment then split=split+1 else launched=launched+1 end
            end
            if a.fuse then ignited=true end
        end
        if launched==1 and not resumed then
            resumed=true
            R.leave(p,1,false) R.prepare() p=R.restore(true) s=p.weapons o=s.friends[s.wingman]
            t=s.targets[t.id]
        end
        if launched>0 and not o.burst and #s.airMissiles==0 then break end
    end
    print("wing",code,"launched",launched,"bomblets",split,"health",t.health)
    -- The wide unguided rocket spread can miss the first pass at 6 km.
    -- Charge for complete 24-rocket bursts, including the one resumed in flight.
    local spent=ammo-o.specialAmmo
    assert(resumed and t.health==0 and spent>=1 and spent<=(code=="RCL" and 2 or 1))
    assert(launched==spent*(code=="RCL" and 24 or 1))
    assert((code=="FAEB")==ignited and split==(code=="SFFS" and 11 or 0))
    assert(o.strikeRack.ammo==o.specialAmmo)
    assert(AC6Gallery.log.kills.wingGround==kills+1 and #s.replay.shots==0)
end
bombing(2,3,"GPB")
bombing(2,4,"SFFS")
bombing(3,2,"FAEB")
bombing(3,1,"RCL")
-- Campaign M01 skips wingman selection, M02 starts with wheels down.
-- Run the purchased aircraft through both real menu/flight paths.
for mission=1,2 do
    for plane=2,3 do
        M.free=false
        M.missionMenu(mission,false)
        run(2)
        keys("enter","down")
        if plane==3 then keys("down") end
        assert(H.index==plane and H.sortie)
        keys("enter","enter")
        if mission==2 then
            assert(M.page=="wingplane")
            keys("down")
            if plane==2 then keys("down") end
            keys("enter","enter")
        end
        assert(M.standby and M.plane==plane and M.slot==1)
        keys("enter")
        run(125,1/30)
        assert(AC6Departure.ready)
        keys("enter")
        run(12)
        local p,s=pilot,pilot.weapons
        local dir=plane==2 and "mir/" or "a10/"
        assert(p.mission==mission and s.plane==plane and active(dir.."body"))
        assert(s.racks[2].code==(plane==2 and "LASM" or "RCL"))
        if mission==2 then
            assert(p.runway and active(dir.."gear32"))
            assert(s.friends[s.wingman].plane==5-plane)
        end
        keys("v")
        OnKey("shift",true)
        run(60,1/30)
        assert(p.throttle==1 and p.afterburner==(plane==2))
        assert((active("hud_ab")~=nil)==(plane==2))
        if mission==2 then
            run(506,1/30)
            assert(not p.runway and p.y>50 and not p.gear)
        end
        OnKey("shift",false)
        keys("v","v","tab")
        assert(active(dir.."body") and s.mode==2)
        local r=s.racks[2]
        local before=r.ammo
        keys("mouseright")
        assert(r.ammo==before-1)
        print("PASS M0"..mission,dir,r.code,p.speed)
    end
end
""")
