-- M01 radar, 607 x 554. The inner green rectangle is the operational area.
-- The bridge spans the estuary at row 265, from column 237 to 275.
local R={}
local abs,min,max,floor,sqrt=math.abs,math.min,math.max,math.floor,math.sqrt
R.bridgeLength=7600
local unit=R.bridgeLength/38
local function east(u) return (u-237)*unit end
local function north(v) return (265-v)*unit end
function R.fromRadar(u,v) return east(u),north(v) end
function R.toRadar(x,z) return 237+x/unit,265-z/unit end
-- The 516px opening radar crop starts at (0,5), whereas the terrain
-- capture starts at (5,3). All overview positions below are border-relative.
local map={size=516,left=5,top=3,areaMin=126,areaMax=457}
R.overview=map
function R.fromOverview(u,v) return R.fromRadar(u+map.left,v+map.top) end
map.x,map.z=R.fromOverview(map.size/2,map.size/2)
map.span=map.size*unit
local b={}
b.west,b.north=R.fromOverview(map.areaMin,map.areaMin)
b.east,b.south=R.fromOverview(map.areaMax,map.areaMax)
R.bounds=b
-- The withdrawal expands the playable rectangle for this sortie only.
-- Collision, radar range and chart projection share these exact limits.
function R.limits(finale)
    return finale and finale.westLimit or b.west,b.east,b.south,finale and finale.northLimit or b.north
end
function R.clearance(x,z,finale)
    local west,east,south,north=R.limits(finale)
    return min(x-west,east-x,z-south,north-z)
end
function R.inside(x,z,finale)
    return R.clearance(x,z,finale)>=0
end

local function rgb(r,g,b) return Colour(r,g,b,255) end
local forest=rgb(54,82,76)
local plain=rgb(78,103,86)
local marsh=rgb(61,92,83)
local suburb=rgb(96,113,113)
local sand=rgb(181,177,146)
local highway=rgb(140,151,143)
local block=rgb(124,139,138)
local farm={rgb(97,120,90),rgb(118,131,99),rgb(87,111,85),rgb(113,123,88)}
-- Sampled shoreline, ordered west to east. Each coordinate pair is a
-- map pixel, not a resized texture. Rows 230..265 return into the bay.
-- Retain each resolved land/water transition in the reference columns.
-- Only the camera LOD below is allowed to decimate these vertices.
local west={-60,286,7,285.5,10,285.5,11,284.5,13,284.5,16,282.5,19,282.5,20,281.5,
    35,281.5,38,279.5,40,279.5,41,278.5,46,278.5,47,277.5,53,277.5,
    54,278.5,62,278.5,63,279.5,66,279.5,67,278.5,71,278.5,72,277.5,
    80,277.5,85,274.5,91,274.5,92,275.5,97,275.5,98,276.5,102,276.5,
    103,275.5,106,275.5,107,274.5,112,274.5,115,276.5,119,276.5,120,277.5,
    125,277.5,126,278.5,129,278.5,132,279.5,133,278.5,134,279.5,141,279.5,
    142,280.5,153,280.5,158,283.5,175,283.5,176,284.5,183,284.5,184,283.5,
    186,283.5,191,279.5,197,279.5,198,278.5,200,278.5,202,276.5,203,276.5,
    206,273.5,211,273.5,216,270.5,224,270.5,227,267.5,230,267.5,233,265.5,
    236,265.5,237,265}
local eastern={275,265,277,269,279,275,281,277.5,283,276,286,277,287,285,
    289,289,294,288.5,295,287.5,303,287.5,304,286.5,319,285.5,320,284.5,322,284.5,
    323,283.5,328,282.5,331,280.5,335,280.5,336,279.5,341,279.5,342,278.5,
    344,278.5,345,277.5,352,277.5,353,278.5,362,279.5,365,277.5,370,277.5,
    371,276.5,375,276.5,376,277.5,379,277.5,382,279.5,387,279.5,388,280.5,
    395,280.5,396,281.5,411,281.5,412,280.5,417,280.5,418,281.5,429,281.5,
    430,280.5,432,280.5,433,279.5,434,279.5,435,278.5,437,278.5,438,277.5,
    442,277.5,443,278.5,448,278.5,449,279.5,457,279.5,458,278.5,460,278.5,
    461,279.5,464,277.5,475,277.5,476,278.5,478,278.5,479,279.5,492,279.5,
    493,278.5,499,278.5,500,279.5,504,279.5,505,280.5,517,280.5,518,281.5,
    519,281.5,635,282}
