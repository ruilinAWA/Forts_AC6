-- Only the main mod starts streams. AC6_music contains data, no callbacks.
local root,tracks
local cueRoot=path.."/media/switch_"
-- Workshop installs can expose a registered mod path or a disk path.
local folder=path:gsub("\\","/"):match("^(.*[/])[^/]+/?$")
local roots={"mods/3858208257/","mods/AC6_music/"}
if folder then table.insert(roots,2,folder.."3858208257/") end
for _,candidate in ipairs(roots) do
    if pcall(dofile,candidate.."catalog.lua") and AC6MusicTracks then
        root,tracks=candidate,AC6MusicTracks
        break
    end
end
local music={}
local channel,key,repeatTrack
local disabled=false
local cue
local function stopCue()
    local id=cue
    cue=nil
    if id and StopStream then pcall(StopStream,id) end
end
function music.switchWeapon(mode)
    if not StartStream then return end
    stopCue()
    local file=cueRoot..(mode==1 and "mssl" or "xma4")..".mp3"
    local ok,id=pcall(StartStream,file,.65)
    if ok and type(id)=="number" and id>=0 then cue=id end
end

local function valid(id)
    return type(id)=="number" and id>=0
end

-- One short stream per station so paired shots and salvos can overlap.
local effects={}
local launches={path.."/media/fx_mssl.mp3",path.."/media/fx_xma4.mp3"}
function music.launch(mode,station)
    if not StartStream then return end
    local k=(mode-1)*2+station
    local old=effects[k]
    effects[k]=nil
    if old and StopStream then pcall(StopStream,old) end
    local ok,id=pcall(StartStream,launches[mode],mode==1 and .76 or .55)
    if ok and valid(id) then effects[k]=id end
end
function music.stop()
    local oldEffects=effects
    effects={}
    if StopStream then
        for _,id in pairs(oldEffects) do pcall(StopStream,id) end
    end
    stopCue()
    local old=channel
    channel,key,repeatTrack=nil,nil,nil
    if valid(old) and StopStream then pcall(StopStream,old) end
end

function music.play(name,loop)
    if not tracks or not tracks[name] or (InReplay and InReplay()) then return false end
    loop=loop~=false
    if key==name and repeatTrack==loop and valid(channel) then return true end
    if not StartMusic and not StartStream then return false end
    local file=root..tracks[name]
    if FileExists then
        local ok,found=pcall(FileExists,file)
        if ok and found==false then return false end
    end
    music.stop()
    if not disabled and DisableMusic then disabled=pcall(DisableMusic) end
    local ok,id
    if StartMusic then ok,id=pcall(StartMusic,file,loop,false) end
    if (not ok or not valid(id)) and StartStream then
        ok,id=pcall(StartStream,file,1.0)
    end
    if not ok or not valid(id) then
        if Log then Log("[AC6] Failed to open "..file) end
        return false
    end
    channel,key,repeatTrack=id,name,loop
    if Log then Log("[AC6] playing "..name.." "..file) end
    return true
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
    if fromReplay or not valid(id) or id~=channel then return end
    local nextKey=repeatTrack and key
    channel,key,repeatTrack=nil,nil,nil
    if nextKey then music.play(nextKey,true) end
end
AC6Music=music
