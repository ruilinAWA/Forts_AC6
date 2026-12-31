-- Live airfield, landing director and loadout overlays. All geometry uses
-- the same camera and clipping/batching paths as the two inland maps.
local B,A,F,D,C=AC6Resupply,AC6Airfield,AC6Flight,AC6Draw,AC6Camera
local clouds,S=AC6Clouds,AC6Settings
local min,max,abs,floor=math.min,math.max,math.abs,math.floor
local white=Colour(255,255,255,255)
local function rgb(r,g,b) return Colour(r,g,b,255) end
local glow=D.texture("menu/hangar_ui/falloff")
local ground,highway,center=rgb(66,64,72),rgb(48,47,58),rgb(121,109,103)
local field={rgb(67,65,73),rgb(75,70,75),rgb(81,74,80),rgb(58,59,68),rgb(64,63,72)}
local dusk=Colour(54,42,70,68)
local shadow=Colour(19,16,31,116)
local greenLamp,warmLamp=rgb(153,255,116),rgb(255,220,172)
local approachLamp=rgb(255,108,73)
local halo=Colour(167,246,162,103)
local apronLamp=Colour(248,222,182,116)
local chevron=rgb(178,145,86)
local hills={}
for j=1,2 do
    local ring={}
    local r=18000-j*4400
    local face=j==1 and rgb(106,99,115) or rgb(77,75,89)
    local rim=j==1 and rgb(114,104,117) or rgb(83,79,92)
    for i=0,74 do
        local theta=i*math.pi/37
        local h=(2.45-j)*(605+294*math.cos(theta*5+j)+110*math.cos(theta*13+j*2)
            +65*math.sin(theta*23+j)+25*math.sin(theta*35))
        local x,z=math.sin(theta),math.cos(theta)
        ring[i]={x=r*x,z=r*z,y=h,l=x*(r-2.4*h),n=z*(r-2.4*h),c=i%4==1 and rim or face}
    end
    hills[j]=ring
