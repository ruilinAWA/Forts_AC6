-- Only the main mod starts streams. AC6_music contains data, no callbacks.
local sources={}
local primary
local cueRoot=path.."/media/switch_"
-- Workshop installs can expose a registered mod path or a disk path.
local folder=path:gsub("\\","/"):match("^(.*[/])[^/]+/?$")
local roots={"mods/3858208257/","mods/AC6_music/"}
if folder then table.insert(roots,2,folder.."3858208257/") end
for _,candidate in ipairs(roots) do
    -- The installed workshop catalog can lag behind the sibling local pack.
    -- Preserve the workshop path for known files and fill missing names only.
    AC6MusicTracks=nil
    if pcall(dofile,candidate.."catalog.lua") and type(AC6MusicTracks)=="table" then
        primary=primary or AC6MusicTracks
        for name,file in pairs(AC6MusicTracks) do
            if not sources[name] then sources[name]=candidate..file end
        end
    end
end
AC6MusicTracks=primary
-- Gallery entry 39 is bundled with the main mod, including offline installs.
sources.gameover_1=path.."/media/gameover_1.mp3"
local S=AC6Settings
local music={}
local function gain()
    return S.fxMode==1 and S.fxVolume*.01 or 1
end
local channel,key,repeatTrack
-- The Forts music script owns its channels. PauseMusic also handles the
-- delayed intro and does not silence the AC6 streams on the same client.
local stockPaused=false
function music.stock(release)
    local mute=not release and S.fortsMusic==1
    if not mute and not stockPaused then return end
    if ExecuteInScript then
        local ok,result=pcall(ExecuteInScript,"scripts/music.lua",1,
            mute and "PauseMusic(0)" or "ResumeMusic(0)")
        if ok and result~=false then stockPaused=mute return end
    end
    -- Older hosts may only expose the original match-level switch.
    local switch=DisableMusic
    if not mute then switch=EnableMusic end
    if switch and pcall(switch) then stockPaused=mute end
end
local cue,cueLevel,missionFx
local function stopMissionFx()
    local id=missionFx
    missionFx=nil
    if id and StopStream then pcall(StopStream,id) end
end
local function stopCue()
    local id=cue
    cue=nil
    if id and StopStream then pcall(StopStream,id) end
end
function music.switchWeapon(mode)
    if not StartStream or gain()==0 then return end
    stopCue()
    local file=cueRoot..(mode==1 and "mssl" or "xma4")..".mp3"
    local ok,id=pcall(StartStream,file,.65*gain())
    if ok and type(id)=="number" and id>=0 then cue,cueLevel=id,.65 end
end

local function valid(id)
    return type(id)=="number" and id>=0
end

-- Navigation has its own single voice. Rapid scrolling replaces only the
-- previous menu sound, never the score, the briefing or a weapon cue.
local ui
local function stopUI()
    local id=ui
    ui=nil
    if id and StopStream then pcall(StopStream,id) end
end
function music.pauseMenu(paused)
    if ui and PauseStream then pcall(PauseStream,ui,paused,0) end
end
function music.menu(name)
    if not name then return end
    stopUI()
    if not StartStream or gain()==0 or (InReplay and InReplay()) then return end
    local ok,id=pcall(StartStream,path.."/media/menu/"..name..".mp3",gain())
    if ok and valid(id) then
        ui=id
        return id
    end
end
function music.menuActive(id)
    return id~=nil and id==ui
end

-- Radio is independent of both weapon switches and Nimbus effects.
-- Only adjust a music stream whose original gain we control.
local radio,radioPaused
local atField=false
local function musicLevel()
    return S.musicVolume*.01*(radio and gain()>0 and .62 or 1)
end
-- Only suspend the sortie stream. ATC, navigation and the other effects
-- stay live, and the same music handle resumes on the return flight.
local function fieldMix()
    if (key~="03" and key~="04A" and key~="04B") or not valid(channel) then return end
    -- The final ATC call may have ended, or the player may have changed
    -- the volume, while the stream was paused.
    if not atField and S.musicMode==1 and AdjustStreamVolume then
        pcall(AdjustStreamVolume,channel,0,musicLevel())
    end
    if PauseStream then
        local ok,result=pcall(PauseStream,channel,atField,0)
        if ok and result~=false then return end
    end
    if AdjustStreamVolume and (atField or S.musicMode~=1) then
        pcall(AdjustStreamVolume,channel,0,atField and 0 or 1)
    end
end
function music.pauseField(on)
    if atField==on then return end
    atField=on
    fieldMix()
