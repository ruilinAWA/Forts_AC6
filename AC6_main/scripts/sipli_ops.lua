-- Sipli Plain. Coordinates are metres in the same north-up frame
-- as AC6Sipli.position. Each column has its own targets and defensive line.
local P=AC6Sipli
local O={}
local min,max,sqrt,sin,cos=math.min,math.max,math.sqrt,math.sin,math.cos
local points={tank=150,apc=100,launcher=120,aaa=100,sam=120,howitzer=120,
              tent=150,container=150,vehicle=100,storage=300,tower=100,sub=500,mir=400,f4e=240,ah64=300}
-- X/Z pairs in metres. Each row is a unit group. All deployed members
-- have independent HUD markers, radar contacts, hit tests and damage.
local batteries={
    -- A. Two armour echelons straddle the crossing. The howitzers form a
    -- long file beyond the north edge of the main bridgehead.
    {1,"tank",true, -1440,4590, -1310,4550, -1170,4630, -1040,4720, -920,4730},
    {1,"tank",true, -1590,6120, -1460,6070, -1290,6180, -1110,6040, -960,6110},
    {1,"apc",true, -1470,4870, -1270,4950, -1070,4990, -1510,6380, -1320,6440, -1110,6350},
    {1,"howitzer",false, -1020,7490, -978,7690, -936,7890, -894,8090},
    {1,"howitzer",false, -852,8290, -810,8490, -768,8690, -726,8890},
    {1,"aaa",false, -1690,4810, -820,4910, -1750,6400, -780,6240},
    {1,"sam",false, -1620,7160, -570,8050},

    -- B. The northern column pins Quox at the bend, the eastern one
    -- advances on its exposed flank under two flights of Apaches.
    {2,"tank",true, 1570,6830, 1710,6740, 1850,6840, 1980,6650, 2090,6790},
    {2,"tank",true, 2630,5620, 2750,5550, 2870,5480, 2990,5410, 3110,5340},
    {2,"apc",true, 1980,6990, 3210,5660},
    {2,"apc",false, 1630,7070, 2910,5780},
    {2,"aaa",false, 1430,6380, 2370,5610, 3450,5360},
    {2,"sam",false, 2140,7270, 3590,6020},

    -- C. A forward screen protects two rocket batteries and the power
    -- site on the high side of the west bank.
    {3,"tank",true, -3490,6630, -3360,6730, -3600,6800, -3260,6930, -2930,7290},
    {3,"launcher",true, -4420,7640, -4190,7830, -4300,7450, -4060,7620},
    {3,"launcher",true, -3200,7380, -2890,7530, -3110,7080, -2760,7250},
    {3,"apc",false, -3780,6860, -3060,6800},
    {3,"aaa",false, -3820,7240, -3100,7590, -4730,8000},
    {3,"sam",false, -3390,8200, -5080,7600},
    {3,"tent",false, -4680,7970, -4590,8200, -3230,7950, -2970,7980},
    {3,"tower",false, -3430,8300, -3660,8670},
    {3,"sub",false, -3320,9150},

    -- Rear security. Leave the two approach roads and the existing TGT
    -- batteries clear. Each screen withdraws with its own operation.
    {1,"apc",false, -2190,7820, -1980,7650, -1810,7940},
    {1,"aaa",false, -2110,8400, -1520,8730, 120,8230},
    {1,"sam",false, -1720,9160},
    {1,"launcher",false, 390,8610, 210,8840},
    {2,"apc",false, 2790,8210, 3020,8060, 3790,7850},
    {2,"aaa",false, 2510,7660, 4150,7100},
    {2,"howitzer",false, 3420,8520, 3700,8430},
    {3,"apc",false, -5050,8730, -4800,8910, -4580,8660},
    {3,"aaa",false, -5470,9040, -4080,9220},
    {3,"sam",false, -4930,9630},
    {3,"howitzer",false, -2650,8760, -2490,9020},
}
-- Preserve both the leading pair and the rear AAA/ESM positions as the
-- columns thin out. The last field is the retained depth in metres.
local columns={
    {"warlock",-1340,3090, .05,1,8,1100,595},
    {"quox",1130,3640, -.28,.96,4,500,238},
    {"steel",-3430,4650, .10,1,6,1000,357},
}
local centres={{-1200,5400},{2230,4800},{-3720,7050},{-1500,10100}}
local patrolRadius2,rejoinRadius2=2400^2,1550^2
local function spawn(s,ally,zone,kind,model,x,y,z,tgt)
    local list=ally and s.friends or s.targets
    local health=ally and (kind=="air" and 6 or 8) or
        ((model=="tent" or model=="tower" or model=="container" or model=="vehicle") and 1 or (model=="aaa" or model=="ah64" or model=="launcher" or model=="apc") and 2 or 3)
    local o={id=#list+1,kind=kind,model=model,zone=zone,sipli=true,
        x=x,y=y,z=z,vx=0,vy=0,vz=0,health=health,maxHealth=health,
        required=tgt,points=points[model],homeX=x,homeZ=z}
    list[o.id]=o
    if tgt then
        local a=s.sipli.zones[zone]
        if a then a.total,a.left=a.total+1,a.left+1 end
        s.objectives=s.objectives+1
    end
    return o
