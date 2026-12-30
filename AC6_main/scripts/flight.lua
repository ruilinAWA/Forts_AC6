-- Local, arcade flight model. Right / up / forward form a moving orthonormal basis.
local F = {}
local sin, cos, sqrt, min, max = math.sin, math.cos, math.sqrt, math.min, math.max
-- In-game F-16C readouts. Keep the original islands, cloud spacing and
-- travel time at the new trim speed, with sea level still at world Y=0.
local spec={
    name="F-16C", takeoff=170, low=4350, high=30000, cruiseLow=332, cruiseHigh=343,
    maxLow=955, maxHigh=1010, warning=39000, ceiling=42000,
    rollRate=2.45, response=8, pitchRate=.94, yawRate=.43, reheat=true, power=87, dry=50,
    bankTurn=math.rad(4.2), bankDrop=math.rad(2.8),
    gunInterval=15, gunMount={x=-1.55,y=.16,z=3.3},
    minimum=90, easyMinimum=220, stall=200, drop=120, caution=250, highGFactor=1.65, spool=.90, brakeTime=.72, releaseTime=.65, reheatDelay=.10
}
F.spec=spec
-- Flight handling is local to the pilot. Neither previewing another type
-- nor changing the wingman's stores should alter the player's controls.
local function typeSpec(changes)
    for k,v in pairs(spec) do if changes[k]==nil then changes[k]=v end end
    return changes
end
F.types={spec,
    typeSpec{name="Mirage2000-5",gunMount={x=.65,y=-.50,z=1.85,twin=true},rollRate=math.rad(200),response=11,pitchRate=1.04,yawRate=.49,
        bankTurn=math.rad(5.0),bankDrop=math.rad(2.1),
        maxLow=1128,maxHigh=1190,cruiseLow=348,cruiseHigh=361,power=98,spool=.78},
    typeSpec{name="A-10A",gunInterval=10,gunMount={x=0,y=-.51,z=8.31},rollRate=1.72,response=6.8,pitchRate=.82,yawRate=.41,
        bankTurn=math.rad(3.5),bankDrop=math.rad(3.7),
        maxLow=870,maxHigh=894,cruiseLow=290,cruiseHigh=303,reheat=false,dry=60,
        spool=1.02,stall=155,drop=100,caution=188,easyMinimum=180}}
function F.aircraft(p)
    return F.types[p and p.weapons and p.weapons.plane] or spec