-- Vertical samples: row, west bank, east bank. The white player arrow
-- and green border interrupt the chart; interpolate through those pixels.
local inlet={230,249,254,234,246,256,238,241,265,242,238,268,245,238,272,
  252,238,272,258,243,272,262,242,273,265,237,275}
local function river(rows)
    local result={}
    for i=#rows-2,1,-3 do
        result[#result+1]=east(rows[i+1])
        result[#result+1]=north(rows[i])
        result[#result+1]=rows[i+2]*unit
    end
    return result
end
local channels={
    river({-45,-6,2,5,24,2,13,47,1.7,25,61,2,45,76,2,61,98,2.2,77,121,2,
       105,140,1.8,109,149,2,117,153,2,129,163,2,149,176,2,161,181,2,
       165,185,2.5,177,207,2.5,185,215,2.3,193,230,2.4,201,236,2.5,
       209,246,2.3,225,249,2.9,230,251.5,5}),
    river({-45,346,2,5,327,1.8,21,322,2,33,318,2,61,316,2.2,77,318,2,
       93,317,1.9,113,311,2.3,129,315,2.1,153,318,2.3,169,315,2.4,181,317,2.3,
       197,318,2.3,205,312,3,217,297,3,225,293,3,237,288,4,249,287,6,
       256,288.5,5,265,292,4,274,286,4,279,284,5})
}
local function interp(points,x,step,column)
    for i=1,#points-step,step do
        if x<=points[i+step] then
            local t=(x-points[i])/(points[i+step]-points[i])
            return points[i+column]+t*(points[i+step+column]-points[i+column])
        end
    end
    return points[#points-step+1+column]
end
function R.mainland(x,z)
    local u,v=R.toRadar(x,z)
    if u<=237 then
        if v>interp(west,u,2,1) then return false end
    elseif u>=275 then
        if v>interp(eastern,u,2,1) then return false end
    elseif v>=230 and (v>265 or
        (u>interp(inlet,v,3,1) and u<interp(inlet,v,3,2))) then return false end
    for _,path in ipairs(channels) do
        if z>=path[2] and z<=path[#path-1] then
            for i=4,#path,3 do
                if z<=path[i+1] then
                    local t=(z-path[i-2])/(path[i+1]-path[i-2])
                    local centre=path[i-3]+(path[i]-path[i-3])*t
                    if abs(x-centre)<.5*(path[i-1]+(path[i+2]-path[i-1])*t) then return false end
                    break
                end
            end
        end
    end
    return true
end
local function coast(p,points,quad,full,low)
    local i=1
    while i<#points-1 do
        local j=i+2
        local x,z=east(points[i]),north(points[i+1])
        -- Merge only far-away coastal samples. Keep both bridge landfalls.
        if not full then
            local range=math.sqrt((x-p.x)^2+(z-p.z)^2+p.y^2)
            local reach=range*(low and .92 or .65)
            local step=range>(low and 3300 or 4200) and reach or (range>1800 and 1200 or 0)
            while j<#points-1 and east(points[j+2])-x<step do
                local nextX=east(points[j+2])
                -- Never skip a near landing or a vertex beside the aircraft.
                if abs(nextX-p.x)<1500 and p.y<2100 and abs(p.z)<4200 then break end
                j=j+2
            end
        end
        local u,v=east(points[j]),north(points[j+1])
        local col=(u< -7200 or x>13600) and plain or suburb
        quad(col,x,0,z,u,0,v,u,0,7000,x,0,7000)
        i=j
    end
end
function R.land(p,low,quad,line,full)
    quad(forest,-59400,0,7000,79600,0,7000,79600,0,77000,-59400,0,77000)
    coast(p,west,quad,full,low)
    coast(p,eastern,quad,full,low)
    for side=1,2 do
        local edge=side==1 and 0 or R.bridgeLength
        local j=1
        while j<#inlet-2 do
            local a,b=north(inlet[j]),east(inlet[j+side])
            local d2=(p.x-b)^2+(p.z-a)^2+p.y^2
            local jump=3
            if not full then
                if d2>(low and 6000 or 6800)^2 then jump=12
                elseif d2>(low and 3000 or 3800)^2 then jump=6 end
            end
            j=min(#inlet-2,j+jump)
            local d,e=north(inlet[j]),east(inlet[j+side])
            quad(suburb,edge,0,a,b,0,a,e,0,d,edge,0,d)
        end
    end
end
-- Convex raised ridges. Each lateral plane also clips swept probes and shots.
local peaks={}
local shade={rgb(65,92,85),rgb(75,103,94),rgb(85,113,98),rgb(91,117,102),
             rgb(80,105,94),rgb(67,97,89)}
local crest=rgb(101,125,110)
local function hill(x,z,w,d,h)
    local a={x=x,z=z,w=w,d=d,h=h,planes={}}
    local v={-w,-.17*d,-.51*w,-d,.57*w,-.76*d,w,.16*d,.32*w,d,-.73*w,.62*d}
    for i=1,12,2 do
        local j=(i+1)%12+1
        local u,v0,q,t=v[i],v[i+1],v[j],v[j+1]
        local nx,nz=t-v0,u-q
        local s=1/(nx*u+nz*v0)
        a.planes[#a.planes+1]={nx*s,nz*s,u,v0,q,t}
    end
    peaks[#peaks+1]=a
end
hill(-15400,7520,4330,2530,470)
hill(-7760,10100,3060,2060,389)
hill(4880,13400,3140,1940,564)
hill(9300,17400,4120,2440,710)
hill(-18100,16300,4140,3420,851)
hill(-5100,23800,5330,3090,770)
hill(3450,27400,5470,3110,1130)
hill(21600,8600,4240,2380,552)
hill(33000,11300,5280,3410,785)
hill(40700,6600,2430,2180,482)
hill(21300,22900,3900,2780,956)
hill(29100,19100,3320,2530,681)
hill(39000,24900,5980,4420,1090)
R.ceiling=1130
function R.nearHill(p)
    if p.z<4800 or p.y>R.ceiling+20 then return false end
    for _,a in ipairs(peaks) do
        if p.y<a.h+20 and abs(p.x-a.x)<a.w+25 and abs(p.z-a.z)<a.d+25 then return true end
    end
    return false
end
function R.trace(x,y,z,dx,dy,dz,r,limit)
    if max(z,z+dz)<4800 or min(y,y+dy)>R.ceiling+r then return limit end
    for _,a in ipairs(peaks) do
        local u,v=x-a.x,z-a.z
        if min(y,y+dy)<=a.h+r and abs(u+dx*.5)<a.w+abs(dx)*.5+r and abs(v+dz*.5)<a.d+abs(dz)*.5+r then
            local lo,hi=0,limit
            local h=y-r-a.h
            if dy<0 then lo=max(lo,-h/dy)
            elseif dy>0 then hi=min(hi,-h/dy)
            elseif h>0 then hi=-1 end
            for _,e in ipairs(a.planes) do
                local slope=.76/a.h
                local f=e[1]*u+e[2]*v+slope*(y-r)-1
                local g=e[1]*dx+e[2]*dz+slope*dy
                if g<0 then lo=max(lo,-f/g)
                elseif g>0 then hi=min(hi,-f/g)
                elseif f>0 then hi=-1 end
                if lo>hi then break end
            end
            if lo<=hi then limit=lo end
        end
    end
    return limit
end

local function drawHill(p,a,quad,simple)
    local x,z=a.x,a.z
    local h=a.h
    for i,e in ipairs(a.planes) do
        if e[1]*(p.x-x)+e[2]*(p.z-z)+p.y*.76/h>1 then
            local u,v,q,t=e[3],e[4],e[5],e[6]
            if simple then
                quad(shade[i],x+u,0,z+v,x+q,0,z+t,x,h,z,x,h,z)
            else
                quad(shade[i],x+u,0,z+v,x+q,0,z+t,x+q*.24,h,z+t*.24,x+u*.24,h,z+v*.24)
            end
        end
    end
    if not simple and p.y>h then
        local e=a.planes
        for i=1,3,2 do
            local f,g,j,k=e[1],e[i+1],e[i+2],e[i+3]
            quad(crest,x+f[3]*.24,h,z+f[4]*.24,x+g[3]*.24,h,z+g[4]*.24,
                x+j[3]*.24,h,z+j[4]*.24,x+k[3]*.24,h,z+k[4]*.24)
        end
    end
end

-- Fixed rural land parcels and small towns, sampled in a local window.
-- This pass is independent of the render tick and never tiles the sea.
local function parcels(p,low,quad,line)
    local cell=3200
    local gx,gz=floor(p.x/cell),floor(p.z/cell)
    local radius=low and 1 or 2
    for j=max(0,gz-radius),gz+radius do
        for i=gx-radius,gx+radius do
            local seed=(i*73+j*113+i*j*19)%251
            local x,z=i*cell+1440+seed*1.3,j*cell+1550
            local dx,dz=x-p.x,z-p.z
            local nearby=dx*dx+dz*dz<(low and 4300 or 6500)^2
            if nearby and (z>6200 or x< -7500 or x>13600)
                and dx*p.fx+dz*p.fz-p.y*p.fy> -1850 then
                local w,d=845+seed*1.9,720+(seed*9)%510
                local town=(i+j*3)%5==0
                local col=town and suburb or (seed%3==0 and marsh or farm[seed%4+1])
                quad(col,x-w,0,z-d,x+w,0,z-d+105,x+w+128,0,z+d,x-w+128,0,z+d-105)
                line(x-w,0,z-d,x+w,0,z-d+105,17,highway)
                if not low and dx*dx+dz*dz<3600^2 then
                    for row=-2,2 do
                        local k=z+row*d*.31
                        line(x-w+128,0,k,x+w-20,0,k+105,town and 100 or 45,
                            town and block or farm[(seed+row)%4+1])
                    end
                    if town then
                        for n=-2,2 do
                            local u=x+n*w*.31
                            line(u,0,z-d,u+128,0,z+d,21,highway)
                        end
                    end
                end
            end
        end
    end
end

-- At altitude keep the road network, including the two approaches to
-- the existing bridge. River surfaces mask these lines except at crossings.
local spine={
    {-24900,400,-13750,580,-5300,-530,-2450,-540,-410,64,-85,0},
    {-17000,4150,-8600,3080,-4650,2200,-2360,1580,-1270,1120,-410,64},
    {-5100,-1230,-2440,-650,-160,20},
    {-3090,-990,-2210,4010,-4050,8400,-3340,13300},
    {-17600,4550,-7900,4900,-1100,5000,1600,7950,7150,7620,11500,3860,24400,2110,40200,1480},
    {7670,0,8600,0,10000,-450,11800,-240,20100,1100,34100,192,46400,1510},
    {8020,-1420,8040,1890,7150,4370,6750,7870,8950,12500},
    {11120,-1610,11500,3860,13050,8860,16950,11700},
}
local highwayTint=Colour(171,182,172,174)
local localTint=Colour(140,153,148,95)
local function network(p,low,line)
    if p.y<900 and p.z<2600 and p.x> -6200 and p.x<11500 then return end
    for i,path in ipairs(spine) do
        if not low or i==2 or i==5 or i==6 then
            for j=3,#path,2 do
                local x,z,u,v=path[j-2],path[j-1],path[j],path[j+1]
                if abs(p.x-(u+x)*.5)<16200 and abs(p.z-(v+z)*.5)<14600 then
                    line(x,0,z,u,0,v,26,highwayTint)
                end
            end
        end
    end
end
local function waterfront(p,low,quad,line)
    -- Neighbourhoods flanking the widened west inlet. The east-side
    -- industrial district ends before the second channel.
    for i=-1,1,2 do
        local x=i<0 and -1560 or 8760
        local dist=(x-p.x)^2+(6020-p.z)^2
        if dist<(low and 5200 or 8500)^2 then
            local a,b=x-1280,x+1280
            quad(suburb,a,0,4820,b,0,4700,b-110,0,6890,a+220,0,6550)
            line(a,0,5400,b,0,5240,32,highway)
            line(x+490,0,4620,x+250,0,7120,27,highway)
            if dist<4800^2 and not low then
                for j=-4,4 do
                    local u=x+242*j
                    line(u,0,5400,u-75,0,6430,14,localTint)
                end
                for j=1,4 do
                    local v=5300+j*262
                    line(a+190,0,v,b-140,0,v+50,13,localTint)
                end
            end
        end
    end
end
-- Only test the river bends in the local water pass. The perpendicular
-- distance, rather than the map's horizontal width, limits each wave.
local bends,nearby={},{}
for _,path in ipairs(channels) do
    for i=4,#path,3 do
        local x,z,w=path[i-3],path[i-2],path[i-1]*.5
        local u,v,d=path[i],path[i+1],path[i+2]*.5
        local l,r=(u-d-x+w)/(v-z),(u+d-x-w)/(v-z)
        local kl,kr=1/sqrt(1+l*l),1/sqrt(1+r*r)
        local b={x=x,z=z,w=w,u=u,v=v,d=d,left=l,right=r,kl=kl,kr=kr}
        bends[#bends+1]=b
        -- A narrow tributary may fall between every ocean-grid sample.
        -- Fill along the channel at fixed, bank-relative world positions.
        local span=sqrt((u-x)^2+(v-z)^2)
        local count=math.ceil(span/(.44*(w+d)*min(kl,kr)))
        for j=1,count do
            local t=(j-.5)/count
            b[j]={x+(u-x)*t,z+(v-z)*t,(w+(d-w)*t)*min(kl,kr),2+(i+j)%2}
        end
    end
end
local function clearance(x,z)
    for i=1,#nearby do
        local b=nearby[i]
        if z>=b.z and z<=b.v then
            local a=x-b.x-b.left*(z-b.z)+b.w
            local c=b.x+b.w+b.right*(z-b.z)-x
            if a>0 and c>0 then return min(a*b.kl,c*b.kr) end
        end
    end
    return 0
end
local function bank(x,z,r) return clearance(x,z)<r end
function R.detail(p,low,quad,line)
    local outer=p.z>2800 or p.x< -4200 or p.x>9200 or p.y>1800
    if outer then parcels(p,low or p.y>8700,quad,line) end
    if p.z>2200 then waterfront(p,low,quad,line) end
    network(p,low,line)
    local count=0
    local reach=max(low and 3800 or 5400,min(48000,p.y*(low and 1.05 or 3.8)))
    local waveReach=min(4900,max(620,p.y*4.1))
    for _,bend in ipairs(bends) do
        local x,z,w=bend.x,bend.z,bend.w
        local u,v,d=bend.u,bend.v,bend.d
        local dx,dz=(x+u)*.5-p.x,(z+v)*.5-p.z
        local range=dx*dx+dz*dz
        local water=AC6Draw.waterTint(p,dx,dz,range<reach*reach)
        if range<reach*reach then
            if range<2300^2 and not low then
                line(x-w,0,z,u-d,0,v,18,sand)
                line(x+w,0,z,u+d,0,v,18,sand)
            end
            quad(water,x-w,0,z,x+w,0,z,u+d,0,v,u-d,0,v)
            if p.y<4200 and p.z>=z-waveReach and p.z<=v+waveReach
                    and p.x>=min(x-w,u-d)-waveReach and p.x<=max(x+w,u+d)+waveReach then
                count=count+1
                nearby[count]=bend
            end
        elseif p.y>240 and range<45000^2 then
            local nz=v-z
            local t=abs(nz*p.fx-(u-x)*p.fz)
            local width=(w+d)*min(1,p.y/sqrt(range)*nz/max(1,t))
            if width>sqrt(range)*.0009 then line(x,0,z,u,0,v,width,water) end
        end
    end
    for i=#nearby,count+1,-1 do nearby[i]=nil end
    if count>0 then AC6Draw.riverSurface(p,low,clearance,bank,nearby) end
    -- Crossings use the same banks as the waterways.
    if p.x>3100 and p.x<16000 and p.z<6400 then
        line(10100,1,-450,11500,1,-450,38,highway)
        line(9400,1,1800,11000,1,1800,33,highway)
    end
    local radius=max(outer and 14500 or 9600,p.y*2)
    if not low and p.y>1800 and p.z<0 then radius=max(21500,radius) end
    for _,a in ipairs(peaks) do
        local x,z=a.x-p.x,a.z-p.z
        local f=x*p.fx+z*p.fz-p.y*p.fy
        if f> -a.w and abs(x*p.rx+z*p.rz-p.y*p.ry)<f*1.3+a.w*2
            and x*x+z*z<radius^2 then
            drawHill(p,a,quad,p.y>(low and 3200 or 6600))
        end
    end
end
-- Called by the offline radar baker, never by the per-frame renderer.
function R.chart(paint)
    local function land(col,x,_,z,u,_,v,a,_,b,c,_,d)
        paint("land",{x,z,u,v,a,b,c,d})
    end
    R.land({x=0,y=9000,z=0},false,land,function() end,true)
    for _,a in ipairs(peaks) do
        local outline={}
        for _,e in ipairs(a.planes) do
            outline[#outline+1]=a.x+e[3]
            outline[#outline+1]=a.z+e[4]
        end
        paint("hill",outline)
    end
    for _,path in ipairs(channels) do
        for i=4,#path,3 do
            local x,z,w=path[i-3],path[i-2],path[i-1]*.5
            local u,v,d=path[i],path[i+1],path[i+2]*.5
            paint("water",{x-w,z,x+w,z,u+d,v,u-d,v})
        end
    end
end
AC6Region=R
