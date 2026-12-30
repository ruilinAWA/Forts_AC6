-- Perspective projection and articulation in body space. The chase view
-- uses a longer virtual lens than the terrain to keep the jet in frame.
local M,D=AC6Mesh,AC6Draw
local abs,sin,cos,max,min,floor=math.abs,math.sin,math.cos,math.max,math.min,math.floor
local P,F=M.points,M.faces
-- Offline mesh export/baking runs without the orbit and chase assets.
local vertices,faces=M.orbitPoints or P,M.orbitFaces or F
local function airframe(p)
    return AC6Airframes and p.weapons and AC6Airframes[p.weapons.plane] or AC6Mesh
end
local function selectModel(p)
    local model=airframe(p)
    if M~=model then
        M=model
        vertices,faces=M.orbitPoints or M.points,M.orbitFaces or M.faces
    end
end
local palette={}
local paint={
    {122,136,144},{143,154,159},{76,94,105},{96,114,125},
    {133,139,141},{30,43,55},{45,107,139},{81,91,99},
    {30,25,27},{255,107,38},{48,61,74},{197,206,208},{205,108,43},{108,117,82}}
M.paint=paint
for i,col in ipairs(paint) do
    local ramp={}
    palette[i]=ramp
    for j=0,63 do
        local k=.45+j/73
        local spec=max(0,j-43)*(i==7 and 8 or 3)
        ramp[j]=Colour(min(255,floor(col[1]*k+spec)),min(255,floor(col[2]*k+spec)),
            min(255,floor(col[3]*k+spec+max(0,20-j)*.42)),255)
    end
end
local function hinge(name,a)
    local part=M.parts[name]
    part.s,part.c=sin(a),cos(a)
    part.angle=a
    part.depth=nil
end
local function pose(p)
    local cfg=AC6Flight.aircraft(p)
    local pitch,roll,yaw=max(-1,min(1,p.pitch/cfg.pitchRate)),p.roll/cfg.rollRate,max(-1,min(1,p.yaw/cfg.yawRate))
    local brake=max(0,-p.throttle)
    for s=-1,1,2 do
        hinge("Stabilator"..s,.36*pitch+s*.205*roll)
        hinge("Flaperon"..s,s*.35*roll-.10*brake)
        hinge("Brake"..s.."_1",.98*brake)
        hinge("Brake"..s.."_-1",-.98*brake)
    end
    if M.index==3 then
        hinge("Rudder-1",-.44*yaw)
        hinge("Rudder1",-.44*yaw)
    else hinge("Rudder",-.44*yaw) end
end
local sweep=math.atan(.71/2.07)
local uy,uz=cos(sweep),-sin(sweep)
local function rotate(part,x,y,z)
    if part.axis=="x" then return x,part.c*y-part.s*z,part.s*y+part.c*z end
    if part.axis=="y" then return part.c*x+part.s*z,y,part.c*z-part.s*x end
    -- Rotate around the actual swept hinge connecting both rudder pins.
    local dot=(uy*y+uz*z)*(1-part.c)
    return part.c*x+part.s*(uy*z-uz*y),part.c*y+part.s*uz*x+dot*uy,
        part.c*z-part.s*uy*x+dot*uz
end
local list={}
local function further(a,b)
    if a.depth==b.depth then return a.id<b.id end
    return a.depth>b.depth
end
local navL=Colour(255,62,43,255)
local navR=Colour(60,255,209,255)
local white=Colour(255,248,227,255)
local neutral=Colour(255,255,255,255)
local function lamp(v,c,r)
    local a=max(2,floor(r*v.scale+.5))
    D.sprite(1,v.u-floor(a*.5),v.v-floor(a*.5),a,a,-62,c)
