-- Air-to-surface stores. Prediction and release share the same terrain
-- tests, release station and inertial velocity, independent of the camera.
-- The four HUD icons empty from port to starboard. The mesh numbers
-- stations from the tips inward, port before starboard on each pair.
local B={bombMount={3,5,6,4}}
local sqrt,min,max,abs=math.sqrt,math.min,math.max,math.abs
local gravity=9.81
local depression=.102
local function station(p,slot,tube)
    local m=AC6Flight.mount(p,slot)
    local x,y=m.x,m.y
    if tube then
        local offset=AC6Flight.rocketTubes[tube]
        x,y=x+offset[1],y+offset[2]
    end
    return p.x+p.fx*m.z+p.rx*x+p.ux*y,
           p.y+p.fy*m.z+p.ry*x+p.uy*y,
           p.z+p.fz*m.z+p.rz*x+p.uz*y
end

-- Cast chords of the parabola against the current map's shot geometry.
-- With quarter-second chords the arc error is below 8 cm. Skip the long
-- part above the terrain envelope in larger steps. Cache the first contact:
-- the maps are static, so no terrain query is needed on falling rounds.
local function freeFall(a,scene)
    a.time=nil
    local x,y,z,vx,vy,vz=a.ox,a.oy,a.oz,a.vx,a.vy,a.vz
    local limit=a.lifetime/120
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

-- The three locked surface stores share a flight path in the game world.
-- Freeze the release pitch per store (including staggered launches). Only
-- the horizontal heading follows the designation until the overhead turn.
function B.topPath(p,path)
    path=path or {}
    local h=sqrt(p.fx*p.fx+p.fz*p.fz)
    if h>.00001 then path.u,path.w=p.fx/h,p.fz/h
    else path.u,path.w=0,1 end
    path.flat,path.rise=h,p.fy
    path.bend,path.dive=nil,nil
    return path
end

-- Return one displacement for the existing swept-hit test. The little
-- rounded corner has a horizontal extent of at most 120 world units. It
-- starts tangent to the inbound leg and ends directly above the target.
function B.topStep(path,x,y,z,gx,gy,gz,step,turn)
    local dx,dy,dz=gx-x,gy-y,gz-z
    local r=sqrt(dx*dx+dz*dz)
    local h=path.flat
    if not path.dive and not path.bend then
        local u,w=path.u,path.w
        if r>.001 and turn>0 then
            local a=math.atan2(dx*w-dz*u,dx*u+dz*w)
            -- Close off-axis releases have little time to correct the
            -- bearing before overflight. Tighten only the horizontal turn,
            -- with the same release delay and progressively rising authority.
            turn=max(turn,min(10*turn,2.8*step*h*abs(a)/max(6,r)))
            if abs(a)<=turn then u,w=dx/r,dz/r
            else
                a=a<0 and -turn or turn
                local c,s=math.cos(a),math.sin(a)
                u,w=u*c+w*s,w*c-u*s
            end
            path.u,path.w=u,w
        end
        local run=r/max(.00001,h)
        local over=y+path.rise*run
        -- Never lift the flight path to clear a ridge or rescue a dive.
        -- With no overhead clearance the original tangent hits the ground.
        if turn>0 and over>gy and dx*u+dz*w>=.98*r
            and (run<=step or r<=min(120,(over-gy)*.38)) then
            local depth=min(over-gy,run)
            if run<=step then path.dive=true
            else
                path.bend={x=x,y=y,z=z,over=over,finish=over-depth,span=.8*(run+depth),age=0}
            end
        else
            return u*h*step,path.rise*step,w*h*step
        end
    end
    local b=path.bend
    if b then
        b.age=b.age+step
        local f=min(1,b.age/b.span)
        local v=1-f
        if f==1 then path.bend,path.dive=nil,true end
        return dx+(b.x-gx)*v*v,b.y*v*v+2*v*f*b.over+f*f*b.finish-y,dz+(b.z-gz)*v*v
    end
    local distance=sqrt(r*r+dy*dy)
    if distance<=step then return dx,dy,dz,true end
    local k=step/distance
    return dx*k,dy*k,dz*k
end

