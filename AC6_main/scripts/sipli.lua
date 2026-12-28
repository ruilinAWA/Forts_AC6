-- Sipli, 27 November at dawn. The 596 px departure chart is north up.
-- Terrain, bridges and the three start points also serve free flight.
local D,F,C=AC6Draw,AC6Flight,AC6Clouds
local min,max,abs,sqrt,floor=math.min,math.max,math.abs,math.sqrt,math.floor
local P={minutes=30,overview={x=0,z=0,span=59600},medium=20640}
-- Estimated from the 38,580 ft opening contact and the tactical chart.
local metre=100
local limit=P.overview.span*200/516
P.bounds={west=-limit,east=limit,south=-limit,north=limit}
-- North-up chart is 516 px across. The return line is 18 px inside
-- the southern boundary. Use this same coordinate for the scope and flight.
P.returnZ=18*P.overview.span/516-limit
function P.limits() return -limit,limit,-limit,limit end
function P.clearance(x,z) return limit-max(abs(x),abs(z)) end
P.starts={{u=1427,v=569},{u=1448,v=569},{u=1409,v=566}}
function P.position(index)
    local point=P.starts[index] or P.starts[1]
    return (point.u-1443)*metre,(495-point.v)*metre
end
function P.reset(p)
    F.reset(p)
    p.mission,p.altScale=3,F.feetPerMetre
    if not P.starts[p.startPoint] then p.startPoint=1 end
    p.x,p.z=P.position(p.startPoint)
    p.y,p.speed=F.worldY(4477,p),322
end

-- Traverse the Curzalani from west to east. Each cross-section specifies
-- river centre, half width, then southern and northern relief in metres.
local sections={
    {-40000,7100,230,980,1340},{-25900,6100,190,790,960},
    {-20100,5200,160,510,620},{-16800,5740,180,790,1050},
    {-13400,5350,170,600,740},{-9800,6350,195,420,1140},
    {-6900,5870,145,370,790},{-4900,6200,140,420,480},
    {-3350,6100,124,210,405},{-1700,5670,118,290,360},
    {-160,5230,147,220,260},{1120,4250,166,180,330},
    {2160,2480,160,285,290},{3430,1400,131,460,270},
    {5360,1120,155,320,390},{8250,1430,174,610,470},
    {12100,1980,163,860,800},{15600,1690,181,590,540},
    {19300,2160,154,890,750},{24900,1130,200,630,1180},
    {40000,-1800,250,1450,1250},
}
-- Distance from bank, fraction of the local relief, base elevation.
local bands={{-49500,.88,170},{-29400,.48,90},{-23100,.78,80},
    {-17800,.37,55},{-13700,.74,10},{-11100,.28,21},{-7950,.51,28},
    {-4550,.19,16},{-2180,.06,10},{-760,0,9},{-135,0,6},{-1,0,0},
    {1,0,0},{135,0,6},{780,0,9},{2060,.05,10},{4380,.18,20},
    {7580,.41,30},{11100,.29,8},{15500,.83,51},{20100,.54,69},
    {27200,.80,104},{43500,1,200}}
local function rgb(r,g,b) return Colour(r,g,b,255) end
local snow={rgb(128,122,135),rgb(148,137,144),rgb(136,130,138),rgb(121,117,128),rgb(134,130,142)}
local shade={rgb(66,67,87),rgb(71,71,89),rgb(91,88,103),rgb(81,79,95)}
local bank,road=rgb(81,75,88),rgb(84,76,85)
local shimmer={}
for i=0,24 do shimmer[i]=rgb(40+i*5,43+i*4,58+i*3) end
local windows,bridge=rgb(69,68,83),rgb(71,74,87)
local cols,tiles={},{}
local function storey(i,j)
    local s,b=sections[i],bands[j]
    local slope=s[b[1]<0 and 4 or 5]
    local weight=b[2]*(.88+.22*math.sin(i*3.17+j*2.42))
    local offset=b[1]+(b[1]<0 and -s[3] or s[3])
    return {x=s[1],z=s[2]+offset,y=weight*slope+b[3]}
