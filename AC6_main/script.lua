dofile("scripts/forts.lua")
dofile(path.."/scripts/settings.lua")
dofile(path.."/scripts/flight.lua")
dofile(path.."/scripts/map_assets.lua")
dofile(path.."/scripts/flight_sprites.lua")
dofile(path.."/scripts/draw.lua")
dofile(path.."/scripts/sea.lua")
dofile(path.."/scripts/f16.lua")
dofile(path.."/scripts/layers.lua")
dofile(path.."/scripts/store_layers.lua")
dofile(path.."/scripts/orbit.lua")
dofile(path.."/scripts/aircraft.lua")
dofile(path.."/scripts/jet_layers.lua")
dofile(path.."/scripts/gear.lua")
dofile(path.."/scripts/airframe.lua")
dofile(path.."/scripts/clouds.lua")
dofile(path.."/scripts/islands.lua")
dofile(path.."/scripts/region.lua")
dofile(path.."/scripts/sites.lua")
dofile(path.."/scripts/bay.lua")
dofile(path.."/scripts/airfield.lua")
dofile(path.."/scripts/brillante.lua")
dofile(path.."/scripts/vitoze.lua")
dofile(path.."/scripts/sipli.lua")
dofile(path.."/scripts/bartolomeo.lua")
dofile(path.."/scripts/sipli_ops.lua")
dofile(path.."/scripts/fortress.lua")
dofile(path.."/scripts/vitoze_raid.lua")
dofile(path.."/scripts/orders.lua")
dofile(path.."/scripts/anti_air.lua")
dofile(path.."/scripts/combat_ai.lua")
dofile(path.."/scripts/mission01.lua")
dofile(path.."/scripts/camera.lua")
dofile(path.."/scripts/audio.lua")
dofile(path.."/scripts/missile.lua")
dofile(path.."/scripts/strike.lua")
dofile(path.."/scripts/weapons.lua")
dofile(path.."/scripts/radar.lua")
dofile(path.."/scripts/cockpit.lua")
dofile(path.."/scripts/sortie.lua")
dofile(path.."/scripts/finale.lua")
dofile(path.."/scripts/coop.lua")
dofile(path.."/scripts/crash.lua")
dofile(path.."/scripts/video.lua")
dofile(path.."/scripts/briefing.lua")
dofile(path.."/scripts/departure.lua")
dofile(path.."/scripts/hangar_catalog.lua")
dofile(path.."/scripts/hangar_geometry.lua")
dofile(path.."/scripts/hangar_aircraft.lua")
dofile(path.."/scripts/hangar_scene.lua")
dofile(path.."/scripts/hangar.lua")
dofile(path.."/scripts/gallery.lua")
dofile(path.."/scripts/menu.lua")
dofile(path.."/scripts/debrief.lua")
dofile(path.."/scripts/radio_clips.lua")
dofile(path.."/scripts/vitoze_clips.lua")
dofile(path.."/scripts/sipli_clips.lua")
dofile(path.."/scripts/fortress_clips.lua")
dofile(path.."/scripts/resupply_clips.lua")
dofile(path.."/scripts/sipli_radio.lua")
dofile(path.."/scripts/fortress_radio.lua")
dofile(path.."/scripts/vitoze_radio.lua")
dofile(path.."/scripts/radio.lua")
dofile(path.."/scripts/resupply.lua")
dofile(path.."/scripts/resupply_view.lua")
dofile(path.."/scripts/console.lua")
local ending=AC6Debrief
local console,preview
local menu,crash,sortie=AC6Menu,AC6Crash,AC6Sortie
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
local BASE_RATE=60
local credit=0
local lookTime,overruns,headroom,limitOrbit=0,0,0,false
local previousTime,painted=nil,0
-- A callback can skip painting. Sample the intervals between actual paints
-- separately from time spent submitting scenery to Forts.
local lastPaint,paintPeak,worldPeak,late=nil,0,0,0
local radarPeak,radarMode,radarNew=0,0,0
local airPeak,airBinds=0,0
local projectAtPeak,submitAtPeak,bindsAtPeak,lastReport=0,0,0,0
local cost
-- Spend spare time on fresh inland flight frames, without changing the
-- 120 Hz integrator. Measure engine overhead separately from each paint.
local rate=BASE_RATE
local budget={}
local function resetBudget()
    budget.age,budget.n,budget.draws,budget.busy,budget.sim=0,0,0,0,0
