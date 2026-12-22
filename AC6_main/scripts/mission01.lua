-- M01. The briefing symbols and its backdrop have different scales.
-- The player's spawn is the centre of the opening tactical radar.
local M={centreX=3800,centreZ=-300,metresPerPixel=64,reveal=30}
local function localPoint(u,v)
    return M.centreX+(u-258)*M.metresPerPixel,M.centreZ+(258-v)*M.metresPerPixel
end
-- Isotropic least-squares fit from five stationary clusters (airport,
-- west bank, north, east bank and fleet) to the opening 516px local plot.
function M.fromBrief(u,v)
    return localPoint(278.275+(u-293.5)*1.52736,260.103+(v-310.5)*1.52736)
end

function M.spawn(p)
    p.x,p.z=M.centreX,M.centreZ
    p.y=4740/p.altScale
    return math.rad(69)
end

-- North-up 516 px local chart. Several aircraft share each TGT ring.
-- Columns: course origin, type, height, defended site, formation.
local raids={
    {401,176,"b52",1850,10,1},
    {408,224,"b52",1650,9,2},{413,227,"b52",1760,9,2},
    {154,206,"ac130",1340,4,3},{160,211,"ac130",1470,4,3},
    {414,253,"ac130",1520,12,4},{420,259,"ac130",1620,12,4},
    {405,224,"ah64",910,9,5},{411,228,"ah64",810,12,5}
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
local bases={
    {73,216,"aamg","west"},{83,211,"sam","west"},{80,224,"aaa","west"},
    {197,157,"aamg","west"},{214,137,"sam","west"},
    {298,99,"sam","north"},{306,83,"tank","north"},{320,105,"aamg","north"},
    {432,198,"aamg","east"},{435,177,"sam","east"},{455,176,"tank","east"},{456,187,"tank","east"}
}
local fleet={{230,210,"destroyer"},{242,208,"cruiser"},{250,219,"aegis"},{255,229,"gunboat"}}
-- The late bomber pairs are already in flight. Back-project their
-- positions at 29:30 so the reveal itself causes no motion discontinuity.
local secondRaid={{198,231,"b52",1280,4,6},{292,187,"b52",1480,14,7},
                  {325,186,"b52",1610,16,8}}

local function fighter(row,side)
    local x,z=M.fromBrief(row[1],row[2])
    return {kind="air",model=row[3],x=x,y=row[4],z=z,vx=side*215,vy=0,vz=0,
        homeX=x,homeY=row[4],homeZ=z,sector=row[5],role="guard",health=6}
end

local function groundHeight(x,z)
    return 2000*(1-AC6Bay.shot(x,2000,z,0,-2000,0))
end
local function deployAllies(s)
    for i,row in ipairs(patrol) do
        local f=fighter(row,1)
        f.id,f.formation=i,i
        s.friends[i]=f
    end
    local function station(row,ship)
        local x,z=localPoint(row[1],row[2])
        local y=ship and 6 or 2+groundHeight(x,z)
        local id=#s.friends+1
        s.friends[id]={id=id,model=row[3],x=x,y=y,z=z,health=30,area=row[4] or "bay",
            kind=ship and "ship" or "base",formation=id}
    end
    for _,row in ipairs(bases) do station(row,false) end
    for _,row in ipairs(fleet) do station(row,true) end
    -- A single wingman for each sector lead. Keep station IDs unchanged.
    for sector,row in ipairs(patrol) do
        local f=fighter(row,1)
        f.id,f.formation=#s.friends+1,sector
        f.x,f.y,f.z=f.x-115,f.y-20,f.z-115
        f.homeX,f.homeY,f.homeZ=f.x,f.y,f.z
        f.nextShot=1200+f.id*17
        s.friends[f.id]=f
    end
    -- Complete the 12 batteries and 4 naval groups. Keep the chart anchor
    -- first so every raider and drop zone has a stable formation ID.
    for id=5,20 do
        local g=s.friends[id]
        local ship=g.kind=="ship"
        local size=ship and (id<=18 and 4 or 3) or (id<=10 and 10 or 9)
        for j=1,size-1 do
            local x,z
            for k=0,11 do
                local a=(j+id)*2.4+k*.524
                local r=ship and (200+j*74) or (65+j*22)
                x,z=g.x+r*math.cos(a),g.z+r*math.sin(a)
                if AC6Bay.isLand(x,z)~=ship then break end
            end
            local y=ship and 6 or 2+groundHeight(x,z)
            local n=#s.friends+1
            s.friends[n]={id=n,formation=id,section=id,area=g.area,kind=g.kind,
                model=g.model,x=x,y=y,z=z,health=ship and 15 or 6}
        end
    end
end

local function raider(row,s,i,late)
    local x,z=localPoint(row[1],row[2])
    local base=#patrol+row[5]
    local g=s.friends[base]
    local dx,dz=g.x-x,g.z-z
    local speed=row[3]=="b52" and 226 or 174
    local distance=math.sqrt(dx*dx+dz*dz)
    local t=distance/speed
    local o={kind="air",model=row[3],formation=row[6],base=base,ax=g.x,az=g.z,area=g.area,
        x=x,y=row[4],z=z,offset=i*87,vx=dx/t,vz=dz/t}
    if o.model=="ah64" then
        o.phase=math.atan2(-dx,-dz)
        o.radius=distance
        o.rate=54/o.radius
        M.move(o,0)
    else
        -- Fly through the station and bank into a continuous attack orbit.
        local bank=(i%2==0 and 1 or -1)*speed/(120*(o.model=="b52" and 1920 or 1400))
        if late then
            o.x,o.z=o.x-M.reveal*o.vx,o.z-M.reveal*o.vz
            t=t+M.reveal
        end
        o.turn=math.floor(t*120)
        o.sine,o.cosine=math.sin(bank),math.cos(bank)
    end
    return o
end

-- Coordinates on the north-up tactical sheet at 29:30. The aircraft
-- already fly these tracks before the reveal, without a position jump.
local function inbound(o,u,v)
    local x,z=localPoint(u,v)
    o.x,o.z=x-M.reveal*o.vx,z-M.reveal*o.vz
    return o
end

-- Two escorts south of the transports and three independent patrols
-- around the west bank and bay. No incoming columns from the south.
local function deployEscorts(add)
    for i,r in ipairs({{386,81},{380,106}}) do
        local o={kind="air",model="mir",area="north",formation=18,member=i,
            y=1700+i*90,vx=-26,vy=0,vz=-195,turn=100*120,period=48*120}
        add(inbound(o,r[1],r[2]),false,true)
    end
end
local pickets={
    -- Patrol centre, radius, signed speed, area
    {132,165,1430,185,"west"},{154,267,1800,-185,"west"},{226,125,1650,185,"north"}
}
local function deployPickets(add)
    for i,r in ipairs(pickets) do
        local x,z=localPoint(r[1],r[2])
        local radius,speed=r[3],r[4]
        local phase=i*2.4
        local dx,dz=math.cos(phase),math.sin(phase)
        local step=speed/(120*radius)
        add({kind="air",model=i==2 and "mir" or "f4e",area=r[5],formation=21+i,
            x=x+radius*dx,z=z+radius*dz,y=1320+i*160,vx=-speed*dz,vy=0,vz=speed*dx,
            member=1,patrol=true,turn=0,sine=math.sin(step),cosine=math.cos(step)},false)
    end
end

-- Three compact flights (3/3/2) above the northern plain and east bank.
-- Station, release time, reveal position, formation, lateral spacing.
local transports={
    {10,79,378,19,19,260},{10,82,385,16,19,-260},{11,85,391,20,19,260},
    {11,88,424,12,20,-260},{12,91,431,9,20,260},{12,94,437,13,20,-260},
    {14,98,500,12,21,285},{15,102,504,19,21,-285}
}
local function deployTransports(s,add)
    for i,r in ipairs(transports) do
        local g=s.friends[r[1]]
        local x,z=localPoint(r[3],r[4])
        local dx,dz=g.x-x,g.z-z
        local offset=r[6]/math.sqrt(dx*dx+dz*dz)
        -- Pass abeam of the station eight seconds after the drop.
        local duration=r[2]+8-M.reveal
        local o={kind="air",model="c17",area=g.area,station=g.id,
            formation=r[5],release=r[2]*120,cargo=1,loadGroup=21+#pickets+i,
            y=1430+(i%3)*95,vx=(dx+offset*dz)/duration,vy=0,vz=(dz-offset*dx)/duration}
        add(inbound(o,r[3],r[4]),false,true)
    end
end

-- A four-ship patrol and two lone fighters over the sea south of the fleet.
-- Share angular velocity within the flight until individual fighters merge.
local function deploySea(add)
    local slots={{0,0},{-310,240},{310,240},{0,480}}
    local routes={{227,334,"bay",4,195},{170,304,"bay",1,-185},{289,353,"bay",1,185}}
    for i,r in ipairs(routes) do
        local x,z=localPoint(r[1],r[2])
        local step=r[5]/(120*2350)
        for j=1,r[4] do
            local side,aft=slots[j][1],slots[j][2]
            add({kind="air",model=i==1 and "f4e" or i==2 and "mir" or "f16",
                area=r[3],formation=32+i,member=j,patrol=true,
                x=x+side,z=z+aft,y=1420+140*i+50*j,vx=0,vy=0,vz=-math.abs(r[5]),
                turn=0,sine=math.sin(step),cosine=math.cos(step)},false)
        end
    end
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
    if not shared then
        AC6CombatAI.addWingman(p,s)
        s.friends[s.wingman].formation=21
    end
    AC6CombatAI.addWindhover(p,s)
    local function add(o,required,late)
        o.required=required or false
        o.model=o.model or (o.required and "b52" or "mir")
        o.maxHealth=(o.model=="b52" or o.model=="ac130" or o.model=="c17") and 4 or 3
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
        o.formation=8+i
        o.slot=row[6] or (i-1)%2+1
        if o.sector==s.interceptor then
            local x,z=M.centreX-o.x,M.centreZ-o.z
            local k=215/math.sqrt(x*x+z*z)
            o.vx,o.vz=k*x,k*z
        end
        add(o,false)
    end
    deployEscorts(add)
    for i,row in ipairs(secondRaid) do add(raider(row,s,9+i,true),true,true) end
    for i,row in ipairs(secondRaid) do
        local o=raider(row,s,12+i,true)
        o.x,o.z,o.y=o.x+280,o.z-210,o.y+80
        add(o,true,true)
    end
    deployTransports(s,add)
    deployPickets(add)
    deploySea(add)
end

-- Lateral and trailing offsets, then relative height.
local wing={{0,0,0},{-245,185,45},{245,185,-45},{0,375,85}}
local reinforcements={"f18","rafale"}
-- Decide once, when the last of the original fifteen TGT goes down.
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

-- Keep the scripted objective waves independent from ordinary relief.
-- Reserves en route count towards their destination, not the eastern gate.
M.reliefSeconds=60
local sectors={}
for i,row in ipairs({{144,213,"west"},{304,121,"north"},{422,221,"east"},{240,300,"bay"}}) do
    local x,z=localPoint(row[1],row[2])
    sectors[i]={x=x,z=z,area=row[3]}
end
local function strength(s)
    local count={0,0,0,0}
    for _,o in ipairs(s.targets) do
        if o.health>0 and not o.unmarked and o.kind=="air" and o.model~="c17" and not o.carrier then
            local index=o.relief and not o.role and o.relief
            if not index then
                local nearest=math.huge
                for i,g in ipairs(sectors) do
                    local d=(o.x-g.x)^2+(o.z-g.z)^2
                    if d<nearest then nearest,index=d,i end
                end
            end
            count[index]=count[index]+1
        end
    end
    return count
end
function M.relieve(s)
    local interval=M.reliefSeconds*120
    if not s.revealTick or s.tick<s.revealTick or s.tick%interval~=0
        or s.remaining<=0 or s.awaitingRetreat or s.finale then return end
    local counts=strength(s)
    local east=AC6Region.bounds.east
    local wave=s.tick/interval
    for flight=1,2 do
        -- Rotate ties and re-evaluate after committing the first pair.
        local index=(wave-1)%4+1
        for i=1,3 do
            local nextIndex=(wave-1+i)%4+1
            if counts[nextIndex]<counts[index] then index=nextIndex end
        end
        counts[index]=counts[index]+2
        local g=sectors[index]
        local side=flight==1 and 1 or -1
        local x,z=east-660,g.z+side*5900
        local dx,dz=g.x-x,-side*5900
        local run=math.sqrt(dx*dx+dz*dz)/360
        for j=1,2 do
            local id=#s.targets+1
            s.targets[id]={id=id,formation=40+2*(wave-1)+flight,member=j,kind="air",
                area=g.area,relief=index,model=flight==1 and "mir" or "f4e",
                required=false,health=3,maxHealth=3,
                x=x+(j-1)*300,y=1550+flight*260+(j-1)*80,z=z+side*(j-1)*350,
                vx=dx/run,vy=0,vz=dz/run,arrival=s.tick+math.floor(run*120)}
        end
    end
    s.scan=0
end

-- The cargo becomes an independent target only when it leaves the ramp.
-- Each transport carries a single IFV. Once released it survives the carrier.
local function drop(o,s)
    local id=#s.targets+1
    local g=s.friends[o.station]
    local back=21/math.sqrt(o.vx*o.vx+o.vz*o.vz)
    local x,z=o.x-back*o.vx,o.z-back*o.vz
    local destX,destZ=x+o.vx*3,z+o.vz*3
    -- Keep the glide inside the coastal plain, even at a river bend.
    for i=1,10 do
        if AC6Bay.isLand(destX,destZ) then break end
        destX,destZ=(destX+g.x)*.5,(destZ+g.z)*.5
    end
    local floorY=2+groundHeight(destX,destZ)
    local duration=math.max(1,(o.y-floorY)/23)
    s.targets[id]={id=id,kind="air",model="abn",required=false,area=g.area,
        carrier=o.id,station=o.station,formation=o.loadGroup,
        health=2,maxHealth=2,x=x,y=o.y,z=z,vx=(destX-x)/duration,vy=-23,
        vz=(destZ-z)/duration,floorY=floorY,landingX=destX,landingZ=destZ}
    o.cargo=0
    s.scan=0
end
local function armor(o,s)
    if o.kind=="air" then
        o.x,o.y,o.z=o.x+o.vx/120,o.y+o.vy/120,o.z+o.vz/120
        if o.y>o.floorY then return end
        o.x,o.y,o.z=o.landingX,o.floorY,o.landingZ
        o.kind,o.model,o.base,o.offset="ground","ifv",o.station,o.id*67
        o.since,o.secondary,o.locked=nil,false,false
        o.vx,o.vy,o.vz=0,0,0
        s.scan=0
    end
    if (s.tick+o.id)%60==0 then
        local g=s.friends[o.base]
        if not g or g.health<=0 then
            local best=4500^2
            g=nil
            for _,t in ipairs(s.friends) do
                if t.kind=="base" and t.health>0 then
                    local d=(o.x-t.x)^2+(o.z-t.z)^2
                    if d<best then best,g,o.base=d,t,t.id end
                end
            end
        end
        o.vx,o.vz=0,0
        if g then
            local x,z=g.x-o.x,g.z-o.z
            local d=math.sqrt(x*x+z*z)
            if d>285 and AC6Bay.isLand(o.x+10*x/d,o.z+10*z/d) then
                o.vx,o.vz=13*x/d,13*z/d
            end
        end
    end
    if o.vx~=0 or o.vz~=0 then
        o.x,o.z=o.x+o.vx/120,o.z+o.vz/120
        if (s.tick+o.id)%12==0 then
            o.y=2+groundHeight(o.x,o.z)
        end
    end
end
function M.move(o,tick,s)
    if o.carrier then armor(o,s) return end
    if o.model=="c17" then
        o.x,o.z=o.x+o.vx/120,o.z+o.vz/120
        if o.cargo>0 and not o.unmarked and tick>=o.release and not s.finale and not s.awaitingRetreat then drop(o,s) end
        if not AC6Region.inside(o.x,o.z,s.finale) and tick>o.release then o.health=0 s.scan=0 end
        return
    end
    if o.model=="ah64" then
        local phase=o.phase+tick*o.rate/120
        local a,b=math.sin(phase),math.cos(phase)
        o.x,o.z=o.ax+o.radius*a,o.az+o.radius*b
        o.vx,o.vz=54*b,-54*a
        return
    end
    if o.member and not o.sine then
        local west,east,south,north=AC6Region.limits(s and s.finale)
        if o.x<west and o.vx<0 or o.x>east and o.vx>0 then o.vx=-o.vx end
        if o.z<south and o.vz<0 or o.z>north and o.vz>0 then o.vz=-o.vz end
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
    if o.unmarked or (s.tick-o.offset)%(o.carrier and 480 or 960)~=0 then return end
    local g=s.friends[o.base]
    if not g or g.health<=0 then return end
    local dx,dy,dz=g.x-o.x,g.y-o.y,g.z-o.z
    if dx*dx+dz*dz>4500^2 then return end
    local q=scene.shot(o.x,o.y,o.z,dx,dy,dz)
    if q<=0 then return end
    local ticks=math.ceil(math.sqrt(dx*dx+dy*dy+dz*dz)*q*120/AC6Weapons.enemyTop)
    s.enemyMissiles[#s.enemyMissiles+1]={
        x=o.x,y=o.y,z=o.z,ox=o.x,oy=o.y,oz=o.z,
        dx=dx*q,dy=dy*q,dz=dz*q,start=s.tick,duration=math.max(64,ticks),
        target=q>=1 and g or nil,source=o}
end

function M.updateMissiles(s)
    local shots=s.enemyMissiles
    for i=#shots,1,-1 do
        local a=shots[i]
        local age,life=s.tick-a.start,AC6Weapons.aiLifeTicks
        local t=math.min(1,math.min(age,life)/a.duration)
        a.x,a.y,a.z=a.ox+a.dx*t,a.oy+a.dy*t,a.oz+a.dz*t
        if t>=1 then
            if a.target then a.target.health=math.max(0,a.target.health-1) end
            if #s.effects<10 then
                s.effects[#s.effects+1]={x=a.x,y=a.y,z=a.z,size=43,age=0}
            end
        end
        if t>=1 or age>=life then
            shots[i]=shots[#shots]
            shots[#shots]=nil
        end
    end
end
AC6Mission=M
