-- Real-time inspection bay. All four walls, aircraft, lights, ground
-- markings and maintenance equipment share one camera and one depth scale.
local G,D,A=AC6HangarGeometry,AC6Draw,AC6HangarAircraft
local ink,line,face,ellipse=G.ink,G.line,G.face,G.ellipse
local cos,sin,abs,min,max,floor,pi=math.cos,math.sin,math.abs,math.min,math.max,math.floor,math.pi
local H={revision=0}
local dark=ink(13,28,35)
local seam=ink(21,40,46)
local beam=ink(37,57,64)
local plate=ink(55,78,86)
local pipe=ink(71,93,100)
local edge=ink(100,120,125)
local glass=ink(79,103,110)
local brass=ink(120,115,66)
local chalk=ink(129,149,145)
local hot=ink(197,219,225)
local blue=ink(44,75,83)
local black=ink(3,14,22)
local light=ink(183,217,222,114)
local joint=ink(12,25,32,147)
local wash=ink(154,194,210,14)
local floorBands={}
for j=1,32 do
    local l=floor(40*math.exp(-((j-15)/8)^2))
    floorBands[j]=ink(22+l,43+l,48+l)
end
local function concrete(box)
    -- Ambient falloff across the slab. The joints, pools of light and
    -- parking lines themselves are projected in world space.
    for i=1,32 do box(false,0,(i-1)*33.75,1920,34.5,floorBands[i]) end
    for x=-24,48,6 do line(joint,.015,x,0,-27,x,0,27) end
    for z=-24,24,6 do line(joint,.015,-24,0,z,48,0,z) end
    for i=0,1 do
        local x=i*21
        line(ink(164,146,65,142),.036,x,.01,-27,x,.01,27)
        for s=-1,1,2 do
            local a=x+6.2*s
            line(brass,.039,a,.01,-18,a,.01,15)
            line(brass,.023,a+.17*s,.01,-18,a+.17*s,.01,15)
            for z=-12,12,6 do
                line(chalk,.065,a,.01,z,a-.8*s,.01,z)
                line(chalk,.039,a-.42*s,.01,z-.12,a-.42*s,.01,z+.15)
            end
        end
        for z=3,5 do line(chalk,.032,x-.34,.01,z,x+.34,.01,z) end
    end
end
-- Local coordinates on a wall (u along, v up, d towards the centre).
local x0,z0,dx,dz
local function rail(c,size,u,v,w,h,d)
    local x,z=x0+dz*d,z0-dx*d
    line(c,size,x+dx*u,v,z+dz*u,x+dx*w,h,z+dz*w)
end
local function panel(c,u,v,w,h,d)
    local x,z=x0+dz*d,z0-dx*d
    face(c,x+dx*u,h,z+dz*u,x+dx*w,h,z+dz*w,x+dx*w,v,z+dz*w,x+dx*u,v,z+dz*u)
end
local function windows(u,w)
    local a=u+.36
    panel(dark,a,2.22,a+w,7.42,.048)
    panel(ink(140,167,184),a+.087,2.33,a+w-.089,7.29,.05)
    panel(ink(158,187,206),a+.15,2.4,a+w-.14,7.22,.052)
    for j=1,3 do rail(pipe,.036,a,2.34+j*1.24,a+w,2.34+j*1.24,.076) end
    local x,z=x0+dx*(a+w*.5),z0+dz*(a+w*.5)
    ellipse(light,x,4.8,z,2.17,5.2,true)
    -- Daylight leaking onto the floor from the narrow glass panels.
    local p,q=x+dz*1.1,z-dx*1.1
    face(wash,p,.01,q,p+dx*w,.01,q+dz*w,p+dx*(w+.6)+dz*4,.01,q+dz*(w+.6)-dx*4,
        p+.6*dx+dz*4,.01,q+.6*dz-dx*4)
end
local function fittings(a)
    panel(seam,a+.51,.04,a+2.33,3.12,.21)
    panel(blue,a+.62,.06,a+2.22,2.98,.22)
    panel(dark,a+.78,1.51,a+2.06,2.73,.24)
    panel(glass,a+.86,1.61,a+1.98,2.65,.26)
    rail(edge,.06,a+1.8,1.29,a+2.08,1.29,.28)
    panel(dark,a+3.69,1.11,a+4.22,1.95,.20)
    panel(plate,a+3.72,1.15,a+4.17,1.9,.22)
    panel(ink(143,68,52),a+3.81,1.55,a+4.02,1.76,.24)
    rail(pipe,.055,a+3.98,1.83,a+3.98,3.70,.18)
    rail(pipe,.055,a+3.98,3.70,a+5.40,3.70,.18)
    rail(pipe,.055,a+5.40,3.70,a+5.40,5.38,.18)