end
local function pace(dt,sim)
    local b=budget
    b.age,b.n,b.sim=b.age+dt,b.n+1,b.sim+sim
end
local function chargePaint(duration)
    local b=budget
    b.draws,b.busy=b.draws+1,b.busy+duration
    if b.age<.5 then return end
    local overhead=math.max(0,(b.age-b.sim-b.busy)/b.n)
    if scene==AC6Bartolomeo then
        -- A callback that only polls the controls costs less than one
        -- that paints the fortress. Budget *one* engine pass per paint,
        -- not 180, and keep a little headroom when moving up a tier.
        local fit=(b.age-b.sim)/b.age/(overhead+math.max(.0001,b.busy/b.draws))
        if fit>=192 or rate==180 and fit>=170 then rate=180
        elseif fit>=130 or rate>=120 and fit>=114 then rate=120
        elseif fit>=98 or rate>=90 and fit>=86 then rate=90
        elseif fit>=79 or rate>=72 and fit>=69 then rate=72
        else rate=BASE_RATE end
        resetBudget()
        return
    end
    local available=1-b.sim/b.age-overhead*180
    local capacity=available*b.draws/math.max(.001,b.busy)
    -- Require spare time to move up. Fall back promptly during sustained
    -- rolling, dense combat or an engine with a low display rate.
    local hz=b.n/b.age
    if hz<155 or capacity<112 then rate=BASE_RATE
    elseif capacity>=192 or rate==180 and capacity>=170 then rate=180
    elseif capacity>=132 or rate>=120 then rate=120
    else rate=BASE_RATE end
    resetBudget()
end
local uiPage,uiElapsed=nil,0
local samplePage,sampleAge,callbacks,redraws,peak,reported=nil,0,0,0,0,0
local bayRuns,bayTime,bayBinds,bayFirst=0,0,0,0
-- An engine display callback can reuse the last scene. Keep the callback
-- and repaint rates separate, with only two short reports per phase.
local function measure(phase,delta)
    if phase~=samplePage then
        samplePage,sampleAge,callbacks,redraws,peak,reported=phase,0,0,0,0,0
        bayRuns,bayTime,bayBinds,bayFirst=0,0,0,0
        return
    end
    if not phase or reported>=2 then return end
    callbacks=callbacks+1
    sampleAge=sampleAge+delta
    peak=math.max(peak,delta)
    if sampleAge>=(reported==0 and 2 or 6) then
        local extra=phase=="brief" and string.format(" %s %.2fs",AC6Briefing.clip or "",AC6Briefing.position or 0) or ""
        if menu.inHangar() or phase=="departure" then
            local n=math.max(1,bayRuns)
            extra=string.format(" bay3d=%d entry=%.1fms moving=%.2fms binds=%.1f",
                bayRuns,1000*bayFirst,1000*bayTime/n,bayBinds/n)
            if phase=="departure" and reported==0 then
                extra=extra.." prepared="..(draw.bayPrepared or 0)
            end
            bayRuns,bayTime,bayBinds,bayFirst=0,0,0,0
        end
        Log(string.format("[AC6] %s callbacks=%.1f/s draw=%.1f/s peak=%.1fms%s",
            phase,callbacks/sampleAge,redraws/sampleAge,peak*1000,extra))
        sampleAge,callbacks,redraws,peak,reported=0,0,0,0,reported+1
    end
end
-- A manual orbit may begin after the two ordinary startup samples. Report
-- the first sustained input separately, without including idle time.
local orbit={n=0,time=0,binds=0}
local function drawMenu(dt,held,paused,suspended)
    local inBay=menu.inHangar()
    local watch=not suspended and reported<2 and (inBay or menu.page=="departure")
    local turning=inBay and not suspended and not orbit.done and held and
        (held.bay6 or held.bay4 or held.bay2 or held.bay8)
    local started=(watch or turning) and GetRealTime()
    menu.draw(dt,held,paused)
    if not inBay then orbit.n,orbit.time,orbit.binds,orbit.done=0,0,0,nil end
    if started and draw.bayUpdated then
        local cost=GetRealTime()-started
        if turning then
            orbit.n,orbit.time,orbit.binds=orbit.n+1,orbit.time+cost,orbit.binds+draw.binds
            if orbit.n>=48 then
                orbit.done=true
                Log(string.format("[AC6] orbit draw=%d moving=%.2fms binds=%.1f slots=%d",
                    orbit.n,1000*orbit.time/orbit.n,orbit.binds/orbit.n,draw.capacity()))
            end
        end
        if not watch then return end
        if reported==0 and redraws==1 then bayFirst=cost
        else bayRuns,bayTime,bayBinds=bayRuns+1,bayTime+cost,bayBinds+draw.binds end
    end
