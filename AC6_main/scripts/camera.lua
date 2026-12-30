-- Body coordinates and display camera are separate. The camera can never
-- change p, including when the chase boom would otherwise enter a cliff.
local D,T,F=AC6Draw,AC6Islands,AC6Flight
local C={}
local c={}
local sin,cos,sqrt,abs,min,max,floor=math.sin,math.cos,math.sqrt,math.abs,math.min,math.max,math.floor
local function round(x) return floor(x+.5) end
local function dot(x,y,z,a,b,f) return x*a+y*b+z*f end
-- Camera angles live outside the flight state. The cockpit stays fixed.
local yaw,elev,goalYaw,goalElev,mix,lastX,lastY=0,0,0,0,0,nil,nil
local edgeX,edgeY=0,0

-- At high redraw rates the same 120 Hz tick may be presented twice.
-- Blend the last two completed poses; never write an intermediate pose
-- back into the pilot, weapon simulation, checkpoints or replay.
local previous,display={},{}
local axes={"x","y","z","fx","fy","fz","rx","ry","rz","ux","uy","uz"}
function C.beforeStep(p)
    previous.owner=p
    for _,k in ipairs(axes) do previous[k]=p[k] end
end
function C.presentation(p,t)
    if previous.owner~=p or t>=1 then return p end
    for k in pairs(display) do display[k]=nil end
    for k,v in pairs(p) do display[k]=v end
    for _,k in ipairs(axes) do display[k]=previous[k]+(p[k]-previous[k])*t end
    -- Maintain an orthonormal basis for the HUD and terrain projection.
    local x,y,z=display.fx,display.fy,display.fz
    local length=sqrt(x*x+y*y+z*z)
    if length<.99 then return p end
    x,y,z=x/length,y/length,z/length
    local r,s,u=display.rx,display.ry,display.rz
    local a,b,c=y*u-z*s,z*r-x*u,x*s-y*r
    length=sqrt(a*a+b*b+c*c)
    if length<.99 then return p end
    a,b,c=a/length,b/length,c/length
    display.fx,display.fy,display.fz=x,y,z
    display.ux,display.uy,display.uz=a,b,c
    display.rx,display.ry,display.rz=b*z-c*y,c*x-a*z,a*y-b*x
    return display
end
function C.centerLook()
    yaw,elev,goalYaw,goalElev,mix,lastX,lastY=0,0,0,0,0,nil,nil
    C.external=false
    edgeX,edgeY=0,0
end
function C.reset()
    previous.owner=nil
    for k in pairs(display) do display[k]=nil end
    C.centerLook()
end
function C.look(keys,dt,mode)
    if mode==2 then
        if mix>0 or C.external then C.centerLook() end
        return
    end
    if keys.c then
        local mouse=GetMousePos and GetMousePos()
        if mouse and mouse.x and mouse.y then
            if lastX then
                local dx,dy=mouse.x-lastX,mouse.y-lastY
                -- The native cursor stops at the desktop boundary. Continue
                -- orbiting only when the pilot actually moved into that edge.
                if dx~=0 then
                    edgeX=dx<0 and mouse.x<=2 and -1 or dx>0 and mouse.x>=D.w-3 and 1 or 0
                end
                if dy~=0 then
                    edgeY=dy<0 and mouse.y<=2 and -1 or dy>0 and mouse.y>=D.h-3 and 1 or 0
                end
                local sign=AC6Settings.camera==2 and -1 or 1
                goalYaw=goalYaw+sign*(dx*6.6/D.w+edgeX*dt*1.65)
                goalElev=goalElev-sign*(dy*3.55/D.h+edgeY*dt*1.25)
            end
            lastX,lastY=mouse.x,mouse.y
        end
        goalYaw=goalYaw+((keys.l and 1 or 0)-(keys.j and 1 or 0))*dt*2.2
        goalElev=goalElev+((keys.i and 1 or 0)-(keys.k and 1 or 0))*dt*1.55
        goalElev=max(-math.pi*.5,min(math.pi*.5,goalElev))
        mix=min(1,mix+dt*5)
    else
        if mix==0 then return end
        lastX,lastY,edgeX,edgeY=nil,nil,0,0
        yaw=(yaw+math.pi)%(2*math.pi)-math.pi
        goalYaw,goalElev=0,0
        mix=max(0,mix-dt*3.6)
        if mix==0 then C.centerLook() return end
    end
    local t=1-math.exp(-dt*(keys.c and 24 or 18))
    yaw=yaw+(goalYaw-yaw)*t
    elev=elev+(goalElev-elev)*t
    C.external=not mode or mode==1
