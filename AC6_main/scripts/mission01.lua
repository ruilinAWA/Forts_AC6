-- M01. The briefing symbols and its backdrop have different scales.
-- The player's spawn is the centre of the opening tactical radar.
local M={centreX=3800,centreZ=-300,metresPerPixel=64,reveal=40,second=38}
local function localPoint(u,v)
    return M.centreX+(u-258)*M.metresPerPixel,M.centreZ+(258-v)*M.metresPerPixel
end
-- Isotropic least-squares fit from five stationary clusters (airport,
-- west bank, north, east bank and fleet) to the opening 516px local plot.
function M.fromBrief(u,v)
    return localPoint(278.275+(u-293.5)*1.52736,260.103+(v-310.5)*1.52736)
end
local function widePoint(u,v)
    return AC6Region.fromOverview(u,v-5)
end

function M.spawn(p)
    p.x,p.z=M.centreX,M.centreZ
    p.y=4740/p.altScale
    return math.rad(69)
end

-- One contact per symbol. Heights and patrol speeds are scenario parameters.
-- The straight inbound legs end over the defended districts, inside the AO.
local raids={
    -- u, v, aircraft, altitude, ground contact
    {522,87,"b52",2640,7},{566,267,"b52",2350,11},{459,300,"b52",2130,9},
    {405,138,"ac130",1910,6},{438,135,"ac130",2030,7},
    {461,142,"ac130",1860,8},{470,119,"ac130",2160,10},
    {328,199,"ah64",910,7},{405,275,"ah64",810,12}
}
-- Air patrols defend their own sector. Only the bay flight hunts the lead.
local fighters={
    {254,212,"f4e",1560,"west"}, {266,222,"mir",1780,"west"},
    {323,185,"mir",1860,"north"},{342,190,"f4e",1620,"north"},
    {400,264,"mir",1780,"east"},{408,288,"f4e",1500,"east"},
    {306,300,"f16",1490,"bay",1},{292,285,"f4e",1650,"bay",2},{269,286,"mir",1340,"bay",3}
}
local patrol={
    {240,235,"f16",1540,"west"},{289,209,"f18",1690,"north"},
    {391,290,"f18",1640,"east"},{281,295,"f16",1300,"bay"}
}
-- Fixed contacts use the actual local plot, including the four boats.
local bases={
    {73,216,"aamg","west"},{83,211,"sam","west"},{80,224,"aaa","west"},
    {197,157,"aamg","west"},{214,137,"sam","west"},
    {298,99,"sam","north"},{306,83,"tank","north"},{320,105,"aamg","north"},
    {432,198,"aamg","east"},{435,177,"sam","east"},{455,176,"tank","east"},{456,187,"tank","east"}
}
local fleet={{230,210,"destroyer"},{242,208,"cruiser"},{250,219,"aegis"},{255,229,"gunboat"}}
local outer={
    {142,72,189,144,2110},{354,71,310,144,2210},{458,183,411,197,2010}
}
-- Symbols that overlap on the wide plot represent flights of four.
-- Time to pass over the bay, then fly a shorter patrol in the combat area.
local inbound={[1]={1,98},[2]={2,98},[3]={3,158}}
-- Lateral and trailing offsets, then relative height.
local wing={{0,0,0},{-245,185,45},{245,185,-45},{0,375,85}}
-- These local contacts also exist at time zero, without HUD designations.
local arrivals={
    {136,192,185,196,1280,true},{276,164,276,210,1480,true},
    {288,169,282,212,1610,true},{307,12,340,17,1790},
    {490,18,514,35,1700},{197,160,225,205,870}
}
local function aircraft(row,wide)
    local project=wide and widePoint or localPoint
    local x,z=project(row[1],row[2])
    local u,v=project(row[3]-(wide and 1 or 8),row[4]+(wide and 2 or 8))
    local duration=M.second
    return {x=x,y=row[5],z=z,vx=(u-x)/duration,vz=(v-z)/duration,
        period=duration*120,turn=M.second*120,health=3,kind="air"}
end

local function fighter(row,side)
    local x,z=M.fromBrief(row[1],row[2])
    return {kind="air",model=row[3],x=x,y=row[4],z=z,vx=side*215,vy=0,vz=0,
        homeX=x,homeY=row[4],homeZ=z,sector=row[5],role="guard",health=6}
end

