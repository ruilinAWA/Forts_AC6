-- F-16C unguided stores. The sight never depends on a target, the HUD
-- distance units, or the camera. Physics, replays and ripple use 120 Hz.
-- The four HUD icons empty from port to starboard. The mesh numbers
-- stations from the tips inward, port before starboard on each pair.
local B={bombMount={3,5,6,4}}
local sqrt,min,max,abs=math.sqrt,math.min,math.max,math.abs
local gravity=9.81
local depression=.102
local function station(p,slot)
    local m=AC6Mesh.mounts[slot]
    return p.x+p.fx*m.z+p.rx*m.x+p.ux*m.y,
           p.y+p.fy*m.z+p.ry*m.x+p.uy*m.y,
           p.z+p.fz*m.z+p.rz*m.x+p.uz*m.y
end

-- Cast chords of the parabola against the current map's shot geometry.
-- With quarter-second chords the arc error is below 8 cm. Skip the long
-- part above the terrain envelope in larger steps. Cache the first contact:
-- the maps are static, so no terrain query is needed on falling rounds.
local function solve(a,p,slot,g,scene,carrierSpeed)
    local x,y,z=station(p,B.bombMount[slot])
    local speed=carrierSpeed or p.speed*AC6Flight.speedScale
    local vx=(p.trackX or p.fx)*speed-p.ux*g.drop
    local vy=(p.trackY or p.fy)*speed-p.uy*g.drop
    local vz=(p.trackZ or p.fz)*speed-p.uz*g.drop
    a.ox,a.oy,a.oz,a.vx,a.vy,a.vz=x,y,z,vx,vy,vz
    a.time=nil
    local limit=g.lifetime/120
    local t=0
    while t<limit do
        local dt=min(limit-t,y>4000 and 1 or .25)
        local dx,dy,dz=vx*dt,(vy-gravity*(t+dt*.5))*dt,vz*dt
        local h=scene.shot(x,y,z,dx,dy,dz)
        if h<1 then
            a.time=t+dt*h
            a.ix,a.iy,a.iz=x+dx*h,y+dy*h,z+dz*h
            return
        end
        t,x,y,z=t+dt,x+dx,y+dy,z+dz
    end
end

function B.sight(p,s,scene,disabled)
    local r=s.racks[2]
    if disabled or s.mode~=2 or r.code~="UGB" or r.ammo==0 then
        s.solution=nil
        return
    end
    local slot,wait=r.next,math.huge
    for j=0,#r-1 do
        local i=(r.next+j-1)%#r+1
        if r[i]>=0 and r[i]<wait then slot,wait=i,r[i] end
    end
    local a=s.solution or {}
    solve(a,p,slot,r.profile,scene)
    a.slot=slot
    s.solution=a
end

