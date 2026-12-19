-- M01. Local plot coordinates are measured on the first 516 px bay view.
-- Fixed blue ground returns move (+8,-8) in the second crop. Subtract that
-- shift before comparing tracks. The overview uses the original chart scale.
local M={centreX=3800,centreZ=-300,metresPerPixel=64,reveal=40,second=38}
local function localPoint(u,v)
    return M.centreX+(u-258)*M.metresPerPixel,M.centreZ+(258-v)*M.metresPerPixel
end
local function widePoint(u,v)
    return AC6Region.fromRadar(u+5,v-2)
end

function M.spawn(p)
    p.x,p.z=M.centreX,M.centreZ
    p.y=4740/p.altScale
    return math.rad(69)
end

-- Start and end of a patrol, height in scene units. Stacked symbols
-- have separate positions and heights. Endpoints use the later crop.
local strike={
    {156,207,173,200,1010},{162,210,181,203,1170},
    {405,176,335,178,1370},{409,226,375,251,950},
    {415,227,390,277,1090},{416,254,419,263,1260},
    {424,265,427,268,1410}
}
local cover={
    {31,210,65,211,1450},{94,231,152,215,860},
    {142,110,209,128,930},{167,99,226,201,1180},
    {169,123,240,221,1040},{184,90,245,183,1320},
    {201,102,271,193,1520},{176,179,158,259,790},
    {184,335,271,204,1350},{328,234,289,156,1050},
    {368,57,398,142,1600},{420,198,404,294,970},
    {441,203,416,279,1080},{444,5,390,10,1730}
}
local outer={
    {142,72,189,144,2110},{354,71,310,144,2210},
    {335,168,330,203,1820},{305,189,270,194,1880},
    {321,186,289,192,1920},{458,183,411,197,2010}
}
-- Symbols that overlap on the wide plot represent flights of four.
-- Time to pass over the bay, then fly a shorter patrol in the combat area.
local inbound={[1]={1,98},[2]={2,98},[6]={3,158}}
-- Lateral and trailing offsets, then relative height.
local wing={{0,0,0},{-245,185,45},{245,185,-45},{0,375,85}}
-- These local contacts also exist at time zero, without HUD designations.
local arrivals={
    {136,192,185,196,1280,true},{276,164,276,210,1480,true},
    {288,169,282,212,1610,true},{307,12,340,17,1790},
    {490,18,514,35,1700},{197,160,225,205,870}
}
local patrol={
    {234,247,224,199,820},{249,206,267,164,1160},
    {264,236,263,239,780},{239,218,233,172,1010},
    {255,195,228,154,1350},{249,222,300,220,960}
}
local bases={
    {73,216},{83,211},{80,224},{174,210},{182,217},
    {197,157},{206,150},{204,130},{214,137},{201,188},
    {298,99},{306,83},{316,84},{320,105},{329,186},{335,181},
    {356,279},{376,256},{418,270},{432,198},{435,177},{455,176},{456,187}
}
local fleet={{230,210},{236,217},{242,208},{250,219},{257,213},{245,228},{255,229}}
local function aircraft(row,wide)
    local project=wide and widePoint or localPoint
    local x,z=project(row[1],row[2])
    local u,v=project(row[3]-(wide and 1 or 8),row[4]+(wide and 2 or 8))
    local duration=M.second
    return {x=x,y=row[5],z=z,vx=(u-x)/duration,vz=(v-z)/duration,
        period=duration*120,turn=M.second*120,health=3,kind="air"}
end