end
local function visible(u,n)
    local x,z=x0+dx*(u+n*.5),z0+dz*(u+n*.5)
    local v,_,d=G.project(x,5.6,z)
    return d+n*.6>0 and abs(v)<d*1.04+n
end
local function wall(x,z,a,b,count,doors)
    x0,z0,dx,dz=x,z,a,b
    for bay=1,count do
        local u,w=(bay-1)*6,bay*6
        D.bayPart()
        if visible(u,6) then
            local l=(bay%3)*3
            panel(ink(44+l,67+l,76+l),u,0,w,11.8,0)
            panel(ink(37+l,57+l,64+l),u,5.28,w,11.8,.001)
            panel(beam,u,0,w,.23,.04)
            if doors then
                if bay%4==2 then windows(u+.51,1.44) windows(u+4.04,1.44) end
            else
                panel(beam,u+.12,7.43,w-.12,9.29,.04)
                panel(plate,u+.21,7.52,w-.21,9.18,.05)
                for i=1,4 do rail(seam,.055,u+1.2*i,7.43,u+1.2*i,9.29,.06) end
                if bay%3==0 then fittings(u) end
            end
            for j=0,1 do
                local y,h=.18+j*5.10,5.28+j*5.10
                if j==0 or doors then
                    rail(seam,.079,u,y,w,h,.103)
                    rail(seam,.079,u,h,w,y,.10)
                    rail(plate,.027,u,y+.05,w,h+.05,.116)
                    rail(plate,.027,u,h+.05,w,y+.05,.116)
                end
                rail(dark,.133,u,h-.07,w,h-.07,.14)
                rail(pipe,.072,u,h,w,h,.18)
            end
            panel(dark,u-.1,.05,u+.19,11.8,.19)
            panel(plate,u-.11,.05,u+.119,11.8,.25)
            rail(pipe,.056,u-.11,.05,u-.11,11.8,.27)
            rail(seam,.12,u,.06,w,.06,.25)
            if not doors then
                -- Overhead service gallery and pipework.
                rail(dark,.35,u,4.71,w,4.71,.32)
                rail(pipe,.21,u,4.81,w,4.81,.45)
                rail(plate,.16,u,4.33,w,4.33,.39)
                rail(seam,.25,u,5.42,w,5.42,.34)
                rail(edge,.044,u,5.52,w,5.52,.38)
                rail(beam,.14,u+.27,4.14,u+.27,5.62,.57)
                rail(plate,.15,u,6.6,w,6.6,.38)
            end
        end
    end
end
local function roof(launch)
    for x=-24,48,6 do
        line(beam,.28,x,11.32,-27,x,11.32,27)
        line(plate,.066,x,11.19,-27,x,11.19,27)
    end
    for z=-24,24,6 do
        line(dark,.21,-24,11.18,z,48,11.18,z)
    end
    if launch then return end
    for z=-24,24,6 do
        for x=-18,42,12 do
            local u,v=G.pixel(x,10.65,z)
            if u and u>-120 and u<D.w+120 and v>-90 then
                line(beam,.087,x,11.38,z,x,10.67,z)
                line(plate,.4,x-.84,10.77,z,x+.84,10.77,z)
                line(hot,.213,x-.72,10.64,z,x+.72,10.64,z)
                ellipse(light,x,10.64,z,2.35,2.14,true)
            end
        end
    end
end
local function equipment(x,z,stack)
    local v,_,d=G.project(x,1.1,z)
    if d<.1 or abs(v)>d*.97+5 then return end
    ellipse(joint,x,.01,z,4.4,.56,true)
    if stack then
        G.block(seam,beam,plate,x,1.05,z,4.5,2.1,2)
        G.block(beam,plate,pipe,x+.32,3.04,z,4.45,1.84,1.99)
        local dir=G.z>z and 1 or -1
        for j=-5,5 do
            local u=x+j*.36
            line(dark,.038,u,.13,z+dir,u,2.03,z+dir)
            line(seam,.048,u+.32,2.17,z+dir,u+.32,3.86,z+dir)
        end
        line(pipe,.067,x-2.25,2.05,z+dir,x+2.25,2.05,z+dir)
    else
        for j=-1,1,2 do ellipse(black,x+j,.207,z+.49,.217,.217) end
        G.block(dark,beam,pipe,x,.73,z,2.81,.91,1.15)
        G.block(beam,plate,edge,x-.77,1.4,z,1.14,.551,1.1)
        local q=z+(G.z>z and .59 or -.59)
        for j=1,4 do line(seam,.037,x-.1,.45+j*.14,q,x+1.2,.45+j*.14,q) end
        line(brass,.077,x-1.37,.41,q,x+1.37,.41,q)
    end
