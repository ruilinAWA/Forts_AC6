-- Tactical overlays, independent of the orbit camera and world detail level.
local D=AC6Draw
local R={}
local min,max,floor,abs=math.min,math.max,math.floor,math.abs
local function round(x) return floor(x+.5) end
local function tex(n) return D.texture("hud_r_"..n) end
-- The old close-up artwork has no inner rings, so it also serves as
-- the stationary frame while the range marks move between scales.
local frame,medium,wide,rangeMark=tex("scope_near"),tex("scope"),tex("scope_wide"),tex("range")
local urgentRange,mediumRange,wideRange=600,1600,4800
local overview,mission=tex("overview"),tex("mission")
local ring,charge,header=tex("ring"),tex("charge"),tex("destroyed")
local wing={standby=tex("standby"),attack=tex("attack"),cover=tex("cover")}
local operations={[0]=mission}
for i=1,#AC6Orders.sectors do operations[i]=tex("op"..i) end
for _,id in pairs(operations) do D.warningSkin(id) end
for _,id in ipairs({frame,medium,wide}) do D.warningSkin(id) end
D.warningSkin(header)
local support={attack=tex("all_attack"),cover=tex("all_cover")}
local request={attack=tex("ask_attack"),cover=tex("ask_cover")}
local empty=tex("no_support")
local models={}
for _,name in ipairs({"b52","mir","uh9","f18","rafale","ac130","ah64","f4e","f16","su33"}) do
    models[name]=tex(name)
end
local jets,sheets,digits,missiles,arrows={},{},{},{},{}
for j=0,35 do arrows[j]=tex("withdraw"..j) end
for j=0,17 do missiles[j]=tex("missile"..j) end
for j=0,35 do jets[j]=tex("jet"..j) end
for j=0,15 do sheets[j]=tex("sheet"..j) end
for j=0,9 do digits[j]=tex("digit"..j) end
local white=Colour(255,255,255,255)
local green=Colour(106,255,159,255)
local blue=Colour(89,192,255,255)
local enemy=Colour(47,240,89,255)
local function draw(id,x,y,w,h,c)
    D.sprite(id,round(x),round(y),max(1,round(w)),max(1,round(h)),-70,c or white)
end
local function number(x,y,value,count,k,c)
    for i=count-1,0,-1 do
        draw(digits[value%10],x+i*16*k,y,16*k,28*k,c)
        value=floor(value/10)
    end
end

-- Small scope is heading up. Tactical sheets and the overview are north up.
-- Overlapping sheets leave 4 km of margin and 2 km of hysteresis at seams.
local function sheet(pos,index,lo,hi)
    if index and abs(pos-index*18000)<10000 then return index end
    return min(hi,max(lo,round(pos/18000)))
end
local function tracked(o,s)
    return not o.stealthBit or (o.lastSeen and s.tick-o.lastSeen<AC6Weapons.trackTicks)
end
-- The receiver still has three urgency levels. The map stops at level 2.
function R.threat(p)
    local s=p.weapons
    if not s then return 3 end
    local zoom,tone=3,nil
    for _,a in ipairs(s.airMissiles) do
        if a.player and not a.ally and a.target==(p.client or 0) and a.sortie==p.sortie then
            local x,z=a.x-p.x,a.z-p.z
            local d2=x*x+z*z
            if d2<=urgentRange^2 then return 2,1 end
            if d2<=mediumRange^2 then zoom=2 end
            tone=min(tone or 3,zoom)
        end
    end
    if zoom==3 then
        for _,o in ipairs(s.targets) do
            if o.health>0 and o.kind=="air" and (not o.unmarked or o.flight) and tracked(o,s)
                and (o.x-p.x)^2+(o.z-p.z)^2<=mediumRange^2 then
                zoom=2
                break
            end
        end
    end
    return zoom,tone
end
-- Test the rotating square before pinning a marker to its nearest edge.
local function project(map,o)
    local u,v=o.x-map.ox,o.z-map.oz
    local dx,dy=(u*map.ca-v*map.sa)*map.scale,-(v*map.ca+u*map.sa)*map.scale
    local extent=max(abs(dx),abs(dy))
    if extent<=map.limit then return dx,dy,extent end
