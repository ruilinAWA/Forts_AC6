-- The decoder owns one dedicated surface per mission. All narration,
-- transparent caption sprites and fallback pictures use the same timeline.
local B={}
local S,A,V=AC6Settings,AC6Music,AC6Video
local min,max,floor=math.min,math.max,math.floor
local movieRate=30
local plans={
    [1]={
        dir="m01/",cues={[0]=0,122/60,242/60,488/60,671/60},reveal={6,16,9,9},
        report={frames=540,poster="world",next="deploy"},
        deploy={frames=340,poster="deploy",next="orbit"},
        orbit={frames=720,poster="orbit",next="orbit"},
        outro={frames=63,poster="outro"},
    },
    [2]={
        dir="m02/",cues={1.92,4.97,9.72,17.14,24.93,30.34},reveal={7,10,16,16,10,20},
        report={frames=522,poster="world",next="deploy"},
        deploy={frames=96,poster="grid",next="orbit"},
        -- The recorded sweep and its return form a continuous 41.2 s loop.
        orbit={frames=1236,poster="orbit",next="orbit"},
        outro={frames=63,poster="outro"},
    },
    [3]={
        dir="m03/",cues={160/30,239/30,401/30,545/30,673/30,901/30,1097/30,
            1300/30,1459/30,1624/30,1758/30,1899/30},
        reveal={6,16,13,11,16,17,15,11,16,11,12,4},
        double={[2]=true,[5]=true,[6]=true,[7]=true,[9]=true},
        report={frames=963,poster="world",next="deploy"},
        deploy={frames=132,poster="grid",next="orbit"},
        orbit={frames=720,poster="orbit",next="orbit"},
        outro={frames=63,poster="outro"},
    },
    [4]={
        dir="m04/",cues={237/30,332/30,454/30,563/30,668/30,918/30,
            1255/30,1421/30,1565/30,1762/30,1937/30,2043/30},
        reveal={9,13,8,13,18,25,17,12,17,21,13,15},
        double={[5]=true,[7]=true,[9]=true,[10]=true},
        report={frames=1005,poster="world",next="deploy"},
        deploy={frames=90,poster="grid",next="orbit"},
        orbit={frames=720,poster="orbit",next="orbit"},
        outro={frames=63,poster="outro",silent=true},
    },
}
local mission,plan
local movie,paused,unavailable
local background=Colour(11,10,28,255)
local function change(clip)
    V.close()
    movie=nil
    if B.clip~=clip then unavailable=false end
    B.clip,B.position=clip,0
end

local function still(box)
    local name=plan[B.clip].poster
    local t=B.position
    if mission==4 then
        if B.clip=="report" then
            if t>=22.27 then name="fortress"
            elseif t>=15.1 then name="ridge"
            elseif t>=11 then name="forces" end
        elseif B.clip=="orbit" and t>12 then name="ready" end
    elseif mission==3 then
        if B.clip=="report" then
            if t>=17.8 then name="front"
            elseif t>=11.3 then name="plain"
            elseif t>=8 then name="forces" end
        elseif B.clip=="orbit" and t>12 then name="ready" end
    elseif mission==2 then
        if B.clip=="report" then
            if t>=9.72 then name="base"
            elseif t>=8.5 then name="city"
            elseif t>=4.97 then name="forces" end
        elseif B.clip=="orbit" and t>12 then name="ready" end
    else
        if B.clip=="report" then
            if t>=10.2 then name="bridge"
            elseif t>=7.87 then name="bay"
            elseif t>=5.7 then name="forces"
            elseif t>=2.5 then name="focus" end
        end
        name="still_"..name
    end
    box(plan.dir..name,0,0,1920,1080)
end

local function say(n)
    B.line,B.since=n,B.time
    A.briefLine(n,mission)
end
function B.start(id)
    A.stop()
    mission=plans[id] and id or 1
    plan=plans[mission]
    paused=false
    change("report")
    B.time,B.exit,B.line,B.since=0,nil,0,0
    A.play("BRIEFING1")
    if plan.cues[0] then say(0) end