local function deployAllies(s)
    for i,row in ipairs(patrol) do
        local f=fighter(row,1)
        f.id=i
        s.friends[i]=f
    end
    local function station(row,ship)
        local x,z=localPoint(row[1],row[2])
        local y=ship and 6 or 12+1200*(1-AC6Bay.shot(x,1200,z,0,-1200,0))
        local id=#s.friends+1
        s.friends[id]={id=id,model=row[3],x=x,y=y,z=z,health=30,area=row[4] or "bay",
            kind=ship and "ship" or "base"}
    end
    for _,row in ipairs(bases) do station(row,false) end
    for _,row in ipairs(fleet) do station(row,true) end
    -- Reinforce each sector without changing the IDs of ship and base targets.
    for _,row in ipairs(patrol) do
        for j=-1,1,2 do
            local f=fighter(row,1)
            f.id=#s.friends+1
            f.x,f.y,f.z=f.x-520+j*95,f.y+j*90,f.z+j*405
            f.homeX,f.homeY,f.homeZ=f.x,f.y,f.z
            f.nextShot=1200+f.id*17
            s.friends[f.id]=f
        end
    end
end

local function raider(row,s,i)
    local x,z=M.fromBrief(row[1],row[2])
    local base=#patrol+row[5]
    local g=s.friends[base]
    local dx,dz=g.x-x,g.z-z
    local speed=row[3]=="b52" and 226 or 174
    local distance=math.sqrt(dx*dx+dz*dz)
    local t=distance/speed
    local o={kind="air",model=row[3],base=base,ax=g.x,az=g.z,area=g.area,
        x=x,y=row[4],z=z,offset=i*87,vx=dx/t,vz=dz/t}
    if o.model=="ah64" then
        o.phase=math.atan2(-dx,-dz)
        o.radius=distance
        o.rate=54/o.radius
        M.move(o,0)
    else
        -- Fly through the station and bank into a continuous attack orbit.
        local bank=(i%2==0 and 1 or -1)*speed/(120*(o.model=="b52" and 1920 or 1400))
        o.turn=math.floor(t*120)
        o.sine,o.cosine=math.sin(bank),math.cos(bank)
    end
    return o
end

function M.deploy(p,s,previous,shared)
    s.tick=previous and previous.tick or 0
    s.wave=previous and previous.wave or 0
    s.revealTick=M.reveal*120
    if previous then
        -- A pilot respawn resets private seeker/rack state only. Keep
        -- surviving pilots, attack cooldowns and destroyed stations intact.
        s.wing,s.wingman=previous.wing,previous.wingman
        s.wingOrder,s.operation,s.support=previous.wingOrder,previous.operation,previous.support
        s.nextPass=previous.nextPass
        s.interceptor=previous.interceptor
        s.summary=previous.summary
        s.objectives,s.remaining=previous.objectives,previous.remaining
        for _,name in ipairs({"friends","targets"}) do
            for i,old in ipairs(previous[name]) do
                local o={}
                for key,value in pairs(old) do o[key]=value end
                o.since,o.locked,o.secondary,o.seen,o.candidateTick=nil,nil,nil,nil,nil
                o.visible,o.physical=nil,nil
                s[name][i]=o
            end
        end
        return
    end
    deployAllies(s)
    if not shared then AC6CombatAI.addWingman(p,s) end
    local function add(o,required,late)
        o.required=required or false
        o.model=o.model or (o.required and "b52" or "mir")
        o.maxHealth=(o.model=="b52" or o.model=="ac130") and 4 or 3
        o.health=o.maxHealth
        o.id=#s.targets+1
        o.unmarked=late or false
        if o.required then
            s.objectives=s.objectives+1
            s.remaining=s.remaining+1
        end
        s.targets[o.id]=o
    end
    for i,row in ipairs(raids) do add(raider(row,s,i),true) end
    s.interceptor="bay"
    for i,row in ipairs(fighters) do
        local o=fighter(row,-1)
        o.slot=row[6] or (i-1)%2+1
        if o.sector==s.interceptor then
            local x,z=M.centreX-o.x,M.centreZ-o.z
            local k=215/math.sqrt(x*x+z*z)
            o.vx,o.vz=k*x,k*z
        end
        add(o,false)
    end
    for i,row in ipairs(outer) do
        local route=inbound[i]
        for j,offset in ipairs(wing) do
            local o=aircraft(row,true)
            local speed=math.sqrt(o.vx^2+o.vz^2)
            local dx,dz=o.vx/speed,o.vz/speed
            o.x=o.x+offset[1]*dz-offset[2]*dx
            o.z=o.z-offset[1]*dx-offset[2]*dz
            o.y=o.y+offset[3]
            o.flight,o.member=route[1],j
            o.area=AC6Orders.sectors[o.flight]
            o.turn,o.period=route[2]*120,24*120
            add(o,false,true)
        end
    end
    local arrivalAreas={"west","bay","bay","north","east","west"}
    for i,row in ipairs(arrivals) do
        local o=aircraft(row,false)
        o.area=arrivalAreas[i]
        add(o,row[6],true)
    end
