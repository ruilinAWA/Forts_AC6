-- Vitoze air base. Metres, +Z north. Separate pavement and obstacle data
-- so the map, runway roll and the camera all use the same footprint.
local A={threshold=-180,finish=2320,width=60}
local abs,min,max,floor=math.abs,math.min,math.max,math.floor
local function rgb(r,g,b) return Colour(r,g,b,255) end
local grass,verge=rgb(78,88,65),rgb(99,99,74)
local asphalt,track,shoulder=rgb(58,67,69),rgb(51,59,61),rgb(83,89,87)
local seams,dash=rgb(65,74,75),rgb(185,196,186)
local ramp,paint,amber=rgb(118,124,119),rgb(213,217,202),rgb(236,186,68)
local door,shade=rgb(48,62,68),rgb(73,83,86)
local signal,bulb=rgb(227,89,60),rgb(255,226,149)
local white,shed=rgb(255,255,255),rgb(199,212,209)
local boxes,models,visible={},{},{}
local function block(x,z,w,d,h,base)
    boxes[#boxes+1]={l=x-w/2,r=x+w/2,s=z-d/2,n=z+d/2,h=h,y=base or 0}
end
local function model(x,y,z,span,color,tower)
    models[#models+1]={x=x,y=y,z=z,size=span,color=color,tower=tower,index=#models+1}
end
local function hangar(x,z,w,d,h,color)
    block(x,z,w,d,h)
    model(x,h/2,z,146*w/106,color or white)
end
-- Collision remains in world coordinates, independent of the view profile.
for j=0,5 do
    hangar(-415,195+j*122,106,88,18)
    hangar(-502,178+j*122,48,42,8,shed)
end
block(-325,1030,68,188,13)
block(-325,1030,70,190,11,8)
for j=-1,1 do model(-325,6.5,1030+j*62,104,white) end
block(-224,893,14,14,35)
block(-224,893,24,24,42,35)
block(-224,893,26,26,44,42)
model(-224,28.5,893,68,white,true)
for i=0,3 do hangar(-378,1240+i*100,76,64,15) end
for i=0,2 do hangar(280,1770+i*120,68,60,12,shed) end

-- Slab intersection handles camera arms, high-speed rounds and airframe probes.
local function slab(x,dx,a,b,lo,hi)
    if abs(dx)<.000001 then
        if x<a or x>b then return 1,0 end
        return lo,hi
    end
    local t,u=(a-x)/dx,(b-x)/dx
    return max(lo,min(t,u)),min(hi,max(t,u))
end
function A.hit(x,y,z,dx,dy,dz,r,limit,eastRamp)
    -- The return strip has the tower and main apron to pilot right.
    -- Transform the whole swept segment into the common runway frame.
    if eastRamp then x,dx=-x,-dx end
    if min(y,y+dy)>44+r or min(x,x+dx)>320+r or max(x,x+dx)<-530-r
        or min(z,z+dz)>2050+r or max(z,z+dz)<100-r then return limit end
    for _,o in ipairs(boxes) do
        local a,b=slab(x,dx,o.l-r,o.r+r,0,limit)
        if a<=b then a,b=slab(z,dz,o.s-r,o.n+r,a,b) end
        if a<=b then a,b=slab(y,dy,o.y-r,o.h+r,a,b) end
        if a<=b then limit=a end
    end
    return limit
end
function A.chart(add)
    -- Keep a readable width even on the 52 km overview.
    add("apron",{-560,0,-140,0,-140,1640,-560,1640})
    add("runway",{-92,A.threshold,92,A.threshold,92,A.finish,-92,A.finish})
end
local profiles={}
for i=0,16 do
    local row={}
    for j=0,35 do row[j]=AC6Draw.texture("bay/vitoze/b"..i.."_"..j) end
    profiles[i]=row
end
-- Low level and elevated views from the south end of the runway.
A.approachArt={profiles[7][0],profiles[14][0],profiles[3][0],profiles[13][0]}
local function further(a,b)
    if a.distance==b.distance then return a.index<b.index end
    return a.distance>b.distance
end
-- The projected local vertical determines bank even off the optical axis.
-- Overhead, use the ridge line instead of the foreshortened vertical.
local function buildings(p,stamp,side)
    local n=0
    for _,o in ipairs(models) do
        local x,y,z=o.x*side-p.x,o.y-p.y,o.z-p.z
        local d=x*p.fx+y*p.fy+z*p.fz
        local u=x*p.rx+y*p.ry+z*p.rz
        if d>1 and abs(u)<d*1.25+o.size then
            local v=x*p.ux+y*p.uy+z*p.uz
            local flat=x*x+z*z
            local slope=y*y
            local level=slope>flat*.36 and 2 or slope>flat*.022 and 1 or 0
            local angle=math.atan2(p.ry*d-u*p.fy,p.uy*d-v*p.fy)
            local profile
            if slope>flat*3 then
                profile=o.tower and 16 or 12
                angle=math.atan2(v*p.fz-p.uz*d,p.rz*d-u*p.fz)
            elseif o.tower then profile=13+level
            else
                local aspect=abs(z)<abs(x)*.414 and 0 or abs(x)<abs(z)*.414 and 3
                    or x*z>0 and 1 or 2
                profile=level*4+aspect
            end
            o.tex=profiles[profile][floor(angle*18/math.pi+.5)%36]
            o.distance=flat+slope
            n=n+1
            visible[n]=o
        end
    end
    for i=#visible,n+1,-1 do visible[i]=nil end
    table.sort(visible,further)
    for _,o in ipairs(visible) do
        stamp(o.tex,o.x*side,o.y,o.z,o.size,o.size,o.color)
    end
end
function A.draw(p,low,q,line,stamp,eastRamp)
    local range=max(abs(p.x),abs(p.z-1070)-1250,p.y)
    if range>16000 then return end
    local sign=eastRamp and -1 or 1
    local function rect(col,l,r,s,n)
        if eastRamp then l,r=-r,-l end
        local h=(col==paint or col==dash or col==seams) and .01 or 0
        q(col,l,h,s,r,h,s,r,h,n,l,h,n)
    end
    local s,n=A.threshold,A.finish
    rect(grass,-560,348,s-130,n+150)
    rect(verge,-74,74,s-50,n+50)
    rect(ramp,-475,-133,50,1600)
    rect(shoulder,-158,-124,s,n)
    rect(shoulder,130,156,1410,2100)
    rect(ramp,152,270,1670,2100)
    for _,z in ipairs({-125,450,1080,1590,2060,2260}) do
        rect(shoulder,-144,(z==1590 or z==2060) and 152 or 0,z-17,z+17)
        if range<3800 then
            line(-141*sign,0,z,(z==1590 or z==2060) and 143*sign or 0,0,z,1,amber)
        end
    end
    if range<3800 then
        line(-141*sign,0,s,-141*sign,0,n,1,amber)
        for j=0,5 do line(-363*sign,0,195+j*122,-141*sign,0,195+j*122,.6,amber) end
    end
    AC6Draw.landBand("apron")
    local w=A.width/2
    rect(shoulder,-w-8,w+8,s,n)
    rect(asphalt,-w,w,s,n)
    if range<4400 then
        for side=-1,1,2 do
            if side==1 then AC6Draw.landBand("west",true) end
            local edge=side*(w-1)
            -- A long narrow diagonal face can expand into a white wedge
            -- at an oblique angle. Use the line mask beyond the threshold.
            if range>120 then
                line(edge,0,s,edge,0,n,.55,dash)
            else
                local a,b=max(s,p.z-120),min(n,p.z+120)
                if a>b then line(edge,0,s,edge,0,n,.55,dash)
                else
                    rect(paint,edge-.3,edge+.3,a,b)
                    if a>s then line(edge,0,s,edge,0,a,.55,dash) end
                    if b<n then line(edge,0,b,edge,0,n,.55,dash) end
                    rect(track,side*4,side*9,a,b)
                end
            end
            for _,z in ipairs({s+28,n-54}) do
                if range>1150 or abs(p.z-z)>1500 then
                    line(side*4,0,z+13,side*24,0,z+13,12,dash)
                else
                    for j=1,5 do
                        local x=side*j*4.6
                        rect(paint,x-1.4,x+1.4,z,z+26)
                    end
                end
            end
            for _,z in ipairs({s+310,n-355}) do
                rect(paint,side*11,side*15,z,z+45)
            end
        end
        AC6Draw.landBand("edges")
        if range<1550 then
            if range<260 and p.z>s-200 and p.z<n+30 then
                for j=-3,3 do
                    local x=j*7+.9
                    rect(seams,x-.055,x+.055,max(s,p.z-30),min(n,p.z+255))
                end
            end
            for z=-62,n-75,55 do
                if range>220 or abs(z-p.z)>310 then
                    if not low or z%110<55 then line(0,0,z,0,0,z+33,1,dash) end
                else
                    rect(dash,-.34,.34,z,z+33)
                    if abs(z-p.z)<180 then
                        for side=-1,1,2 do
                            local x=side*17
                            rect(paint,x-.46,x+.46,z+6,z+21)
                        end
                    end
                end
            end
            AC6Draw.landBand("paint")
            for j=1,6 do
                local z=35+j*230
                for side=-1,1,2 do
                    local x=side*34
                    if range<470 and abs(z-p.z)<750 then
                        stamp(1,x,1.1,z,2.2,2.2,door)
                        stamp(220+7-j,x,1.1,z,1.2,1.65,paint)
                    end
                end
            end
            for z=s,n,60 do
                if range<400 and abs(z-p.z)<(low and 360 or 620) then
                    for side=-1,1,2 do stamp(1,side*31,.14,z,.48,.24,bulb) end
                end
            end
        else
            line(0,0,s,0,0,n,1,paint)
        end
        AC6Draw.landBand("lights")
        for j=0,6 do
            local z=j*325
            line(-183*sign,0,z,-183*sign,23,z,.65,shade)
            line(-183*sign,23,z-3,-183*sign,23,z+3,1.8,bulb)
        end
        for _,z in ipairs({s-35,n+35}) do
            if range<700 and abs(z-p.z)<1300 then
                for j=-4,4 do stamp(1,j*7,.6,z,1.5,1,signal) end
            end
        end
        AC6Draw.landBand("approach")
        buildings(p,stamp,sign)
    end
end
AC6Airfield=A
