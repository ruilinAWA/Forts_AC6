-- Bartolomeo Fortress, Marcello Mountains. All positions are metres, +Z north.
-- The three crosses and the six defence clusters use the same north-up chart.
local D,F,C=AC6Draw,AC6Flight,AC6Clouds
local abs,min,max,sqrt,floor,ceil=math.abs,math.min,math.max,math.sqrt,math.floor,math.ceil
local sin,cos=math.sin,math.cos
local metre=140
local P={minutes=40,overview={x=0,z=0,span=596*metre},medium=516*48}
local limit=210*metre
P.bounds={west=-limit,east=limit,south=-limit,north=limit}
P.returnZ=-147*metre
function P.limits() return -limit,limit,-limit,limit end
function P.clearance(x,z) return limit-max(abs(x),abs(z)) end
P.starts={{u=1330,v=583},{u=1486,v=567},{u=1410,v=606}}
function P.position(id)
    local a=P.starts[id] or P.starts[1]
    return (a.u-1443)*metre,(495-a.v)*metre
end
function P.reset(p)
    F.reset(p)
    p.mission,p.altScale=4,F.feetPerMetre
    if not P.starts[p.startPoint] then p.startPoint=1 end
    p.x,p.z=P.position(p.startPoint)
    p.y,p.speed=F.worldY(12350,p),322
    local pitch=-.081
    p.fy,p.fz=sin(pitch),cos(pitch)
    p.uy,p.uz=p.fz,-p.fy
end

