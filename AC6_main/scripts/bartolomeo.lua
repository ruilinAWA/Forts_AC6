-- Bartolomeo Fortress, Marcello Mountains. All positions are metres, +Z north.
-- The three crosses and the six defence clusters use the same north-up chart.
local D,F,C=AC6Draw,AC6Flight,AC6Clouds
local abs,min,max,sqrt,floor,ceil=math.abs,math.min,math.max,math.sqrt,math.floor,math.ceil
local sin,cos=math.sin,math.cos
local metre=210
-- On the 516 px overview the border runs from (64,64) to (429,418).
-- Its centre, the viewing window and the 596 px planner have different
-- origins. Changing the radar crop must not move the actual battlefield.
local P={minutes=40,overview={x=2780,z=1300,span=596*metre},medium=516*80}
local limit=210*metre
P.bounds={west=-limit,east=limit,south=-37500,north=48300}
P.returnZ,P.assaultReturnZ=-24900,-1500
function P.returnLine(s)
    return s and s.sipli and s.sipli.sweepTick and P.assaultReturnZ or P.returnZ
end
function P.limits() return -limit,limit,P.bounds.south,P.bounds.north end
function P.clearance(x,z) return min(limit-abs(x),z-P.bounds.south,P.bounds.north-z) end
P.starts={{u=1330,v=583,alt=12350},{u=1486,v=567,alt=12350},{u=1410,v=606,alt=17350}}
function P.position(id)
    local a=P.starts[id] or P.starts[1]
    return (a.u-1443)*metre,(495-a.v)*metre
end
function P.reset(p)
    F.reset(p)
    p.mission,p.altScale=4,F.feetPerMetre
    if not P.starts[p.startPoint] then p.startPoint=1 end
    p.x,p.z=P.position(p.startPoint)
    p.y,p.speed=F.worldY(P.starts[p.startPoint].alt,p),340
    local pitch=-.045
    p.fy,p.fz=sin(pitch),cos(pitch)
    p.uy,p.uz=p.fz,-p.fy
end

-- West: Warlock up the defile, under the railway, on to the depot.
-- East: Quox swings northwest around the spur before climbing to the guns.
-- The last stretch of each lane is used only after the phase transition.
P.lanes={
    {{-23200,-6310},{-22150,-5390},{-21080,-4210},{-20440,-2910},{-19000,-1840},
     {-17580,-880},{-15960,360},{-15080,1130},{-14430,2190},{-13830,2690},
     {-13210,3290},{-12580,3920},{-11940,4680},{-11690,5920},{-10960,6850},
     {-10080,7750},{-9500,8530},{-9440,9380},{-8950,10270},{-7710,11120},
     {-7530,12420},{-6360,13550},{-5890,14650},{-4710,15470},{-4990,16670},
     {-3720,17580},{-3500,18600},{-2550,19280},{-2070,20540},{-1770,21560}},
    {{12700,-7230},{13060,-5850},{13370,-4650},{14160,-3530},{14320,-2110},
     {15040,-1020},{14700,570},{14010,2330},{13520,3160},{13050,4230},
     {12740,5150},{11720,5680},{11350,6590},{10420,7300},{9810,8320},
     {9360,9120},{9700,10330},{8860,11170},{7970,12070},{6560,12650},
     {6490,13640},{5310,14660},{4370,14860},{4580,15730},{3650,16650},
     {4000,17490},{3260,18150},{2820,19100},{2580,20150},{1770,21370}}
}
P.stops={{7,16,21},{7,14,20}}
-- Horizontal sections through the two cuts, the southern approach and the
-- saddle below the fort. x, z, floor altitude, half-width of the valley bed.
local westCut={{-26500,-24000,1860,1300},{-23800,-17700,1380,1050},{-22300,-9200,820,1350},
    {-19700,-2400,570,1550},{-15300,950,450,1420},{-13000,3500,465,270},
    {-11700,5470,446,780},{-9600,8450,434,1650},{-8680,10400,520,1180},
    {-6840,13100,765,1280},{-5040,16400,1020,1480},{-2930,18800,1140,1490},
    {-1880,20750,1290,1560},{-1600,22600,1490,1060},{100,25000,1630,700}}
local eastCut={{9550,-23500,1690,900},{10100,-16600,1040,1530},{11800,-9400,740,1800},
    {13560,-4200,550,1480},{14900,-770,417,1390},{14000,2460,340,1800},
    {13000,4510,365,1300},{11660,6200,414,960},{9800,8450,505,1740},
    {9300,10600,556,1080},{7850,12100,628,1470},{5840,13650,861,1200},
    {4200,15100,925,1200},{3870,17000,1050,1250},{2350,19100,1150,1520},
    {1550,21300,1320,1300},{1860,23100,1470,1130},{1900,25300,1590,870}}
