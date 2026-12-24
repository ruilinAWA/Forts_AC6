-- Hold the selected aircraft and stores on screen for the Garuda call.
-- Wait for the actual stream to finish. The clock covers mute and missing callbacks.
local A,S=AC6Music,AC6Settings
local Departure={}
local duration=2.05
local time,paused,voice

function Departure.start(direct)
    if direct then
        A.stop()
        time,paused,Departure.ready,voice=0,false,true,nil
        A.menu("reveal")
        return
    end
    -- The voice uses the UI stream. Keep the current hangar track running.
    time,paused,Departure.ready=0,false,false
    voice=A.menu("garuda")
end

function Departure.stop()
    A.stop()
    voice=nil
    Departure.ready=false
end

function Departure.update(dt,suspended)
    if Departure.ready then return end
    if paused~=suspended then
        paused=suspended
        A.pauseBrief(paused)
        A.pauseMenu(paused)
    end
    if paused then return end
    time=time+dt
    if voice then
        if A.menuActive(voice) and time<duration+.2 then return end
    elseif time<duration-.00001 then
        return
    end
    voice=nil
    A.stop()
    Departure.ready=true
    A.menu("reveal")
end

-- Coordinates are in the same 1920x1080 reference as the flight planner.
function Departure.hit(x,y)
    if x>=163 and x<=339 and y>=357 and y<537 then return 1+math.floor((y-357)/60) end
    local best,limit=nil,17*17
    for i,point in ipairs(AC6Sipli.starts) do
        local d=(x-point.u)^2+(y-point.v)^2
        if d<limit then best,limit=i,d end
    end
    return best
end

function Departure.draw(box,level,free,mission,start)
    if mission==3 then
        local ui="m03/"..S.locale.."/"
        start=start or 1
        box("m03/start"..start,0,0,1920,1080)
        if not free or S.locale~="zh" then
            box(ui..(free and "head" or "campaignHead"),267,51,900,103)
        end
        if S.locale~="zh" then
            box(ui.."title",179,196,830,103)
            box(ui.."start",179,321,680,40)
            box(ui.."goal"..start,179,567,940,158)
            box(ui.."select",144,837,960,48)
        end
        if level~=2 or S.locale~="zh" then box("m01/"..S.locale.."/sortie_level"..level,309,90,360,30) end
        box(false,1592,978,210,59,Colour(8,7,27,255))
        box("ui/"..S.locale.."/accept",1270,976,530,60)
        return
    end
    if mission==2 then
        local ui="m02/"..S.locale.."/"
        box("m02/departure",0,0,1920,1080)
        if not free or S.locale~="zh" then
            box(ui..(free and "head" or "campaignHead"),267,51,1050,103)
        end
        if S.locale~="zh" then
            box(ui.."title",179,196,910,103)
            box(ui.."goal",179,567,910,95)
        end
        if level~=2 or S.locale~="zh" then box("m01/"..S.locale.."/sortie_level"..level,309,90,360,30) end
        box(false,1592,978,210,59,Colour(8,7,27,255))
        box("ui/"..S.locale.."/accept",1270,976,530,60)
        return
    end
    box("m01/departure_card",0,0,1920,1080)
    local lang=S.locale
    local ui="m01/"..lang.."/sortie_"
    -- Keep the original campaign/normal card untouched in Chinese.
    if free or lang~="zh" then
        box(ui..(free and "mode1" or "mode0"),292,60,275,30)
    end
    if level~=2 or lang~="zh" then box(ui.."level"..level,309,90,360,30) end
    if lang~="zh" then
        box(ui.."head",324,119,720,32)
        box(ui.."title",179,196,910,103)
    end
    -- Cover the captured controller prompt with the live mouse legend.
    box(false,1592,978,210,59,Colour(8,7,27,255))
    box("ui/"..lang.."/accept",1270,976,530,60)
    if level==6 or lang~="zh" then
        box(ui..(level==6 and "practice" or "goal"),179,567,910,95)
    end
end
AC6Departure=Departure