end
local interpolation
-- OnKey owns raw flight input. Suppress Forts' named actions as well,
-- including alternate bindings that bypass the original hotkeys.
-- Native debug replay can freeze OnUpdate while the world inspector still
-- renders. Block its binding without consuming the flight modifiers.
local fortActions={"ToggleDebugMode","Delete","DeleteNode","DeleteDevice","CycleView","RepairArea",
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
-- Forts stops updating movie controls under LockControls(true). Leave the
-- named actions disabled and keep consuming raw input in OnKey. Block the
-- original camera separately while native video needs the UI update loop.
function AC6Video.input(playing)
    if captured and LockControls then LockControls(not playing) end
    if EnableCameraControls then pcall(EnableCameraControls,not playing) end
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

local function terrainFor(mission)
    if mission==4 then return AC6Bartolomeo end
    if mission==3 then return AC6Sipli end
    return mission==2 and AC6Vitoze or AC6Bay
end
local function selectScene(mission)
    lastPaint,paintPeak,worldPeak,late=nil,0,0,0
    radarPeak,radarMode,radarNew=0,0,0
    airPeak,airBinds=0,0
    projectAtPeak,submitAtPeak,bindsAtPeak,lastReport=0,0,0,0
    cost,rate=nil,BASE_RATE
    resetBudget()
    scene=terrainFor(mission)
    camera.scene=scene
end
local function resetPilot()
    samplePage,uiPage,uiElapsed=nil,nil,0
    mode=coop.active and 1 or menu.view
    p={mission=not coop.active and menu.mission or 1,practice=not coop.active and menu.level==6}
    selectScene(p.mission)
    if scene.starts then p.startPoint=menu.startPoint end
    camera.reset()
    local reset=scene.reset or flight.reset
    reset(p)
    weapons.reset(p)
    p.remainingTicks,p.score=(scene.minutes or 30)*60*120,0
    keys={}
    elapsed,sample,frames,slow,good,low=0,0,0,0,0,false
    credit=1/BASE_RATE
    lookTime,overruns,headroom,limitOrbit=0,0,0,false
    previousTime,painted=nil,0
end
local function enter()
    resetPilot()
    open=true
    draw.create()
    capture(true)
    ShowHUD(false,true)
    -- The opaque flight background already covers the original world.
    -- Leave the world render loop running so HUD anchors are laid out.
    if SetCursorColour then SetCursorColour(1,1,1,0) end
end

local held={}
local function action(command)
    if not command then return end
    keys={}
    previousTime,lastPaint=nil,nil
    local finishedMission=ending.mission -- ending.reset clears the report before navigation
    local failed=crash.active or ending.phase=="timeout"
    if failed and command=="deploy" and (sortie.mission==3 or sortie.mission==4) and sortie.save then
        command="checkpoint"
    end
    if command~="resume" then ending.reset() AC6Radio.reset() AC6Music.weaponState(nil) end
    crash.stop()
    if command=="sipliResults" then
        sortie.clear()
        menu.missionMenu(finishedMission or 3,false,true)
        return
    end
    if command=="nextMission" then
        sortie.clear()
        menu.missionMenu(menu.profile.mission,true)
        return
    end
    if command=="complete" then
        if coop.active then coop.send(keys,"exit") end
        sortie.clear()
        menu.home(false)
        return
    end
    if command=="home" or command=="exit" then
        if coop.active then
            coop.send(keys,"exit")
            menu.home(false)
        else
            if not failed then menu.record(p,false) end
            sortie.leave(p,mode,failed)
            menu.missionMenu(p.mission,false)
        end
        return
    end
    menu.close()
    if coop.active then
        if command~="resume" then camera.reset() end
        coop.send(keys,command)
        if command=="join" then AC6Music.startMatch() end
        return
    end
    if command=="resume" then return end
    if command=="checkpoint" or command=="continue" then
        local saved,view=sortie.restore(command=="continue")
        if saved then
            p,mode=saved,view
            selectScene(p.mission)
            camera.reset()
            elapsed,lookTime,credit=0,0,1/BASE_RATE
            AC6Music.startMatch(p.mission,p.service~=nil,p.weapons.sipli and p.weapons.sipli.sweepTick)
            return
        end
    end
    resetPilot()
    menu.configure(p)
    if console then console.start(p) preview=nil end
    sortie.start()
    AC6Music.startMatch(p.mission)
end

local function debugSortie(mission)
    if menu.page and not menu.paused or p.weapons.objectives==0 then
        if menu.level==6 then menu.level=2 end
        -- Preserve the chosen result flow when jumping from a mission screen.
        local selected=menu.preparing or menu.page=="brief" or menu.page=="intro" or menu.page=="map"
        menu.free,menu.mission=selected and menu.free or false,mission
        action("start")
    elseif mission==1 and sortie.save then
        action("checkpoint")
    elseif menu.paused then
        action("resume")
    end
    keys,elapsed,lookTime={},0,0
    camera.reset()
    return p,mode
end

local function updateConsole()
    local staging=menu.page and not menu.paused
    if staging then
        local mission=menu.page=="map" and menu.row or menu.mission
        local plane=menu.plane or 1
        local slot=menu.slot or 1
        if not preview or preview.mission~=mission or preview.weapons.level~=menu.level
            or preview.menuPlane~=plane or preview.menuSlot~=slot then
            preview={mission=mission}
            local terrain=terrainFor(mission)
            terrain.reset(preview)
            weapons.reset(preview)
            weapons.configureDifficulty(preview,menu.level)
            preview.menuPlane,preview.menuSlot=plane,slot
            weapons.equip(preview.weapons,slot,plane)
            console.preview(preview)
        end
    end
    draw.resize()
    console.update(staging and preview or p,staging,debugSortie)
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
    -- A long frame must not toggle PauseMovie/PauseStream. The native movie
    -- clock can keep running while a texture loads or the window loses focus.
    local paused=(IsConsoleActive and IsConsoleActive()) or (IsPaused and IsPaused()) or false
    if console and console.open then
        if paused then console.release() return end
        local ok,reason=pcall(updateConsole)
        if not ok then
            -- A broken overlay must never disable the flight update loop.
            pcall(console.close)
            console.release()
            keys,held,elapsed,lookTime,previousTime={},{},0,0,nil
            Log("[AC6] Sandbox console dismissed: "..tostring(reason))
        end
        return
    end
    local suspended=delta<0 or delta>.3 or paused
    if suspended then
        keys={}
        delta=0
        sample,frames,slow=0,0,0
        lookTime,credit=0,0
    end
    local dt=math.max(0,math.min(.1,delta))
    local overlay=menu.page=="pause"
    AC6Music.pauseFlight(paused or menu.paused==true)
    if ending.battle and not ending.phase then
        local mute=paused or menu.paused==true
        if mute~=ending.paused then
            ending.paused=mute
            AC6Music.pauseBrief(mute)
        end
    end
    local page=menu.page
    local ui=page=="brief" or page=="departure" or menu.inHangar()
    if not suspended and (menu.mission==2 or menu.mission==3 or menu.mission==4) and (ui or page=="intro" or page=="prep") then
        local point=page=="departure" and AC6Departure.ready and menu.row or menu.startPoint
        draw.prepareVitoze(true,menu.mission==4,point,menu.view)
    end
    local phase=ui and page or (not page and not crash.active and "flight" or nil)
    if menu.standby then phase="standby" end
    measure(not suspended and phase or nil,delta)
    -- The native player and the retained controls continue independently.
    -- Skip duplicate high-rate UI polls, but never delay a page change,
    -- a pause transition or input handling. Accumulate elapsed time exactly.
    if ui then
        uiElapsed=uiElapsed+dt
        if not suspended and uiPage==page and menu.time>0 and uiElapsed+1e-7<1/120 then return end
        dt,uiElapsed=uiElapsed,0
        uiPage=not suspended and page or nil
        redraws=redraws+1
    else
        uiPage,uiElapsed=nil,0
    end
    local room=coop.active and data.ac6Flight or nil
    local world=room and room.world or p.weapons
    if not menu.page and (ending.phase or AC6Finale.frozen(world)) then
        if suspended then held={} end
        if room and not ending.phase then
            coop.send({})
            p=coop.view(0,interpolation) or p
            if not p.client then return end
            crash.stop()
        end
        local status=ending.update(p,dt,paused,room)
        if status then
            keys,elapsed,lookTime={},0,0
            if status=="complete" then action(status) end
            return
        end
    end
    if menu.page or crash.active then
        if suspended then held={} end
        draw.resize()
        if menu.page and menu.paused and coop.active then coop.send(keys,"pause") end
        if menu.page and not overlay then drawMenu(dt,held,paused,suspended) return end
        if coop.active and not overlay then
            coop.send(keys)
            local v=coop.view(dt,interpolation)
            if v and (not v.rejoin or v.weapons.tick>=v.rejoin) then
                crash.stop()
                AC6Music.startMatch()
            end
        end
        if crash.active then crash.draw(dt) return end
    end
    if p.service and not coop.active then
        if suspended then held={} end
        if AC6Resupply.update(p,keys,dt,mode,overlay) then
            keys,held,elapsed,lookTime,credit={},{},0,0,1/BASE_RATE
            lastPaint,previousTime=nil,nil
        end
        return
    end
    local inland=scene==AC6Vitoze or scene==AC6Sipli or scene==AC6Bartolomeo
    if scene.returnZ and not overlay and not suspended and not coop.active then
        AC6Resupply.prepare(p)
    end
    if inland and not overlay and not suspended then
        if not cost then cost={age=0,n=0,slow=0,frames=0,land=0,air=0,hud=0,rad=0,sim=0,binds=0,submit=0,build=0} end
        cost.age,cost.n=cost.age+delta,cost.n+1
    end
    sample=sample+dt
    if overlay then elapsed=0
    elseif coop.active then coop.send(keys)
    else elapsed=elapsed+dt end
    while not coop.active and elapsed>=tick do
        local log=AC6Gallery.log
        if not (p.weapons.finale and p.weapons.finale.endTick) then log.ticks=log.ticks+1 end
        -- The collision solver resets the pilot before returning true.
        local x,y,z,fx,fz=p.x,p.y,p.z,p.fx,p.fz
        if inland then camera.beforeStep(p) end
        local crashed=scene.step(p,keys,tick)
        if not crashed then weapons.step(p,keys,scene) end
        if not crashed and p.damage<100 and not AC6Radio.waitForTail(p.weapons) then
            AC6Finale.step(p.weapons,p)
        end
        if crashed and p.weapons.finale and p.weapons.finale.phase=="egress" and (p.weapons.finale.vitoze or p.weapons.finale.sipli) then
            -- A ground impact during the return call ends the fly-out,
            -- without converting the completed intercept into a failure.
            p.weapons.finale.phase="clear"
            keys,elapsed={},0
            return
        end
        if crashed or p.damage>=100 then
            ending.reset()
            menu.record(p,true)
            crash.start(crash.event(x,y,z,fx,fz,not crashed,p.weapons.plane),false)
            keys,elapsed={},0
            crash.draw(0)
            return
        end
        p.remainingTicks=AC6Finale.clock(p.weapons,math.max(0,p.remainingTicks-1))
        if p.weapons.solo and p.remainingTicks==0 and not (p.weapons.sipli
            and p.weapons.sipli.complete and not p.weapons.sipli.sweepTick) then
            if not p.weapons.raid and not p.weapons.sipli then action("complete") return end
            if not p.weapons.finale then p.weapons.finale={phase="timeout",time=0,zones={}} end
        end
        sortie.advance(p,mode)
        if scene.returnZ and AC6Resupply.stepLine(p,z,mode) then
            keys,held,elapsed,lookTime,credit={},{},0,0,0
            return
        end
        if AC6Finale.frozen(p.weapons) then keys,elapsed={},0 return end
        elapsed=elapsed-tick
    end
    local adaptive=inland and not suspended and not overlay and not coop.active
    if adaptive then
        local sim=GetRealTime()-now
        cost.sim=cost.sim+sim
        pace(delta,sim)
    elseif inland then
        resetBudget()
        rate=BASE_RATE
    end
    credit=credit+dt
    lookTime=lookTime+dt
    local interval=limitOrbit and not scene.nearBridge and 1/30 or 1/rate
    if not overlay and credit+1e-7<interval then
        if not suspended and inland and not p.practice then draw.prepareVitoze(false,scene==AC6Bartolomeo) end
        return
    end
    credit=math.max(0,math.min(interval,credit-interval))
    if coop.active then
        local pilot=coop.view(lookTime,interpolation)
        if not pilot then return end
        p=pilot
        if p.rejoin and p.weapons.tick<p.rejoin then
            ending.reset()
            crash.start(p.impact,true)
            keys={}
            crash.draw(0)
            return
        end
    end
    if painted==1 or painted==4 then draw.resize() end
    draw.begin(false,scene==AC6Bartolomeo)
    local hudTime=(paused or overlay) and 0 or lookTime
    if not overlay then camera.look(keys,lookTime,mode) end
    lookTime=0
    local view=mode
    local pilot=p
    local p=adaptive and rate>BASE_RATE and camera.presentation(pilot,elapsed/tick) or pilot
    local cam=camera.view(p,view)
    if coop.active then coop.camera(cam) end
    local startWorld=inland and GetRealTime()
    scene.draw(cam,low or limitOrbit,p)
    if startWorld then
        local spent=GetRealTime()-startWorld
        if cost then
            cost.land=cost.land+spent
            cost.build,cost.submit=cost.build+draw.groundTime,cost.submit+draw.submitTime
        end
        if spent>worldPeak then
            worldPeak=spent
            projectAtPeak,submitAtPeak,bindsAtPeak=draw.groundTime,draw.submitTime,draw.binds
        end
        if lastPaint and not suspended and not overlay then
            local gap=now-lastPaint
            if gap>.025 then
                late=late+1
                if cost then cost.slow=cost.slow+1 end
            end
            paintPeak=math.max(0,gap,paintPeak)
        end
        lastPaint=not suspended and not overlay and now or nil
    end
    local priorBinds=draw.binds
    local airStart=startWorld and GetRealTime()
    weapons.world(p,cam)
    if airStart then
        local spent=GetRealTime()-airStart
        if cost then cost.air=cost.air+spent end
        if spent>airPeak then airPeak,airBinds=spent,draw.binds-priorBinds end
    end
    local startHud=startWorld and GetRealTime()
    local base=draw.worldCount()
    local mapCost=scene==AC6Bay and (GetRealTime()-now) or 0
    if view==1 then
        draw.jet(p,cam)
    else
        draw.airspace() -- keep cockpit and fixed gauges in stable slots too
    end
    camera.hud(p,cam,view,view==2 and draw.cockpit)
    if pilot~=p and pilot.fx*pilot.fx+pilot.fz*pilot.fz>.00001 then
        pilot.heading=(math.atan2(pilot.fx,pilot.fz)*180/math.pi)%360
    end
    weapons.hud(p,cam)
    local priorCapacity=startWorld and draw.capacity()
    local startRadar=startWorld and GetRealTime()
    AC6Radar.hud(p,cam.alert,cam.scopeLevel,hudTime)
    if startRadar then
        local spent=GetRealTime()-startRadar
        if cost then cost.rad,cost.hud=cost.rad+spent,cost.hud+startRadar-startHud end
        if spent>radarPeak then
            radarPeak,radarMode,radarNew=spent,p.weapons.radar,draw.capacity()-priorCapacity
        end
    end
    if not overlay then
        ending.hud(p)
        if not paused then
            AC6Music.weaponState(p.weapons,cam.missileLevel,p.incoming)
            -- Interpolated poses are temporary. Changing the paint rate
            -- must never look like changing aircraft to the radio.
            AC6Radio.hud(pilot,cam)
            if scene.returnZ then AC6Resupply.cue(pilot) end
        end
    end
    if coop.active then p.col,p.row=p.weapons.col,p.weapons.row end
    if overlay then menu.overlay(p,dt) end
    local total=draw.finish()
    if adaptive then chargePaint(GetRealTime()-startWorld) end
    if cost and not suspended and not overlay then
        local t=cost
        t.frames,t.binds=t.frames+1,t.binds+draw.binds
        if t.age>=5 then
            local ms=1000/t.frames
            Log(string.format("[AC6] M0%d %s draw=%.1f/s callbacks=%.1f/s avg ms sim=%.2f world=%.2f build=%.2f submit=%.2f air=%.2f hud=%.2f radar=%.2f binds=%.1f over25ms=%d",
                p.mission,p.mission==4 and "prepared" or "reuse",t.frames/t.age,t.n/t.age,t.sim*ms,t.land*ms,t.build*ms,t.submit*ms,t.air*ms,t.hud*ms,t.rad*ms,t.binds/t.frames,t.slow))
            cost=nil
        end
    end
    -- Only restrict a sustained expensive orbit. Keep the simulation at 120 Hz.
    -- Some Forts builds advance the clock once per callback, so also check delta.
    if camera.external or cam.head then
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
    redraws=redraws+1
    local hitch=startWorld and (worldPeak>.05 or radarPeak>.025 or airPeak>.025) and now-lastReport>5
    if painted==5 or painted==60 or painted==300 or painted==600 or painted==1800 or painted==3600
        or (startWorld and (painted%600==0 or (hitch and painted>60))) then
        local profile=""
        if startWorld then
            profile=string.format(" worldPeak=%.2fms groundBuild=%.2fms groundSubmit=%.2fms binds=%d radar=%d radarPeak=%.2fms radarNew=%d paintGap=%.2fms over25ms=%d airPeak=%.2fms airBinds=%d",
                worldPeak*1000,projectAtPeak*1000,submitAtPeak*1000,bindsAtPeak,radarMode,radarPeak*1000,radarNew,paintPeak*1000,late,airPeak*1000,airBinds)
            radarPeak,radarMode,radarNew=0,0,0
            airPeak,airBinds=0,0
            paintPeak,worldPeak,late,lastReport=0,0,0,now
            projectAtPeak,submitAtPeak,bindsAtPeak=0,0,0
        end
        Log(string.format("[AC6] flat draw=%d size=%dx%d dt=%.5f z=%.2f mode=%d slots=%d clouds=%d fog=%.2f%s",painted,draw.w,draw.h,dt,p.z,mode,total,AC6Clouds.visible,AC6Clouds.density,profile))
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
        if console and console.open then pcall(console.close) end
        pcall(ending.reset)
        capture(false)
        pcall(menu.close)
        pcall(leave)
        Log("[AC6] "..tostring(reason))
    end
    SetControlFrame(old)
end

local function stop()
    if console and console.open then console.close() end
    console,preview,AC6Console=nil,nil,nil
    AC6Radio.reset()
    ending.reset()
    capture(false)
    enabled,closeMenu=false,false
    held={}
    menu.close()
    sortie.clear()
    crash.stop()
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
    AC6Settings.refresh()
    coop.start(gameStart)
    menu.loadProfile(gameStart)
    -- Forts only permits dofile at script initialization. Load also runs
    -- on restart, when we need a fresh editor but must not reload the file.
    console=AC6CreateConsole()
    AC6Console=console
    enabled=not (coop.active and GetLocalTeamId and GetLocalTeamId()==(TEAM_OBS or -3))
    AC6DisableOpponent()
    -- Some maps load the bot after this callback.
    if ScheduleCall then ScheduleCall(1,AC6DisableOpponent) end
    if not enabled then return end
    AC6Music.stock()
    capture(true)
    if coop.active then AC6Music.startMatch() else menu.home(false) end
    Log("[AC6] Flight loaded. X cycles targets, V switches view."..
        (console and " Sandbox console ready: Ctrl+Shift+Alt+Ins." or ""))
end
function Update(frame) coop.update(frame) end
function OnUpdate(delta,factor)
    interpolation=factor
    if enabled then
        screen(update,delta)
    elseif open then screen(leave) end
end
local aliases={["return"]="enter",numpadenter="enter",uparrow="up",downarrow="down",leftarrow="left",rightarrow="right",
    arrowleft="left",arrowright="right",arrowup="up",arrowdown="down",
    dpadup="up",dpaddown="down",dpadleft="left",dpadright="right",
    leftmouse="mouseleft",leftmousebutton="mouseleft",mousebuttonleft="mouseleft",
    rightmouse="mouseright",rightmousebutton="mouseright",mousebuttonright="mouseright",
    mouse1="mouseleft",mouse2="mouseright",spacebar="space",numpad1="1",numpad2="2",numpad3="3",
    leftctrl="lctrl",rightctrl="rctrl"}
local pad={up=true,down=true,left=true,right=true}
-- Keep the physical keypad separate from the number row. In particular,
-- Num 2 still selects start point 2 on the multi-start deployment maps.
local bayKeys={}
for _,n in ipairs({"8","4","2","6"}) do
    for _,prefix in ipairs({"numpad","num","keypad","kp","diknumpad"}) do
        bayKeys[prefix..n]="bay"..n
    end
end
local controls={w=true,a=true,s=true,d=true,q=true,e=true,up=true,down=true,left=true,right=true,
    tab=true,["1"]=true,["2"]=true,mouseleft=true,mouseright=true,space=true,
    c=true,i=true,j=true,k=true,l=true,x=true,r=true,
    shift=true,leftshift=true,rightshift=true,lshift=true,rshift=true,ctrl=true,
    control=true,leftcontrol=true,rightcontrol=true,lctrl=true,rctrl=true,v=true}

function OnKey(key,down)
    if not enabled or (IsConsoleActive and IsConsoleActive()) or (IsPaused and IsPaused()) then
        if console then console.release() end
        held={}
        keys={}
        return false
    end
    if type(key)~="string" then return true end
    if console and open and not crash.active and not ending.phase and (not p.service or menu.page and not menu.paused) then
        local wasOpen=console.open
        if console.key(key,down) then
            if wasOpen~=console.open then
                keys,held,elapsed,lookTime,previousTime={},{},0,0,nil
                camera.reset()
            end
            return true
        end
    end
    local name=key:lower():gsub("[%s_%-]","")
    local view=bayKeys[name]
    if view and (menu.inHangar() or held[view]) then name=view
    else name=key==" " and "space" or aliases[name] or name end
    if name=="escape" or name=="esc" or name=="pause" or name=="`" then
        keys={}
        return false
    end
    if not open then return true end
    if menu.page or crash.active then
        if name=="left" then name="a" elseif name=="right" then name="d" end
    end
    local code=name=="left" and "a" or name=="right" and "d" or name
    if not down then held[code]=nil end
    if name=="mouseright" then closeMenu=true end
    if ending.phase then
        if down and not held[code] then
            held[code]=true
            action(ending.key(name))
        end
        return true
    end
    if menu.page or crash.active then
        if key:lower()=="a" and menu.page~="map" and not (menu.page=="departure" and terrainFor(menu.mission).starts)
            and menu.page~="player" and menu.page~="audio" and menu.page~="controller" and not menu.inHangar() then name="enter" end
        if down and not held[code] then
            held[code]=true
            if menu.page=="pause" and not p.service and p.weapons.sipli and not p.weapons.sipli.sweepTick and (code=="a" or code=="d") then
                AC6Orders.input(p,keys,code=="a" and "left" or "right",true)
                AC6Music.menu("select")
            elseif crash.active then
                local before=crash.choice
                local command=crash.key(name)
                action(command)
                if command then AC6Music.menu("confirm")
                elseif before~=crash.choice then AC6Music.menu("select") end
            else
                local command,sound=menu.key(name)
                action(command)
                AC6Music.menu(sound)
            end
        end
        return true
    end
    if held[code] then return true end
    if p.service and down and AC6Resupply.key(p,name) then
        held[code]=true
        keys={}
        return true
    end
    if name=="space" and down and not keys.space and p.weapons and p.weapons.finale then
        local f=p.weapons.finale
        if (f.vitoze or f.sipli) and f.phase=="egress" then
            held[code]=true
            f.exitLeft=math.min(f.exitLeft,120)
            AC6Radio.reset()
            return true
        end
    end
    if (name=="enter" or name=="backspace") and down then
        if coop.active and not p.client then return true end
        held[name]=true
        keys={}
        menu.view=mode
        menu.pause()
        if coop.active then coop.send(keys,"pause") end
        return true
    end
    if not pad[name] then name=AC6Settings.flightKey(name) end
    if not controls[name] then return true end
    local pressed=down and not keys[name]
    if mode==2 and name=="c" then return true end
    if pressed and name=="v" then
        mode=mode%3+1
        if mode==2 then
            -- Discard a held free-look key and recenter even between draws.
            keys.c=nil
            camera.centerLook()
        end
    end
    if p.service then
        keys[name]=down or nil
        return true
    end
    if pad[name] and not coop.active and (pressed or not down) then
        if not p.weapons.solo or p.weapons.sipli or (p.weapons.raid and (name=="up" or name=="down")) then
            AC6Orders.input(p,keys,name,down)
        end
    end
    if pressed and not coop.active then weapons.press(p,keys,name) end
    keys[name]=down or nil
    if coop.active then coop.send(keys,pressed and name or nil) end
    return true
end
function OnRestart() Load(true) end
function OnStreamComplete(id,fromReplay) AC6Music.complete(id,fromReplay) end
function OnGameResult() stop() end
function OnSeek() stop() end
function Cleanup() stop() AC6Music.stock(true) end
function OnExit() stop() AC6Music.stock(true) end
