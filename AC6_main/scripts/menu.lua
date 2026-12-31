-- Front end is a local presentation layer. Multiplayer joins the live
-- formation directly and never waits for another client's menu choices.
local M={mission=1,view=1,weapon=1,level=2,stats={0,0,0,0,0}}
local D,A,S=AC6Draw,AC6Music,AC6Settings
local briefing,departure=AC6Briefing,AC6Departure
local store=AC6Hangar
local galleryPages={[3]="results",[4]="battle",[7]="player"}
local floor,min,max=math.floor,math.min,math.max
local main={"campaign","online","options","stats"}
local sizes={main=#main,campaign=6,difficulty=6,prep=7,gallery=7,options=5,controller=3,subtitles=5,language=4,display=2,audio=5}
local hangarPages={store=true,hangar=true,loadout=true,wingplane=true,wingloadout=true}
function M.inHangar() return hangarPages[M.page] end
local function selectWing()
    return M.free or M.mission>=2
end
local track={"01A","01B","02","03","04A","04B","05","06","07","08","09A","09B",
    "10","11","12A","12B","13A","13B","14A","14B","15A","15B","CAMPAIGN_MENU1","CAMPAIGN_MENU2",
    "ONLINE_MENU","BRIEFING1","BRIEFING2","BRIEFING3","BRIEFING4","SORTIE1","SORTIE2",
    "SORTIE3","SORTIE4","SORTIE5","RESULT","HANGAR","ONLINE","PRACTICE"}
local markers={{1195,372,0},{377,522,0},{445,418,3},{513,371,3},{662,477,3},
    {772,429,6},{888,329,4},{985,421,3},{1030,642,0},{1112,280,3},
    {1143,332,4},{1188,332,0},{1195,372,6},{1195,372,0},{1277,115,0}}
local white=Colour(255,255,255,255)
local menuText=Colour(203,206,213,255)
local pale=Colour(163,187,230,205)
local dim=Colour(134,149,184,140)
local off=Colour(76,96,140,90)
local grid=Colour(170,194,241,70)
local ink=Colour(11,20,47,255)
local assets={}
local function texture(key)
    if not assets[key] then
        assets[key]=D.texture("menu/"..key,nil,key:sub(-4)==".jpg" and "" or ".png")
    end
    return assets[key]
end
local scale,ox,oy
local function box(file,x,y,w,h,color)
    return D.sprite(file and texture(file) or 1,ox+x*scale,oy+y*scale,w*scale,h*scale,-70,color or white)
end
local function ui(name,x,y,w,h,c) box("ui/"..S.locale.."/"..name,x,y,w,h,c) end
local function val(n,x,y) ui("val"..n,x,y,500,54) end
local lists={language=true,subtitles=true}
local fields={controller={"pitch","camera","axes"},display={"display","instruments"},
    audio={"musicMode","musicVolume","fxMode","fxVolume","fortsMusic"}}
local choices={display="building",instruments="instruments",fortsMusic="fortsMusic"}
local branches={"controller","subtitles","language","display","audio"}
local repeatKey,repeatRow,repeatAt
local function volumeRow()
    return M.page=="audio" and M.row%2==0
end
local function adjust(dir)
    local field=fields[M.page][M.row]
    if volumeRow() then
        if S[fields.audio[M.row-1]]==2 then return end
        local n=min(100,max(0,S[field]+dir))
        if n==S[field] then return end
        S[field]=n
    else S[field]=3-S[field] end
    if M.page=="audio" then A.apply(field) end
end
local function number(n,x,y)
    local s=string.format("%06d",n)
    for i=1,#s do box("num"..s:sub(i,i),x+36*i,y,36,60) end
end
-- Forts serialises data for this game. Persist only small records here,
-- not aircraft, render controls or cyclic combat state. The in-session
-- suspension in AC6Sortie can additionally restore the exact flight.
local sipliRecords={[3]={},[4]={}}
local function bindProfile(profile)
    M.profile=profile
    M.stats=profile.stats or {0,0,0,0,0}
    sipliRecords=profile.records or {[3]={},[4]={}}
    profile.stats,profile.records=M.stats,sipliRecords
    store.load(profile)
end
function M.loadProfile(fresh)
    AC6Sortie.reset()
    M.free,M.mission,M.startPoint,M.level=false,1,1,2
    M.activeLevel,M.activeWeapon=nil,nil
    M.plane,M.slot,M.wingPlane,M.wingSlot,M.weapon=1,1,1,1,1
    if AC6Coop.active then bindProfile({}) return end
    data=data or {}
    AC6Gallery.load(fresh)
    data.ac6Profile=not fresh and data.ac6Profile or {}
    bindProfile(data.ac6Profile)
end
function M.advanceCampaign(id)
    if AC6Coop.active or M.free then return end
    local profile=M.profile
    profile.mission,profile.level=id+1,M.activeLevel or M.level
end
local function startCampaign(inherit,level)
    if inherit then
        AC6Sortie.reset()
        M.activeLevel,M.activeWeapon=nil,nil
    else
        M.loadProfile(true)
    end
    M.profile.mission,M.profile.level=1,level
    M.mission,M.level,M.startPoint,M.weapon,M.free=1,level,1,1,false
    M.plane,M.slot,M.wingPlane,M.wingSlot=1,1,1,1
end

-- Stable asset IDs: 1 story resume, 2 reset, 3 free, 4 tutorial, 5 gallery,
-- 6 inherit, 7 suspended free mission (only before starting a campaign).
local firstMenu,activeMenu,clearedMenu,freeMenu={2,3,4,5},{1,2,6,3,4,5},{2,6,3,4,5},{7,2,3,4,5}
local function campaignRows()
    local nextMission=M.profile and M.profile.mission
    if nextMission then return nextMission>4 and clearedMenu or activeMenu end
    return AC6Sortie.saved and freeMenu or firstMenu
end
local function campaignRow(id)
    for row,key in ipairs(campaignRows()) do if key==id then return row end end
    return 1
end
local function count(page)
    if page=="battle" then return AC6Gallery.count() end
    if page=="campaign" then return #campaignRows() end
    if page=="pause" then return 5 end
    return sizes[page] or (page=="player" and 40) or (page=="map" and 15) or 1
end
local history={}
local function canRetry()
    if AC6Coop.active then return AC6Coop.canRestore() end
    return AC6Sortie.save
end
local function index(k,row)
    return k=="campaign" and campaignRows()[row] or row
end
-- Use the same item ID for the mouse, keyboard, activation and tint.
local function disabled(k,row)
    local id=index(k,row)
    return (k=="main" and id==1 and AC6Coop.active)
        or ((k=="campaign" or k=="prep") and id==4)
        or (k=="difficulty" and id==6 and not M.free)
        or (k=="gallery" and not galleryPages[id])
end
local function move(k,row,delta)
    local n=count(k)
    for i=1,n do
        row=(row-1+delta)%n+1
        if not disabled(k,row) then return row end
    end
    return row
end
local continuing=false
-- A short non-blocking lead-in, using the gallery clock so pause freezes it.
local pending,startAt
local function stopPlayer()
    pending,startAt=nil,nil
    A.stop()
end
local function updatePlayer()
    if not pending or M.time<startAt then return end
    local id=pending
    pending,startAt=nil,nil
    local ok
    if id>=39 then ok=A.clip(id-37) else ok=A.play(track[id],false) end
    if not ok then M.status=id>=39 and 15 or 16 end
end
local function page(key,row)
    if hangarPages[key] and not hangarPages[M.page] then AC6HangarScene.reset() end
    M.standby=false
    if M.page=="wingplane" or M.page=="wingloadout" then A.wingPrompt(nil) end
    if M.page=="brief" then briefing.stop() end
    if M.page=="departure" then departure.stop() end
    if M.page=="player" then stopPlayer() end
    repeatKey=nil
    M.page,M.row,M.time=key,row or 1,0
    if disabled(key,M.row) then M.row=move(key,M.row,1) end
    M.status=nil
    if key=="prep" then M.preparing=true end
    if key=="campaign" or key=="difficulty" or key=="map" or key=="main" then
        M.preparing,continuing=false,false
    end
    if M.paused then return end
    if key=="player" then stopPlayer()
    elseif key=="intro" then A.stop()
    elseif key=="brief" then
        AC6Gallery.reach(M.mission)
        briefing.start(M.mission)
    elseif key=="departure" then departure.start()
    elseif key=="store" then store.enter() A.play("HANGAR")
    elseif hangarPages[key] then
        if key=="hangar" then store.enter(M.row)
        elseif key=="loadout" then store.enter(M.plane,M.row)
        elseif key=="wingplane" then store.enter(M.row,nil,true)
        elseif key=="wingloadout" then store.enter(M.wingPlane,M.row,true) end
        M.row=store.slot or store.index
        A.play(track[30])
    elseif key=="prep" or key=="map" then A.play("CAMPAIGN_MENU1")
    elseif M.preparing and (key=="options" or fields[key] or lists[key] or key=="gallery"
        or key=="results" or key=="battle") then A.play("CAMPAIGN_MENU1")
    elseif key=="online" then A.play("ONLINE_MENU")
    else A.play("CAMPAIGN_MENU2") end
end
local function push(key,row)
    history[#history+1]={M.page,M.row}
    page(key,row)
end
local function back()
    -- Only the explicit Leave Mission row can leave the preparation panel.
    if M.page=="prep" then return end
    local h=table.remove(history)
    if h then page(h[1],h[2])
    elseif M.paused then return "resume" end
end
function M.pause()
    history={}
    M.paused=true
    page("pause")
end
function M.home(paused)
    A.stop()
    M.paused,M.preparing=paused,false
    history={}
    page("main",paused and 4 or 1)
end
function M.close()
    M.standby=false
    if M.page=="wingplane" or M.page=="wingloadout" then A.wingPrompt(nil) end
    if M.page=="brief" then briefing.stop() end
    if M.page=="departure" then departure.stop() end
    if M.page=="player" then stopPlayer() end
    M.page,M.paused,M.preparing,continuing=nil,false,false,false
    history={}
end
-- Enter from the flight or debrief without inheriting the pause stack.
-- This is a new deployment. A suspended sortie stays available via Continue.
function M.missionMenu(mission,brief,chartOnly)
    M.close()
    A.stop()
    M.mission,M.weapon,M.slot=mission,1,1
    if chartOnly then M.free=true end
    if brief and (mission==3 or mission==4) then M.startPoint=1 end
    if chartOnly or ((mission==2 or mission==3 or mission==4) and M.free and M.level==6) then
        -- Return to the map without replaying briefing or preparation.
        history={{"main",1},{"campaign",campaignRow(3)},{"difficulty",M.level}}
        page("map",mission)
    else
        page(brief and "brief" or "prep")
    end
end
function M.record(p,crashed)
    if not p or not p.weapons then return end
    local s=M.stats
    s[4]=p.score or 0
    s[5]=max(s[4],s[5])
    if crashed then s[2]=s[2]+1 end
end
function M.configureWing(s)
    local wing=s.wingman and s.friends[s.wingman]
    if not wing then return end
    local plane=store.planes[M.wingPlane or 1]
    local sp=plane.weapons[M.wingSlot or 1]
    -- Reapplying the same loadout on checkpoint restore preserves spent SP.
    -- The initial F-16 already has its catalogue name but no live rack.
    if not wing.plane or wing.aircraft~=plane.code or wing.specialWeapon~=sp.code or not wing.specialAmmo then
        wing.specialAmmo=sp.ammo
        wing.strikeRack,wing.guidedRack,wing.burst,wing.nextSolution=nil,nil,nil,nil
        if AC6Flight.types[M.wingPlane or 1] then
            local rack=AC6Weapons.stockRack(2,s.level,M.wingSlot,M.wingPlane)
            wing.specialAmmo=rack.ammo
            if rack.profile.bomb or sp.code=="RCL" then wing.strikeRack=rack
            elseif sp.code=="XAGM" or sp.code=="LASM" or sp.code=="XMA4" then
                if sp.code=="XMA4" then
                    -- Keep the existing allied AA damage and speed. Only
                    -- the selected SP's seekers, rails and timing change.
                    rack.profile.damage,rack.profile.speed=1,AC6Weapons.allyTop
                end
                wing.guidedRack=rack
            end
        end
    end
    wing.aircraft,wing.specialWeapon=plane.code,sp.code
    wing.plane=M.wingPlane or 1
    wing.model=({["F-16C"]="f16",["F/A-18F"]="f18",["Mirage2000-5"]="mir",["A-10A"]="a10",["Rafale M"]="rafale",["Su-33"]="su33"})[plane.code] or plane.code
    if wing.model=="a10" then wing.afterburner=false end
end
function M.configure(p)
    M.stats[1]=M.stats[1]+1
    AC6Gallery.launch(p,store.planes[M.plane or 1])
    M.activeLevel,M.activeWeapon=M.level,M.weapon
    local s=p.weapons
    s.mode=M.weapon
    AC6Weapons.configureDifficulty(p,M.level)
    AC6Weapons.equip(s,M.slot or 1,M.plane or 1)
    if M.level==6 and not s.solo then
        s.targets,s.remaining,s.objectives,s.awaitingRetreat={},0,0,true
        s.friends,s.enemyMissiles,s.airMissiles={},{},{}
        s.wingman,s.wing,s.interceptor=nil,"standby",nil
    end
    if M.level==6 and M.free and not s.wingman then AC6CombatAI.addWingman(p,s) end
    M.configureWing(s)
end
local function enterHangar()
    M.plane,M.slot,M.wingPlane,M.wingSlot=1,1,1,1
    if continuing then
        M.plane=AC6Sortie.plane or 1
        M.slot=AC6Sortie.slot or 1
        if selectWing() then
            M.wingPlane=AC6Sortie.wingPlane or 1
            M.wingSlot=AC6Sortie.wingSlot or 1
        end
    end
    push("hangar",M.plane)
end
local function finishBrief()
    local previous=history[#history]
    if previous and previous[1]=="prep" then back() else page("prep") end
end
local function choose()
    local k,r=M.page,index(M.page,M.row)
    if M.row<1 or M.row>count(k) or disabled(k,M.row) then return end
    if k=="pause" then
        if r==5 then push("options")
        elseif r~=2 or canRetry() then return ({"resume","checkpoint","restart","exit"})[r] end
    elseif k=="main" then
        if AC6Coop.active and r==2 then return "join" end
        push(main[r])
    elseif k=="campaign" then
        if r==1 or r==7 then
            continuing=AC6Sortie.prepare(r==7)
            if continuing and M.mission~=1 then return "continue" end
            push("brief")
        elseif r==5 then push("gallery")
        else
            M.free=r==3
            M.inherit=r==6
            push("difficulty",2)
        end
    elseif k=="difficulty" then
        if M.free then
            M.level,M.mission=r,1
            push("map")
        else
            -- Browsing the menu and cancelling difficulty are non-destructive.
            startCampaign(M.inherit,r)
            local h=history[#history]
            if h and h[1]=="campaign" then h[2]=campaignRow(M.inherit and 6 or 2) end
            push("intro")
        end
    elseif k=="map" then
        if r==1 then
            M.mission=1
            push("intro")
        elseif r==2 or r==3 or r==4 then
            M.mission,M.weapon,M.startPoint=r,1,1
            if M.level==6 then enterHangar() else push("intro") end
        else M.status=13 end
    elseif k=="intro" then page("brief")
    elseif k=="brief" then
        if briefing.advance() then finishBrief() end
    elseif k=="prep" then
        if r==1 then enterHangar()
        elseif r==2 then push("store")
        elseif r==3 then push("brief")
        elseif r==5 then push("gallery")
        elseif r==6 then push("options")
        else M.home(false) push("campaign") end
    elseif k=="gallery" then
        local target=galleryPages[r]
        push(target,target=="battle" and AC6Gallery.count() or 1)
    elseif k=="battle" or k=="results" then return
    elseif k=="player" then
        stopPlayer()
        M.status=nil
        pending,startAt=r,M.time+.25
    elseif k=="options" then
        local sub=branches[r]
        push(sub,lists[sub] and S[sub] or 1)
    elseif lists[k] then
        S[k]=r
        if k=="language" then S.refresh() end
        return back()
    elseif fields[k] then
        if not volumeRow() then adjust(1) end
    else return back() end
end
local mx,my
local function pointer(click)
    if not GetMousePos or not scale then return click and "enter" or nil end
    local v=GetMousePos()
    if not v or not v.x then return end
    local x,y=(v.x-ox)/scale,(v.y-oy)/scale
    if not click and x==mx and y==my then return end
    mx,my=x,y
    if M.standby then
        if click then return "enter" end
        return
    end
    local k,r=M.page
    if k=="departure" and (M.mission==3 or M.mission==4) then
        if not departure.ready then return end
        local pick=departure.hit(x,y,M.mission)
        if pick then M.row=pick end
        if click then return "enter" end
        return
    end
    if hangarPages[k] then
        local key=store.pointer(x,y,click)
        M.row=store.slot or store.index
        return key
    end
    if k=="pause" and x>=268 and x<=1200 and y>=177 and y<477 then r=1+floor((y-177)/60)
    elseif sizes[k] and x>=194 and x<=(fields[k] and 1720 or 890) then r=1+floor((y-198)/68)
    elseif k=="player" and x>=156 and x<1668 and y>=354 and y<804 then
        r=1+10*floor((x-156)/378)+floor((y-354)/45)
    elseif (k=="map" or k=="battle") and x>=197 and x<197+count(k)*52.5 and y>=310 and y<373 then
        r=1+floor((x-197)/52.5)
    end
    if k=="results" or k=="battle" then
        if r then M.row=r end
        if click and x>=1528 and x<1780 and y>=970 and y<1040 then return "b" end
        return
    end
    if click and k=="pause" and y>=805 and y<=900 and x>=1090 and x<=1620 then
        return x>=1350 and "b" or "enter"
    end
    if r and r>=1 and r<=count(k) then
        if disabled(k,r) then return end
        M.row=r
        if click and volumeRow() then
            if x>=1010 and x<=1540 and S[fields.audio[r-1]]==1 then
                adjust(floor((x-1010)/5.3+.5)-S[fields.audio[r]])
            end
        elseif click then return "enter" end
    elseif r and sizes[k] and y>=198 and y<820 then
        -- Clicking empty rows must not confirm a different selection.
        return
    elseif click and y>954 then
        if k=="map" then
            if x>=936 and x<1048 then return x<992 and "a" or "d" end
            return x>=1496 and "b" or "enter"
        end
        if k=="player" then
            if y<970 or y>1040 or x<1090 or x>1800 then return end
            return x<1330 and "enter" or x<1570 and "b" or "x"
        end
        if k=="main" or k=="prep" then return "enter" end
        return x>=1550 and "b" or "enter"
    elseif click then return "enter" end
end
local function handle(name,k)
    repeatKey=nil
    if k=="brief" then
        if name=="mouseleft" or name=="enter" or name=="right" or name=="d" then
            return choose()
        elseif name=="space" then
            finishBrief()
        end
        return
    end
    if M.standby then
        if name=="b" or name=="mouseright" or name=="backspace" then
            M.standby=false
            if store.wing then A.wingPrompt(nil) end
        elseif name=="enter" or name=="space" then
            if not continuing then M.weapon=1 end
            page("departure")
        end
        return
    end
    if hangarPages[k] then
        local action=name and store.key(name)
        M.row=store.slot or store.index
        if action=="display" then return nil,"select"
        elseif action=="back" then return back()
        elseif action=="loadout" then
            if store.wing then
                if M.wingPlane~=store.index then M.wingSlot=1 end
                M.wingPlane=store.index
                push("wingloadout",M.wingSlot)
                A.wingPrompt("wingweapon")
            else
                if M.plane~=store.index then M.slot=1 end
                M.plane=store.index
                push("loadout",M.slot)
            end
        elseif action=="confirm" then
            if store.wing then M.wingSlot=store.slot else M.slot=store.slot end
            if selectWing() and not store.wing then
                push("wingplane",M.wingPlane)
                A.wingPrompt("wingplane")
            else
                M.standby=true
                if store.wing then A.wingPrompt("wingready") end
            end
        end
        return
    end
    if name=="backspace" or name=="b" or name=="mouseright" then return back() end
    if name=="enter" or name=="space" then return choose() end
    if k=="player" and name=="x" then stopPlayer() M.status=nil return end
    local dy=(name=="up" or name=="w") and -1 or (name=="down" or name=="s") and 1 or 0
    local dx=name=="a" and -1 or name=="d" and 1 or 0
    if dx==0 and dy==0 then return end
    M.status=nil
    if fields[k] and dx~=0 then
        adjust(dx)
        if volumeRow() then repeatKey,repeatRow,repeatAt=name,M.row,M.time+.28 end
    elseif k=="player" then
        M.row=((floor((M.row-1)/10)+dx)%4)*10+(M.row-1+dy)%10+1
    elseif k=="map" or k=="battle" or dy~=0 then
        M.row=move(k,M.row,dy+dx)
    elseif dx<0 then return back() else return choose() end
end
local function changed(row,choice,tab)
    return row~=M.row or (M.inHangar() and (choice~=store.choice or tab~=store.page))
end
-- Return the cue with the command so a scene change can stop old streams
-- before the new sound starts. Only actual navigation should tick.
function M.key(name)
    local k,row,choice,tab=M.page,M.row,store.choice,store.page
    if hangarPages[k] and (name=="bay8" or name=="bay4" or name=="bay2" or name=="bay6") then
        if not store.dialog then AC6HangarScene.press(name) end
        return
    end
    if k=="departure" then
        if not departure.ready then return end
        if M.mission==3 or M.mission==4 then
            if name=="mouseleft" then name=pointer(true) end
            if name=="mouseright" or name=="b" or name=="backspace" then
                if M.level==6 then page("wingloadout",M.wingSlot) else page("prep") end
                return nil,"back"
            end
            if name=="up" or name=="w" or name=="a" then M.row=(row+1)%3+1
            elseif name=="down" or name=="s" or name=="d" then M.row=row%3+1
            elseif name=="1" or name=="2" or name=="3" then M.row=tonumber(name)
            elseif name=="enter" or name=="space" then
                M.startPoint=M.row
                return "deploy","confirm"
            end
            if row~=M.row then return nil,"select" end
            return
        end
        if (name=="enter" or name=="space" or name=="mouseleft") then
            return continuing and "continue" or "deploy","confirm"
        end
        return
    end
    local panel,ready=store.dialog,M.standby
    local field=fields[k] and fields[k][row]
    local value=field and S[field]
    if name=="mouseleft" and k~="brief" then name=pointer(true) end
    local command,cue=handle(name,k)
    if cue then return command,cue end
    if M.page=="departure" then return end
    if command or k~=M.page or ready~=M.standby or panel~=store.dialog then
        local cancel=name=="backspace" or name=="b" or name=="mouseright" or name=="a"
        return command,cancel and "back" or "confirm"
    end
    if not ready and (name=="enter" or name=="space") and
        (k=="player" or k=="brief" or (field and not volumeRow())) then
        return nil,"confirm"
    end
    if changed(row,choice,tab) or (field and S[field]~=value) then return nil,"select" end
end
local function standard(k,r)
    local item=index(k,r)
    if k=="prep" and (M.mission==2 or M.mission==3 or M.mission==4) then
        local dir="m0"..M.mission.."/"
        box(dir..S.locale..(M.free and "/prep" or "/campaign")..M.level,202,51,1650,108)
    elseif k=="prep" then ui((M.free and "freehead" or "prephead")..M.level,202,51,1650,108)
    else ui(k.."_head",202,51,1650,108,menuText) end
    local y=231+68*(r-1)
    local tree=not fields[k] and not lists[k]
    if tree and r>1 then box(false,840,231,2,y-230,grid) end
    for j=1,count(k) do
        local inactive=disabled(k,j)
        local yy=199+68*(j-1)
        local row=k..index(k,j)
        ui(row..(j==r and tree and not inactive and "line" or ""),204,yy,670,65,inactive and off or j==r and menuText or dim)
        if lists[k] and S[k]==j then box("arrow",938,yy+13,38,38) end
        if fields[k] then
            local n=S[fields[k][j]]
            if k=="audio" and j%2==0 then
                local enabled=S[fields.audio[j-1]]==1
                local c=enabled and (j==r and white or pale) or off
                box(false,1010,yy+27,530,9,grid)
                box(false,1010,yy+27,n*5.3,9,c)
                box(false,1006+n*5.3,yy+17,8,29,c)
                local v=tostring(n)
                for i=1,#v do box("num"..v:sub(i,i),1632-23*(#v-i),yy+12,23,40,c) end
                box("ui/percent",1659,yy+12,30,40,c)
            else
                local title=choices[fields[k][j]] or k
                ui(title.."value"..n,994,yy,725,65,j==r and white or pale)
            end
        end
    end
    local h=k..item.."h"
    if k=='main' and item==2 and AC6Coop.active then h='rejoin' end
    if volumeRow() and S[fields.audio[r-1]]==2 then h="linked" end
    ui(h,202,820,1460,80,menuText)
    if tree then
        local preview=k..item.."s"
        if k=="main" and item==1 then
            local rows=campaignRows()
            if rows==activeMenu then preview="savedTree"
            elseif rows==clearedMenu then preview="clearTree"
            elseif rows==freeMenu then preview="freeTree" end
        end
        ui(preview,830,207,970,500,pale)
    end
end
-- The free-mission chart keeps one completed sortie per map and difficulty
-- for the current sandbox. Store numbers only, never the combat tables.
function M.recordSipli(f,grade,ranks)
    local points=f.sectorPoints
    local record={[0]={grade,f.score,f.endTick},[4]={ranks[4],points[4],f.endTick-f.sweepTick}}
    for i,a in ipairs(f.operations) do
        if a.cleared then record[i]={ranks[i],points[i],a.cleared-(a.started or 0)} end
    end
    sipliRecords[f.barto and 4 or 3][M.activeLevel or M.level]=record
end
local recordTextures={}
local function sipliChart(record)
    local function stamp(name,x,y,w,h)
        local id=recordTextures[name]
        if not id then id=D.texture("finale/"..name) recordTextures[name]=id end
        D.sprite(id,ox+x*scale,oy+y*scale,w*scale,h*scale,-70,white)
    end
    local function digits(x,y,n,count)
        repeat
            x=x-15
            stamp("d"..n%10,x,y-14,17,28)
            n,count=floor(n/10),count-1
        until n==0 and count<=0
    end
    stamp(S.locale.."stats_sipli",202,599,1024,204)
    for i=0,4 do
        local r=record[i]
        local x=i==2 and 704 or 202
        local y=i==0 and 621 or i==4 and 777 or i==3 and 706 or 666
        if r then
            stamp("grade"..r[1],x+150,y-15,27,30)
            digits(x+287,y,r[2],1)
            digits(x+423,y,floor(r[3]/7200),2)
            digits(x+470,y,floor(r[3]/120)%60,2)
        else
            for _,u in ipairs({150,256,392,438}) do stamp("missing",x+u,y-14,28,28) end
        end
    end
end
local function chart(r)
    box("chart",0,0,1920,960)
    box("footer",0,960,1920,120)
    local t=markers[r]
    local id=string.format("%02d",r)
    box(false,t[1],0,2,960,grid)
    box(false,0,t[2],1920,2,grid)
    box("pointer",t[1]-16,t[2]-16,32,32)
    box("focus",189+(r-1)*52.5,317,68,52)
    if S.locale~="zh" then ui("chartlabels",0,0,1920,960) end
    ui("title"..id,202,172,1040,100)
    local record=sipliRecords[r] and sipliRecords[r][M.level]
    if record then sipliChart(record)
    else ui("records"..t[3],202,599,1024,204) end
    box("scene"..id,1253,561,456,254)
    ui("caption"..id,201,834,1100,52)
    if r==2 then
        if M.level==6 then ui("takeoff",202,897,970,42)
        else box("m02/"..S.locale.."/hint",202,897,1100,42) end
    end
    if r==3 or r==4 then box("m0"..r.."/"..S.locale..(M.level==6 and "/flight" or "/hint"),202,897,1100,42)
    elseif r>4 then ui(M.status and "locked" or "hint",202,897,670,42) end
    ui("maplevel"..M.level,317,120,285,31)
    ui("mapbuttons",936,974,888,64)
end
local function player(r)
    box("player",0,0,1920,1080)
    if S.locale~="zh" then ui("galleryframe",0,0,1920,1080) end
    ui("bgm"..r,144,221,1200,60)
    ui("songlist",132,340,1560,480)
    local x,y=156+floor((r-1)/10)*378,354+(r-1)%10*45
    ui("song"..r,x-16,y-16,410,77)
    box("ui/playerInk",0,824,1920,256)
    ui("musicbuttons",0,824,1920,256)
end
function M.draw(dt,held,suspended)
    M.time=M.time+dt
    if M.page=="intro" and M.time>=2 then page("brief") end
    local k=M.page
    scale=min(D.w/1920,D.h/1080)
    ox,oy=(D.w-1920*scale)*.5,(D.h-1080*scale)*.5
    local row,choice,tab=M.row,store.choice,store.page
    pointer(false)
    if changed(row,choice,tab) then A.menu("select") end
    if repeatKey then
        if not held or not held[repeatKey] or not volumeRow() or M.row~=repeatRow then repeatKey=nil
        else
            while M.time>=repeatAt do
                adjust(repeatKey=="a" and -1 or 1)
                repeatAt=repeatAt+.035
            end
        end
    end
    local r=M.row
    if k=="departure" then departure.update(dt,suspended==true) end
    local inBay=hangarPages[k] or (k=="departure" and not departure.ready)
    D.begin(inBay)
    D.sprite(1,0,0,D.w,D.h,-70,ink)
    if k~="brief" and k~="departure" and k~="results" and k~="battle" and not hangarPages[k]
        and not (k=="intro" and M.mission==4) then box("base",0,0,1920,1080) end
    if sizes[k] then standard(k,r)
    elseif M.standby or k=="departure" then
        if k=="departure" and departure.ready then
            departure.draw(box,M.level,M.free,M.mission,M.row)
        else
            store.standby(box,M.plane,M.slot,selectWing() and M.wingPlane or nil,M.wingSlot,
                k=="departure" and departure.elapsed(),suspended and 0 or dt,held)
        end
    elseif hangarPages[k] then store.draw(box,suspended and 0 or dt,M.stats,selectWing(),held)
    elseif k=="map" then chart(r)
    elseif k=="intro" then
        if M.mission==4 then
            box("m04/"..S.locale.."/intro",0,0,1920,1080)
        elseif M.mission==2 or M.mission==3 then
            local dir="m0"..M.mission.."/"
            if S.locale=="zh" then box(dir.."intro",0,0,1920,1080)
            else box(dir..S.locale.."/intro",460,295,1000,260) end
        elseif S.locale=="zh" then box(k,0,0,1920,1080) else ui(k,0,0,1920,1080) end
    elseif k=="brief" then
        if briefing.draw(box,dt,M.level,M.free,suspended) then finishBrief() end
    elseif k=="player" then updatePlayer() player(r)
    elseif k=="results" or k=="battle" then AC6Gallery.draw(box,k,r,markers)
    else
        ui(k,205,161,1490,680)
        if k=="stats" then
            for j=1,5 do number(M.stats[j],1130,307+(j-1)*83) end
            for j,goal in ipairs({1,5,10}) do
                if M.stats[3]>=goal then box("arrow",473+320*(j-1),730,32,32) end
            end
        end
    end
    if M.status and M.status~=13 then val(M.status,995,836) end
    if sizes[k] or k=="stats" or k=="online" then
        ui((k=="main" or k=="prep") and "accept" or fields[k] and "adjust" or "buttons",1270,976,530,60,menuText)
    end
    if k~="departure" and M.time<.16 then
        box(false,0,0,1920,1080,Colour(2,3,14,floor(168*(1-M.time/.16))))
    end
    if inBay then
        -- Line segments are clipped by their centre. Cover any remaining
        -- line width and partial light pools outside the 16:9 frame.
        if ox>.01 then
            D.sprite(1,0,0,ox,D.h,-70,ink)
            D.sprite(1,D.w-ox,0,ox,D.h,-70,ink)
        elseif oy>.01 then
            D.sprite(1,0,0,D.w,oy,-70,ink)
            D.sprite(1,0,D.h-oy,D.w,oy,-70,ink)
        end
    end
    if mx and my and (k~="departure" or departure.ready) and not (hangarPages[k] and store.inspect) then
        box("cursor",mx,my,26,31)
    end
    D.finish()
end
function M.overlay(p,dt)
    M.time=M.time+dt
    scale=min(D.w/1920,D.h/1080)
    ox,oy=(D.w-1920*scale)*.5,(D.h-1080*scale)*.5
    local row,choice,tab=M.row,store.choice,store.page
    pointer(false)
    if changed(row,choice,tab) then A.menu("select") end
    box("pausepanel",243,122,1420,784)
    ui("pause_header",275,142,850,42)
    for i=1,5 do
        local disabled=i==2 and not canRetry()
        local focus=M.row==i and not disabled
        ui("pause"..i..(focus and "on" or ""),275,179+60*(i-1),915,56,disabled and off or focus and white or dim)
    end
    local s=p.weapons
    local goal=s.finale and s.finale.phase=="nimbus" and "survive" or AC6Sortie.final(s) and "retreat" or s.objectives==0 and "practice" or "objective"
    if s.finale and s.finale.phase=="escape" then goal="evac" end
    if not s.finale or s.finale.phase~="egress" then
        if s.sipli then
            local op=s.sipli.sweepTick and 4 or s.sipli.regroup and 5 or s.operation
            local dir=s.sipli.barto and "m04/" or "m03/"
            box(dir..S.locale.."/objective"..op,275,517,920,154)
        elseif s.raid then box("m02/"..S.locale.."/objective",275,517,920,154)
        else ui(goal,275,517,920,154) end
    end
    if M.row==2 and not canRetry() then ui("nosave",275,730,1300,60)
    elseif AC6Coop.active then ui("live",275,730,1300,60) end
    ui("buttons",1090,819,530,60)
    AC6Radar.pause(p,ox+1241*scale,oy+149*scale,397*scale)
    if mx and my then box("cursor",mx,my,26,31) end
end
AC6Menu=M