end
for i=1,#sections do
    local col={}
    for j=1,#bands do col[j]=storey(i,j) end
    cols[i]=col
end
-- A tile is split on b-c for rendering and all collision/height queries.
-- Neighbouring samples on a sight line usually occupy the same quad.
-- Resolve x through a coarse table (bins are narrower than any section);
-- verify the sloping bank limits exactly, including on shared edges.
local columnFor={}
local lastBand=1
local rightmost,topmost=#cols-1,#bands-1
do
    local col=1
    for n=floor(sections[1][1]/512),floor(sections[#cols][1]/512) do
        if col<rightmost and n*512>=sections[col+1][1] then col=col+1 end
        columnFor[n]=col
    end
end
local function tile(x,z)
    local lo=columnFor[floor(x/512)] or (x<0 and 1 or rightmost)
    if lo<rightmost and x>=sections[lo+1][1] then lo=lo+1 end
    local l,r=cols[lo],cols[lo+1]
    local u=(x-l[1].x)/(r[1].x-l[1].x)
    local i=lastBand
    local a,b,c,d=l[i],r[i],l[i+1],r[i+1]
    if (i==1 or z>=a.z+(b.z-a.z)*u) and (i==topmost or z<c.z+(d.z-c.z)*u) then
        return a,b,c,d,u,i
    end
    local j
    i,j=1,#bands
    while j-i>1 do
        local m=floor((j+i)*.5)
        if z<l[m].z+(r[m].z-l[m].z)*u then j=m else i=m end
    end
    lastBand=i
    return l[i],r[i],l[j],r[j],u,i
end
function P.height(x,z)
    local a,b,c,d,u=tile(x,z)
    local mid=b.z*u+c.z*(1-u)
    if z<mid then
        return a.y+(b.y-a.y)*u+(c.y-a.y)*(z-a.z-(b.z-a.z)*u)/(c.z-a.z)
    end
    return c.y+(d.y-c.y)*u+(d.y-b.y)*(z-c.z-(d.z-c.z)*u)/(d.z-b.z)
end
function P.isLand(x,z)
    local _,_,_,_,_,j=tile(x,z)
    return j~=12
end
local function footprint(a,b,c,d)
    return {a.x,a.z,b.x,b.z,d.x,d.z,c.x,c.z}
end
local function seed(i,j) return (i*311+j*79+i*j*37)%101 end
for i=1,#sections-1 do
    for j=1,#bands-1 do
        local a,b,c,d=cols[i][j],cols[i+1][j],cols[i][j+1],cols[i+1][j+1]
        local s=seed(i,j)
        local x,z=(a.x+d.x)*.5,(a.z+b.z+c.z+d.z)*.25
        local r=(b.x-a.x)*.5+max(abs(a.z-z),abs(b.z-z),abs(c.z-z),abs(d.z-z))
        local f={a=a,b=b,c=c,d=d,x=x,z=z,r=r,top=max(a.y,b.y,c.y,d.y),seed=s}
        local palette
        if j==12 then f.water=true
        elseif j==11 or j==13 then palette={bank}
        elseif f.top>380 or a.y-b.y>100 then palette=shade
        else palette=snow end
        if palette then
            f.tint=palette[1+s%#palette]
            f.alt=palette[1+(s+1)%#palette]
        end
        tiles[#tiles+1]=f
    end
end

local routes={
    {{-8100,-13400},{-4420,-7530},{-2250,-3570},{-1950,1530},{-1700,4750},{-1700,7020},{-3830,12500}},
    {{4300,-11350},{2400,-5800},{2620,-1100},{3420,610},{3420,2460},{8200,6460}},
    {{-11400,3350},{-5300,4910},{-1700,4750},{600,3440},{1990,1290},{3420,610},{10200,230}},
}
local crossings={{-1700,5670,345},{3420,1410,360}}
P.crossings=crossings
local roads={}
for _,route in ipairs(routes) do
    for i=2,#route do
        local a,b=route[i-1],route[i]
        local x,z=a[1],a[2]
        local n=math.ceil(max(abs(x-b[1]),abs(z-b[2]))/320)
        for j=1,n do
            local u,v=a[1]+(b[1]-a[1])*j/n,a[2]+(b[2]-a[2])*j/n
            if P.isLand((x+u)*.5,(z+v)*.5) then
                roads[#roads+1]={x,P.height(x,z)+.7,z,u,P.height(u,v)+.7,v}
            end
            x,z=u,v
        end
    end
end

function P.chart(add)
    local half=30000
    add("land",{-half,-half,half,-half,half,half,-half,half})
    for _,f in ipairs(tiles) do
        if f.water then add("water",footprint(f.a,f.b,f.c,f.d))
        end
    end
    for _,route in ipairs(routes) do
        for i=2,#route do
            local a,b=route[i-1],route[i]
            local x,z,u,v=a[1],a[2],b[1],b[2]
            local k=24/sqrt((v-z)^2+(u-x)^2)
            local dx,dz=(v-z)*k,(x-u)*k
            add("road",{x-dx,z-dz,x+dx,z+dz,u+dx,v+dz,u-dx,v-dz})
        end
    end
    for _,v in ipairs(crossings) do
        local x,z,r=v[1],v[2],v[3]
        add("bridge",{x-33,z-r,x+33,z-r,x+33,z+r,x-33,z+r})
    end
end

-- Long sight lines need not test every 16 m in empty air. The maximum
-- gradient in this grid is below one. Never overstep an approaching
-- ridge or either 12 m bridge deck. Keep short sweeps at full precision.
local function surface(x,z,r)
    local y=P.height(x,z)
    if y<12 then
        for _,v in ipairs(crossings) do
            if abs(x-v[1])<19+r and abs(z-v[2])<v[3]+r then return 12 end
        end
    end
    return y
end
function P.surface(x,z) return surface(x,z,0) end
local function trace(x,y,z,dx,dy,dz,r)
    if min(y,y+dy)>1900+r then return 1 end
    local last=y-r-surface(x,z,r)
    if last<=0 then return 0,"hill" end
    local span=max(abs(dx),abs(dz),.01)
    local bound=1.6*span+max(0,-dy)
    local at=0
    while at<1 do
        local t=min(1,at+max(16/span,(last-12)/bound))
        local h=surface(x+t*dx,z+t*dz,r)
        local gap=y+t*dy-r-h
        if gap<=0 then return at+(t-at)*last/(last-gap),h>0 and "hill" or "ground" end
        at,last=t,gap
    end
    return 1
end
function P.shot(x,y,z,dx,dy,dz)
    return (trace(x,y,z,dx,dy,dz,.12))
end
function P.arm(p,x,y,z)
    local t=trace(p.x,p.y,p.z,x,y,z,.45)
    return t<1 and max(0,t-.03) or 1
end
function P.step(p,k,dt)
    -- After MISSION COMPLETE the last calls must survive a low pass or
    -- a boundary crossing. Keep flying just above the surface until then.
    local f=p.weapons and p.weapons.finale
    if f and f.phase=="egress" then
        F.step(p,k,dt)
        p.x,p.z=max(-limit,min(limit,p.x)),max(-limit,min(limit,p.z))
        p.y=max(p.y,P.surface(p.x,p.z)+12)
        return false
    end
    if P.clearance(p.x,p.z)<0 then return true end
    local margin=20+p.speed*F.speedScale*dt
    if p.y>max(12,P.height(p.x,p.z))+margin then
        F.step(p,k,dt)
    elseif AC6Islands.sweep(p,k,dt,trace,P.reset) then return true end
    return P.clearance(p.x,p.z)<0
end

local dawn={sky={},zenith=rgb(49,53,75),below=rgb(107,111,130)}
P.dawn=dawn
for i=0,127 do dawn.sky[i]=D.texture("bay/sipli/air"..i) end
local sun=D.texture("bay/sipli/sun")
local glare=Colour(255,223,186,226)
local haze={rgb(59,60,79),rgb(64,62,81),rgb(70,67,85)}
local visible={}
local function order(a,b) return a.distance>b.distance end
local function inView(p,x,y,z,r)
    local dx,dy,dz=x-p.x,y-p.y,z-p.z
    local dep=dx*p.fx+dy*p.fy+dz*p.fz
    return dep+r>0
        and abs(dx*p.rx+dy*p.ry+dz*p.rz)<dep*D.cx/D.focal+r*1.7
        and abs(dx*p.ux+dy*p.uy+dz*p.uz)<dep*D.cy/D.focal+r*1.6
end
local function drawPatch(q,ink,a,b,c,d)
    q(ink,a.x,a.y,a.z,b.x,b.y,b.z,c.x,c.y,c.z,d.x,d.y,d.z)
end
local function ground(p,q,line,tri)
    local count=0
    for _,f in ipairs(tiles) do
        local x,z=f.x-p.x,f.z-p.z
        local dist=x*x+z*z
        if dist<(28500+f.r)^2 and inView(p,f.x,f.top*.5,f.z,f.r+f.top*.5) then
            f.distance=dist
            count=count+1 visible[count]=f
        end
    end
    for i=#visible,count+1,-1 do visible[i]=nil end
    table.sort(visible,order)
    local dawnLight=min(1,max(0,(.968*p.fx-.25*p.fz-.37)*1.65))
    local river=shimmer[floor(24*dawnLight^2+.5)]
    for i=1,count do
        local f=visible[i]
        local d=f.distance
        local a,b,c,e=f.a,f.b,f.c,f.d
        if f.water then
            drawPatch(q,river,a,b,e,c)
        elseif d>12500^2 then
            drawPatch(q,haze[1+f.seed%3],a,b,e,c)
        else
            tri(f.tint,a.x,a.y,a.z,b.x,b.y,b.z,c.x,c.y,c.z)
            tri(f.alt,c.x,c.y,c.z,b.x,b.y,b.z,e.x,e.y,e.z)
        end
    end
    D.landBand("sipliSnow")
    for _,v in ipairs(roads) do
        if (v[1]-p.x)^2+(v[3]-p.z)^2<5600^2 and inView(p,v[1],v[2],v[3],420) then
            line(v[1],v[2],v[3],v[4],v[5],v[6],15,road)
        end
    end
    for _,v in ipairs(crossings) do
        local x,z,r=v[1],v[2],v[3]
        if inView(p,x,12,z,r) then
            local a,b=z-r,z+r
            q(bridge,x-19,12,a,x+19,12,a,x+19,12,b,x-19,12,b)
            line(x,13,a,x,13,b,21,road)
            if (x-p.x)^2+(z-p.z)^2<4600^2 then
                for j=-2,2 do
                    local u=z+j*95
                    q(windows,x-16,0,u,x+16,0,u,x+16,12,u,x-16,12,u)
                end
                for j=-1,1,2 do
                    line(x+18*j,14,a,x+18*j,14,b,2,bridge)
                end
            end
        end
    end
    D.landBand("sipliRoads")
end
function P.draw(p,low)
    if D.landCached(p,low,nil,P) then return end
    local q,line,stamp,tri=D.landView(p)
    D.horizon(p,dawn)
    -- The winter sun stays east-southeast as the camera rolls.
    stamp(sun,p.x+38700,p.y+4400,p.z-10000,39300,39300,glare)
    C.prepare(p,low,"sipli")
    C.untilRange(3550)
    D.landBand("sky")
    D.beginGround()
    local far=84000
    q(haze[2],-far,0,-far,far,0,-far,far,0,far,-far,0,far)
    ground(p,q,line,tri)
    D.endGround()
    C.untilRange(0)
    C.haze()
    D.landDone()
end
AC6Sipli=P