end
-- Draw the projected store axis with a tapered width, avoiding a pair
-- of intersecting planes and their flicker at grazing angles.
local bombDark=Colour(66,75,54,255)
local bombLight=Colour(124,133,92,255)
local bombs={UGB=.185,GPB=.19,SFFS=.20,FAEB=.30}
-- The return camera passes directly below the loaded stations. Give the
-- pods a round face and the bombs a nose and fins in these close-ups only.
-- The combat orbit still uses one two-triangle strip per store.
local function filmedStore(a,b,code)
    local dx,dy=b.sx-a.sx,b.sy-a.sy
    local len=math.sqrt(dx*dx+dy*dy)
    local ux,uy=1,0
    if len>.01 then ux,uy=dx/len,dy/len end
    local nx,ny=-uy,ux
    if ny<0 then nx,ny=-nx,-ny end
    local pod,bomb=code=="RCL",bombs[code]
    local radius=pod and AC6Flight.rocketRadius or bomb or code=="LASM" and .18 or code=="XAGM" and .13 or .083
    local function point(t,side)
        local r=radius*side*(a.scale+(b.scale-a.scale)*t)
        return floor(a.sx+dx*t+nx*r+.5),floor(a.sy+dy*t+ny*r+.5)
    end
    local function section(ink,l,r,top,base,top2,base2)
        local x1,y1=point(l,top)
        local x2,y2=point(r,top2 or top)
        local x3,y3=point(r,base2 or base)
        local x4,y4=point(l,base)
        D.tri(x1,y1,x2,y2,x3,y3,-61,ink)
        D.tri(x1,y1,x3,y3,x4,y4,-61,ink)
    end
    local light=bomb and bombLight or pod and palette[1][26] or palette[12][34]
    local dark=bomb and bombDark or pod and palette[3][18] or palette[1][22]
    local back,fore=pod and .15 or bomb and .27 or .02,pod and .85 or bomb and .77 or .84
    if not pod then
        local fin=bomb and 1.55 or 2.55
        section(dark,bomb and .10 or 0,bomb and .31 or .17,-fin,fin,-.54,.54)
        section(light,fore,bomb and .90 or 1,-1,1,-.10,.10)
        section(dark,fore,bomb and .90 or 1,-.1,1,0,.10)
    end
    section(light,back,fore,-1,-.25)
    section(dark,back,fore,-.25,1)
    section(palette[6][25],back,back+.025,-1,1)
    section(bomb and palette[13][33] or palette[3][33],fore-.065,fore-.045,-1,1)
    if not pod then return end
    local t=a.d<b.d and back or fore
    local x,y=point(t,0)
    local r=radius*(a.scale+(b.scale-a.scale)*t)
    local facing=min(1,abs(a.d-b.d)/2.96)
    if r*facing<1.2 then return end
    local function rim(i,k)
        local u,v=r*facing*cos(i)*k,r*sin(i)*k
        return floor(x+ux*u+nx*v+.5),floor(y+uy*u+ny*v+.5)
    end
    local x0,y0=rim(0,1)
    for j=1,10 do
        local x1,y1=rim(j*math.pi/5,1)
        D.tri(x,y,x0,y0,x1,y1,-61,palette[8][22])
        x0,y0=x1,y1
    end
    if facing>.23 then
        local d=max(1,floor(r*.29))
        for j=0,6 do
            local u,v=rim(j*math.pi/3,j==0 and 0 or .60)
            D.sprite(1,floor(u-d*.5),floor(v-d*.5),d,d,-61,palette[6][3])
        end
    end
end
local function storeStrip(a,b,code)
    local dx,dy=b.sx-a.sx,b.sy-a.sy
    local len=math.sqrt(dx*dx+dy*dy)
    local bomb=bombs[code]
    local r=max(1,(code=="RCL" and AC6Flight.rocketRadius or bomb or code=="LASM" and .18 or code=="XAGM" and .13 or .083)*a.scale)
    if len<=r then
        lamp(a,bomb and bombDark or palette[3][26],2*r/a.scale)
        return
    end
    local x,y=-dy*r/len,dx*r/len
    local ax,ay=floor(a.sx+x+.5),floor(a.sy+y+.5)
    local bx,by=floor(a.sx-x+.5),floor(a.sy-y+.5)
    local taper=code=="RCL" and 1 or bomb and .68 or .52
    local cx,cy=floor(b.sx-taper*x+.5),floor(b.sy-taper*y+.5)
    local ex,ey=floor(b.sx+taper*x+.5),floor(b.sy+taper*y+.5)
    D.tri(ax,ay,bx,by,cx,cy,-61,bomb and bombDark or palette[12][23])
    D.tri(ax,ay,cx,cy,ex,ey,-61,bomb and bombLight or palette[12][37])
