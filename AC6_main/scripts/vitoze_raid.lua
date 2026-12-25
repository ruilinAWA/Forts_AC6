-- Mission 02, Vitoze air defence. North-up 516 px operational chart.
-- Reserve objectives, never actors: no contact, seeker or gun can see a
-- reinforcement until its scheduled entry on the simulation clock.
local R={}
local sqrt,max,min=math.sqrt,math.max,math.min
local V=AC6Vitoze
local function position(u,v)
    local map=V.overview
    return map.x+(u-258)*map.span/516,map.z+(258-v)*map.span/516
end
-- Source marker centres, relative headings (east/north), heights in metres.
local opening={
    {"b52",188,209, .69,-.72,3850},
    {"mir",247,255,-.06,-1,2280},
    {"f4e",180,193, .68,-.74,3530},
    {"mir",305,195,-.42,-.91,2930},
    {"f4e",265,145,-.38,-.92,3890},
    {"mir",269,160,-.14,-.99,3610},
}
-- Routes follow the revised survey grid. Speeds, separation, ordnance
-- and turn radii are physical units.
local routeScale=AC6Brillante.scale/32
local bomberSpeed=220
-- The chart shows four TGT groups. The east pair appears first, then
-- contacts on both the north and west approaches. The northern group
-- closes up in two sections. The split of the 22 fighters is estimated.
-- Each row: group, chart x/y, bombers, escorts, destination x/z, altitude.
local raids={
    {at=108, {2,327,200,2,4,-5700,13900,3980}},
    {at=140, {3,273,113,4,0,-3960, 9600,4240},
             {4,165,238,2,3, 1200,11200,3680}},
    {at=172, {3,270,123,1,5,-3650, 9620,4110}},
    -- Two Mirages previously held in this estimated reserve fly the
    -- opening strike. The complete mission still has 22 fighters.
    {at=252, {4,184,209,0,1,-2000, 8600,3400,"f4e"},
             {2,316,187,0,2,-4600,11300,3250}}
}

local function add(s,model,x,y,z,dx,dz,ax,az,group,slot)
    local bomber=model=="b52"
    local speed=bomber and bomberSpeed or 240
    local k=speed/sqrt(dx*dx+dz*dz)
    local id=#s.targets+1
    local hp=bomber and 4 or 3
    local o={id=id,model=model,raidPlane=true,kind="air",required=bomber,health=hp,maxHealth=hp,
        x=x,y=y,z=z,vx=dx*k,vy=0,vz=dz*k,ax=ax,az=az,homeY=y,
        slot=slot,formation=group,unmarked=false,nextShot=s.tick+600+id*21}
    if not bomber then o.role="escort" end
    s.targets[id]=o
    return o
end

-- Two non-objective Mirages approach the southern transmitter from
-- the NNW. Keep the ingress vector until each pilot has released.
-- Enter inside the recalibrated scope and reach the normal MSSL
-- release envelope at 19 s. Cruise and weapon speeds are unchanged.
local attackSpeed=115
local function scramble(s,station)
    local dx,dz=.25,-sqrt(1-.25^2)
    for i=1,2 do
        local side=i==1 and -1 or 1
        local back,offset=4170+(i-1)*40,side*160
        local x=station.x-dx*back-dz*offset
        local z=station.z-dz*back+dx*offset
        local o=add(s,"mir",x,1200+80*(i-1),z,dx,dz,side*4600,8500,0,i)
        o.vx,o.vz=dx*attackSpeed,dz*attackSpeed
        -- The longer MSSL reach must not advance the scripted attack run.
        o.nextShot=19*120+(i-1)*30
        o.strike=station.id
        o.wingSide=side
    end
end

function R.deploy(s)
    s.raid,s.wave=1,0
    local total=1
    for _,event in ipairs(raids) do
        for _,row in ipairs(event) do total=total+row[4] end
    end
    s.remaining,s.objectives=total,total
    for i,row in ipairs(opening) do
        local x,z=position(row[2],row[3])
        local o=add(s,row[1],x,row[6],z,row[4],row[5],-1740*routeScale,11000*routeScale,1,i)
        if i==3 then o.escort=1 end
        if i==2 then o.ax,o.az=-2900*routeScale,6400*routeScale end
    end
    scramble(s,s.stations[1])
end

local function arrive(s,row)
    local x,z=position(row[2],row[3])
    local ax,az=row[6]*routeScale,row[7]*routeScale
    local dx,dz=ax-x,az-z
    local k=1/sqrt(dx*dx+dz*dz)
    local first=#s.targets+1
    for i=1,row[4]+row[5] do
        local bomber=i<=row[4]
        local m=bomber and i-1 or i-row[4]
        local side=m==0 and 0 or m%2==1 and -1 or 1
        local lateral=side*(bomber and 395 or 825+math.floor((m-1)/2)*470)
        local trail=bomber and m*215 or (m<=2 and -625 or 820)
        local px=x+(dz*lateral-dx*trail)*k
        local pz=z-(dx*lateral+dz*trail)*k
        local model=bomber and "b52" or row[9] or ((m+row[1])%2==0 and "f4e" or "mir")
        local o=add(s,model,px,row[8]+side*90-(bomber and 0 or 325),pz,dx,dz,
            ax+dz*lateral*k,az-dx*lateral*k,row[1],i)
        if not bomber and row[4]>0 then o.escort=first+(m-1)%row[4] o.offset=lateral end
    end