end
local function landscape(cam,q,line)
    local far=76000
    q(ground,-far,0,-far,far,0,-far,far,0,far,-far,0,far)
    for _,ring in ipairs(hills) do
        for i=1,#ring do
            local a,c=ring[i-1],ring[i]
            if (a.x-cam.x)*cam.fx+(a.z-cam.z)*cam.fz> -3500 then
                q(c.c,a.l,0,a.n,c.l,0,c.n,c.x,c.y,c.z,a.x,a.y,a.z)
            end
        end
    end
    for r=-4,4 do
        local z=1040*r
        for c=-3,3 do
            local x=c*1260
            if (x-cam.x)*cam.fx+(z-cam.z)*cam.fz> -1400 then
                local col=field[(r*r+3*c+r*c)%#field+1]
                q(col,x-630,0,z-520,x+630,0,z-520,x+630,0,z+520,x-630,0,z+520)
            end
        end
    end
    for side=-1,1,2 do
        local x=790*side
        line(x,0,-5140,x,0,5890,19,highway)
        line(x,0,-5140,x,0,5890,1.6,center)
        for z=-3930,4220,1280 do
            line(x,0,z,x*4,0,z-1080*side,11,highway)
        end
    end
    line(-2300,0,-640,2950,0,-640,15,highway)
    line(-144,0,1080,-1990,0,3150,54,highway)
    line(-144,0,1080,-1990,0,3150,1,center)
end
local function lighting(cam,line,stamp)
    local function lamp(x,z,color,h)
        h=h or .32
        local dx,dy,dz=x-cam.x,h-cam.y,z-cam.z
        local d=dx*cam.fx+dz*cam.fz+dy*cam.fy
        if d<3 or abs(dx*cam.rx+dz*cam.rz+dy*cam.ry)>d*1.35+3 then return end
        local span=min(d*.077,max(1.8,d*.014))
        if color==greenLamp then
            stamp(glow,x,h,z,span*3.4,span*3.4,halo)
            span=span*1.45
        end
        stamp(glow,x,h,z,span,span,color)
        if d<850 or color==greenLamp then stamp(1,x,h,z,span*.12,span*.12,white) end
    end
    local step=cam.y>200 and 160 or 100
    for z=A.threshold,A.finish,step do
        if abs(z-cam.z)<1800 or cam.y>85 then
            lamp(-30,z,warmLamp)
            lamp(30,z,warmLamp)
        end
    end
    for i=-3,3 do
        lamp(i*8,A.threshold,greenLamp)
        lamp(i*8,A.finish,approachLamp)
        if i~=0 and cam.z<110 and cam.z> -620 then lamp(i*7,82,greenLamp) end
    end
    for j=0,6 do
        local z=325*j
        lamp(183,z,warmLamp,23)
        stamp(glow,183,17,z,88,60,apronLamp)
    end
    if cam.z<A.finish-120 and abs(cam.x)<700 then
        for z=190,A.finish-60,160 do
            if z>cam.z and z-cam.z<1350 then lamp(0,z,warmLamp) end
        end
    end
    if cam.z<A.threshold and abs(cam.x)<3000 then
        local s=A.threshold
        line(0,0,s-165,0,0,s,60,highway)
        if cam.z>s-1250 then
            for z=s-150,s-10,32 do
                line(-23,.01,z,0,.01,z+9,1.8,chevron)
                line(23,.01,z,0,.01,z+9,1.8,chevron)
                lamp(-26,z,approachLamp)
                lamp(26,z,approachLamp)
            end
        end
        for j=1,12 do
            local z=A.threshold-42*j
            lamp(0,z,warmLamp)
            if j%3==0 then lamp(15,z,warmLamp) lamp(-15,z,warmLamp) end
        end
    end
end
function B.arm(p,x,y,z)
    local t=A.hit(p.x,p.y,p.z,x,y,z,.45,1,true)
    if y<0 then t=min(t,max(0,(p.y-.45)/-y)) end
    return t<1 and max(0,t-.02) or 1
end
local function scenery(cam,a)
    local shade=a and a.y<34 and a.z or nil
    local barto=a and a.mission==4
    if D.landCached(cam,false,shade,barto and AC6Bartolomeo.noon or B) then return end
    local q,line,stamp=D.landView(cam)
    D.horizon(cam,barto and AC6Bartolomeo.noon or AC6Sipli.dawn)
    clouds.prepare(cam,true,barto and "barto" or "sipli")
    clouds.untilRange(3500)
    D.landBand("sky")
    D.beginGround()
    landscape(cam,q,line)
    D.landBand("baseField")
    A.draw(cam,false,q,line,stamp,true)
    lighting(cam,line,stamp)
    if shade then
        local function band(s,w,n,v)
            local x,z=a.x,shade
            local rx,rz,fx,fz=a.rx,a.rz,a.fx,a.fz
            q(shadow,x+s*fx-w*rx,0,z+s*fz-w*rz,x+s*fx+w*rx,0,z+s*fz+w*rz,
                x+n*fx+v*rx,0,z+n*fz+v*rz,x+n*fx-v*rx,0,z+n*fz-v*rz)
        end
        band(-4,5,2,1) band(2,1,7,.45) band(-7,2.8,-4,1)
    end
    D.endGround()
    clouds.untilRange(0)
    clouds.haze()
    D.sprite(1,0,0,D.w,D.h,-60,dusk)
    D.landDone()
end

-- Use the hangar's existing store silhouettes, numbers and weapon attributes.
local assets={}
local function imageID(name)
    if not assets[name] then assets[name]=D.texture("menu/"..name) end
    return assets[name]
end
B.fieldArt={glow,imageID("resupply/request"),imageID("resupply/skip")}
for _,id in ipairs(A.approachArt) do B.fieldArt[#B.fieldArt+1]=id end
local scale,ox,oy
local function layout()
    scale=min(D.w/1920,D.h/1080)
    ox,oy=(D.w-1920*scale)*.5,(D.h-1080*scale)*.5
end
local function box(name,x,y,w,h,col)
    D.sprite(name and imageID(name) or 1,ox+x*scale,oy+y*scale,w*scale,h*scale,-70,col or white)
end
local function image(key,x,y,w,h,col)
    box("hangar_ui/"..key,x,y,w,h,col)
end
local function label(key,x,y,w,h,col)
    box("resupply/"..S.locale.."/"..key,x,y,w,h,col)
end
local dark=Colour(5,5,19,234)
local rim=Colour(150,157,174,139)
local paper,off,muted=rgb(224,229,217),rgb(94,99,120),rgb(174,179,192)
local night=rgb(13,26,28)
local green=Colour(109,255,138,198)
local guideInk=Colour(120,253,153,192)
local sizes={request=304,landed=370,failed=300,overrun=300,takeoff=370,skip=420,["return"]=302}
local function frame(x,y,w,h,col)
    box(nil,x,y,w,2,col)
    box(nil,x,y+h-2,w,2,col)
    box(nil,x,y+2,2,h-4,col)
    box(nil,x+w-2,y+2,2,h-4,col)
end
local function panel(x,y,w,h)
    box(nil,x,y,w,h,dark)
    frame(x,y,w,h,rim)
end
local function banner(id,y,color)
    local w=sizes[id]
    local x=960-w/2
    if color then box(nil,x,y-21,w,42,color)
    elseif id=="return" then frame(x,y-21,w,42,green) end
    box("resupply/"..id,x,y-21,w,42,color and night or green)
end
function B.cue(p)
    if not p.returnAt or p.weapons.finale or p.fz>=0 or p.z-AC6Resupply.returnLine(p)>3000 then return end
    layout()
    banner("return",755)
end
local serviceTint=Colour(83,83,83,135)
local function choices(b)
    D.sprite(1,0,0,D.w,D.h,-70,serviceTint)
    panel(540,114,834,686)
    panel(155,834,1610,200)
    local keys={"fly","pilot","wing"}
    if not b.options then
        label("menu",567,122,740,56,muted)
        for i=1,b.hasWing and 3 or 2 do
            local y=183+(i-1)*60
            local on=i==b.row
            image(on and "checkOn" or "check",582,y,36,36,on and paper or off)
            label(keys[i],632,y-9,740,56,on and paper or off)
        end
    else
        label("stores",567,122,740,56,muted)
        local w=b.options[b.pick]
        local code=w.code
        image("short"..code,576,173,633,56,paper)
        local x=578+#code*25
        box("resupply/slash",x,177,23,46,paper)
        for j=1,#tostring(w.ammo) do
            image("n"..tostring(w.ammo):sub(j,j),x+24*j,178,24,43,paper)
        end
        label(code,574,232,750,53,paper)
        image(S.locale.."/selectLabel",570,317,280,40,muted)
        for i,option in ipairs(b.options) do
            local x=582+(i-1)*111
            local on=b.pick==i
            if on then image("choice",x-18,371,118,94,paper) end
            image("icon"..option.code,x,376,82,82,on and night or paper)
        end
        image(S.locale.."/statusLabel",570,485,420,40,muted)
        image(S.locale.."/attrs"..code,576,536,278,194,paper)
    end
    label(keys[b.row].."Hint",175,839,1540,56,paper)
    label("controls",175,962,1540,56,muted)
    if b.mx and b.my then box("cursor",(b.mx-ox)/scale,(b.my-oy)/scale,26,31) end
end
function B.hover(b,click)
    local m=GetMousePos and GetMousePos()
    if not m or not m.x or not m.y then return end
    if b.mx==m.x and b.my==m.y and not click then return end
    local first=not b.mx
    b.mx,b.my,b.repaint=m.x,m.y,true
    if first and not click then return end
    layout()
    local x,y=(m.x-ox)/scale,(m.y-oy)/scale
    local changed=false
    if b.options then
        local pick=floor((x-569)/111)+1
        if b.options[pick] and y>=366 and y<470 and b.pick~=pick then
            b.pick,changed=pick,true
        end
    elseif x>=565 and x<1320 and y>=172 then
        local row=floor((y-172)/60)+1
        if row<=(b.hasWing and 3 or 2) and row~=b.row then b.row,changed=row,true end
    end
    if changed and not click then AC6Music.menu("select") end
end

local function director(a,cam)
    if cam.head or C.external then return end
    -- The localizer and glide bars move independently around the aircraft
    -- reference. A pilot below the slope sees the horizontal bar above it.
    local dx,dy=B.director(a)
    local x,y=960+dx,547+dy
    box(nil,x-1,354,2,386,guideInk)
    box(nil,x-25,354,50,2,guideInk)
    box(nil,x-25,738,50,2,guideInk)
    box(nil,776,y-1,368,2,guideInk)
    box(nil,776,y-24,2,48,guideInk)
    box(nil,1142,y-24,2,48,guideInk)
end

local function camera(a,id,t,view,keys,delta)
    if id=="request" then
        return C.view(a,1,B.requestCamera(max(0,t-.1)))
    elseif id=="departure" then
        return C.view(a,1,-.70+.205*t,.034,13.5)
    elseif id=="climb" then
        -- Rear quarter, then beside the wheel wells as the gear folds,
        -- finally pulling back ahead of the nose.
        local close=math.sin(math.pi*min(t/7,1))
        return C.view(a,1,-.84-.204*t,-.17-.49*close*close,15.6-6.1*close+2.8*t/7)
    elseif id=="failed" then
        return C.view(a,1,.46+.15*t,.33,28+6*t)
    end
    if id=="approach" or id=="takeoff" then C.look(keys,delta,view) end
    return C.view(a,view)
end
local cleared,success,failure=rgb(125,239,139),rgb(117,193,255),rgb(255,116,98)
function B.render(p,b,delta,k,overlay)
    local a,id,t=b.pilot,b.phase,b.frames/120
    local cinematic=id=="request" or id=="departure" or id=="climb" or id=="failed"
    local view=cinematic and 1 or b.mode
    D.resize()
    -- Reuse the same controls the approach preloaded before crossing the line.
    D.begin(false,p.mission==4)
    layout()
    local cam
    if b.impact then
        cam=AC6Crash.runwayImpact(b.impact,t,scenery)
    else
        local scene=C.scene
        C.scene=B
        cam=camera(a,id,t,view,k,overlay and 0 or delta)
        C.scene=scene
        scenery(cam,a)
        if view==1 then D.jet(a,cam,id=="request" and b.shotStart or nil) else D.airspace() end
    end
    if not cinematic then
        C.hud(a,cam,view,view==2 and D.cockpit)
        AC6Weapons.hud(a,cam)
        AC6Radar.hud(a,cam.alert,cam.scopeLevel,overlay and 0 or delta)
    end
    if overlay then
        AC6Menu.overlay(p,delta)
    elseif id=="service" then
        choices(b)
    else
        banner("skip",view==1 and not cinematic and 1030 or 950)
        local call
        if id=="request" then
            if b.hold<=0 then banner(id,463,cleared) call=id end
        elseif id=="approach" or id=="landed" then
            director(a,cam)
            if id=="landed" then
                banner(id,463,success)
                call=id
            elseif not a.runway and b.hintAt and b.frames-b.hintAt<340 then call=b.hint end
        elseif id=="takeoff" and t<3.6 then banner(id,463,cleared)
        elseif id=="failed" then
            banner(b.takeoffFailure and "overrun" or id,463,failure)
            call=b.takeoffFailure and "overrun" or id
        elseif id=="departure" or id=="climb" and t<4.5 then call=id end
        AC6Radio.tower(b,cam,call)
    end
    D.finish()
end