end
local function mixRadio()
    if not atField and valid(channel) and S.musicMode==1 and AdjustStreamVolume then
        pcall(AdjustStreamVolume,channel,radio and .14 or .45,musicLevel())
    end
end
-- Natural completion releases the music fader. Never stop an old stream
-- handle on a timer: its final buffer may still be playing in Forts.
function music.radioActive() return radio~=nil end
function music.releaseRadio()
    if not radio then return end
    radio,radioPaused=nil,false
    mixRadio()
end
function music.radio(name)
    if not name then
        local previous=radio
        music.releaseRadio()
        if previous and StopStream then pcall(StopStream,previous) end
        return
    end
    if not radio and StartStream and gain()>0 then
        local ok,id=pcall(StartStream,path.."/media/radio/"..name..".mp3",gain())
        if ok and valid(id) then radio=id mixRadio() end
    end
end
function music.pauseRadio(paused)
    if radio and radioPaused~=paused and PauseStream then
        radioPaused=paused
        pcall(PauseStream,radio,paused,0)
    end
end

-- One short stream per station so paired shots and salvos can overlap.
local effects={}
local weaponRoot=path.."/media/weapons/"
local levels={.76,.76,.55,.55,.55,.55,.85,1,1}
local function effect(k,file)
    local old=effects[k]
    effects[k]=nil
    if old and StopStream then pcall(StopStream,old) end
    if not file or not StartStream or gain()==0 then return end
    local ok,id=pcall(StartStream,weaponRoot..file,gain()*levels[k])
    if ok and valid(id) then effects[k]=id end
end
function music.launch(mode,station,code)
    if code=="RCL" then effect(2+station,"rcl.mp3") return end
    if code=="UGB" or code=="GPB" or code=="SFFS" or code=="FAEB" then effect(2+station,"ugb.mp3") return end
    effect((mode-1)*2+station,mode==1 and "mssl.mp3" or "xma4.mp3")
end
-- Only the locally rendered pilot owns the sustained streams. The
-- gun timer is refreshed on an actual shot, including a buffered tap.
local function sustain(slot,file,on)
    if on and gain()>0 then
        if not effects[slot] then effect(slot,file) end
    elseif effects[slot] then effect(slot,nil) end
end
local inbound={"inbound1.mp3","inbound2.mp3","inbound3.mp3"}
local warning
function music.weaponState(s,missileLevel,trackedUntil)
    local active=s and not (s.finale and s.finale.phase=="egress")
    sustain(7,"gun.mp3",s and s.gun>0)
    sustain(8,"lock.mp3",s and s.selected and s.selected.locked and s.racks[s.mode].ammo>0)
    -- Slot 8 is our seeker. Slot 9 is the receiver, with inbound priority.
    local file=active and (inbound[missileLevel] or (trackedUntil and trackedUntil>=s.tick and "tracked.mp3"))
    if warning~=file then
        if effects[9] then effect(9,nil) end
        warning=file
    end
    sustain(9,file,file)
end
local flightPaused=false
function music.pauseFlight(paused)
    music.pauseRadio(paused)
    if flightPaused==paused then return end
    flightPaused=paused
    if PauseStream then
        for _,id in pairs(effects) do pcall(PauseStream,id,paused,0) end
    elseif paused then music.weaponState(nil) end
end
local function stopChannel()
    local old=channel
    channel,key,repeatTrack=nil,nil,nil
    if valid(old) and StopStream then pcall(StopStream,old) end
end
function music.stopCombat()
    stopUI()
    atField=false
    flightPaused=false
    warning=nil
    local oldEffects=effects
    effects={}
    if StopStream then
        for _,id in pairs(oldEffects) do pcall(StopStream,id) end
    end
    stopCue()
    stopMissionFx()
    stopChannel()
end
function music.stop()
    music.stopCombat()
    music.radio(nil)
end

function music.play(name,loop)
    if not sources[name] or (InReplay and InReplay()) then return false end
    loop=loop~=false
    if key==name and repeatTrack==loop and valid(channel) then return true end
    if not StartMusic and not StartStream then return false end
    local file=sources[name]
    if FileExists then
        local ok,found=pcall(FileExists,file)
        if ok and found==false then return false end
    end
    stopChannel()
    local ok,id
    -- Independent playback avoids the native music bus. Repeat via
    -- OnStreamComplete. Linked playback uses the native music fader.
    if S.musicMode==1 and StartStream then
        ok,id=pcall(StartStream,file,musicLevel())
    elseif StartMusic then ok,id=pcall(StartMusic,file,loop,false)
    elseif StartStream then ok,id=pcall(StartStream,file,1.0) end
    if not ok or not valid(id) then
        if Log then Log("[AC6] Failed to open "..file) end
        return false
    end
    channel,key,repeatTrack=id,name,loop
    if name~="03" and name~="04A" and name~="04B" then atField=false elseif atField then fieldMix() end
    if Log then Log("[AC6] playing "..name.." "..file) end
    return true
