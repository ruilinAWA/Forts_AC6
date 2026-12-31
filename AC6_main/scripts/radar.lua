-- Tactical overlays, independent of the orbit camera and world detail level.
local D=AC6Draw
local R={optics=false} -- Keep the target pod off the flight HUD.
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
local sipliOps,sipliDone,sipliLost={},{},{}
for i=0,3 do
    sipliOps[i]=tex("sipli"..i)
    D.warningSkin(sipliOps[i])
    if i>0 then sipliDone[i],sipliLost[i]=tex("sipli_done"..i),tex("barto_lost"..i) end
end
local operations={[0]=mission}
for i=1,#AC6Orders.sectors do operations[i]=tex("op"..i) end
for _,id in pairs(operations) do D.warningSkin(id) end
for _,id in ipairs({frame,medium,wide}) do D.warningSkin(id) end
D.warningSkin(header)
local support={attack=tex("all_attack"),cover=tex("all_cover")}
local request={attack=tex("ask_attack"),cover=tex("ask_cover")}
local empty=tex("no_support")
local models={}
for _,name in ipairs({"b52","mir","uh9","f14","f18","rafale","ac130","ah64","f4e","f16","su33","c17","abn","ifv","tank","launcher","aaa","howitzer","sam","tent","apc","tower","sub","container","storage","vehicle",
    "watch","gate","pillbox","armory","barracks","antenna","water","bridge","train","gunpost","radar4","tunnel","radome","flak"}) do
    models[name]=tex(name)
end
local jets,digits,missiles,arrows={},{},{},{}
for j=0,35 do arrows[j]=tex("withdraw"..j) end
for j=0,17 do missiles[j]=tex("missile"..j) end
for j=0,35 do jets[j]=tex("jet"..j) end
for j=0,9 do digits[j]=tex("digit"..j) end
local white=Colour(255,255,255,255)
local green=Colour(106,255,159,255)
local blue=Colour(89,192,255,255)
local blueMissile=Colour(39,141,255,255)
local blinkOff=Colour(255,255,255,0)
local enemy=Colour(47,240,89,255)
local dimEnemy=Colour(47,240,89,76)
local dimAlly=Colour(89,192,255,76)
local function draw(id,x,y,w,h,c)
    D.sprite(id,round(x),round(y),max(1,round(w)),max(1,round(h)),-70,c or white)
end
local function number(x,y,value,count,k,c)
    for i=count-1,0,-1 do
        draw(digits[value%10],x+i*16*k,y,16*k,28*k,c)
        value=floor(value/10)
    end
end

function R.tracked(o,s)
    return not o.stealthBit or (o.lastSeen and s.tick-o.lastSeen<AC6Weapons.trackTicks)
end
-- Only solid, playable limits affect automatic range. The dashed return
-- line is an objective, not a collision boundary.
local function borderZoom(p)
    local region=p.mission==4 and AC6Bartolomeo or p.mission==3 and AC6Sipli or p.mission==2 and AC6Vitoze or AC6Region
    local d=region.clearance(p.x,p.z,p.weapons.finale)
    local reach=p.mission==2 and AC6Brillante.wide or wideRange
    if d<=reach then return d<=mediumRange and 2 or 3,d end
end
-- The receiver still has three urgency levels. The map stops at level 2.
function R.inbound(p,a)
    return a.player and not a.ally and a.target==(p.client or 0) and a.sortie==p.sortie
end
function R.threat(p)
    local s=p.weapons
    if not s then return 3 end
    local forced=borderZoom(p)
    local zoom,tone=3,nil
    for _,a in ipairs(s.airMissiles) do
        if R.inbound(p,a) then
            local x,z=a.x-p.x,a.z-p.z
            local d2=x*x+z*z
            if d2<=urgentRange^2 then zoom,tone=2,1 break end
            if d2<=mediumRange^2 then zoom=2 end
            tone=min(tone or 3,zoom)
        end
    end
    if not forced and zoom==3 then
        for _,o in ipairs(s.targets) do
            if o.health>0 and o.kind=="air" and not o.unmarked and R.tracked(o,s)
                and (o.x-p.x)^2+(o.z-p.z)^2<=mediumRange^2 then
                zoom=2
                break
            end
        end
    end
    return forced or zoom,tone