-- Two glacial valleys separated by a ridge. The rock shelves under the
-- outposts, railway and final stronghold are deliberately graded by hand.
-- Kilometres along X, then a height row for each Z, south to north.
local axis={-20,-18,-16,-14,-12,-10,-8,-6,-4,-2,0,2,4,6,8,10,12,14,16,18,20}
local relief={
 {-16,1940,1180,1580,2600,1820,1320,1890,2320,1940,1560,1200,930,1590,2140,1430,1830,1950,1720,1600,1560,2340,2800},
 {-14,2010,2640,1850,1740,2110,2150,1340,1870,1690,840,700,1080,1630,1920,2120,1360,1190,1340,1970,2400,2110},
 {-12,2650,1920,1680,1450,2380,1970,2050,2430,1050,680,1070,1460,2240,1510,1340,1290,1700,2240,2050,1880,2580},
 {-10,1860,1940,1130,1380,1740,1400,2400,1690,890,620,390,1600,1910,1690,880,1190,1430,1880,2300,1770,2140},
 {-8,2180,1430,920,1580,1610,1200,1450,1890,1560,740,565,970,1530,1220,570,960,1100,1730,2270,1850,2440},
 {-6,2430,1620,740,820,1310,1170,1540,2100,1080,780,400,860,1540,570,420,840,1330,1940,1540,1260,1940},
 {-4,1640,1230,550,430,1020,1680,1210,1530,680,400,310,430,940,450,320,530,970,1440,1760,2090,1740},
 {-2,2390,1940,1270,350,280,490,1280,1030,840,320,120,290,630,540,240,195,720,1620,1390,1830,2600},
 {0,2180,1760,1490,690,260,221,247,730,1150,410,220,365,760,960,540,218,234,1210,1620,2590,2370},
 {2,2780,2380,1650,1110,560,260,142,473,1410,470,315,450,1270,880,390,225,270,870,2400,1920,2610},
 {4,2460,2020,1630,1690,1450,730,341,370,830,750,395,550,1040,560,359,340,1210,1850,1660,2260,2080},
 {6,2130,1790,2250,1770,1240,980,473,487,526,870,730,940,970,460,452,590,1190,1520,2030,2670,2490},
 {8,1950,2680,2070,2470,1170,1690,1210,780,822,935,985,978,925,841,620,1040,1570,2260,2800,2120,1740},
 {10,2900,1970,2330,1920,1840,1990,1380,1180,1115,1130,1138,1124,1100,1190,1500,1670,2140,1930,2290,1940,2540},
 {12,2420,2160,1810,2610,2190,1430,1820,1520,1110,1125,1160,1155,1110,1450,1740,2210,1920,2140,1980,2260,2860},
 {14,2100,2880,2410,1850,1540,1840,1960,2270,1620,1430,1550,1470,1820,2300,2490,2060,1850,2310,2750,2140,2560},
 {16,2690,2310,1980,2050,2360,1670,1920,2220,2490,2710,1980,2170,1750,1780,2290,2640,2360,1890,2540,1920,2260}
}
-- The clipper, CCIP, missile sight lines and swept wing probes all use the
-- two actual triangles per cell. The inner grid has 2 km spacing. Outside
-- it, wider cells carry the skylines beyond the combat boundary.
local xs,zs={},{}
local function extend(dst,first,last)
    for _,v in ipairs({-65,-46,-35,-29,-24,-21}) do dst[#dst+1]=v*1000 end
    for i=first,last,2 do dst[#dst+1]=i*1000 end
    for _,v in ipairs({21,24,29,35,46,65}) do dst[#dst+1]=v*1000 end
end
extend(xs,axis[1],axis[#axis])
extend(zs,relief[1][1],relief[#relief][1])
local function bin(a)
    local t,i={},1
    for n=-260,260 do
        while i<#a-1 and a[i+1]<=n*250 do i=i+1 end
        t[n]=i
    end
    return t
end
local ix,iz=bin(xs),bin(zs)
local grid,tiles,highest={},{},0
for j,z in ipairs(zs) do
    local row=relief[j-6]
    grid[j]={}
    for i,x in ipairs(xs) do
        local y=row and i>6 and row[i-5]
        if not y then
            local s=sin(i*3.53+j*4.13)*cos(i*1.47-j*.73)
            y=floor(2010+920*s+380*cos(i*4.4+j))
            if z< -16000 then y=y*(.6+.24*sin(i*1.41+j)) end
        end
        highest=max(highest,y)
        local glaze=1640+180*sin(x*.0016+z*.0011)+95*cos(i*1.13-j*2.95)
        if z>=8000 then
            -- The summit road runs along a bright limestone shelf, with
            -- windblown snow over the shaded rim to the north and east.
            if abs(x)>=4000 then glaze=glaze-265
            elseif z>10000 then glaze=glaze-420 end
        end
        local woods=275*sin(x*.00085+z*.0007)+138*cos(x*.00162-z*.00137)-abs(y-575)+252
        grid[j][i]={x=x,y=y,z=z,snow=y-glaze,forest=woods}
    end
end
P.highest=highest
local function rgb(r,g,b) return Colour(r,g,b,255) end
local haze=rgb(85,104,126)
-- The snow line and the treeline cross adjacent triangles at the same
-- world points. A partially covered triangle needs just one extra face:
-- draw the majority colour first, then the odd corner of the triangle.
local function material(r,g,b,light)
    local function lit(k)
        local function blend(value,blue) return min(255,max(12,floor((value+light)*(1-k)+blue*k))) end
        return rgb(blend(r,85),blend(g,105),blend(b,126))
    end
    return {lit(.035),lit(.22),lit(.43),lit(.69)}
end
local function lerp(a,b,k)
    return {x=a.x+(b.x-a.x)*k,y=a.y+(b.y-a.y)*k,z=a.z+(b.z-a.z)*k}
end
local function ridge(a,b,c,seed)
    local dx,dz=(b.y-a.y)/(b.x-a.x),(c.y-a.y)/(c.z-a.z)
    local sun=(.54*dx+.61*dz+.48)/sqrt(1+dx^2+dz^2)
    local h=(a.y+b.y+c.y)/3
    local light=floor(6*sin(seed*5.41)+sun*51)
    local rock=material(54,57,53,light)
    local mesa=abs(a.x+b.x+c.x)<=12600 and a.z+b.z+c.z>=26000 and a.z+b.z+c.z<=38900
    local m,high,low
    if mesa or max(a.y,b.y,c.y)>1280 then
        m="snow"
        high=material(197,202,212,light)
        low=mesa and material(151,143,121,light) or h>1360 and rock or material(78,80,60,light)
    elseif abs(dx)+abs(dz)>.41 and h>930 then return {base=rock}
    else
        m="forest"
        high=material(19,35,25,floor(light*.55))
        low=material(64,73,42,floor(light*.86))
    end
    local u,v,w=a[m]>0,b[m]>0,c[m]>0
    local face={}
    if u==v and v==w then
        face.base=u and high or low
    else
        -- Preserve an oriented edge so that the smaller ledges remain
        -- anchored in the face, even in a roll or when viewed from behind.
        if u==v then a,b,c=c,a,b u=w
        elseif u==w then a,b,c=b,c,a u=v end
        local left=lerp(a,b,a[m]/(a[m]-b[m]))
        local right=lerp(a,c,a[m]/(a[m]-c[m]))
        face.base=u and low or high
        face.tip=u and high or low
        face.a,face.b,face.c=a,left,right
        if max(abs(left.x-right.x),abs(left.z-right.z))>320 then
            local relief={}
            local n=m=="snow" and 4 or 2
            for i=0,n-1 do
                local j=i+seed
                local t=(i+.24+.12*sin(j*2.7))/n
                local e=min(1,t+(.34+.16*cos(j*1.92))/n)
                local x,y=lerp(left,right,t),lerp(left,right,e)
                local point=lerp(x,y,.45+.4*cos(j*5.2))
                local away=i%3==1
                local anchor=away and (t>.5 and c or b) or a
                local far=lerp(point,anchor,(m=="snow" and .32 or .18)+.14*sin(j*4.14))
                relief[i+1]={x,y,far,away and face.tip or face.base}
            end
            face.relief=relief
        end
    end
    return face
end
local function facet(tri,t,a,b,c,k,near)
    tri(t.base[k],a.x,a.y,a.z,b.x,b.y,b.z,c.x,c.y,c.z)
    if t.tip and k<4 then
        local x,y,z=t.a,t.b,t.c
        tri(t.tip[k],x.x,x.y,x.z,y.x,y.y,y.z,z.x,z.y,z.z)
        if near and t.relief then
            for _,g in ipairs(t.relief) do
                x,y,z=g[1],g[2],g[3]
                tri(g[4][k],x.x,x.y,x.z,y.x,y.y,y.z,z.x,z.y,z.z)
            end
        end
    end
end
-- Short bands of scree, tree cover and snow run out along the slope.
-- Seed the points once in triangle coordinates. No RNG in the frame loop.
local scrub={}
for i=0,29 do scrub[i]=D.texture("bay/barto/scrub"..i) end
local stain={}
for i,c in ipairs({{16,33,24},{50,48,37},{238,242,241},{106,116,69}}) do
    stain[i]={}
    for j=1,14 do stain[i][j]=Colour(c[1],c[2],c[3],j*10) end
end
local function flecks(a,b,c,s)
    if abs(b.x-a.x)>2100 or abs(a.x)>20200 or abs(a.z)>17600 then return end
    local sx=(b.y-a.y)/(b.x-a.x)
    local sz=(c.y-a.y)/(c.z-a.z)
    local g=sqrt(sx*sx+sz*sz)
    if g<.065 and abs(a.x)<4900 and a.z>=8000 then return end
    local brush={a=a,sx=sx,sz=sz,inv=1/sqrt(1+g*g)}
    local seed=s*1937+163
    local function rand()
        seed=(seed*48271)%2147483647
        return seed/2147483647
    end
    local u=math.atan2(sz,sx)
    for j=1,3 do
        local t=u+((j==1 and 1.5 or 0)+(rand()-.5)*.92)
        local dx,dz=cos(t),sin(t)
        local dy=dx*sx+dz*sz
        local px=.13+.63*rand()
        local pz=.12+(.86-px)*rand()
        local x=a.x+(b.x-a.x)*px
        local z=a.z+(c.z-a.z)*pz
        local y=a.y+sx*(x-a.x)+sz*(z-a.z)
        local snow=a.snow+(b.snow-a.snow)*px+(c.snow-a.snow)*pz
        local woods=a.forest+(b.forest-a.forest)*px+(c.forest-a.forest)*pz
        local id=y>1070 and (snow<0 and snow>-200 and 3 or 2) or (woods>80 and 4 or 1)
        local length=285+rand()*368
        if g>.07 or abs(x)>4100 or z<8700 then
            for n=1,(j==1 and 3 or 2) do
                local step=(n-1)*length*.58
                local rx=x+dx*step+rand()*140
                local rz=z+dz*step+rand()*140
                local ax,az=(rx-a.x)/(b.x-a.x),(rz-a.z)/(c.z-a.z)
                if ax>.055 and az>.055 and ax+az<.935 then
                    brush[#brush+1]={x=rx,z=rz,y=a.y+sx*(rx-a.x)+sz*(rz-a.z),
                        u=dx,v=dy,w=dz,s=length*(.72+rand()*.39),ink=stain[id],max=(rand()*6+5)*min(1,.65+g*1.75)}
                end
            end
        end
    end
    return brush
end
local function terrainPattern(a,p,fog)
    if not a then return end
    -- Fade edge-on slopes before a wide mask can protrude above a crest.
    local o=a.a
    local height=((p.y-o.y)-(p.x-o.x)*a.sx-(p.z-o.z)*a.sz)*a.inv
    local limitX,limitY=D.cx/D.focal,D.cy/D.focal
    for i=1,#a do
        local m=a[i]
        local x,y,z=m.x-p.x,m.y-p.y,m.z-p.z
        local depth=x*p.fx+y*p.fy+z*p.fz
        if depth>260 and depth<5120 then
            local k=D.focal/depth
            local u,v=x*p.rx+y*p.ry+z*p.rz,x*p.ux+y*p.uy+z*p.uz
            if abs(u)<depth*limitX+m.s and abs(v)<depth*limitY+m.s then
                local f=(p.fx*m.u+p.fy*m.v+p.fz*m.w)/depth
                local right=p.rx*m.u+p.ry*m.v+p.rz*m.w-f*u
                local up=p.ux*m.u+p.uy*m.v+p.uz*m.w-f*v
                local r2=right*right+up*up
                if r2>.10 then
                    local side=floor(m.s*sqrt(r2)*k+.5)
                    local layer=floor(m.max*fog*min(1,(depth-260)/450,495/max(1,side),(5120-depth)/870,height*6/depth)+.5)
                    if layer>0 and side>7 then
                        local n=floor(math.atan2(-up,right)*30/math.pi+.5)%30
                        D.sprite(scrub[n],D.cx+u*k-side*.5,D.cy-v*k-side*.5,side,side,-45,m.ink[layer])
                    end
                end
            end
        end
    end
end

for j=1,#zs-1 do
    local row={}
    for i=1,#xs-1 do
        local a,b,c,d=grid[j][i],grid[j][i+1],grid[j+1][i],grid[j+1][i+1]
        local l,h=min(a.y,b.y,c.y,d.y),max(a.y,b.y,c.y,d.y)
        local key=i+37*j
        row[i]={a=a,b=b,c=c,d=d,x=(a.x+b.x)*.5,y=(l+h)*.5,z=(a.z+c.z)*.5,
            r=sqrt((b.x-a.x)^2+(c.z-a.z)^2+(h-l)^2)*.5,
            marks1=flecks(a,b,c,key),marks2=flecks(d,c,b,key+113),
            one=ridge(a,b,c,key),two=ridge(d,c,b,key+113),details={}}
    end
    tiles[j]=row
end
local function cell(x,z)
    local i=ix[floor(x*.004)] or (x<0 and 1 or #xs-1)
    local j=iz[floor(z*.004)] or (z<0 and 1 or #zs-1)
    return tiles[j][i]
end
function P.height(x,z)
    local t=cell(x,z)
    local a,b,c=t.a,t.b,t.c
    local u,v=(x-a.x)/(b.x-a.x),(z-a.z)/(c.z-a.z)
    if u+v<=1 then return a.y+u*(b.y-a.y)+v*(c.y-a.y) end
    local h=t.d.y
    return h+(1-u)*(c.y-h)+(1-v)*(b.y-h)
end
function P.isLand() return true end

-- The train rides the actual railbed, including the elevated span over
-- the gorge. Vary bridge height linearly so neither abutment floats.
local west,east,deckZ,halfWidth=-9370,-7420,2000,10
local deckY=P.height(west,deckZ)+2
local grade=(P.height(east,deckZ)+2-deckY)/(east-west)
local function deck(x) return deckY+grade*(x-west) end
P.viaduct={west,east,deckZ}
function P.surface(x,z)
    local y=P.height(x,z)
    if x>west and x<east and abs(z-deckZ)<halfWidth then return max(y,deck(x)) end
    return y
end
local function slab(lo,hi,a,b,d)
    if abs(d)<1e-9 then
        if a>0 or b<0 then return 1,0 end
        return lo,hi
    end
    if d<0 then a,b=b,a end
    return max(lo,a/d),min(hi,b/d)
end
local function hitDeck(x,y,z,dx,dy,dz,r)
    if min(y,y+dy)>260+r or max(z,z+dz)<deckZ-halfWidth-r or min(z,z+dz)>deckZ+halfWidth+r then return 1 end
    local a,b=slab(0,1,west-r-x,east+r-x,dx)
    if a>b then return 1 end
    a,b=slab(a,b,deckZ-halfWidth-r-z,deckZ+halfWidth+r-z,dz)
    if a>b then return 1 end
    local h=y-deck(x)
    a,b=slab(a,b,-6-r-h,r-h,dy-grade*dx)
    return a<=b and a or 1
end
-- Index the actual concrete volumes once. A shot, the chase camera and
-- the aircraft probes then share the terrain traversal and first hit.
local function protect(x,z,w,d,lo,hi,tag)
    local o={l=x-w,r=x+w,s=z-d,n=z+d,lo=lo,hi=hi,tag=tag}
    for j=iz[floor((o.s-20)*.004)],iz[floor((o.n+20)*.004)] do
        for i=ix[floor((o.l-20)*.004)],ix[floor((o.r+20)*.004)] do
            local t=tiles[j][i]
            if not t.solids then t.solids={} end
            t.solids[#t.solids+1]=o
            t.cap=max(t.cap or 0,hi)
        end
    end
end
local function obstruction(tile,x,y,z,dx,dy,dz,r,start,finish)
    local bottom=min(y+dy*start,y+dy*finish)
    if bottom>tile.cap then return finish end
    local first,tag=finish,nil
    for _,o in ipairs(tile.solids) do
        if bottom<=o.hi then
            local a,b=slab(start,first,o.l-r-x,o.r+r-x,dx)
            if a<=b then
                a,b=slab(a,b,o.s-r-z,o.n+r-z,dz)
                if a<=b then
                    -- y already describes the bottom of the swept sphere.
                    a,b=slab(a,b,o.lo-2*r-y,o.hi-y,dy)
                    if a<=b and a<first then first,tag=a,o.tag end
                end
            end
        end
    end
    return first,tag
end
-- Exact piecewise-linear ray test. Traverse tile edges and the b-c diagonal
-- once each instead of sampling a long shot every few metres.
local function trace(x,y,z,dx,dy,dz,r)
    if min(y,y+dy)>highest+r then return 1 end
    local stop,reason=hitDeck(x,y,z,dx,dy,dz,r),"bridge"
    local at=0
    y=y-r
    local last=y-P.height(x,z)
    if last<=0 then return 0,"hill" end
    local i=ix[floor(x*.004)]
    local j=iz[floor(z*.004)]
    if not i or not j then return 1 end
    local eastward,northward=dx>0,dz>0
    local u,v=eastward and 1 or -1,northward and 1 or -1
    while at<stop do
        local t=tiles[j] and tiles[j][i]
        if not t then break end
        local a,b,c=t.a,t.b,t.c
        local tx=dx==0 and 2 or ((eastward and b.x or a.x)-x)/dx
        local tz=dz==0 and 2 or ((northward and c.z or a.z)-z)/dz
        local endAt=min(stop,tx,tz)
        if t.solids then
            local first,tag=obstruction(t,x,y,z,dx,dy,dz,r,at,endAt)
            if tag then stop,endAt,reason=first,first,tag end
        end
        local ixw,izw=1/(b.x-a.x),1/(c.z-a.z)
        local slope=dx*ixw+dz*izw
        if slope~=0 then
            local mid=(1-(x-a.x)*ixw-(z-a.z)*izw)/slope
            if mid>at and mid<endAt then
                local gap=y+dy*mid-c.y-(b.y-c.y)*(x+dx*mid-a.x)*ixw
                if gap<=0 then return at+(mid-at)*last/(last-gap),"hill" end
                at,last=mid,gap
            end
        end
        if endAt>at then
            local gap=y+dy*endAt-P.height(x+dx*endAt,z+dz*endAt)
            if gap<=0 then return at+(endAt-at)*last/(last-gap),"hill" end
            at,last=endAt,gap
        end
        if tx<=tz then i=i+u end
        if tz<=tx then j=j+v end
    end
    if stop<1 then return stop,reason end
    return 1
end
function P.shot(x,y,z,dx,dy,dz) return (trace(x,y,z,dx,dy,dz,.12)) end
function P.arm(p,dx,dy,dz)
    local t=trace(p.x,p.y,p.z,dx,dy,dz,.45)
    return t<1 and max(0,t-.025) or 1
end
function P.step(p,k,dt)
    local f=p.weapons and p.weapons.finale
    if f and f.phase=="egress" then
        F.step(p,k,dt)
        p.x,p.z=max(-limit,min(limit,p.x)),max(-limit,min(limit,p.z))
        p.y=max(p.y,P.surface(p.x,p.z)+12)
        return false
    end
    if P.clearance(p.x,p.z)<0 then return true end
    if p.y>max(P.height(p.x,p.z),260,cell(p.x,p.z).cap or 0)+22+2*p.speed*F.speedScale*dt then
        F.step(p,k,dt)
    elseif AC6Islands.sweep(p,k,dt,trace,P.reset) then return true end
    return P.clearance(p.x,p.z)<0
end

-- Convoy lanes, mountain switchbacks and fortress perimeter. Armoured
-- columns use the same waypoint arrays as the painted roads.
P.lanes={
    {{-15400,-3800},{-14080,-2900},{-12840,-1820},{-11600,-870},{-10630,-260},{-10035,595},
     {-9840,1370},{-9810,2220},{-8860,2820},{-7710,3850},{-6800,4380},{-5950,5170},
     {-5420,5920},{-4870,6650},{-3810,7560},{-4420,7960},{-2880,8600},{-3200,9250},{-2780,10100},{-1810,10800}},
    {{8950,-3800},{9480,-3060},{10250,-2190},{10900,-780},{10780,130},{10280,1070},
     {10220,1980},{9630,2600},{9280,3510},{8490,4600},{7750,4840},{7530,5670},
     {7260,6300},{6590,7070},{5450,7500},{5740,8150},{4210,8630},{3220,9260},{2780,10100},{1810,10780}}
}
-- Arc-length waypoints keep the back of each line on the road through
-- the switchbacks, not a fixed distance south of the lead vehicle.
for _,route in ipairs(P.lanes) do
    route[1].arc=0
    for i=2,#route do
        local a,b=route[i-1],route[i]
        b.arc=a.arc+sqrt((b[1]-a[1])^2+(b[2]-a[2])^2)
    end
    for i,o in ipairs(route) do
        local a,b=route[max(1,i-1)],route[min(#route,i+1)]
        local dx,dz=b[1]-a[1],b[2]-a[2]
        local k=1/sqrt(dx^2+dz^2)
        o.nx,o.nz=dz*k,-dx*k
    end
end
function P.vehicle(route,i,arc,offset)
    local a,b=route[i-1],route[i]
    local t=(arc-a.arc)/(b.arc-a.arc)
    local u=1-t
    -- Trucks and armour travel abreast until a narrow defile.
    local x=a[1]*u+b[1]*t+offset*(a.nx*u+b.nx*t)
    local z=a[2]*u+b[2]*t+offset*(a.nz*u+b.nz*t)
    return x,z
end
P.rail={{-16900,-5200},{-14760,-3120},{-13000,-2130},{-11880,-1120},{-11160,0},{-10740,1290},
        {-10120,2000},{west,deckZ},{east,deckZ},{-7120,2380},{-6920,3450},{-6260,4300},
        {-5710,4880},{-5020,6020},{-4400,7090}}
local function railHeight(x,z)
    if z==deckZ and x>=west and x<=east then return deck(x) end
    return P.height(x,z)+2
end
P.railLength=0
for i=2,#P.rail do
    local a,b=P.rail[i-1],P.rail[i]
    b.len=sqrt((b[1]-a[1])^2+(b[2]-a[2])^2)
    b.start=P.railLength
    P.railLength=b.start+b.len
end
function P.train(s)
    s=min(P.railLength,max(0,s))
    for i=2,#P.rail do
        local a,b=P.rail[i-1],P.rail[i]
        if s<=b.start+b.len then
            local dx,dz=(b[1]-a[1])/b.len,(b[2]-a[2])/b.len
            local x,z=a[1]+(s-b.start)*dx,a[2]+(s-b.start)*dz
            return x,railHeight(x,z)+2,z,dx,dz
        end
    end
end
local roads={P.lanes[1],P.lanes[2],
    {{-1200,-14400},{-2700,-5800},{-1560,-2130},{-180,1170},{1540,2720},{-980,4530},{520,6510},{-660,7830},{940,9020},{240,10250},{240,10780},{430,10980},{430,11310},{240,11590}},
    {{-3840,10100},{-2570,10100},{-1300,10800},{1760,10780},{3140,10030},{3920,10030}},
    {{-3000,11360},{-950,11640},{240,11590},{1640,11800},{3320,11390}},
    {{-10630,-260},{-9210,-320},{-9100,1420},{-9840,1370}},
    {{10280,1070},{11760,1150},{11650,-60},{10780,130}},
    {{-6800,4380},{-4690,4570},{-4870,6650}},{{6590,7070},{8380,7370},{8490,4600}}}
P.roads=roads
local reliefEdges={
    {-37000,25200,-14600,18700,-4770,15500,5620,14900,20200,17800,36700,25000,36000,37000,-37000,37000},
    {-38000,23300,-17600,17200,-9650,8400,-13340,3220,-16800,910,-19350,-5320,-38700,-11540},
    {13700,1900,15300,8230,10010,12600,17320,14840,32920,17920,37910,-19200,18800,-7900},
    {-11530,-17000,-6570,-12200,-3470,-5300,-5620,840,-9850,-3100,-14200,-10430},
    {-1130,-18070,5120,-14200,6190,-9050,4150,-4270,2790,-7380},
    {-5160,7170,-4290,10880,2720,12870,5940,10010,3670,8480,1280,7910}}
function P.chart(add)
    add("land",{-50000,-50000,50000,-50000,50000,50000,-50000,50000})
    for _,v in ipairs(reliefEdges) do add("hill",v) end
    local function route(list,kind,w)
        for i=2,#list do
            local a,b=list[i-1],list[i]
            local x,z,v,t=a[1],a[2],b[1],b[2]
            local k=w/sqrt((t-z)^2+(v-x)^2)
            local u,r=(t-z)*k,(x-v)*k
            add(kind,{x-u,z-r,x+u,z+r,v+u,t+r,v-u,t-r})
        end
    end
    for _,list in ipairs(roads) do route(list,"road",29) end
    route(P.rail,"apron",38)
    add("bridge",{west,deckZ,east,deckZ})
end

-- A ridge in front of a base hides its roads and buildings. Every tile
-- touched by a structure participates in its draw order.
local asphalt,gravel,track=rgb(114,105,85),rgb(46,42,41),rgb(189,179,153)
local steel,crete,light,dark=rgb(57,62,62),rgb(115,111,100),rgb(174,171,155),rgb(51,58,56)
local shadow=Colour(26,31,35,119)
local ridgeLight,edge,window,workface=rgb(199,196,176),rgb(97,96,87),rgb(35,41,46),rgb(171,155,127)
local function store(x,y,z,o)
    o.x,o.y,o.z=x,y,z
    local wx,wz=o.w or 12,o.d or 12
    local tx,tz=o.e or (o.bridge and x+(east-west)/15) or x,o.k or z
    local i0,i1=ix[floor((min(x,tx)-wx)*.004)],ix[floor((max(x,tx)+wx)*.004)]
    local j0,j1=iz[floor((min(z,tz)-wz)*.004)],iz[floor((max(z,tz)+wz)*.004)]
    for j=j0,j1 do
        for i=i0,i1 do
            local tile=tiles[j][i]
            tile.details[#tile.details+1]=o
            if i0~=i1 or j0~=j1 then
                local shared=tile.shared or {}
                tile.shared=shared
                shared[#shared+1]=o
            end
        end
    end
end
local function road(route,rails)
    local elevation=rails and railHeight or P.height
    for i=2,#route do
        local a,b=route[i-1],route[i]
        local u,v=b[1]-a[1],b[2]-a[2]
        -- The span has its own rails. A merged road strip would cover
        -- every third girder with its wider, repeated 400-metre section.
        local span=rails and a[1]==west and a[2]==deckZ and b[1]==east
        local n=span and 0 or max(1,ceil(sqrt(u*u+v*v)/410))
        local x,z=a[1],a[2]
        local y=elevation(x,z)+.4
        for j=1,n do
            local e,k=a[1]+u*j/n,a[2]+v*j/n
            local f=elevation(e,k)+.4
            store(x,y,z,{road=true,e=e,f=f,k=k,rail=rails,summit=z>9100,range=rails and 6400 or 5250,r=480})
            x,y,z=e,f,k
        end
    end
end
for _,route in ipairs(roads) do road(route) end
road(P.rail,true)
for i=0,14 do
    local x=west+i*(east-west)/15
    store(x,deck(x),deckZ,{bridge=true,range=7000,r=160,
        ground=P.height(x,deckZ),opposite=P.height(x+(east-west)/15,deckZ)})
    protect(x,deckZ,6,6,P.height(x,deckZ)-1,deck(x),"bridge")
end
local function block(x,z,w,d,h,roof,base,range)
    local y=P.height(x,z)
    local a,b,c,e=P.height(x-w,z-d),P.height(x+w,z-d),P.height(x-w,z+d),P.height(x+w,z+d)
    local lo,hi=min(a,b,c,e,y)-1,max(y+h,max(a,b,c,e)+h*.45)
    protect(x,z,w,d,lo,hi,"fort")
    local type=h>65 and "tower" or h>36 and "bastion" or max(w,d)>80 and "wall" or w>=50 and "shed" or "box"
    local sx,sz=(hi-y)*.72,(hi-y)*.6
    store(x,y,z,{w=w,d=d,h=hi-y,lo=lo,roof=roof,base=base,kind=type,range=range or 3650,r=max(w,d,hi-lo),
        sx=sx,sz=sz,sy1=P.height(x-w+sx,z+d+sz)+.9,sy2=P.height(x+w+sx,z+d+sz)+.9,
        sy3=P.height(x+w+sx,z-d+sz)+.9,s1=c,s2=e,s3=b})
end
local function works(x,z,side,pass)
    for i=-2,2 do
        if not pass or i~=0 then
            local wx=x+i*(pass and 155 or 125)
            block(wx,z,54,26,14+(i%2)*5,i%2==0 and crete or steel,dark)
            block(wx,z+side*92,53,20,10,steel,crete)
        end
    end
    block(x-350,z,19,19,39,light,crete)
    block(x+345,z,28,28,26,steel,crete)
end
works(-9900,1180,-1,true)
works(-6350,5620,1)
works(11030,480,-1)
works(7680,6450,1)
-- Two concentric, broken belts of concrete ramparts with a central
-- gate, firing platforms, magazines and stepped revetments.
for side=-1,1,2 do
    for i=0,6 do
        if i==5 then
            -- Open the two flanking sally ports on the actual convoy lanes.
            block(side*2670,9955,58,29,37,light,steel,5200)
            block(side*3050,9955,58,29,37,light,steel,5200)
        else block(side*(510+i*470),9740+i*43,226,29,28,crete,steel,5800) end
        block(side*(540+i*460),12150-i*38,217,25,24,crete,steel,5000)
        block(side*(3790-i*37),10190+i*283,28,130,33,light,steel,5100)
    end
    for i=0,3 do
        local x=side*(570+i*930)
        block(x,9710+i*86,58,53,55,light,steel,5700)
        block(x,12120-i*76,46,45,43,crete,steel,4700)
    end
    for i=0,4 do block(side*(420+i*320),10350,149,21,19,crete,dark) end
    works(side*2590,11180,1)
    works(side*1060,11670,-1)
end
block(-245,11130,210,74,42,light,steel,5200)
block(-505,11130,38,52,86,crete,dark,5700)
block(195,11130,133,69,37,crete,steel,5100)

local iron,steelCap=rgb(81,51,42),rgb(149,99,68)
local function structure(q,line,o,p,d,low)
    local x,y,z=o.x,o.y,o.z
    if o.road then
        line(x,y,z,o.e,o.f,o.k,o.rail and 15 or o.summit and 25 or 16,(o.rail or o.summit) and gravel or asphalt)
        if o.rail and d<2300^2 then line(x,y+.3,z,o.e,o.f+.3,o.k,4,track)
        elseif not low and d<1850^2 then line(x,y+.3,z,o.e,o.f+.3,o.k,o.summit and 19 or 11,o.summit and edge or gravel) end
    elseif o.bridge then
        local e=x+(east-west)/15
        local h=deck(e)
        local ground=o.ground
        local near=z+(p.z<z and -9 or 9)
        if d<3050^2 and ground+15<y then
            local lower=max(y-38,ground+6)
            local right=max(h-38,o.opposite+6)
            local mid=(x+e)*.5
            line(x,lower,near,mid,(y+h)*.5-4,near,3.6,iron)
            line(mid,(y+h)*.5-4,near,e,right,near,3.6,iron)
            if not low then
                line(x,ground,z,x+(e-x)*.32,y-4,z,2.4,iron)
                line(e,o.opposite,z,e-(e-x)*.32,h-4,z,2.4,iron)
            end
        end
        line(x,ground-1,z,x,y,z,12,iron)
        if d<1570^2 then line(x,ground,z-6,x,y,z-6,3,steelCap) end
        if d<2600^2 then
            q(steel,x,y,z-10,x,y,z+10,e,h,z+10,e,h,z-10)
            if p.y>y then
                line(x,y+.6,z-3,e,h+.6,z-3,1.1,track)
                line(x,y+.6,z+3,e,h+.6,z+3,1.1,track)
            end
            line(x,y-3,near,e,h-3,near,6,iron)
            line(x,y,near,e,h,near,1.5,steelCap)
        else line(x,y,z,e,h,z,9,iron) end
    else
        local l,r,a,b=x-o.w,x+o.w,z-o.d,z+o.d
        local top,lo=y+o.h,o.lo
        local u,v=p.x<x and l or r,p.z<z and a or b
        local front=p.z<a or p.z>b
        local endOn=p.x<l or p.x>r
        local close=d<(low and 1070 or 1640)^2
        local wall=o.kind=="wall"
        -- Distant ramparts are long, thin strips. Project the widths of
        -- the lip and front onto the plane normal to their common axis.
        -- When viewing lengthwise, retain the real end cap and corners.
        if not close and (wall or o.kind=="shed") and p.y>top then
            local across=o.w>=o.d
            local side=abs(across and p.z-z or p.x-x)
            local rise=p.y-top
            local axis=sqrt(side*side+rise*rise)
            if axis*axis>.13*d then
                local lip=2*(across and o.d or o.w)*rise/axis
                local height=side*o.h/axis
                if across then
                    if height>2.2 then line(l,top-o.h*.5,v,r,top-o.h*.5,v,height,o.base) end
                    line(l,top,z,r,top,z,lip,o.roof)
                else
                    if height>2.2 then line(u,top-o.h*.5,a,u,top-o.h*.5,b,height,dark) end
                    line(x,top,a,x,top,b,lip,o.roof)
                end
                return
            end
        end
        if close and p.y>y and (not low or o.h>27) then
            local m,n=o.sx,o.sz
            q(shadow,l,o.s1,b,l+m,o.sy1,b+n,r+m,o.sy2,b+n,r,o.s2,b)
            q(shadow,r,o.s2,b,r+m,o.sy2,b+n,r+m,o.sy3,a+n,r,o.s3,a)
        end
        if d<2540^2 or o.r>120 or o.h>38 then
            if front then q(o.base,l,lo,v,l,top,v,r,top,v,r,lo,v) end
            if endOn then q(dark,u,lo,a,u,top,a,u,top,b,u,lo,b) end
        end
        if p.y>top then q(o.roof,l,top,a,r,top,a,r,top,b,l,top,b) end
        if o.kind=="tower" or o.kind=="bastion" then
            if front and d<3520^2 then line(l,top-9,v,r,top-9,v,7,window) end
            if endOn and d<2910^2 then line(u,top-9,a,u,top-9,b,7,window) end
            if p.y>top and d<2450^2 then
                q(steel,l+6,top+1,a+6,r-6,top+1,a+6,r-6,top+1,b-6,l+6,top+1,b-6)
            end
            if o.kind=="tower" then
                line(x,top,z,x,top+57,z,3,window)
                line(x-18,top+36,z,x+18,top+36,z,3,window)
                line(x,top+53,z,x,top+57,z,5,workface)
            elseif close then
                line(x,top,z,x,top+9,z,o.d*.72,edge)
                line(x,top+7,z,x+4,top+13,z-53,4.8,window)
            end
        elseif close then
            if wall then
                if o.w>o.d then
                    line(l,top,v,r,top,v,4,ridgeLight)
                    if front then line(l,top-7,v,r,top-7,v,3,window) end
                else
                    line(u,top,a,u,top,b,4,ridgeLight)
                    if endOn then line(u,top-7,a,u,top-7,b,3,window) end
                end
            elseif o.kind=="shed" and d<1450^2 then
                if p.y>top then line(l,top,z,r,top,z,5,edge) end
                if front then
                    for j=-1,1 do
                        local w=x+j*32
                        line(w,top-12,v,w,top-3,v,16,window)
                    end
                end
            end
        end
    end
end
local function inView(p,x,y,z,r)
    local dx,dy,dz=x-p.x,y-p.y,z-p.z
    local f=dx*p.fx+dy*p.fy+dz*p.fz
    return f+r>0 and abs(dx*p.rx+dy*p.ry+dz*p.rz)<f*D.cx/D.focal+r*1.75
        and abs(dx*p.ux+dy*p.uy+dz*p.uz)<f*D.cy/D.focal+r*1.55
end
local visible,detail={},{}
local function sort(a,b) return a.distance>b.distance end
local function depth(a,b) return a.order>b.order end
-- The two flanks of a narrow valley hide most of the map. Projecting
-- into four horizontal quadrants with depth |x|+|z| keeps every triangle
-- edge *linear* in (azimuth,height), including when the camera rolls.
-- A bin stores a lower bound on a nearer rim over its WHOLE width.
local horizon={}
local bins=80
local function rim(x,y,u,v)
    if u<x then x,y,u,v=u,v,x,y end
    local a,b=ceil(x),floor(u)-1
    if b<a then return end
    local m=(v-y)/(u-x)
    local h=y+m*(a-x)+min(0,m)
    for i=a,b do
        if h>horizon[i] then horizon[i]=h end
        h=h+m
    end
end
local function cull(p,count)
    for i=0,4*bins do horizon[i]=-math.huge end
    for i=count,1,-1 do
        local t=visible[i]
        local a,b,c,d=t.a,t.b,t.c,t.d
        local l,r=a.x-p.x,b.x-p.x
        local u,v=a.z-p.z,c.z-p.z
        t.occluded=false
        -- The strips crossing the eye axes are drawn in full. Every other
        -- tile is monotone in depth along every ray it shares with its
        -- neighbours. This makes the centre-distance order safe per ray.
        if l*r>0 and u*v>0 then
            local side=(l<0 and bins or 0)+(u<0 and 2*bins or 0)
            l,r,u,v=abs(l),abs(r),abs(u),abs(v)
            local da,db,dc,dd=1/(l+u),1/(r+u),1/(l+v),1/(r+v)
            local x,y=side+bins*l*da,(a.y-p.y)*da
            local e,f=side+bins*r*db,(b.y-p.y)*db
            local g,h=side+bins*l*dc,(c.y-p.y)*dc
            local m,n=side+bins*r*dd,(d.y-p.y)*dd
            local left,right=floor(min(x,e,g,m)),floor(max(x,e,g,m))
            local ceiling=max(y,f,h,n)+.001
            local hidden=#t.details==0 or t.distance>9000^2
            if hidden then
                for j=left,right do
                    if horizon[j]<ceiling then hidden=false break end
                end
            end
            if hidden then t.occluded=true
            else
                -- Cover the four outside edges and the mesh diagonal.
                -- Missing fractions of a bin stay visible, never guessed.
                rim(x,y,e,f) rim(x,y,g,h) rim(m,n,e,f) rim(m,n,g,h)
                rim(e,f,g,h)
            end
        end
    end
end
local function paint(p,q,tri,line,low)
    -- Far to near, in grid order relative to the camera. At ground level
    -- steep back faces can be skipped before they reach the Forts clipper.
    local count=0
    local far=low and 22400 or 29400
    local detailRange=low and 2900 or 4900
    for j=1,#tiles do
        local row=tiles[j]
        if zs[j]<p.z+far and zs[j+1]>p.z-far then
            for i=1,#row do
                local t=row[i]
                local dx,dz=t.x-p.x,t.z-p.z
                local d=dx*dx+dz*dz
                if d<(far+t.r)^2 and inView(p,t.x,t.y,t.z,t.r) then
                    count=count+1
                    t.distance=d
                    visible[count]=t
                end
            end
        end
    end
    for i=#visible,count+1,-1 do visible[i]=nil end
    table.sort(visible,sort)
    if p.y<1300 then cull(p,count) end
    -- The bridge runs down a tile boundary. One span crosses a second
    -- boundary halfway along its deck. Emit it once on the last visible
    -- tile it touches, before any intervening ridge, even in a steep bank.
    for i=1,count do
        local t=visible[i]
        if t.shared and (p.y>=1300 or not t.occluded) and t.distance<9000^2 then
            for j=1,#t.shared do t.shared[j].owner=t end
        end
    end
    for i=1,count do
        local t=visible[i]
        if p.y>=1300 or not t.occluded then
            local a,b,c,d=t.a,t.b,t.c,t.d
            local dist=t.distance
            local band=dist>17400^2 and 4 or dist>11400^2 and 3 or dist>6700^2 and 2 or 1
            local u,v=(p.x-a.x)/(b.x-a.x),(p.z-a.z)/(c.z-a.z)
            local one=p.y>=a.y+u*(b.y-a.y)+v*(c.y-a.y)-.5
            local two=p.y>=d.y+(1-u)*(c.y-d.y)+(1-v)*(b.y-d.y)-.5
            local near=dist<(low and 3800 or 5570)^2
            if one then facet(tri,t.one,a,b,c,band,near) end
            if two then facet(tri,t.two,d,c,b,band,near) end
            if dist<detailRange^2 then
                local fade=min(1,(detailRange-sqrt(dist))/1250)
                if one then terrainPattern(t.marks1,p,fade) end
                if two then terrainPattern(t.marks2,p,fade) end
            end
            if #t.details>0 and dist<9000^2 then
                local n=0
                for _,o in ipairs(t.details) do
                    local dd=(o.x-p.x)^2+(o.y-p.y)^2+(o.z-p.z)^2
                    if (not o.owner or o.owner==t) and dd<(o.range*(low and .77 or 1))^2
                        and inView(p,o.x,o.y,o.z,o.r*1.55) then
                        n=n+1
                        -- Road markings lie directly on the ground. Draw
                        -- them before any wall in the same tile.
                        o.distance=dd
                        o.order=o.road and dd+1e9 or dd
                        detail[n]=o
                    end
                end
                for j=#detail,n+1,-1 do detail[j]=nil end
                if n>1 then table.sort(detail,depth) end
                for j=1,n do
                    local o=detail[j]
                    structure(q,line,o,p,o.distance,low)
                end
            end
        end
    end
end

local noon={sky={},zenith=rgb(41,68,99),below=haze}
P.noon=noon
for i=0,127 do noon.sky[i]=D.texture("bay/barto/air"..i) end
local sun=D.texture("bay/barto/sun")
local glare=Colour(249,248,233,223)
function P.draw(p,low)
    if D.landCached(p,low,nil,P) then return end
    local q,line,stamp,tri=D.landView(p)
    D.horizon(p,noon)
    stamp(sun,p.x-27700,p.y+16700,p.z-25400,37400,37400,glare)
    C.prepare(p,low,"barto")
    C.untilRange(3940)
    D.landBand("sky")
    D.beginGround()
    local far=100000
    q(haze,-far,0,-far,far,0,-far,far,0,far,-far,0,far)
    paint(p,q,tri,line,low)
    D.endGround()
    C.untilRange(0)
    C.haze()
    D.landDone()
end

-- The fixed works live in the terrain cache. These destructible objects
-- use each target's local axes and disappear on the frame of the hit.
P.sizes={gate=44,pillbox=18,gunpost=22,armory=42,barracks=54,watch=8,
         train=64,antenna=10,radar4=26,water=10}
local plate,coal,slate,stone,top,band=rgb(82,92,82),rgb(35,43,41),rgb(77,80,76),
    rgb(133,134,119),rgb(167,171,163),rgb(198,166,99)
-- Close contacts in the two valleys are seen from below as often as above.
-- Draw the remote wing first, the cockpit between the two intakes and
-- finally the near wing. The optical monitor uses these same local axes.
local jetLit,jetBlue,jetDark=rgb(170,185,184),rgb(99,133,150),rgb(55,73,82)
local jetGlass,jetRim,jetMark=rgb(32,57,70),rgb(192,204,211),rgb(158,67,42)
function P.interceptor(c,o,tri)
    local flanker=o.model=="su33"
    local near=(o.fx and (c.x-o.x)*o.rx+(c.y-o.y)*o.ry+(c.z-o.z)*o.rz or c.x-o.x)>=0 and 1 or -1
    local under=o.fx and (c.x-o.x)*o.ux+(c.y-o.y)*o.uy+(c.z-o.z)*o.uz<0
    local upper=flanker and jetBlue or slate
    local light=under and jetDark or flanker and jetLit or stone
    local nose=flanker and 11 or 9.5
    local function wing(j)
        if flanker then
            tri(light,j*1.1,.2,4,j*7.4,.42,-3.6,j*1.2,.2,-4.9)
            tri(upper,j*7.4,.42,-3.6,j*7.5,.37,-5,j*1.2,.2,-4.9)
            tri(light,j*.8,.34,5,j*3.3,.41,2.4,j*.9,.23,2.2)
            tri(upper,j*1,.26,-5.4,j*4.65,.05,-9.2,j*1,.1,-9.6)
            tri(light,j*1.43,.32,-3.9,j*1.57,3.94,-8.35,j*1.44,.18,-9.4)
            tri(upper,j*1.57,3.94,-8.35,j*1.6,3.94,-9.42,j*1.44,.18,-9.4)
            tri(jetMark,j*1.57,3.94,-8.3,j*1.6,3.94,-9.43,j*1.59,3.18,-9.44)
            tri(jetDark,j*.4,-.38,1.35,j*1.5,-.52,1.35,j*1.29,-.66,-8.28)
            tri(coal,j*.44,-.45,1.35,j*1.49,-.5,1.35,j*1.1,-1.14,1.35)
        else
            -- Phantom's raised wing tips and dropped stabilators.
            tri(light,j*.85,-.06,2.1,j*4.1,-.09,-2.1,j*1.1,-.11,-4.05)
            tri(upper,j*4.1,-.09,-2.1,j*4.15,-.11,-4.5,j*1.1,-.11,-4.05)
            tri(jetLit,j*4.1,-.09,-2.1,j*5.86,.42,-3.7,j*4.15,-.11,-4.5)
            tri(light,j*5.86,.42,-3.7,j*5.86,.38,-5.1,j*4.15,-.11,-4.5)
            tri(upper,j*.5,.55,-5.1,j*3.84,-.76,-8.31,j*.48,.4,-8.1)
            tri(jetDark,j*.88,.53,2.52,j*1.38,.38,2.17,j*1.4,-.59,-5.51)
            tri(upper,j*.88,.53,2.52,j*1.4,-.59,-5.51,j*.6,.2,-6.5)
            tri(coal,j*.8,.57,2.52,j*1.38,.38,2.17,j*1.3,-.61,2.44)
        end
    end
    wing(-near)
    for j=-near,near,near*2 do
        local r=j*1.2
        tri(light,0,0,nose,r,.03,3.25,0,.78,3.5)
        tri(jetDark,0,0,nose,r,.03,3.25,0,-.72,2.8)
        tri(upper,0,.78,3.5,r,.03,3.25,r,-.24,-6.4)
        tri(light,0,.78,3.5,r,-.24,-6.4,0,.64,-6.77)
        tri(jetDark,0,-.72,2.8,r,.03,3.25,r,-.24,-6.4)
        tri(jetDark,0,-.72,2.8,r,-.24,-6.4,0,-.6,-6.36)
        tri(coal,j*.14,-.12,-6.5,j*1.33,-.4,-7.36,j*.86,.18,-7.28)
        if not under then
            tri(jetGlass,j*.63,.49,5.8,0,1.51,4.35,j*.56,.64,1.64)
            tri(jetGlass,0,.68,6.02,0,1.51,4.35,j*.63,.49,5.8)
            tri(jetRim,j*.55,.77,4.55,0,1.51,4.35,j*.53,.69,4.37)
        end
    end
    if not flanker then
        tri(upper,0,.4,-3,0,3.98,-7.12,0,.18,-8.66)
        tri(light,0,3.98,-7.12,0,3.85,-8.19,0,.18,-8.66)
        tri(band,0,3.98,-7.12,0,3.85,-8.19,0,3.42,-8.26)
    end
    wing(near)
end

function P.building(o,k,q,f,g)
    local function box(x,y,a,b,h,t,cap,wall)
        local u,v=x+a*f,y+b*g
        q(wall or slate,x-a,v,h,x+a,v,h,x+a,v,t,x-a,v,t)
        q(coal,u,y-b,h,u,y+b,h,u,y+b,t,u,y-b,t)
        q(cap or stone,x-a,y-b,t,x+a,y-b,t,x+a,y+b,t,x-a,y+b,t)
    end
    local m=o.model
    if m=="train" then
        -- Each target spans two coupled cars. At long range a single
        -- train silhouette is more stable than individual bogies.
        if k<.39 then box(0,0,32,2.9,-2,2,plate) return end
        for i=-f,f,2*f do
            local a=i*16.2
            box(a,0,15.8,2.75,-1.95,1.25,plate,coal)
            box(a,0,14.7,2.45,1.25,3,plate)
            if o.car==0 and i==1 then
                box(a+8,0,3.4,2.25,3,5.7,stone,coal)
                box(a-4,0,7,1.6,3,4.4,plate)
            else
                box(a,0,4,2.4,3,4.8,stone,plate)
                q(coal,a,0,3.8,a+10,0,6.3,a+10,0,6.95,a,0,4.7)
                q(plate,a,-.43,4.7,a+10,-.43,6.95,a+10,.43,6.95,a,.43,4.7)
            end
            if k>1.1 then
                for j=-11,11,11 do box(a+j,2.76*g,2.6,.18,-2.1,-.9,slate,coal) end
            end
        end
    elseif m=="watch" or m=="water" or m=="antenna" then
        local a=m=="antenna" and 1 or 2.5
        local t=m=="watch" and 8 or 12
        local h=m=="watch" and -8 or -1.8
        for j=-1,1,2 do
            q(coal,-a,j*a,h,-a+.5,j*a,h,-a+.5,j*a,t,-a,j*a,t)
            q(plate,a,j*a,h,a-.5,j*a,h,a-.5,j*a,t,a,j*a,t)
            q(slate,j*a,-a,h,j*a,-a+.56,h,j*a,a,t,j*a,a-.56,t)
        end
        if m=="watch" then
            box(0,0,3.8,3.8,t,t+2,stone)
            box(0,0,3.4,3.4,t+2,t+4,top,coal)
        elseif m=="water" then
            box(0,0,4,4,t,t+7,plate)
        else
            box(0,0,.45,.45,t,t+16,top,band)
            for j=0,1 do box(0,0,.42,5,t+4+j*5,t+4.55+j*5,slate) end
        end
    elseif m=="gate" then
        for j=-1,1,2 do box(0,15*j,7,7,-2,12,top) end
        box(0,0,5,9,7,11,stone)
        q(band,5.1*f,-9,8,5.1*f,9,8,5.1*f,9,8.8,5.1*f,-9,8.8)
    elseif m=="armory" or m=="barracks" then
        local b=m=="armory" and 21 or 27
        box(0,0,10,b,-5,6,stone)
        for j=-1,1,2 do
            q(j==-1 and stone or top,j*10,-b,6,j*10,b,6,0,b,8.6,0,-b,8.6)
        end
        if k>.7 then
            for y=-b+5,b-5,8 do
                q(coal,10.1*f,y-2.5,-5,10.1*f,y+2.5,-5,10.1*f,y+2.5,2,10.1*f,y-2.5,2)
            end
        end
    elseif m=="radar4" then
        box(0,0,8,11,-5,1.5,stone)
        box(0,0,2,1.5,1.5,8,plate)
        q(coal,3,-13,5,3,13,5,-2,13,14,-2,-13,14)
        q(plate,3,-12,6,3,12,6,-1,12,13,-1,-12,13)
        if k>.55 then
            for y=-12,12,4 do q(top,3,y,6,3,y+.35,6,-1,y+.35,13,-1,y,13) end
        end
    else
        local t=m=="gunpost" and 6 or 2.3
        box(0,0,7,9,-2,t,stone)
        box(0,0,6.5,8.5,t,t+1.5,stone,coal)
        box(0,0,7.25,9,t+1.5,t+2,top)
        if m=="gunpost" then
            box(0,0,3,4,t+2,t+5,plate)
            for j=-1,1,2 do
                q(slate,1,j,10,15,j,13,15,j,14,1,j,11)
                q(coal,1,j-.55,11,15,j-.55,14,15,j+.55,14,1,j+.55,11)
            end
        end
    end
end
AC6Bartolomeo=P