end
function C.view(p,mode,orbitYaw,orbitPitch,distance)
    c.filmRange=nil
    c.hudX,c.hudY,c.headBottom,c.headHalf=nil,nil,nil,nil
    c.chase,c.cockpit=mode==1,mode==2
    c.head=mode==3 and mix>0
    C.external=c.chase and mix>0
    c.free=c.head or C.external
    if mode~=1 then
        c.mix=0
        -- Rotate the head at the pilot's eye, around the aircraft's own
        -- up and right axes. The eye never orbits outside the aircraft.
        if c.head then
            local sa,ca,sb,cb=sin(yaw),cos(yaw),sin(elev),cos(elev)
            c.sa,c.ca,c.sb,c.cb=sa,ca,sb,cb
            local x,y,z=p.fx*ca+p.rx*sa,p.fy*ca+p.ry*sa,p.fz*ca+p.rz*sa
            c.rx,c.ry,c.rz=p.rx*ca-p.fx*sa,p.ry*ca-p.fy*sa,p.rz*ca-p.fz*sa
            c.fx,c.fy,c.fz=x*cb+p.ux*sb,y*cb+p.uy*sb,z*cb+p.uz*sb
            c.ux,c.uy,c.uz=p.ux*cb-x*sb,p.uy*cb-y*sb,p.uz*cb-z*sb
        else
            c.rx,c.ry,c.rz=p.rx,p.ry,p.rz
            c.ux,c.uy,c.uz=p.ux,p.uy,p.uz
            c.fx,c.fy,c.fz=p.fx,p.fy,p.fz
        end
        c.x,c.y,c.z=p.x+2.8*p.fx+.8*p.ux,p.y+2.8*p.fy+.8*p.uy,p.z+2.8*p.fz+.8*p.uz
        c.arm=1
        return c
    end
    -- Pull back with the viewing angle. Holding C without moving must
    -- leave both the chase framing and its boresight exactly in place.
    local f=mix>0 and min(1,3*sqrt(max(0,1-cos(yaw)*cos(elev)))) or 0
    local a=yaw+(p.yaw*.090+p.roll*.012)*.35*(1-f)
    local b=elev+p.pitch*.035*(1-f)
    if orbitYaw then f,a,b,C.external=1,orbitYaw,orbitPitch,true end
    local sa,ca,sb,cb=sin(a),cos(a),sin(b),cos(b)
    c.sa,c.ca,c.sb,c.cb,c.mix=sa,ca,sb,cb,f
    c.rx,c.ry,c.rz=p.rx*ca+p.fx*sa,p.ry*ca+p.fy*sa,p.rz*ca+p.fz*sa
    local x,y,z=p.fx*ca-p.rx*sa,p.fy*ca-p.ry*sa,p.fz*ca-p.rz*sa
    c.ux,c.uy,c.uz=p.ux*cb+x*sb,p.uy*cb+y*sb,p.uz*cb+z*sb
    c.fx,c.fy,c.fz=x*cb-p.ux*sb,y*cb-p.uy*sb,z*cb-p.uz*sb
    local back=distance or 15.5+f*3
    local lift=back*(.765-.195*f*abs(sb)-D.cy/D.h)*D.h/D.focal
    if orbitYaw then lift=back*.04*D.h/D.focal end
    x,y,z=c.ux*lift-c.fx*back,c.uy*lift-c.fy*back,c.uz*lift-c.fz*back
    local t=(C.scene or T).arm(p,x,y,z)
    if orbitYaw then c.filmRange=max(10,back*t) end
    c.arm=t
    c.x,c.y,c.z=p.x+x*t,p.y+y*t,p.z+z*t
    return c
end