local function round(s,p,code,g,solution)
    local ally=p.role=="wing"
    local a=solution or (not ally and table.remove(s.spares)) or {}
    a.kind,a.store,a.profile,a.target=2,code,g,nil
    a.age,a.born,a.travel,a.lifetime=0,s.tick,0,g.lifetime
    a.samples,a.lit,a.esm=0,code=="RCL",0
    a.impact,a.prediction,a.time=nil,nil,solution and solution.time
    a.rx,a.ry,a.rz=p.rx,p.ry,p.rz
    a.ux,a.uy,a.uz=p.ux,p.uy,p.uz
    if ally then
        a.ally,a.source,a.weapon=true,p.id,code
        s.airMissiles[#s.airMissiles+1]=a
    else s.shots[#s.shots+1]=a end
    return a
end
local function attitude(a,vx,vy,vz)
    local speed=max(.001,sqrt(vx*vx+vy*vy+vz*vz))
    a.fx,a.fy,a.fz,a.speed=vx/speed,vy/speed,vz/speed,speed
end

-- A purchased RCL round pays for the entire burst. Each rocket takes the
-- current aircraft pose when it leaves its pod, even through a bank.
local spread={{0,0},{.24,-.22},{-.57,.15},{.41,.48},{.08,-.6},{-.22,.3},
              {.53,-.16},{-.61,-.41},{.23,.15},{.02,.64},{-.27,-.18},{.07,-.05}}
function B.ripple(p,s,disabled)
    local owner=p.role=="wing" and p or s
    local burst=owner.burst
    if disabled then owner.burst=nil return end
    if burst.due>s.tick then return end
    local g=burst.profile
    local i=burst.index
    local offset=spread[(i-1)%#spread+1]
    local side,up=offset[1]*.036,offset[2]*.036-depression
    local a=round(s,p,"RCL",g)
    a.x,a.y,a.z=station(p,5+(i-1)%2)
    attitude(a,p.fx+p.rx*side+p.ux*up,p.fy+p.ry*side+p.uy*up,p.fz+p.rz*side+p.uz*up)
    a.speed=max(1,g.speed)
    if not a.ally then
        AC6Finale.shotStart(s,a)
        AC6Music.launch(2,(i-1)%4+1,"RCL")
    end
    if i==g.salvo then owner.burst=nil
    else burst.index,burst.due=i+1,s.tick+g.interval end
end

-- Garuda 2 flies the same unguided stores as the player. Check the
-- release window at 10 Hz. Once released, neither store tracks a unit.
function B.wingFire(o,t,s,scene,timers)
    local rack=o.strikeRack
    if s.tick<(timers.wingSP or 0) or s.tick<(timers.wingReady or 0)
        or s.tick<(o.nextSolution or 0) or o.specialAmmo<=0 then return end
    o.nextSolution=s.tick+12
    local x,y,z=t.x-o.x,t.y-o.y,t.z-o.z
    local forward=x*o.fx+y*o.fy+z*o.fz
    if forward<240 or forward>AC6Weapons.ranges[2] then return end
    local g=rack.profile
    if rack.code=="UGB" then
        local speed=sqrt(o.vx^2+o.vy^2+o.vz^2)
        local a=rack.solution or {}
        rack.solution=a
        solve(a,o,rack.next,g,scene,speed)
        if not a.time then return end
        local dx,dz=t.x+t.vx*a.time-a.ix,t.z+t.vz*a.time-a.iz
        if dx*dx+dz*dz+(t.y-a.iy)^2>(g.radius*.55)^2 then return end
        -- Transfer the prediction to the live bomb instead of casting
        -- a second trajectory or overwriting it on the next pass.
        round(s,o,rack.code,g,a)
        rack.solution=nil
        a.x,a.y,a.z=a.ox,a.oy,a.oz
        attitude(a,a.vx,a.vy,a.vz)
        rack.next=rack.next%#rack+1
    else
        local side=x*o.rx+y*o.ry+z*o.rz
        local up=x*o.ux+y*o.uy+z*o.uz+forward*depression
        if side*side+up*up>(g.radius*.75)^2 or scene.shot(o.x,o.y,o.z,x,y,z)<.98 then return end
        o.burst={index=1,due=s.tick,profile=g}
        B.ripple(o,s,false)
    end
    o.specialAmmo=o.specialAmmo-1
    rack.ammo=o.specialAmmo
    timers.wingSP,timers.wingReady=s.tick+rack.delay,s.tick+36
    return true
end

-- Aim the pods below the nose, or establish a level bomb run. The
-- flight controller still enforces terrain clearance and turn limits.
function B.wingRun(o,t,fly)
    local x,z=t.x-o.x,t.z-o.z
    local d=max(1,sqrt(x*x+z*z))
    local rockets=o.strikeRack.code=="RCL"
    local speed=max(1,sqrt(o.vx^2+o.vz^2))
    local lead=min(15,d/(rockets and o.strikeRack.profile.speed or speed))
    local dy=rockets and (depression+(t.y-o.y)/d)*speed/.7 or t.y+420-o.y
    fly(o,x+t.vx*lead,dy,z+t.vz*lead,320)
end
function B.release(p,s,scene,r,slot)
    local g=r.profile
    if r.code=="RCL" then
        s.burst={index=1,due=s.tick,profile=g}
        B.ripple(p,s,false)
        return
    end
    local a=round(s,p,"UGB",g)
    solve(a,p,slot,g,scene)
    a.x,a.y,a.z=a.ox,a.oy,a.oz
    attitude(a,a.vx,a.vy,a.vz)
    AC6Finale.shotStart(s,a)
end

-- Rocket contacts use a swept body, independent of the larger splash
-- radius. A near miss above the ground does not detonate in midair.
local function rocket(a,s,scene)
    local step=a.speed/120
    local dx,dy,dz=a.fx*step,a.fy*step,a.fz*step
    local t=scene.shot(a.x,a.y,a.z,dx,dy,dz)
    for _,o in ipairs(s.targets) do
        if o.health>0 and not o.unmarked then
            local x,y,z=o.x-a.x,o.y-a.y,o.z-a.z
            local along=x*a.fx+y*a.fy+z*a.fz
            local r=o.kind=="air" and 8 or 4
            if along>=-r and along<step*t+r then
                local gap=x*x+y*y+z*z-along*along
                if gap<r*r then t=min(t,max(0,(along-sqrt(r*r-gap))/step)) end
            end
        end
    end
    a.travel=a.travel+step*t
    a.x,a.y,a.z=a.x+t*dx,a.y+t*dy,a.z+t*dz
    if t<1 then return true end
end

local function detonate(a,s,p)
    local radius=a.profile.radius
    local hit=false
    for _,o in ipairs(s.targets) do
        if o.health>0 and not o.unmarked then
            local dx,dy,dz=o.x-a.x,o.y-a.y,o.z-a.z
            if dx*dx+dy*dy+dz*dz<=radius*radius then
                AC6Weapons.damage(p,o,a.profile.damage,a.ally and "ally" or "player",false,2,true)
                hit=true
            end
        end
    end
    if #s.effects<10 then
        s.effects[#s.effects+1]={x=a.x,y=a.y,z=a.z,size=min(260,radius*1.35),age=0}
    end
    return hit
end
function B.advance(a,s,p,scene)
    local impact
    if a.store=="UGB" then
        local t=a.age/120
        if a.time and t>=a.time then
            a.x,a.y,a.z=a.ix,a.iy,a.iz
            impact=true
        else
            a.x,a.y,a.z=a.ox+a.vx*t,a.oy+(a.vy-.5*gravity*t)*t,a.oz+a.vz*t
            attitude(a,a.vx,a.vy-gravity*t,a.vz)
        end
    else impact=rocket(a,s,scene) end
    local hit=impact and detonate(a,s,p)
    local done=impact or a.age>=a.lifetime
    if a.path and (done or a.age%60==0) then AC6Finale.shotSample(s,a,hit) end
    return done
end
-- Shared optics, regardless of which aircraft view is active. Project
-- the actual next station's impact, including the carrier's lateral drift.
local D=AC6Draw
local dash=Colour(108,255,165,202)
local function tex(name)
    local id=D.texture("hud_w_"..name)
    D.warningSkin(id)
    return id
end
local ring=tex("ccip")
B.art={}
for _,name in ipairs({"ugb","rcl"}) do
    B.art[string.upper(name)]={
        panel={tex(name.."_mssl"),tex(name.."_sp")},
        esm={tex("esm_"..name.."_mssl"),tex("esm_"..name.."_sp")},
        banner=tex(name.."_switch"),ready=tex(name.."_ready"),empty=tex(name.."_dry")}
end
function B.reticle(p,c,k,project,mark)
    if AC6Camera.external then return end
    local s=p.weapons
    local r=s.racks[2]
    if s.mode~=2 or r.ammo==0 or (s.finale and s.finale.phase=="egress") then return end
    local x,y
    if r.code=="UGB" then
        local aim=s.solution
        if not aim or not aim.time then return end
        x,y=project(c,aim.ix,aim.iy,aim.iz)
    elseif r.code=="RCL" then
        x,y=project(c,p.x+2500*(p.fx-depression*p.ux),p.y+2500*(p.fy-depression*p.uy),
            p.z+2500*(p.fz-depression*p.uz))
    end
    if not x or x<0 or x>D.w or y<0 or y>D.h then return end
    if r.code=="UGB" then
        local u,v=c.hudX or D.cx,c.hudY or D.cy
        local dx,dy=x-u,y-v
        local length=sqrt(dx*dx+dy*dy)
        if length>52*k then
            local n=min(18,max(1,math.floor((length-24*k)/(36*k))))
            local step=(length-42*k)/n
            local tint=c.alert and D.warningInk or dash
            dx,dy=dx/length,dy/length
            for j=0,n-1 do
                local a=18*k+j*step
                local b=min(length-40*k,a+step*.52)
                if b>a then
                    local id,l,t,w,h=D.lineBounds(u+a*dx,v+a*dy,u+b*dx,v+b*dy,1.7*k)
                    D.sprite(id,l,t,w,h,-61,tint)
                end
            end
        end
    end
    mark(c.alert and D.red[ring] or ring,x,y,84*k,84*k)
end
function B.indicator(r,art,x,y,k,red,ink,mark)
    for i=1,#r do
        local offset=i==1 and -116 or i==2 and -80 or i==3 and 80 or 116
        local pod=r.code=="RCL"
        local u=x+(112+(pod and 81 or offset))*k
        local v=y+(not pod and (i==1 or i==4) and 100 or 88)*k
        local icon=r[i]==0 and art.ready or art.empty
        mark(red and red[icon] or icon,u,v,24*k,96*k)
        if r[i]>0 then
            -- The RCL gauge begins filling after the last rocket leaves.
            local tail=pod and (r.profile.salvo-1)*r.profile.interval or 0
            local ratio=max(0,1-r[i]/max(1,r.delay-tail))
            local h=ratio*90*k
            if h>=1 then mark(1,u,v+45*k-h*.5,(pod and 17 or 12)*k,h,red and D.warningInk or ink) end
        end
    end
end
AC6Strike=B
