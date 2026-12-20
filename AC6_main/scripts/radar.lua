-- Tactical overlays, independent of the orbit camera and world detail level.
local D=AC6Draw
local R={}
local min,max,floor,abs=math.min,math.max,math.floor,math.abs
local function round(x) return floor(x+.5) end
local function tex(n) return D.texture("hud_r_"..n) end
local scope,overview,mission=tex("scope"),tex("overview"),tex("mission")
local ring,charge,header=tex("ring"),tex("charge"),tex("destroyed")
local wing={standby=tex("standby"),attack=tex("attack"),cover=tex("cover")}
local operations={[0]=mission}
for i=1,#AC6Orders.sectors do operations[i]=tex("op"..i) end
for _,id in pairs(operations) do D.warningSkin(id) end
D.warningSkin(scope)
D.warningSkin(header)
local support={attack=tex("all_attack"),cover=tex("all_cover")}
local request={attack=tex("ask_attack"),cover=tex("ask_cover")}
local empty=tex("no_support")
local models={}
for _,name in ipairs({"b52","mir","uh9","f18","rafale","ac130","ah64","f4e","f16"}) do
    models[name]=tex(name)
end
local jets,sheets,digits,missiles={},{},{},{}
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
local function contact(o,x,y,size,scale,ox,oz,sa,ca,k,ally,selected,overviewMode,op)
    local red=o.required and AC6Weapons.targetColor(o)
    local u,v=o.x-ox,o.z-oz
    local dx,dy=(u*ca-v*sa)*scale,-(v*ca+u*sa)*scale
    local radius=size*.5-8*k
    local extent=max(abs(dx),abs(dy))
    if extent>radius then
        local q=radius/extent
        draw(1,x+dx*q-4*k,y+dy*q-3*k,8*k,6*k,ally and blue or o.required and red or enemy)
        return
    end
    x,y=x+dx,y+dy
    if op and op~=0 and o.role~="wing" and AC6Orders.matches(o,op) then
        draw(ring,x-14*k,y-14*k,28*k,28*k,ally and blue or green)
    end
    if ally and o.kind and o.kind~="air" then
        draw(1,x-6*k,y-6*k,12*k,12*k,blue)
        return
    end
    local vx,vz=o.vx or 0,o.vz or 0
    local dir=math.atan2(vx*ca-vz*sa,vz*ca+vx*sa)
    draw(jets[round(dir*18/math.pi)%36],x-10*k,y-10*k,20*k,20*k,ally and blue or o.required and red or enemy)
    if (o.required and not overviewMode) or selected then
        draw(ring,x-11*k,y-11*k,22*k,22*k,o.required and red or green)
    end
    if selected then draw(1,x-4*k,y+12*k,8*k,2*k,white) end
end

-- Rotate both the position and course into the same frame as contacts.
-- Keep the whole rectangle inside the scope even for out-of-range shots.
local function missile(a,vx,vz,c,cx,cy,side,scale,ox,oz,sa,ca,size)
    local u,v=a.x-ox,a.z-oz
    local dx,dy=(u*ca-v*sa)*scale,-(v*ca+u*sa)*scale
    local q=min(1,(side-size-2)*.5/max(1,abs(dx),abs(dy)))
    local angle=math.atan2(vx*ca-vz*sa,vz*ca+vx*sa)
    draw(missiles[round(angle*18/math.pi)%18],cx+dx*q-size*.5,cy+dy*q-size*.5,size,size,c)
end

local function warningFrame(x,y,side,width)
    draw(1,x,y,side,width,D.warningInk)
    draw(1,x,y+side-width,side,width,D.warningInk)
    draw(1,x,y,width,side,D.warningInk)
    draw(1,x+side-width,y,width,side,D.warningInk)
end
local function plot(p,x,y,k,mode,side,paused,alert)
    local s=p.weapons
    local ox,oz,ca,sa,span,chart=p.x,p.z,1,0,4000,scope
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
    draw(alert and D.red[chart] or chart,x,y-side,side,side)
    if alert and mode~=1 then
        warningFrame(x,y-side,side,(mode==2 and 3 or 2)*k)
        if mode==3 then
            local map=AC6Region.overview
            local unit=side/map.size
            local inset=map.areaMin*unit
            warningFrame(x+inset,y-side+inset,(map.areaMax-map.areaMin+1)*unit,2*unit)
        end
    end
    local marker=k*(mode==1 and 1 or mode==2 and 1.12 or .58)
    for _,o in ipairs(s.friends) do
        if (o.health or 1)>0 then
            contact(o,cx,cy,side,scale,ox,oz,sa,ca,o.role=="wing" and marker*1.25 or marker,true,false,mode==3,s.operation)
        end
    end
    for _,o in ipairs(s.targets) do
        if o.health>0 and o~=s.selected and (not o.unmarked or o.flight) then
            contact(o,cx,cy,side,scale,ox,oz,sa,ca,marker,false,false,mode==3,s.operation)
        end
    end
    if s.selected and s.selected.health>0 then
        contact(s.selected,cx,cy,side,scale,ox,oz,sa,ca,marker,false,true,mode==3,s.operation)
    end
    if p.squad then
        for _,mate in ipairs(p.squad) do
            contact(mate,cx,cy,side,scale,ox,oz,sa,ca,marker*1.25,true,false)
            for _,a in ipairs(mate.weapons.shots) do
                if a.kind~=0 then
                    missile(a,a.fx,a.fz,blue,cx,cy,side,scale,ox,oz,sa,ca,max(10,14*k))
                end
            end
        end
        if not paused then AC6Coop.label(p.client,x+70*k,y-side-19*k,k) end
    end
    local px,py=cx+(p.x-ox)*scale,cy-(p.z-oz)*scale
    local dir=mode==1 and 0 or round(heading*18/math.pi)%36
    local size=mode==1 and 23*k or 18*k
    draw(jets[dir],px-size*.5,py-size*.5,size,size,white)

    local sizeMissile=max(10,(mode==3 and 13 or 17)*k)
    for _,a in ipairs(s.shots) do
        if a.kind~=0 then
            missile(a,a.fx,a.fz,white,cx,cy,side,scale,ox,oz,sa,ca,sizeMissile)
        end
    end
    for _,a in ipairs(s.enemyMissiles) do
        missile(a,a.dx,a.dz,enemy,cx,cy,side,scale,ox,oz,sa,ca,sizeMissile)
    end
    for _,a in ipairs(s.airMissiles) do
        missile(a,a.dx,a.dz,a.ally and blue or enemy,cx,cy,side,scale,ox,oz,sa,ca,sizeMissile)
    end
end
function R.pause(p,x,y,side)
    plot(p,x,y+side,side/516,3,side,true)
end
function R.hud(p,alert)
    local s=p.weapons
    local k=min(D.h/1080,D.w/1720)
    local x,y=140*k,D.h-106*k
    local mode=s.radar
    local side=(mode==1 and 288 or 516)*k
    plot(p,x,y,k,mode,side,false,alert)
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

    if s.awaitingRetreat then return end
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