-- The CCIP and the wingman use the same GPB path as the live store. Cast
-- longer chords on the straight segment, shortening them near the corner.
local function forecast(a,p,o,scene)
    local path=B.topPath(p,a.topPath)
    local x,y,z=a.ox,a.oy,a.oz
    local t,limit=0,a.lifetime/120
    a.time,a.eta=nil,limit
    while t<limit do
        local gx,gz=o.x+(o.vx or 0)*t,o.z+(o.vz or 0)*t
        local near=(gx-x)^2+(gz-z)^2<220^2
        local dt=min(limit-t,t<.4 and .05 or near and not path.dive and .025 or .2)
        local dx,dy,dz,done=B.topStep(path,x,y,z,gx,o.y,gz,a.cruise*dt,t<.099 and 0 or 2.8*dt)
        local hit=scene.shot(x,y,z,dx,dy,dz)
        if hit<1 or done then
            a.time=t+dt*hit
            a.eta=a.time
            a.ix,a.iy,a.iz=x+dx*hit,y+dy*hit,z+dz*hit
            break
        end
        t,x,y,z=t+dt,x+dx,y+dy,z+dz
    end
    a.topPath=B.topPath(p,path)
end

local function solve(a,p,slot,g,scene,carrierSpeed,target)
    local x,y,z=station(p,g.code=="UGB" and B.bombMount[slot] or 4+slot)
    local speed=carrierSpeed or p.speed*AC6Flight.speedScale
    a.ox,a.oy,a.oz=x,y,z
    a.vx=(p.trackX or p.fx)*speed-p.ux*g.drop
    a.vy=(p.trackY or p.fy)*speed-p.uy*g.drop
    a.vz=(p.trackZ or p.fz)*speed-p.uz*g.drop
    a.eta,a.target,a.split,a.lifetime=nil,nil,nil,g.lifetime
    if g.code=="GPB" and target and target.health>0 and target.kind~="air" and target.y<y then
        a.target=target
        a.gx,a.gy,a.gz=target.x,target.y,target.z
        a.cruise=max(165,speed)
        a.vx,a.vy,a.vz=p.fx*a.cruise,p.fy*a.cruise,p.fz*a.cruise
        forecast(a,p,target,scene)
        return
    end
    a.topPath=nil
    freeFall(a,scene)
    if g.code=="SFFS" and a.time then
        -- Low drops produce a concentrated pattern and high drops a long strip.
        a.split=a.time-min(3.2,a.time*.40)
    end
end

function B.sight(p,s,scene,disabled)
    local r=s.racks[2]
    if disabled or s.mode~=2 or not r.profile.bomb or r.ammo==0 then
        s.solution=nil
        return
    end
    local slot,wait=r.next,math.huge
    for j=0,#r-1 do
        local i=(r.next+j-1)%#r+1
        if r[i]>=0 and r[i]<wait then slot,wait=i,r[i] end
    end
    local a=s.solution or {}
    local target=s.salvo[1]
    -- The captured GPB reticle follows the live designation, not the
    -- predicted endpoint. Refresh its long terrain trace at 10 Hz and
    -- recompute from the exact attitude and station at every real release.
    if r.code=="GPB" and target and a.target==target and target.health>0 and
        a.slot==slot and a.sampled and s.tick-a.sampled<12 then return end
    a.sampled=s.tick
    solve(a,p,slot,r.profile,scene,nil,target)
    a.slot=slot
    s.solution=a
end

local function round(s,p,code,g,solution)
    local ally=p.role=="wing"
    local a=solution or (not ally and table.remove(s.spares)) or {}
    a.kind,a.store,a.profile,a.target=2,code,g,solution and solution.target
    if not solution then a.topPath=nil end
    a.eta,a.split,a.fuse,a.fragment=solution and solution.eta,solution and solution.split,nil,nil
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
-- Each of the four A-10 stations fires a triple before the next one starts.
-- The F-16 has two launchers and alternates sides on each release instead.
local function rocketStation(g,index)
    if g.pods==4 then
        return AC6Flight.rippleOrder[math.floor((index-1)/3)%4+1],(index-1)%3+1
    end
    return 5+(index-1)%2,math.floor((index-1)/2)%3+1
