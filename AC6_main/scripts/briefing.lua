-- M01: native playback with still pictures as a fallback for the full 16:9 frame. The footage
-- has no dialogue or burnt-in subtitles. Source frame 66 is time zero.
local B={}
local S,A=AC6Settings,AC6Music
local min,max,floor=math.min,math.max,math.floor
local dir="m01/"
local folder=path.."/media/menu/"..dir
-- Movie frame rate only. Narration and caption reveal use seconds.
local movieRate=30
local sequences={
    report={frames=540,poster="world",next="deploy"},
    deploy={frames=340,poster="deploy",next="orbit"},
    orbit={frames=720,poster="orbit",next="orbit"},
    outro={frames=63,poster="outro"},
}
local cues={[0]=0,122/60,242/60,488/60,671/60}
local reveal={6,16,9,9}
local V=AC6Video
local movie,paused,unavailable
local background=Colour(11,10,28,255)
local function change(clip)
    V.close()
    movie=nil
    -- A bad file should not prevent the next distinct clip from playing.
    if B.clip~=clip then unavailable=false end
    B.clip,B.position=clip,0
end

-- Keep the briefing understandable on builds lacking movie support. These
-- are independent stills, so a failed native player cannot overwrite them.
local function still(box)
    local name=sequences[B.clip].poster
    if B.clip=="report" then
        local t=B.position
        if t>=10.2 then name="bridge"
        elseif t>=7.87 then name="bay"
        elseif t>=5.7 then name="forces"
        elseif t>=2.5 then name="focus" end
    end
    box(dir.."still_"..name,0,0,1920,1080)
end

local function say(n)
    B.line,B.since=n,B.time
    A.briefLine(n)
end
function B.start()
    A.stop()
    paused=false
    change("report")
    B.time,B.exit=0,nil
    A.play("BRIEFING1")
    say(0)
end
function B.stop()
    V.close()
    movie=nil
    B.time,B.line,B.since,B.exit,B.clip,B.position=nil,nil,nil,nil,nil,nil
    A.stop()
end

function B.advance()
    if not B.time or B.exit then return true end
    if B.clip~="report" then
        change("outro")
        B.exit=true
        A.briefLine(5)
    elseif B.line<4 then
        -- Manual radio advance must not seek, replay or accelerate the map.
        local n=B.line+1
        B.time=cues[n]
        say(n)
    else
        A.briefLine(nil)
        change("deploy")
    end
    return false
end

local function update(dt,suspended)
    if paused~=suspended then
        paused=suspended
        V.pause(paused)
        A.pauseBrief(paused)
    end
    if paused then return end
    local before=B.position
    if movie then
        local time=V.update(dt)
        if time then B.position=time else movie,unavailable=nil,true end
    end
    if unavailable then B.position=B.position+dt end
    B.time=B.time+math.max(0,B.position-before)
    local n=B.line
    while n<4 and B.time>=cues[n+1] do n=n+1 end
    if n~=B.line then say(n) end
    local shot=sequences[B.clip]
    if B.position>=shot.frames/movieRate-.00001 then
        if not shot.next then return true end
        local extra=max(0,B.position-shot.frames/movieRate)
        change(shot.next)
        B.position=extra
    end
end

local function localize(box,ui,level,free)
    local report=B.clip=="report"
    local t=B.position
    if report and t<.27 then return end
    -- Keep the recorded Chinese panels intact. Replace just the dynamic
    -- values, or overlay the localized labels for the other menu languages.
    if S.locale~="zh" or not free then
        box(false,315,54,178,S.locale=="zh" and 36 or 98,Colour(16,10,31,255))
        if S.locale=="zh" then box(ui.."campaign",319,52,166,42)
        else box(ui..(free and "head1" or "head0"),319,52,810,108) end
    end
    if report and t<4.55 then return end
    if level~=2 or S.locale~="zh" then box(ui.."level"..level,202,786,454,52) end
    if S.locale=="zh" then return end
    box(ui.."title",201,173,530,54)
    box(ui.."area",202,231,454,53)
    box(ui.."coords",202,290,454,186)
    box(ui.."goal",202,487,454,277)
    box(ui.."forces",1298,158,448,273)
    box(ui.."stamp",1298,741,348,45)
    if report then
        box(ui.."weather",1298,449,448,275)
        box(false,1745,592,47,34,Colour(17,26,76,255))
        if t>=5.3 then
            local stage=t<7.87 and 0 or t<9.77 and 1 or 2
            box(ui.."units"..stage,658,160,638,678)
        end
        if t>=8.06 then box(ui.."bay",819,244,168,30) end
        if t>=9.92 then box(ui.."bridge",700,319,168,30) end
    end
end

function B.draw(box,dt,level,free,suspended)
    if not B.time then B.start() end
    if update(dt,suspended==true) then return true end
    if not unavailable then
        local parent,id=box(dir.."screen",0,0,1920,1080)
        if not movie then
            movie=V.start(parent,id,folder..B.clip,sequences[B.clip].frames/movieRate,paused)
            unavailable=not movie
        end
    end
    if unavailable then
        still(box)
    elseif B.clip=="report" and B.position==0 then
        -- The engine may retain the last frame of a previous viewing.
        box(false,0,0,1920,1080,background)
    end
    local ui=dir..S.locale.."/"
    localize(box,ui,level,free)
    if B.line>0 then
        -- Mission instructions remain visible even if optional dialogue
        -- subtitles are off. Do not alter the global subtitle preference.
        local _,locale=S.dialogue()
        local phase=min(reveal[B.line],1+floor(max(0,B.time-B.since)*60+.00001))
        box(dir..(locale or S.locale).."/c"..B.line.."_"..phase,207,836,1580,62)
    end
    if B.exit then
        if B.position>1.85 then
            box(false,0,0,1920,1080,Colour(0,0,0,min(255,floor((B.position-1.85)*1100))))
        end
    elseif B.clip=="orbit" or (B.clip=="deploy" and B.position>.65) then
        box(ui.."ready",1375,976,410,52)
    end
end
AC6Briefing=B