end
local function contact(map,o,k,ally,selected,overviewMode,s)
    local dx,dy,extent=project(map,o)
    if not dx then return end
    local x,y,ca,sa=map.cx,map.cy,map.ca,map.sa
    local red=o.required and AC6Weapons.targetColor(o)
    local ink=ally and blue or red or enemy
    local outline,bar=ally and blue or green,white
    if o.stealthBit then
        if not tracked(o,s) then return end
        local age=s.tick-o.lastSeen
        if age>0 then
            local a=max(1,round(255*(1-age/AC6Weapons.trackTicks)))
            ink,outline,bar=Colour(47,240,89,a),Colour(106,255,159,a),Colour(255,255,255,a)
        end
    end
    local op=s and s.operation
    local radius=map.side*.5-8*k
    if extent>radius then
        local q=radius/extent
        draw(1,x+dx*q-4*k,y+dy*q-3*k,8*k,6*k,ink)
        return
    end
    x,y=x+dx,y+dy
    if op and op~=0 and o.role~="wing" and AC6Orders.matches(o,op) then
        draw(ring,x-14*k,y-14*k,28*k,28*k,outline)
    end
    if ally and o.kind and o.kind~="air" then
        draw(1,x-6*k,y-6*k,12*k,12*k,blue)
        return
    end
    local vx,vz=o.vx or 0,o.vz or 0
    local dir=math.atan2(vx*ca-vz*sa,vz*ca+vx*sa)
    draw(jets[round(dir*18/math.pi)%36],x-10*k,y-10*k,20*k,20*k,ink)
    if (o.required and not overviewMode) or selected then
        draw(ring,x-11*k,y-11*k,22*k,22*k,red or outline)
    end
    if selected then draw(1,x-4*k,y+12*k,8*k,2*k,bar) end
end

-- Rotate both the position and course into the same frame as contacts.
-- Keep the whole rectangle inside the scope even for out-of-range shots.
local function missile(map,a,vx,vz,c,size)
    local dx,dy,extent=project(map,a)
    if not dx then return end
    local cx,cy,ca,sa=map.cx,map.cy,map.ca,map.sa
    local q=min(1,(map.side-size-2)*.5/max(1,extent))
    local angle=math.atan2(vx*ca-vz*sa,vz*ca+vx*sa)
    draw(missiles[round(angle*18/math.pi)%18],cx+dx*q-size*.5,cy+dy*q-size*.5,size,size,c)
end

local function warningFrame(x,y,side,width)
    draw(1,x,y,side,width,D.warningInk)
    draw(1,x,y+side-width,side,width,D.warningInk)
    draw(1,x,y,width,side,D.warningInk)
    draw(1,x+side-width,y,width,side,D.warningInk)
end
local boundary=Colour(63,237,100,162)
-- Project a world edge as a unit direction and a distance interval in pixels.
-- Clip before dashing so the close rotating scope never draws the whole map.
local function clip(lo,hi,start,rate,h)
    if abs(rate)<1e-7 then
        if abs(start)>h then return 1,0 end
        return lo,hi
    end
    local a,b=(-h-start)/rate,(h-start)/rate
    return max(lo,min(a,b)),min(hi,max(a,b))
end
function R.perimeter(f,cx,cy,ox,oz,ca,sa,scale,side,alert,paint)
    local b=AC6Region.bounds
    local west=f and f.westLimit or b.west
    local half=side/2-2
    local function edge(x,z,dx,dz,length,dashed)
        local u,v=(x-ox)*scale,(z-oz)*scale
        local a,c=u*ca-v*sa,-u*sa-v*ca
        local ax,ay=dx*ca-dz*sa,-dx*sa-dz*ca
        local lo,hi=clip(0,length*scale,a,ax,half)
        lo,hi=clip(lo,hi,c,ay,half)
        if hi<=lo then return end
        local color=alert and D.warningInk or dashed and green or boundary
        local step=dashed and min(26,max(8,scale*2600)) or hi-lo+1
        local start=dashed and floor(lo/step)*step or lo
        for t=start,hi,step do
            local l,r=max(lo,t),min(hi,t+(dashed and step*.42 or step))
            if r>l then
                local px,py=cx+a,cy+c
                if abs(ax)<1e-7 or abs(ay)<1e-7 then
                    paint(1,px+min(ax*l,ax*r),py+min(ay*l,ay*r),
                        abs(ax)*(r-l)+1,abs(ay)*(r-l)+1,color)
                else
                    local stride=1/max(abs(ax),abs(ay))
                    for i=l,r,stride do paint(1,px+ax*i,py+ay*i,1,1,color) end
                end
            end
        end
    end
    edge(west,b.south,0,1,b.north-b.south)
    edge(b.east,b.south,0,1,b.north-b.south)
    edge(west,b.south,1,0,b.east-west)
    edge(west,b.north,1,0,b.east-west)
    if f and f.lineReady then
        edge(AC6Finale.west,b.south+500,0,1,b.north-b.south-1000,true)
    end
end