local middleCut={{-5800,-25300,1470,1240},{-6440,-16100,1290,1140},{-3750,-10400,840,1750},
    {-3430,-7700,470,1250},{-2400,-4700,320,1310},{-900,-1020,435,1550},
    {-1600,2320,545,1190},{-1150,4790,632,1150},{600,8240,725,1650},
    {270,10120,653,1400},{-980,13000,846,1300},{210,16200,1050,710},
    {-150,18200,1210,830},{-600,19300,1420,1000}}
-- Endpoints of the diagonal span lie on two high rock shelves, 03:36
-- and 04:55 in the second recording. Along-track and cross-track metres.
local bx,bz,diag=-13000,3500,.70710678118655
local function railAxes(x,z)
    return ((x-bx)-(z-bz))*diag,((x-bx)+(z-bz))*diag
end
local function cut(list,x,z)
    if z<list[1][2] or z>list[#list][2] then return 5000 end
    for i=2,#list do
        local a,b=list[i-1],list[i]
        if z<=b[2] then
            local t=(z-a[2])/(b[2]-a[2])
            local u=1-t
            local d=abs(x-a[1]*u-b[1]*t)
            local w=a[4]*u+b[4]*t
            return a[3]*u+b[3]*t+.035*min(d,w)+max(0,d-w)*.46
        end
    end
end
-- Small level terraces at the four compounds and the two separate gun
-- terraces of the fortress. The ravine between the latter stays open.
local terraces={
    {-15080,1100,1710,1680,458},{-9690,8400,1520,1620,437},{-8720,9940,1350,1200,505},
    {14080,2370,1730,1550,353},{15600,4800,1330,1500,610},
    {9780,8350,1700,1600,512},{8720,11950,2330,1940,666},
    {-6830,2780,1390,1640,1590},{4880,-290,1450,1580,1710},{720,5210,1300,1780,850},
    {-18700,1820,1260,860,1190},{670,10240,820,890,742},
    {-2190,20500,1390,1600,1335},{1760,18870,1640,1430,1160},
    {4380,22750,1400,1180,1595},{-190,23250,1060,1060,1570},{2100,24700,1410,1300,1630}
}
-- Cut the road bed into the flank instead of draping the convoy over
-- the spur. The grade constraints are used only while baking mesh vertices.
local grades={
    {762,710,667,621,579,532,472,458,460,460,460,460,458,453,447,440,444,473,543,649,751,853,944,1027,1095,1167,1215,1274,1335,1376},
    {660,627,596,555,500,441,400,353,361,376,392,427,455,485,510,525,551,597,651,723,809,895,949,995,1047,1090,1127,1160,1220,1306}
}
local function earthwork(x,z,y)
    for k,route in ipairs(P.lanes) do
        local h=grades[k]
        local width=k==1 and (z<0 and 3100 or z>=5500 and z<18000 and 3090 or 1910) or 2440
        local best,level=width^2
        for i=2,#route do
            local a,b=route[i-1],route[i]
            if abs(a[2]-z)<3500 and abs(a[1]-x)<3500 then
                local u,v=x-a[1],z-a[2]
                local dx,dz=b[1]-a[1],b[2]-a[2]
                local s=min(1,max(0,(u*dx+v*dz)/(dx*dx+dz*dz)))
                local d=(u-s*dx)^2+(v-s*dz)^2
                if d<best then best,level=d,h[i-1]+s*(h[i]-h[i-1]) end
            end
        end
        if level then
            local weight=min(1,(width-sqrt(best))/530)
            y=y+(level-y)*weight
        end
    end
    return y
end
local function terrain(x,z)
    -- Fixed ridge lines; only the local roughness is procedural. Sample
    -- once here, never in the flight, missile or rendering loops.
    local noisy=sin(x*.00102+z*.00057)*cos(z*.00118-x*.00042)
    local ridge=2050+415*sin(x*.00043+z*.00018)+302*cos(z*.00088+x*.00036)+430*noisy
    if z< -27000 then ridge=ridge*.65 elseif z>26000 then ridge=ridge+370 end
    local y=min(ridge,cut(westCut,x,z),cut(eastCut,x,z),cut(middleCut,x,z))
    y=y+max(0,min(1,(y-520)/1100))*120*noisy
    -- A snow-capped spur screens Warlock until the pilot crosses its lip.
    local spur=1-((x+17500)/2900)^2-((z+4050)/2600)^2
    if spur>0 and x< -15750 then y=y+spur*825 end
    y=earthwork(x,z,y)
    for _,v in ipairs(terraces) do
        local f=max(abs(x-v[1])/v[3],abs(z-v[2])/v[4])
        if f<1.6 then
            local t=min(1,(1.6-f)/.6)
            y=y*(1-t)+(v[5]+noisy*7)*t
        end
    end
    -- The gunners occupy distinct shoulders. The streambed between them
    -- turns away under the relay, with a practicable saddle at its head.
    if z>14300 and z<24300 then
        local east=abs(x-180*sin(z*.0012))
        local notch=max(0,1-east/1130)*max(0,1-((z-19700)/4400)^2)
        local lip=max(0,1-((x+1050)/1370)^2-((z-16400)/1900)^2)
        y=y-355*notch+328*lip
    end
    -- Rock spurs rising behind the forts rather than a continuous flat
    -- ring. The left and right columns come up on the open sides.
    if z>22800 and abs(x)<9900 then
        y=y+max(0,1-((z-26800)/3400)^2)*
            (520*max(0,1-abs(x+2000)/3300)+420*max(0,1-abs(x-6100)/3100))
    end
    if abs(x-bx)<4000 and abs(z-bz)<4000 then
        local u,v=railAxes(x,z)
        local t=max(0,1-abs(v)/860)
        local grade=460+min(1,max(0,(abs(u)-540)/520))*625
        y=y*(1-t)+grade*t
    end
    return floor(y+.5)
end

-- Concentrate the mesh along the pass and the batteries. All boundaries
-- fall on multiples of 250 m so a bin search is exact in both directions.
local xs={-96,-70,-54,-44,-36,-30,-25,-23,-22,-21,-20,-19,-18,-16.5,-15,-13.75,-13.25,-13,-12.75,-12.25,-11,-9.5,-8,-6,-4,-3,-2,-1,0,1,2,3,4.5,6,8,9.5,11,12.5,14,15.5,17,19,22,26,31,37,44,54,70,96}
local zs={-96,-70,-54,-44,-36,-30,-25,-22,-18,-14,-11,-8,-5,-3.5,-1.75,0,1.25,1.5,2.75,3.25,3.5,3.75,4.25,5.5,7,8.5,10,12,14,16,17.5,18.75,20,21.25,22.5,23.75,25,26.5,28,31,35,41,48,54,70,96}
local function bin(a)
    for i=1,#a do a[i]=a[i]*1000 end
    local t,i={},1
    for n=a[1]/250,a[#a]/250 do
        while i<#a-1 and a[i+1]<=n*250 do i=i+1 end
        t[n]=i
    end
    return t
end
local ix,iz=bin(xs),bin(zs)
local grid,tiles,highest={},{},0
for j,z in ipairs(zs) do
    grid[j]={}
    for i,x in ipairs(xs) do
        local y=terrain(x,z)
        highest=max(highest,y)
        local glaze=1960+152*sin(x*.0016+z*.0011)+92*cos(i*1.13-j*2.95)
        if z>=22000 or abs(x)>18000 then glaze=glaze-195 end
        local woods=280*sin(x*.00085+z*.0007)+120*cos(x*.00162-z*.00137)-abs(y-790)+310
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
    local light=floor(5*sin(seed*5.41)+sun*43)
    local rock=material(54,57,53,light)
    local mesa=abs(a.x+b.x+c.x)<=15400 and a.z+b.z+c.z>=54000 and a.z+b.z+c.z<=76200
    local m,high,low
    if max(a.snow,b.snow,c.snow)>0 then
        m="snow"
        high=material(197,202,212,light)
        low=h>1540 and rock or material(68,71,56,light)
    else
        m="forest"
        high=material(29,41,28,floor(light*.59))
        local slope=min(1,(abs(dx)+abs(dz))/.7)
        local ledge=mesa and max(0,1-abs(h-1550)/440) or 0
        low=material(57+26*ledge,64+16*ledge,42+19*ledge+11*slope,floor(light*.86))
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
                local e=min(1,t+(.51+.13*cos(j*1.92))/n)
                local x,y=lerp(left,right,t),lerp(left,right,e)
                local point=lerp(x,y,.45+.4*cos(j*5.2))
                local away=i%3==1
                local anchor=away and (t>.5 and c or b) or a
                local depth=(m=="snow" and .085 or .10)+.036*sin(j*4.14)
                local far=lerp(point,anchor,min(depth,86/max(1,abs(anchor.y-point.y))))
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
    if abs(b.x-a.x)>2100 or abs(a.x)>25000 or abs(a.z)>27000 then return end
    local sx=(b.y-a.y)/(b.x-a.x)
    local sz=(c.y-a.y)/(c.z-a.z)
    local g=sqrt(sx*sx+sz*sz)
    if g<.012 and abs(a.x)<5100 and a.z>=17700 then return end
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
        local id=y>1070 and (snow<0 and snow>-160 and 3 or g>.35 and 2 or 1) or (woods>80 and 4 or 1)
        local length=315+rand()*404
        if g>.07 or abs(x)>4100 or z<8700 then
            for n=1,(j==1 and 3 or 2) do
                local step=(n-1)*length*.58
                local rx=x+dx*step+rand()*140
                local rz=z+dz*step+rand()*140
                local ax,az=(rx-a.x)/(b.x-a.x),(rz-a.z)/(c.z-a.z)
                if ax>.055 and az>.055 and ax+az<.935 then
                    brush[#brush+1]={x=rx,z=rz,y=a.y+sx*(rx-a.x)+sz*(rz-a.z),
                        u=dx,v=dy,w=dz,s=length*(.72+rand()*.39),ink=stain[id],max=(rand()*5+7)*min(1,.73+g*1.75)}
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
        local key=i+53*j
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

-- Rotate rays into the trestle's own basis, including the aircraft's
-- swept radius. A pass between the uprights never hits a terrain "wall".
local halfSpan,halfWidth=1500*diag,10
local deckY=1087
local spans=11
local function bridgePoint(u,v)
    return bx+(u+v)*diag,bz+(v-u)*diag
end
P.viaduct={x=bx,z=bz,y=deckY,halfSpan=halfSpan,width=halfWidth*2,spans=spans,point=bridgePoint}
function P.surface(x,z)
    local y=P.height(x,z)
    if abs(x-bx)<800 and abs(z-bz)<800 then
        local u,v=railAxes(x,z)
        if abs(u)<=halfSpan and abs(v)<halfWidth then return max(y,deckY) end
    end
    return y
end
-- Fighters plan a gentle climb over the railway, including its piers
-- and passing cars. The player, ground convoys and weapons still use
-- the real openings under the bridge.
function P.flightFloor(x,z)
    local h=P.height(x,z)
    if h<deckY+8 and abs(x-bx)<2000 and abs(z-bz)<2000 then
        local along,across=railAxes(x,z)
        local outside=max(0,abs(along)-halfSpan-90,abs(across)-90)
        h=max(h,deckY+8-.48*outside)
    end
    return h
end
local function slab(lo,hi,a,b,d)
    if abs(d)<1e-9 then
        if a>0 or b<0 then return 1,0 end
        return lo,hi
    end
    if d<0 then a,b=b,a end
    return max(lo,a/d),min(hi,b/d)
end
local masonry=halfSpan*(1-2/spans)
local function hitDeck(x,y,z,dx,dy,dz,r)
    if min(y,y+dy)>deckY+r or max(z,z+dz)<bz-780-r or min(z,z+dz)>bz+780+r
       or max(x,x+dx)<bx-780-r or min(x,x+dx)>bx+780+r then return 1 end
    local u,v=railAxes(x,z)
    local du=(dx-dz)*diag
    local a,b=slab(0,1,-halfSpan-r-u,halfSpan+r-u,du)
    if a>b then return 1 end
    a,b=slab(a,b,-halfWidth-r-v,halfWidth+r-v,(dx+dz)*diag)
    if a>b then return 1 end
    -- Only the two concrete abutments extend down to the valley sides.
    -- Test them in the same rotated basis as the seven-metre deck.
    a,b=slab(a,b,-r-y,deckY+r-y,dy)
    if a>b then return 1 end
    local first,last=slab(a,b,deckY-7-r-y,deckY+r-y,dy)
    local hit=first<=last and first or 1
    if a<hit then
        if abs(u+du*a)>=masonry-r then return a end
        if abs(u+du*b)>=masonry-r then
            local face=(du>0 and masonry-r or r-masonry)
            return min(hit,(face-u)/du)
        end
    end
    return hit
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
        p.x,p.z=max(-limit,min(limit,p.x)),max(P.bounds.south,min(P.bounds.north,p.z))
        p.y=max(p.y,P.surface(p.x,p.z)+12)
        return false
    end
    if P.clearance(p.x,p.z)<0 then return true end
    if p.y>max(P.height(p.x,p.z),deckY,cell(p.x,p.z).cap or 0)+22+2*p.speed*F.speedScale*dt then
        F.step(p,k,dt)
    elseif AC6Islands.sweep(p,k,dt,trace,P.reset) then return true end
    return P.clearance(p.x,p.z)<0
end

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
-- The railway traverses the gap at right angles to the Warlock road.
-- Exposed track between the two rock cuts. Its nodes follow mesh
-- diagonals so the train never runs down a mountainside outside the span.
P.rail={{-15000,5500},{-13750,4250},{-12250,2750},{-11000,1500}}
local function railHeight(x,z)
    local u,v=railAxes(x,z)
    if abs(v)<1 and abs(u)<=halfSpan+.1 then return deckY end
    return P.height(x,z)+2
end
P.railLength=0
for i=2,#P.rail do
    local a,b=P.rail[i-1],P.rail[i]
    b.len=sqrt((b[1]-a[1])^2+(b[2]-a[2])^2)
    b.start=P.railLength
    P.railLength=b.start+b.len
end
P.shuttle={mid=P.rail[3].start+halfSpan,reach=1280}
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
    -- Snake Pit valley, radar access spurs and pass under the west line.
    {{-4100,-12500},{-3620,-7800},{-2800,-5700},{-1580,-4200},{-1440,-2770},{-760,-1440},{-1850,1440},
     {-1410,2460},{100,4340},{860,5480},{1440,6770},{300,8490},{550,9950},{-1230,13110},{-500,14950},{310,16700},{1560,17820},{2390,17950},{2660,18410},{2820,19100}},
    {{-1440,-2770},{-4960,1780},{-6830,2780}},{{-760,-1440},{2440,-1480},{4880,-290}},
    {{-15190,1770},{-15504,1300},{-15504,939}},{{-15080,1130},{-14960,1500}},
    {{-9500,8530},{-9800,8350},{-10109,8380},{-10109,8990}},{{-9440,9380},{-9080,9510},{-8590,9760}},
    {{14010,2330},{14400,2560},{14960,2370}},{{9810,8320},{9460,8460},{9332,8110}},
    {{9360,9120},{10178,8830}},{{8860,11170},{8860,11970},{8940,12350}},
    {{-15960,360},{-15750,1260},{-15190,1770},{-14430,2190}},
    {{-10080,7750},{-8870,8280},{-8760,9410},{-8950,10270}},
    {{14700,570},{14770,2090},{14390,3220},{13520,3160}},
    {{13050,4230},{14180,4600},{15500,4880}},
    {{10420,7300},{10810,8650},{9700,10330}},
    {{8860,11170},{8430,11770},{6560,12650}},
    -- Three high terraces, cliff road to the eastern radar and a central
    -- saddle. Separated batteries replace the old single perimeter wall.
    {{-2550,19280},{-2550,20160},{-2430,20802},{-1770,20912},{-1770,21560}},
    {{1450,18890},{2150,19070},{2170,19580},{2580,20150}},
    {{-110,23200},{-60,22750},{-396,22735},{-594,22428}},{{2240,24580},{1960,24020},{1980,22410}},
    {{3470,22050},{4040,22500},{4040,22850},{4300,22800},{4380,22340}},
    {{-3500,18600},{-2020,19030},{-640,19010},{1380,18650},{2820,19100}},
    {{-2550,19280},{-2830,19720},{-2920,20700},{-2360,21900},{-1300,22460},{-110,23200},{1220,23800},{2240,24580}},
    {{-1770,21560},{-830,21200},{450,21840},{1770,21370},{3470,22050},{4300,22760}},
    {{2820,19100},{1720,19380},{1270,20020},{1770,21370},{1980,22410},{1220,23800}}}
P.roads=roads
-- Ridge silhouettes on the moving tactical map. The full relief and
-- pause map are rasterised from the exact flight mesh by bartolomeo_art.
local reliefEdges={
    {-62000,28500,-29800,25700,-16100,21900,-6750,22000,-3350,26400,2760,27400,8800,23000,22600,19500,62000,32600,62000,64000,-62000,64000},
    {-62000,26600,-32100,23100,-15630,15900,-12200,10050,-14600,4050,-17750,1200,-21900,-1870,-26700,-11250,-62000,-17700},
    {17800,-2600,17600,7200,11700,13500,9360,18530,16060,17120,30200,14300,62000,25700,62000,-26200,22300,-15400},
    {-15600,-23600,-11850,-7900,-8400,-2250,-6400,3940,-6600,8750,-9950,4150,-12080,800,-19200,-5970},
    {950,-22300,5290,-14300,9250,-4400,11560,1910,8090,7360,4950,12800,2960,10910,3170,4890},
    {-4760,5420,-3300,2460,-2050,7400,-3320,13060,-4020,15800,-5400,10960},
    {-1770,19380,-1270,21390,90,22310,1020,19700,990,18540}}
-- Storage yards, support parks and gun pits. The same polygons appear in
-- the relief and on the moving tactical chart. These are ground surfaces,
-- never solid walls (even the long strips across the eastern terraces).
local yards={
    {-15480,1110,246,248},{-14710,780,238,106},{-14960,1500,188,170},
    {-9900,8730,202,487},{-10220,8830,126,302},{-9650,8580,112,430},
    {-9080,9510,384,154},{-8590,9760,236,189},{-9400,10200,90,220},
    {13990,1610,410,127},{14400,2560,336,221},{14960,2370,140,362},
    {14000,2800,281,115},{15540,4770,293,284},
    {9230,8080,91,259},{9700,8600,323,187},{10270,8830,166,384},
    {8940,12350,313,107},{8860,11970,175,140},
    {-2680,20160,152,412},{-1990,19870,286,168},{-2130,20670,278,155},
    {-1650,21120,132,356},{1410,19150,158,360},{1620,18655,321,153},
    {1930,19300,339,148},{2150,18450,323,99},{2130,19970,194,63},
    {-60,22650,384,107},{120,23150,493,226},{1700,24600,153,309},
    {2200,24875,335,199},{2010,24020,331,108},{3920,22970,166,328},
    {4300,22800,260,235},{4380,22340,350,162},
}
function P.chart(add)
    add("land",{-74000,-74000,74000,-74000,74000,74000,-74000,74000})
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
    for _,t in ipairs(yards) do
        local x,z,w,d=t[1],t[2],t[3],t[4]
        add("apron",{x-w,z-d,x+w,z-d,x+w,z+d,x-w,z+d})
    end
    for _,list in ipairs(roads) do route(list,"road",29) end
    route(P.rail,"apron",38)
    route({P.rail[2],P.rail[3]},"bridge",58)
end

-- A ridge in front of a base hides its roads and buildings. Every tile
-- touched by a structure participates in its draw order.
local asphalt,gravel,track=rgb(114,105,85),rgb(46,42,41),rgb(189,179,153)
local steel,crete,light,dark=rgb(77,81,77),rgb(130,124,108),rgb(177,174,154),rgb(48,53,52)
local shadow=Colour(26,31,35,119)
local ridgeLight,edge,window,workface=rgb(199,196,176),rgb(97,96,87),rgb(35,41,46),rgb(171,155,127)
local function store(x,y,z,o)
    o.x,o.y,o.z=x,y,z
    local wx,wz=o.w or 12,o.d or 12
    local tx,tz=o.e or x,o.k or z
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
local hardstand={rgb(94,89,71),rgb(103,97,82),rgb(85,86,70)}
for i,t in ipairs(yards) do
    local x,z,w,d=t[1],t[2],t[3],t[4]
    local y=P.height(x,z)
    local a,b=P.height(x-w,z-d),P.height(x+w,z-d)
    local c,e=P.height(x+w,z+d),P.height(x-w,z+d)
    store(x,y,z,{pad=hardstand[i%3+1],w=w,d=d,r=sqrt(w*w+d*d),range=6400,
        a=a+.2,b=b+.2,c=c+.2,corner=e+.2})
end
-- Cut each road at grid edges and at the diagonal of every facet it
-- traverses. Endpoints alone can put a straight chord above a saddle or
-- under a crest. Build these spans once, outside the camera loop.
local function road(route,rails)
    local elevation=rails and railHeight or P.height
    for i=2,#route do
        local a,b=route[i-1],route[i]
        -- The viaduct owns its deck and rails.
        if not rails or a~=P.rail[2] then
            local x0,z0=a[1],a[2]
            local u,v=b[1]-x0,b[2]-z0
            local length=sqrt(u*u+v*v)
            local cuts={0,1}
            local function cross(grid,origin,d)
                if d==0 then return end
                for _,edge in ipairs(grid) do
                    local t=(edge-origin)/d
                    if t>0 and t<1 then cuts[#cuts+1]=t end
                end
            end
            cross(xs,x0,u)
            cross(zs,z0,v)
            table.sort(cuts)
            local x,z=x0,z0
            local y=elevation(x,z)+.4
            local function emit(t)
                local e,k=x0+u*t,z0+v*t
                local f=elevation(e,k)+.4
                local size=sqrt((e-x)^2+(k-z)^2+(f-y)^2)
                if size<.01 then return end
                store(x,y,z,{road=true,e=e,f=f,k=k,rail=rails,summit=z>18000,
                    range=rails and 6400 or 5250,r=size+20})
                x,y,z=e,f,k
            end
            for j=2,#cuts do
                local l,r=cuts[j-1],cuts[j]
                local t=(l+r)*.5
                local c=cell(x0+u*t,z0+v*t)
                local w,h=c.b.x-c.a.x,c.c.z-c.a.z
                local d=u/w+v/h
                if abs(d)>1e-10 then
                    local q=(1-(x0-c.a.x)/w-(z0-c.a.z)/h)/d
                    if q>l and q<r then cuts[#cuts+1]=q end
                end
            end
            table.sort(cuts)
            for j=2,#cuts do
                local l,r=cuts[j-1],cuts[j]
                local n=ceil((r-l)*length/630)
                for k=1,n do emit(l+(r-l)*k/n) end
            end
        end
    end
end
for _,route in ipairs(roads) do road(route) end
road(P.rail,true)
for i=0,spans-1 do
    local x,z=bridgePoint(halfSpan*(2*i/spans-1),0)
    local e,k=bridgePoint(halfSpan*(2*(i+1)/spans-1),0)
    local ground,opposite=P.height(x,z),P.height(e,k)
    store(x,deckY,z,{bridge=true,range=8600,r=deckY-ground+195,
        ground=ground,opposite=opposite,e=e,k=k,abutment=i==0 and -1 or i==spans-1 and 1 or nil})
    protect(x,z,6,6,ground-1,deckY,"bridge")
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
-- Buildings are individually placed beside the two through roads. The
-- destroyable gates, towers, fuel and guns are owned by the garrisons.
local function sheds(x,z,dx,dz,n,w,d)
    for i=0,n-1 do
        block(x+dx*i,z+dz*i,w,d,10+(i%3)*2,i%2==0 and steel or crete,dark)
    end
end
-- Warlock. A small gatehouse then the much larger training and rail yard.
sheds(-15600,960,0,98,4,47,24)
sheds(-14730,780,128,0,3,39,25)
block(-14530,1750,23,23,36,light,steel)
sheds(-9900,8510,0,126,6,61,37)
sheds(-10220,8630,0,126,4,50,36)
sheds(-9290,9370,138,0,3,46,24)
sheds(-9400,10100,0,98,4,45,27)
-- Quox. A longitudinal supply yard and two staggered gun compounds.
sheds(13760,1610,136,0,4,48,33)
sheds(14960,2180,0,132,4,64,31)
sheds(13870,2800,126,0,4,47,22)
sheds(9230,7950,0,93,4,45,22)
sheds(10270,8600,0,120,5,68,35)
sheds(8870,12380,124,0,3,41,28)
-- Separate armoured positions on the summit, linked by cuttings. Long
-- concrete revetments follow the lips of the shelves, with open flanks.
sheds(-2680,19860,0,117,6,54,30)
sheds(-1650,20900,0,112,5,44,31)
sheds(1370,19010,0,98,3,53,21)
sheds(1990,18450,125,0,4,44,26)
sheds(-300,22630,163,0,4,57,34)
sheds(1640,24440,0,118,4,50,28)
sheds(3900,22800,0,125,4,42,31)
local function rampart(x,z,sx,sz,n)
    for i=0,n-1 do
        block(x+i*sx,z+i*sz,abs(sx)>abs(sz) and 117 or 17,abs(sx)>abs(sz) and 17 or 117,
              19+i%3*2,crete,steel,5100)
    end
end
rampart(-3230,19800,20,232,4)
rampart(-1860,19600,232,20,4)
rampart(1450,18150,232,14,4)
rampart(3140,19240,22,232,3)
rampart(-530,22310,232,25,4)
rampart(3640,22680,9,232,3)
rampart(1430,25110,232,-12,5)
block(-3030,21090,45,35,51,light,steel,5400)
block(-840,21630,36,31,69,crete,dark,5900)
block(3070,20160,50,42,61,light,steel,5400)
block(1060,23370,54,38,51,light,steel,5200)
block(2410,24940,45,38,75,crete,dark,5900)

local roadFade,trackFade={},{}
for i=1,10 do
    roadFade[i]=Colour(114,105,85,25*i)
    trackFade[i]=Colour(46,42,41,25*i)
end
local iron,steelCap=rgb(81,51,42),rgb(149,99,68)
local function structure(q,line,o,p,d,low)
    local x,y,z=o.x,o.y,o.z
    if o.pad then
        local l,r,u,v=x-o.w,x+o.w,z-o.d,z+o.d
        q(o.pad,l,o.a,u,r,o.b,u,r,o.c,v,l,o.corner,v)
        if d<2100^2 and not low then
            if o.w>o.d then
                line(l,o.a,u,r,o.b,u,4.5,edge)
            else
                line(l,o.a,u,l,o.corner,v,4.5,edge)
            end
        end
    elseif o.road then
        local darkRoad=o.rail or o.summit
        local ink=darkRoad and gravel or asphalt
        local limit=o.range*(low and .77 or 1)
        if d>.49*limit*limit then
            local opacity=max(1,min(10,ceil((1-sqrt(d)/limit)*33)))
            ink=(darkRoad and trackFade or roadFade)[opacity]
        end
        line(x,y,z,o.e,o.f,o.k,o.rail and 15 or o.summit and 18 or 16,ink)
        if o.rail and d<2300^2 then line(x,y+.3,z,o.e,o.f+.3,o.k,4,track)
        elseif not low and d<1850^2 then line(x,y+.3,z,o.e,o.f+.3,o.k,o.summit and 15 or 12,o.summit and edge or gravel) end
    elseif o.bridge then
        local e,k=o.e,o.k
        local sx=p.x+p.z<bx+bz and -6.4 or 6.4
        local ground=o.ground
        local top=y-7
        if o.abutment then
            local edgeY=min(ground,o.opposite)-9
            local face=o.abutment<0 and e or x
            local south=o.abutment<0 and k or z
            q(crete,x+sx,edgeY,z+sx,e+sx,edgeY,k+sx,e+sx,y,k+sx,x+sx,y,z+sx)
            q(steel,face-7,edgeY,south-7,face+7,edgeY,south+7,face+7,y,south+7,face-7,y,south-7)
        end
        if d<3700^2 then
            local bottom,b=max(y-225,ground+6),max(y-225,o.opposite+6)
            if not o.abutment and min(bottom,b)<top then
                line(x+sx,bottom,z+sx,e+sx,top,k+sx,4.3,iron)
                line(x+sx,top,z+sx,e+sx,b,k+sx,4.3,iron)
                line(x+sx,bottom,z+sx,e+sx,b,k+sx,4,iron)
            end
            if not low and d<2100^2 then
                line(x-sx,ground,z-sx,x-sx,y,z-sx,5.4,steelCap)
                line(x+sx,ground,z+sx,x+sx,y,z+sx,5.4,iron)
            end
            q(steel,x-7,y,z-7,x+7,y,z+7,e+7,y,k+7,e-7,y,k-7)
            if p.y>y and d<1900^2 then
                line(x-2,y+.5,z-2,e-2,y+.5,k-2,1.4,track)
                line(x+2,y+.5,z+2,e+2,y+.5,k+2,1.4,track)
            end
            line(x+sx,y-3,z+sx,e+sx,y-3,k+sx,7,iron)
            line(x+sx,y,z+sx,e+sx,y,k+sx,1.5,steelCap)
        else line(x,y,z,e,y,k,10,iron) end
        line(x,ground-1,z,x,y,z,12,iron)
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
                        o.order=o.pad and dd+2e9 or o.road and dd+1e9 or dd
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
         train=64,bridge=28,antenna=10,radar4=26,water=10,tunnel=52,radome=23,flak=16}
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
    if o.pit then
        -- Rammed-earth apron and a recessed, south-facing gun carriage.
        q(coal,-13,-12,-1.2,10,-12,-1.2,10,12,-1.2,-13,12,-1.2)
        if k<.45 then
            q(stone,-4,-3,1,8,-3,1,8,3,1,-4,3,1)
            return
        end
        for j=-1,1,2 do
            q(plate,-14,15*j,-3,10,13*j,-3,8,9*j,1,-11,11*j,1)
            q(crete,-11,11*j,1,8,9*j,1,8,8*j,-1.1,-11,9*j,-1.1)
        end
        box(-12,0,1.3,10,-3,.8,slate)
        box(-2,0,4,2.85,-1.65,1.1,plate,coal)
        box(-1,0,2.7,2,1.1,3.3,stone,plate)
        q(coal,0,0,2,11,0,6,11,0,6.95,0,0,3)
        q(plate,0,-.5,3,11,-.5,6.95,11,.5,6.95,0,.5,3)
    elseif m=="bridge" then
        -- Instrument cabin on the service side, leaving both rails clear.
        box(0,0,13,2.85,-2.25,-1.6,plate,coal)
        box(0,0,8,2.5,-1.6,2.65,stone,slate)
        box(0,0,7.95,2.52,.4,1.3,coal,coal)
        box(0,0,8.32,2.76,2.64,3.15,top,plate)
        for j=-1,1,2 do
            box(11*j,0,.29,.29,-1.6,6,band)
            box(11*j,0,.84,.55,4.6,6,coal,jetMark)
        end
    elseif m=="train" then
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
    elseif m=="tunnel" then
        -- Recessed portals with wing walls cut into the gun terraces.
        box(0,0,14,24,-15,11,stone)
        box(0,0,15,26,10,14,top,plate)
        for j=-1,1,2 do
            box(15*f,18*j,6,5,-15,9,stone)
            box(14.2*f,8*j,.3,5.8,-6,7,slate,coal)
        end
        q(coal,14.7*f,-13,7,14.7*f,13,7,14.7*f,11,9,14.7*f,-11,9)
    elseif m=="radome" then
        box(0,0,9,9,-6,3,plate)
        for j=0,7 do
            local a=j*math.pi/4
            local x,z=10*cos(a),10*sin(a)
            local u,v=10*cos(a+.7854),10*sin(a+.7854)
            if (x+u)*f+(z+v)*g>0 then
                q(j<4 and stone or light,x,z,3,u,v,3,u*.78,v*.78,10,x*.78,z*.78,10)
            end
            q(j<4 and light or top,x*.78,z*.78,10,u*.78,v*.78,10,u*.19,v*.19,13,x*.19,z*.19,13)
        end
        box(0,0,2,2,12,13,top)
    elseif m=="flak" then
        box(0,0,6,6,-2,1,slate)
        box(0,0,2.5,3,1,4,plate)
        for j=-1,1,2 do
            q(coal,0,j,3,8,j,9,8,j,10,0,j,4)
            q(stone,0,j-.5,4,8,j-.5,10,8,j+.5,10,0,j+.5,4)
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