end
-- Each strip of deflections shares a fixed rectangle. No remapping of
-- subsequent control IDs when a surface changes its angle or disappears.
local function bindLayers(model,pack,folder)
    model.chase=pack
    for _,alt in pairs(pack.alt or {}) do
        for i=3,6 do
            if alt[i] then alt[i].ids={[0]=D.texture(folder..alt[i][1])} end
        end
    end
    for _,layer in ipairs(pack.layers) do
        local name,steps=layer[1],layer[4]
        local ids={}
        for j=0,steps do
            ids[j]=D.texture(folder..name..(steps==0 and "" or j))
        end
        layer.ids=ids
        layer.joint=layer[9] and model.parts[layer[9]] or model.parts.Brake1_1
    end
    if AC6Gear then
        pack.gear={}
        for i=0,32 do pack.gear[i]=D.texture(folder.."gear"..i) end
    end
end
if AC6Layers then
    bindLayers(M,{layers=AC6Layers,alt=AC6StoreLayers,burner=AC6Burner},"f16/")
end
if AC6JetLayers then
    for i=2,3 do bindLayers(AC6Airframes[i],AC6JetLayers[i],AC6Airframes[i].folder) end
end
local gear=AC6Gear
local gearColors={}
if gear then
    for i,col in ipairs(gear.paint) do gearColors[i]=Colour(col[1],col[2],col[3],255) end
end
local function wheels(n,extension,sa,ca,sb,cb,range,focus,cx,cy,offset)
    gear.pose(extension,M)
    for _,v in ipairs(gear.points) do
        local depth=ca*v.z-sa*v.x
        local d=cb*depth-sb*v.y
        local k=1/(range+d)
        v.u=floor(cx+focus*(ca*v.x+sa*v.z)*k+.5)
        v.v=floor(cy-(focus*(cb*v.y+sb*depth)+offset*d)*k+.5)
        v.d=d
    end
    for _,f in ipairs(gear.faces) do
        local a,b,c=f[1],f[2],f[3]
        if (b.u-a.u)*(c.v-a.v)~=(b.v-a.v)*(c.u-a.u) then
            f.depth=a.d+b.d+c.d+sb*.45
            f.color=gearColors[f.tone]
            n=n+1
            list[n]=f
        end
    end
    return n
end
local function chase(p)
    local pack=M.chase
    local layers=pack.layers
    local k=min(D.h,D.w*.71)/1440
    local cx,cy=D.cx,D.h*.733
    if p.gear then
        -- The high chase view compresses the whole wheel track behind
        -- the stabilators. Expose the legs below their silhouette, still
        -- drawing them behind the tail, and fold the offset with the gear.
        if p.atBase then cy=cy-40*p.gear*k end
        local drop=M.index==3 and 2 or M.index==2 and 64 or 90
        local width=M.gearWidth or 400
        D.sprite(pack.gear[floor(p.gear*32+.5)],floor(cx-width*.5*k+.5),floor(cy+(24+drop*p.gear)*k+.5),
            floor(width*k+.5),floor(220*k+.5),-61,neutral)
    end
    local alt=p.weapons and p.weapons.racks and pack.alt and pack.alt[p.weapons.racks[2].code]
    for i=1,#layers do
        local a=layers[i]
        if a.mount and alt then a=alt[a.mount] or a end
        local j=0
        if a[4]>0 then
            j=floor((a.joint.angle-a[2])*a[4]/(a[3]-a[2])+.5)
            j=max(0,min(a[4],j))
        end
        -- Keep every rail in place when a salvo leaves. Only visibility
        -- changes, so the surfaces and HUD after it retain their slots.
        D.sprite(a.ids[j],floor(cx+a[5]*k+.5),floor(cy+a[6]*k+.5),
            floor(a[7]*k+.5),floor(a[8]*k+.5),-61,neutral,
            a.mount and p.weapons and not p.weapons.loaded[a.mount])
    end
    local b=M.burner
    if b then b.u,b.v,b.scale=cx+pack.burner[1]*k,cy+pack.burner[2]*k,pack.burner[3]*k end
    if b and p.afterburner then
        local w=floor(1.92*b.scale+.5)
        D.sprite(8,floor(b.u-w*.5+.5),floor(b.v-w*.5+.5),w,w,-62,white)
    end
    M.visible=0