end
function B.ripple(p,s,disabled)
    local owner=p.role=="wing" and p or s
    local burst=owner.burst
    if disabled then owner.burst=nil return end
    if burst.due>s.tick then return end
    local g=burst.profile
    local i=burst.index
    local offset=spread[(i-1)%#spread+1]
    local side,up=offset[1]*.036,offset[2]*.036
    if i>#spread then side,up=-up,side end
    up=up-depression
    local a=round(s,p,"RCL",g)
    local slot,tube=rocketStation(g,i)
    a.x,a.y,a.z=station(p,slot,tube)
    attitude(a,p.fx+p.rx*side+p.ux*up,p.fy+p.ry*side+p.uy*up,p.fz+p.rz*side+p.uz*up)
    a.speed=max(1,g.speed)
    if not a.ally then
        AC6Finale.shotStart(s,a)
        AC6Music.launch(2,(i-1)%4+1,"RCL")
    end
    if i==g.salvo then owner.burst=nil
    else burst.index,burst.due=i+1,s.tick+g.interval end
end

-- Garuda 2 uses the same stores as the player. Check the release
-- window at 10 Hz. Only a guided bomb may correct its path after release.
function B.wingFire(o,t,s,scene,timers)
    local rack=o.strikeRack
    -- A guided bomb can still be gliding after the reload is complete.
    -- Stay on the pass until the live seeker resolves this target.
    if rack.code=="GPB" then
        for _,a in ipairs(s.airMissiles) do
            if a.ally and a.source==o.id and a.store=="GPB" and a.target==t then return true end
        end
    end
    if o.burst or s.tick<(timers.wingSP or 0) or s.tick<(timers.wingReady or 0)
        or s.tick<(o.nextSolution or 0) or o.specialAmmo<=0 then return end
    o.nextSolution=s.tick+12
    local x,y,z=t.x-o.x,t.y-o.y,t.z-o.z
    local forward=x*o.fx+y*o.fy+z*o.fz
    if forward<240 or forward>AC6Weapons.ranges[2] then return end
    local g=rack.profile
    if g.bomb then
        if rack.code=="GPB" and (y>=0 or x*x+y*y+z*z>g.lock2) then return end
        local speed=sqrt(o.vx^2+o.vy^2+o.vz^2)
        local a=rack.solution or {}
        rack.solution=a
        solve(a,o,rack.next,g,scene,speed,t)
        if not a.time then return end
        local dx,dz=t.x+(t.vx or 0)*a.time-a.ix,t.z+(t.vz or 0)*a.time-a.iz
        -- Keep the attack run aligned with the lethal centre. Expanding
        -- the blast alone must not make Shamrock release earlier.
        if dx*dx+dz*dz+(t.y-a.iy)^2>((g.releaseRadius or g.radius)*.375)^2 then return end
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
        if side*side+up*up>(g.radius*.625)^2 or scene.shot(o.x,o.y,o.z,x,y,z)<.98 then return end
        o.burst={index=1,due=s.tick,profile=g}
        B.ripple(o,s,false)
    end
    o.specialAmmo=o.specialAmmo-1
    rack.ammo=o.specialAmmo
    local tail=g.pods and (g.salvo-1)*max(1,g.interval) or 0
    timers.wingSP,timers.wingReady=s.tick+tail+rack.delay,s.tick+36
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
    fly(o,x+(t.vx or 0)*lead,dy,z+(t.vz or 0)*lead,320)
end
function B.release(p,s,scene,r,slot,target)
    local g=r.profile
    if r.code=="RCL" then
        s.burst={index=1,due=s.tick,profile=g}
        B.ripple(p,s,false)
        return
    end
    local a=round(s,p,r.code,g)
    solve(a,p,slot,g,scene,nil,target)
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
    local direct
    for _,o in ipairs(s.targets) do
        if o.health>0 and not o.unmarked then
            local x,y,z=o.x-a.x,o.y-a.y,o.z-a.z
            local along=x*a.fx+y*a.fy+z*a.fz
            local r=o.kind=="air" and 8 or 4
            if along>=-r and along<step*t+r then
                local gap=x*x+y*y+z*z-along*along
                if gap<r*r then
                    local q=max(0,(along-sqrt(r*r-gap))/step)
                    if q<t then t,direct=q,o end
                end
            end
        end
    end
    a.travel=a.travel+step*t
    a.x,a.y,a.z=a.x+t*dx,a.y+t*dy,a.z+t*dz
    if t<1 then return true,direct end
end

-- The dispenser is consumed once. Lobes in the strip separate above the
-- terrain and each tests its own ground contact (including slopes, roads
-- and bridges). Use one representative per lobe, not a particle per fragment.
local function scatter(a,s,scene,t)
    local speed=max(1,sqrt(a.vx*a.vx+a.vz*a.vz))
    local fx,fz=a.vx/speed,a.vz/speed
    local list=a.ally and s.airMissiles or s.shots
    for i=-5,5 do
        local side=i==0 and 0 or ((i%2==0) and 23 or -23)
        local b={kind=2,store="SFFS",fragment=true,profile=a.profile,age=0,born=s.tick,
            lifetime=a.lifetime-a.age,ally=a.ally,source=a.source,weapon=a.weapon,
            x=a.x,y=a.y,z=a.z,ox=a.x,oy=a.y,oz=a.z,travel=0,
            rx=a.rx,ry=a.ry,rz=a.rz,ux=a.ux,uy=a.uy,uz=a.uz,
            vx=a.vx+fx*i*29+fz*side,vy=a.vy-gravity*t+i*2.5,vz=a.vz+fz*i*29-fx*side}
        freeFall(b,scene)
        attitude(b,b.vx,b.vy,b.vz)
        list[#list+1]=b
        if not b.ally then AC6Finale.shotStart(s,b) end
    end
    if a.path then AC6Finale.shotSample(s,a,false) end
end

local function guided(a,scene)
    local o=a.target
    if o and o.health>0 and o.kind~="air" and not o.unmarked then
        a.gx,a.gy,a.gz=o.x,o.y,o.z
    end
    local dx,dy,dz,done=B.topStep(a.topPath,a.x,a.y,a.z,a.gx,a.gy,a.gz,
        a.cruise/120,a.age<=12 and 0 or 2.8/120)
    local h=scene.shot(a.x,a.y,a.z,dx,dy,dz)
    a.x,a.y,a.z=a.x+h*dx,a.y+h*dy,a.z+h*dz
    attitude(a,120*dx,120*dy,120*dz)
    if h<1 or done then
        if o and o.health>0 and not o.unmarked and o.kind~="air"
            and (o.x-a.x)^2+(o.y-a.y)^2+(o.z-a.z)^2<12^2 then
            return true,o
        end
        return true
    end
end

function B.advance(a,s,p,scene,room)
    local impact,direct
    if a.fuse then
        if a.age<a.fuse then return false end
        impact=true
    elseif a.eta then
        impact,direct=guided(a,scene)
    elseif a.store~="RCL" then
        local t=a.age/120
        if a.time and t>=a.time then
            a.x,a.y,a.z=a.ix,a.iy,a.iz
            impact=true
        else
            a.x,a.y,a.z=a.ox+a.vx*t,a.oy+(a.vy-.5*gravity*t)*t,a.oz+a.vz*t
            attitude(a,a.vx,a.vy-gravity*t,a.vz)
            if a.split and t>=a.split then scatter(a,s,scene,t) return true end
        end
    else impact,direct=rocket(a,s,scene) end
    local hit
    if impact then
        if a.store=="FAEB" and not a.fuse then
            -- A short dispersal puff precedes the single damaging flash.
            a.fuse=a.age+16
            if #s.effects<10 then
                s.effects[#s.effects+1]={x=a.x,y=a.y+14,z=a.z,size=104,age=0}
            end
            return false
        end
        hit=AC6Weapons.splash(p,a,direct,scene,room)
        if #s.effects<10 then
            local fuel=a.store=="FAEB"
            s.effects[#s.effects+1]={x=a.x,y=a.y+(fuel and 36 or 0),z=a.z,
                size=fuel and min(1600,a.profile.radius*1.85) or min(260,a.profile.radius*1.35),age=0,fuel=fuel}
        end
    end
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
for _,name in ipairs({"ugb","rcl","lasm","gpb","sffs","faeb","xagm"}) do
    B.art[string.upper(name)]={
        panel={tex(name.."_mssl"),tex(name.."_sp")},
        esm={tex("esm_"..name.."_mssl"),tex("esm_"..name.."_sp")},
        banner=tex(name.."_switch"),ready=tex(name.."_ready"),empty=tex(name.."_dry")}
end
-- The two common stores have plane-specific silhouettes but share their
-- own icons, launch notices and gauges with the F-16C.
local function sharedPlate(name,art)
    return {panel={tex(name.."_mssl"),tex(name.."_sp")},
        esm={tex("esm_"..name.."_mssl"),tex("esm_"..name.."_sp")},
        banner=art and art.banner,
        ready=art and art.ready,empty=art and art.empty}
end
local mirageXMA=sharedPlate("mir_xma4")
local warthogRCL=sharedPlate("a10_rcl",B.art.RCL)
function B.plate(s)
    local code=s.racks[2].code
    if s.plane==2 and code=="XMA4" then return mirageXMA end
    if s.plane==3 and code=="RCL" then return warthogRCL end
    return B.art[code]
end
function B.reticle(p,c,k,project,mark)
    local s=p.weapons
    local r=s.racks[2]
    if s.mode~=2 or r.ammo==0 then return end
    local x,y
    local designation=r.code=="GPB" and s.salvo[1]
    if r.code=="GPB" and not designation and s.selected and s.selected.since then return end
    if designation then
        x,y=project(c,designation.x,designation.y,designation.z)
    elseif r.profile.bomb then
        local aim=s.solution
        if not aim or not aim.time then return end
        x,y=project(c,aim.ix,aim.iy,aim.iz)
    elseif r.code=="RCL" then
        x,y=project(c,p.x+2500*(p.fx-depression*p.ux),p.y+2500*(p.fy-depression*p.uy),
            p.z+2500*(p.fz-depression*p.uz))
    end
    if not x or x<0 or x>D.w or y<0 or y>D.h then return end
    if r.profile.bomb and (not c.free or c.hudX) then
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
    -- Locked GPB uses the contact's red circle, with no second green ring.
    if not designation then mark(c.alert and D.red[ring] or ring,x,y,84*k,84*k) end
end
-- Right-hand contours of the HUD artwork in tools/weapon_art.py.
-- Each pair is (half width, row), measured from the centre of the icon.
-- The two air-to-air racks share the slightly wider 26x100 source.
local missile={0,2,4,13,4,19,12,26,4,25,4,77,9,88,9,96,3,96,3,99}
local contours={
    MSSL=missile,XMA4=missile,
    UGB ={0,2,4,7,7,18,8,33,8,65,5,80,9,96,9,98},
    RCL ={10,2,10,98},
    LASM={0,2,4,7,5,16,5,46,11,60,11,66,5,64,5,86,9,94,9,98},
    GPB ={0,2,3,3,3,9,8,15,8,20,4,19,7,31,7,67,4,81,9,91,9,98},
    SFFS={0,2,4,4,7,12,7,85,10,94,10,98},
    FAEB={0,2,6,4,10,14,10,69,5,82,9,85,9,97},
    XAGM={0,2,6,5,7,15,7,53,11,78,11,88,8,88,8,98}
}
local charge=Colour(99,255,162,190)
local hotCharge=Colour(255,116,102,204)
local floor=math.floor
-- Compile adjacent rows of equal width once per silhouette and HUD size.
-- The tint fits inside the existing outline, including the gaps under fins.
local function gauge(shape,w,h)
    if shape.w==w and shape.h==h then return shape.runs end
    local runs={}
    local scale=w/(shape==missile and 26 or 24)
    for row=h-1,0,-1 do
        local y=(row+.5)*100/h
        local half
        if y>=shape[2]+1 and y<=shape[#shape]-1 then
            for i=1,#shape-3,2 do
                local a,b=shape[i+1],shape[i+3]
                if a<=y and y<b then
                    local t=(y-a)/(b-a)
                    half=shape[i]+(shape[i+2]-shape[i])*t
                    -- First crossing from the centre, including the thin
                    -- cut-outs where the trailing edge doubles back.
                    if shape[i+5] and shape[i+5]<b and y>=shape[i+5] then half=shape[i+4] end
                    break
                end
            end
        end
        if half and half>1 then
            local left=floor(w*.5-(half-1)*scale+.5)
            if left*2<w then
                local last=runs[#runs]
                if last and last[1]==left and last[2]==row+1 then
                    last[2]=row
                else
                    runs[#runs+1]={left,row,row+1}
                end
            end
        end
    end
    shape.w,shape.h,shape.runs=w,h,runs
    return runs
end
local function reload(code,x,y,k,remaining,red)
    local w,h=max(1,floor(24*k+.5)),max(1,floor(100*k+.5))
    local runs=gauge(contours[code] or missile,w,h)
    if #runs==0 then return end
    local l,t=floor(x-12*k+.5),floor(y-50*k+.5)
    local first,last=runs[#runs][2],runs[1][3]
    local top=first+floor((last-first)*remaining+.5)
    local color=red and hotCharge or charge
    for i=1,#runs do
        local band=runs[i]
        if band[3]<=top then break end
        local a=max(band[2],top)
        D.sprite(1,l+band[1],t+a,w-2*band[1],band[3]-a,-61,color)
    end
end
function B.indicator(r,art,x,y,k,red,mark,queue)
    local wide=r.plane==3
    local inner,outer=wide and 103 or 81,wide and 140 or 117
    local pod=r.code=="RCL"
    for i=1,#r do
        local offset
        if pod then offset=wide and 110 or 81
        elseif #r==2 then offset=(i==1 and -1 or 1)*(wide and 110 or 81)
        else offset=i==1 and -outer or i==2 and -inner or i==3 and inner or outer end
        local u=x+(106+offset)*k
        local v=y+((#r==4 and abs(offset)==outer) and 107 or 91)*k
        local ready=r[i]==0
        if ready and queue then
            for j=1,#queue do
                if queue[j].slot==i then ready=false break end
            end
        end
        local icon=ready and art.ready or art.empty
        mark(red and red[icon] or icon,u,v,24*k,100*k)
        if r[i]>0 and r[i]<r.delay then
            reload(r.code,u,v,k,r[i]/r.delay,red)
        end
    end
end
AC6Strike=B
