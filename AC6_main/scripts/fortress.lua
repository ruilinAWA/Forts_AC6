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
    bridge=300,train=400,gunpost=200,radar4=250,tunnel=200,radome=250,flak=150,ah64=300,mir=400,f16=320,f14=500,f18=340,f4e=240,su33=860}
local armour={tank=3,apc=2,aaa=2,howitzer=2,sam=2,launcher=2,gate=3,pillbox=4,armory=3,barracks=2,
    bridge=6,train=5,gunpost=3,radar4=3,tunnel=4,radome=2,flak=2,ah64=2,mir=3,f16=3,f14=3,f18=3,f4e=3,su33=5}
-- Site, wave, model, objective flag, then x/z pairs. Units at the next
-- checkpoint are visible as ordinary contacts until their road opens.
-- Keep the 34/20 friendly and 162/42 enemy ground/air briefing totals.
local signalX,signalZ=P.viaduct.point(-P.viaduct.halfSpan*(1-2/P.viaduct.spans),7)
local west={
    -- Blockhouse at the bend and a narrow line of bunkers across the road.
    {1,1,"apc",true,-15390,705,-15270,886},
    {1,1,"pillbox",true,-15740,550,-15420,1070,-15090,880,-14795,1295},
    {1,1,"gate",true,-15080,1130},
    {1,1,"tank",true,-14840,1470},
    {1,1,"watch",false,-15156,1150,-15018,1085},
    {1,1,"barracks",false,-15340,1220,-15270,1180},
    {1,1,"aaa",false,-15280,580,-14620,1340},
    {1,1,"armory",false,-14960,1590},
    {1,1,"water",false,-14876,1592},
    -- Independent spotters, guns, and an ESM site on the inner ridge.
    {2,1,"sam",false,-13180,2570,-11500,4610},
    {2,1,"aaa",false,-11830,6520},
    {2,1,"radar4",false,-6830,2780},
    {2,1,"antenna",false,-6890,2760},
    {2,1,"bridge",false,signalX,signalZ},
    {2,1,"train",false,0,0,0,0,0,0},
    -- Second compound beyond the viaduct, armour on the uphill exit.
    {3,2,"gate",true,-10080,7750},
    {3,2,"pillbox",true,-10470,7740,-9640,7630,-9380,8640},
    {3,2,"barracks",false,-9670,8750,-9660,8910},
    {3,2,"watch",false,-10140,7810,-10010,7700},
    {3,2,"water",false,-9700,8200},
    {3,2,"armory",false,-9760,8110},
    {3,2,"tank",true,-9950,8170,-9140,8480},
    {4,2,"tank",true,-9220,9230,-8960,9520},
    {4,2,"armory",false,-8710,9960},
    {4,2,"aaa",false,-9190,9660,-8730,9100},
    {4,2,"howitzer",false,-8560,9800,-8440,9740},
    {4,2,"radar4",false,670,10240},
    {4,2,"sam",false,-8230,10310}
}
local east={
    -- Quox: long yard parallel to the road; the eastern battery is higher.
    {1,1,"pillbox",true,14450,1620,13650,2130,14240,2740},
    {1,1,"gate",true,14010,2330},
    {1,1,"armory",true,14100,1970},
    {1,1,"watch",false,13940,2280,14076,2370},
    {1,1,"barracks",false,14450,2550,14570,2560},
    {1,1,"armory",false,14650,2730},
    {1,1,"water",false,14130,2560},
    {1,1,"tank",false,13960,2630},
    {1,1,"aaa",false,13930,1820,14650,2220},
    {1,1,"sam",false,15160,1840},
    {1,1,"vehicle",false,13680,2570,13220,3470},
    {2,1,"howitzer",true,15480,4720,15630,4860},
    {2,1,"howitzer",false,15320,4580,15740,5000},
    {2,1,"sam",false,15150,5270,14860,3880},
    {2,1,"radar4",false,4880,-290,720,5210},
    -- Two gun lines on opposite sides of the upper valley and a hilltop
    -- bunker. Helicopters come down the north side of the valley to Quox.
    {3,2,"howitzer",true,9420,8460,9580,8560,9760,8660,9930,8760},
    {3,2,"watch",false,9540,8970,9780,8150},
    {3,2,"gate",true,9810,8320},
    {3,2,"aaa",false,10130,8230,9350,8640},
    {3,2,"armory",false,10010,9000},
    {3,2,"barracks",false,10130,8870},
    {3,2,"tank",false,10390,7730,9920,7920},
    {3,2,"launcher",false,9010,9270},
    {4,2,"pillbox",true,8170,11550,8950,11950},
    {4,2,"gunpost",true,9680,12520},
    {4,2,"aaa",false,8320,12160},
    {4,2,"sam",false,7490,11660,9130,12510},
    {4,2,"antenna",false,9990,9610}
}
local summit={
    -- 09:01 tactical map: heavier western battery and two northern bunkers.
    {1,0,"howitzer",true,-2190,19760,-2060,19820,-1920,19910,-1780,19995},
    {1,0,"howitzer",true,-2330,20570,-2210,20650,-2070,20710,-1920,20780},
    {1,0,"tunnel",true,-3100,21670},
    {1,0,"gunpost",true,-1440,20600},
    {1,0,"aaa",false,-2250,20080,-1890,20990,-2930,21480},
    {1,0,"sam",false,-3270,20650,-1030,20420},
    {1,0,"flak",false,-1330,21120,-2880,19400},
    {1,0,"armory",false,-2000,21420},
    {1,0,"vehicle",false,-2090,21480},
    -- South-east lower battery, tunnel mouths and protected magazines.
    {2,0,"howitzer",true,1380,18560,1540,18620,1690,18690,1850,18770},
    {2,0,"howitzer",true,1700,19220,1850,19280,2010,19340,2170,19400},
    {2,0,"tunnel",true,840,18130},
    {2,0,"flak",true,2150,18070},
    {2,0,"aaa",false,2520,18760,1180,19120,1850,19810},
    {2,0,"sam",false,2870,19570,1030,18620},
    {2,0,"container",false,2010,19950,2120,19960,2190,19970},
    {2,0,"tank",false,2400,19200,1760,18560},
    -- Central ridge separates the radio relay from the high eastern shoulder.
    {3,0,"radome",true,4390,22900},
    {3,0,"tunnel",true,4620,22420},
    {3,0,"gunpost",true,3850,22330},
    {3,0,"sam",true,3990,23480},
    {3,0,"flak",false,4110,22640,3670,22210},
    {3,0,"aaa",false,4400,22550,4290,23180},
    {3,0,"antenna",false,4480,22940},
    {3,0,"container",false,4090,23010},
    {3,0,"vehicle",false,4330,22400},
    -- Inner crest. A service road links the lower yards to the final guns.
    {4,0,"howitzer",true,1990,24770,2140,24870,2270,24940,2410,25010},
    {4,0,"radar4",true,-190,23680},
    {4,0,"flak",true,1470,24290},
    {4,0,"sam",false,-820,22800,2380,24100},
    {4,0,"aaa",false,2010,24010,800,23630,350,23070},
    {4,0,"barracks",false,1780,24510,1940,24580},
    {4,0,"armory",false,810,22950,2670,24660},
    {4,0,"launcher",false,-490,23030,-340,23140},
    {4,0,"watch",false,1800,23990,1260,24310},
    {4,0,"water",false,550,22900}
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
    local h=model=="watch" and 8 or (model=="barracks" or model=="armory" or model=="radar4" or model=="radome" or model=="tunnel") and 5 or 1.8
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
            if o.required and o.check==2 then o.required,o.nextWave=false,true end
            -- The rail line remains in service after Warlock takes the pass.
            -- It belongs to the railway, not to either road checkpoint.
            if o.model=="bridge" then
                o.railway=true
                o.headingX,o.headingZ=1/sqrt(2),-1/sqrt(2)
            elseif o.model=="howitzer" then
                -- Fixed guns fire down the road. A moving allied battery
                -- keeps its own mobile carriage instead of a revetment.
                o.pit=true
                local x,z=o.x,o.z
                local aim=zone==1 and -9800 or zone==2 and 13900 or x<0 and -4580 or 4350
                local dx=aim-x
                local dz=zone==4 and 15400-z or min(-1700,1400-z)
                local len=sqrt(dx*dx+dz*dz)
                o.headingX,o.headingZ=dx/len,dz/len
            elseif o.model=="tunnel" then
                -- Align the mouth to the fall line; the retaining walls
                -- then sit across, rather than along, the steep bank.
                local x,z=o.x,o.z
                local dx=P.height(x-28,z)-P.height(x+28,z)
                local dz=P.height(x,z-28)-P.height(x,z+28)
                local slope=sqrt(dx*dx+dz*dz)
                if slope>.3 then o.headingX,o.headingZ=dx/slope,dz/slope end
            elseif o.model=="gate" then
                local lane=P.lanes[zone]
                for k=2,#lane do
                    local b=lane[k]
                    if b[1]==o.x and b[2]==o.z then
                        o.headingX,o.headingZ=b.nz,-b.nx
                        break
                    end
                end
            end
            if o.model=="radar4" then o.esmRadius=3900 s.enemyStations[#s.enemyStations+1]=o end
            if o.model~="train" then
                -- Compact site records survive regrouping without retaining
                -- the target itself or its combat / seeker references.
                local sites=s.replay.sites
                o.site={x=o.x,y=o.y,z=o.z,zone=zone,model=o.model}
                sites[#sites+1]=o.site
            else
                o.railway,o.car=true,(i-5)/2
                ops.cars[#ops.cars+1]=o
                train(o,P.shuttle.mid-66*o.car,1)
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
-- Two approach corridors, each used by a pair of independently led
-- elements. Keep each lead's replay channel even when its wing takes over.
local function interceptPair(s,id,model,x,y,z,lane,wave)
    local side=id%2==1 and -1 or 1
    local lead=jet(s,false,3,model,x,y,z,1,nil,true)
    -- Initially southbound, so the aircraft's right vector points west.
    local wing=jet(s,false,3,model,x-side*135,y+45,z+165,2,nil,true)
    wing.lead,wing.side=lead,side
    lead.pair,wing.pair=id,id
    lead.lane,wing.lane=lane,lane
    if wave then
        lead.reserve,wing.reserve=wave,wave
        lead.unmarked,wing.unmarked=true,true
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
    local snake=jet(s,true,3,"snake",-4000,3540,-11340,1,"snake")
    snake.role,snake.vz,snake.esmRadius="support",165,4550
    snake.rx,snake.ry,snake.rz,snake.ux,snake.uy,snake.uz,snake.fx,snake.fy,snake.fz=1,0,0,0,1,0,0,0,1
    ops.snake=snake
    s.stations[#s.stations+1]=snake
    -- 20 friendly aircraft including Garuda 2. Only fighters join a paid
    -- coordinated attack. The ESM aircraft always keeps flying its orbit.
    -- Distant escorts remain behind the two lead flights at entry.
    flight(s,true,1,"f16",p.x-1520,p.y+130,p.z+950,4,"windhover")
    flight(s,true,2,"f18",p.x+1580,p.y+75,p.z+930,4,"avalanche")
    flight(s,true,1,"f16",-21900,2280,-9500,3,"saker")
    flight(s,true,2,"f18",13500,2310,-9750,3,"blizzard")
    flight(s,true,3,"f16",-4250,3050,-14600,4)
    -- The fighter screen guards the pass. Snake Pit is attacked down the
    -- central valley, independently of the two ground checkpoints.
    flight(s,false,1,"f4e",-10650,2360,10240,3)
    flight(s,false,1,"f16",-13300,2260,5350,3)
    flight(s,false,2,"f4e",9200,2550,10540,3)
    flight(s,false,2,"f16",13400,2110,4950,3)
    interceptPair(s,1,"f14",-7690,4230,22230,-2280)
    interceptPair(s,2,"f14",-4070,4520,23570,510)
    interceptPair(s,3,"f18",915,4190,19320,-730,"interceptors")
    interceptPair(s,4,"f18",4585,4450,20980,2170,"interceptors")
    flight(s,false,3,"f4e",-4630,2970,3300,3)
    flight(s,false,3,"f4e",3670,2950,820,3)
    for i=0,7 do
        local x,z=10400+(i%4)*215+(i<4 and 0 or 1220),8380+(i%2)*190+(i<4 and 0 or -640)
        local o=spawn(s,false,2,"air","ah64",x,P.height(x,z)+170,z,i<4)
        o.rotor,o.flight,o.reserve,o.unmarked=true,i<4 and 1 or 2,"rotors",true
        o.check=2
        if o.required then o.required,o.nextWave=false,true end
        o.vz,o.reload=-35,0
        o.ax,o.az=x,z-100
    end
    s.remaining=s.objectives
end
local function event(s,name)
    local a=s.sipli.events
    if not a[name] then a[name]=s.tick end
end
-- Battle reports are one-shot events, not a fixed soundtrack. Never let a
-- debug clear or an unspawned reserve generate a casualty transmission.
function O.damageEvent(s,o)
    local a=s.sipli
    if not a or a.sweepTick or a.complete or not a.zones[o.zone] or a.zones[o.zone].failed then return end
    if o.model=="bridge" and o.health==0 then
        -- Hitting the signal cabin disables rail movement. The architectural
        -- span stays in place, including its solid deck and underpass.
        a.railStopped=true
        for _,car in ipairs(a.cars) do car.vx,car.vz=0,0 end
    elseif o.model=="train" and o.health==0 then
        event(s,"railHit")
    elseif o.rotor and o.health==0 then
        a.rotorsDown=(a.rotorsDown or 0)+1
        if a.rotorsDown>=4 then event(s,"rotorsLow") end
    elseif o.kind=="air" and not o.rotor then
        if o.health==0 and o.slot==3 then event(s,"thirdDown")
        elseif o.health>0 then
            event(s,o.health==1 and "jetFuel" or "jetCanopy")
        end
    elseif o.kind=="ground" then
        if o.zone==2 and a.zones[2].gate then event(s,"eastHit")
        elseif o.zone==1 and not a.zones[1].gate then event(s,"westHit") end
    end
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
    -- A pre-emptive strike may already have destroyed part of wave two.
    -- Promote only surviving units. Health and objective counts never reset.
    a.gate=s.tick
    for _,o in ipairs(s.targets) do
        if o.zone==id and o.nextWave then
            o.required,o.nextWave=o.health>0,nil
        end
    end
    s.scan=0
    event(s,a.name.."Gate")
    event(s,a.name.."Move")
    if id==2 then reinforce(s,"rotors") end
end
function O.destroyed(s,o,blast)
    local ops=s.sipli
    if ops.sweepTick then
        local n,m=s.remaining,s.objectives
        if n<=m*.65 then event(s,"weakened") end
        if n<=m*.46 then event(s,"withdrawal") end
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
        if o.zone==id and (o.required or o.nextWave) and o.health>0 then
            o.required,o.nextWave=false,nil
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
    p.returnAt=nil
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
    flight(s,false,4,"f16",-4500,2980,22500,3)
    flight(s,false,4,"mir",5650,3120,21180,3)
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
local strikeTracks={9,16,10,17}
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
            elseif o.pair and o.required then add(strikeTracks[o.pair],o)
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
            flight(s,false,4,"su33",-3210,4080,31200,2)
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
    local stops=P.stops[o.zone]
    local stop=ops.sweepTick and #lane or a.cleared and stops[3] or a.gate and stops[2] or stops[1]
    local n=o.leg
    local target=lane[stop].arc-o.depth
    if o.arc>=target then o.vx,o.vy,o.vz=0,0,0 return end
    local speed=ops.sweepTick and 84 or a.cleared and 99 or a.gate and 72 or o.zone==1 and 85 or 51
    o.arc=min(target,o.arc+speed*.1)
    if o.arc>lane[n].arc then n=n+1 o.leg=n end
    local x,z=P.vehicle(lane,n,o.arc,o.lateral)
    local dx,dz=x-o.x,z-o.z
    local d=max(.0001,sqrt(dx*dx+dz*dz))
    local y=P.height(x,z)+1.8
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
    local dx=(ops.quoxX or 12800)+(o.flight==1 and -710 or 820)+500*sin(a)-o.x
    local dz=(ops.quoxZ or 4300)+910+540*cos(a)-o.z
    local f=min(1/192,54/(120*max(.01,sqrt(dx*dx+dz*dz))))
    local x,z=o.x+dx*f,o.z+dz*f
    local y=P.height(x,z)+170+sin(a*1.3)*45+o.id%4*18
    o.vx,o.vy,o.vz=120*(x-o.x),120*(y-o.y),120*(z-o.z)
    o.x,o.y,o.z=x,y,z
end
-- Snake Pit enters ahead of start 3, crosses Warlock, then turns back
-- along the two roadheads to Quox. A saved leg also survives resupply.
local racetrack={{-4030,-3810},{-5850,-3160},{-6420,-1260},{-5190,490},
    {-2780,-210},{-3470,-2050},{-5500,-1010},{-8550,1490},
    {-13050,910},{-13500,-530},{-11440,-1850},{-2500,-610},{5700,1750},
    {10840,4170},{11410,5960},{9720,7230},{1470,5510},{-7420,5040}}
local function support(o,s,fly)
    local ops=s.sipli
    local a=s.tick/120*.048
    local x,z
    if ops.sweepTick then
        x,z=4300*sin(a),13500+2550*cos(a)
    else
        local i=o.leg or 1
        local t=racetrack[i]
        if (t[1]-o.x)^2+(t[2]-o.z)^2<890^2 then
            i=i<#racetrack and i+1 or 9
            o.leg=i
            t=racetrack[i]
        end
        x,z=t[1],t[2]
    end
    fly(o,x-o.x,3030+180*sin(a*.6)-o.y,z-o.z,196,.27)
end
local centres={{-12300,5530},{12300,6100},{-1200,4780},{400,21600}}
-- Fly the offset in the lead's moving frame. Use the ordinary rate and
-- acceleration limits, including terrain clearance, even after a break.
local function coverLead(o,s,fly,fire)
    local lead=o.lead
    local speed=max(1,sqrt(lead.vx*lead.vx+lead.vz*lead.vz))
    local x,z=lead.vx/speed,lead.vz/speed
    local dx=lead.x-o.x+135*o.side*z-165*x
    local dz=lead.z-o.z-135*o.side*x-165*z
    local wanted=min(398,max(184,speed+(dx*x+dz*z)*.68))
    fly(o,dx+lead.vx*.95,lead.y+45+lead.vy-o.y,dz+lead.vz*.95,wanted,.82)
    if s.tick<(o.nextShot or 0) then return end
    if not o.searchAt or s.tick>=o.searchAt then
        local t=pick(o,s.friends,"air",3700)
        o.engage=t and t.id
        o.searchAt=s.tick+90+o.id%29
    end
    -- The wing screens the escort fighters. It takes over the strike
    -- only if the lead is lost, rather than doubling the ESM volley.
    local t=s.friends[o.engage]
    if t and t~=s.sipli.snake and t.health>0 and not t.hold and not t.unmarked and fire(o,t,s,P,false,false) then
        o.nextShot=s.tick+(35+o.id%7)*120
    end
end
local function patrol(o,s,p,ally,list,fly,intercept,evade,fire,assist)
    if ally and s.support then assist(o,s,p,P,s.support) return end
    local ops=s.sipli
    local zone=o.assistZone or o.zone
    local cx,cz=centres[zone][1],centres[zone][2]
    local r=o.ace and 7800 or zone==4 and 5450 or 6220
    if zone==3 and ops.snake.health>0 then
        cx,cz=ops.snake.x,ops.snake.z
    end
    if o.lead then
        if o.lead.health>0 then
            if not evade(o,s,p) then coverLead(o,s,fly,fire) end
            return
        end
        o.lead,o.slot,o.engage,o.searchAt=nil,1,nil,nil
    end
    local d=(o.x+o.vx*1.45-cx)^2+(o.z+o.vz*1.45-cz)^2
    if d>r^2 or o.returning and d>(r*.62)^2 then
        if not o.returning then
            o.engage,o.searchAt,o.breakUntil=nil,nil,nil
            o.returning=true
        end
        local speed=o.ace and 420 or ally and 324 or 258
        -- Hold four separate lanes up to the merge, then attack the
        -- moving ESM aircraft itself rather than an offset waypoint.
        local lane=o.lane and o.lane*min(1,d/(r*r)) or 0
        fly(o,cx+lane-o.x,o.homeY-o.y,cz-o.z,speed,.69)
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
        if o.pair and t==ops.snake and s.tick+9*120<o.nextShot then
            -- Re-form in four different quadrants during the reload.
            -- A single pursuit point stacks all eight aircraft on the ESM.
            local a=(o.pair-1)*math.pi*.5+s.tick*.00065
            fly(o,cx+2680*cos(a)-o.x,t.y+140*o.pair-o.y,cz+2680*sin(a)-o.z,308,.54)
            return
        end
        local h=o.pair and o.pair*102 or t.kind=="ground" and 350 or 34*o.slot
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
            end
            if id<=2 then
                local gap=P.lanes[id][P.stops[id][1]].arc-lead.arc
                if not a.gate then
                    if gap<=(id==1 and 1100 or 3910) then event(s,a.name.."Near") end
                    if gap<=120 then event(s,a.name.."Gate") end
                end
                if a.gate and a.left<=max(2,a.total*.25) then event(s,a.name.."Final") end
            end
        end
    end
    if best>0 and tick>19*120 then start(s,best) end
    if tick>=42*120 and active(s,ops.start) then start(s,ops.start) end
    if tick>=47*120 and active(s,1) then event(s,"westDeploy") end
    if active(s,3) and (ops.zones[3].started or ops.snake.z>=-2200) then event(s,"snakeApproach") end
    if active(s,2) and (tick>=188*120 or ops.zones[2].left<=10) then reinforce(s,"rotors") end
    if active(s,3) and (tick>=40*120 or ops.zones[3].left<=5) then reinforce(s,"interceptors") end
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
        local span=P.shuttle.reach*2
        local u=(s.tick*.2+P.shuttle.reach) % (span*2)
        local sign=u<span and 1 or -1
        local travel=P.shuttle.mid-P.shuttle.reach+(u<span and u or span*2-u)
        for _,o in ipairs(ops.cars) do
            if not ops.railStopped and o.health>0 then train(o,travel-o.car*66,sign) end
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
                    local y=P.flightFloor(o.x,o.z)+(o.role=="wing" and 28 or 75)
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