end
-- Paint the pulses behind contacts, including fields centred off the chart.
local bartoOverview=D.texture("bay/barto/overview")
local sipliOverview=D.texture("bay/sipli/overview")
local valleyOverview=D.texture("bay/vitoze/overview")
local disk,bracket=tex("esm"),tex("esm_bracket")
-- At 00:18-00:25 of the departure recording each front repeats after
-- ~2.55 s. The next one starts as the previous one reaches half radius.
-- The coverage radius used by the simulation never depends on this phase.
local interval=306 -- 120 Hz
local travel=2*interval
local fronts,jammers={},{}
for alpha=1,63 do
    fronts[alpha]=Colour(17,121,248,alpha)
    jammers[alpha]=Colour(233,63,35,alpha)
end
local stationInk=Colour(54,161,250,216)
local groundInk=Colour(28,142,237,230)
local arcs={}
for i=0,99 do arcs[i]=D.texture("bay/vitoze/arc"..i) end

-- Intersect a disk quadrant and the map in coordinates measured outwards
-- from the transmitter. Two rectangles and a curved corner tile the result
-- without translucent triangle seams, even if the centre is off the map.
local function slice(art,x,y,sx,sy,a,b,u,v,ink)
    local x0,y0=round(x+sx*a),round(y+sy*b)
    local x1,y1=round(x+sx*u),round(y+sy*v)
    if x0~=x1 and y0~=y1 then
        D.sprite(art,min(x0,x1),min(y0,y1),abs(x1-x0),abs(y1-y0),-70,ink)
    end
end
local function quadrant(x,y,r2,ink,sx,sy,a,b,u,v)
    if u<=a or v<=b or a*a+b*b>=r2 then return end
    if u*u+v*v<=r2 then slice(1,x,y,sx,sy,a,b,u,v,ink) return end
    u=min(u,math.sqrt(r2-b*b))
    v=min(v,math.sqrt(r2-a*a))
    local i=max(a,math.sqrt(max(0,r2-v*v)))
    local j=max(b,math.sqrt(max(0,r2-u*u)))
    if i>a then slice(1,x,y,sx,sy,a,b,i,v,ink) end
    if j>b then slice(1,x,y,sx,sy,i,b,u,j,ink) end
    if u<=i or v<=j then return end
    local xcurve=round(4*(u-i)/(u+i))
    local ycurve=round(4*(v-j)/(v+j))
    local mask=(xcurve*5+ycurve)*4+(sx<0 and 1 or 0)+(sy<0 and 2 or 0)
    slice(arcs[mask],x,y,sx,sy,i,j,u,v,ink)
end
local function field(x,y,r,ink,l,t,side)
    local right,bottom=l+side,t+side
    if r<1 or x+r<=l or x-r>=right or y+r<=t or y-r>=bottom then return end
    if x-r>=l and x+r<=right and y-r>=t and y+r<=bottom then
        slice(disk,x,y,1,1,-r,-r,r,r,ink)
        return
    end
    local r2=r*r
    if max(x-l,right-x)^2+max(y-t,bottom-y)^2<=r2 then
        draw(1,l,t,side,side,ink)
        return
    end
    for sx=-1,1,2 do
        local a,u=max(0,sx==1 and l-x or x-right),min(r,sx==1 and right-x or x-l)
        if u>a then
            quadrant(x,y,r2,ink,sx,1,a,max(0,t-y),u,min(r,bottom-y))
            quadrant(x,y,r2,ink,sx,-1,a,max(0,y-bottom),u,min(r,y-t))
        end
    end
