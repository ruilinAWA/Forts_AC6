-- Local-only preferences. Never put language, volume or presentation choices
-- in the replicated room. Only already remapped inputs cross the network.
local S={language=1,subtitles=1,pitch=1,camera=1,axes=1,display=1,instruments=1,fortsMusic=1,
    musicMode=1,musicVolume=70,fxMode=1,fxVolume=70}
local codes={[2]="zh",[3]="en",[4]="ru"}
function S.refresh()
    local value
    if Language then
        local ok,name=pcall(Language)
        if ok and type(name)=="string" then value=name:lower() end
    end
    local auto="zh"
    if value and value~="" then
        if value:find("russian") or value:match("^ru") then auto="ru"
        elseif value:find("chinese") or value:match("^zh") then auto="zh"
        else auto="en" end
    end
    S.locale=codes[S.language] or auto
end
S.refresh()
-- Cutscenes can query dialogue() before loading a voice track, or use
-- caption({zh=...,en=...,ru=...}) for each caption as the timeline advances.
function S.dialogue()
    if S.subtitles==5 then return "en",nil end
    return "en",codes[S.subtitles] or S.locale
end
function S.caption(lines)
    local _,code=S.dialogue()
    if code and lines then return lines[code] or lines.en end
end
local swap={q="a",a="q",d="e",e="d"}
function S.flightKey(name)
    if S.pitch==2 then
        if name=="w" then return "s" elseif name=="s" then return "w" end
    end
    if S.axes==2 then return swap[name] or name end
    return name
end
AC6Settings=S
