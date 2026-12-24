-- Vitoze / Brillante valley. North is +Z. See brillante.lua for the survey grid.
local G=AC6Brillante
local D,F,C,A=AC6Draw,AC6Flight,AC6Clouds,AC6Airfield
local min,max,abs,floor=math.min,math.max,math.abs,math.floor
-- The 516 px overview is 3.125 times wider than the tactical chart.
-- Keep the runway at (280,406) and the 400 px playable square centred.
local step=G.scale*3.125
local V={minutes=20,overview={x=-22*step,z=148*step,span=516*step}}
local b={west=-222*step,east=178*step,south=-52*step,north=348*step}
V.bounds=b
function V.limits() return b.west,b.east,b.south,b.north end
function V.clearance(x,z) return min(x-b.west,b.east-x,z-b.south,b.north-z) end
local function rgb(r,g,b) return Colour(r,g,b,255) end
local field,meadow,pasture=rgb(81,98,77),rgb(103,114,83),rgb(85,100,72)
local river,bank,road=rgb(50,77,86),rgb(109,113,94),rgb(132,138,128)
local spruce,fir=rgb(32,58,50),rgb(43,69,58)
local cloud=Colour(146,165,167,163)
local woods={rgb(50,76,64),rgb(56,83,68),rgb(63,87,69),rgb(68,89,70)}
local crags={rgb(77,97,92),rgb(89,106,97),rgb(95,109,101),rgb(80,100,93)}
local far={rgb(97,119,121),rgb(107,128,130),rgb(114,134,134),rgb(124,141,142)}
-- Profiles follow the bends of the tributary, in the calibrated tactical
-- chart. Each row goes west to east. A number in place of a pair denotes
-- an actual ESM summit. Intermediate passes keep neighbouring tops distinct.
local sections={
    -- chart v, river u, western hills, eastern hills
    {1060,284,{-125,950},{90,640},{186,390}, {385,520},{541,620},{672,840},{790,910}},
    {780,286, {-120,860},{110,480},{216,190},{401,275},{485,470},{590,590},{870,740}},
    {660,285, {-95,490},{46,320},{167,110},  {395,0},{480,145},{627,390},{820,515}},
    {575,298, {-120,0},{100,0},{200,0},      {402,0},{472,0},{651,0},{880,0}},
    {539,317, {-98,0},{124,0},{229,0},       {380,0},{492,0},{604,0},{770,0}},
    {495,288, {-90,510},{68,220},{180,117},  1,{432,158},{612,300},{780,631}},
    {457,233, {-131,620},{45,337},{163,178}, {314,143},{387,88},{518,274},{721,724}},
    {427,228, {-119,740},{60,472},{151,247}, 2,{414,153},{511,350},{746,640}},
    {397,244, {-151,968},{42,235},{168,188}, {302,192},{401,231},{554,470},{763,840}},
    {373,257, {-143,851},{76,248},3,         {308,95},{419,220},{541,390},{779,920}},
    {334,223, {-176,1120},{74,280},{160,168},{283,183},{402,305},{573,531},{804,1160}},
    {292,222, {-123,892},{55,217},4,         {285,184},{382,290},{542,439},{748,908}},
    {265,220, {-131,1124},{43,351},{159,242},5,{372,216},{524,545},{742,1140}},
    {225,230, {-144,883},{27,305},{176,154}, {266,152},{377,282},{547,428},{796,937}},
    {183,233, {-110,935},{32,264},6,         7,{398,197},{540,428},{721,876}},
    {131,217, {-129,1172},{8,597},{152,240}, {284,180},{355,250},{478,345},{756,931}},
    {93,193,  {-96,371},{18,281},{135,134},  {248,116},{300,230},{387,197},{517,319}},
    {47,116,  {-160,303},8,{64,183},         9,{228,142},10,{380,212},11},
    {12,128,  {-133,390},{-6,283},{68,145},  {182,176},{271,147},{333,194},{400,152},{498,304}},
    {-9,152,  {-135,784},{6,342},{93,139},   12,{266,244},{320,295},{388,227},{535,340}},
    {-80,146, {-147,910},{-17,670},{84,255}, {208,207},{291,367},{411,444},{596,738}},
    {-228,108,{-87,876},{-23,450},{51,128},  {244,347},{414,816},{569,689},{773,1240}},
    {-496,172,{-144,1388},{12,819},{97,305}, {292,554},{478,763},{628,972},{817,1180}},
    {-840,88, {-174,1296},{-70,1065},{24,617},{245,640},{416,897},{611,761},{778,1035}},
}
local faces,water={},{}
local rows={}
local function node(x,y,z) return {x=x,y=y,z=z} end
local function facet(a,b,c,seed,crest)
    local h=max(a.y,b.y,c.y)
    if h==0 then return end
    local u,v=b.x-a.x,b.z-a.z
    local s,t=c.x-a.x,c.z-a.z
    local det=u*t-s*v
    local k=((b.y-a.y)*t-(c.y-a.y)*v)/det
    local m=((c.y-a.y)*u-(b.y-a.y)*s)/det
    local tone=seed%4+1
    local f={a=a,b=b,c=c,x=(a.x+b.x+c.x)/3,z=(a.z+b.z+c.z)/3,h=h,
        l=min(a.x,b.x,c.x),r=max(a.x,b.x,c.x),s=min(a.z,b.z,c.z),n=max(a.z,b.z,c.z),
        k=k,m=m,u=t/det,v=-s/det,i=-v/det,j=u/det,
        ink=(h>680 and crags or woods)[tone],fog=far[tone]}
    if crest then
        local light=max(-20,min(20,floor((k-m)*31)))
        f.ink=a.y==b.y and a.y==c.y and pasture or rgb(62+light,87+light,69+light)
        f.crest=crest
    end
    faces[#faces+1]=f
end
-- Cut a level crown into each ridge and break its outer slope at a
-- shoulder. Neighbouring triangles reuse exactly the same edge samples.
local function radial(p,n)
    local dx,dz=n.x-p.x,n.z-p.z
    local d=math.sqrt(dx*dx+dz*dz)
    local inner=min(.14,54/d)
    local outer=min(.56,490/d)
    local fall=min(p.y-n.y,(d*outer-54)*.29)
    local h=p.y-max((p.y-n.y)*outer,fall)
    return node(p.x+dx*inner,p.y,p.z+dz*inner),node(p.x+dx*outer,h,p.z+dz*outer)
end
local function connect(a,b,c,seed)
    if b.summit then a,b,c=b,c,a elseif c.summit then a,b,c=c,a,b end
    if not a.summit then facet(a,b,c,seed) return end
    -- Split obtuse fans along their angular bisector. This leaves at
    -- least the footprint of the concrete pad level in every direction.
    local bx,bz,cx,cz=b.x-a.x,b.z-a.z,c.x-a.x,c.z-a.z
    local db,dc=math.sqrt(bx*bx+bz*bz),math.sqrt(cx*cx+cz*cz)
    if bx*cx+bz*cz<-.15*db*dc then
        local t=db/(db+dc)
        local mid=node(b.x+(c.x-b.x)*t,b.y+(c.y-b.y)*t,b.z+(c.z-b.z)*t)
        connect(a,b,mid,seed)
        connect(a,mid,c,seed+2)
        return
    end
    local l,u=radial(a,b)
    local r,v=radial(a,c)
    facet(a,l,r,seed,a)
    facet(l,u,r,seed+1,a)
    facet(r,u,v,seed+2,a)
    facet(u,b,c,seed+3)
    facet(u,c,v,seed+4)
end

-- River banks and the landing strip stay level. The summit vertices are
-- shared by the visible ridges, the ground traces and the installations.
local function sample(u,v,h)
    local x,z=G.point(u,v)
    return node(x,h,z)
end
local function control(t,v)
    if type(t)=="number" then
        local summit=G.stations[t]
        local p=sample(summit[1],summit[2],summit[3])
        p.summit=t
        return p
    end
    return sample(t[1],v,t[2])
end
for j,r in ipairs(sections) do
    local v,c=r[1],r[2]
    local wall=(v>=539 and v<=575) and 0 or 910+j*211%510
    local row={sample(-1030,v,wall),sample(-382,v,wall*.85),
        control(r[3],v),control(r[4],v),control(r[5],v),
        sample(c-12,v,0),sample(c+12,v,0),control(r[6],v),control(r[7],v)}
    if r[10] then
        row[10],row[11],row[12]=control(r[8],v),control(r[9],v),control(r[10],v)
    else
        local a,b=row[9],control(r[8],v)
        row[10]=node((a.x+b.x)*.5,(a.y+b.y)*(.32+j%3*.09),a.z)
        row[11],row[12]=b,control(r[9],v)
    end
    row[13]=sample(965,v,wall*.36)
    row[14]=sample(1360,v,wall)
    rows[j]=row
    if j>1 then
        local prev=rows[j-1]
        for i=2,#row do
            connect(prev[i-1],prev[i],row[i],i*5+j*7)
            connect(prev[i-1],row[i],row[i-1],i*3+j*5+1)
        end
    end
end
-- One padded neighbourhood per grid cell. Small sweeps, object placement
-- and short sight lines never walk the entire landscape. Long rays still
-- intersect exactly the same triangles in the same order.
local cellSize,pad=G.scale*64,80
local cells,flat={},{}
local function cell(i,j) return i+128*j end
for _,f in ipairs(faces) do
    for i=floor((f.l-pad)/cellSize),floor((f.r+pad)/cellSize) do
        for j=floor((f.s-pad)/cellSize),floor((f.n+pad)/cellSize) do
            local key=cell(i,j)
            local list=cells[key]
            if not list then list={} cells[key]=list end
            list[#list+1]=f
        end
    end
end
local function localFaces(x,z)
    return cells[cell(floor(x/cellSize),floor(z/cellSize))] or flat
end
local function contains(f,x,z)
    if x<f.l or x>f.r or z<f.s or z>f.n then return end
    local a,b=x-f.a.x,z-f.a.z
    local s,t=a*f.u+b*f.v,a*f.i+b*f.j
    if s>=-1e-8 and t>=-1e-8 and s+t<=1.00000001 then
        return f.a.y+a*f.k+b*f.m
    end
end
function V.height(x,z)
    for _,f in ipairs(localFaces(x,z)) do
        local y=contains(f,x,z)
        if y then return max(0,y) end
    end
    return 0
end
local unit=G.scale/32   -- lengths measured on the original 32 m/px terrain grid
local function channel(x,z,u,v,w)
    local length=math.sqrt((u-x)^2+(v-z)^2)
    local a,c=(v-z)*w/length,(x-u)*w/length
    water[#water+1]={x+a,z+c,u+a,v+c,u-a,v-c,x-a,z-c}
end
-- The runway is SOUTH of the confluence. The horizontal channel crosses
-- the chart at v=555, just past the overrun of the north threshold.
local main={{-1020,559},{-380,562},{-116,547},{12,554},{97,560},{175,552},
    {236,562},{278,556},{302,554},{371,564},{467,552},{531,556},{613,545},
    {764,553},{912,567},{1320,552}}
local function join(a,b,w)
    local x,z=G.point(a[1],a[2])
    local u,v=G.point(b[1],b[2])
    channel(x,z,u,v,w*unit)
end
for i=2,#main do join(main[i-1],main[i],100) end
local stream={{302,554}}
for j=5,#sections do
    local r=sections[j]
    local prev=stream[#stream]
    if j>5 then
        stream[#stream+1]={(prev[1]+r[2])*.5+(j%2==0 and 4 or -4),(prev[2]+r[1])*.5}
    end
    stream[#stream+1]={r[2],r[1]}
end
for i=2,#stream do join(stream[i-1],stream[i],64) end
function V.isLand(x,z)
    for _,v in ipairs(water) do
        local a,b=v[3]-v[1],v[4]-v[2]
        local c,d=v[7]-v[1],v[8]-v[2]
        local u,w=x-v[1],z-v[2]
        local s,t=u*a+w*b,u*c+w*d
        if s>=0 and s<=a*a+b*b and t>=0 and t<=c*c+d*d then return false end
    end
    return true
end
function V.chart(add)
    local map=V.overview
    local half=map.span*.5
    local l,r,t,b=map.x-half,map.x+half,map.z+half,map.z-half
    add("land",{l,b,r,b,r,t,l,t})
    for j=2,#rows do
        local u,v=rows[j-1],rows[j]
        for _,i in ipairs({3,5,7,10,12}) do
            local a,b,c,d=u[i],u[i+1],v[i+1],v[i]
            if a.y+b.y+c.y+d.y>0 then add("hill",{a.x,a.z,b.x,b.z,c.x,c.z,d.x,d.z}) end
        end
    end
    for _,v in ipairs(water) do add("water",v) end
    A.chart(add)
end

-- Exact intersection against the same triangular slopes used for drawing.
-- Restrict the expensive full airframe sweep to a low pass over a ridge.
local function trace(x,y,z,dx,dy,dz,r,slopes)
    local q,kind=1,"ground"
    if y<=r then q=0 elseif dy<0 then q=min(1,(r-y)/dy) end
    local lo=min(y,y+dy)-r
    if lo<3200 then
        local l,u,s,n=min(x,x+dx),max(x,x+dx),min(z,z+dz),max(z,z+dz)
        -- Short probes fit inside the margin. Longer sight lines on one
        -- cell also stay inside its index all the way to the endpoint.
        if not slopes and ((abs(dx)<=pad and abs(dz)<=pad) or
            (floor(x/cellSize)==floor((x+dx)/cellSize) and floor(z/cellSize)==floor((z+dz)/cellSize))) then
            slopes=localFaces(x,z)
        end
        for _,f in ipairs(slopes or faces) do
            if f.h>=lo and f.r>=l and f.l<=u and f.n>=s and f.s<=n then
                local a,b=x-f.a.x,z-f.a.z
                local gap=y-r-f.a.y-a*f.k-b*f.m
                local close=dx*f.k+dz*f.m-dy
                if gap<=0 or close>0 and gap<close*q then
                    local t=gap<=0 and 0 or gap/close
                    a,b=a+dx*t,b+dz*t
                    local m,k=a*f.u+b*f.v,a*f.i+b*f.j
                    if m>=-1e-8 and k>=-1e-8 and m+k<=1.00000001 then q,kind=t,"hill" end
                end
            end
        end
    end
    local hit=A.hit(x,y,z,dx,dy,dz,r,q)
    if hit<q then return hit,"building" end
    return q,kind
end
function V.shot(x,y,z,dx,dy,dz) return (trace(x,y,z,dx,dy,dz,.12)) end
function V.arm(p,x,y,z)
    local t=trace(p.x,p.y,p.z,x,y,z,.45)
    return t<1 and max(0,t-.03) or 1
end
function V.reset(p)
    F.reset(p)
    p.mission,p.altScale=2,F.feetPerMetre
    p.y,p.speed=F.worldY(5,p),0
    p.runway,p.gear=true,1
end
-- One broad phase for all wing, fuselage and tail probes in a fixed tick.
local near,obstacle={}
local function sweep(x,y,z,dx,dy,dz,r)
    local t,kind=trace(x,y,z,dx,dy,dz,r,near)
    if obstacle then
        local hit=G.hit(obstacle,x,y,z,dx,dy,dz,r,t)
        if hit<t then return hit,"building" end
    end
    return t,kind
end
function V.step(p,k,dt)
    if p.runway then
        local x,y,z=p.x,p.y,p.z
        F.runway(p,k,dt)
        if A.hit(x,y,z,p.x-x,p.y-y,p.z-z,5,1)<1 or p.z>A.finish-10
            or V.clearance(p.x,p.z)<0 or V.height(p.x,p.z)>0
            or not V.isLand(p.x,p.z) then return true end
        if p.speed>=F.spec.takeoff and not k.w then
            -- Holding the nose down on its wheels cannot impart a downward rotation.
            p.pitch=math.max(0,p.pitch)
            p.runway,p.rotation,p.liftAssist=nil,0,not k.s
        end
        return false
    end
    if V.clearance(p.x,p.z)<0 then return true end
    local n=0
    local margin=12+p.speed*F.speedScale*dt
    for _,f in ipairs(margin<=pad and localFaces(p.x,p.z) or faces) do
        if p.y<=f.h+margin and p.x>=f.l-margin and p.x<=f.r+margin
            and p.z>=f.s-margin and p.z<=f.n+margin then
            n=n+1
            near[n]=f
        end
    end
    for i=#near,n+1,-1 do near[i]=nil end
    -- The inflated point contains all probes and their travel this tick.
    -- Test buildings once before doing up to 65 exact segment sweeps.
    obstacle=G.near(p.weapons,p,margin)
    if not obstacle and n==0 and p.y>margin and A.hit(p.x,p.y,p.z,0,0,0,margin,1)==1 then F.step(p,k,dt)
    elseif AC6Islands.sweep(p,k,dt,sweep,V.reset) then return true end
    return V.clearance(p.x,p.z)<0
end

-- Group the firs with their own slope, so the nearer ridge hides the
-- far-side trees in the same painter pass. All locations are static.
local treeInks={rgb(36,59,48),rgb(47,71,55),rgb(40,65,57),rgb(46,74,61)}
for index,f in ipairs(faces) do
    if f.n>3200*unit and f.s<26000*unit and f.l<11500*unit and f.r> -17100*unit
        and (not f.crest or f.a.y~=f.b.y or f.b.y~=f.c.y) then
        local a,b,c=f.a,f.b,f.c
        local seeds={}
        local n=f.crest and 4 or 2
        for i=1,n do
            local t=.09+(index*137+i*793)%413*.001
            local v=.07+(index*251+i*497)%378*.001
            local q=1-t-v
            seeds[i]=node(t*a.x+v*b.x+q*c.x,t*a.y+v*b.y+q*c.y,t*a.z+v*b.z+q*c.z)
        end
        f.trees,f.shade=seeds,treeInks[index%4+1]
    end
end
local function forest(p,f,tri,dx,dz,low)
    for i,a in ipairs(f.trees) do
        local x,y,z=a.x-p.x,a.y-p.y,a.z-p.z
        local d=x*p.fx+y*p.fy+z*p.fz
        if d>15 and d<2550 and abs(x*p.rx+y*p.ry+z*p.rz)<d*1.2+90
            and abs(x*p.ux+y*p.uy+z*p.uz)<d*.8+90 then
            local count=d>1400 and 1 or d>720 and 2 or low and 3 or 5
            local size=d>1400 and 13 or 9
            local gap=dx*f.k+dz*f.m
            for j=1,count do
                local t=(j-1)*14
                local h=15+(i*23+j*17)%14
                local a,b,c=a.x+t*dx,a.y+t*gap,a.z+t*dz
                tri(f.shade,a-dx*size,b-gap*size,c-dz*size,a,b+h,c,a+dx*size,b+gap*size,c+dz*size)
            end
        end
    end
end

local visible={}
local function backToFront(a,b) return a.range>b.range end
local function mountain(p,tri,low)
    local n=0
    local span=math.sqrt(p.fx*p.fx+p.fz*p.fz)
    local dx,dz=1,0
    if span>.01 then dx,dz=p.fz/span,-p.fx/span end
    for _,f in ipairs(faces) do
        local a=f.a
        if p.y>a.y+(p.x-a.x)*f.k+(p.z-a.z)*f.m then
            local x,z=f.x-p.x,f.z-p.z
            local dep=x*p.fx+z*p.fz+(f.h*.5-p.y)*p.fy
            local size=max(f.r-f.l,f.n-f.s)
            if dep> -size and abs(x*p.rx+z*p.rz+(f.h*.5-p.y)*p.ry)<dep*1.35+size*2 then
                f.range=x*x+z*z
                n=n+1
                visible[n]=f
            end
        end
    end
    for j=#visible,n+1,-1 do visible[j]=nil end
    table.sort(visible,backToFront)
    for i,f in ipairs(visible) do
        if i%10==1 and i>1 then D.landBand(i,true) end
        local a,b,c=f.a,f.b,f.c
        tri(f.range>11000^2 and f.fog or f.ink,a.x,a.y,a.z,b.x,b.y,b.z,c.x,c.y,c.z)
        if f.trees and f.range<3600^2 and p.y<2400 then forest(p,f,tri,dx,dz,low) end
    end
end
local function valley(p,q,line)
    local far=65000*unit
    q(field,-far,0,-far,far,0,-far,far,0,far,-far,0,far)
    for _,v in ipairs(water) do
        q(river,v[1],0,v[2],v[3],0,v[4],v[5],0,v[6],v[7],0,v[8])
    end
    D.landBand("river",true)
    for j=2,#stream do
        local x,z=G.point(stream[j-1][1],stream[j-1][2])
        local u,v=G.point(stream[j][1],stream[j][2])
        line(x+143*unit,0,z,u+143*unit,0,v,19,bank)
        line(x-198*unit,0,z,u-198*unit,0,v,15,road)
    end
    line(-18800*unit,0,2110*unit,-530,0,2110*unit,23,road)
    line(-530,0,-560,-530,0,2110*unit,18,road)
    D.landBand("road",true)
    if abs(p.x)<8000 and abs(p.z)<9000 then
        for i=0,5 do
            local a=i*485-320
            q(i%2==0 and meadow or pasture,-1180,0,a,-620,0,a,-620,0,a+425,-1100,0,a+405)
            q(i%2==1 and meadow or pasture,420,0,a,925,0,a,925,0,a+405,510,0,a+430)
        end
    end
    line(-530,0,1430,-2280,0,1430,18,road)
    line(-2280,0,1430,-2280,0,-560,15,road)
end
-- Staggered belts of spruce along the meadows. Tree crowns face across
-- the line of sight while their bases and vertical axes stay in the world.
local groves={}
for i=1,20 do
    local side=i%2==0 and -1 or 1
    local x=side*(side<0 and 810 or 625)+((i*173)%347)-170
    local z=floor(i/2)*316-290+(i*i*37)%185
    groves[i]={x=x,z=z}
end
local function trees(p,q,tri,low)
    if p.y>1750 or abs(p.x)>3600 or p.z>6000 or p.z< -3500 then return end
    local d=math.sqrt(p.fx*p.fx+p.fz*p.fz)
    if d<.1 then return end
    local a,b=p.fz/d,-p.fx/d
    for i,g in ipairs(groves) do
        local x,z=g.x-p.x,g.z-p.z
        local depth=x*p.fx+z*p.fz-p.y*p.fy
        if depth>0 and abs(x*p.rx+z*p.rz-p.y*p.ry)<depth*1.25+130 then
            D.landBand(g,true)
            local w=60+i*31%60
            local u,v=g.x,g.z
            if p.y>35 then
                q(woods[1],u-w,0,v-62,u+w*.4,0,v-115,u+w,0,v+39,u-w*.6,0,v+120)
            end
            local count=p.y>550 and 1 or depth>1800 and 2 or low and 4 or 6
            for j=1,count do
                local u=g.x+(j*63+i*29)%(2*w)-w
                local v=g.z+(j*43+i*17)%175-87
                local h=14+(j*17+i*13)%19
                local r=h*.32
                tri(j%2==0 and spruce or fir,u-r*a,0,v-r*b,u,h,v,u+r*a,0,v+r*b)
            end
        end
    end
end
local shadow=Colour(12,21,27,104)
function V.draw(p,low,pilot)
    local shadowZ=pilot and (pilot.runway or pilot.rotation) and pilot.y<10 and pilot.z
    local state=pilot and pilot.weapons
    local sites=state and state.stations
    -- A stationary camera must discard the intact site on the impact tick.
    if D.landCached(p,low,shadowZ,sites and (sites[1].health>0 and sites or sites[1])) then return end
    local q,line,stamp,tri=D.landView(p)
    D.horizon(p)
    D.sprite(1,0,0,D.w,D.h,-36,cloud)
    C.prepare(p,true,true)
    C.untilRange(3700)
    D.landBand("sky")
    D.beginGround()
    valley(p,q,line)
    D.landBand("valley")
    mountain(p,tri,low)
    D.landBand("ridges")
    trees(p,q,tri,low)
    D.landBand("trees")
    -- Do not paint the airfield through the near side of a mountain.
    if abs(p.x)<900 and p.z> -400 and p.z<2800 or
        V.shot(p.x,p.y,p.z,-p.x,2-p.y,1070-p.z)>=1 then
        A.draw(p,low,q,line,stamp)
    end
    if shadowZ then
        local function band(s,w,n,v)
            local x,z=pilot.x,shadowZ
            local rx,rz,fx,fz=pilot.rx,pilot.rz,pilot.fx,pilot.fz
            q(shadow,x+s*fx-w*rx,0,z+s*fz-w*rz,x+s*fx+w*rx,0,z+s*fz+w*rz,
                x+n*fx+v*rx,0,z+n*fz+v*rz,x+n*fx-v*rx,0,z+n*fz-v*rz)
        end
        band(-4,5,2,1)
        band(2,1,7,.45)
        band(-7,2.8,-4,1)
    end
    D.landBand("field")
    if state and state.stations then
        G.draw(p,state,V,low,q,line,tri)
        D.landBand("sites",true)
    end
    D.endGround()
    C.untilRange(0)
    C.haze()
    D.landDone()
end
AC6Vitoze=V