end

local reinforcements={"f18","rafale"}
-- Decide once, when the last of the original twelve TGT goes down.
-- The shared battlefield clock excludes menus and pauses in solo play.
M.reinforcementSeconds=240
function M.nextWave(p,s)
    if not s.wave or not reinforcements[s.wave+1] then return false end
    if s.wave==0 and s.tick>M.reinforcementSeconds*120 then return false end
    -- A friendly AI can finish an objective while all pilots are rejoining.
    p=p or {x=M.centreX,z=M.centreZ}
    s.wave=s.wave+1
    local east=s.wave==1 and 1 or -1
    local x=math.max(-18000,math.min(42000,p.x+east*8500))
    local z=math.max(-36000,math.min(24600,p.z+6900))
    local dx,dz=M.centreX-x,M.centreZ-z
    local length=math.sqrt(dx*dx+dz*dz)
    if length<2000 then dx,dz,length=-east,0,1 end
    dx,dz=dx/length,dz/length
    for j,v in ipairs(wing) do
        local id=#s.targets+1
        s.targets[id]={model=reinforcements[s.wave],kind="air",required=true,
            wave=s.wave,member=j,id=id,area=east>0 and "east" or "west",
            x=x+v[1]*dz-v[2]*dx,z=z-v[1]*dx-v[2]*dz,
            y=1650+410*s.wave+v[3],vx=dx*230,vz=dz*230,
            period=120*62,turn=s.tick+120*62,maxHealth=3,health=3}
    end
    s.remaining,s.objectives=4,s.objectives+4
    s.scan=0
    return true
end

function M.move(o,tick)
    if o.model=="ah64" then
        local phase=o.phase+tick*o.rate/120
        local a,b=math.sin(phase),math.cos(phase)
        o.x,o.z=o.ax+o.radius*a,o.az+o.radius*b
        o.vx,o.vz=54*b,-54*a
        return
    end
    if o.turn and tick>o.turn then
        if o.sine then
            o.vx,o.vz=o.vx*o.cosine-o.vz*o.sine,o.vx*o.sine+o.vz*o.cosine
        else
            o.vx,o.vz=-o.vx,-o.vz
            o.turn=o.turn+o.period
        end
    end
    o.x,o.z=o.x+o.vx/120,o.z+o.vz/120
end
-- Ground strikes use the same collision query as the pilot.
-- Keep the actual shot alive independently of the launcher and camera.
function M.attack(o,s,scene)
    if (s.tick-o.offset)%960~=0 then return end
    local g=s.friends[o.base]
    if not g or g.health<=0 then return end
    local dx,dy,dz=g.x-o.x,g.y-o.y,g.z-o.z
    if dx*dx+dz*dz>4500^2 then return end
    local q=scene.shot(o.x,o.y,o.z,dx,dy,dz)
    if q<=0 then return end
    s.enemyMissiles[#s.enemyMissiles+1]={
        x=o.x,y=o.y,z=o.z,ox=o.x,oy=o.y,oz=o.z,
        dx=dx*q,dy=dy*q,dz=dz*q,start=s.tick,duration=math.max(64,math.floor(math.sqrt(dx*dx+dy*dy+dz*dz)*q*.14)),
        target=q>=1 and g or nil,source=o}
end

function M.updateMissiles(s)
    local shots=s.enemyMissiles
    for i=#shots,1,-1 do
        local a=shots[i]
        local t=math.min(1,(s.tick-a.start)/a.duration)
        a.x,a.y,a.z=a.ox+a.dx*t,a.oy+a.dy*t,a.oz+a.dz*t
        if t>=1 then
            if a.target then a.target.health=math.max(0,a.target.health-1) end
            if #s.effects<10 then
                s.effects[#s.effects+1]={x=a.x,y=a.y,z=a.z,size=43,age=0}
            end
            shots[i]=shots[#shots]
            shots[#shots]=nil
        end
    end
end
AC6Mission=M
