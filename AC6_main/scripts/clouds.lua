-- Clouds are non-solid clusters of world-space density kernels.
local D=AC6Draw
local C={}
local views={}
for i=0,2 do
    views[i]={}
    for j=0,71 do views[i][j]=D.texture("vapor/p"..i.."_"..j) end
end
local floor,min,max,sqrt,abs=math.floor,math.min,math.max,math.sqrt,math.abs
local function round(x) return floor(x+.5) end
local function wrap(x) return x-14400*floor(x/14400+.5) end
local function smooth(x)
    x=max(0,min(1,x))
    return x*x*(3-2*x)
end
local seed=279
local function rand()
    seed=(seed*251+97)%65521
    return seed/65521
end
local groups,order={},{}
local count,cursor,air=0,0,0
local tint,mist,grey={},{},{}
for i=0,48 do
    grey[i]=Colour(187,202,202,round(228*i/48))
    tint[i]=Colour(255,255,255,round(255*i/48))
    mist[i]=Colour(213,225,237,round(223*i/48))
end
local function bank(x,y,z,r,angle)
    local group={x=x,y=y,z=z,r=r}
    local c,s=math.cos(angle),math.sin(angle)
    local function add(u,v,w,size)
        group[#group+1]={x=(u*c+w*s)*r,y=v*r,z=(w*c-u*s)*r,
            r=size*r,frames=views[floor(rand()*3)]}
    end
    -- Split the body into several overlapping lobes in all three axes.
    add(0,0,0,1.12)
    add(-.23,.43,.16,.74)
    add(.34,-.14,-.64,.73)
    add(-.22,-.16,.78,.73)
    for side=-1,1,2 do
        for j=1,4 do
            local radius=1-j*.105
            add(side*(j*.59+rand()*.24),rand()*.38-.09*j,
                rand()*1.3-.65,radius)
        end
    end
    groups[#groups+1]=group
end

-- The default route at 175 units/s traverses this cloud after about 12 s.
bank(0,356,2100,222,.25)
bank(-1060,865,2650,362,.55)
bank(1520,1020,3310,432,-.8)
bank(405,1400,1800,265,.1)
bank(-515,172,4180,143,.6)
bank(1410,255,4390,225,-.35)
bank(-1700,432,4450,300,-.7)
bank(-60,1870,5810,430,.32)
for i=1,34 do
    local x,z=(rand()-.5)*13700,(rand()-.5)*13700
    if abs(x)>2300 or z< -940 or z>5200 then
        local r=165+rand()*265
        local y=i%3==0 and r*1.28 or 710+rand()*1740
        bank(x,y,z,r,rand()*math.pi)
    end
end

-- A lower, broader overcast sheet over the inland valley. Leave the
-- bay seed sequence and its existing cloud layout completely untouched.
local coast=groups
groups={}
for j=0,4 do
    for i=0,5 do
        bank(-6300+i*2400+rand()*800,1420+rand()*900,-6500+j*2880+rand()*650,710+rand()*480,rand()*math.pi)
    end
end
local overcast=groups
-- A high broken layer leaves the three Sipli approaches clear at 4,477 ft.
groups={}
local dawn={}
for i=0,48 do dawn[i]=Colour(209,175,180,round(208*i/48)) end
for j=0,2 do
    for i=0,3 do
        bank(-6120+i*3590+rand()*620,2290+rand()*370,-4800+j*4700+rand()*780,
            312+rand()*221,rand()*.6-.3)
    end
end
local plain=groups
-- Fair weather above the Marcello passes. Small banks break up the view
-- at valley height, with white detached clouds at the level of the peaks.
groups={}
for j=0,3 do
    for i=0,3 do
        bank(-6440+i*3440+rand()*1220,(i+j)%3==0 and 1470+rand()*270 or 2350+rand()*460,
            -6530+j*3700+rand()*740,280+rand()*315,rand()*math.pi)
    end
end
local marcello=groups
groups=coast

-- Insertion is bounded by the number of visible lobes. A lobe has
-- a physical centre and radius irrespective of camera orientation.
local function project(p,v,x,y,z,dist2,low,farFade,ink)
    local r=v.r
    if dist2<r*r then
        -- Smooth density through the shell. This also works when the
        -- kernel centre is behind the eye or exactly at the eye.
        local q=1-dist2/(r*r)
        air=air+q*q
    end
    local depth=x*p.fx+y*p.fy+z*p.fz
    if depth<=r*.18 then return end
    local u=x*p.rx+y*p.ry+z*p.rz
    local b=x*p.ux+y*p.uy+z*p.uz
    if abs(u)>depth*D.cx/D.focal+1.1*r or abs(b)>depth*.59+1.1*r then return end
    local range=sqrt(dist2)
    local opacity=smooth((range/r-.43)/.96)*smooth((depth/r-.18)/.68)*farFade
    local level=round(45*opacity)
    if level==0 then return end
    -- Project world up at this particular cloud, including perspective.
    -- Near the zenith/nadir the vertical vanishes. Project north there.
    local right,up=p.ry*depth-u*p.fy,p.uy*depth-b*p.fy
    if right*right+up*up<dist2*.000001 then
        right,up=p.rz*depth-u*p.fz,p.uz*depth-b*p.fz
    end
    v.kind=v.frames[round(math.atan2(right,up)*36/math.pi)%72]
    local k=D.focal/max(depth,r*.75)
    local size=round(k*r*2.24)
    if size<(low and 12 or 5) then return end
    v.px=round(D.cx+u*k-size*.5)
    v.py=round(D.cy-b*k-size*.5)
    v.size,v.col,v.range=size,ink[level],range
    local i=count+1
    while i>1 and order[i-1].range>range do
        order[i]=order[i-1]
        i=i-1
    end
    order[i]=v
    count=count+1
end

function C.prepare(p,low,inland)
    air,count=0,0
    local groups=inland=="sipli" and plain or inland=="barto" and marcello or inland and overcast or coast
    local ink=groups==plain and dawn or groups==marcello and tint or inland and grey or tint
    local far=inland and 6900 or low and 5250 or 6900
    for i=1,#groups do
        local g=groups[i]
        local x,y,z=wrap(g.x-p.x),g.y-p.y,wrap(g.z-p.z)
        local d2=x*x+y*y+z*z
        if d2<far*far then
            local bound=g.r*3.8
            local dep=x*p.fx+y*p.fy+z*p.fz
            if dep+bound>0 and abs(x*p.rx+y*p.ry+z*p.rz)<dep*D.cx/D.focal+bound*2.5
                and abs(x*p.ux+y*p.uy+z*p.uz)<dep*.6+bound*1.6 then
                local range=sqrt(d2)
                local fade=smooth((far-range)/1250)
                local n=range<bound+400 and #g or (low and 5 or 8)
                for j=1,n do
                    local v=g[j]
                    local a,b,c=x+v.x,y+v.y,z+v.z
                    local edge=j>(low and 5 or 8) and smooth((bound+400-range)/420) or 1
                    project(p,v,a,b,c,a*a+b*b+c*c,low,fade*edge,ink)
                end
            end
        end
    end
    cursor=count
    air=1-math.exp(-1.75*air)
    C.density,C.visible=air,count
end

-- Merge the sorted puffs into the island painter's pass. Clouds nearer
-- than a mountain obscure it, while distant ones disappear behind it.
function C.untilRange(distance)
    while cursor>0 and order[cursor].range>=distance do
        local v=order[cursor]
        D.sprite(v.kind,v.px,v.py,v.size,v.size,-41,v.col)
        cursor=cursor-1
    end
end
function C.haze()
    local level=round(air*48)
    if level>0 then D.sprite(1,0,0,D.w,D.h,-60,mist[level]) end
end
AC6Clouds=C