local normal,light,shadow=Colour(101,255,165,242),Colour(134,255,183,234),Colour(10,52,53,170)
local redShadow=Colour(71,18,22,170)
local mint,pale,shade,alert,missileThreat
local function mark(kind,x,y,w,h,z,tint)
    if alert then kind=D.red[kind] or kind end
    D.sprite(kind,round(x-w*.5),round(y-h*.5),round(w),round(h),z,tint)
end

-- A ray along the nose, expressed in camera space (not the screen centre).
function C.nose(p,cam)
    local k=D.focal/dot(p.fx,p.fy,p.fz,cam.fx,cam.fy,cam.fz)
    return D.cx+k*dot(p.fx,p.fy,p.fz,cam.rx,cam.ry,cam.rz),
        D.cy-k*dot(p.fx,p.fy,p.fz,cam.ux,cam.uy,cam.uz)
end
local function line(x,y,size,kind)
    mark(kind,x,y+1,size,size,-64,shade)
    mark(kind,x,y,size,size,-65,mint)
end
local original=Colour(255,255,255,255)
local level,highG,caution=D.texture("hud_w_level"),D.texture("hud_w_high_g"),D.texture("hud_w_caution")
local missileAlert=D.texture("hud_alert_warning")
D.warningSkin(level)
D.warningSkin(highG)
local function status(p)
    if p.runway or p.atBase then return end
    local k=min(D.h/1080,D.w/1580)
    local x,y=D.w*.5,D.h*.702
    local stall=not p.easyFlight and (p.speed<F.stallSpeed(p) or F.altitude(p.y,p)>=F.spec.warning)
    if missileThreat then
        mark(missileAlert,x,D.h*.332,270*k,40*k,-69,original)
    elseif (not p.easyFlight and p.speed<F.aircraft(p).caution) or (p.incoming and p.weapons.tick<=p.incoming) then
        mark(caution,x,D.h*.332,156*k,40*k,-69,original)
    end
    if stall then mark(239,x,y,114*k,40*k,-69,original) end
    if stall then y=y+46*k end
    if p.autoPilot then
        mark(level,x,y,210*k,40*k,-69,original)
        y=y+46*k
    end
    if p.highG then mark(highG,x,y,132*k,40*k,-69,original) end
end
-- Orthographic projection of a wire aircraft relative to the eye.
-- The two wingtips share the rear spar. The keel sits below and just
-- ahead of it, so looking along the fuselage gives a T, even edge-on.
local headInk=Colour(71,255,121,122)
local function referenceEdge(ax,ay,bx,by,width)
    local id,l,t,w,h=D.lineBounds(ax,ay,bx,by,width)
    D.sprite(id,l,t,w,h,-66,alert and D.warningInk or headInk)
end
local function headReference(cam)
    local k=min(D.w/1920,D.h/1080)
    local scale,width=90*k,max(1,1.25*k)
    local x,y=D.cx,D.h*.735
    -- Forward and right axes projected into the camera's image plane.
    local fx,fy=-cam.sa*scale,cam.ca*cam.sb*scale
    local rx,ry=cam.ca*scale,cam.sa*cam.sb*scale
    local ax,ay=x+fx,y+fy
    local bx,by=x-fx,y-fy
    local tx,ty=x-.75*fx,y-.75*fy+.5*scale*cam.cb
    cam.headBottom=max(ay,by+abs(ry),ty)
    cam.headHalf=abs(fx)+abs(rx)
    if abs(cam.sb)*scale<.5 then
        -- Avoid stacking several translucent strokes on the same row.
        referenceEdge(min(ax,bx-abs(rx)),y,max(ax,bx+abs(rx)),y,width)
    else
        referenceEdge(ax,ay,bx-rx,by-ry,width)
        referenceEdge(ax,ay,bx+rx,by+ry,width)
        referenceEdge(bx-rx,by-ry,bx+rx,by+ry,width)
    end
    referenceEdge(ax,ay,tx,ty,width)
    referenceEdge(tx,ty,bx,by,width)
end
local function number(value,digits,x,y,advance,height)
    value=floor(value)
    for i=digits,1,-1 do
        local px=x+(i-(digits+1)*.5)*advance
        mark(220+value%10,px,y,advance*1.04,height,-69,original)
        value=floor(value/10)
    end