end
local cached={}
local function same(k,x)
    local changed=cached[k]~=x
    cached[k]=x
    return not changed
end
function D.jet(p,cam,first)
    selectModel(p)
    local sa,ca,sb,cb,t=cam.sa,cam.ca,cam.sb,cam.cb,cam.mix
    if M.chase and t==0 then
        -- Rotation of the chase boom affects the world and the nose HUD.
        -- The body-local layers have one stable rear viewpoint.
        pose(p)
        cached[5]=0
        D.airspace(false)
        chase(p)
        D.retain()
        return
    end
    -- Do not invalidate the pose for subpixel input decay or translation.
    local reuse=same(1,floor(sa*4000+.5))
    reuse=same(2,floor(ca*4000+.5)) and reuse
    reuse=same(3,floor(sb*4000+.5)) and reuse
    reuse=same(4,floor(cb*4000+.5)) and reuse
    reuse=same(5,t) and reuse
    reuse=same(6,floor(p.roll*200+.5)) and reuse
    reuse=same(7,floor(p.pitch*300+.5)) and reuse
    reuse=same(8,floor(p.yaw*300+.5)) and reuse
    reuse=same(9,floor(max(0,-p.throttle)*300+.5)) and reuse
    reuse=same(10,p.afterburner) and reuse
    reuse=same(11,D.w) and reuse
    reuse=same(12,D.h) and reuse
    reuse=same(13,p.weapons and p.weapons.mountMask or 63) and reuse
    reuse=same(14,p.gear or 0) and reuse
    reuse=same(15,p.weapons and p.weapons.slot or 1) and reuse
    reuse=same(16,cam.filmRange or 0) and reuse
    reuse=same(17,first) and reuse
    reuse=same(18,M) and reuse
    if D.airspace(reuse) then return end
    if first then D.padTo(first) end
    D.projectJet(p,cam)
    D.retain()
end
-- The jet and its newly released stores share a lens. A horizontal orbit
-- keeps the chase framing. At steep elevations leave room for the tail.
function D.chaseLens(p,cam)
    local m,t=airframe(p),cam.mix
    local zoom=min(D.h,D.w*.71)
    local focus=(1.44-(.025+.121*abs(cam.sb))*t)*zoom
    local range=(m.range or 17.6)+(m.index==3 and 13.95 or 8.1)*t
    local cy=D.h*(.733-.195*t*abs(cam.sb))
    return focus,range,cy,.172*(1-t)*zoom
