-- M01 coastal flight area. X runs from the park to the city across the bay.
-- Geometry and obstacle extents share the same source data. No map wrapping.
local D,F,C=AC6Draw,AC6Flight,AC6Clouds
local abs,min,max,sqrt,floor=math.abs,math.min,math.max,math.sqrt,math.floor
local sin,cos=math.sin,math.cos
local regionMap=AC6Region
local T={bounds=regionMap.bounds}
local length=regionMap.bridgeLength -- 44-45 seconds along the crossing at a displayed 322
local scale=length/7600
T.length=length
local function round(v) return floor(v+.5) end
local towersLOD={}
for i=0,3 do
    local views={}
    for j=0,71 do views[j]=D.texture("bay/towers/b"..i.."_"..j) end
    towersLOD[i]=views
end
local smoke=D.texture("bay/smoke")
-- Distance fades use cached colours. Never rescale a tile to a clipped face.
local fades={}
local function ink(r,g,b)
    local col=Colour(r,g,b,255)
    local levels={[16]=col}
    for i=0,15 do levels[i]=Colour(r,g,b,round(i*255/16)) end
    fades[col]=levels
    return col
end
local function faded(col,d2,limit)
    if d2<limit*limit*.64 then return col end
    return fades[col][max(0,min(16,round(80*(1-sqrt(d2)/limit))))]