end
local function vehicle(s,ally,zone,model,x,z,tgt)
    local o=spawn(s,ally,zone,"ground",model,x,P.surface(x,z)+1.5,z,tgt)
    o.headingX,o.headingZ=0,ally and 1 or -1
    o.reload=120*(7+o.id*7%17+(ally and 5 or 0))
    return o
end
local function jet(s,ally,zone,model,x,y,z,slot,name,tgt)
    local o=spawn(s,ally,zone,"air",model,x,y,z,tgt)
    o.role,o.slot,o.callsign="guard",slot,name
    o.vz=ally and 210 or -220
    if model=="mir" then o.formation="mirage"..zone end
    o.homeY=y
    o.nextShot=s.tick+120*(10+o.id%7)
end
local function rotor(s,ally,zone,x,z)
    local o=spawn(s,ally,zone,"air",ally and "uh9" or "ah64",x,P.height(x,z)+170,z,not ally)
    o.rotor=true
    o.ax,o.az=x,z+(ally and 100 or -100)
    o.vz=ally and 20 or -20
    o.reload=120*(15+o.id%13)
    return o
end

-- Two four-ship flights approach the Quox column from the north and east.
-- Their aim point follows the surviving vehicles, not the player's position.
local gunships={
    {name="apacheNorth",x=1560,z=6360,dx=210,dz=1020},
    {name="apacheEast",x=3350,z=5170,dx=1130,dz=170},
}
local slots={{0,-135},{-147,0},{144,15},{-16,164}}
local function apache(s,flight,i)
    local g=gunships[flight]
    local u,v=slots[i][1],slots[i][2]
    if flight==2 then u,v=v,-u end
    local o=rotor(s,false,2,g.x+u,g.z+v)
    o.formation,o.flight,o.slot=g.name,flight,i
    o.offsetX,o.offsetZ=u,v
    o.vx,o.vz=0,0
end

-- Route armour by the same bridge centres and lengths as the road mesh.
-- A already has a forward platoon on the allied bank.
local function tankRoute(o)
    local east=o.zone==2
    local deck=P.crossings[east and 2 or 1]
    if o.z<deck[2] then return end
    local lane=o.id%2==0 and 6 or -6
    local x=deck[1]+lane
    o.route={{x,deck[2]+deck[3]+20},{x,deck[2]-deck[3]-20}}
    if east then
        -- Follow the riverside road past the sharp bend before turning north.
        o.route[3]={1990+lane,1290+o.id%5*24}
    end
    o.leg=1
end