end
function B.stop()
    V.close()
    movie=nil
    B.time,B.line,B.since,B.exit,B.clip,B.position=nil,nil,nil,nil,nil,nil
    A.stop()
end

function B.advance()
    if not B.time or B.exit then return true end
    if B.line<#plan.cues then
        -- An input advances the voice and captions. The native player
        -- stays attached, even as the last three Vitoze lines play in orbit.
        local n=B.line+1
        B.time=plan.cues[n]
        say(n)
    elseif B.clip=="report" then
        A.briefLine(nil)
        change("deploy")
    else
        change("outro")
        B.exit=true
        if plan.outro.silent then A.briefLine(nil)
        else A.briefLine(#plan.cues+1,mission) end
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
        local time=V.update(dt,mission~=1)
        if time then B.position=time else movie,unavailable=nil,true end
    end
    if unavailable then B.position=B.position+dt end
    B.time=B.time+max(0,B.position-before)
    local n=B.line
    while n<#plan.cues and B.time>=plan.cues[n+1] do n=n+1 end
    if n~=B.line then say(n) end
    local shot=plan[B.clip]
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

local function localizeField(box,ui,level,free)
    local report=B.clip=="report"
    local t=B.position
    if report and not unavailable and t<(mission>=3 and 4.5 or .28) then return end
    -- Bartolomeo was recorded in campaign mode, the earlier clips in free mission.
    if S.locale~="zh" or (free==true)~=(mission~=4) then
        box(ui..(free and "brief" or "campaignBrief"),316,52,810,108)
    end
    if report and t<(mission==4 and 11 or mission==3 and 8.5 or 4.97) then return end
    if level~=2 or S.locale~="zh" then
        box("m01/"..S.locale.."/level"..level,202,786,454,52)
    end
    if S.locale=="zh" then return end
    box(ui.."info",202,174,454,606)
    -- The recorded M04 pressure unit extends beyond the normal column.
    local width=mission==4 and 472 or 448
    box(ui.."forces",1298,158,width,273)
    box(ui.."date",1298,741,348,45)
    if report and t<(mission==4 and 33.5 or mission==3 and 31.7 or 16.8) then
        box(ui.."weather",1298,449,width,275)
    end
end

function B.draw(box,dt,level,free,suspended)
    if not B.time then B.start(AC6Menu.mission) end
    if update(dt,suspended==true) then return true end
    if not unavailable then
        local parent,id=box(plan.dir.."screen",0,0,1920,1080)
        if not movie then
            local file=AC6Media("menu/"..plan.dir..B.clip)
            movie=V.start(parent,id,file,plan[B.clip].frames/movieRate,paused)
            unavailable=not movie
        end
    end
    if unavailable then
        still(box)
    elseif B.clip=="report" and B.position==0 then
        -- The engine may retain the last frame of a previous viewing.
        box(false,0,0,1920,1080,background)
    end
    local ui=plan.dir..S.locale.."/"
    if mission~=1 then localizeField(box,ui,level,free) else localize(box,ui,level,free) end
    if B.line>0 then
        -- Keep mission instructions readable even with optional dialogue off.
        local _,lang=S.dialogue()
        local steps=plan.reveal[B.line]
        local phase=min(steps,1+floor(max(0,B.time-B.since)*60+.00001))
        local suffix=mission~=1 and phase==steps and "" or "_"..phase
        local h=62
        if mission==4 and B.line==6 then h=158
        elseif plan.double then h=plan.double[B.line] and 110 or 62
        elseif mission==2 then
            if B.line==3 or B.line==4 then h=110 elseif B.line==6 then h=158 end
        end
        box(plan.dir..(lang or S.locale).."/c"..B.line..suffix,207,836,1580,h)
    end
    if B.exit then
        if B.position>1.85 then
            box(false,0,0,1920,1080,Colour(0,0,0,min(255,floor((B.position-1.85)*1100))))
        end
    elseif B.line==#plan.cues and (B.clip=="orbit" or (B.clip=="deploy" and B.position>.65)) then
        box("m01/"..S.locale.."/ready",1375,976,410,52)
    end
end
AC6Briefing=B