end
local function room(box)
    concrete(box)
    wall(-24,27,1,0,12,true)
    wall(48,-27,-1,0,12,false)
    wall(-24,-27,0,1,9,false)
    wall(48,27,0,-1,9,true)
    D.bayPart()
    roof()
    D.bayPart()
    equipment(-20,-19,true)
    equipment(43,-5,true)
    equipment(27,23,true)
    equipment(-12,23,false)
    equipment(-17,10,false)
    equipment(38,13,false)
    equipment(9,-22,false)
    D.bayPart()
end
local range={}
local views,taps,accumulated
local function clearPresses()
    taps.bay8,taps.bay4,taps.bay2,taps.bay6=nil,nil,nil,nil
end
function H.reset()
    views,taps,accumulated={},{},0
    H.phase,H.yaw,H.height,H.openFraction=nil,nil,nil,nil
    H.revision=H.revision+1
end
H.reset()
function H.press(name)
    -- A quick key-down/up pair can fall between two Forts render callbacks.
    taps[name]=true
end
local function axis(held,positive,negative,dt)
    local a=held[positive] and dt or taps[positive] and 1/30 or 0
    local b=held[negative] and dt or taps[negative] and 1/30 or 0
    return a-b
end
local function aim(phase,which,dt,held,changed)
    if dt<=0 and not changed then return false end
    local name=which and ("wing"..phase) or phase
    local v=views[name]
    if not v then
        local yaw,y=-.04,6.6
        if phase=="ready" then yaw,y=-.8,3.48
        elseif phase=="weapon" then yaw,y=-pi*.5,9.62 end
        v={yaw=which and (pi-yaw)%(2*pi) or yaw,y=y}
        views[name]=v
    end
    local moving=false
    if dt>0 and held then
        local turn=axis(held,"bay6","bay4",dt)
        local lift=axis(held,"bay8","bay2",dt)
        moving=turn~=0 or lift~=0
        if turn~=0 then v.yaw=(v.yaw+turn*pi*.30)%(2*pi) end
        v.y=min(10.8,max(.85,v.y+lift*5.4))
    end
    if dt>0 then clearPresses() end
    -- Poll keys at the full UI rate, but integrate every input sample into
    -- one pose per display interval. Flush the final fraction on release.
    accumulated=accumulated+dt
    if not changed and moving and accumulated+1e-7<1/60 then return false end
    accumulated=moving and accumulated%(1/60) or 0
    if accumulated>1/60-1e-7 then accumulated=0 end
    local moved=H.yaw~=v.yaw or H.height~=v.y
    H.yaw,H.height=v.yaw,v.y
    return moved
end
local function camera(which,standby,armament)
    local yaw,y=H.yaw,H.height
    local d,lens,px,py=16.7,1690,1010,540
    local target,targetZ=2.02,0
    if standby then
        d,lens,px,py=21.1,1710,H.wing and 1232 or 1020,570
    elseif armament then
        -- Looking down from the nose frames the inspection trolleys.
        -- Lowering the eye or circling the jet brings its pylons into view.
        local f=max(0,-sin(yaw))^2*min(1,max(0,(y-2.5)/6))
        d,lens,px,py=17.5+2.5*f,1690+130*f,951,530-164*f
        target,targetZ=2.02-.36*f,4*f
    end
    local focus=which and 21 or 0
    local model=which and H.wing or H.lead
    -- Give the 17.5m span room when looking along the A-10's nose.
    if model==3 then d=d+1.35+4.7*abs(sin(yaw)) end
    if armament and model==2 then
        local front=max(0,-sin(yaw))^2*min(1,max(0,(y-2.5)/6))
        lens,py=lens-265*front,py+68*front
    end
    if not standby and not armament and (model==2 or model==3) then
        -- Leave the tail and outer stores clear of the equipment list.
        yaw=yaw+(which and 1 or -1)*(model==2 and .24 or .48)
        d=d+(model==2 and 3.1 or 3.6)*abs(cos(yaw))
        px,py=824,505
    end
    -- Keep the camera inside the door rails during the A-10 inspection.
    -- Widen the lens to retain the projected wingspan at the same time.
    local limit=min(23,26-targetZ)
    if d>limit then lens,d=lens*limit/d,limit end
    G.camera(focus-d*cos(yaw),y,targetZ-d*sin(yaw),yaw,math.atan((y-target)/d),lens,px,py)