end
local function coverage(m,s,hostile)
    local list=hostile and s.enemyStations or s.stations
    local waves=hostile and jammers or fronts
    local l,t=round(m.cx-m.side*.5),round(m.cy-m.side*.5)
    local side=round(m.side)
    local phase=s.tick%interval
    for i,o in ipairs(list) do
        if o.health>0 and not o.hold then
            local r=(o.esmRadius or s.esmRadius or AC6Brillante.radius)*m.scale
            local u,v=o.x-m.ox,o.z-m.oz
            local x=m.cx+(u*m.ca-v*m.sa)*m.scale
            local y=m.cy-(v*m.ca+u*m.sa)*m.scale
            -- Stagger neighbouring transmitters to spread clipping changes.
            local first=(phase+(i-1)*7)%interval
            for age=first,travel-1,interval do
                local fraction=age/travel
                local ink=waves[round(63*(1-fraction))]
                if ink then field(x,y,r*fraction,ink,l,t,side) end
            end
        end
        D.chartBand(m,hostile and -i-32 or -i)
    end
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
    -- Operation filters affect combat contacts, never the transmitters
    -- that define the ESM fields. Keep selection and locking independent.
    local station=o.model=="esm" or o.model=="radar4" or o.model=="snake"
    local dim=s and not station and not AC6Orders.inScope(s,o)
    local red=o.required and AC6Weapons.targetColor(o,dim)
    local ink=ally and (dim and dimAlly or blue) or red or (dim and dimEnemy or enemy)
    local outline,bar=ally and blue or green,white
    if o.stealthBit then
        if not R.tracked(o,s) then return end
        local age=s.tick-o.lastSeen
        if age>0 then
            local a=max(1,round(255*(1-age/AC6Weapons.trackTicks)))
            ink,outline,bar=Colour(47,240,89,a),Colour(106,255,159,a),Colour(255,255,255,a)
        end
    end
    -- Selection is independent of seeker range, lock time and salvo size.
    if selected and s.tick%60>=30 then
        ink,outline,bar=blinkOff,blinkOff,blinkOff
        if red then red=blinkOff end
    end
    local op=s and s.operation
    local unit=map.small and (o.kind=="base" or o.kind=="ground") and .75*k or k
    if o.brillante then
        unit=k*(overviewMode and .66 or map.small and .70 or .77)
        ink=groundInk
    end
    local radius=map.side*.5-8*k
    if extent>radius then
        local q=radius/extent
        draw(1,x+dx*q-4*unit,y+dy*q-3*unit,8*unit,6*unit,ink)
        return
    end
    x,y=x+dx,y+dy
    if op and op~=0 and not s.sipli and o.role~="wing" and AC6Orders.matches(o,op) then
        draw(ring,x-14*k,y-14*k,28*k,28*k,outline)
    end
    if o.kind and o.kind~="air" then
        if station and not overviewMode and extent+15*k<map.side*.5 then
            draw(bracket,x-14*k,y-14*k,28*k,28*k,ally and stationInk or ink)
        end
        draw(1,x-6*unit,y-6*unit,12*unit,12*unit,ink)
        if ally then return end
    else
        local vx,vz=o.vx or 0,o.vz or 0
        local dir=math.atan2(vx*ca-vz*sa,vz*ca+vx*sa)
        draw(jets[round(dir*18/math.pi)%36],x-10*k,y-10*k,20*k,20*k,ink)
    end
    if (o.required and not overviewMode) or selected or o.secondary then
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

local function chartFrame(x,y,side,width,ink)
    draw(1,x,y,side,width,ink)
    draw(1,x,y+side-width,side,width,ink)
    draw(1,x,y,width,side,ink)
    draw(1,x+side-width,y,width,side,ink)
end
local boundary=Colour(63,237,100,162)
local nearBoundary=Colour(117,255,150,255)
-- Project a world edge as a unit direction and a distance interval in pixels.
-- Clip before dashing so the close rotating scope never draws the whole map.
local function clip(lo,hi,start,rate,h)
    if abs(rate)<1e-7 then
        if abs(start)>h+1e-6 then return 1,0 end
        return lo,hi
    end
    local a,b=(-h-start)/rate,(h-start)/rate
    return max(lo,min(a,b)),min(hi,max(a,b))
end
function R.perimeter(f,cx,cy,ox,oz,ca,sa,scale,side,alert,paint,small,region,state)
    local west,east,south,north=(region or AC6Region).limits(f)
    local half=side/2-2
    local thick=small and 2 or 1
    local solid=alert and D.warningInk or small and nearBoundary or boundary
    local function edge(x,z,dx,dz,length,dashed,guide)
        local u,v=(x-ox)*scale,(z-oz)*scale
        local a,c=u*ca-v*sa,-u*sa-v*ca
        local ax,ay=dx*ca-dz*sa,-dx*sa-dz*ca
        local lo,hi=clip(0,length*scale,a,ax,half)
        lo,hi=clip(lo,hi,c,ay,half)
        if hi<=lo then return end
        local color=guide and green or solid
        local step=dashed and min(26,max(8,scale*2600)) or hi-lo+1
        if dashed and dx==1 then step=min(31,max(8,scale*1560)) end
        local start=dashed and floor(lo/step)*step or lo
        for t=start,hi,step do
            local l,r=max(lo,t),min(hi,t+(dashed and step*.42 or step))
            if r>l then
                local px,py=cx+a,cy+c
                local x1,y1,x2,y2=px+ax*l,py+ay*l,px+ax*r,py+ay*r
                if abs(ax)<1e-7 or abs(ay)<1e-7 then
                    paint(1,min(x1,x2),min(y1,y2),abs(x2-x1)+thick,abs(y2-y1)+thick,color)
                else
                    local kind,left,top,w,h=D.lineBounds(x1,y1,x2,y2,thick)
                    paint(kind,left,top,w,h,color)
                end
            end
        end
    end
    edge(west,south,0,1,north-south)
    edge(east,south,0,1,north-south)
    edge(west,south,1,0,east-west)
    edge(west,north,1,0,east-west)
    if f and f.returnX and f.returnX>west then
        edge(f.returnX,south,0,1,north-south,true,true)
    end
    if region and region.returnZ and not f then
        edge(west,region.returnLine and region.returnLine(state) or region.returnZ,1,0,east-west,true,true)
    end
