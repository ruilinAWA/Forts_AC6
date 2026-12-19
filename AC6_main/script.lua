dofile("scripts/forts.lua")
dofile(path.."/flight.lua")
dofile(path.."/draw.lua")
dofile(path.."/sea.lua")
dofile(path.."/f16.lua")
dofile(path.."/layers.lua")
dofile(path.."/orbit.lua")
dofile(path.."/airframe.lua")
dofile(path.."/clouds.lua")
dofile(path.."/islands.lua")
dofile(path.."/region.lua")
dofile(path.."/sites.lua")
dofile(path.."/bay.lua")
dofile(path.."/mission01.lua")
dofile(path.."/camera.lua")
dofile(path.."/audio.lua")
dofile(path.."/missile.lua")
dofile(path.."/weapons.lua")
dofile(path.."/radar.lua")
dofile(path.."/coop.lua")
local coop=AC6Coop
local weapons=AC6Weapons
local closeMenu=false
local camera=AC6Camera
local flight,draw,scene=AC6Flight,AC6Draw,AC6Bay
camera.scene=scene
local p,keys={},{}
local enabled,open,mode=false,false,1
local elapsed,sample,frames,slow,good,low=0,0,0,0,0,false
local tick=1/120
local MAX_RATE=60
local credit=0
local lookTime,overruns,headroom,limitOrbit=0,0,0,false
local previousTime,painted=nil,0
local interpolation
-- OnKey owns raw flight input. Suppress Forts' named actions as well,
-- including alternate bindings that bypass the original hotkeys.
local fortActions={"Delete","DeleteNode","DeleteDevice","CycleView","RepairArea",
    "PanUp","PanLeft","PanDown","PanRight","FireWeapon","FireWeaponCycle",
    "ToggleExpandedHud","NextReadyWeapon","NextMaterialType","NextDeviceType",
    "NextTechType","NextWeaponType","ActivateCommander","UpgradeDevice","ToggleGrid"}
local captured=false
local function capture(value)
    if value==captured then return end
    captured=value
    if LockControls then LockControls(value) end
    if EnableKey then
        for _,action in ipairs(fortActions) do pcall(EnableKey,action,not value) end
    end
end
local function leave()
    if not open then return end
    open,closeMenu=false,false
    keys={}
    capture(false)
    ShowHUD(true,true)
    if SetCursorColour then SetCursorColour(1,1,1,1) end
    draw.destroy()
end

local function enter()
    mode=1
    p={}
    camera.reset()
    local reset=scene.reset or flight.reset
    reset(p)
    weapons.reset(p)
    p.remainingTicks,p.score=30*60*120,0
    keys={}
    elapsed,sample,frames,slow,good,low=0,0,0,0,0,false
    credit=1/MAX_RATE
    lookTime,overruns,headroom,limitOrbit=0,0,0,false
    previousTime,painted=nil,0
    open=true
    draw.create()
    capture(true)
    ShowHUD(false,true)
    -- The opaque flight background already covers the original world.
    -- Leave the world render loop running so HUD anchors are laid out.
    if SetCursorColour then SetCursorColour(1,1,1,0) end
end

local function update(callbackTime)
    if not open then enter() end
    if closeMenu then
        if HideContextMenu then HideContextMenu(HIDECONTEXT_ALL or 1) end
        closeMenu=false
    end
    -- Forts 1.39 can pass a steadily increasing value to OnUpdate.
    -- Use the session clock and always advance its baseline, even on pause.
    local now=GetRealTime()
    local delta=previousTime and now-previousTime or 0
    previousTime=now
    local suspended=delta<0 or delta>.3 or (IsConsoleActive and IsConsoleActive()) or (IsPaused and IsPaused())
    if suspended then
        keys={}
        delta=0
        sample,frames,slow=0,0,0
        lookTime,credit=0,0
    end
    local dt=math.max(0,math.min(.1,delta))
    sample=sample+dt
    if coop.active then
        coop.send(keys)
    else elapsed=elapsed+dt end
    while not coop.active and elapsed>=tick do
        if scene.step(p,keys,tick) then
            weapons.respawn(p)
            keys={}
        else
            weapons.step(p,keys,scene)
        end
        if p.remainingTicks>0 then p.remainingTicks=p.remainingTicks-1 end
        elapsed=elapsed-tick
    end
    credit=credit+dt
    lookTime=lookTime+dt
    local interval=limitOrbit and not scene.nearBridge and 1/30 or 1/MAX_RATE
    if credit+1e-7<interval then return end
    credit=math.max(0,math.min(interval,credit-interval))
    if coop.active then
        local pilot=coop.view(lookTime,interpolation)
        if not pilot then return end
        p=pilot
    end
    if painted==1 or painted==4 then draw.resize() end
    draw.begin()
    camera.look(keys,lookTime)
    lookTime=0
    local view=camera.external and 1 or mode
    local cam=camera.view(p,view)
    if coop.active then coop.camera(cam) end
    scene.draw(cam,low or limitOrbit)
    weapons.world(p,cam)
    local base=draw.count()
    local mapCost=scene==AC6Bay and (GetRealTime()-now) or 0
    if view==1 then
        draw.jet(p,cam)
    else
        draw.airspace() -- keep cockpit and fixed gauges in stable slots too
        if view==2 then draw.cockpit() end
    end
    camera.hud(p,cam,view)
    weapons.hud(p,cam)
    AC6Radar.hud(p)
    if coop.active then p.col,p.row=p.weapons.col,p.weapons.row end
    local total=draw.finish()
    -- Only restrict a sustained expensive orbit. Keep the simulation at 120 Hz.
    -- Some Forts builds advance the clock once per callback, so also check delta.
    if camera.external then
        local cost=GetRealTime()-now
        if not limitOrbit then
            if cost>.011 or delta>.025 then overruns=overruns+1
            else overruns=math.max(0,overruns-1) end
            if overruns>=3 then limitOrbit,headroom=true,0 end
        else
            if cost<.006 and delta<.017 then headroom=headroom+1 else headroom=0 end
            if headroom>=45 then limitOrbit,overruns=false,0 end
        end
    else
        limitOrbit,overruns,headroom=false,0,0
    end
    painted=painted+1
    if painted==5 or painted==60 or painted==300 or painted==600 or painted==1800 or painted==3600 then
        Log(string.format("[AC6] flat draw=%d size=%dx%d dt=%.5f z=%.2f mode=%d slots=%d clouds=%d fog=%.2f",painted,draw.w,draw.h,dt,p.z,mode,total,AC6Clouds.visible,AC6Clouds.density))
    end
    frames=frames+1
    if base>340 or (scene==AC6Bay and (base>300 or mapCost>.008)) then slow=slow+1 end
    if sample>=1 then
        draw.resize()
        if not low and ((frames<36 and not limitOrbit) or slow>frames*.4) then
            low,good=true,0
        elseif low then
            if frames>=48 and slow==0 then good=good+1 else good=0 end
            if good>=5 then low,good=false,0 end
        end
        sample,frames,slow=0,0,0
    end