-- A travelling group of three hollow arrows, relative to the aircraft on
-- every map. West is straight ahead on a heading of 270 degrees.
local function withdrawal(s,px,py,cx,cy,ox,oz,ca,sa,scale,side,k,mode)
    local f=s.finale
    if not f or f.phase~="escape" or not f.lineReady then return end
    local age=AC6Finale.escapeTicks-f.left-AC6Finale.lineTicks
    local size=26*k
    local dir=round(math.atan2(-ca,-sa)*18/math.pi)%36
    local limit=(side-size)/2
    local dist=min(109*k,limit+(mode==1 and 0 or px-cx)-18*k)
    for i=-1,1 do
        local pulse=(age/120-i*.16)%1
        local r=dist+i*18*k
        local x,y=px-ca*r,py+sa*r
        if r>10*k and max(abs(x-cx),abs(y-cy))<=limit+.01 then
            draw(arrows[dir],x-size/2,y-size/2,size,size,Colour(237,249,255,round(42+151*(1-pulse)^2)))
        end
    end
    if mode==1 then return end
    local b=AC6Region.bounds
    local x=cx+(AC6Finale.west-ox)*scale
    for n=0,4 do
        local z=b.south+(b.north-b.south)*(.2+.15*n)
        local y=cy-(z-oz)*scale
        for j=0,2 do
            local u=(age/198+j*.16)%1
            local r=(5+38*u)*k
            if max(abs(x-cx),abs(y-cy))+r<=side/2 then
                draw(ring,x-r,y-r,2*r,2*r,Colour(64,173,255,round(200*(1-u))))
            end
        end
    end
end
-- Local display state only. Integrate a critically damped zoom in screen
-- scale, retaining velocity if a threat turns back across the threshold.
local owner,sortie,blend,velocity,hold
local zoomOutDelay=2
local function ease(goal,dt)
    if dt<=0 or (blend==goal and velocity==0) then return end
    local rate=10
    local delta=blend-goal
    local v=velocity+rate*delta
    local decay=math.exp(-rate*dt)
    blend=goal+(delta+v*dt)*decay
    velocity=(velocity-rate*v*dt)*decay
    if abs(blend-goal)<.003 and abs(velocity)<.03 then blend,velocity=goal,0 end
end
local function scope(p,zoom,dt)
    local goal=zoom==2 and 1 or 0
    if owner~=p.weapons or sortie~=p.sortie or not dt then
        owner,sortie,blend,velocity=p.weapons,p.sortie,goal,0
        hold=goal*zoomOutDelay
    elseif dt>0 then
        -- Only zoom out after two uninterrupted seconds clear of threats.
        -- A brief crossing must not reverse an in-progress zoom in.
        if zoom==2 then hold=zoomOutDelay end
        local nearTime=zoom==2 and dt or min(hold,dt)
        if zoom~=2 then hold=hold-nearTime end
        ease(1,nearTime)
        ease(0,dt-nearTime)
    end
    if blend==0 then return 2*wideRange,wide end
    if blend==1 then return 2*mediumRange,medium end
    return 2*wideRange/(1+blend*(wideRange/mediumRange-1)),frame
end
local function rangeCircle(cx,cy,side,span,metres,alert,opacity)
    local radius=276*metres/span
    local size=side*radius/138
    local alpha=round(min(255,(alert and 154 or 136)*46/radius)*opacity)
    if alpha<=0 then return end
    local ink=alert and Colour(252,87,69,alpha) or Colour(84,229,116,alpha)
    D.sprite(rangeMark,cx-size*.5,cy-size*.5,size,size,-70,ink)