end

-- A travelling group of three hollow arrows, relative to the aircraft on
-- every map. West is straight ahead on a heading of 270 degrees.
local function withdrawal(s,px,py,cx,cy,ox,oz,ca,sa,scale,side,k,mode)
    local f=s.finale
    if not f or f.phase~="escape" or not f.returnX then return end
    local age=AC6Finale.escapeTicks-f.left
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
    local _,_,south,north=AC6Region.limits(f)
    local x=cx+(f.returnX-ox)*scale
    for n=0,4 do
        local z=south+(north-south)*(.2+.15*n)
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
    local reach=p.mission==2 and AC6Brillante.wide or wideRange
    local forced,distance=borderZoom(p)
    local goal=(forced or zoom)==2 and 1 or 0
    if owner~=p.weapons or sortie~=p.sortie or not dt then
        owner,sortie,blend,velocity=p.weapons,p.sortie,goal,0
        hold=forced and 0 or goal*zoomOutDelay
    elseif forced then
        -- Bypass the normal two-second hold. Preserve smooth zoom where
        -- possible but never let the near edge fall outside the scope.
        hold=0
        ease(goal,dt)
        if forced==3 then
            local limit=(reach/distance-1)/(reach/mediumRange-1)
            if blend>limit then blend,velocity=limit,0 end
        end
    elseif dt>0 then
        -- Only zoom out after two uninterrupted seconds clear of threats.
        -- A brief crossing must not reverse an in-progress zoom in.
        if zoom==2 then hold=zoomOutDelay end
        local nearTime=zoom==2 and dt or min(hold,dt)
        if zoom~=2 then hold=hold-nearTime end
        ease(1,nearTime)
        ease(0,dt-nearTime)
    end
    if blend==0 then return 2*reach,wide end
    if blend==1 then return 2*mediumRange,medium end
    return 2*reach/(1+blend*(reach/mediumRange-1)),frame
end
local function rangeCircle(cx,cy,side,span,metres,alert,opacity)
    local radius=276*metres/span
    local size=side*radius/138
    local alpha=round(min(255,(alert and 154 or 136)*46/radius)*opacity)
    if alpha<=0 then return end
    local ink=alert and Colour(252,87,69,alpha) or Colour(84,229,116,alpha)
    D.sprite(rangeMark,cx-size*.5,cy-size*.5,size,size,-70,ink)
end
-- A tactical chart scrolls continuously under the pilot. Cache the same
-- world geometry as the overview, then clip visible faces to the panel.
local terrain,terrainScene
local colors={land=Colour(4,57,21,249),water=Colour(1,12,12,247),road=Colour(16,90,43,228),
    hill=Colour(8,73,34,244),bridge=Colour(52,157,84,235),
    apron=Colour(33,110,63,236),runway=Colour(102,184,126,235)}