end

local function screen(fn,dt)
    local old=GetControlFrame()
    SetControlFrame(0)
    local ok,reason=pcall(fn,dt)
    if not ok then
        enabled=false
        capture(false)
        pcall(leave)
        Log("[AC6] "..tostring(reason))
    end
    SetControlFrame(old)
end

local function stop()
    capture(false)
    enabled,closeMenu=false,false
    coop.stop()
    AC6Music.stop()
    if open then screen(leave) end
end
-- Only change this match's stock AI. Use side ownership (identical on
-- all clients), never a local player's team to drive simulation changes.
local disableBot=[[
    if not data.HumanAssist then
        data.Disable=true
        data.DisableCommander=true
        data.DisableAntiAir=true
        data.DisableOffence=true
    end
]]
function AC6DisableOpponent()
    if not (enabled or coop.active) or not ExecuteInScript or not IsHumanOnSide then return end
    local left,right=IsHumanOnSide(1),IsHumanOnSide(2)
    if (not left)==(not right) then return end
    local enemy=left and 2 or 1
    local seen={}
    if GetDeviceCountSide and GetDeviceIdSide and GetDeviceTeamIdActual then
        for i=0,GetDeviceCountSide(enemy)-1 do
            local team=GetDeviceTeamIdActual(GetDeviceIdSide(enemy,i))
            if team and team%(MAX_SIDES or 100)==enemy and not seen[team] then
                seen[team]=true
                pcall(ExecuteInScript,"ai/ai.lua",team,disableBot)
            end
        end
    end
    if not next(seen) then
        for slot=0,7 do
            pcall(ExecuteInScript,"ai/ai.lua",enemy+slot*(MAX_SIDES or 100),disableBot)
        end
    end
end
function Load(gameStart)
    stop()
    if InReplay and InReplay() then return end
    coop.start(gameStart)
    enabled=not (coop.active and GetLocalTeamId and GetLocalTeamId()==(TEAM_OBS or -3))
    AC6DisableOpponent()
    -- Some maps load the bot after this callback.
    if ScheduleCall then ScheduleCall(1,AC6DisableOpponent) end
    if not enabled then return end
    capture(true)
    AC6Music.startMatch()
    Log("[AC6] Flight loaded. X cycles targets, V switches view.")
end
function Update(frame) coop.update(frame) end
function OnUpdate(delta,factor)
    interpolation=factor
    if enabled then
        screen(update,delta)
    elseif open then screen(leave) end
end
local aliases={uparrow="up",downarrow="down",leftarrow="a",rightarrow="d",
    leftmouse="mouseleft",leftmousebutton="mouseleft",mousebuttonleft="mouseleft",
    rightmouse="mouseright",rightmousebutton="mouseright",mousebuttonright="mouseright",
    mouse1="mouseleft",mouse2="mouseright",spacebar="space",numpad1="1",numpad2="2",
    left="a",right="d",leftctrl="lctrl",rightctrl="rctrl"}
local controls={w=true,a=true,s=true,d=true,q=true,e=true,up=true,down=true,
    tab=true,["1"]=true,["2"]=true,mouseleft=true,mouseright=true,space=true,
    c=true,i=true,j=true,k=true,l=true,x=true,r=true,
    shift=true,leftshift=true,rightshift=true,lshift=true,rshift=true,ctrl=true,
    control=true,leftcontrol=true,rightcontrol=true,lctrl=true,rctrl=true,v=true}

function OnKey(key,down)
    if not enabled or (IsConsoleActive and IsConsoleActive()) or (IsPaused and IsPaused()) then
        keys={}
        return false
    end
    if type(key)~="string" then return true end
    local name=key:lower():gsub("[%s_%-]","")
    name=key==" " and "space" or aliases[name] or name
    if name=="escape" or name=="esc" or name=="pause" or name=="`" then
        keys={}
        return false
    end
    if not controls[name] or not open then return true end
    if name=="mouseright" then closeMenu=true end
    local pressed=down and not keys[name]
    if pressed then
        if not coop.active then weapons.press(p,keys,name) end
        if name=="v" then mode=mode%3+1 end
    end
    keys[name]=down or nil
    if coop.active then coop.send(keys,pressed and name or nil) end
    return true
end
function OnRestart() Load(true) end
function OnStreamComplete(id,fromReplay) AC6Music.complete(id,fromReplay) end
function OnGameResult() stop() end
function OnSeek() stop() end
function Cleanup() stop() end
function OnExit() stop() end
