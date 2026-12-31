-- Point defence. Short, unguided strings of tracers are simulated once
-- per world. A round refers to an aircraft by ID, never to a HUD or camera.
local A={}
local min,max,sqrt,floor=math.min,math.max,math.sqrt,math.floor
local range={aamg=1650,gun=1800,aaa=1900,gunpost=1850,flak=1980}
local function active(o)
    return o and o.kind=="air" and o.model~="abn" and o.health>0 and not o.hold and not o.unmarked and not o.reserve
end
local function pilot(p,tick)
    return p and not p.inMenu and not p.service and (p.damage or 0)<100
        and not p.runway and (not p.rejoin or p.rejoin<=tick)
end
local function distance(o,y,t)
    return (t.x-o.x)^2+(t.y-y)^2+(t.z-o.z)^2
end
local function clear(o,y,t,scene)
    return scene.shot(o.x,y,o.z,t.x-o.x,t.y-y,t.z-o.z)>=1
end
local function acquire(o,y,reach,list,p,tick,scene)
    local best,d=nil,reach*reach
    if pilot(p,tick) and distance(o,y,p)<d and clear(o,y,p,scene) then return p end
    for i=1,#list do
        local t=list[i]
        if active(t) then
            local q=distance(o,y,t)
            if q<d and clear(o,y,t,scene) then best,d=t,q end
        end
    end
    return best
end

-- Local, reproducible dispersion. Never advance the mission RNG and never
-- steer a live round. The whole line is clipped against static scenery once.
local function fire(s,o,y,t,ally,player,scene)
    local x,z=o.x,o.z
    local dx,dy,dz=t.x-x,t.y-y,t.z-z
    local d=sqrt(dx*dx+dy*dy+dz*dz)
    local flat=sqrt(dx*dx+dz*dz)
    if flat>.01 then o.headingX,o.headingZ=dx/flat,dz/flat end
    local vx,vy,vz=t.vx or 0,t.vy or 0,t.vz or 0
    if player then
        local speed=t.speed*AC6Flight.speedScale
        vx,vy,vz=(t.trackX or t.fx)*speed,(t.trackY or t.fy)*speed,(t.trackZ or t.fz)*speed
    end
    local seed=(s.tick*997+o.id*6131+(ally and 3109 or 0))%2147483647
    local u=seed*48271%2147483647
    local v=u*48271%2147483647
    local w=v*48271%2147483647
    local spread=22+d*.065
    local lead=d/900
    dx=dx+vx*lead+spread*(u/1073741824-1)
    dy=dy+vy*lead+spread*(v/1073741824-1)
    dz=dz+vz*lead+spread*(w/1073741824-1)
    -- Keep misses flying briefly past the original aim point.
    local travel=max(1,sqrt(dx*dx+dy*dy+dz*dz))
    local stretch=1+min(.5,210/travel)
    local stop=scene.shot(x,y,z,dx*stretch,dy*stretch,dz*stretch)
    local ticks=max(1,travel*120/900)
    local list=s.aaFire
    if not list then list={} s.aaFire=list end
    list[#list+1]={aa=true,source=o.id,ally=ally,player=player,target=t.id,
        x=x,y=y,z=z,dx=dx/ticks,dy=dy/ticks,dz=dz/ticks,left=stop*stretch*ticks}
end

local function battery(s,guns,other,p,ally,scene)
    for i=1,#guns do
        local o=guns[i]
        local reach=range[o.model]
        if reach and o.health>0 and not o.hold and not o.unmarked and not o.reserve
           and s.tick>=(o.aaNext or 4*(o.id%9)) then
            local y=o.y+(o.model=="gunpost" and 10 or 1.5)
            local t=acquire(o,y,reach,other,p,s.tick,scene)
            if t then
                fire(s,o,y,t,ally,t==p,scene)
                local left=(o.aaLeft or 6)-1
                o.aaLeft=left>0 and left or nil
                -- Half the autonomous firing frequency for allied batteries.
                -- Neither side consumes the pilot's support or SAM cooldowns.
                local cycle=(360+12*(o.id%9))*(ally and 2 or 1)
                o.aaNext=s.tick+(left>0 and 12 or cycle-60)
            else
                o.aaLeft,o.aaNext=nil,s.tick+36
            end
        end
    end
end

function A.step(s,scene,p,room,impact)
    local ops=s.sipli
    if s.finale or ops and ops.regroup then s.aaFire=nil return end
    if s.tick%4==0 then
        battery(s,s.friends,s.targets,nil,true,scene)
        if ops then battery(s,s.targets,s.friends,p,false,scene) end
    end
    local list=s.aaFire
    if not list then return end
    for i=#list,1,-1 do
        local a=list[i]
        local f=min(1,a.left)
        a.x,a.y,a.z=a.x+a.dx*f,a.y+a.dy*f,a.z+a.dz*f
        a.left=a.left-1
        local t
        if a.player then
            if pilot(p,s.tick) then t=p end
        else
            local o=(a.ally and s.targets or s.friends)[a.target]
            if active(o) then t=o end
        end
        -- Test the live aircraft, not its old aim point. A ridge completely
        -- shields it, even within the game's forgiving contact radius.
        if t and distance(a,a.y,t)<(a.player and 12^2 or 8^2) and clear(a,a.y,t,scene) then
            impact(s,p,room,t,a)
            a.left=0
        end
        if a.left<=0 then list[i]=list[#list] list[#list]=nil end
    end
end
AC6AntiAir=A