end
local function plot(p,x,y,k,mode,side,paused,alert,span,chart)
    local s=p.weapons
    local ox,oz,ca,sa=p.x,p.z,1,0
    local heading=math.rad(p.heading or 0)
    if mode==1 then
        ca,sa=math.cos(heading),math.sin(heading)
    elseif mode==2 then
        local m=AC6Mission
        s.col=sheet(p.x-m.centreX,s.col,-1,2)
        s.row=sheet(p.z-m.centreZ,s.row,-2,1)
        ox,oz=m.centreX+s.col*18000,m.centreZ+s.row*18000
        span,chart=516*m.metresPerPixel,sheets[(s.row+2)*4+s.col+1]
    else
        local map=AC6Region.overview
        ox,oz=map.x,map.z
        span,chart=map.span,overview
    end
    local scale=side/span
    local cx,cy=x+side*.5,y-side*.5
    -- Keep a 200 m fringe at every zoom. Charts retain all tracks.
    local map={cx=cx,cy=cy,ox=ox,oz=oz,ca=ca,sa=sa,scale=scale,side=side,
        limit=mode==1 and side*.5+200*scale or math.huge}
    draw(alert and D.red[chart] or chart,x,y-side,side,side)
    if chart==frame then
        rangeCircle(cx,cy,side,span,urgentRange,alert,1)
        -- Fade the moving ring as it meets the fixed perimeter.
        rangeCircle(cx,cy,side,span,mediumRange,alert,min(1,(1-blend)*10))
    end
    if alert and mode~=1 then
        warningFrame(x,y-side,side,1)
    end
    if mode==3 or (s.finale and s.finale.westLimit) then
        R.perimeter(s.finale,cx,cy,ox,oz,ca,sa,scale,side,alert,draw)
    end
    if s.finale then AC6Debrief.plot(s.finale,cx,cy,ox,oz,ca,sa,scale,side,draw) end
    local marker=k*(mode==1 and 1 or mode==2 and 1.12 or .58)
    for _,o in ipairs(s.friends) do
        if (o.health or 1)>0 then
            contact(map,o,o.role=="wing" and marker*1.25 or marker,true,false,mode==3,s)
        end
    end
    for _,o in ipairs(s.targets) do
        if o.health>0 and o~=s.selected and (not o.unmarked or o.flight) then
            contact(map,o,marker,false,false,mode==3,s)
        end
    end
    if s.selected and s.selected.health>0 then
        contact(map,s.selected,marker,false,true,mode==3,s)
    end
    if p.squad then
        for _,mate in ipairs(p.squad) do
            contact(map,mate,marker*1.25,true,false)
            for _,a in ipairs(mate.weapons.shots) do
                if a.kind~=0 then
                    missile(map,a,a.fx,a.fz,blue,max(10,14*k))
                end
            end
        end
        if not paused then AC6Coop.label(p.client,x+70*k,y-side-19*k,k) end
    end
    local px,py=cx+(p.x-ox)*scale,cy-(p.z-oz)*scale
    withdrawal(s,px,py,cx,cy,ox,oz,ca,sa,scale,side,k,mode)
    local dir=mode==1 and 0 or round(heading*18/math.pi)%36
    local size=mode==1 and 23*k or 18*k
    draw(jets[dir],px-size*.5,py-size*.5,size,size,white)

    local sizeMissile=max(10,(mode==3 and 13 or 17)*k)
    for _,a in ipairs(s.shots) do
        if a.kind~=0 then
            missile(map,a,a.fx,a.fz,white,sizeMissile)
        end
    end
    for _,a in ipairs(s.enemyMissiles) do
        missile(map,a,a.dx,a.dz,enemy,sizeMissile)
    end
    for _,a in ipairs(s.airMissiles) do
        missile(map,a,a.dx,a.dz,a.ally and blue or enemy,sizeMissile)
    end
    local f=s.finale
    if f and f.phase=="nimbus" then
        for _,g in ipairs(f.zones) do
            for _,a in ipairs(g.shots) do
                local mx,_,mz=AC6Finale.position(a,f.time)
                if mx then
                    missile(map,{x=mx,z=mz},a.vx,a.vz,enemy,sizeMissile)
                end
            end
        end
    end
end
function R.pause(p,x,y,side)
    plot(p,x,y+side,side/516,3,side,true)
end
function R.hud(p,alert,zoom,dt)
    local s=p.weapons
    local k=min(D.h/1080,D.w/1720)
    local x,y=140*k,D.h-106*k
    local mode=s.radar
    local side=(mode==1 and 288 or 516)*k
    -- Keep the countdown running behind either large map, never on pause.
    local span,chart=scope(p,zoom or R.threat(p),dt)
    plot(p,x,y,k,mode,side,false,alert,span,chart)
    local strip=operations[s.operation] or mission
    draw(alert and D.red[strip] or strip,x,y,288*k,28*k)
    local wx=x+(mode==1 and 304 or 532)*k
    local call=s.signal or s.support
    local modeLabel=call and not call.wingOverride and call.mode or s.wing
    draw(wing[modeLabel] or wing.standby,wx,y-113*k,220*k,86*k)
    if s.deniedUntil and s.tick<s.deniedUntil then
        draw(empty,wx,y-146*k,220*k,28*k)
    elseif call then
        draw((s.signal and request or support)[call.mode],wx,y-146*k,220*k,28*k)
        if not s.signal then
            draw(1,wx,y-117*k,220*k*(call.expires-s.tick)/AC6Orders.duration,2*k,green)
        end
    end
    draw(charge,x+304*k,y+8*k,290*k,20*k)
    for j=0,s.charge-1 do
        draw(1,x+(306+j*58)*k,y+11*k,51*k,14*k,green)
    end

    if s.awaitingRetreat and (not s.finale or s.finale.phase=="hold") then return end
    -- Leave room above the largest chart for all four simultaneous kills.
    local top=min(D.h*(AC6Camera.external and .073 or .264),y-side-146*k)
    draw(alert and D.red[header] or header,x,top,183*k,28*k)
    for j,item in ipairs(s.feed) do
        local c=item.ally and blue or alert and D.warningInk or green
        local v=top+j*26*k
        number(x+2*k,v,item.points,3,k,c)
        draw(models[item.model],x+94*k,v,156*k,28*k,c)
    end
end
AC6Radar=R