end
local grass=ink(108,138,90)
local beach=ink(192,186,153)
local lake=ink(48,92,111)
local asphalt=ink(68,84,95)
local lane=ink(165,174,168)
local stay=Colour(54,49,49,224)
local steel=Colour(86,57,50,255)
local orange=Colour(188,114,84,255)
local girder=Colour(130,65,43,255)
local bronze=Colour(148,81,57,255)
local stripe=Colour(226,200,132,255)
local concrete=Colour(167,173,163,255)
local light=Colour(255,221,162,255)
local highlight=Colour(238,171,124,255)
local soot=Colour(43,45,50,255)
local stone=Colour(120,133,132,255)
local woods=ink(54,82,76)
local trees=ink(66,96,77)
local district=Colour(98,113,115,255)
local street=ink(122,137,136)
local curb=ink(141,150,143)
local housing=ink(110,124,121)
local wharf=ink(119,131,132)
local yard=ink(87,109,100)
local facadeTint={ink(228,234,239),ink(250,246,230),ink(210,224,234)}
local spray=Colour(196,225,223,180)
local mist={}
for j=1,5 do mist[j]=Colour(255,255,255,218-j*21) end
local ground,roads,objects,solid={}, {}, {}, {}
local function patch(col,coords,detail)
    local x,z=0,0
    for i=1,#coords,2 do x=x+coords[i] z=z+coords[i+1] end
    ground[#ground+1]={col,coords,detail,2*x/#coords,2*z/#coords}
end
local function strip(col,stations,detail)
    for i=4,#stations,3 do
        local a,b,c=stations[i-3],stations[i-2],stations[i-1]
        local d,e,f=stations[i],stations[i+1],stations[i+2]
        patch(col,{a,b,d,e,d,f,a,c},detail)
    end
end
local function road(width,col,points,detail)
    for i=3,#points,2 do
        roads[#roads+1]={points[i-2],points[i-1],points[i],points[i+1],width,col,detail}
    end
end
-- Coast and estuary come from the shared radar survey in region.lua.
-- Low-contrast, world-anchored land uses. Keep the main axes and the
-- waterfront visible even with reduced detail. No texture on clipped fans.
patch(housing,{-5100,-1340,-2670,-925,-2530,-590,-4940,-635})
patch(yard,{-3770,-510,-2560,-480,-2480,-100,-3450,-156})
patch(housing,{-2330,-616,-1070,-205,-910,12,-2250,-237})
patch(wharf,{-920,-71,-207,-23,-210,85,-694,14})
patch(housing,{-3140,930,-2150,745,-1880,1460,-3050,1730})
patch(wharf,{-2190,1700,-905,1250,-1180,2890,-2420,3100})
patch(wharf,{7890,-429,8950,-1460,8940,-115,7650,-65})
patch(housing,{7700,120,8240,98,8260,1230,7720,1480})
patch(yard,{9240,-1290,10700,-1570,10700,-370,9240,-247})
-- West park district. All positions follow the uploaded top-down view.
strip(woods,{-5350,25,1320,-4100,-120,1190,-3320,115,790},true)
strip(woods,{-4700,2250,3870,-3300,1480,2980,-2750,1720,2310},true)
strip(trees,{-2120,150,640,-1680,-198,1010,-910,-240,680,-725,-60,350})
patch(grass,{-1860,62,-1640,737,-1430,790,-980,505,-920,117,-1120,-49})
patch(lake,{-1760,94,-1510,-27,-1120,97,-1205,213,-1350,314,-1510,302,-1760,190})
patch(lake,{-1110,452,-1020,431,-965,472,-1060,535},true)
patch(trees,{-590,-110,-90,-15,42,30,38,140,-370,128},true)
patch(woods,{length+720,1150,length+2040,1380,length+2600,2760,length+930,2420},true)
-- Streets have fixed endpoints. Each avenue costs a single beam.
local function avenues(x,z,w,d,n,m)
    for i=1,n-1 do
        local u=x+i*w/n
        road(i%3==0 and 13 or 7,street,{u,z,u+d*.12,z+d},i%3~=0)
    end
    for j=1,m-1 do
        local v=z+j*d/m
        local u=x+j*d/m*.12
        road(j%3==0 and 12 or 7,j%3==0 and curb or street,{u,v,u+w,v+w*.03},j%3~=0)
    end
end
avenues(-5030,-978,2230,560,10,5)
avenues(-3480,-490,1260,1910,7,9)
avenues(-2340,1040,1010,1590,6,7)
avenues(8340,-1340,2460,1180,12,6)
avenues(7680,40,2410,1230,13,6)
-- Seawall, arterial roads, the shoreline freeway and the lake causeway.
road(17,beach,{-5060,-1390,-4200,-1080,-2600,-1080,-2000,-485,-1400,-485,-800,-85,0,15})
road(24,asphalt,{-5040,-1310,-3010,-980,-1110,-192,-150,25},true)
road(12,lane,{-1430,28,-1530,316},true)
local highway={-4650,2200,-2360,1580,-1270,1120,-640,395,-414,65,-180,0,-85,0}
road(35,asphalt,highway)
road(17,lane,highway)
road(16,asphalt,{-5700,-590,-2500,-540,-1440,-434,-630,-255,-410,64})
road(14,asphalt,{-2600,-980,-2360,420,-2100,1510},true)
road(10,lane,{-2060,-80,-1470,-293,-960,-271,-690,65,-860,630,-1650,1000,-2120,679},true)
road(6,lane,{-1510,318,-1380,465,-1030,483,-982,124,-1142,-39,-1481,-105,-1760,35},true)
road(9,asphalt,{-2505,-496,-2270,-142,-2010,4,-1780,10},true)
road(21,asphalt,{length+70,0,length+1000,0,length+2400,-450,length+4200,-240})
road(15,lane,{length+395,-650,length+440,1190,length+940,2330},true)
-- Harbour islands near the broken span.
local function isle(x,z,w,h)
    patch(woods,{x-w,z,x-.4*w,z-h,x+w,z-.51*h,x+.61*w,z+.64*h,x-.59*w,z+h})
end
isle(5530*scale,45,470,192)
isle(5025*scale,-179,155,90)
isle(4690*scale,-84,77,40)
isle(3990*scale,-240,87,37)
isle(5970*scale,98,180,78)
local function add(t)
    t.id=#objects+1
    objects[t.id]=t
    return t
end
-- Oblique prisms: lower and upper bounds follow the same slope as the roadway.
local function obstacle(x0,x1,y0,y1,z0,z1,slope,name)
    local dx=slope or 0
    solid[#solid+1]={x0,x1,y0,y1,z0,z1,dx,name,y1+max(0,dx*(x1-x0))}
end
local function box(x,z,w,h,d)
    add({kind="block",x=x,y=h*.5,z=z,w=w,h=h,d=d,r=sqrt(w*w+d*d+h*h*.25)})
    obstacle(x-w,x+w,0,h,z-d,z+d,0,"block")
end
box(-2090,-584,55,72,31)
box(-1860,-425,33,54,46)
box(-845,-69,46,39,37)
box(-625,748,51,47,35)
box(-2580,1220,32,43,52)
box(length+372,-430,42,125,47)
box(length+448,-588,38,91,37)
box(length+562,-347,36,176,42)
box(length+781,620,58,103,48)
box(length+288,823,32,67,55)
box(length+1360,162,43,82,55)
-- Decorative blocks are placed once, with individual foundations in X/Z.
-- Keep them out of the central lake and off the river mouths.
local function skyline(x,z,w,h,k)
    for i=-1,1 do
        local a=x+i*w*.29
        local b=z+((k*31+i*53)%123)-61
        local depth=26+(k*7+i*11)%18
        local height=h*(.55+((k*17+i*29)%48)*.01)
        local width=32+(k*13+i*7)%21
        if regionMap.mainland(a,b) then add({kind="sky",x=a,y=height/2,z=b,w=width,h=height,d=depth,
             r=sqrt(width^2+depth^2+height^2*.25),tier=i}) end
    end
end
for j=0,9 do
    skyline(length+700+(j%3)*380,-1260+j*292,510,103+(j*37)%108,j)
    skyline(j==4 and -3150 or -1120-(j%4)*610,-1030+j*347,445,55+(j*21)%63,j+2)
    -- Keep the lagoon open. Towns sit on its west and east banks.
    local bank=j<5 and -3010+j*620 or 7330+(j-5)*480
    skyline(bank,5470+(j%3)*363,850,124+(j*21)%53,j+1)
end
skyline(-1550,-822,550,86,7)
skyline(-3030,-972,600,52,9)
skyline(-2190,-290,530,61,5)
-- Estimate from the recorded tower silhouettes. One world scale for
-- deck surfaces, tower openings, hangers, wing sweeps and camera clearance.
local roadY,half,slabH=94,20,12
local leg,legR,apex,saddle=half,4,264,255
local beamsY={151,204,saddle}
local towers={1090,2330,3570,4810}
local dropEnd,cut=4190,4590
local function deck(a,b,y0,y1,broken)
    a,b=a*scale,b*scale
    local x=(a+b)*.5
    add({kind="deck",x=x,y=(y0+y1)*.5,z=0,a=a,b=b,ya=y0,yb=y1,r=(b-a)*.5+60,broken=broken})
    obstacle(a,b,y0-slabH,y0,-half,half,(y1-y0)/(b-a),"deck")
end
local function pier(x,top,tower)
    x=x*scale
    add({kind=tower and "tower" or "pier",x=x,y=top*.5,z=0,h=top,r=top*.5+30})
    for j=-1,1,2 do
        local z=j*(tower and leg or 11)
        local w=tower and legR or 5
        obstacle(x-w,x+w,0,top,z-w,z+w,0,"pier")
    end
    if tower then
        obstacle(x-9,x+9,0,12,-leg-9,leg+9,0,"plinth")
        for _,y in ipairs(beamsY) do obstacle(x-4,x+4,y-5,y+5,-leg,leg,0,"beam") end
    end
end
deck(-110,610,1,roadY)
deck(610,towers[1],roadY,roadY)
deck(towers[1],towers[2],roadY,roadY)
deck(towers[2],towers[3],roadY,roadY)
deck(towers[3],3840,roadY,roadY,true)
deck(3840,dropEnd,roadY,0,true)
deck(cut,towers[4],roadY,roadY,true)
deck(towers[4],6000,roadY,roadY)
deck(6000,6830,roadY,roadY)
deck(6830,7740,roadY,1)
for _,x in ipairs(towers) do pier(x,apex,true) end
for _,x in ipairs({610,920,5520,6000,6420,6830,7210}) do
    local y=x>6830 and roadY-(roadY-1)*(x-6830)/910 or roadY
    pier(x,y-slabH,false)
end
-- Both cable planes reference the same parabolic samples, including the
-- saddle and anchor points. The two halves of the broken crossing stay open.
local function cable(a,b,y0,y1,sag)
    local o=add({kind="cable",x=(a+b)*.5*scale,y=(roadY+saddle)*.5,z=0,
        r=(b-a)*scale*.5+100,a=a*scale,b=b*scale,px={},py={}})
    for i=0,32 do
        local t=i/32
        o.px[i]=o.a+(o.b-o.a)*t
        o.py[i]=y0+(y1-y0)*t-4*sag*t*(1-t)
    end
end
cable(610,towers[1],roadY,saddle,30)
cable(towers[1],towers[2],saddle,saddle,saddle-roadY-14)
cable(towers[2],towers[3],saddle,saddle,saddle-roadY-14)
cable(towers[4],6000,saddle,roadY,39)
for _,x in ipairs({3950,4610}) do add({kind="smoke",x=x*scale,y=145,z=0,r=280}) end
AC6Sites.install(add,obstacle)
-- Cache nearby collision candidates. The same swept test is used by the camera arm.
local nearby,n,ox,oz={},0,nil,nil
local function region(p)
    if ox and abs(p.x-ox)<65 and abs(p.z-oz)<65 then return end
    ox,oz,n=p.x,p.z,0
    for _,a in ipairs(solid) do
        if ox>a[1]-110 and ox<a[2]+110 and oz>a[5]-110 and oz<a[6]+110 then
            n=n+1 nearby[n]=a
        end
    end
end
local function slab(v,d,low,high,lo,hi)
    if abs(d)<1e-8 then
        if v<low or v>high then return 2,0 end
        return lo,hi
    end
    local a,b=(low-v)/d,(high-v)/d
    if a>b then a,b=b,a end
    return max(a,lo),min(b,hi)
end
local function trace(x,y,z,dx,dy,dz,r,full)
    if y<=r then return 0,"ground" end
    local limit=1
    if y+dy<=r then limit=(y-r)/(-dy) end
    local ground=limit
    local items=full and solid or nearby
    -- Thin bridge obstacles cover only a small part of most sight lines.
    -- Clip the broad phase to the part below the tallest obstacle.
    local finish=limit
    if dy>0 then finish=min(limit,max(0,(apex+r-y)/dy)) end
    local x2,z2=x+finish*dx,z+finish*dz
    local xmin,xmax=min(x,x2)-r,max(x,x2)+r
    local zmin,zmax=min(z,z2)-r,max(z,z2)+r
    local ymin=min(y,y+dy)-r
    for i=1,full and #solid or n do
        local a=items[i]
        if a[9]>=ymin and a[1]<=xmax and a[2]>=xmin and a[5]<=zmax and a[6]>=zmin then
            local lo,hi=slab(x,dx,a[1]-r,a[2]+r,0,limit)
            if lo<=hi then lo,hi=slab(z,dz,a[5]-r,a[6]+r,lo,hi) end
            if lo<=hi then
                local m=a[7]
                lo,hi=slab(y-m*(x-a[1]),dy-m*dx,a[3]-r,a[4]+r,lo,hi)
                if lo<=hi then limit=lo end
            end
        end
    end
    local hit=regionMap.trace(x,y,z,dx,dy,dz,r,limit)
    if hit<limit then return hit,"hill" end
    if hit<1 and hit==ground then return hit,"ground" end
    return hit
end
-- Shots can leave the aircraft's cached region. Skip the whole obstacle
-- pass for segments above the skyline, without changing the boom cache.
function T.shot(x,y,z,dx,dy,dz)
    if min(y,y+dy)>regionMap.ceiling+1 then return 1 end
    if min(y,y+dy)>apex+1 then return regionMap.trace(x,y,z,dx,dy,dz,.12,1) end
    return (trace(x,y,z,dx,dy,dz,.12,true))
end
function T.arm(p,dx,dy,dz)
    region(p)
    local t=trace(p.x,p.y,p.z,dx,dy,dz,.45)
    return t<1 and max(0,t-.03) or 1
end
function T.reset(p,bridge)
    F.reset(p)
    -- ALT 481 lies just above half tower height in the video. The
    -- aircraft mesh and the 7 s tower spacing use metre-like world units.
    p.altScale=F.feetPerMetre
    local a=AC6Mission.spawn(p)
    if bridge then
        p.x,p.y,p.z=4090*scale,F.worldY(864,p),-1220
        a=math.rad(12)
    end
    p.rx,p.rz,p.fx,p.fz=cos(a),-sin(a),sin(a),cos(a)
    p.heading=math.deg(a)
end
function T.step(p,keys,dt)
    local finale=p.weapons and p.weapons.finale
    if not regionMap.inside(p.x,p.z,finale) then T.reset(p) return true end
    local sweep=regionMap.nearHill(p)
    if p.y<=apex+18 then
        region(p)
        sweep=sweep or n>0 or p.y<=16
    elseif sweep then
        region(p)
    end
    if sweep then
        if AC6Islands.sweep(p,keys,dt,trace,T.reset) then return true end
    else
        F.step(p,keys,dt)
    end
    if not regionMap.inside(p.x,p.z,finale) then T.reset(p) return true end
    return false
end

-- Shared scratch space for polygons. Clip in camera coordinates before dividing.
local eye,low,W,H,U,V,focal
local compact
local ux,uy,dep,sx,sy={},{},{},{},{}
local function put(i,x,y,z)
    x,y,z=x-eye.x,y-eye.y,z-eye.z
    ux[i]=x*eye.rx+y*eye.ry+z*eye.rz
    uy[i]=x*eye.ux+y*eye.uy+z*eye.uz
    dep[i]=x*eye.fx+y*eye.fy+z*eye.fz
end
local function polygon(count,col,seal)
    -- Triangles and quads wholly in front of the camera do not need
    -- clipping against the near plane. Keep projection rounding identical.
    if dep[1]>1 and dep[2]>1 and dep[3]>1 and (count==3 or count==4 and dep[4]>1) then
        for i=1,count do
            sx[i]=U+ux[i]*focal/dep[i]
            sy[i]=V-uy[i]*focal/dep[i]
        end
        D.face(sx,sy,count,-45,col,seal)
        return
    elseif dep[1]<=1 and dep[2]<=1 and dep[3]<=1 and (count==3 or count==4 and dep[4]<=1) then
        return
    end
    local k,prev=0,count
    for i=1,count do
        local a,b=dep[prev],dep[i]
        if (a>1)~=(b>1) then
            local t=(1-a)/(b-a)
            k=k+1
            sx[k]=U+(ux[prev]+(ux[i]-ux[prev])*t)*focal
            sy[k]=V-(uy[prev]+(uy[i]-uy[prev])*t)*focal
        end
        if b>1 then
            k=k+1
            sx[k]=U+ux[i]*focal/b
            sy[k]=V-uy[i]*focal/b
        end
        prev=i
    end
    if k>=3 then D.face(sx,sy,k,-45,col,seal) end
end
local function quad(col,x,y,z,a,b,c,e,f,g,h,i,j)
    put(1,x,y,z) put(2,a,b,c) put(3,e,f,g) put(4,h,i,j)
    polygon(4,col,y==0 and b==0 and f==0 and i==0)
end
-- Parametric clipping for both horizontal and rolled views.
local function line(x,y,z,a,b,c,width,col)
    put(1,x,y,z) put(2,a,b,c)
    local u,v,d,s,t,h=ux[1],uy[1],dep[1],ux[2],uy[2],dep[2]
    if d<1 and h<1 then return end
    if d<1 then
        local q=(1-d)/(h-d)
        u,v,d=u+(s-u)*q,v+(t-v)*q,1
    elseif h<1 then
        local q=(1-h)/(d-h)
        s,t,h=s+(u-s)*q,t+(v-t)*q,1
    end
    local x0,y0=U+u*focal/d,V-v*focal/d
    local dx,dy=U+s*focal/h-x0,V-t*focal/h-y0
    local lo,hi=slab(x0,dx,-3,W+3,0,1)
    if lo>hi then return end
    lo,hi=slab(y0,dy,-3,H+3,lo,hi)
    if lo>hi then return end
    local thick=max(1,min(H*.09,round(width*focal*((1-(lo+hi)*.5)/d+(lo+hi)*.5/h))))
    local ax,ay,bx,by=x0+lo*dx,y0+lo*dy,x0+hi*dx,y0+hi*dy
    local kind,left,top,w,h=D.lineBounds(ax,ay,bx,by,thick)
    D.sprite(kind,left,top,w,h,-46,col)
end
local function stamp(tex,x,y,z,w,h,col)
    put(1,x,y,z)
    if dep[1]<=1 then return end
    local k=focal/dep[1]
    if w*k>W*2.5 or h*k>H*2.5 then return end
    D.sprite(tex,round(U+(ux[1]-w*.5)*k),round(V-(uy[1]+h*.5)*k),
        max(1,round(w*k)),max(1,round(h*k)),-47,col)
end
-- Other maps share the exact camera clipper and line thickness convention.
local function triangle(col,x,y,z,a,b,c,e,f,g)
    put(1,x,y,z) put(2,a,b,c) put(3,e,f,g)
    polygon(3,col,true)
end
function D.landView(p)
    eye=p
    W,H,U,V,focal=D.w,D.h,D.cx,D.cy,D.focal
    return quad,line,stamp,triangle
end
local function baseMap()
    regionMap.land(eye,low,quad,line)
    -- A low grazing angle compresses an entire distant neighbourhood
    -- into a few pixels. Keep the coastline and buildings in that case.
    local detailRange=compact and 1400 or max(1650,eye.y*15)
    for _,p in ipairs(ground) do
        local far=(eye.x-p[4])^2+(eye.z-p[5])^2
        local col=p[1]
        local limit
        if col==wharf or col==housing or col==yard then limit=low and 1800 or 3500
        elseif p[3] then limit=low and 0 or 3600
        elseif col==woods and #p[2]==10 then limit=4200
        elseif col==trees or col==grass or col==lake then limit=4050 end
        if limit and not (col==woods and #p[2]==10) then limit=min(limit,detailRange) end
        if not limit or far<limit*limit then
            local v=p[2]
            for i=1,#v,2 do put((i+1)/2,v[i],0,v[i+1]) end
            polygon(#v/2,limit and faded(col,far,limit) or col,not limit or far<limit*limit*.64)
        end
    end
    if compact and eye.x>1600 and eye.x<length-1600 then return end
    for _,s in ipairs(roads) do
        local r=min(s[7] and 2700 or 4650,detailRange)
        local dx,dz=eye.x-(s[1]+s[3])*.5,eye.z-(s[2]+s[4])*.5
        if (not low or not s[7]) and dx*dx+dz*dz<r*r then
            line(s[1],.35,s[2],s[3],.35,s[4],s[5],faded(s[6],dx*dx+dz*dz,r))
        end
    end
end
local roof=Colour(191,193,181,255)
local lit=Colour(130,147,150,255)
local dark=Colour(70,88,102,255)
local glazing=Colour(54,73,88,255)
local function building(o)
    local a,b,c,d,h=o.x-o.w,o.x+o.w,o.z-o.d,o.z+o.d,o.h
    if eye.x<a or eye.x>b then
        local x=eye.x<a and a or b
        quad(dark,x,0,c,x,h,c,x,h,d,x,0,d)
    end
    if eye.z<c or eye.z>d then
        local z=eye.z<c and c or d
        quad(lit,a,0,z,b,0,z,b,h,z,a,h,z)
    end
    if eye.y>h then quad(roof,a,h,c,b,h,c,b,h,d,a,h,d) end
    if not low and o.range<610 and eye.y<h+350 then
        local rows=min(5,floor(h/18))
        local x,z=eye.x<a and a or b,eye.z<c and c or d
        for i=1,rows do
            local y=h*i/(rows+1)
            if abs(eye.x-o.x)>abs(eye.z-o.z) and abs(eye.x-o.x)>o.w then
                line(x,y,c+3,x,y,d-3,3,glazing)
            elseif abs(eye.z-o.z)>o.d then
                line(a+3,y,z,b-3,y,z,3,dark)
            end
        end
    end
end
-- For distant windows, choose a pre-lit profile. The elevation and
-- orientation come from the actual world axes at the building, not HUD Y.
local function distant(o)
    put(1,o.x,o.y,o.z)
    local d=dep[1]
    if d<=1 then return end
    local rx,up=eye.ry*d-ux[1]*eye.fy,eye.uy*d-uy[1]*eye.fy
    local height=abs(eye.y-o.y)/o.range
    local width=o.w+o.d
    local shape,angle
    if height>.87 then
        shape=3
        angle=math.atan2(uy[1]*eye.fx-eye.ux*d,eye.rx*d-ux[1]*eye.fx)
    else
        shape=height>.46 and 2 or (o.h>width*1.45 and 1 or 0)
        angle=math.atan2(rx,up)
        width=(width+o.h/(shape==1 and 1.85 or (shape==2 and 1.25 or 1.05)))*.5
    end
    local tex=towersLOD[shape][round(angle*36/math.pi)%72]
    local size=round(width*2.52632*focal/d)
    local color=facadeTint[o.id%3+1]
    if o.kind=="sky" then color=faded(color,o.range*o.range,o.limit) end
    D.sprite(tex,round(U+ux[1]*focal/d-size*.5),round(V-uy[1]*focal/d-size*.5),
        size,size,-47,color)
end
local function span(o)
    local a,b,y,h=o.a,o.b,o.ya,o.yb
    local edge=eye.z<0 and -half or half
    local top=o.broken and soot or asphalt
    local side=o.broken and soot or steel
    if o.range>(compact and 1080 or low and 1500 or 2350) then
        line(a,y-slabH*.5,0,b,h-slabH*.5,0,slabH+half*abs(eye.y-y)/o.range,side)
        return
    end
    local above=eye.y>y+(h-y)*(eye.x-a)/(b-a)
    if above then
        quad(top,a,y,-half,b,h,-half,b,h,half,a,y,half)
    elseif eye.y<y+(h-y)*(eye.x-a)/(b-a)-slabH then
        quad(side,a,y-slabH,-half,b,h-slabH,-half,b,h-slabH,half,a,y-slabH,half)
    end
    if abs(eye.z)>=half then
        quad(side,a,y,edge,b,h,edge,b,h-slabH,edge,a,y-slabH,edge)
    end
    if compact and o.range>690 and abs(eye.z)>110 then return end
    if not o.broken then
        for s=-half,half,2*half do line(a,y+1,s,b,h+1,s,1.15,orange) end
        if not low and o.range<850 and above then
            if abs(eye.z)<78 and o.range<1100 then
                quad(stripe,a,y+.3,-.37,b,h+.3,-.37,b,h+.3,.37,a,y+.3,.37)
            else line(a,y+.3,0,b,h+.3,0,.74,stripe) end
            for s=-14,14,28 do line(a,y+.3,s,b,h+.3,s,.55,lane) end
        end
    elseif not low and o.range<1500 then
        line(a,y,edge,b,h,edge,1.4,girder)
        if a==cut*scale then
            quad(steel,a,y,-half,a,y,half,a,y-slabH,half,a,y-slabH,-half)
            for j=-2,2 do
                line(a,y-2,j*7,a-10-6*(j%3),y-4-3*(j%2),j*7,2.4,soot)
            end
        end
    end
    if o.yb==0 then line(b,.5,-25,b,.5,25,8,spray) end
    if not low and o.range<1250 and abs(eye.z)>half then
        line(a,y-slabH,edge,b,h-slabH,edge,1.45,bronze)
        if abs(eye.z)>115 then
            local segments=2*max(2,round((b-a)/143))
            local x0,y0=a,y
            for j=1,segments do
                local x=a+(b-a)*j/segments
                local h1=y+(h-y)*j/segments-(j%2)*(slabH-1)
                line(x0,y0,edge,x,h1,edge,1.1,o.broken and steel or orange)
                x0,y0=x,h1
            end
        end
    end
end
-- Seaward foundations and the low brace must go behind the road when
-- looking down the span. Above the road the tower has three open bays.
local function foot(o)
    local x=o.x
    local detail=not low and o.range<1050
    line(x,6,-leg-9,x,6,leg+9,12,stone)
    if detail then
        line(x,12,-leg-9,x,12,leg+9,2.4,concrete)
        for s=-leg,leg,2*leg do line(x,25,s,x,66,-s,3,bronze) end
        line(x,25,-leg,x,25,leg,4,bronze)
    end
    for s=-leg,leg,2*leg do line(x,12,s,x,roadY,s,legR*2,bronze) end
end
local function pillar(o)
    local x,h=o.x,o.h
    if o.kind=="pier" then
        if o.range>(compact and 580 or 1250) then line(x,0,0,x,h,0,17,stone)
        else
            for s=-11,11,22 do line(x,0,s,x,h,s,11,stone) end
        end
        return
    end
    local close=o.range<(low and 850 or 1450)
    local detail=not low and o.range<490
    if eye.y<roadY and close then foot(o) end
    for s=-leg,leg,2*leg do
        local base=close and roadY or 0
        line(x,base,s,x,h,s,legR*2,close and steel or bronze)
        if close and (not compact or o.range<390) then
            line(x,base,s,x,h-2,s,legR*1.42,orange)
            if detail then
                local litX=x+(eye.x<x and -legR or legR)
                line(litX,base,s-2,litX,h-5,s-2,1.25,highlight)
                stamp(1,x,h+1,s,2.6,2.6,light)
            end
        end
    end
    if o.range<(low and 2900 or 4500) then
        for _,y in ipairs(beamsY) do
            line(x,y,-leg+legR,x,y,leg-legR,10,orange)
            if detail then
                line(x,y+4,-leg+legR,x,y+4,leg-legR,1.4,highlight)
                line(x,y-5,-leg+legR,x,y-5,leg-legR,1.4,girder)
            end
        end
    end
end
-- Subdivide both sides identically. In a foreshortened view extra
-- hangers would project to the same few pixels. Keep both main curves.
local function cables(o)
    local side=eye.z<0 and -leg or leg
    local step=low and (o.range<980 and 4 or 8) or
        (o.range<900 and 2 or (o.range<1750 and 4 or 8))
    local near=max(o.a-eye.x,eye.x-o.b)
    local across=abs(eye.z)
    -- Approximate the angular separation of the two supports. Distant
    -- end-on spans need fewer segments even in the full quality pass.
    if near>460 and (o.b-o.a)*across<.18*(near*(near+o.b-o.a)+across*across) then
        step=max(step,8)
    end
    local hang=o.range>1900 and 16 or step
    if compact then
        step=o.range<620 and 4 or 8
        hang=o.range<730 and 8 or 16
    elseif T.nearBridge then
        if across<100 or o.range>750 then step=max(4,step) end
        hang=max(step,hang,low and 8 or 4)
    end
    local px,py=o.px,o.py
    for k=1,2 do
        local z=k==1 and -side or side
        for i=hang,31,hang do
            line(px[i],roadY,z,px[i],py[i],z,.65,stay)
        end
        for i=step,32,step do
            line(px[i-step],py[i-step],z,px[i],py[i],z,2.3,k==1 and girder or bronze)
        end
    end
end
local list={}
local function far(a,b)
    if a.range==b.range then return a.id<b.id end
    return a.range>b.range
end
local function visible(o)
    local x,y,z=o.x-eye.x,o.y-eye.y,o.z-eye.z
    local d=x*eye.fx+y*eye.fy+z*eye.fz
    local r=o.r
    if d+r<1 or d>11200 or abs(x*eye.rx+y*eye.ry+z*eye.rz)>d*U/focal+r*1.55
        or abs(x*eye.ux+y*eye.uy+z*eye.uz)>d*.58+r*1.36 then return false end
    o.range=sqrt(x*x+y*y+z*z)
    return true
end
local function render(o)
    local k=o.kind
    if k=="block" or k=="sky" then
        if o.range<(k=="block" and (low and 600 or 980) or (low and 220 or 335)) then
            building(o)
        else distant(o) end
    elseif k=="facility" then AC6Sites.building(o,eye,low,quad,line)
    elseif k=="deck" then span(o)
    elseif k=="cable" then cables(o)
    elseif k=="smoke" then
        for i=1,(low and 3 or 5) do
            local w=90+i*42
            stamp(smoke,o.x+6*i*i,2+58*i,-i*19,w,w,mist[i])
        end
    else pillar(o) end
end
-- Conservative interiors of the two opaque mainland strips.
local function inland(x,z,r)
    return z-r>7000 or (x+r< -500 and z-r>0 and z+r<7000)
        or (x-r>length and z-r>0 and z+r<7000)
end
function T.draw(p,reduced)
    D.landView(p)
    low=reduced or (AC6Camera and AC6Camera.external)
    T.nearBridge=p.y<620 and abs(p.z)<960 and p.x> -450 and p.x<length+450
    -- Standard never promotes nearby steelwork to full detail. The swept
    -- obstacles are independent of all camera-only culling below.
    compact=T.nearBridge and AC6Settings.display==1
    local bridgeLow=low or compact
    low=bridgeLow or T.nearBridge
    D.sea(p,low,inland)
    baseMap()
    if not compact or p.x<1200 or p.x>length-1200 then
        regionMap.detail(eye,low,quad,line)
        AC6Sites.ground(eye,low,quad,line)
    end
    local count=0
    for i=1,#objects do
        local o=objects[i]
        if visible(o) then
            local k=o.kind
            local take=true
            if k=="facility" then take=o.range<(low and 2600 or 4750)
            elseif k=="sky" then
                o.limit=o.tier==0 and (compact and 3350 or low and 4600 or 5600) or (compact and 960 or low and 1400 or 3150)
                take=o.range<o.limit
            elseif k=="cable" then take=o.range<(low and 2500 or 4200)
            elseif k=="pier" then take=o.range<(compact and 2300 or 4300)
            elseif compact and (k=="tower" or k=="deck") then take=o.range<4750
            elseif compact and k=="smoke" then take=o.range<2450 end
            if take then count=count+1 list[count]=o end
        end
    end
    for j=#list,count+1,-1 do list[j]=nil end
    table.sort(list,far)
    low=bridgeLow
    if eye.y>=roadY then
        for j=1,count do
            local o=list[j]
            if o.kind=="tower" and o.range<(low and 850 or 1450) then foot(o)
            elseif o.kind=="pier" then pillar(o) end
        end
    end
    C.prepare(p,true)
    for j=1,count do
        local o=list[j]
        C.untilRange(o.range)
        if o.kind~="pier" or eye.y<roadY then render(o) end
    end
    C.untilRange(0)
    C.haze()
end
-- Deployment queries include the small islands and park lakes which
-- are below the resolution of the full-area radar capture.
local function contains(v,x,z)
    local inside=false
    local j=#v-1
    for i=1,#v,2 do
        if (v[i+1]>z)~=(v[j+1]>z) and
           x<v[i]+(v[j]-v[i])*(z-v[i+1])/(v[j+1]-v[i+1]) then inside=not inside end
        j=i
    end
    return inside
end
function T.isLand(x,z)
    for _,p in ipairs(ground) do
        local island=p[1]==woods and #p[2]==10
        if (island or p[1]==lake) and contains(p[2],x,z) then return island end
    end
    return regionMap.mainland(x,z)
end
function T.chart(paint)
    regionMap.chart(paint)
    for _,p in ipairs(ground) do
        if p[1]==lake or (p[1]==woods and #p[2]==10) then
            paint(p[1]==lake and "water" or "land",p[2])
        end
    end
    paint("bridge",{0,0,length,0})
    AC6Sites.chart(paint)
end
AC6Bay=T
