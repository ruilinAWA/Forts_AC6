-- Mission 04. A and B have separate approach roads, two gates apiece and
-- their own artillery. C is the airborne screen protecting Snake Pit.
-- A shared multi-operation state lets the HUD, orders, service and retry
-- logic use stable IDs throughout each phase.
local P,common=AC6Bartolomeo,AC6SipliOps
local O={}
local min,max,abs,sqrt,sin,cos,floor=math.min,math.max,math.abs,math.sqrt,math.sin,math.cos,math.floor
-- Lingering fires mark real impacts on buildings and vehicles. Only the
-- newest dozen are needed, even after an ammunition dump chain reaction.
local smoke=AC6Draw.texture("bay/smoke")
local blaze=AC6Draw.texture("hud_w_blast")
function O.wreck(s,o)
    local list=s.sipli.fires
    if #list>=12 then table.remove(list,1) end
    local scale=o.model=="armory" and 1.65 or o.model=="train" and 1.36
        or P.sizes[o.model] and 1.05 or .66
    list[#list+1]={x=o.x,y=o.y,z=o.z,start=s.tick,size=scale,life=120*(10+9*scale)}
end
function O.fires(s,c,project,mark)
    local list=s.sipli.fires
    for n=#list,1,-1 do
        local a=list[n]
        local age=s.tick-a.start
        if age<a.life and (c.x-a.x)^2+(c.z-a.z)^2<7300^2 then
            local x,y,k=project(c,a.x,a.y+10,a.z)
            if x and x>-200 and y>-280 and x<AC6Draw.w+200 and y<AC6Draw.h+280 and
                P.shot(c.x,c.y,c.z,a.x-c.x,a.y+10-c.y,a.z-c.z)>=1 then
                local sec=age/120
                local fade=min(1,(a.life-age)/465)
                local power=fade*min(1,sec*3)
                local steps=k>.25 and 5 or 2
                for j=steps,1,-1 do
                    local u=((sec*.39+j/steps)%1)
                    if sec>u*2.55 then
                        local h=(u*110+8)*a.size
                        local dx=h*(.16+.19*u)+8*sin(9*u+n)
                        local xx,yy,pp=project(c,a.x+dx,a.y+h,a.z+h*.19)
                        if xx then
                            local w=min(AC6Draw.h*.65,(52+78*u)*pp*a.size)
                            local alpha=floor(227*power*(1-u*u)*min(1,u*13))
                            mark(smoke,xx,yy,w,w,Colour(121,119,116,alpha))
                        end
                    end
                end
                if sec<6 then
                    local w=min(AC6Draw.h*.48,(37+7*sin(19*sec+n))*k*a.size)
                    mark(blaze,x,y,w,w,Colour(255,166,74,floor(207*(1-sec/6))))
                end
            end
        end
    end
end
local function distance(a,b)
    return (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2
end
local points={tank=150,apc=100,vehicle=100,aaa=100,sam=120,howitzer=120,launcher=120,container=150,
    watch=70,tent=150,gate=150,pillbox=270,armory=300,barracks=300,antenna=100,water=60,
    train=400,gunpost=200,radar4=300,ah64=300,mir=400,f16=320,f4e=240,su33=860}
local armour={tank=3,apc=2,aaa=2,howitzer=2,sam=2,launcher=2,gate=3,pillbox=4,armory=3,barracks=2,
    train=5,gunpost=3,radar4=3,ah64=2,mir=3,f16=3,f4e=3,su33=5}
-- Site, checkpoint, model, target flag, then x/z pairs. Centres are
-- registered to the red arcs on the deployment map. The space between
-- buildings matters for CCIP, cluster bombs and gun splash.
local west={
    {1,1,"apc",true,-11360,-710,-11190,-480},
    {1,1,"pillbox",true,-11010,-955,-10480,-610,-9970,-565},
    {1,1,"tank",false,-10760,-750,-10630,-510},
    {1,1,"armory",false,-10840,-540},
    {2,1,"gate",true,-10050,425},
    {2,1,"radar4",true,-9230,410},
    {2,1,"pillbox",true,-9390,-190},
    {2,1,"aaa",false,-10140,200,-9330,210},
    {2,1,"sam",false,-9770,825,-9240,680},
    {2,1,"watch",false,-10130,460,-9960,470},
    {2,1,"water",false,-9700,952},
    {2,1,"antenna",false,-9160,370,-9190,465},
    {2,1,"tent",false,-9550,980},
    {2,1,"barracks",false,-9460,935},
    {3,2,"pillbox",true,-7670,4300,-6900,3900},
    {3,2,"armory",true,-6770,5280},
    {3,2,"apc",false,-7520,4160,-7290,4480},
    {3,2,"aaa",false,-6940,4970,-6450,4720},
    {3,2,"sam",false,-7360,4880},
    {3,2,"howitzer",false,-6800,5130,-6910,5230},
    {4,2,"barracks",true,-5950,5840,-5790,5850},
    {4,2,"gate",true,-5500,5720},
    {4,2,"armory",true,-5230,6530},
    {4,2,"gunpost",true,-4730,6210},
    {4,2,"sam",false,-4980,6710},
    {4,2,"watch",false,-5550,5770},
    {4,2,"vehicle",false,-6080,5920,-6010,5950,-6210,5870},
    {4,2,"tank",false,-5450,6090},
    -- Three separately destructible sections of the armoured train.
    {5,1,"train",false,0,0,0,0,0,0}
}
local east={
    {1,1,"pillbox",true,9630,-480,10180,-520,11300,-370},
    {1,1,"tank",true,10550,-260,10890,-430},
    {1,1,"apc",false,10780,-390,10810,-480,11040,-250},
    {1,1,"watch",false,10500,70,11160,30},
    {1,1,"aaa",false,10280,-50,11140,160},
    {2,1,"gate",true,10340,780},
    {2,1,"gunpost",true,11660,940},
    {2,1,"howitzer",false,10670,1330,10800,1290,11000,1470,11180,1520},
    {2,1,"sam",false,11320,1080,11620,750},
    {2,1,"radar4",false,11660,1510},
    {2,1,"container",false,10680,960,10750,980},
    {3,2,"pillbox",true,8470,4100,9260,4430},
    {3,2,"gunpost",true,8040,4680},
    {3,2,"aaa",false,8940,4740,8720,5100},
    {3,2,"launcher",false,8460,5230,8340,5350},
    {3,2,"tank",false,8190,5000,8550,4690},
    {4,2,"howitzer",true,7340,6870,7480,6910,7620,6950,7750,6980},
    {4,2,"armory",true,6570,7440},
    {4,2,"aaa",false,7280,6210,8270,6520},
    {4,2,"sam",false,6790,6350,8170,6950},
    {4,2,"watch",false,7430,6000,7560,6030},
    {4,2,"barracks",false,7820,6670},
    {4,2,"vehicle",false,7850,6840,7920,6790}
}
local summit={
    -- Western shoulder, paired field guns and an ammunition dump.
    {1,0,"pillbox",true,-3860,9060,-3070,9300},
    {1,0,"howitzer",true,-3480,10200,-3360,10200,-3240,10200,-3120,10200},
    {1,0,"armory",true,-2790,10630},
    {1,0,"aaa",false,-3920,9700,-3350,9150},
    {1,0,"sam",false,-3550,10370,-2360,9600},
    {1,0,"tank",false,-3670,9050,-3290,9340},
    {1,0,"vehicle",false,-2750,10710,-2870,10710},
    {1,0,"container",false,-2650,10610,-2600,10620},
    -- The south gate straddles the central saddle.
    {2,0,"gate",true,140,9740},
    {2,0,"gunpost",true,-1640,10170,-790,9930,810,9900,1650,10190},
    {2,0,"pillbox",true,-470,8840,420,9070},
    {2,0,"watch",false,-120,9730,260,9730},
    {2,0,"tank",false,-295,9450,-180,9300,390,9400,510,9590},
    {2,0,"aaa",false,-1120,9740,1230,9670},
    {2,0,"apc",false,50,9440,165,9300},
    -- East gun line and a second radar installation.
    {3,0,"howitzer",true,3120,10180,3240,10180,3360,10180,3480,10180},
    {3,0,"sam",true,3480,10580,3230,9160},
    {3,0,"radar4",true,3110,11740},
    {3,0,"gunpost",true,3530,9560},
    {3,0,"aaa",false,3590,10340,2180,9350},
    {3,0,"apc",false,2840,9450,2810,9560,2990,9650},
    {3,0,"launcher",false,2850,10740,3100,10820},
    {3,0,"watch",false,3180,11660,3130,11880},
    {3,0,"container",false,3400,11540,3470,11540},
    -- Inner keep. The two courtyards are accessible from either side.
    {4,0,"armory",true,-1730,11060,-930,11230,890,11070,1680,11070},
    {4,0,"barracks",true,-510,11820,-290,11820,460,11830},
    {4,0,"antenna",true,20,11480},
    {4,0,"sam",false,-2130,11750,1950,11780},
    {4,0,"water",false,-690,11500,760,11520},
    {4,0,"aaa",false,-1420,11370,1350,11430},
    {4,0,"vehicle",false,-1720,10980,1800,10990,260,11650}
}

local function spawn(s,ally,zone,kind,model,x,y,z,tgt)
    local list=ally and s.friends or s.targets
    local hp=ally and (model=="snake" and 22 or kind=="air" and 6 or 8) or armour[model] or 1
    local o={id=#list+1,kind=kind,model=model,zone=zone,sipli=true,barto=true,
        x=x,y=y,z=z,vx=0,vy=0,vz=0,homeX=x,homeY=y,homeZ=z,
        health=hp,maxHealth=hp,required=tgt,points=points[model]}
    list[o.id]=o
    if tgt then
        local a=s.sipli.zones[zone]
        if a then a.total,a.left=a.total+1,a.left+1 end
        s.objectives=s.objectives+1
    end
    return o
end
local function ground(s,ally,zone,model,x,z,tgt)
    local h=model=="watch" and 8 or (model=="barracks" or model=="armory" or model=="radar4") and 5 or 1.8
    local o=spawn(s,ally,zone,"ground",model,x,P.surface(x,z)+h,z,tgt)
    o.headingX,o.headingZ=0,ally and 1 or -1
    o.reload=s.tick+120*(6+o.id*7%15)
    o.nextShot=s.tick+120*(5+o.id%9)
    return o
end
local function train(o,position,direction)
    local x,y,z,u,v=P.train(position)
    o.x,o.y,o.z=x,y,z
    o.headingX,o.headingZ=u*direction,v*direction
    o.vx,o.vz=o.headingX*24,o.headingZ*24
end
local function garrison(s,zone,sites)
    local ops=s.sipli
    local a=ops.zones[zone]
    for _,g in ipairs(sites) do
        for i=5,#g,2 do
            local o=ground(s,false,zone,g[3],g[i],g[i+1],g[4])
            o.formation=zone*100+g[1]*2+(o.required and 1 or 0)
            o.check=g[2]
            if o.required and o.check==1 then a.first=a.first+1 end
            if o.model=="radar4" then o.esmRadius=3900 s.enemyStations[#s.enemyStations+1]=o end
            if o.model~="train" then
                -- Compact site records survive regrouping without retaining
                -- the target itself or its combat / seeker references.
                local sites=s.replay.sites
                o.site={x=o.x,y=o.y,z=o.z,zone=zone,model=o.model}
                sites[#sites+1]=o.site
            else
                o.car=(i-5)/2
                ops.cars[#ops.cars+1]=o
                train(o,P.rail[8].start-66*o.car,1)
            end
        end
    end
end

local function jet(s,ally,zone,model,x,y,z,slot,name,tgt)
    local o=spawn(s,ally,zone,"air",model,x,y,z,tgt or false)
    o.slot,o.role,o.callsign=slot,"guard",name
    o.vz=ally and 216 or -245
    o.nextShot=s.tick+120*(9+o.id%13)
    return o
end
local function flight(s,ally,zone,model,x,y,z,n,name,tgt,wave)
    for i=0,n-1 do
        local side=i%2==1 and -1 or 1
        local u=i==0 and 0 or side*(145+floor((i-1)/2)*135)
        local o=jet(s,ally,zone,model,x+u,y+40*i,z+(ally and -1 or 1)*i*142,i+1,i==0 and name or nil,tgt)
        if wave then o.reserve,o.unmarked=wave,true end
        if model=="su33" then o.ace=true end
    end
end
local function column(s,zone)
    local route=P.lanes[zone]
    for i=0,16 do
        local lateral=(i%2==0 and -1 or 1)*(12+i*.85)
        local depth=floor(i/2)*108
        local model=i==16 and "esm" or i==15 and "aaa" or i>=12 and "howitzer" or i%4==2 and "ifv" or "tank"
        local x,z=P.vehicle(route,2,-depth,lateral)
        local o=ground(s,true,zone,model,x,z,false)
        o.lateral,o.depth,o.leg,o.arc=lateral,depth,2,-depth
        o.headingX,o.headingZ=-route[1].nz,route[1].nx
        if i==0 then o.callsign=s.sipli.zones[zone].name end
        if model=="esm" then s.stations[#s.stations+1]=o end
    end
end
function O.deploy(s,p)
    local ops={barto=true,zones={},cleared=0,winners={},failed=0,shells={},track={},points={0,0,0,0},
        events={},cars={},fires={},start=p.startPoint or 1}
    s.sipli=ops
    -- Formation samples and store traces share one timeline. The former
    -- are captured by progress(), and the latter by the live projectiles.
    s.replay={shots={},events={},sites={}}
    s.stations,s.enemyStations,s.esmRadius,s.esm={},{},2650,0
    for i,name in ipairs({"warlock","quox","snake"}) do
        ops.zones[i]={name=name,total=0,left=0,first=0}
    end
    garrison(s,1,west)
    garrison(s,2,east)
    column(s,1)
    column(s,2)
    local snake=jet(s,true,3,"snake",-2500,2400,-7480,1,"snake")
    snake.role,snake.vz,snake.esmRadius="support",165,4550
    snake.rx,snake.ry,snake.rz,snake.ux,snake.uy,snake.uz,snake.fx,snake.fy,snake.fz=1,0,0,0,1,0,0,0,1
    ops.snake=snake
    s.stations[#s.stations+1]=snake
    -- 20 friendly aircraft including Garuda 2. Only fighters join a paid
    -- coordinated attack. The ESM aircraft always keeps flying its orbit.
    flight(s,true,1,"f16",p.x-1480,p.y+140,p.z+1340,4,"windhover")
    flight(s,true,2,"f18",p.x+1390,p.y+55,p.z+1690,4,"avalanche")
    flight(s,true,1,"f16",-12980,1930,-1280,3,"saker")
    flight(s,true,2,"f18",8900,1750,-280,3,"blizzard")
    flight(s,true,3,"f16",-1940,2570,-6010,4)
    -- Initial interception and the second pair of flights arriving along
    -- the mountain spine. Reserved units count toward objectives but are
    -- absent from radar, attack orders and damage until their entry cue.
    flight(s,false,1,"f4e",-7350,2200,4680,3)
    flight(s,false,1,"f16",-8450,1810,1120,3)
    flight(s,false,2,"f4e",6650,2350,5940,3)
    flight(s,false,2,"f16",8990,1790,1470,3)
    flight(s,false,3,"mir",-2070,2190,2450,4,nil,true)
    flight(s,false,3,"f16",3120,2280,5950,4,nil,true,"interceptors")
    flight(s,false,3,"f4e",-1410,1750,4460,3)
    flight(s,false,3,"f4e",970,1920,1480,3)
    for i=0,7 do
        local x,z=8030+(i%4)*240+(i<4 and 0 or 1130),6080+(i%2)*130+(i<4 and 0 or -520)
        local o=spawn(s,false,2,"air","ah64",x,P.height(x,z)+170,z,i<4)
        o.rotor,o.flight,o.reserve,o.unmarked=true,i<4 and 1 or 2,"rotors",true
        o.vz,o.reload=-35,0
        o.ax,o.az=x,z-100
    end
    s.remaining=s.objectives
end
local function event(s,name)
    local a=s.sipli.events
    if not a[name] then a[name]=s.tick end
end
local function reinforce(s,wave)
    local ops=s.sipli
    if ops[wave] then return end
    ops[wave]=s.tick
    event(s,wave)
    for _,o in ipairs(s.targets) do
        if o.reserve==wave and o.health>0 then
            o.reserve,o.unmarked=nil,false
            o.reload,o.nextShot=s.tick+480+o.id%4*96,s.tick+960
        end
    end
    s.scan=0
end

local function start(s,id)
    local ops=s.sipli
    local a=ops.zones[id]
    if a.started or a.cleared or a.failed or ops.complete then return end
    a.started=s.tick
    if not ops.untilTick or s.tick>ops.untilTick then
        ops.message,ops.untilTick=id+4,s.tick+300
    end
    event(s,a.name.."Start")
end
local function active(s,id)
    local a=s.sipli.zones[id]
    return not a.cleared and not a.failed
end
local function nextGate(s,id)
    local ops=s.sipli
    local a=ops.zones[id]
    if a.gate or a.failed then return end
    a.gate=s.tick
    event(s,a.name.."Gate")
    if id==2 then reinforce(s,"rotors") end
end
function O.destroyed(s,o,blast)
    local ops=s.sipli
    if ops.sweepTick then
        local n,m=s.remaining,s.objectives
        if n<=m*.65 then event(s,"weakened") end
        if n<=m*.32 then event(s,"weak") end
        if n<=m*.14 then event(s,"capture") end
        return
    end
    local id=o.zone
    local a=ops.zones[id]
    if not a or a.failed or a.cleared or ops.complete then return end
    start(s,id)
    a.left=a.left-1
    if o.check==1 then
        a.first=a.first-1
        if a.first==0 then nextGate(s,id) end
    elseif id==3 and a.left<=4 then reinforce(s,"interceptors") end
    if a.left>0 then return end
    a.cleared=s.tick
    a.success=true
    ops.cleared=ops.cleared+1
    ops.winners[ops.cleared]=id
    ops.message,ops.untilTick=id,s.tick+390
    event(s,a.name.."Win")
    if ops.cleared>=2 then ops.complete=s.tick else event(s,"firstWin") end
    if not blast then common.withdraw(s) end
end
local function fail(s,id)
    local ops=s.sipli
    local a=ops.zones[id]
    if ops.complete or a.cleared or a.failed then return end
    a.failed=s.tick
    ops.failed=ops.failed+1
    ops.message,ops.untilTick=7+id,s.tick+390
    event(s,a.name.."Lost")
    for _,o in ipairs(s.friends) do
        if o.zone==id then o.hold=true end
    end
    for _,o in ipairs(s.targets) do
        if o.zone==id and o.required and o.health>0 then
            o.required=false
            s.remaining=s.remaining-1
        end
    end
    if s.operation==id then s.operation=0 AC6Weapons.filterOperation(s) end
    if ops.failed>=2 then
        s.finale={phase="timeout",time=0,zones={},barto=true,lostOperations=true}
    end
end

local function assault(s,p)
    local ops=s.sipli
    if ops.sweepTick then return end
    common.disengage(s,p)
    ops.sweepTick,ops.message,ops.regroup=s.tick,nil,nil
    ops.events,ops.cars,ops.impactId={},{},nil
    s.targets,s.stations,s.enemyStations={},{},{}
    s.objectives,s.notice=0,0
    p.remainingTicks=20*60*120
    -- The two victorious formations converge. Units outside those
    -- operations keep their last locations, health and report identities.
    for _,o in ipairs(s.friends) do
        if o.zone and not ops.zones[o.zone].success then
            o.hold,o.vx,o.vy,o.vz=true,0,0,0
        elseif o.zone and o.health>0 then
            o.assistZone=4
            if o.model=="esm" or o==ops.snake then s.stations[#s.stations+1]=o end
        end
    end
    garrison(s,4,summit)
    flight(s,false,4,"f16",-4100,2280,11960,3)
    flight(s,false,4,"mir",4300,2450,11440,3)
    s.remaining=s.objectives
    ops.fortCount=s.objectives
end
local function finish(s,p)
    local ops=s.sipli
    AC6Finale.finishReplay(p,true)
    common.disengage(s,p,true)
    local wing=s.wingman and s.friends[s.wingman]
    local calls,ticks=AC6FortressRadio.home(s)
    local bonus=6500
    s.finale={phase="egress",barto=true,sipli=true,time=0,zones={},exitLeft=ticks,exitTicks=ticks,returnCalls=calls,
        score=AC6Finale.results(s).points+bonus,bonus=bonus,endTick=s.tick,damage=p.damage,
        left=p.remainingTicks,wing=wing and wing.health>0,operations=ops.zones,sweepTick=ops.sweepTick,
        sectorPoints=ops.points,track=ops.track}
end
-- Keep a distinct track for each squadron. A destroyed flight must not
-- teleport to its replacement when the objective list changes at the fort.
local leaders={windhover=3,avalanche=4,snake=5,warlock=6,quox=7}
local function sample(s,p,ops)
    local frames=ops.track
    local last=frames[#frames]
    if last and not ops.rejoined and s.tick-last[1]<120 and not (ops.sweepTick and s.remaining==0) then return end
    local wing=s.wingman and s.friends[s.wingman]
    local row={s.tick,p.x,p.y,p.z,damage=p.damage,wing=wing and wing.health>0}
    if ops.rejoined then row.cut,ops.rejoined=true,nil end
    local function add(i,o)
        if not i or not o or o.hold or o.unmarked or o.health<=0 then return end
        local n=i*3-1
        row[n],row[n+1],row[n+2]=o.x,o.y,o.z
    end
    add(2,s.friends[s.wingman])
    for _,o in ipairs(s.friends) do
        if o.callsign then add(leaders[o.callsign],o) end
    end
    add(8,ops.cars[1])
    for _,o in ipairs(s.targets) do
        if o.slot==1 then
            if o.model=="su33" then add(13,o)
            elseif o.zone==4 then add(o.model=="mir" and 14 or 15,o)
            elseif o.zone==3 and o.required then add(o.model=="mir" and 9 or 10,o)
            elseif o.zone==1 and o.model=="f4e" then add(11,o) end
        elseif o.rotor and o.flight==1 and not row[34] then add(12,o) end
    end
    if last and last[1]==s.tick then
        row.cut=row.cut or last.cut
        frames[#frames]=row
    else frames[#frames+1]=row end
end
function O.progress(s,p)
    local ops=s.sipli
    sample(s,p,ops)
    if ops.sweepTick then
        if s.remaining<=0 then
            finish(s,p)
        elseif not ops.strigonAt and s.tick-ops.sweepTick>=12*120 then
            ops.strigonAt=s.tick
            flight(s,false,4,"su33",-1470,2880,17250,2)
            event(s,"strigon")
        end
    elseif ops.complete then
        local age=s.tick-ops.complete
        if age>=1200 then assault(s,p)
        elseif age>=540 and not ops.regroup then
            ops.regroup=true
            common.disengage(s,p)
            s.targets,s.remaining={},0
        end
    end
end
function O.skip(s,p,n)
    local ops=s.sipli
    if not ops or not ops.barto or s.finale then return false end
    if n==4 or n==5 then
        if not ops.sweepTick then
            for id=1,3 do
                if ops.complete then break end
                if active(s,id) then O.skip(s,p,id) end
            end
            if not ops.complete then return false end
            assault(s,p)
        end
        if n==5 then
            for _,o in ipairs(s.targets) do
                if o.health>0 then AC6Weapons.damage(p,o,o.health,"skip") end
            end
            s.targets={}
            O.progress(s,p)
        end
        return true
    end
    if ops.sweepTick or ops.complete or not ops.zones[n] or not active(s,n) then return false end
    for _,o in ipairs(s.targets) do
        if o.zone==n and o.health>0 then AC6Weapons.damage(p,o,o.health,"skip") end
    end
    for _,list in ipairs({s.airMissiles,ops.shells,s.aaFire}) do
        for i=#list,1,-1 do
            local a=list[i]
            local o=s.targets[a.ally and a.target or a.source]
            if o and o.zone==n then table.remove(list,i) end
        end
    end
    return true
end

-- The column only enters the next pass when the previous gate falls.
-- Advance at 10 Hz, offset by vehicle, keeping each shell's lead velocity.
local function drive(s,o)
    local ops=s.sipli
    local lane=P.lanes[o.zone]
    local a=ops.zones[o.zone]
    local stop=ops.sweepTick and #lane or a.cleared and 15 or a.gate and 12 or 5
    local n=o.leg
    local target=lane[stop].arc-o.depth
    if o.arc>=target then o.vx,o.vy,o.vz=0,0,0 return end
    local speed=ops.sweepTick and 56 or a.gate and 46 or 49
    o.arc=min(target,o.arc+speed*.1)
    if o.arc>lane[n].arc then n=n+1 o.leg=n end
    local x,z=P.vehicle(lane,n,o.arc,o.lateral)
    local dx,dz=x-o.x,z-o.z
    local d=max(.0001,sqrt(dx*dx+dz*dz))
    local y=P.surface(x,z)+1.8
    o.vx,o.vy,o.vz=(x-o.x)*10,(y-o.y)*10,(z-o.z)*10
    o.headingX,o.headingZ=dx/d,dz/d
    o.x,o.y,o.z=x,y,z
end
local function pick(o,list,kind,radius)
    local best,escortTarget,limit=nil,nil,radius*radius
    local id=o.assistZone or o.zone
    for i=1,#list do
        local t=list[i]
        if t.health>0 and not t.hold and not t.unmarked and t.kind==kind and (t.assistZone or t.zone)==id then
            local d=distance(o,t)
            if d<limit then
                if t.role=="support" and id==3 then escortTarget=t else best,limit=t,d end
            end
        end
    end
    return best or escortTarget
end
local ranges={howitzer=5700,launcher=4550,gunpost=3050,pillbox=1180,train=3650,
    tank=1610,apc=1020,ifv=1320,ah64=2300}
local function groundAI(o,s,p,ally,other,fire)
    if o.model=="sam" then
        if distance(o,p)<2450^2 then fire(o,p,s,P,false,true) end
        return
    end
    if (s.tick+o.id)%12~=0 then return end
    if ally then drive(s,o) end
    local range=ranges[o.model]
    if not range or o.reload>s.tick then return end
    local air=o.model=="train" and o.car==1
    local t
    if not ally and air and distance(o,p)<range^2 then t=p
    else t=pick(o,other,air and "air" or "ground",range) end
    o.reload=s.tick+120
    if not t then return end
    if o.rotor then o.ax,o.az=t.x,t.z end
    if not common.fireShell(s,o,t,ally,p,P) then return end
    if ally then o.reload=s.tick+120*((s.sipli.sweepTick and 42 or 67)+o.id%11) end
    if o.model=="train" then o.reload=s.tick+1140 event(s,"trainFire") end
    if ally and o.model=="howitzer" and s.sipli.sweepTick then event(s,"gunsReady") end
    -- A working enemy radar directs the guns in its own valley. Destroying
    -- the installation immediately removes its targeting benefit.
    if not ally then
        for _,r in ipairs(s.enemyStations) do
            if r.health>0 and r.zone==o.zone and distance(o,r)<3900^2 then
                o.reload=s.tick+floor((o.reload-s.tick)*.73)
                break
            end
        end
    end
end
local function gunship(o,s)
    local ops=s.sipli
    local a=(s.tick-ops.rotors)/120*.098+o.id*1.59
    local dx=(ops.quoxX or 9400)+(o.flight==1 and -710 or 820)+500*sin(a)-o.x
    local dz=(ops.quoxZ or 3870)+910+540*cos(a)-o.z
    local f=min(1/192,54/(120*max(.01,sqrt(dx*dx+dz*dz))))
    local x,z=o.x+dx*f,o.z+dz*f
    local y=P.height(x,z)+170+sin(a*1.3)*45+o.id%4*18
    o.vx,o.vy,o.vz=120*(x-o.x),120*(y-o.y),120*(z-o.z)
    o.x,o.y,o.z=x,y,z
end
-- A racetrack over the centre saddle covers the attacking formations.
-- The radio and the pulsing radar disc both follow this actual aircraft.
local function support(o,s,fly)
    local ops=s.sipli
    local a=s.tick/120*.048
    local z=ops.sweepTick and 9290 or min(4080,-6140+s.tick*1.20)
    local x=ops.sweepTick and 0 or 930*sin(a*.37)
    if not ops.sweepTick then
        local n=ops.zones[1].success and 1 or ops.zones[2].success and -1 or 0
        x=x+n*3650
    end
    fly(o,x+3510*sin(a)-o.x,2250+130*sin(a*.6)-o.y,z+2290*cos(a)-o.z,175,.27)
end
local centres={{-7970,3060},{8730,3600},{-650,2640},{0,10600}}
local function patrol(o,s,p,ally,list,fly,intercept,evade,fire,assist)
    if ally and s.support then assist(o,s,p,P,s.support) return end
    local ops=s.sipli
    local zone=o.assistZone or o.zone
    local cx,cz=centres[zone][1],centres[zone][2]
    local r=o.ace and 7200 or zone==4 and 4750 or 5440
    if zone==3 and ops.snake.health>0 then
        cx,cz=ops.snake.x,ops.snake.z
    end
    local d=(o.x+o.vx*1.45-cx)^2+(o.z+o.vz*1.45-cz)^2
    if d>r^2 or o.returning and d>(r*.62)^2 then
        if not o.returning then
            o.engage,o.searchAt,o.breakUntil=nil,nil,nil
            o.returning=true
        end
        local speed=o.ace and 420 or ally and 324 or 258
        fly(o,cx-o.x,o.homeY-o.y,cz-o.z,speed,.69)
        return
    end
    o.returning=nil
    if not ally then
        if evade(o,s,p) then return end
        if (o.ace or o.slot==1) and distance(o,p)<(o.ace and 7400 or 3950)^2
            and (p.x-cx)^2+(p.z-cz)^2<r^2 then
            o.attackTime=s.tick/120
            intercept(o,p)
            fire(o,p,s,P,false,true)
            return
        end
    end
    if not o.searchAt or s.tick>=o.searchAt then
        local t
        if not ally and zone==3 and o.required and ops.snake.health>0 and o.slot%2==1 then
            t=ops.snake
        else
            t=pick(o,list,"air",4680)
            if not t and ally then t=pick(o,list,"ground",2980) end
        end
        o.engage=t and t.id
        o.searchAt=s.tick+120+o.id%41
    end
    local t=list[o.engage]
    if t and t.health>0 and not t.hold and not t.unmarked and (t.x-cx)^2+(t.z-cz)^2<(r+500)^2 then
        local h=t.kind=="ground" and 350 or 34*o.slot
        fly(o,t.x+t.vx-o.x,t.y+h-o.y,t.z+t.vz-o.z,o.ace and 343 or 253,.54)
        if fire(o,t,s,P,ally,false) then
            -- Paid support and the wingman use their own rate in assist().
            -- These intervals belong only to the autonomous patrol passes.
            if t==ops.snake then event(s,"snakeFire") end
            local seconds=ally and (t.kind=="ground" and 72 or 39) or t==ops.snake and 63 or 35
            o.nextShot=s.tick+(seconds+o.id%7)*120
        end
    else
        local a=o.id*2.4+s.tick/120*.09
        local h=zone==4 and 2200+o.slot*100 or min(2500,o.homeY)
        fly(o,cx+2080*cos(a)-o.x,h-o.y,cz+2370*sin(a)-o.z,225)
    end
end

local function monitor(s,p)
    local ops=s.sipli
    if ops.complete then return end
    local tick=s.tick
    local best,d2=0,4300^2
    local left,right
    for _,o in ipairs(s.friends) do
        if o.kind=="ground" and o.health>0 then
            if o.zone==1 then left=left or o else right=right or o end
        end
    end
    if not left then fail(s,1) end
    if not right then fail(s,2) end
    if ops.snake.health<=0 then fail(s,3)
    elseif ops.snake.health<=ops.snake.maxHealth*.5 then event(s,"snakeHurt") end
    if s.finale then return end
    if right then ops.quoxX,ops.quoxZ=right.x,right.z end
    for id=1,3 do
        local a=ops.zones[id]
        if active(s,id) then
            local lead=id==1 and left or id==2 and right or ops.snake
            if not a.started then
                local d=(lead.x-p.x)^2+(lead.z-p.z)^2
                if d<d2 then d2,best=d,id end
            elseif id<=2 then
                if lead.leg>=5 then event(s,a.name.."Near") end
                if a.gate and tick-a.gate>16*120 then event(s,a.name.."Move") end
                if a.left<=max(2,a.total*.25) then event(s,a.name.."Final") end
            end
        end
    end
    if best>0 and tick>19*120 then start(s,best) end
    if tick>=42*120 and active(s,ops.start) then start(s,ops.start) end
    if active(s,2) and (tick>=201*120 or ops.zones[2].left<=10) then reinforce(s,"rotors") end
    if active(s,3) and (tick>=94*120 or ops.zones[3].left<=5) then reinforce(s,"interceptors") end
end
function O.step(s,p,fly,intercept,evade,fire,assist,orient)
    local ops=s.sipli
    if s.tick%60==1 then
        for i=#ops.fires,1,-1 do
            local f=ops.fires[i]
            if s.tick-f.start>=f.life then table.remove(ops.fires,i) end
        end
    end
    if not ops.sweepTick and not ops.regroup then
        if s.tick%24==1 then monitor(s,p) end
        if s.finale then return end
        -- Shuttle on the exposed section between the two yards. Position
        -- is a distance along the polyline, never a shortcut across a bend.
        local u=(s.tick*.2) % 12000
        local sign=u<6000 and 1 or -1
        local travel=P.rail[8].start+(u<6000 and u or 12000-u)
        for _,o in ipairs(ops.cars) do
            if o.health>0 then train(o,travel-o.car*66,sign) end
        end
    end
    if ops.regroup then return end
    local function group(list,ally,other)
        for _,o in ipairs(list) do
            if o.health>0 and not o.hold and not o.reserve then
                if o.role then
                    if o.role=="wing" then
                        local order=s.support
                        if not order or order.wingOverride then order=s.wingOrder end
                        assist(o,s,p,P,order)
                    elseif o.role=="support" then support(o,s,fly)
                    else patrol(o,s,p,ally,other,fly,intercept,evade,fire,assist) end
                    -- A fast break can put a jet inside a sharp ridge before
                    -- its rate-limited climb catches up. Clear that crest.
                    local y=P.height(o.x,o.z)+(o.role=="wing" and 28 or 75)
                    if o.y<y then o.y,o.vy=y,max(0,o.vy) end
                    orient(o)
                else
                    if o.rotor then gunship(o,s) end
                    groundAI(o,s,p,ally,other,fire)
                end
            end
        end
    end
    group(s.targets,false,s.friends)
    group(s.friends,true,s.targets)
    common.shells(s,p)
end
AC6Fortress=O
