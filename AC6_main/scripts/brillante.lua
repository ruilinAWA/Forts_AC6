-- M02 friendly ground order of battle. Register the north-up tactical views
-- to the frame at 01:38 in 09-28-18. Coordinates are relative to its 516 px
-- chart, including contacts to the north and west of the visible crop.
local G={}
-- At 19:57, the runway origin (258,258) and the first mast (261,107)
-- are 3 px east and 151 px north apart. Use the north end of the strip
-- for the 40,000 ft survey baseline. World geometry stays in metres.
local originU,originV=353,638
local first={356,487,305}
local dx,dz=first[1]-originU,originV-first[2]
local strip=AC6Airfield.finish
local baseline=40000*AC6Flight.metresPerFoot
local length2=dx*dx+dz*dz
G.scale=(dz*strip+math.sqrt(length2*baseline^2-(dx*strip)^2))/length2
G.radius=G.scale*78.125
G.wide=G.scale*198
function G.point(u,v) return (u-originU)*G.scale,(originV-v)*G.scale end

-- The crosshairs at the centres of the blue sweeps locate the aerials.
-- Heights are modelled relative to the runway. The terrain builder uses
-- these *same* points as crests. There is no independent billboard height.
G.stations={
    first, {309,427,335}, {193,373,410}, {190,292,456}, {261,265,372},
    {171,177,448}, {299,191,401}, {0,35,652}, {148,48,358},
    {313,75,452}, {436,49,634}, {216,-9,527},
}
-- A square represents an individual emplacement. Where vehicles coincide
-- on both charts, keep them together inside the recorded symbol footprint.
-- Three batteries on the southern approach, then both banks and outer flanks.
local sites={
    {285,427,"gun"},{295,418,"sam"},{316,440,"gun"},
    {192,365,"gun"},{203,375,"sam"},{211,385,"tank"},{188,389,"gun"},
    {182,307,"tank"},{198,284,"gun"},{197,288,"sam"},
    {251,261,"gun"},{268,270,"sam"},{270,278,"gun"},{255,264,"tank"},
    {165,187,"gun"},{165,194,"sam"},{187,182,"gun"},
    {-3,18,"sam"},{16,37,"gun"},{29,41,"tank"},{23,59,"gun"},
    {143,48,"gun"},{155,45,"sam"},{175,64,"tank"},
    {317,64,"gun"},{327,68,"sam"},{316,73,"gun"},
    {453,74,"sam"},{439,51,"gun"},
    {214,-24,"gun"},{233,-5,"sam"},{219,1,"gun"},{238,20,"tank"},
    -- Valley road, river crossings and approach to Campagna.
    {207,89,"tank"},{253,87,"gun"},{271,87,"tank"},{272,106,"tank"},
    {261,124,"tank"},{345,151,"gun"},{241,227,"tank"},{215,230,"tank"},
    {287,291,"gun"},{247,345,"tank"},{247,352,"tank"},
    -- The southern blue square under the sweep is the opening ESM,
    -- not another vehicle in this overlapping group.
    {336,462,"gun"},{343,476,"tank"},{355,475,"tank"},
    {267,489,"tank"},{376,493,"gun"},
}
-- The access track starts on the level crown and bends back down a
-- shoulder. Sample the roadbed once, rather than tracing it every draw.
local function approach(o,terrain)
    local side=o.id%2==0 and -1 or 1
    local knots={{-15,-12},{25,-12},{49,-26},{77,65},{119,108},{146,88},{125,-43},{158,-111},{241,-108}}
    local path={}
    for i=2,#knots do
        local a,b=knots[i-1],knots[i]
        local n=math.ceil(math.sqrt((a[1]-b[1])^2+(a[2]-b[2])^2)/32)
        for j=i==2 and 0 or 1,n do
            local x=o.x+side*(a[1]+(b[1]-a[1])*j/n)
            local z=o.z+a[2]+(b[2]-a[2])*j/n
            path[#path+1]={x=x,z=z,y=terrain.height(x,z)+.12}
        end
    end
    return path
end
function G.deploy(s,terrain)
    s.stations={}
    local function place(at,kind)
        local x,z=G.point(at[1],at[2])
        local floor=terrain.height(x,z)
        local id=#s.friends+1
        local o={id=id,kind="base",model=kind,brillante=true,
            x=x,z=z,floor=floor,y=floor+(kind=="esm" and 20 or 2.5),health=30}
        if kind=="esm" then
            o.path=approach(o,terrain)
            o.vx,o.vy,o.vz=0,0,0
            if at==first then o.health=1 end
        else
            -- Measure the actual contact plane under the two tracks.
            local a,b=terrain.height(x-2.15,z-4.3),terrain.height(x+2.15,z-4.3)
            local c,d=terrain.height(x-2.15,z+4.3),terrain.height(x+2.15,z+4.3)
            o.k,o.m=(b+d-a-c)/8.6,(c+d-a-b)/17.2
            -- Keep the surveyed X/Z even on the steep bank. Build a
            -- level firing position with a retaining wall down to the toe
            -- of the slope, instead of tilting the truck off the hillside.
            if o.k^2+o.m^2>.12^2 or math.abs(a+b+c+d-4*floor)>.24 then
                local hi,lo=floor,floor
                for i=-1,1 do
                    for j=-1,1 do
                        local h=terrain.height(x+3.25*i,z+5.5*j)
                        hi,lo=math.max(hi,h),math.min(lo,h)
                    end
                end
                o.pad,o.foot=hi+.18,lo-.4
                o.k,o.m,o.y=0,0,o.pad+2.5
            end
        end
        s.friends[id]=o
        if kind=="esm" then s.stations[#s.stations+1]=o end
    end
    for _,at in ipairs(G.stations) do place(at,"esm") end
    for _,at in ipairs(sites) do place(at,at[3]) end
    s.esm=0
end

-- Coverage is a horizontal disk. The animated radar sweep never changes it.
function G.level(s,x,z)
    local level=0
    for _,o in ipairs(s.stations) do
        if o.health>0 and not o.hold and (x-o.x)^2+(z-o.z)^2<=(o.esmRadius or s.esmRadius or G.radius)^2 then level=level+1 end
    end
    return math.min(3,level)
end


-- All geometry uses the same clipped ground pass as Campagna. The view can
-- roll through 360 degrees. Only the HUD labels are screen-aligned.
local abs,min,max=math.abs,math.min,math.max
local function rgb(r,g,b) return Colour(r,g,b,255) end
local shadow,tracks,steel=rgb(39,47,45),rgb(48,53,51),rgb(93,103,99)
local olive,green,roof=rgb(88,96,64),rgb(61,74,55),rgb(120,127,93)
local light,mid,dark=rgb(220,225,216),rgb(159,175,175),rgb(93,114,124)
local apron,wall,glazing=rgb(130,131,114),rgb(87,92,81),rgb(45,70,76)
local beacon=rgb(236,92,42)

-- A single broad-phase lookup per step. Vehicle spacing is greater than
-- the diameter swept by the airframe. Keep the static scenery out of
-- weapon seekers and do not make the station occlude its own HUD ray.
function G.near(s,p,margin)
    if not s or not s.stations or p.y>720+margin then return end
    for _,o in ipairs(s.friends) do
        if o.brillante and o.health>0 and abs(p.x-o.x)<20+margin and abs(p.z-o.z)<17+margin
            and abs(p.y-o.floor)<30+margin then return o end
    end
end
local function clip(a,b,half,lo,hi)
    if abs(b)<1e-8 then
        if abs(a)>half then return 1,0 end
        return lo,hi
    end
    local u,v=(-half-a)/b,(half-a)/b
    return max(lo,min(u,v)),min(hi,max(u,v))
end
local function box(x,y,z,dx,dy,dz,r,w,h,d,limit)
    local lo,hi=clip(x,dx,w+r,0,limit)
    if lo<=hi then lo,hi=clip(z,dz,d+r,lo,hi) end
    if lo<=hi then lo,hi=clip(y,dy,h+r,lo,hi) end
    return lo<=hi and lo or limit
end
function G.hit(o,x,y,z,dx,dy,dz,r,limit)
    x,y,z=x-o.x,y-o.floor,z-o.z
    if o.model~="esm" then
        if o.pad then
            y=y+o.floor-o.pad
            local half=(o.pad-o.foot)*.5
            limit=box(x,y+half,z,dx,dy,dz,r,3.25,half,5.5,limit)
        end
        return box(x,y-o.k*x-o.m*z-1.55,z,dx,dy-o.k*dx-o.m*dz,dz,r,2.15,1.55,4.3,limit)
    end
    limit=box(x,y-.5,z,dx,dy,dz,r,19,.5,16,limit)
    limit=box(x,y-7,z,dx,dy,dz,r,5,6,5,limit)
    local side=o.id%2==0 and -1 or 1
    limit=box(x-12*side,y-3,z-6*side,dx,dy,dz,r,4,2,7,limit)
    limit=box(x+12*side,y-2.5,z+6*side,dx,dy,dz,r,4,1.5,6,limit)
    y=y-20
    local d=dx*dx+dy*dy+dz*dz
    local a=x*dx+y*dy+z*dz
    local b=x*x+y*y+z*z-(9+r)^2
    if b<=0 then return 0 end
    local k=a*a-b*d
    if a<0 and k>=0 and d>0 then return min(limit,(-a-math.sqrt(k))/d) end
    return limit
end

local near={}
local function depthSort(a,b) return a.distance>b.distance end
local function block(p,q,x,y,z,w,h,d,top,front,side)
    local l,r,s,n=x-w,x+w,z-d,z+d
    local u=p.x<l and l or p.x>r and r
    local v=p.z<s and s or p.z>n and n
    if u then q(side,u,y,s,u,y,n,u,y+h,n,u,y+h,s) end
    if v then q(front,l,y,v,r,y,v,r,y+h,v,l,y+h,v) end
    if p.y>y+h then q(top,l,y+h,s,r,y+h,s,r,y+h,n,l,y+h,n) end
end
local function radar(p,o,q,line,tri,detailed)
    local x,y,z=o.x,o.floor,o.z
    if detailed and p.y>y then
        for i=2,#o.path do
            local a,b=o.path[i-1],o.path[i]
            if p.y>y+120 or i<4 or AC6Vitoze.shot(p.x,p.y,p.z,b.x-p.x,b.y-p.y,b.z-p.z)>=1 then
                line(a.x,a.y,a.z,b.x,b.y,b.z,5,wall)
            end
        end
    end
    block(p,q,x,y-.15,z,19,1.15,16,apron,wall,wall)
    if detailed then
        local side=o.id%2==0 and -1 or 1
        block(p,q,x+side*12,y+1,z+6,4,4,7,roof,green,olive)
        block(p,q,x-side*12,y+1,z-6,4,3,6,steel,wall,mid)
        line(x-15,y+1.1,z-12,x+15,y+1.1,z-12,.8,light)
        line(x+15,y+1,z+12,x+15,y+16,z+12,.75,steel)
        line(x+15,y+15,z+12,x+15,y+16,z+12,1.15,beacon)
    end
    block(p,q,x,y+1,z,5,10,5,mid,steel,dark)
    block(p,q,x,y+11,z,7,2,7,light,glazing,shadow)
    if detailed then
        for i=-1,1,2 do
            line(x+i*4,y+1,z-5,x-i*4,y+11,z-5,.55,mid)
            line(x+i*4,y+1,z+5,x-i*4,y+11,z+5,.55,mid)
        end
    end
    -- Faceted radome. Only emit visible side faces. The cap converges
    -- above the centre of the turntable, even viewed from directly above.
    local count=detailed and 10 or 6
    for i=1,count do
        local a,b=2*math.pi*(i-1)/count,2*math.pi*i/count
        local u,v=math.cos(a),math.sin(a)
        local r,s=math.cos(b),math.sin(b)
        local dot=(p.x-x)*(u+r)+(p.z-z)*(v+s)
        local ink=u+r-v-s>1 and light or u+r-v-s> -1 and mid or dark
        if dot>16 then
            q(ink,x+u*5,y+13,z+v*5,x+r*5,y+13,z+s*5,x+r*9,y+19,z+s*9,x+u*9,y+19,z+v*9)
        end
        if dot+1.34*(p.y-y-19)>16 then
            q(ink==dark and mid or light,x+u*9,y+19,z+v*9,x+r*9,y+19,z+s*9,
                x+r*6,y+26,z+s*6,x+u*6,y+26,z+v*6)
        end
        if dot+4*(p.y-y-29)>0 then
            tri(light,x+u*6,y+26,z+v*6,x+r*6,y+26,z+s*6,x,y+29,z)
        end
    end
end
local function battery(p,o,quad,stroke,detailed)
    local x,y,z=o.x,o.floor,o.z
    local side=o.id%2==0 and 1 or -1
    local function tilt(a,b,h) return h+o.k*(a-x)+o.m*(b-z) end
    local function q(ink,a,b,c,d,e,f,g,h,i,j,k,l)
        quad(ink,a,tilt(a,c,b),c,d,tilt(d,f,e),f,g,tilt(g,i,h),i,j,tilt(j,l,k),l)
    end
    local function line(a,b,c,d,e,f,w,ink)
        stroke(a,tilt(a,c,b),c,d,tilt(d,f,e),f,w,ink)
    end
    if o.pad then
        y=o.pad
        block(p,q,x,o.foot,z,3.25,y-o.foot,5.5,apron,green,olive)
    end
    block(p,q,x,y-.12,z,2.15,1.02,4.3,olive,tracks,shadow)
    block(p,q,x,y+.9,z,1.95,1,3.7,roof,olive,green)
    if o.model=="sam" then
        block(p,q,x,y+1.9,z-2,1.7,1.35,1.4,green,glazing,steel)
        for i=-1,1 do line(x+i*1.1,y+2,z-.3,x+i*1.1,y+5,z+3.4,1,mid) end
    else
        block(p,q,x,y+1.9,z,1.5,1.15,1.8,olive,green,green)
        if o.model=="tank" then
            line(x,y+2.8,z,x+side*2,y+3.3,z+5.8,.33,tracks)
        else
            for i=-1,1,2 do line(x+i*.72,y+2.6,z,x+i*.72,y+5.3,z+side*2.7,.32,steel) end
        end
    end
    if detailed then
        line(x+1.45,y+2,z-1.5,x+1.45,y+4,z-1.5,.09,tracks)
        for j=-1,1,2 do line(x+j*1.95,y+1,z-4,x+j*1.95,y+1,z+4,.38,steel) end
    end
end
function G.draw(p,s,terrain,low,q,line,tri)
    local n=0
    for _,o in ipairs(s.friends) do
        if o.brillante and (o.health>0 or o.model=="esm") then
            local mast=o.model=="esm"
            local x,y,z=o.x-p.x,o.y-p.y,o.z-p.z
            local distance=x*x+y*y+z*z
            local d=x*p.fx+y*p.fy+z*p.fz
            if d> -28 and distance<(mast and 9800^2 or 3600^2)
                and abs(x*p.rx+y*p.ry+z*p.rz)<d*1.25+50
                and abs(x*p.ux+y*p.uy+z*p.uz)<d*.95+50
                and terrain.shot(p.x,p.y,p.z,x,y,z)>=1 then
                o.distance=distance
                n=n+1
                near[n]=o
            end
        end
    end
    for i=#near,n+1,-1 do near[i]=nil end
    table.sort(near,depthSort)
    for _,o in ipairs(near) do
        local d=o.distance
        local mast=o.model=="esm"
        if o.health<=0 then
            -- Only a scorched foundation remains. No dish or active tower.
            q(shadow,o.x-19,o.floor+.1,o.z-16,o.x+19,o.floor+.1,o.z-16,
                o.x+19,o.floor+.1,o.z+16,o.x-19,o.floor+.1,o.z+16)
        elseif d>(mast and 3450^2 or 1320^2) then
            local h=mast and 24 or 4
            local r=mast and 8 or 2
            line(o.x,o.floor,o.z,o.x,(o.pad or o.floor)+h,o.z,r,mast and mid or tracks)
            if mast then line(o.x,o.floor+14,o.z,o.x,o.floor+26,o.z,16,light) end
        elseif mast then radar(p,o,q,line,tri,d<(low and 950 or 1700)^2)
        else battery(p,o,q,line,d<(low and 350 or 600)^2) end
    end
end

AC6Brillante=G