end
local function visible(x)
    local u,_,d=G.project(x,2,0)
    return d>1 and abs(u)<d*.76+10
end
local function aircraft(phase,which)
    local lead,wing=H.lead and visible(0),H.wing and visible(21)
    local onStand=phase=="weapon" and H.height>=3 and sin(H.yaw)<-.25
    if lead then A.shadow(H.lead,0,0) end
    if wing then A.shadow(H.wing,21,0) end
    D.bayPart()
    if which then
        if lead then A.draw(H.lead,H.leadWeapon,0,0,false,true) end
        D.bayPart()
        if wing then A.draw(H.wing,not onStand and H.wingWeapon,21,0,true,false) end
    else
        if wing then A.draw(H.wing,H.wingWeapon,21,0,true,true) end
        D.bayPart()
        if lead then A.draw(H.lead,not onStand and H.leadWeapon,0,0,false,false) end
    end
    D.bayPart()
    if onStand then A.display(which and H.wingWeapon or H.leadWeapon,which and 21 or 0,which and H.wing or H.lead) end
    G.localSpace(0,0,0)
end
local function weapon(id,slot)
    if not id then return end
    local rails=AC6HangarCatalog[id].weapons
    return (rails[slot or 1] or rails[1]).code
end
-- A low tracking shot, looking past the nozzle at the forward doors. The
-- wingman stays on the starboard parking line. Distances are in metres.
local function tracking(t)
    local d=21.9-4.35*t
    local yaw=.957
    local offset=-1.05*t
    H.yaw,H.height=yaw,.57
    G.camera(-d*cos(yaw)+offset*sin(yaw),H.height,-d*sin(yaw)-offset*cos(yaw),
        yaw,-.18,1490,687,543)
end
local function lamps()
    local radiance=ink(156,213,255,171)
    local core=ink(227,248,255)
    local flare=ink(205,239,255,211)
    -- Cross braces under the roof.
    for x=-18,48,6 do
        line(plate,.067,x,11.12,-27,x,11.12,27)
        line(beam,.125,x+.75,11.73,-27,x+.75,11.73,27)
    end
    for z=-18,24,6 do
        line(plate,.076,-24,11.1,z,48,11.1,z)
        line(beam,.065,-24,11.44,z+.78,48,11.44,z+.78)
        line(plate,.072,-24,10.8,z,48,10.8,z)
    end
    for z=24,-18,-6 do
        for x=-15,45,6 do
            local u,v=G.pixel(x,10.61,z)
            if u and u>-160 and v>-150 and u<D.w+160 and v<D.h then
                line(beam,.068,x,11.36,z,x,10.68,z)
                line(plate,.32,x-.43,10.77,z,x+.43,10.77,z)
                line(core,.22,x-.31,10.61,z,x+.31,10.61,z)
                ellipse(radiance,x,10.61,z,2.24,2.29,true)
                ellipse(flare,x,10.61,z,.87,1.15,true)
                ellipse(flare,x,10.61,z,.38,.64,true)
                ellipse(ink(167,224,249,110),x,10.61,z,.25,2.26,true)
                ellipse(ink(161,210,246,120),x,10.61,z,2.37,.21,true)
            end
        end
    end