end
-- Also used by the return field's off-screen preparation. Leave the live
-- aircraft cache, airspace boundary and camera untouched in that pass.
function D.projectJet(p,cam)
    selectModel(p)
    local sa,ca,sb,cb,t=cam.sa,cam.ca,cam.sb,cam.cb,cam.mix
    local focus,range,cy,offset=D.chaseLens(p,cam)
    local cx=D.cx
    -- The contact patch of each wheel stays on the runway during the
    -- base fly-by. Project through the same camera as the field and shadow.
    if cam.filmRange then
        range,focus,offset=cam.filmRange,D.focal,.04*D.h
        cy=D.cy+offset
    end
    pose(p)
    for i=1,#vertices do
        local v=vertices[i]
        local x,y,z=v.x,v.y,v.z
        local h=v.joint
        if h.axis then
            x,y,z=rotate(h,x-h.x,y-h.y,z-h.z)
            x,y,z=x+h.x,y+h.y,z+h.z
        end
        local depth=ca*z-sa*x
        local d=cb*depth-sb*y
        local k=1/(range+d)
        v.sx=cx+focus*(ca*x+sa*z)*k
        v.sy=cy-(focus*(cb*y+sb*depth)+offset*d)*k
        v.u,v.v=floor(v.sx+.5),floor(v.sy+.5)
        v.d,v.scale=d,focus*k
    end
    local n=0
    local vx,vy,vz=sa*cb,sb,-ca*cb
    for i=1,#faces do
        local tri=faces[i]
        local a,b,c=tri[1],tri[2],tri[3]
        local area=(b.sx-a.sx)*(c.sy-a.sy)-(b.sy-a.sy)*(c.sx-a.sx)
        if area>.6 or (tri[8] and area<-.6) then
            local x,y,z=tri[5],tri[6],tri[7]
            if a.joint.axis then x,y,z=rotate(a.joint,x,y,z) end
            if area<0 then x,y,z=-x,-y,-z end
            local material=tri[4]
            local light=-.34*x+.81*y-.47*z
            local shade=19+7*y+20*max(0,light)+6*light
            if material==7 then
                local view=x*vx+y*vy+z*vz
                shade=12+max(0,y)*13+max(0,1-view)*24+max(0,2*light*view+.34*vx-.81*vy+.47*vz)^8*42
            elseif material==9 then
                if p.afterburner then material,shade=10,51 else shade=14 end
            elseif material==5 or material==8 then
                shade=18+max(0,light)*42
            end
            tri.color=palette[material][min(63,max(0,floor(shade+.5)))]
            local z=a.d+b.d+c.d
            local group=tri.section
            if group=="brake" then
                -- Details on these small panels share one depth key.
                local h=a.joint
                if not h.depth then h.depth=z end
                z=h.depth
            elseif group=="store" then z=z+5*sb+.53*(1-t)
            elseif group=="canopy" then z=z-3.8*sb-.38*(1-t)
            elseif group=="intake" then z=z+1.12*sb
            elseif group=="fin" then z=z-.65*sb
            end
            tri.depth=z
            n=n+1
            list[n]=tri
        end
    end
    if M.stores then
        local stores=M.rocketStores and p.weapons and p.weapons.racks and
            p.weapons.racks[2].code=="RCL" and M.rocketStores or M.stores
        for i=1,#stores do
            local obj=stores[i]
            if not p.weapons or p.weapons.loaded[obj.mount] then
                obj.depth=1.5*(obj[1].d+obj[2].d)+(obj.section=="store" and 4*sb or -.3)
                if cam.filmRange and sb<0 then obj.depth=obj.depth+3*sb end
                n=n+1
                list[n]=obj
            end
        end
    end
    if p.gear then n=wheels(n,p.gear,sa,ca,sb,cb,range,focus,cx,cy,offset) end
    for i=#list,n+1,-1 do list[i]=nil end
    table.sort(list,further)
    local tri=D.tri
    for i=1,n do
        local f=list[i]
        local a,b,c=f[1],f[2],f[3]
        if c then tri(a.u,a.v,b.u,b.v,c.u,c.v,-61,f.color)
        else
            local code=f.mount>2 and p.weapons and p.weapons.racks and p.weapons.racks[2].code
            if cam.filmRange then filmedStore(a,b,code) else storeStrip(a,b,code) end
        end
    end
    M.visible=n
    lamp(M.beacon,white,.048)
    if sb>-.14 then
        lamp(M.lights[-1],navL,.063)
        lamp(M.lights[1],navR,.063)
    end
    if M.burner and p.afterburner and ca*cb>.6 then
        local b=M.burner
        local w=floor(1.92*b.scale+.5)
        local h=floor(w*ca*cb+.5)
        D.sprite(8,b.u-floor(w*.5),b.v-floor(h*.5),w,h,-62,white)
    end
end
