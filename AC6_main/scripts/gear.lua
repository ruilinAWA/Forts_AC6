-- F-16 tricycle gear in body coordinates. The rear atlas is baked from
-- the same links, tyres and axle positions as the external camera.
local G={points={},faces={}}
local pi,cos,sin=math.pi,math.cos,math.sin
local n,m=0,0
local function point(x,y,z)
    n=n+1
    local v=G.points[n] or {}
    v.x,v.y,v.z=x,y,z
    G.points[n]=v
    return v
end
local function tri(a,b,c,tone)
    m=m+1
    local f=G.faces[m] or {id=50000+m}
    f[1],f[2],f[3],f.tone=a,b,c,tone
    G.faces[m]=f
end
local function quad(a,b,c,d,col)
    tri(a,b,c,col)
    tri(c,d,a,col)
end
local function link(x,y,z,u,v,w,width,side)
    local a,b=point(x-width,y,z),point(x+width,y,z)
    local c,d=point(u+width,v,w),point(u-width,v,w)
    quad(a,b,c,d,side)
    local e,f=point(x,y,z-width),point(u,v,w-width)
    quad(a,e,f,d,4)
    quad(e,b,c,f,6)
end
local function wheel(x,y,z,r,w)
    local l=point(x-w,y,z)
    local h=point(x+w,y,z)
    local a,b
    for i=0,10 do
        local t=pi*i/5
        local c=point(x-w,y+r*cos(t),z+r*sin(t))
        local d=point(x+w,y+r*cos(t),z+r*sin(t))
        if a then
            quad(a,b,d,c,i==10 and 3 or 2)
            tri(l,a,c,1)
            tri(h,b,d,1)
        end
        a,b=c,d
    end
    for side=-1,1,2 do
        local outer=x+side*(w+.008)
        local hub=point(outer,y,z)
        local prev
        for i=0,6 do
            local t=pi*i/3
            local edge=point(outer,y+r*.48*cos(t),z+r*.48*sin(t))
            if prev then tri(hub,prev,edge,i%2==1 and 5 or 4) end
            prev=edge
        end
    end
end
G.paint={{24,29,33},{38,42,46},{55,61,65},{92,107,115},{155,169,175},{207,218,222}}
function G.pose(extension)
    if G.last==extension then return end
    G.last,n,m=extension,0,0
    local t=extension*pi*.5
    local a,b=sin(t),cos(t)
    for side=-1,1,2 do
        local x,y,z=side*(.36+.85*a),-.43-.804*a,-1.28+1.16*b
        link(side*.49,-.57,-1.28,x,y,z,.064,5)
        link(side*.60,-.56,-.52,x*.91,y+.06,z,.032,4)
        link(side*.72,-.55,-1.46,x,y+.09,z,.027,6)
        wheel(x,y,z,.29,.104)
    end
    local y,z=-.48-.824*a,3.49-.824*b
    link(0,-.48,3.49,0,y,z,.048,6)
    link(0,-.41,2.97,0,y+.13,z,.031,5)
    wheel(0,y,z,.22,.075)
end
AC6Gear=G