end

-- A matched pair of 20-division tapes in a single HUD pass. Use one
-- integer pitch and one common centre. Only the data phases differ.
local function tapes(speed,height,px,py,pw,ph)
    local pitch=max(2,round(ph*5.7/530))
    local middle=py+round(ph*274/530)
    local top=middle-10*pitch
    local x=round(pw*143/880)
    local width=round(pw*173/880)-x
    local a,b=speed/5,height/100
    local ai,bi=floor(a),floor(b)
    local sy=top+round((a-ai-.5)*pitch)
    local ay=top+round((b-bi-.5)*pitch)
    local speedId,altId=240+ai%5,245+bi%5
    D.sprite(alert and D.red[speedId] or speedId,px+x,sy,width,pitch*20,-69,original)
    D.sprite(alert and D.red[altId] or altId,px+pw-x-width,ay,width,pitch*20,-69,original)
end
local function throttle(p,x,y,k)
    local power=p.throttle or 0
    if power==0 then return end
    local span=round(222*k*abs(power))
    local a=round(x-257*k)
    local b=round(y)
    local width=max(2,round(4*k))
    if span>0 then
        D.sprite(1,a,power>0 and b-span or b,width,span,-69,mint)
    end
    if p.afterburner and F.aircraft(p).reheat then
        mark(238,x-240*k,y-240*k,54*k,26*k,-69,original)
    end
end

-- The tape moves under a fixed-width heading window. When pointing
-- straight up or down retain the last meaningful horizontal bearing.
local retreatPanel={[218]=D.texture("hud_simple_retreat"),[219]=D.texture("hud_full_retreat")}
for _,id in pairs(retreatPanel) do D.warningSkin(id) end
local gearDown,gearUp=D.texture("f16/gear_down"),D.texture("f16/gear_up")
local function instruments(p,mode,x,y)
    D.hudBand("gauges")
    local k=min(D.h/1000,D.w/1100)
    local offset=365
    local heading=p.heading or 0
    local top=y-216.5*k
    local right=x+350*k
    local left=x-350*k
    local height=F.altitude(p.y,p)
    local pw,ph=round(880*k),round(530*k)
    local px,py=round(x-pw*.5),round(y-ph*274/530)
    local panel=mode==1 and 218 or 219
    local hideScore=p.weapons and p.weapons.awaitingRetreat and (not p.weapons.finale or p.weapons.finale.phase=="hold")
    if hideScore then panel=retreatPanel[panel] end
    D.sprite(alert and D.red[panel] or panel,px,py,pw,ph,-68,original)
    if mode~=1 then
        tapes(p.speed,height,px,py,pw,ph)
        throttle(p,x,y,k)
    end
    status(p)
    if mode~=1 and p.gear then
        -- Align with the left tape (-267, +223) and leave its bottom tick clear.
        mark(p.gearTime and gearUp or gearDown,x-214*k,y+240*k,106*k,21*k,-69,original)
    end
    if not hideScore then number(min(999999,max(0,p.score or 0)),6,left,top,21*k,33*k) end
    local clock=floor((p.remainingTicks or 216000)*5/6)
    number(floor(clock/6000),2,right-44*k,top,18*k,32*k)
    number(floor(clock/100)%60,2,right,top,18*k,32*k)
    number(clock%100,2,right+45*k,top,18*k,32*k)
    number(round(p.speed),4,x-offset*k,y,21*k,34*k)
    number(round(height),5,x+offset*k,y,18.6*k,34*k)
    local baseline=y-223*k
    number(round(heading)%360,3,x,baseline,16*k,28*k)
    local origin=floor(heading/15)
    for i=origin-6,origin+7 do
        local degrees=i*15-heading
        local offset=degrees*1.92
        local dist=abs(offset)
        local px=x+offset*k
        if i%3==0 then
            if dist>52 and dist<188 then
                mark(230+(i/3)%8,px,baseline,44*k,26*k,-69,original)
            end
        elseif dist>35 and dist<190 then
            mark(1,px,baseline,max(2,2.4*k),6*k,-69,mint)
        end
    end