end

-- Local one-shots. End cues come from the player's recording, independent
-- of the optional soundtrack pack and its album track numbering.
local clips={"impact","gameover_1","gameover_2"}
function music.clip(index)
    music.stop()
    if not StartStream or gain()==0 or not clips[index] then return false end
    cueLevel=index==1 and .95 or .8
    local ok,id=pcall(StartStream,path.."/media/"..clips[index]..".mp3",cueLevel*gain())
    if ok and valid(id) then cue=id return true end
    return false
end
function music.failure()
    -- clip stops the mission streams first. The impact and score then run
    -- on separate channels with independent gain and completion callbacks.
    music.clip(1)
    music.play("gameover_1",false)
end

function music.apply(field)
    if field=="fortsMusic" then music.stock() return end
    if field=="musicMode" or field=="musicVolume" then
        if not valid(channel) then return end
        if field=="musicVolume" and AdjustStreamVolume then
            if not atField then pcall(AdjustStreamVolume,channel,.04,musicLevel()) end
        else
            local name,loop=key,repeatTrack
            stopChannel()
            music.play(name,loop)
        end
    elseif AdjustStreamVolume then
        if radio then
            pcall(AdjustStreamVolume,radio,.04,gain())
            mixRadio()
        end
        if ui then pcall(AdjustStreamVolume,ui,.04,gain()) end
        if valid(cue) then pcall(AdjustStreamVolume,cue,.04,cueLevel*gain()) end
        if valid(missionFx) then pcall(AdjustStreamVolume,missionFx,.04,gain()) end
        for slot,id in pairs(effects) do
            pcall(AdjustStreamVolume,id,.04,levels[slot]*gain())
        end
    end
end
function music.playing() return valid(channel) or valid(cue) or valid(missionFx) or valid(radio) end
-- Narration replaces the last sentence only. The background score runs
-- independently on the music channel, even during rapid manual advances.
local function dialogue(folder,index)
    stopCue()
    if not index or not StartStream or gain()==0 then return end
    cueLevel=1
    local file=path..folder..index..".mp3"
    local ok,id=pcall(StartStream,file,gain())
    if ok and valid(id) then cue=id end
end
function music.briefLine(index,mission)
    dialogue("/media/menu/m0"..(mission or 1).."/line",index)
end
-- Navigation ticks have their own stream. Only leaving a selection
-- screen supersedes the question about that screen.
function music.wingPrompt(name)
    dialogue("/media/menu/",name)
end
function music.reportLine(index,mission)
    dialogue(mission==4 and "/media/finale/breport" or mission==3 and "/media/finale/sreport" or mission==2 and "/media/finale/vreport" or "/media/finale/report",index)
end
-- A weapon change must not interrupt the evacuation or strike cue.
function music.missionEffect(name)
    stopMissionFx()
    if not name or not StartStream or gain()==0 then return end
    local ok,id=pcall(StartStream,path.."/media/finale/"..name..".mp3",gain())
    if ok and valid(id) then missionFx=id end
end
function music.pauseBrief(paused)
    music.pauseFlight(paused)
    if not PauseStream then return end
    if valid(channel) and not atField then pcall(PauseStream,channel,paused,0) end
    if valid(cue) then pcall(PauseStream,cue,paused,0) end
    if valid(missionFx) then pcall(PauseStream,missionFx,paused,0) end
end
function music.startMatch(mission,servicing,assault)
    music.stop()
    atField=(mission==3 or mission==4) and servicing==true
    return music.play(mission==4 and (assault and "04B" or "04A") or mission==3 and "03" or mission==2 and "02" or "01A")
end

-- Some Forts builds finish individual files even in a looping series.
function music.complete(id,fromReplay)
    if ui and id==ui then ui=nil return end
    if radio and id==radio then
        music.releaseRadio()
        return
    end
    for k,fx in pairs(effects) do
        if id==fx then effects[k]=nil return end
    end
    if id==cue then cue=nil return end
    if id==missionFx then missionFx=nil return end
    if fromReplay or not valid(id) or id~=channel then return end
    local nextKey=repeatTrack and key
    channel,key,repeatTrack=nil,nil,nil
    if nextKey then music.play(nextKey,true) end
end
AC6Music=music