end

-- Turn onto a holding orbit after the inbound leg. A moving waypoint
-- gives a continuous bank instead of reversing the aircraft on arrival.
local function orbit(o,fly,x,z,altitude,speed,radius)
    local dx,dz=x-o.x,z-o.z
    local d=max(1,sqrt(dx*dx+dz*dz))
    if d<radius*1.65 then
        local side=o.formation%2==0 and 1 or -1
        local radial=(d-radius)/radius
        dx,dz=radial*dx+side*dz,radial*dz-side*dx
    end
    fly(o,dx,altitude-o.y,dz,speed,.24)
end

-- Keep fighter AI on this map. No reference to the capital's sectors,
-- ships, relief spawns, friendly bases or scripted retreat.
function R.step(s,p,scene,fly,intercept,evade,fire)
    local event=raids[s.raid]
    local arrival=event and s.tick>=event.at*120
    if arrival then
        for _,row in ipairs(event) do arrive(s,row) end
        s.wave,s.raid,s.scan=s.raid,s.raid+1,0
    end
    if s.tick%60==1 or arrival then
        local lead,second
        for _,o in ipairs(s.targets) do
            if not o.required and not o.strike and o.health>0 then
                local d=(o.x-p.x)^2+(o.y-p.y)^2+(o.z-p.z)^2
                o.range=d*(o.attack and .72 or 1)
                o.attack=false
                if not p.runway and not p.rotation and d<7800^2 then
                    if not lead or o.range<lead.range then second,lead=lead,o
                    elseif not second or o.range<second.range then second=o end
                end
            end
        end
        if lead then lead.attack=true end
        if second then second.attack=true end
    end
    for _,o in ipairs(s.targets) do
        if o.health>0 then
            local site=o.strike and s.friends[o.strike]
            if site and site.health>0 then
                fly(o,o.vx,o.homeY-o.y,o.vz,attackSpeed)
                -- The normal AI launch cone, terrain test, seeker and
                -- impact decide the outcome, even with Garuda on the strip.
                if fire(o,site,s,scene,false,false) then
                    o.strike=nil
                    o.homeY=1780+o.slot*115
                end
            elseif o.required then
                orbit(o,fly,o.ax,o.az,o.homeY,bomberSpeed,2300)
            elseif site then
                o.strike=nil
            elseif V.clearance(o.x,o.z)<1350 then
                fly(o,o.ax-o.x,o.homeY-o.y,o.az-o.z,282,.54)
            elseif not evade(o,s,p) then
                if o.attack then
                    o.attackTime=s.tick/120
                    intercept(o,p)
                    fire(o,p,s,scene,false,true)
                else
                    local lead=o.escort and s.targets[o.escort]
                    if lead and lead.health>0 then
                        local side=o.offset or -820
                        local dx=lead.x-o.x+(side*lead.vz+410*lead.vx)/bomberSpeed
                        local dz=lead.z-o.z+(-side*lead.vx+410*lead.vz)/bomberSpeed
                        local along=(dx*lead.vx+dz*lead.vz)/bomberSpeed
                        local speed=max(45,min(330,bomberSpeed+along*.18))
                        fly(o,dx+lead.vx*6,lead.y-265-o.y,dz+lead.vz*6,speed)
                    else orbit(o,fly,o.ax,o.az,o.homeY,238,2350+o.slot*150) end
                end
            end
            if o.y<3300 and (s.tick+o.id)%24==0 then
                local x,z=o.x+o.vx*.5,o.z+o.vz*.5
                o.floor=3500*(1-scene.shot(x,3500,z,0,-3500,0))+240
            end
            if o.floor and o.y<o.floor then o.y,o.vy=o.floor,max(0,o.vy) end
        end
    end
end

function R.finish(s,p)
    if s.finale then return end
    AC6Finale.finishReplay(p)
    s.raid=#raids+1
    local ticks=math.ceil((AC6RadioClips.vhome.length+1.5)*120)
    s.finale={phase="egress",vitoze=true,time=0,zones={},exitLeft=ticks,exitTicks=ticks,
        score=p.score+2000,bonus=2000,endTick=s.tick,damage=p.damage}
    s.targets,s.airMissiles,s.enemyMissiles,s.queue,s.shots={},{},{},{},{}
    s.selected,s.salvo,s.candidates,s.scan=nil,{},{},0
    p.incoming=nil
end
AC6VitozeRaid=R