local sea=Colour(1,12,12,222)
local tx,ty={},{}
local function collect(kind,v)
    local l,r,b,t=v[1],v[1],v[2],v[2]
    for i=3,#v,2 do
        l,r=min(l,v[i]),max(r,v[i])
        b,t=min(b,v[i+1]),max(t,v[i+1])
    end
    -- Axis-aligned yards need one clipped sprite. Rail beds are oblique
    -- and still follow the polygon path below.
    if kind=="apron" and #v==8 and v[1]==v[7] and v[3]==v[5] and v[2]==v[4] and v[6]==v[8] then
        terrain[#terrain+1]={ink=colors.apron,l=l,r=r,b=b,t=t}
        return
    end
    -- Shore strips have a long straight interior and one sloping shore.
    -- Split once, so no thin diagonal masks run across the entire plain.
    if kind=="land" and #v==8 and v[1]==v[7] and v[3]==v[5] and v[6]==v[8] then
        local base=max(v[2],v[4])
        terrain[#terrain+1]={ink=colors.land,l=l,r=r,b=base,t=t}
        if v[2]==v[4] then return end
        v={l,v[2],r,v[4],v[2]<v[4] and l or r,base}
        t=base
    end
    terrain[#terrain+1]={points=v,ink=colors[kind],l=l,r=r,b=b,t=t}
end
local function tactical(m)
    local source=m.inland or AC6Bay
    if source~=terrainScene then
        terrain,terrainScene={},source
        source.chart(collect)
    end
    local half,scale=m.side*.5,m.scale
    local l,r=round(m.cx-half),round(m.cx+half)
    local t,b=round(m.cy-half),round(m.cy+half)
    local west,east=m.ox-half/scale,m.ox+half/scale
    local south,north=m.oz-half/scale,m.oz+half/scale
    draw(1,l,t,r-l,b-t,sea)
    for idx,a in ipairs(terrain) do
        if a.r>west and a.l<east and a.b<north and a.t>south then
            local v=a.points
            if not v or #v==4 then
                local x=max(l,round(m.cx+(a.l-m.ox)*scale))
                local y=max(t,round(m.cy-(a.t-m.oz)*scale))
                local right=min(r,round(m.cx+(a.r-m.ox)*scale))
                -- Bridge and runway are horizontal strokes.
                local bottom=min(b,v and y+2 or round(m.cy-(a.b-m.oz)*scale))
                D.sprite(1,x,y,right-x,bottom-y,-70,a.ink)
            else
                for i=1,#v/2 do
                    tx[i]=m.cx+(v[2*i-1]-m.ox)*scale
                    ty[i]=m.cy-(v[2*i]-m.oz)*scale
                end
                D.face(tx,ty,#v/2,-70,a.ink,false,l,t,r,b)
            end
        end
        if m.inland and (idx%8==0 or idx==#terrain) then D.chartBand(m,idx) end
    end
end
local function plot(p,x,y,k,mode,side,paused,alert,span,chart,ddi)
    local s=p.weapons
    if p.atBase then
        -- During the detached approach the battle map is frozen. The blue
        -- runway is in local airfield coordinates and rotates with the pilot.
        local cx,cy=x+side*.5,y-side*.5
        local angle=math.rad(p.heading or 0)
        local ca,sa=math.cos(angle),math.sin(angle)
        local scale,h=side/9600,side*.5-3
        local u,v=-p.x*scale,(AC6Airfield.threshold-p.z)*scale
        local a,b=u*ca-v*sa,-u*sa-v*ca
        local lo,hi=clip(0,(AC6Airfield.finish-AC6Airfield.threshold)*scale,a,-sa,h)
        lo,hi=clip(lo,hi,b,-ca,h)
        draw(wide,x,y-side,side,side)
        if hi>lo then
            local id,l,t,w,d=D.lineBounds(cx+a-sa*lo,cy+b-ca*lo,cx+a-sa*hi,cy+b-ca*hi,max(2,5*k))
            draw(id,l,t,w,d,blue)
        end
        draw(jets[0],cx-9*k,cy-9*k,18*k,18*k,white)
        return
    end
    local region=p.mission==4 and AC6Bartolomeo or p.mission==3 and AC6Sipli or p.mission==2 and AC6Vitoze or AC6Region
    local ox,oz,ca,sa=p.x,p.z,1,0
    local heading=math.rad(p.heading or 0)
    if mode==1 then
        ca,sa=math.cos(heading),math.sin(heading)
    elseif mode==2 then
        span,chart=region.medium or 516*(p.mission==2 and AC6Brillante.scale or AC6Mission.metresPerPixel),nil
    else
        local map=region.overview
        ox,oz=map.x,map.z
        span,chart=map.span,overview
    end
    -- Reserve two pixels for the border stroke at exactly 1,600/4,800 m.
    local extent=mode==1 and side-4 or side
    local scale=extent/span
    local cx,cy=x+side*.5,y-side*.5
    -- The north-up valley inset is a crop. Do not pile distant raid
    -- aircraft on its top edge. The operational overview retains all tracks.
    local map={cx=cx,cy=cy,ox=ox,oz=oz,ca=ca,sa=sa,scale=scale,side=side,small=mode==1,
        limit=(mode==1 or mode==2 and region~=AC6Region) and extent*.5+200*scale or math.huge}
    map.inland=region~=AC6Region and region or nil
    map.cacheKey=mode+(ddi and 3 or 0)
    map.first=D.count()
    if map.inland and paused then D.radarPass(true) end
    if mode==3 and map.inland then
        draw(map.inland==AC6Bartolomeo and bartoOverview or map.inland==AC6Sipli and sipliOverview or valleyOverview,x,y-side,side,side)
    elseif mode==2 then
        if ddi or map.inland then D.chartTerrain(map,tactical) else tactical(map) end
    else
        draw(alert and D.red[chart] or chart,x,y-side,side,side)
    end
    if s.stations and mode~=3 then coverage(map,s) end
    if s.enemyStations and mode~=3 then coverage(map,s,true) end
    if chart==frame then
        rangeCircle(cx,cy,extent,span,urgentRange,alert,1)
        -- Fade the moving ring as it meets the fixed perimeter.
        rangeCircle(cx,cy,extent,span,mediumRange,alert,min(1,(1-blend)*10))
    end
    if mode==2 or mode==3 and (alert or map.inland) then
        chartFrame(x,y-side,side,1,alert and D.warningInk or boundary)
    end
    if s.finale then AC6Debrief.plot(s.finale,cx,cy,ox,oz,ca,sa,scale,side,draw) end
    local marker=k*(mode==1 and 1 or mode==2 and 1.12 or .58)
    if mode==3 and map.inland then marker=.92*k end
    if s.sipli and mode~=1 then marker=marker*(mode==2 and .68 or .55) end
    if ddi then marker=max(.17,k*(mode==2 and 1.12 or .94)) end
    for _,o in ipairs(s.friends) do
        if (o.health or 1)>0 and not o.unmarked then
            contact(map,o,o.role=="wing" and marker*1.25 or marker,true,false,mode==3,s)
        end
    end
    for _,o in ipairs(s.targets) do
        if o.health>0 and o~=s.selected and not o.unmarked then
            contact(map,o,marker,false,false,mode==3,s)
        end
    end
    if s.selected and s.selected.health>0 and not s.selected.unmarked then
        contact(map,s.selected,marker,false,true,mode==3,s)
    end
    if p.squad then
        for _,mate in ipairs(p.squad) do
            contact(map,mate,marker*1.25,true,false)
            for _,a in ipairs(mate.weapons.shots) do
                if a.kind~=0 then
                    missile(map,a,a.fx,a.fz,blueMissile,max(ddi and 4 or 12,18*k))
                end
            end
        end
        if not paused then AC6Coop.label(p.client,x+70*k,y-side-19*k,k) end
    end
    local px,py=cx+(p.x-ox)*scale,cy-(p.z-oz)*scale
    withdrawal(s,px,py,cx,cy,ox,oz,ca,sa,scale,side,k,mode)
    local dir=mode==1 and 0 or round(heading*18/math.pi)%36
    local size=ddi and max(5,24*k) or mode==1 and 23*k or 18*k
    draw(jets[dir],px-size*.5,py-size*.5,size,size,white)

    local sizeMissile=max(ddi and 3 or 10,(mode==3 and 13 or 17)*k)
    for _,a in ipairs(s.shots) do
        -- MSSL, XMA4, falling bombs and each rocket use the same track.
        if a.kind~=0 then
            missile(map,a,a.fx,a.fz,white,sizeMissile)
        end
    end
    for _,a in ipairs(s.enemyMissiles) do
        missile(map,a,a.dx,a.dz,enemy,sizeMissile)
    end
    for _,a in ipairs(s.airMissiles) do
        missile(map,a,a.dx or a.fx,a.dz or a.fz,a.ally and blueMissile or enemy,a.ally and sizeMissile*1.18 or sizeMissile)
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
    -- Draw the playable boundary above contacts, salvos and hazard marks.
    R.perimeter(f,cx,cy,ox,oz,ca,sa,scale,side,alert,draw,mode==1,region,s)
    if map.inland and paused then D.radarPass(false) end
end
function R.pause(p,x,y,side)
    plot(p,x,y+side,side/516,3,side,true)
end
function R.ddi(p,x,y,side,mode,alert)
    plot(p,x,y+side,side/516,mode,side,true,alert,nil,nil,true)
end
-- Five translucent cells. The whole lit portion changes colour together.
local function band(r,g,b)
    return {Colour(r,g,b,142),Colour(r,g,b,191),Colour(r,g,b,226)}
end
local charging,ready,reserve,full=band(45,236,92),band(255,239,49),band(25,229,255),band(54,255,113)
local function supportMeter(x,y,k,value)
    draw(charge,x,y,290*k,20*k)
    local color=value>=5 and full or value>=3 and reserve or value>=1 and ready or charging
    for j=0,4 do
        local fraction=min(1,value-j)
        if fraction<=0 then break end
        local left,width=x+(1+j*58)*k,54*k*fraction
        draw(1,left,y+2*k,width,16*k,color[1])
        draw(1,left,y+2*k,width,k,color[3])
        draw(1,left,y+16*k,width,2*k,color[2])
    end
end
-- M04 optical identification window. Work in the target's local view and
-- fit the actual projected bounds, from a small APC to a pair of rail cars.
-- The scene camera, weapon solution and recorded flight are never changed.
local monitor
do
    local field,sky,lens,shade=tex("barto_field"),tex("barto_sky"),tex("barto_monitor"),tex("barto_shade")
    local flash=D.texture("hud_w_blast")
    local tint=Colour(68,252,109,232)
    local fill=Colour(43,222,72,203)
    local emptyBar=Colour(14,46,24,236)
    local faces,c={},{}
    local contact,opened,stamp,locked,mesh
    local n,l,r,t,b
    function c.capture(x,y,z)
        x,y,z=x-c.ox,y-c.oy,z-c.oz
        local u=x*c.rx+z*c.rz
        local v=-(x*c.ux+y*c.uy+z*c.uz)
        return u,v
    end
    function c.face(x,y,u,v,w,h,z,ink)
        n=n+1
        local q=faces[n]
        if not q then q={} faces[n]=q end
        q[1],q[2],q[3],q[4],q[5],q[6],q[7]=x,y,u,v,w,h,ink
        l,r,t,b=min(l,x,u,w),max(r,x,u,w),min(t,y,v,h),max(b,y,v,h)
    end
    local function focus(p,o,tick)
        local dx,dy,dz=o.x-p.x,o.y-p.y,o.z-p.z
        local range=math.sqrt(dx*dx+dz*dz)
        if range<.01 then dx,dz,range=0,1,1 end
        dx,dz=dx/range,dz/range
        local slope=dy/range
        if o.kind=="ground" then slope=min(-.34,slope) end
        local cos=1/math.sqrt(1+slope*slope)
        local sin=slope*cos
        c.rx,c.rz=dz,-dx
        c.ux,c.uy,c.uz=-dx*sin,cos,-dz*sin
        c.ox,c.oy,c.oz=o.x,o.y,o.z
        c.x,c.y,c.z=o.x-dx*100,o.y-slope*100,o.z-dz*100
        n,l,r,t,b=0,1e5,-1e5,1e5,-1e5
        AC6Weapons.identify(c,o,tick)
        stamp,mesh=tick,o
        -- Preserve magnification as range closes and the target rolls.
        local distance=math.sqrt(range*range+dy*dy)
        local w,h=max(.01,r-l),max(.01,b-t)
        local q=min(1,max(.20,2450/max(1,distance)))
        c.zoom=min(260/w,137/h)*q
    end
    function monitor(p,s,x,top,k,alert)
        local a,tick=s.sipli,s.tick
        if stamp and tick<stamp then
            contact,mesh,stamp,locked=nil,nil,nil,nil
        end
        if AC6Camera.external or top<268*k or s.finale or a.regroup then return end
        local o=s.selected
        if o and o.visible and o.health>0 and not o.unmarked and AC6Orders.inScope(s,o)
            and (o.screenDist or o.locked or s.manual) then
            local dist=(o.x-p.x)^2+(o.y-p.y)^2+(o.z-p.z)^2
            if dist<7900^2 or s.manual then
                if o~=contact or o.locked and not locked then opened=tick end
                contact,locked=o,o.locked
            else contact=nil end
        else contact=nil end
        local last=s.targets[a.impactId]
        local age=last and last.impactAt and tick-last.impactAt
        if age and age>=0 and age<72 and AC6Orders.inScope(s,last) then
            o=last
        elseif contact and tick-opened<450 then
            o,age=contact,nil
        else return end
        if not models[o.model] then return end
        -- Sample at 20 Hz, just like the radio relay in the opposite corner.
        if o~=mesh or tick-stamp>=6 then focus(p,o,tick) end
        if n==0 then return end
        local y,w,h=48*k,314*k,218*k
        local air=o.kind=="air"
        draw(air and sky or field,x,y,w,h)
        local scale=c.zoom*k
        local midX,midY=x+w*.5,y+113*k
        local u,v=midX-(l+r)*scale*.5,midY-(t+b)*scale*.5
        if not air then
            local sw=min(282*k,(r-l)*scale*1.24)
            draw(shade,midX-sw*.5,midY+(b-t)*scale*.41-20*k,sw,42*k)
        end
        for i=1,n do
            local q=faces[i]
            D.tri(round(u+q[1]*scale),round(v+q[2]*scale),round(u+q[3]*scale),round(v+q[4]*scale),
                  round(u+q[5]*scale),round(v+q[6]*scale),-70,q[7])
        end
        draw(lens,x,y,w,h)
        if age then
            local a=1-age/72
            local size=(o.health==0 and 188 or 111)*k*(1-.58*a*a)
            draw(flash,midX-size*.5,midY-size*.5,size,size,Colour(255,207,104,floor(252*a)))
        end
        local edge=alert and D.warningInk or green
        local border=max(1,1.5*k)
        draw(1,x,y,w,border,edge)
        draw(1,x,y,border,h,edge)
        draw(1,x+w-border,y,border,h,edge)
        draw(1,x,y+h-border,w,border,edge)
        draw(models[o.model],x+7*k,y+4*k,156*k,28*k,tint)
        draw(1,x+border,y+201*k,w-2*border,15*k,emptyBar)
        if o.health>0 then draw(1,x+border,y+201*k,(w-2*border)*o.health/o.maxHealth,15*k,alert and D.warningInk or fill) end
    end
end
function R.hud(p,alert,zoom,dt)
    local s=p.weapons
    local k=min(D.h/1080,D.w/1720)
    local x,y=140*k,D.h-106*k
    local mode=s.radar
    local side=(mode==1 and 288 or 516)*k
    -- Keep the countdown running behind either large map, never on pause.
    local span,chart=scope(p,zoom or R.threat(p),dt)
    D.radarAnchor()
    if p.mission==2 or p.mission==3 or p.mission==4 then D.radarPass(true) end
    local ids=s.sipli and not (s.sipli.sweepTick or s.sipli.regroup) and s.sipli.zones
    local strip=ids and sipliOps[s.operation] or operations[s.operation] or mission
    draw(alert and D.red[strip] or strip,x,y,288*k,28*k)
    if ids then
        for i,zone in ipairs(ids) do
            if zone.cleared or zone.failed then
                local left=round(x+(120+i*24)*k)
                draw(zone.failed and sipliLost[i] or sipliDone[i],left,y,round(x+(144+i*24)*k)-left,28*k)
            end
        end
    end
    local wx=x+(mode==1 and 304 or 532)*k
    local call=s.signal or s.support
    local modeLabel=call and not call.wingOverride and call.mode or s.wing
    draw(wing[modeLabel] or wing.standby,wx,y-113*k,220*k,86*k)
    if s.deniedUntil and s.tick<s.deniedUntil then
        draw(empty,wx,y-146*k,220*k,28*k)
    elseif call then
        draw((s.signal and request or support)[call.mode],wx,y-146*k,220*k,28*k)
        if not s.signal then
            draw(1,wx,y-117*k,220*k*(call.expires-s.tick)/(call.expires-call.started),2*k,green)
        end
    end
    supportMeter(x+304*k,y+8*k,k,s.charge)

    -- Draw all fixed strips before the variable number of map contacts.
    plot(p,x,y,k,mode,side,false,alert,span,chart)
    if s.awaitingRetreat and (not s.finale or s.finale.phase=="hold") then D.radarPass(false) return end
    -- Leave room above the largest chart for all four simultaneous kills.
    local top=min(D.h*.264,y-side-146*k)
    draw(alert and D.red[header] or header,x,top,183*k,28*k)
    for j,item in ipairs(s.feed) do
        local c=item.ally and blue or alert and D.warningInk or green
        local v=top+j*26*k
        number(x+2*k,v,item.points,3,k,c)
        draw(models[item.model],x+94*k,v,156*k,28*k,c)
    end
    if R.optics and s.sipli and s.sipli.barto then monitor(p,s,x,top,k,alert) end
    if p.mission==2 or p.mission==3 or p.mission==4 then D.radarPass(false) end
end
AC6Radar=R
