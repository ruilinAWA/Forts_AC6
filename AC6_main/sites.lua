-- M01 landmarks. Ground-unit clusters fix local coordinates; the guide
-- identifies the districts, not exact world coordinates or airport dimensions.
local S={
    airport={x=-7700,z=2200,apron=320},capitol={x=12000,z=-172},radio={x=14936,z=3540}
}
local A=S.airport
local field=Colour(86,117,87,255)
local edge=Colour(118,137,101,255)
local concrete=Colour(139,148,144,255)
local tarmac=Colour(57,68,77,255)
local rubber=Colour(46,55,59,255)
local paint=Colour(230,233,215,255)
local yellow=Colour(233,193,84,255)
local roof=Colour(167,187,190,255)
local wall=Colour(102,119,125,255)
local door=Colour(46,62,74,255)
local beacon=Colour(255,104,83,255)
local function slab(x,z,dx,dz,color,quad)
    quad(color,x-dx,0,z-dz,x+dx,0,z-dz,x+dx,0,z+dz,x-dx,0,z+dz)
end
function S.install(add,obstacle)
    local function block(x,z,w,h,d,role)
        add({kind="facility",role=role,x=x,y=h/2,z=z,w=w,d=d,h=h,r=w+d+h})
        obstacle(x-w,x+w,0,h,z-d,z+d,0,role)
    end
    for i=-2,2 do block(A.x+i*222,A.z+516,84,29,62,"hangar") end
    block(A.x+725,A.z+434,14,56,14,"tower")
    block(A.x-990,A.z+410,146,21,42,"terminal")
    block(A.x-825,A.z+478,44,15,44,"terminal")
    local r,g=S.radio,S.capitol
    block(r.x,r.z+120,85,31,46,"studio")
    block(r.x+115,r.z+120,6,176,6,"mast")
    block(g.x,g.z+153,125,39,52,"capitol")
    block(g.x,g.z+233,48,76,28,"cupola")
end
function S.building(o,eye,low,quad,line)
    local x,z,w,d,h=o.x,o.z,o.w,o.d,o.h
    local x0,x1,z0,z1=x-w,x+w,z-d,z+d
    local role=o.role
    if role=="mast" then
        line(x,0,z,x,h,z,9,wall)
        for i=1,5,2 do line(x,i*26,z,x,i*26+25,z,10,beacon) end
        line(x-20,139,z,x+20,139,z,4,paint)
        return
    end
    if eye.y>800 or o.range>2350 then
        quad(roof,x0,h,z0,x1,h,z0,x1,h,z1,x0,h,z1)
        return
    end
    local front=eye.z<z0
    local a=eye.x<x and x0 or x1
    local b=front and z0 or z1
    if eye.x<x0 or eye.x>x1 then quad(wall,a,0,z0,a,h,z0,a,h,z1,a,0,z1) end
    if front or eye.z>z1 then
        quad(concrete,x0,0,b,x1,0,b,x1,h,b,x0,h,b)
        if not low and o.range<2400 then
            if role=="hangar" and front then
                quad(door,x0+12,0,b,x1-12,0,b,x1-12,h-6,b,x0+12,h-6,b)
                line(x,0,b,x,h-6,b,3,wall)
            elseif role=="capitol" then
                for i=-5,5 do line(x+i*18,0,b,x+i*18,h,b,7,paint) end
            else line(x0,h*.74,b,x1,h*.74,b,h*.18,door) end
        end
    end
    if eye.y>h then quad(roof,x0,h,z0,x1,h,z0,x1,h,z1,x0,h,z1) end
    if role=="tower" then
        line(x,h-9,z,x,h,z,41,door)
        line(x,h,z,x,h+2,z,44,roof)
        line(x,h+2,z,x,h+13,z,2,beacon)
    end
end
-- Render after regional roads, before the sorted buildings and smoke.
function S.ground(p,low,quad,line)
    local x,z=A.x,A.z
    local dist=(p.x-x)^2+(p.z-z)^2+p.y^2
    if dist>13000^2 then return end
    if dist>6700^2 then
        slab(x,z,1500,38,tarmac,quad)
        return
    end
    slab(x,z+186,1760,484,field,quad)
    slab(x,z,1550,63,edge,quad)
    slab(x,z,1500,38,tarmac,quad)
    slab(x,z+192,1410,17,concrete,quad)
    slab(x-100,z+365,1090,145,concrete,quad)
    for i=-2,2 do
        local u=x+i*690
        slab(u,z+113,16,75,concrete,quad)
        if math.abs(i)<2 then slab(u,z+214,17,10,concrete,quad) end
    end
    if low or dist>4200^2 then
        line(x-1470,.2,z,x+1470,.2,z,2,paint)
        return
    end
    line(x-1380,.2,z+192,x+1380,.2,z+192,1.7,yellow)
    for i=-2,2 do
        local u=x+i*690
        line(u,.2,z+38,u,.2,z+192,1.7,yellow)
        line(x+i*222,.2,z+244,x+i*222,.2,z+451,2,yellow)
    end
    for sign=-1,1,2 do
        local u=x+sign*1480
        line(x-1500,.2,z+sign*35,x+1500,.2,z+sign*35,1.8,paint)
        for j=-4,4 do
            if j~=0 then line(u-sign*58,.2,z+7*j,u-sign*2,.2,z+7*j,3.6,paint) end
        end
        for side=-1,1,2 do
            local v=z+side*17
            line(u-sign*311,.2,v,u-sign*249,.2,v,6,paint)
            line(u-sign*207,.2,z+side*5,u-sign*602,.2,z+side*5,3,rubber)
        end
    end
    for i=-13,13 do
        line(x+100*i-26,.2,z,x+100*i+26,.2,z,2,paint)
    end
end
function S.chart(paintMap)
    local x,z=A.x,A.z
    paintMap("runway",{x-1500,z,x+1500,z})
    paintMap("apron",{x-1190,z+220,x+990,z+220,x+990,z+510,x-1190,z+510})
end
AC6Sites=S
