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
local disabled=false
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

-- One short stream per station so paired shots and salvos can overlap.
local effects={}
local launches={path.."/media/fx_mssl.mp3",path.."/media/fx_xma4.mp3"}
function music.launch(mode,station)
    if not StartStream or gain()==0 then return end
    local k=(mode-1)*2+station
    local old=effects[k]
    effects[k]=nil
    if old and StopStream then pcall(StopStream,old) end
    local ok,id=pcall(StartStream,launches[mode],gain()*(mode==1 and .76 or .55))
    if ok and valid(id) then effects[k]=id end
end
local function stopChannel()
    local old=channel
    channel,key,repeatTrack=nil,nil,nil
    if valid(old) and StopStream then pcall(StopStream,old) end
end
function music.stop()
    local oldEffects=effects
    effects={}
    if StopStream then
        for _,id in pairs(oldEffects) do pcall(StopStream,id) end
    end
    stopCue()
    stopMissionFx()
    stopChannel()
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
    if not disabled and DisableMusic then disabled=pcall(DisableMusic) end
    local ok,id
    -- Independent playback avoids the native music bus. Repeat via
    -- OnStreamComplete. Linked playback uses the native music fader.
    if S.musicMode==1 and StartStream then
        ok,id=pcall(StartStream,file,S.musicVolume*.01)
    elseif StartMusic then ok,id=pcall(StartMusic,file,loop,false)
    elseif StartStream then ok,id=pcall(StartStream,file,1.0) end
    if not ok or not valid(id) then
        if Log then Log("[AC6] Failed to open "..file) end
        return false
    end
    channel,key,repeatTrack=id,name,loop
    if Log then Log("[AC6] playing "..name.." "..file) end
    return true
end

-- Local one-shots. End cues come from the player's recording, independent
-- of the optional soundtrack pack and its album track numbering.
local clips={"impact","gameover_1","gameover_2"}
function music.clip(index)
    music.stop()
    if not StartStream or gain()==0 or not clips[index] then return false end
    if not disabled and DisableMusic then disabled=pcall(DisableMusic) end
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
    if field=="musicMode" or field=="musicVolume" then
        if not valid(channel) then return end
        if field=="musicVolume" and AdjustStreamVolume then
            pcall(AdjustStreamVolume,channel,.04,S.musicVolume*.01)
        else
            local name,loop=key,repeatTrack
            stopChannel()
            music.play(name,loop)
        end
    elseif AdjustStreamVolume then
        if valid(cue) then pcall(AdjustStreamVolume,cue,.04,cueLevel*gain()) end
        if valid(missionFx) then pcall(AdjustStreamVolume,missionFx,.04,gain()) end
        for slot,id in pairs(effects) do
            pcall(AdjustStreamVolume,id,.04,(slot<=2 and .76 or .55)*gain())
        end
    end
end
function music.playing() return valid(channel) or valid(cue) or valid(missionFx) end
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
function music.briefLine(index) dialogue("/media/menu/m01/line",index) end
function music.reportLine(index) dialogue("/media/finale/report",index) end
-- A weapon change must not interrupt the evacuation or strike cue.
function music.missionEffect(name)
    stopMissionFx()
    if not name or not StartStream or gain()==0 then return end
    local ok,id=pcall(StartStream,path.."/media/finale/"..name..".mp3",gain())
    if ok and valid(id) then missionFx=id end
end
function music.pauseBrief(paused)
    if not PauseStream then return end
    if valid(channel) then pcall(PauseStream,channel,paused,0) end
    if valid(cue) then pcall(PauseStream,cue,paused,0) end
    if valid(missionFx) then pcall(PauseStream,missionFx,paused,0) end
end
function music.startMatch()
    music.stop()
    disabled=false
    return music.play("01A")
end

-- Some Forts builds finish individual files even in a looping series.
function music.complete(id,fromReplay)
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