end
local gateX=10.2
local function exitDoors(t)
    local shift=t*2.2
    x0,z0,dx,dz=gateX,27,1,0
    panel(ink(194,221,227),-2.42,0,2.42,10.6,0)
    for i=0,6 do
        local c=141+7*i
        panel(ink(c,c+19,c+19),-2.42,i*.46,2.42,i*.46+.49,.003)
    end
    for s=-1,1,2 do
        local lip=s*shift
        local a=lip+(s<0 and -12.04 or 0)
        panel(seam,a,0,a+12.04,10.45,.01)
        for j=0,1 do
            local u=a+j*6
            D.bayPart()
            for k=0,1 do
                local v=k*5.1+.14
                panel(k==0 and ink(51,74,83) or ink(45,64,71),u,v,u+6,v+5.1,.02)
                rail(seam,.10,u,v,u+6,v+5.1,.03)
                rail(seam,.10,u,v+5.1,u+6,v,.03)
                rail(plate,.039,u,v+.07,u+6,v+5.17,.04)
                rail(plate,.039,u,v+5.17,u+6,v+.07,.04)
                rail(dark,.17,u,v,u+6,v,.05)
                rail(pipe,.06,u,v+.06,u+6,v+.06,.055)
            end
        end
        for i=0,2 do
            local u=a+i*6
            rail(dark,.24,u,0,u,10.4,.08)
            rail(plate,.15,u,0,u,10.4,.10)
            rail(pipe,.047,u-.08,0,u-.08,10.4,.12)
        end
        local w=lip+s*2.01
        panel(dark,w-.59,2.72,w+.59,7.72,.15)
        panel(ink(177,201,207),w-.47,2.85,w+.47,7.6,.16)
        ellipse(light,gateX+w,5.22,26.73,1.71,4.1,true)
        rail(black,.18,lip,0,lip,10.41,.20)
    end
    panel(seam,-14.6,10.34,14.6,11.8,.44)
    rail(dark,.28,-14.6,10.39,14.6,10.39,.48)
    rail(pipe,.08,-14.6,10.51,14.6,10.51,.51)
    rail(dark,.13,-14.6,.015,14.6,.015,.55)
    local n=floor(t*100+.5)
    ellipse(ink(175,213,237,n),gateX,.02,21,.1+5*t,.6,true)
    ellipse(ink(180,216,238,floor(n*.57)),gateX-1.4,.02,11,.08+7*t,.41,true)
    ellipse(ink(196,237,244,floor(n*.7)),gateX,4.4,26.2,.1+5*t,8,true)
end
local function launch(box,t,motion)
    tracking(motion)
    concrete(box)
    box(false,0,815,1920,265,ink(5,20,24,142))
    wall(gateX-36,27,1,0,4,true)
    wall(gateX+12,27,1,0,5,true)
    exitDoors(t)
    wall(48,27,0,-1,9,true)
    D.bayPart()
    roof(true)
    lamps()
    D.bayPart()
    equipment(43,-5,true)
    equipment(38,13,false)
    D.bayPart()
    aircraft("departure",false)
    ellipse(ink(109,175,253,88),23,9.5,-9,5.72,5.32,true)
    ellipse(ink(148,185,233,44),3,5.96,-3,6.64,3.52,true)
end
local function previewLaunch(box)
    local yaw,height=H.yaw,H.height
    launch(box,0,0)
    H.yaw,H.height=yaw,height
    camera(false,true,false)
end
function H.draw(box,dt,phase,lead,slot,wing,wingSlot,which,held,elapsed)
    local a,b=weapon(lead,slot),weapon(wing,wingSlot)
    local changed=H.phase~=phase or H.which~=which or H.lead~=lead or H.wing~=wing
        or a~=H.leadWeapon or b~=H.wingWeapon
    H.phase,H.which,H.lead,H.wing,H.leadWeapon,H.wingWeapon=phase,which,lead,wing,a,b
    if phase=="departure" then
        local motion=elapsed>=AC6Departure.shot and 1 or floor(elapsed*60+1e-6)/(60*AC6Departure.shot)
        local opening=(max(0,motion-.25)/.75)^1.28
        if changed then clearPresses() end
        if changed or H.motion~=motion then H.revision=H.revision+1 end
        H.motion,H.openFraction=motion,opening
        if D.reuseScene(range,H.revision) then return end
        D.beginBay(changed and range)
        launch(box,opening,motion)
        D.endBay(range)
        return D.saveScene(range,H.revision)
    end
    H.openFraction=nil
    if aim(phase,which,dt or 0,held,changed) or changed then H.revision=H.revision+1 end
    if D.reuseScene(range,H.revision) then
        if phase=="ready" and dt and dt>0 then D.prepareLaunch(previewLaunch,box) end
        return
    end
    camera(which,phase=="ready",phase=="weapon")
    D.beginBay()
    room(box)
    aircraft(phase,which)
    D.endBay(range)
    D.saveScene(range,H.revision)
end
AC6HangarScene=H