function M.deploy(p,s,previous)
    s.tick=previous and previous.tick or 0
    s.wave=previous and previous.wave or 0
    s.revealTick=M.reveal*120
    local function add(o,required,late)
        o.required=required or false
        o.model=o.model or (o.required and "b52" or "mir")
        o.maxHealth=o.model=="b52" and 4 or 3
        o.health=o.maxHealth
        o.id=#s.targets+1
        o.unmarked=late and s.tick<s.revealTick
        local old=previous and previous.targets[o.id]
        if old then
            o.x,o.z,o.vx,o.vz,o.turn=old.x,old.z,old.vx,old.vz,old.turn
            o.health=old.health
            o.y=old.y
        end
        if o.required then
            s.objectives=s.objectives+1
            if o.health>0 then s.remaining=s.remaining+1 end
        end
        s.targets[o.id]=o
    end
    for _,row in ipairs(strike) do add(aircraft(row,false),true,false) end
    for _,row in ipairs(cover) do add(aircraft(row,false),false,false) end
    for i,row in ipairs(outer) do
        local route=inbound[i]
        if route then
            for j,offset in ipairs(wing) do
                local o=aircraft(row,true)
                local speed=math.sqrt(o.vx^2+o.vz^2)
                local dx,dz=o.vx/speed,o.vz/speed
                o.x=o.x+offset[1]*dz-offset[2]*dx
                o.z=o.z-offset[1]*dx-offset[2]*dz
                o.y=o.y+offset[3]
                o.flight,o.member=route[1],j
                o.turn,o.period=route[2]*120,24*120
                add(o,false,true)
            end
        else add(aircraft(row,true),false,false) end
    end
    for _,row in ipairs(arrivals) do add(aircraft(row,false),row[6],true) end
    for i,row in ipairs(patrol) do
        local o=aircraft(row,false)
        local old=previous and previous.friends[i]
        if old then o.x,o.z,o.vx,o.vz,o.turn=old.x,old.z,old.vx,old.vz,old.turn end
        s.friends[i]=o
    end
    for _,points in ipairs({fleet,bases}) do
        for _,pt in ipairs(points) do
            local x,z=localPoint(pt[1],pt[2])
            local land=AC6Bay.isLand(x,z)
            s.friends[#s.friends+1]={x=x,y=land and 12 or 6,z=z,health=1,
                kind=land and "base" or "ship"}
        end
    end
    -- Tie each helicopter pair to a real blue ground contact. Do not
    -- resurrect a destroyed objective or reset its damage on pilot death.
    for index,site in ipairs({AC6Sites.airport,AC6Sites.capitol,AC6Sites.radio}) do
        local best,base
        for id,f in ipairs(s.friends) do
            local d=(site.x-f.x)^2+(site.z-f.z)^2
            if f.kind=="base" and (not best or d<best) then best,base=d,id end
        end
        local g=s.friends[base]
        g.health=previous and previous.friends[base].health or 30
        g.site=index
        g.x,g.z=site.x,site.z+(site.apron or 0)
        for side=0,1 do
            local phase=side*math.pi+index*.7
            local o={model="uh9",kind="air",base=base,phase=phase,site=index,
                offset=index*87+side*480,ax=g.x,az=g.z,y=165+side*54}
            M.move(o,s.tick)
            add(o,true,false)
        end
    end
    if previous then
        -- Rebuild only the waves already earned, with their original IDs.
        for id=#s.targets+1,#previous.targets do
            local old=previous.targets[id]
            add({model=old.model,kind="air",period=old.period,wave=old.wave,member=old.member},true,false)
        end
    end
end

local reinforcements={"f18","rafale"}
function M.nextWave(p,s)
    if not s.wave or not reinforcements[s.wave+1] then return false end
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
            wave=s.wave,member=j,id=id,x=x+v[1]*dz-v[2]*dx,z=z-v[1]*dx-v[2]*dz,
            y=1650+410*s.wave+v[3],vx=dx*230,vz=dz*230,
            period=120*62,turn=s.tick+120*62,maxHealth=3,health=3}
    end
    s.remaining,s.objectives=4,s.objectives+4
    s.scan=0
    return true
end

function M.move(o,tick)
    if o.model=="uh9" then
        local phase=o.phase+tick*.12/120
        local a,b=math.sin(phase),math.cos(phase)
        o.x,o.z=o.ax+380*a,o.az+290*b
        o.vx,o.vz=45.6*b,-34.8*a
        return
    end
    if o.turn and tick>o.turn then
        o.vx,o.vz=-o.vx,-o.vz
        o.turn=o.turn+o.period
    end
    o.x,o.z=o.x+o.vx/120,o.z+o.vz/120
end
-- The UH-9 ground attack is currently the only hostile missile source.
-- Keep the actual shot alive independently of the launcher and camera.
function M.attack(o,s,scene)
    if (s.tick-o.offset)%960~=0 then return end
    local g=s.friends[o.base]
    if not g or g.health<=0 then return end
    local dx,dy,dz=g.x-o.x,g.y-o.y,g.z-o.z
    local q=scene.shot(o.x,o.y,o.z,dx,dy,dz)
    if q<=0 then return end
    s.enemyMissiles[#s.enemyMissiles+1]={
        x=o.x,y=o.y,z=o.z,ox=o.x,oy=o.y,oz=o.z,
        dx=dx*q,dy=dy*q,dz=dz*q,start=s.tick,duration=64,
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