end
-- Left/right pairs, numbered outboard first. Shared by the parked model,
-- chase layers, orbit, release prediction and the actual separation.
local function stations(rows)
    local t={}
    for _,v in ipairs(rows) do
        for side=-1,1,2 do t[#t+1]={x=side*v[1],y=v[2],z=v[3]} end
    end
    return t
end
F.types[2].mounts=stations({{4.28,-.54,-3.0},{3.1,-.57,-2.4},{1.86,-.60,-1.85}})
F.types[3].mounts=stations({{7.4,-.61,-.46},{5.78,-.65,-.37},{4.15,-.69,-.28}})
function F.mount(p,slot)
    local plane=F.types[p.plane or (p.weapons and p.weapons.plane)]
    return (plane and plane.mounts or AC6Mesh.mounts)[slot]
end
-- Local offsets of the three tubes on each rocket launcher, seen from aft.
-- Share these with the chase mesh, orbit camera, hangar and live releases.
F.rocketTubes={{-.217,.05},{.217,.05},{0,-.326}}
F.rocketRadius=.188
-- Alternate right/left, outboard before inboard. Shared by the missile
-- salvo and the four triple launchers on the A-10.
F.rippleOrder={4,3,6,5}
-- Flight geometry, collision and travel are in metres. Bay ALT and target
-- distance use the same feet scale. Keep this separate from island altitudes.
F.metresPerFoot=.3048
F.feetPerMetre=1/F.metresPerFoot
local islandScale=spec.low/340
local speedScale=175/spec.cruiseLow
F.speedScale=speedScale
-- Keep the HUD, speed tables and ceiling in the same units on each map.
function F.altitude(y,p) return min(spec.ceiling,max(0,y*(p and p.altScale or islandScale))) end
function F.worldY(altitude,p) return altitude/(p and p.altScale or islandScale) end
function F.limits(altitude,p)
    local spec=F.aircraft(p)
    local t=(min(spec.ceiling,max(0,altitude))-spec.low)/(spec.high-spec.low)
    return spec.cruiseLow+(spec.cruiseHigh-spec.cruiseLow)*t,
           spec.maxLow+(spec.maxHigh-spec.maxLow)*t
end

-- Cubic ease-in/ease-out. On reversal the new curve starts at the current
-- deflection, even if the previous transition was interrupted halfway.
local function lever(p,command,dt)
    local spec=F.aircraft(p)
    if command~=p.command then
        p.command,p.leverStart,p.leverTime=command,p.throttle,0
        local span=math.abs(command-p.throttle)
        local duration=command==0 and spec.releaseTime or (command<0 and spec.brakeTime or spec.spool)
        p.leverDuration=duration*max(.25,min(1,span))
    end
    p.leverTime=min(2,p.leverTime+dt)
    if p.throttle~=command then
        local t=min(1,p.leverTime/p.leverDuration)
        if t>=.99999 then
            p.throttle=command
        else
            p.throttle=p.leverStart+(command-p.leverStart)*t*t*(3-2*t)
        end
    end
    p.afterburner=spec.reheat and command==1 and p.throttle==1
        and p.leverTime+1e-5>=p.leverDuration+spec.reheatDelay
end

-- Near a limit, scale the rate with sqrt(remaining distance). This eases
-- the approach but reaches the exact limit in finite time.
local function approach(speed,target,rate,band,dt)
    local gap=target-speed
    local distance=math.abs(gap)
    if distance==0 then return target end
    if distance<band then rate=rate*sqrt(distance/band) end
    local step=min(distance,rate*dt)
    if step==distance then return target end
    return speed+(gap<0 and -step or step)
end
local function axis(k,a,b)
    return (k[a] and 1 or 0) - (k[b] and 1 or 0)
end
-- Drive the same hinges even while the gear constrains the airframe.
local function controls(p,roll,pitch,yaw,boost,dt)
    local spec=F.aircraft(p)
    local response = 1 - math.exp(-spec.response*dt)
    p.roll = p.roll + (roll*spec.rollRate-p.roll)*response
    p.pitch = p.pitch + (pitch*spec.pitchRate*boost-p.pitch)*response
    p.yaw = p.yaw + (yaw*spec.yawRate*boost-p.yaw)*response
end
function F.stallSpeed(p)
    local spec=F.aircraft(p)
    return p.gear and spec.takeoff or spec.stall
end
function F.retract(p,dt)
    if not p.gear then return end
    -- Begin once firmly airborne. The struts travel to their stops in
    -- 1.65 s, independent of FPS. Only a fully stowed gear restores 200.
    if not p.gearTime and F.altitude(p.y,p)<200 then return end
    p.gearTime=(p.gearTime or 0)+dt
    local t=min(1,p.gearTime/1.65)
    p.gear=1-t*t*(3-2*t)
    if t>=1 then p.gear,p.gearTime=nil,nil end
end
-- Wheel roll uses the same throttle bindings and spool as normal flight.
function F.runway(p,k,dt)
    local power=k.shift or k.leftshift or k.rightshift or k.lshift or k.rshift
    local brake=k.ctrl or k.control or k.leftcontrol or k.rightcontrol or k.lctrl or k.rctrl
    lever(p,brake and -1 or power and 1 or 0,dt)
    local rate=brake and -38 or power and 14*max(0,p.throttle) or -4
    p.speed=max(0,p.speed+rate*dt)
    -- Nose-wheel steering on the ground. The gear supports the wings
    -- and tail until lift-off. Throttle and braking remain independent.
    local rudder,stick,pitch=axis(k,"e","q"),axis(k,"d","a"),axis(k,"s","w")
    controls(p,stick,pitch,rudder,1,dt)
    local steering=rudder~=0 and rudder or stick
    local steerRate=min(p.speed/36,1)*.48/(1+(p.speed/100)^2)
    local yaw=math.atan2(p.fx,p.fz)+steering*steerRate*dt
    local x,z=sin(yaw),cos(yaw)
    local d=p.speed*speedScale*dt
    p.x,p.z=p.x+x*d,p.z+z*d
    p.heading=math.deg(yaw)%360
    local nose=math.asin(p.fy)
    local target=max(0,pitch)*min(1,p.speed/spec.takeoff)^2*.10
    nose=nose+(target-nose)*(1-math.exp(-dt*7))
    local u,v=sin(nose),cos(nose)
    p.fx,p.fy,p.fz=x*v,u,z*v
    p.rx,p.ry,p.rz=z,0,-x
    p.ux,p.uy,p.uz=-x*u,v,-z*u
    p.y=F.worldY(5,p)+max(0,u*4.7)
end
local function engine(p,k,dt)
    local spec=F.aircraft(p)
    local shift=k.shift or k.leftshift or k.rightshift or k.lshift or k.rshift
    local ctrl=k.ctrl or k.control or k.leftcontrol or k.rightcontrol or k.lctrl or k.rctrl
    p.highG=not not (shift and ctrl)
    local trim,limit=F.limits(F.altitude(p.y,p),p)
    local minimum=p.easyFlight and spec.easyMinimum or spec.minimum
    -- At the return field the wheels stay out until 1,300 ft. Keep the
    -- runway acceleration into the climb instead of jumping to combat thrust.
    local departing=p.atBase and p.gear and not p.approach
    if departing then limit=310 end
    local command=p.highG and 1 or ctrl and -1 or shift and 1 or 0
    if p.easyFlight and command<0 and p.speed<=minimum then
        -- Release the brake without alternating between braking and cruise.
        command,trim=0,minimum
    end
    lever(p,command,dt)
    if command<0 then
        p.speed=approach(p.speed,minimum,12+133*max(0,-p.throttle),75,dt)
    elseif command>0 then
        local rate=p.afterburner and spec.power or 8+(spec.dry-8)*max(0,p.throttle)
        if departing then rate=min(rate,.08*(limit-p.speed)) end
        -- High G keeps the engine at full command. Only a change in
        -- flight direction costs energy, never a bank or a held chord.
        if p.highG then
            local pitch=(k.s and 1 or 0)-(k.w and 1 or 0)
            local yaw=(k.e and 1 or 0)-(k.q and 1 or 0)
            local load=sqrt((pitch*p.pitch/spec.pitchRate)^2+(yaw*p.yaw/spec.yawRate)^2)
            local pull=min(1,max(0,(load-.10)/.90))
            rate=rate-(rate+141)*pull
        end
        if rate<0 then p.speed=approach(p.speed,minimum,-rate,75,dt)
        else p.speed=approach(p.speed,limit,rate,departing and 1 or 160,dt) end
    elseif not p.atBase then
        -- The readout retracts smoothly, but speed starts returning to
        -- the current altitude's trim as soon as the key is released.
        p.speed=approach(p.speed,trim,44,135,dt)
    end
    p.speed=min(limit,p.speed)
end
local function unit(x,y,z)
    local k = 1 / sqrt(x*x+y*y+z*z)
    return x*k,y*k,z*k
end

function F.reset(p)
    p.easyFlight=false
    p.runway,p.rotation,p.liftAssist=nil,nil,nil
    p.gear,p.gearTime=nil,nil
    p.altScale=islandScale
    p.x,p.y,p.z = 0, 340, 0
    p.rx,p.ry,p.rz = 1,0,0
    p.ux,p.uy,p.uz = 0,1,0
    p.fx,p.fy,p.fz = 0,0,1
    p.speed,p.roll,p.pitch,p.yaw = spec.cruiseLow,0,0,0
    p.throttle,p.afterburner=0,false
    p.command,p.leverStart,p.leverTime,p.leverDuration=0,0,0,1
    p.heading=0
    p.levelRoll,p.levelPitch=0,0
    p.trackX,p.trackY,p.trackZ=nil,nil,nil
    p.autoPilot,p.highG,p.stalled,p.sink=false,false,false,0
end

-- Damped horizon assist, independent of the body-axis stick rates.
-- Keep correcting along the horizon even when the aircraft is inverted.
local function recover(p,dt)
    local spec=F.aircraft(p)
    local h=sqrt(p.fx*p.fx+p.fz*p.fz)
    local x,z
    if h>.00001 then x,z=p.fx/h,p.fz/h
    else x,z=sin(math.rad(p.heading)),cos(math.rad(p.heading)) end
    local climb=math.atan2(p.fy,h)
    local bank=math.atan2(-p.ry,p.uy)
    local rollRate,pitchRate=0,0
    if p.autoPilot then
        -- At the inverted seam continue the existing recovery direction.
        if math.abs(bank)>3.08 and p.levelRoll*bank>0 then bank=-bank end
        rollRate=max(-2.04,min(2.04,-3.8*bank))
        pitchRate=max(-.80,min(.80,-3.8*climb))
    end
    if not p.easyFlight and p.speed<spec.drop then
        pitchRate=min(0,max(-.85,(-1.25-climb)*3.8))
    end
    local response=1-math.exp(-dt/.078)
    p.levelRoll=p.levelRoll+(rollRate-p.levelRoll)*response
    p.levelPitch=p.levelPitch+(pitchRate-p.levelPitch)*response
    if math.abs(p.levelRoll)<1e-6 and rollRate==0 then p.levelRoll=0 end
    if math.abs(p.levelPitch)<1e-6 and pitchRate==0 then p.levelPitch=0 end
    bank=bank+p.levelRoll*dt
    climb=climb+p.levelPitch*dt
    local c,s=cos(climb),sin(climb)
    local a,b=cos(bank),sin(bank)
    p.fx,p.fy,p.fz=x*c,s,z*c
    p.rx,p.ry,p.rz=z*a+x*s*b,-c*b,-x*a+z*s*b
    p.ux,p.uy,p.uz=z*b-x*s*a,c*a,-x*b-z*s*a
end

-- Lift the longest airframe probe clear of the surface. Preserve the
-- horizontal bearing and bank, but redirect both the nose and velocity.
function F.bounce(p,hill)
    local a=math.atan2(p.fx,p.fz)
    local bank=math.atan2(-p.ry,p.uy)
    local x,z=sin(a),cos(a)
    local climb=max(hill and .63 or .25,min(1.1,math.abs(p.trackY or p.fy)))
    local s,c=sin(climb),cos(climb)
    local u,v=cos(bank),sin(bank)
    p.y=hill and p.y+9 or max(p.y,8.5)
    p.fx,p.fy,p.fz=x*c,s,z*c
    p.rx,p.ry,p.rz=z*u+x*s*v,-c*v,-x*u+z*s*v
    p.ux,p.uy,p.uz=z*v-x*s*u,c*u,-x*v-z*s*u
    p.trackX,p.trackY,p.trackZ=p.fx,p.fy,p.fz
    p.pitch,p.levelPitch=0,0
end

function F.step(p,k,dt)
    local spec=F.aircraft(p)
    local roll = axis(k,"d","a")
    local pitch = axis(k,"s","w")
    local yaw = axis(k,"e","q")
    p.autoPilot=not p.atBase and not not (k.q and k.e)
    engine(p,k,dt)
    -- The opening runway in M02 retains its own rotation behaviour.
    if p.liftAssist and not p.atBase then
        if pitch~=0 or p.autoPilot then p.liftAssist=nil
        else pitch=min(.25,max(0,(.14-p.fy)*3.8)) end
    end
    local boost=p.highG and spec.highGFactor or 1
    local drop=not p.easyFlight and p.speed<spec.drop
    if drop then pitch,yaw,p.pitch,p.yaw=0,0,0,0 end
    controls(p,roll,pitch,yaw,boost,dt)
    local rx,ry,rz = p.rx,p.ry,p.rz
    local ux,uy,uz = p.ux,p.uy,p.uz
    local fx,fy,fz = p.fx,p.fy,p.fz
    -- Rotate about local axes. No pitch limit or inversion special case.
    local a = p.roll*dt
    local c,s = cos(a),sin(a)
    rx,ux = rx*c-ux*s, ux*c+rx*s
    ry,uy = ry*c-uy*s, uy*c+ry*s
    rz,uz = rz*c-uz*s, uz*c+rz*s
    a = p.pitch*dt
    c,s = cos(a),sin(a)
    fx,fy,fz = fx*c+ux*s,fy*c+uy*s,fz*c+uz*s
    a = p.yaw*dt
    c,s = cos(a),sin(a)
    fx,fy,fz = unit(fx*c+rx*s,fy*c+ry*s,fz*c+rz*s)
    -- Apply the bank in the world horizon frame. The right wing's height
    -- gives a signed turn, even across inverted flight. The missing vertical
    -- lift lowers the nose. Both effects fade near vertical and in a fast roll.
    -- Do not feed these terms back into the stick, rudder or hinge animation.
    if not p.autoPilot and not drop and (math.abs(ry)>1e-8 or uy<0) then
        local h=sqrt(fx*fx+fz*fz)
        local weight=dt*(1-.70*min(1,math.abs(p.roll)/spec.rollRate))
        local turn=-ry*spec.bankTurn*weight*max(.52,min(1.25,spec.cruiseLow/max(1,p.speed)))
        local loss=min(1,max(0,h-(fz*rx-fx*rz)))
        c,s=cos(turn),sin(turn)
        rx,rz=rx*c+rz*s,rz*c-rx*s
        fx,fy,fz=unit(fx*c+fz*s,fy-spec.bankDrop*loss*weight,fz*c-fx*s)
    end
    -- Rebuild both transverse axes, including the yaw correction.
    ux,uy,uz = unit(fy*rz-fz*ry,fz*rx-fx*rz,fx*ry-fy*rx)
    p.rx,p.ry,p.rz = uy*fz-uz*fy,uz*fx-ux*fz,ux*fy-uy*fx
    p.ux,p.uy,p.uz = ux,uy,uz
    p.fx,p.fy,p.fz = fx,fy,fz
    if p.autoPilot or drop or p.levelRoll~=0 or p.levelPitch~=0 then recover(p,dt) end
    if p.gear and not p.atBase then F.retract(p,dt) end
    local stall=F.stallSpeed(p)
    p.stalled=not p.easyFlight and p.speed<stall
    p.sink=p.stalled and (stall-p.speed)/(stall-spec.minimum)*.35 or 0
    fx,fy,fz=unit(p.fx,p.fy-p.sink,p.fz)
    -- The velocity vector follows the nose with a short lag. Initialise
    -- from the actual mission spawn heading, not a fixed compass bearing.
    -- A discontinuous attitude reset can point exactly opposite the old track.
    if p.trackX and p.trackX*fx+p.trackY*fy+p.trackZ*fz>-.99 then
        local t=1-math.exp(-dt/.145)
        fx,fy,fz=unit(p.trackX+(fx-p.trackX)*t,p.trackY+(fy-p.trackY)*t,p.trackZ+(fz-p.trackZ)*t)
    end
    p.trackX,p.trackY,p.trackZ=fx,fy,fz
    local d = dt*p.speed*speedScale
    p.x,p.y,p.z = p.x+fx*d,min(F.worldY(spec.ceiling,p),p.y+fy*d),p.z+fz*d
    if p.rotation then
        p.rotation=p.rotation+dt
        -- Keep the gear and tail out of the pavement during rotation.
        -- Once clear, dives and wing strikes use the normal collision path.
        local gear=F.worldY(5,p)
        if p.rotation<1.45 and p.y<9 and p.y>=gear-.05 and p.fy>=0 then
            p.y=max(p.y,gear+4.7*p.fy+4.9*math.abs(p.ry))
        end
        if p.rotation>=1.45 or p.y>=9 then p.rotation,p.liftAssist=nil,nil end
    end
    -- A dive can cross to a lower maximum within one fixed step.
    if fy<0 then
        local _,limit=F.limits(F.altitude(p.y,p),p)
        p.speed=min(p.speed,limit)
    end
end

AC6Flight = F