end
-- The short pre-launch tracking timer only triggers CAUTION. Use live
-- missiles for the red HUD, including overlapping shots in a shared room.
function C.hud(p,cam,mode,panel)
    cam.scopeLevel,cam.missileLevel=AC6Radar.threat(p)
    missileThreat=cam.missileLevel~=nil
    alert=missileThreat or AC6Finale.insideWarning(p.weapons and p.weapons.finale,p.x,p.z)
    cam.alert,cam.missileAlert=alert,missileThreat
    if alert then mint,pale,shade=D.warningInk,D.warningInk,redShadow
    else mint,pale,shade=normal,light,shadow end
    if p.fx*p.fx+p.fz*p.fz>.00001 then
        p.heading=(math.atan2(p.fx,p.fz)*180/math.pi)%360
    end
    if panel and not cam.head then panel(p,cam) end
    local x,y=D.cx,D.cy
    if cam.head then headReference(cam) end
    if mode==1 or cam.head then
        -- Keep the normal gauges on the nose as it moves through the
        -- viewport. Warnings, radio, radar and ammunition stay on screen.
        cam.hudX,cam.hudY=nil,nil
        if cam.ca*cam.cb<=.01 then status(p) return end
        x,y=C.nose(p,cam)
        if abs(x-D.cx)>D.cx+D.h*.48 or y<-.26*D.h or y>1.29*D.h then
            status(p)
            return
        end
    end
    cam.hudX,cam.hudY=x,y
    local h=D.h
    local kind=mode==1 and 71 or 72
    local size=h*.061
    if mode~=1 then
        -- Vertical reference and horizon tangent at the aircraft heading.
        local planar=sqrt(p.fx*p.fx+p.fz*p.fz)
        local elevation=math.asin(max(-1,min(1,p.fy)))
        local deg=elevation*180/math.pi
        if planar>.001 then
            local hx,hz=p.fx/planar,p.fz/planar
            local u,v=cam.uy,cam.ry
            local length=sqrt(u*u+v*v)
            if length>.001 then
                u,v=u/length,v/length
                local bar=93+(round(math.atan2(v,u)*60/math.pi)%60)
                local step=round(deg/5)
                for n=max(-18,step-3),min(18,step+3) do
                    local a=n*math.pi/36
                    local co,si=cos(a),sin(a)
                    local vx,vz=hx*co,hz*co
                    local k=D.focal/dot(vx,si,vz,cam.fx,cam.fy,cam.fz)
                    local mx=D.cx+k*dot(vx,si,vz,cam.rx,cam.ry,cam.rz)
                    local my=D.cy-k*dot(vx,si,vz,cam.ux,cam.uy,cam.uz)
                    if abs(n*5-deg)<12.1 then
                        for side=-1,1,2 do
                            local s=side*h
                            if n<0 then
                                for j=1,3 do
                                    local d=(.075+j*.026)*s
                                    line(mx+d*u,my+d*v,h*.020,bar+60)
                                end
                            else
                                line(mx+s*u*.123,my+s*v*.123,h*(n==0 and .11 or .085),bar)
                            end
                            local tx=mx+s*u*.19
                            local ty=my+s*v*.19
                            -- Hide labels that would collide with the fixed
                            -- heading tape or the two instrument rails.
                            if ty>y-h*.195 and ty<y+h*.218 and abs(tx-x)<h*.243 then
                                mark(74+abs(n),tx+1,ty+1,h*.039,h*.024,-64,shade)
                                mark(74+abs(n),tx,ty,h*.039,h*.024,-65,pale)
                            end
                        end
                    end
                end
            end
        end
        if abs(deg)>86 then mark(73,x,y,h*.09,h*.09,-65,pale) end
    end
    -- Flight-path cue moves away from the fixed boresight as lift falls.
    local sink=p.sink or 0
    local shift=min(.28*h,sink*h*1.1)
    if mode~=1 or shift==0 then
        mark(kind,x+1,y+1,size,size*.58,-66,shade)
        mark(kind,x,y,size,size*.58,-67,mint)
    end
    if shift>0 then
        mark(71,x+1,y+shift+1,size,size*.58,-66,shade)
        mark(71,x,y+shift,size,size*.58,-67,mint)
    end
    instruments(p,mode,x,y)
end
AC6Camera=C
