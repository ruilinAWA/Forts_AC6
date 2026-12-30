-- The log belongs to this Forts game. Only scalar values and small tables
-- go into the save, never a reference to a target, pilot, control or replay.
local G={}
local floor,min,max=math.floor,math.min,math.max
local function empty()
    return {ticks=0,sorties=0,reached=1,missions={},
        kills={air=0,ground=0,team=0,wingAir=0,wingGround=0,types={[0]=0,0,0,0}}}
end
G.log=empty()
function G.load(fresh)
    if AC6Coop.active then return end
    data=data or {}
    G.log=not fresh and data.ac6Gallery or empty()
    data.ac6Gallery=G.log
end

function G.reach(id)
    if id and id>=1 and id<=4 then G.log.reached=max(G.log.reached,id) end
end
function G.launch(p,plane)
    local log=G.log
    log.sorties=log.sorties+1
    G.reach(p.mission or AC6Menu.mission)
    p.weapons.aircraftCode=plane.code
end

-- Only the lethal event has a credit. Shamrock is included once in the
-- friendly share and is also broken out separately from other allies.
function G.kill(o,source,kind,combo)
    local k=G.log.kills
    local air=o.kind=="air"
    if source=="ally" or source=="wing" then
        k.team=k.team+1
        if source~="wing" then return end
        if air then k.wingAir=k.wingAir+1 else k.wingGround=k.wingGround+1 end
    else
        if air then k.air=k.air+1 else k.ground=k.ground+1 end
        local slot=combo and 3 or kind
        if k.types[slot] then k.types[slot]=k.types[slot]+1 end
    end
end

-- A retry can replace a report only after another successful completion.
function G.report(id,p,f,report)
    if AC6Coop.active then return end
    if id==4 and not AC6Menu.free and not p.practice then AC6Hangar.unlockForMission(id) end
    G.reach(id)
    local s=p.weapons
    local wing=s.wingman and s.friends[s.wingman]
    local survived=f.wing
    if survived==nil and wing and wing.health then survived=wing.health>0 end
    local a=report.stats
    local record={level=s.level or AC6Menu.activeLevel or AC6Menu.level,
        aircraft=s.aircraftCode or AC6Hangar.planes[AC6Menu.plane or 1].code,
        score=f.score,ticks=f.endTick,grade=report.grade,damage=report.damage,wing=survived,
        share=a.share,weapons={},ranks={}}
    for i=0,3 do record.weapons[i]=a.weapons[i] end
    -- Only Sipli awards COMBO. On a completed earlier mission with player
    -- kills the share is known to be zero, distinct from a missing record.
    if not f.sipli and a.own>0 then record.weapons[3]=0 end
    if report.ranks then
        for i=1,4 do record.ranks[i]=report.ranks[i] end
    end
    G.log.missions[id]=record
end

-- Use the same rounding as the per-mission debrief, including its split
-- between mixed-weapon finishes and single-weapon kills.
function G.totals()
    local k=G.log.kills
    local own=k.air+k.ground
    local all=own+k.team
    local weapons=AC6Debrief.weaponShares({own=own,types=k.types},true)
    return all>0 and floor(100*own/all+.5) or nil,weapons
end
function G.count() return max(1,min(4,G.log.reached)) end
function G.clock(ticks,hours)
    if not ticks then return "--:--" end
    local sec=floor(ticks/120)
    if hours then return string.format("%02d:%02d:%02d",floor(sec/3600),floor(sec/60)%60,sec%60) end
    return string.format("%02d:%02d",floor(sec/60),sec%60)
end

local pale=Colour(165,168,185,255)
local steel=Colour(152,176,189,255)
local line=Colour(177,202,232,64)
local mapTone=Colour(240,237,220,255)
local function text(box,x,y,s,colour,right)
    local str=s~=nil and tostring(s) or "--"
    if right then x=x-#str*18 end -- only percentages use right alignment
    for i=1,#str do
        local ch=string.byte(str,i)
        local advance=ch==58 and 9 or 18
        if ch~=32 then box("logbook/g"..ch,x-2+(advance-18)*.5,y-16,20,32,colour) end
        x=x+advance
    end
    return x
end
local function pct(box,x,y,n,colour,right)
    text(box,x,y,n and n.."%" or "--",colour,right)
end
local function results(box,dir)
    local log=G.log
    local k=log.kills
    box("logbook/sky",0,0,1920,1080)
    box(dir.."results",0,0,1920,1080)
    text(box,513,277,G.clock(log.ticks,true),pale)
    text(box,513,314,log.sorties,pale)
    local share,weapons=G.totals()
    pct(box,362,525,share,pale)
    pct(box,665,525,share and 100-share,pale)
    for i=0,3 do pct(box,362,562+i*37,weapons[i],pale) end
    local function tally(y,air,ground)
        local function row(dy,n)
            local average=log.sorties>0 and floor(n/log.sorties) or 0
            text(box,1183,y+dy,n.."/"..average,pale)
        end
        row(0,air+ground) row(37,air) row(74,ground)
    end
    tally(277,k.air,k.ground)
    tally(525,k.wingAir,k.wingGround)
end

local function battle(box,dir,r,markers)
    local count=G.count()
    r=max(1,min(count,r))
    local t=markers[r]
    box("logbook/map",0,0,1920,1080,mapTone)
    if count>=2 then box("logbook/route2",362,350,852,262) end
    if count>=3 then box("logbook/route3",350,406,116,132) end
    if count>=4 then box("logbook/route4",436,355,94,78) end
    box(false,t[1],0,1.5,1080,line)
    box(false,0,t[2],1920,1.5,line)
    box(dir.."battle",0,0,1920,1080)
    for i=1,count do
        local m=markers[i]
        box(i==r and "logbook/here" or "logbook/stop",m[1]-12,m[2]-12,24,24)
        box("logbook/"..(i==r and "pick" or "slot")..i,189+(i-1)*52.5,317,68,52)
    end
    box(dir.."title"..r,202,172,1460,100)
    box(dir.."caption"..r,200,831,1520,56)
    local a=G.log.missions[r] or {}
    if a.level then box(dir.."level"..a.level,203,597,298,40)
    else text(box,207,617,nil,steel) end
    local x=text(box,207,697,a.score,steel)
    if a.score then box(dir.."points",x+13,678,120,40) end
    text(box,207,780,G.clock(a.ticks),steel)
    text(box,651,617,a.grade,steel)
    if a.ranks and a.ranks[4] then
        box(dir.."ops",514,637,428,184)
        for i=1,4 do text(box,764,617+41*i,a.ranks[i],steel) end
    end
    text(box,975,615,a.aircraft and string.upper(a.aircraft),steel)
    pct(box,975,698,a.damage and floor(a.damage+.5),steel)
    if a.wing~=nil then box(dir..(a.wing and "alive" or "lost"),972,761,322,40)
    else text(box,975,780,nil,steel) end
    pct(box,1589,615,a.share and 100-a.share,steel,true)
    pct(box,1589,652,a.share,steel,true)
    for i=0,3 do pct(box,1589,696+i*37,a.weapons and a.weapons[i],steel,true) end
end
function G.draw(box,page,row,markers)
    local dir="logbook/"..AC6Settings.locale.."/"
    if page=="results" then results(box,dir) else battle(box,dir,row,markers) end
end
AC6Gallery=G
