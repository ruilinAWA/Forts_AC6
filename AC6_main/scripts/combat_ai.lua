-- M01 combat runs once per 120 Hz world tick. Keep only contact IDs in
-- fire-control state: pilot tables hold their own HUDs and must not be linked
-- into the shared world or a saved missile.
local A={}
local min,max,sqrt,sin,cos,atan2=math.min,math.max,math.sqrt,math.sin,math.cos,math.atan2
local dt=1/120
local function clamp(v,limit) return max(-limit,min(limit,v)) end
local function active(p,tick)
    return p and not p.inMenu and (not p.rejoin or tick>=p.rejoin) and (p.damage or 0)<100
end
local function lead(p,room,tick)
    if room then
        for id=0,31 do
            local pilot=room.pilots[id]
            if active(pilot,tick) then return pilot end
        end
    elseif active(p,tick) then return p end
end
local function velocity(t)
    if t.kind then return t.vx,t.vy or 0,t.vz end
    local k=t.speed*AC6Flight.speedScale
    return (t.trackX or t.fx)*k,(t.trackY or t.fy)*k,(t.trackZ or t.fz)*k
end
local function separation(a,b)
    return (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2
end

-- Use a level lateral axis even when the lead rolls inverted. The fore/aft
-- offset follows the actual flight path, including a climb or a dive.
local function station(p,o)
    local fx,fy,fz=p.trackX or p.fx,p.trackY or p.fy,p.trackZ or p.fz
    local h=sqrt(fx*fx+fz*fz)
    if h>.12 then o.sideX,o.sideZ=fz/h,-fx/h end
    return p.x-112*fx+78*o.sideX,max(40,p.y-112*fy+12),p.z-112*fz+78*o.sideZ
end
function A.addWingman(p,s)
    local o={kind="air",model="f16",callsign="Garuda2",name="SHAMROCK",role="wing",health=4,
        id=#s.friends+1,sideX=p.rx,sideZ=p.rz}
    o.x,o.y,o.z=station(p,o)
    o.vx,o.vy,o.vz=velocity(p)
    s.friends[o.id]=o
    s.wingman,s.wing=o.id,"cover"
end
local function follow(o,p,scene,tick)
    local x,y,z=station(p,o)
    local vx,vy,vz=velocity(p)
    -- Damped position correction with feed-forward speed. No snapping on
    -- heading changes, even when pilot and wingman briefly cross paths.
    o.vx=o.vx+clamp(5*(x-vx*dt-o.x)+4.5*(vx-o.vx),520)*dt
    o.vy=o.vy+clamp(5*(y-vy*dt-o.y)+4.5*(vy-o.vy),520)*dt
    o.vz=o.vz+clamp(5*(z-vz*dt-o.z)+4.5*(vz-o.vz),520)*dt
    local cap=660^2/(o.vx^2+o.vy^2+o.vz^2+.0001)
    if cap<1 then
        local k=sqrt(cap)
        o.vx,o.vy,o.vz=o.vx*k,o.vy*k,o.vz*k
    end
    o.x,o.y,o.z=o.x+o.vx*dt,o.y+o.vy*dt,o.z+o.vz*dt
    if o.y<1200 then
        if tick%8==1 or not o.floor then
            o.floor=18+1200*(1-scene.shot(o.x,1200,o.z,0,-1200,0))
        end
        if o.y<o.floor then o.y,o.vy=o.floor,max(0,o.vy) end
    end
end

-- Use the same body axes on attack runs and while following the lead.
local function orient(o)
    local h=max(.01,sqrt(o.vx^2+o.vz^2))
    local speed=max(.01,sqrt(h*h+o.vy^2))
    o.fx,o.fy,o.fz=o.vx/speed,o.vy/speed,o.vz/speed
    o.rx,o.ry,o.rz=o.vz/h,0,-o.vx/h
    o.ux,o.uy,o.uz=-o.fy*o.rx,h/speed,-o.fy*o.rz
end

-- Rate-limited changes in heading, forward speed and climb rate.
local function fly(o,dx,dy,dz,wanted)
    local speed=sqrt(o.vx^2+o.vz^2)
    local turn=clamp(atan2(dx*o.vz-dz*o.vx,dx*o.vx+dz*o.vz),.42*dt)
    local u,v=sin(turn),cos(turn)
    local scale=1+clamp(wanted-speed,48*dt)/max(.01,speed)
    o.vx,o.vz=(o.vx*v+o.vz*u)*scale,(o.vz*v-o.vx*u)*scale
    local floor=o.z+max(0,o.vz)*4>=4600 and 1180 or 425
    local climb=clamp(max(floor-o.y,dy)*.7,130)
    o.vy=o.vy+clamp(climb-o.vy,70*dt)
    o.x,o.y,o.z=o.x+o.vx*dt,o.y+o.vy*dt,o.z+o.vz*dt
end

local function intercept(o,p)
    local u,v,w=velocity(p)
    local speed=max(1,sqrt(u*u+w*w))
    local fx,fz=u/speed,w/speed
    local x,z=o.x-p.x,o.z-p.z
    local ahead,side=x*fx+z*fz,x*fz-z*fx
    local slot=o.slot
    if ahead>900 or (o.tactic=="headOn" and ahead>50) then
        -- An approaching lead gets a merge. Let the flight cross before
        -- bending back onto separate positions behind the lead.
        o.tactic="headOn"
        -- Close the lateral gap first, then fly down the lead's heading.
        local crossing=clamp(-side*1.15,330)
        fly(o,-fx*128+fz*crossing,p.y-o.y+v+40*slot,-fz*128-fx*crossing,305)
    else
        o.tactic="six"
        local back=610+240*(slot-1)
        local lateral=slot==1 and 0 or (slot==2 and -170 or 170)
        local dx,dz=-fx*back+fz*lateral-x,-fz*back-fx*lateral-z
        -- Match the lead's velocity once on station. Slow slightly on
        -- overshoot, instead of reversing heading at the desired range.
        local closing=clamp((-back-ahead)*.55,190)
        local cross=clamp((lateral-side)*.8,270)
        local forward=ahead>=0 and -120 or max(65,speed+closing)
        local vx,vz=forward*fx+cross*fz,forward*fz-cross*fx
        local distance=sqrt(dx*dx+dz*dz)
        local wanted=sqrt(vx*vx+vz*vz)
        if distance>2200 then vx,vz,wanted=dx,dz,speed+190 end
        fly(o,vx,p.y-o.y+v+slot*28,vz,min(590,max(85,wanted)))
    end
end

-- Stagger local searches. Bias toward the same sector, keep a short lock
-- preference and never chase a contact halfway across the map.
local function choose(o,list,wing)
    local best,rank
    for i,t in ipairs(list) do
        if t.kind=="air" and t.health>0 and not t.unmarked and t.role~="wing" then
            local d=separation(o,t)
            if wing then
                if d>3850^2 or (t.x-o.x)*o.vx+(t.z-o.z)*o.vz<0 then d=nil end
            elseif d>11000^2 or (t.x-o.homeX)^2+(t.z-o.homeZ)^2>10500^2 then
                d=nil
            end
            if d then
                if o.sector and t.sector==o.sector then d=d*.35 end
                if o.focus==i then d=d*.70 end
                if t.maxHealth then d=d*(.2+.8*t.health/t.maxHealth) end
                if not rank or d<rank then best,rank=i,d end
            end
        end
    end
    o.focus=best
end
local function defend(o,t,tick)
    local dx,dz=o.homeX-o.x,o.homeZ-o.z
    local b=AC6Region.bounds
    local edge=o.z>b.north-1400 or o.x>b.east-1400 or o.x<b.west+1400 or o.z<b.south+1400
    if edge or dx*dx+dz*dz>9000^2 then o.regroup=tick+720 end
    if o.regroup and o.regroup>tick then
        o.tactic="return"
        fly(o,dx,o.homeY-o.y,dz,244)
    elseif t then
        local distance=sqrt(separation(o,t))
        -- Extend through a close pass before turning back. With identical
        -- turn rates two pilots otherwise orbit nose-to-tail indefinitely.
        if distance<540 and tick>=(o.extend or 0) then
            o.extend=tick+480+(o.id%4)*80
            o.passX,o.passZ=o.vx,o.vz
        end
        if tick<(o.extend or 0) then
            o.tactic="extend"
            fly(o,o.passX,o.homeY-o.y,o.passZ,270)
        else
            o.tactic="engage"
            local time=min(2,distance/540)
            fly(o,t.x+t.vx*time-o.x,t.y*.8+o.homeY*.2-o.y,t.z+t.vz*time-o.z,220+min(104,distance*.047))
        end
    else
        o.tactic="patrol"
        local a=tick*.00095+o.id*2
        fly(o,dx+1750*cos(a),o.homeY-o.y,dz+1750*sin(a),198)
    end
end

-- AI fire has a launch cone, a real flight time, limited corrections and
-- terrain collision. Player fire and these shots share the same kill path.
local function fire(o,t,s,scene,ally,player)
    local tick=s.tick
    if tick<(o.nextShot or (player and 660 or 240)+o.id*9)
        or (player and tick<(s.nextPass or 0)) then return end
    local x,y,z=t.x-o.x,t.y-o.y,t.z-o.z
    local d=sqrt(x*x+y*y+z*z)
    if d<240 or d>AC6Weapons.ranges[1] then return end
    local dot=x*o.vx+y*o.vy+z*o.vz
    if dot<.85*d*sqrt(o.vx^2+o.vy^2+o.vz^2) or scene.shot(o.x,o.y,o.z,x,y,z)<1 then return end
    if player then
        -- Give the pilot time to break a sustained lock before launch.
        if o.tracked~=tick-1 or o.clientId~=(t.client or 0) then
            o.ready=tick+96
            o.clientId=t.client or 0
        end
        o.tracked=tick
        t.incoming=tick+8
        if tick<o.ready then return end
    end
    local a={x=o.x,y=o.y,z=o.z,ox=o.x,oy=o.y,oz=o.z,travel=0,speed=320,
        source=o.id,ally=ally,player=player,target=player and (t.client or 0) or t.id,
        sortie=t.sortie}
    local vx,vy,vz=velocity(t)
    local time=d/910+.23
    x,y,z=x+vx*time,y+vy*time,z+vz*time
    local len=max(1,sqrt(x*x+y*y+z*z))
    a.dx,a.dy,a.dz=x/len,y/len,z/len
    s.airMissiles[#s.airMissiles+1]=a
    o.nextShot=tick+(o.role=="wing" and 1380 or ally and 720 or 1420)+o.id%5*45
    if player then s.nextPass=tick+1400 end
end

local function impact(s,p,room,t,a)
    if a.player then
        t.damage=min(100,t.damage+(t.weapons.missileDamage or 24))
    elseif a.ally then
        if room then AC6Coop.damage(room,nil,t.id,1,p)
        else AC6Weapons.damage(p,t,1,"ally") end
    else
        t.health=max(0,t.health-1)
    end
    if #s.effects<10 then
        s.effects[#s.effects+1]={x=t.x,y=t.y,z=t.z,size=t.health==0 and 70 or 28,age=0}
    end
end
local function advance(a,s,p,room,scene)
    local t
    if a.player then
        if room then t=room.pilots[a.target] else t=p end
        if not active(t,s.tick) or a.sortie~=t.sortie then return true end
        t.incoming=s.tick+8
    else
        t=(a.ally and s.targets or s.friends)[a.target]
        if not t or t.health<=0 then return true end
    end
    local x,y,z=t.x-a.x,t.y-a.y,t.z-a.z
    local d=sqrt(x*x+y*y+z*z)
    a.age=(a.age or 0)+1
    -- Shorter buildup for the scripted AI engagements at close quarters.
    a.speed=AC6Weapons.motor(a.speed,970,580,a.age,40)
    local range=AC6Weapons.ranges[1]
    local step=min(a.speed*dt,range-a.travel)
    local dot=x*a.dx+y*a.dy+z*a.dz
    if dot<0 and d>42 then return true end
    if d>42 then
        local vx,vy,vz=velocity(t)
        local leadTime=min(2,d/a.speed)
        local u,v,w=x+vx*leadTime,y+vy*leadTime,z+vz*leadTime
        local len=max(1,sqrt(u*u+v*v+w*w))
        u,v,w=u/len-a.dx,v/len-a.dy,w/len-a.dz
        local k=min(1,(a.player and .085 or .28)*dt/max(.00001,sqrt(u*u+v*v+w*w)))
        u,v,w=a.dx+k*u,a.dy+k*v,a.dz+k*w
        len=sqrt(u*u+v*v+w*w)
        a.dx,a.dy,a.dz=u/len,v/len,w/len
    end
    local dx,dy,dz=a.dx*step,a.dy*step,a.dz*step
    if scene.shot(a.x,a.y,a.z,dx,dy,dz)<1 then return true end
    if d<(a.player and 18 or 36) then
        if AC6Weapons.withinRange(a.ox,a.oy,a.oz,t,1)
            and scene.shot(a.x,a.y,a.z,x,y,z)>=1 then impact(s,p,room,t,a) end
        return true
    end
    a.x,a.y,a.z,a.travel=a.x+dx,a.y+dy,a.z+dz,a.travel+step
    return a.travel>=range
end

-- A single flight owns pursuit. If lost, one surviving sector flight can
-- take over. Never conscript hidden groups or the two scripted TGT waves.
local function assign(s,p)
    local best,sector
    for _,o in ipairs(s.targets) do
        if o.role=="guard" and o.health>0 then
            if o.sector==s.interceptor then return end
            local d=separation(p,o)
            if not best or d<best then best,sector=d,o.sector end
        end
    end
    s.interceptor=sector
end

local function update(o,s,p,scene,ally)
    if not ally and o.sector==s.interceptor and p then
        o.focus=nil
        intercept(o,p)
        fire(o,p,s,scene,false,true)
        return
    end
    local list=ally and s.targets or s.friends
    if not o.search or s.tick>=o.search then
        choose(o,list,false)
        o.search=s.tick+36+(o.id%4)*3
    end
    local t=list[o.focus]
    if t and t.health<=0 then t=nil end
    defend(o,t,s.tick)
    if t then fire(o,t,s,scene,ally,false) end
end

local function available(t)
    return t and t.health>0 and not t.unmarked
end

-- A designated contact takes precedence on attack. During cover the
-- escorts screen the pilot from the interceptors, even outside the chosen
-- operation. Never use camera visibility to choose shared AI targets.
local function taskTarget(o,s,p,order)
    local attack=order.mode=="attack"
    local target=s.targets[order.target]
    if attack and available(target) and AC6Orders.matches(target,order.operation) then
        return target
    end
    local best,rank
    for _,t in ipairs(s.targets) do
        if available(t) then
            local same=AC6Orders.matches(t,order.operation)
            local distance=separation(t,p)
            if attack and same or not attack and distance<6300^2 then
                local score=distance+.2*separation(t,o)
                if not attack and t.sector==s.interceptor then score=score*.2 end
                if same then score=score*.6 end
                if not rank or score<rank then rank,best=score,t end
            end
        end
    end
    return best
end

local function assist(o,s,p,scene,order)
    local wing=o.role=="wing"
    local attack=order and order.mode=="attack"
    local phase=attack and "attack" or "cover"
    local t=s.targets[o.focus]
    local issued=order and order.started
    if o.directive~=phase or o.issued~=issued or not o.search or s.tick>=o.search or (t and not available(t)) then
        if order then
            t=taskTarget(o,s,p,order)
            o.focus=t and t.id
        else
            choose(o,s.targets,true)
            t=s.targets[o.focus]
        end
        o.directive,o.issued=phase,issued
        o.search=s.tick+24+o.id%5
    end
    if t and attack then
        -- Leave the wing, close on the assigned enemy and make a pass.
        o.tactic="attack"
        local d=sqrt(separation(t,o))
        local leadTime=min(2.5,d/550)
        local offset=(o.id%5-2)*min(70,d*.032)
        fly(o,t.x+t.vx*leadTime-o.x,t.y+offset-o.y,t.z+t.vz*leadTime-o.z,min(515,225+d*.065))
    elseif wing then
        o.tactic="formation"
        follow(o,p,scene,s.tick)
    else
        -- A separate screen for each supporting pair. Peel toward close
        -- threats, then fall back to the pilot instead of pursuing them.
        o.tactic="cover"
        if t and separation(t,p)<3600^2 and separation(o,p)<4800^2 then
            fly(o,t.x-o.x,t.y-o.y,t.z-o.z,310)
        else
            local side=(o.id%2==0 and 1 or -1)*(360+95*o.id)
            local back=275+140*o.id
            local dx=p.x-o.x+side*p.fz-back*p.fx
            local dz=p.z-o.z-side*p.fx-back*p.fz
            local vx,vy,vz=velocity(p)
            local v=min(600,max(140,sqrt((dx*.5+vx)^2+(dz*.5+vz)^2)))
            fly(o,dx+2*vx,p.y+90+vy-o.y,dz+2*vz,v)
        end
    end
    if wing then orient(o) end
    if t then fire(o,t,s,scene,true,false) end
end
function A.step(s,scene,solo,room)
    local p=lead(solo,room,s.tick)
    if s.support and s.support.expires<=s.tick then s.support=nil end
    if s.signal and s.signal.expires<=s.tick then s.signal=nil end
    local commander=p
    if room and s.support then
        local requester=room.pilots[s.support.owner]
        if active(requester,s.tick) then commander=requester end
    end
    if p and s.tick%120==0 then assign(s,p) end
    for _,o in ipairs(s.targets) do
        if o.health>0 then
            if o.role=="guard" then update(o,s,p,scene,false)
            else
                AC6Mission.move(o,s.tick)
                if o.base then AC6Mission.attack(o,s,scene) end
            end
        end
    end
    for _,o in ipairs(s.friends) do
        if o.kind=="air" and o.health>0 then
            if commander and (o.role=="wing" or (s.support and o.role=="guard")) then
                local order=s.support
                if o.role=="wing" and (not order or order.wingOverride) then order=s.wingOrder end
                assist(o,s,commander,scene,order)
            elseif o.role=="guard" then
                if o.directive then o.search,o.focus,o.directive=nil,nil,nil end
                update(o,s,p,scene,true)
            elseif o.role=="wing" then orient(o)
            else AC6Mission.move(o,s.tick) end
        end
    end
    for i=#s.airMissiles,1,-1 do
        if advance(s.airMissiles[i],s,p,room,scene) then table.remove(s.airMissiles,i) end
    end
end
AC6CombatAI=A