function O.deploy(s)
    local ops={zones={},cleared=0,winners={},shells={},track={},points={0,0,0,0}}
    s.sipli=ops
    s.stations,s.esmRadius,s.esm={},1250,0
    for zone,c in ipairs(columns) do
        ops.zones[zone]={name=c[1],total=0,left=0}
        for i=0,c[6]-1 do
            local line=math.floor(i/2)*c[8]/(c[6]/2-1)
            local side=(i%2==0 and -1 or 1)*(46+line*.1)
            local x,z=c[2]-c[4]*line+c[5]*side,c[3]-c[5]*line-c[4]*side
            local model=i==c[6]-1 and (zone==1 and "ifv" or "esm") or i==c[6]-2 and "aaa" or i%3==2 and "ifv" or "tank"
            local o=vehicle(s,true,zone,model,x,z,false)
            o.headingX,o.headingZ=c[4],c[5]
            if i==0 then o.callsign=c[1] end
            if model=="esm" then s.stations[#s.stations+1]=o end
        end
    end
    for formation,g in ipairs(batteries) do
        for i=4,#g,2 do
            local o=vehicle(s,false,g[1],g[2],g[i],g[i+1],g[3])
            o.formation=formation
            if o.model=="tank" then tankRoute(o) end
        end
    end
    -- The first pair flies towards the incoming formation up to the
    -- patrol perimeter. Other flights wait for the pilot to close.
    for i=0,1 do
        jet(s,false,1,"f4e",-2070+460*i,1190+170*i,4580+480*i,i+1,nil,false)
        local lead=s.targets[#s.targets]
        lead.intercept=true
        if i==0 then s.selected=lead end
        jet(s,false,3,"f4e",-4100+390*i,1570+135*i,5980+320*i,i+1,nil,false)
        jet(s,true,2,"f18",700+i*230,1510+i*80,-3180-i*210,i+1,i==0 and "avalanche")
        if i==0 then jet(s,true,3,"f16",-3700,1380,-5560,1) end
        local o=rotor(s,true,3,-3580+i*420,4260-i*180)
        if i==0 then o.callsign="yellow" end
    end
    for i=0,3 do
        local pair=i%2
        jet(s,true,1,"f16",-1720+i*152,1190+55*i,-4410-i*135,i+1,i==0 and "windhover")
        jet(s,false,3,"mir",-4920+470*i,1420+110*i,9040+550*pair,i+1,nil,true)
        jet(s,false,1,"mir",-1860+435*i,1630+85*i,7860+590*pair,i+1,nil,true)
        apache(s,1,i+1)
        apache(s,2,i+1)
    end
    s.remaining=s.objectives
end

-- Leave each unit in its original ID slot for saved games, AI and missiles.
-- Surviving escorts withdraw without a hit, score or support credit.
function O.withdraw(s)
    local zones=s.sipli.zones
    if zones[s.operation] and zones[s.operation].cleared then s.operation=0 end
    for _,t in ipairs(s.targets) do
        if not t.railway and zones[t.zone] and zones[t.zone].cleared then
            if not t.required then t.health=0 end
            t.visible,t.physical=false,false
        end
    end
    AC6Weapons.filterOperation(s)
end

function O.destroyed(s,o,blast)
    local ops=s.sipli
    if ops.sweepTick then
        if not ops.halfAt and s.remaining*2<=s.objectives then ops.halfAt=s.tick end
        return
    end
    local a=ops.zones[o.zone]
    a.started=a.started or s.tick
    a.left=a.left-1
    if a.left==0 then
        a.cleared=s.tick
        ops.cleared=ops.cleared+1
        ops.message,ops.untilTick=o.zone,s.tick+360
        if not ops.complete then
            a.success=true
            ops.winners[ops.cleared]=o.zone
            if ops.cleared==2 then ops.complete=s.tick end
        end
        -- Resolve all hits from the same explosion before removing survivors.
        if not blast then O.withdraw(s) end
    end
end

-- Sweep north of the Curzalani. The two supply dumps, command post and
-- retreating Mirages are TGTs. Their escorts need not be destroyed.
local camps={
    -- Registered against the river bend on the north-up scope at 04:06.
    {"storage",true, -2740,9820},
    {"container",true, -2650,9860, -2580,9790, -2510,9720},
    {"container",true, -1690,9570, -1605,9600, -1520,9630},
    {"tent",true, -830,11050, -700,11165, -530,11120},
    {"vehicle",true, -790,10900, -630,10985},
    {"sam",false, -3040,10160, -1230,9380, -290,11420},
    {"aaa",false, -2840,9460, -1870,9970, -1030,10750, -240,10880},
    {"tank",false, -3260,8900, -3040,8820, 540,9620, 700,9480},
    {"apc",false, -2040,9120, -930,10280},
    -- The reserve covers the unused ground behind the dumps and HQ.
    {"apc",false, -3390,11060, -3060,11270, 560,11900, 830,11730},
    {"aaa",false, -2670,11560, 160,12130},
    {"sam",false, -2130,11980, -880,12460},
}
local function disengage(s,p,complete)
    -- IDs in the two target lists overlap. Drop references and in-flight
    -- rounds before changing lists, but keep racks, cooldowns and wingmen.
    s.sipli.shells,s.airMissiles,s.enemyMissiles,s.aaFire={},{},{},nil
    if not complete then
        if s.replay then
            for _,shot in ipairs(s.shots) do
                if shot.path and shot.path[#shot.path-3]<s.tick then AC6Finale.shotSample(s,shot,false) end
            end
        end
        s.shots,s.queue={},{}
    end
    s.salvo,s.candidates={},{}
    s.selected,s.designate,s.manual,s.cycles,s.scan=nil,nil,false,0,0
    s.support,s.signal,s.wingOrder,s.wing=nil,nil,nil,"cover"
    s.operation,p.incoming,s.nextPass=0,nil,nil
    for _,o in ipairs(s.friends) do
        o.engage,o.searchAt,o.focus,o.issued,o.search,o.directive=nil,nil,nil,nil,nil,nil
    end
end

-- Only the two formations that opened the northern front can cross.
-- Keep all contacts in s.friends so their IDs and damage stay stable.
local function muster(s)
    local ops=s.sipli
    s.stations={}
    for _,o in ipairs(s.friends) do
        if o.zone and not ops.zones[o.zone].success then
            o.hold=true
            o.vx,o.vy,o.vz=0,0,0
            o.assistZone,o.pursuit=nil,nil
        elseif o.model=="esm" then
            s.stations[#s.stations+1]=o
        end
    end
end

local function advanceRoute(o)
    local east=o.zone==2
    local deck=P.crossings[east and 2 or 1]
    local lane=(o.id%2==0 and 6 or -6)
    if o.zone==3 then lane=lane-9 end
    local x=deck[1]+lane
    local near,far={x,deck[2]-deck[3]-20},{x,deck[2]+deck[3]+20}
    local gap=math.floor((o.id-1)/2)%6*46
    local side=o.id%2==0 and 70 or -70
    if east then
        -- Stay south of the elbow until the eastern bridge, then close
        -- on the command post from the right flank.
        o.route={{890+side,3180},{1990+lane,1290},near,far,
            {2740+side,4030},{1180+side,7280},{-460+side,10500-gap}}
    elseif o.zone==3 then
        o.route={{-2480,4930},near,far,{-2710+side,8780-gap},{-2630+side,9590-gap}}
    else
        o.route={near,far,{-1460+side,8740-gap},{-1290+side,9940-gap}}
    end
    o.leg=1
end

local function sweep(s,p)
    local ops=s.sipli
    if ops.sweepTick then return end
    disengage(s,p)
    if not ops.regroup then muster(s) end
    ops.sweepTick,ops.message,ops.regroup=s.tick,nil,nil
    s.targets,s.objectives,s.notice={},0,0
    p.remainingTicks=20*60*120
    for _,o in ipairs(s.friends) do
        if o.health>0 and not o.hold and o.zone then
            o.assistZone=4
            if o.rotor then o.advanceTick,o.advanceX,o.advanceZ=s.tick,o.x,o.z
            elseif o.kind=="ground" then advanceRoute(o) end
        end
    end
    for i,g in ipairs(camps) do
        for j=3,#g,2 do
            local o=vehicle(s,false,4,g[1],g[j],g[j+1],g[2])
            o.formation=i
            o.reload,o.nextShot=s.tick+o.reload,s.tick+600+o.id*11
            if o.model=="tent" then o.points=300 end
        end
    end
    for i=0,3 do
        jet(s,false,4,"mir",-2440+420*i,1180+i*96,11780+590*(i%2),i+1,nil,true)
        jet(s,false,4,"f4e",i<2 and -3610+i*350 or 190+360*i,970+95*i,8380+410*(i%2),1+i%2,nil,false)
    end
    s.remaining=s.objectives
end

-- Keep a sparse flight log, not a second copy of the simulation. One
-- position per lead every three seconds, plus a cut on each return.
local function sample(s,p)
    local ops=s.sipli
    local frames=ops.track
    local last=frames[#frames]
    if last and not ops.rejoined and s.tick-last[1]<360 and not (ops.sweepTick and s.remaining==0) then return end
    local row={s.tick,p.x,p.y,p.z}
    if ops.rejoined then row.cut,ops.rejoined=true,nil end
    local function add(slot,o)
        if o and not o.hold and o.health>0 then
            row[slot],row[slot+1],row[slot+2]=o.x,o.y,o.z
        end
    end
    add(5,s.friends[s.wingman])
    for _,o in ipairs(s.friends) do
        if o.callsign=="windhover" then add(8,o)
        elseif o.callsign=="avalanche" then add(11,o) end
    end
    for _,o in ipairs(s.targets) do
        if o.slot==1 then
            if o.model=="mir" then add(14+3*(o.zone-1),o)
            elseif o.flight==1 then add(17,o)
            elseif o.intercept then add(26,o) end
        end
    end
    if last and last[1]==s.tick then frames[#frames]=row
    else frames[#frames+1]=row end
end

-- The second operation opens a short regroup interval. Only simulation
-- ticks advance it, so opening the map or skipping a draw cannot miss it.
function O.progress(s,p)
    local ops=s.sipli
    sample(s,p)
    if not ops.sweepTick then
        if not ops.complete then return end
        local age=s.tick-ops.complete
        if age>=1608 then sweep(s,p)
        elseif age>=600 and not ops.regroup then
            -- Remaining defenders break off without awarding kills. Keep
            -- the uncompleted sector's report blank and preserve the allies.
            ops.regroup=true
            disengage(s,p)
            muster(s)
            s.targets,s.remaining={},0
        end
    elseif s.remaining==0 and not s.finale then
        disengage(s,p,true)
        local wing=s.wingman and s.friends[s.wingman]
        local calls,ticks=AC6SipliRadio.home(s,wing and wing.health>0)
        local bonus=5200
        s.finale={phase="egress",sipli=true,time=0,zones={},exitLeft=ticks,exitTicks=ticks,returnCalls=calls,
            score=AC6Finale.results(s).points+bonus,bonus=bonus,endTick=s.tick,damage=p.damage,
            left=p.remainingTicks,wing=wing and wing.health>0,operations=ops.zones,sweepTick=ops.sweepTick,
            sectorPoints=ops.points,track=ops.track}
    end
end

function O.skip(s,p,n)
    if not s.sipli or s.finale then return false end
    if n==4 then sweep(s,p) return true end
    if n==5 then
        sweep(s,p)
        for _,o in ipairs(s.targets) do
            if o.health>0 then AC6Weapons.damage(p,o,o.health,"skip") end
        end
        s.targets={}
        O.progress(s,p)
        return true
    end
    if s.sipli.sweepTick or s.sipli.regroup or not s.sipli.zones[n] then return false end
    for _,o in ipairs(s.targets) do
        if o.zone==n and o.health>0 then AC6Weapons.damage(p,o,o.health,"skip") end
    end
    for _,list in ipairs({s.airMissiles,s.sipli.shells,s.aaFire}) do
        for i=#list,1,-1 do
            local a=list[i]
            local o=s.targets[a.ally and a.target or a.source]
            if o and o.zone==n then table.remove(list,i) end
        end
    end
    return true
end

local function distance(a,b)
    return (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2
end

-- Keep autonomous units in their own operation. Stagger searches across
-- the simulation ticks. A new pilot order is handled separately by assist.
local function nearest(o,list,kind,range,patrolCentre)
    local best,d=nil,range^2
    for _,t in ipairs(list) do
        if not t.hold and (t.assistZone==4 and 4 or t.zone)==(o.assistZone or o.zone) and t.health>0 and (not kind or kind==t.kind) then
            local q=distance(o,t)
            -- An aircraft leaving the area must not mask a valid target
            -- farther away on the inside of the same patrol.
            if q<d and (not patrolCentre or (t.x-patrolCentre[1])^2+(t.z-patrolCentre[2])^2<patrolRadius2) then
                d,best=q,t
            end
        end
    end
    return best
end

local function fireShell(s,o,t,ally,p,scene)
    local dx,dy,dz=t.x-o.x,t.y-o.y,t.z-o.z
    local d=sqrt(dx*dx+dy*dy+dz*dz)
    local heavy=o.model=="howitzer" or o.model=="launcher"
    if not heavy and (scene or P).shot(o.x,o.y+1,o.z,dx,dy-1,dz)<1 then
        o.reload=s.tick+240
        return
    end
    local time=d/(heavy and 410 or 770)
    local vx,vy,vz=t.vx,t.vy,t.vz
    if t==p then
        local speed=p.speed*AC6Flight.speedScale
        vx,vy,vz=(p.trackX or p.fx)*speed,(p.trackY or p.fy)*speed,(p.trackZ or p.fz)*speed
        for i=1,2 do time=sqrt((dx+vx*time)^2+(dy+vy*time)^2+(dz+vz*time)^2)/770 end
    end
    -- A salvo covers the column, rather than landing every distant
    -- round on the lead vehicle. Deterministic spread keeps replays stable.
    if (not ally or o.barto) and t.kind=="ground" then
        local phase=o.id*2.4+s.tick*.021
        local spread=ally and (heavy and 58 or 30) or heavy and 62 or o.rotor and 46 or 34
        dx,dz=dx+spread*sin(phase),dz+spread*.63*cos(phase*1.7)
    end
    local shells=s.sipli.shells
    shells[#shells+1]={source=o.id,target=t.id,player=t==p,ally=ally,x=o.x,y=o.y+1,z=o.z,age=0,
        dx=dx+vx*time,dy=dy-1+vy*time,dz=dz+vz*time,
        duration=max(1,math.floor(time*120)),arc=d*(heavy and .12 or .008)}
    o.reload=s.tick+120*(ally and 32 or heavy and 42 or 21)+o.id%7*110
    if #s.effects<10 then
        s.effects[#s.effects+1]={x=o.x,y=o.y+2,z=o.z,size=8,age=0}
    end
    return true
end

local function shells(s,p)
    local shots=s.sipli.shells
    for i=#shots,1,-1 do
        local a=shots[i]
        a.age=a.age+1
        local f=a.age/a.duration
        a.px,a.py,a.pz=a.x+a.dx*f,a.y+a.dy*f+4*f*(1-f)*a.arc,a.z+a.dz*f
        if a.age>=a.duration then
            local t=a.player and p or (a.ally and s.targets or s.friends)[a.target]
            local miss=(a.px-t.x)^2+(a.py-t.y)^2+(a.pz-t.z)^2
            if a.player then
                if miss<20^2 then p.damage=min(100,p.damage+3) end
            elseif t.health>0 and miss<25^2 then
                if a.ally then AC6Weapons.damage(p,t,1,"ally")
                else t.health=max(0,t.health-1) end
            end
            if #s.effects<10 then
                s.effects[#s.effects+1]={x=a.px,y=a.py,z=a.pz,size=24,age=0}
            end
            table.remove(shots,i)
        end
    end
end

-- After clearing the far end of the bridge, close to firing distance
-- with a living vehicle in the assigned column. Stagger target searches.
local function tankGoal(s,o)
    local wp=o.route and o.route[o.leg]
    if wp then
        if (wp[1]-o.x)^2+(wp[2]-o.z)^2>.01 then
            return wp[1],wp[2],o.zone==2 and 18 or 13
        end
        o.leg=o.leg+1
        return o.x,o.z,0
    end
    local t=s.friends[o.pursuit]
    if not o.nextSearch or s.tick>=o.nextSearch or (t and t.health<=0) then
        t=nearest(o,s.friends,"ground",9000)
        o.pursuit=t and t.id
        o.nextSearch=s.tick+120+o.id%17
    end
    if not t or distance(o,t)<(420+o.id%5*48)^2 then return o.x,o.z,0 end
    return t.x,t.z,12
end

-- Ground movement runs at 10 Hz, including both of the bridge approaches.
local function drive(s,o,ally)
    local x,z,speed
    if ally and o.route then
        local wp=o.route[o.leg]
        if wp and (wp[1]-o.x)^2+(wp[2]-o.z)^2<.01 then
            o.leg=o.leg+1
            wp=o.route[o.leg]
        end
        if not wp then o.vx,o.vy,o.vz=0,0,0 return end
        x,z,speed=wp[1],wp[2],o.zone==2 and 31 or 23
    elseif ally then
        local c=columns[o.zone]
        x,z=o.homeX+c[4]*c[7],o.homeZ+c[5]*c[7]
        if o.redeployed then
            x,z=x+1880,z-1160
        end
        speed=o.redeployed and 14 or 9.5
    elseif o.model=="tank" then
        x,z,speed=tankGoal(s,o)
    elseif o.model=="apc" then
        local east=o.zone==2 and o.homeX>2300
        local dx=east and -760 or o.zone==2 and -310 or 0
        local dz=east and -1370 or o.zone==2 and -1490 or o.zone==3 and -270 or -180
        x,z,speed=o.homeX+dx,o.homeZ+dz,o.zone==2 and 7.5 or 5
    else return end
    local dx,dz=x-o.x,z-o.z
    local d=sqrt(dx*dx+dz*dz)
    if d<.01 then o.vx,o.vy,o.vz=0,0,0 return end
    local f=min(1,speed*.1/d)
    x,z=o.x+dx*f,o.z+dz*f
    local y=P.surface(x,z)+1.5
    if not P.isLand(x,z) and y<=1.5 then o.vx,o.vy,o.vz=0,0,0 return end
    o.vx,o.vy,o.vz=(x-o.x)*10,(y-o.y)*10,(z-o.z)*10
    o.x,o.y,o.z=x,y,z
    o.headingX,o.headingZ=dx/d,dz/d
end

local ranges={tank=1600,ifv=1220,apc=1150,howitzer=6800,launcher=5100,ah64=2050,uh9=1850}
local function ground(s,p,o,ally,list,fire)
    if o.model=="sam" then
        if distance(o,p)<2350^2 then fire(o,p,s,P,false,true) end
        return
    end
    if (s.tick+o.id)%12~=0 then return end
    if not o.rotor then drive(s,o,ally) end
    local range=ranges[o.model]
    if not range or s.tick<o.reload then return end
    -- AAA has a separate burst cadence in AC6AntiAir.
    local t=nearest(o,list,"ground",range)
    o.reload=s.tick+120
    if t then
        local x,z=t.x-o.x,t.z-o.z
        local d=max(1,sqrt(x*x+z*z))
        o.headingX,o.headingZ=x/d,z/d
        if o.rotor then o.ax,o.az=t.x,t.z end
        fireShell(s,o,t,ally,p)
    end
end

local function steerGunships(s)
    if s.tick%60~=1 then return end
    local x,z,n=0,0,0
    for _,o in ipairs(s.friends) do
        if o.zone==2 and o.kind=="ground" and o.health>0 then
            x,z,n=x+o.x,z+o.z,n+1
        end
    end
    if n>0 then s.sipli.quoxX,s.sipli.quoxZ=x/n,z/n end
end

local function hover(o,s)
    local tick=s.tick
    local u=tick/120*.062+o.id*1.8
    local x,z
    if o.advanceTick then
        -- Yellow Jacket crosses the river behind the fighters.
        local f=min(1,(tick-o.advanceTick)/120/96)
        x=o.advanceX+(-2050+o.id%2*410-o.advanceX)*f+sin(u)*130*f
        z=o.advanceZ+(9030-o.advanceZ)*f+cos(u)*190*f
        o.ax,o.az=-1800,9700
    elseif o.flight then
        local g=gunships[o.flight]
        local phase=tick/120*.044+o.flight*2
        -- Offset the two attack runs while keeping four distinct slots.
        local dx=(s.sipli.quoxX or columns[2][2])+g.dx+o.offsetX+sin(phase)*185-o.x
        local dz=(s.sipli.quoxZ or columns[2][3])+g.dz+o.offsetZ+cos(phase)*135-o.z
        local f=min(1/180,(o.flight==1 and 34 or 25)/120/max(.01,sqrt(dx*dx+dz*dz)))
        x,z=o.x+dx*f,o.z+dz*f
        o.ax,o.az=s.sipli.quoxX or columns[2][2],s.sipli.quoxZ or columns[2][3]
    else
        x=o.homeX+(sin(u)-sin(o.id*1.8))*190
        z=o.homeZ+min(1,tick/7200)*970+(cos(u)-cos(o.id*1.8))*160
    end
    if o.supportAt and not o.advanceTick then
        local f=min(1,(tick-o.supportAt)/8400)
        x,z=x+2080*f,z-750*f
    end
    local y=175+o.id%4*19+sin(u*2)*28
    if not o.ceiling or (tick+o.id)%24==0 then o.ceiling=P.height(x,z)+85 end
    y=o.y+max(-.07,min(.07,max(y,o.ceiling)-o.y))
    o.vx,o.vy,o.vz=(x-o.x)*120,(y-o.y)*120,(z-o.z)*120
    o.x,o.y,o.z=x,y,z
end

-- Horizontal distances from the assigned battle, not the moving opponent.
-- Lead the turn by roughly one turn radius, including a fast tail chase.
-- Once committed, close on the inner patrol before picking another target.
local function returning(o,c,fly)
    local x,z=o.x-c[1],o.z-c[2]
    local d2=x*x+z*z
    if o.returning then
        if d2<=rejoinRadius2 then
            o.returning,o.tactic=nil,nil
            return false
        end
    else
        local u,v=x+o.vx*1.5,z+o.vz*1.5
        if d2<patrolRadius2 and u*u+v*v<patrolRadius2 then return false end
        o.returning,o.tactic=true,"return"
        o.intercept,o.engage,o.searchAt,o.breakUntil=nil,nil,nil,nil
    end
    fly(o,-x,o.homeY-o.y,-z,245,.68)
    return true
end

local function patrol(o,s,p,ally,list,fly,intercept,evade,fire,assist)
    if ally and s.support then assist(o,s,p,P,s.support) return end
    local c=centres[o.assistZone or o.zone]
    if not ally then
        if returning(o,c,fly) or evade(o,s,p) then return end
        -- After the opening head-on pass, rejoin the battle over A.
        -- Only the lead of a patrol peels off to challenge a nearby pilot.
        if o.intercept and (o.z<p.z-400 or s.tick>45*120) then
            o.intercept=nil
            o.searchAt=nil
            o.returnUntil=s.tick+18*120
        end
        if o.intercept or (o.slot==1 and s.tick>=(o.returnUntil or 0)
            and (p.x-c[1])^2+(p.z-c[2])^2<patrolRadius2 and distance(o,p)<4100^2) then
            o.attackTime=s.tick/120
            intercept(o,p)
            fire(o,p,s,P,false,true)
            return
        end
    end
    if not o.searchAt or s.tick>=o.searchAt then
        local t=nearest(o,list,"air",4500,not ally and c)
        if not t and ally then t=nearest(o,list,"ground",3400) end
        o.engage=t and t.id
        o.searchAt=s.tick+100+o.id%17
    end
    local t=list[o.engage]
    if t and t.health>0 and (t.x-c[1])^2+(t.z-c[2])^2<(ally and 5100^2 or patrolRadius2) then
        local dx,dz=t.x-o.x,t.z-o.z
        local a=t.kind=="ground" and 300 or 50*o.slot
        fly(o,dx+t.vx,t.y+a-o.y,dz+t.vz,245,.55)
        fire(o,t,s,P,ally,false)
    else
        local phase=o.id*2.4+s.tick/120*.145
        fly(o,c[1]+cos(phase)*1420-o.x,o.homeY-o.y,c[2]+sin(phase)*1420-o.z,215)
    end
end

-- The player can fly between actions without changing the pad filter.
-- Give each sector one entry cue and let a completion interrupt that cue.
local function operations(s,p)
    local ops=s.sipli
    if ops.complete or s.tick%12~=0 or s.tick<(ops.untilTick or 0) then return end
    local best,range=nil,2900^2
    for i,col in ipairs(columns) do
        local c=centres[i]
        -- The west convoy is actually closer to A's armour than to its
        -- own rocket battery. Measure distance to the full axis of advance.
        local u,v=c[1]-col[2],c[2]-col[3]
        local x,z=p.x-col[2],p.z-col[3]
        local f=min(1,max(0,(x*u+z*v)/(u*u+v*v)))
        local d=(x-f*u)^2+(z-f*v)^2
        if d<range then best,range=i,d end
    end
    local zone=best and ops.zones[best]
    if zone and not zone.started and not zone.cleared then
        zone.started=s.tick
        ops.message,ops.untilTick=best+4,s.tick+300
    end
end

function O.step(s,p,fly,intercept,evade,fire,assist,orient)
    if not s.sipli.sweepTick then operations(s,p) steerGunships(s) end
    local zones=s.sipli.zones
    if not s.sipli.sweepTick and not s.sipli.regroup and zones[3].cleared and not zones[1].cleared and not zones[3].supporting
        and s.tick>=zones[3].cleared+1200 then
        zones[3].supporting=true
        for _,o in ipairs(s.friends) do
            if o.zone==3 and o.health>0 and o.model~="esm" then
                o.assistZone,o.searchAt,o.redeployed=1,nil,true
                if o.rotor then o.supportAt=s.tick end
            end
        end
    end
    local function group(list,ally,other)
        for _,o in ipairs(list) do
            if o.health>0 and not o.hold then
                if o.role=="wing" then
                    local order=s.support
                    if not order or order.wingOverride then order=s.wingOrder end
                    assist(o,s,p,P,order)
                elseif o.role then
                    patrol(o,s,p,ally,other,fly,intercept,evade,fire,assist)
                    if ally and o.model=="f16" then orient(o) end
                else
                    if o.rotor then hover(o,s) end
                    ground(s,p,o,ally,other,fire)
                end
            end
        end
    end
    group(s.targets,false,s.friends)
    group(s.friends,true,s.targets)
    shells(s,p)
end

-- Shared by the two multi-operation maps. The per-sortie state only
-- contains plain data, so checkpoints never capture a renderer or a scene.
O.disengage=disengage
O.fireShell,O.shells=fireShell,shells
function AC6Operations(s)
    return s.sipli and s.sipli.barto and AC6Fortress or O
end
AC6SipliOps=O
