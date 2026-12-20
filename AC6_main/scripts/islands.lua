-- A repeating chain of convex volcanic islands. Static vertices and palettes.
local D=AC6Draw
local clouds=AC6Clouds
local floor,min,max,sqrt,abs=math.floor,math.min,math.max,math.sqrt,math.abs
local T={}
local span=14400
local function wrap(d) return d-span*floor(d/span+.5) end
local function round(x) return floor(x+.5) end
local list,visible={},{}
local count=0
local seed=137
local function random()
    seed=(seed*251+97)%65521
    return seed/65521
end
local hues={{39,79,93},{51,103,112},{74,134,126},{120,161,126},{171,189,137},{224,229,208}}
local palette={}
for i=0,7 do
    local fog=i/8
    palette[i]={}
    for j,c in ipairs(hues) do
        palette[i][j]=Colour(round(c[1]*(1-fog)+188*fog),
            round(c[2]*(1-fog)+203*fog), round(c[3]*(1-fog)+201*fog),255)
    end
end

local function island(x,z,r,height)
    local a={x=x,z=z,r=r,h=height,ring={},tint={},peak={}}
    local rotation=random()*1.4
    for j=1,7 do
        local t=rotation+j*math.pi*2/7
        local dx,dz=math.cos(t),math.sin(t)
        a.ring[j]={ox=dx*r,oz=dz*r}
        a.tint[j]=min(5,max(1,round(3+dx*1.8+dz*.9)))
    end
    a.ring[8]=a.ring[1]
    -- Each lateral face of this exact heptagonal pyramid is a half-space.
    -- Local (x,z) on the base edge gives nx*x+nz*z=height.
    for j=1,7 do
        local v,u=a.ring[j],a.ring[j+1]
        local nx,nz=u.oz-v.oz,v.ox-u.ox
        local scale=height/(nx*v.ox+nz*v.oz)
        v.nx,v.nz=nx*scale,nz*scale
        v.norm=sqrt(1+v.nx*v.nx+v.nz*v.nz)
    end
    list[#list+1]=a
end
island(-660,1540,545,555)
island(655,1090,365,255)
island(1130,1720,510,630)
island(-1390,2070,390,310)
island(430,3520,680,650)
island(-460,3900,410,370)
for ix=-3,3 do
    for iz=-3,3 do
        local x,z=(ix+random()*.44-.22)*1980,(iz+random()*.44-.22)*1980
        if abs(x)>2400 or z< -800 or z>4800 then
            local r=265+random()*465
            island(x,z,r,r*(.52+random()*.74))
        end
    end
end

-- Cache a small neighbourhood for collision tests; every island within
-- reach of a wing or the chase boom remains inside the broad phase.
local nearby,nNearby,bx,bz={},0,nil,nil
local function region(p)
    if bx and abs(p.x-bx)<100 and abs(p.z-bz)<100 then return end
    bx,bz,nNearby=p.x,p.z,0
    for _,a in ipairs(list) do
        local x,z=wrap(a.x-bx),wrap(a.z-bz)
        if x*x+z*z<(a.r+200)^2 then
            nNearby=nNearby+1
            nearby[nNearby]=a
        end
    end
end
-- Clip a swept point against all seven planes and sea level. Returns
-- the fraction before first contact. The camera only queries this.
local function trace(x,y,z,dx,dy,dz,r,full)
    local limit=1
    if y<=r then return 0 end
    if y+dy<=r then limit=(y-r)/(-dy) end
    local items=full and list or nearby
    for i=1,full and #list or nNearby do
        local a=items[i]
        local ox,oz=wrap(x-a.x),wrap(z-a.z)
        if not full or (math.min(y,y+dy)<=a.h+r*2 and
            math.abs(ox)<=a.r+math.abs(dx)+r and math.abs(oz)<=a.r+math.abs(dz)+r) then
        local lo,hi=0,limit
        for j=1,7 do
            local q=a.ring[j]
            local gap=ox*q.nx+oz*q.nz+y-a.h-r*q.norm
            local v=dx*q.nx+dz*q.nz+dy
            if gap>0 then
                if v>=0 then lo=2 break end
                lo=max(lo,-gap/v)
            elseif v>0 then hi=min(hi,-gap/v) end
            if hi<lo then break end
        end
        if lo<=hi then limit=lo end
        end
    end
    return limit
end
function T.shot(x,y,z,dx,dy,dz)
    return trace(x,y,z,dx,dy,dz,.12,true)
end
function T.arm(p,dx,dy,dz)
    region(p)
    local t=trace(p.x,p.y,p.z,dx,dy,dz,.45)
    return t<1 and max(0,t-.04) or 1
end
-- Local hard points in the same units as the F-16 mesh. Camera orbit
-- and the visual field of view never enter the collision calculation.
local probes={{0,0,0,1},{0,-.15,7.96,.09},{0,0,5.35,.52},{0,-.08,-7.18,.51},
    {0,-1.03,2.66,.22},{0,1.14,3.37,.19},{0,3.33,-6.38,.09},{0,3.32,-5.04,.075}}
for side=-1,1,2 do
    for j=1,4 do
        probes[#probes+1]={side*1.19*j,.03,2.48-.98*j,.15}
        probes[#probes+1]={side*1.19*j,.03,-3.06,.15}
    end
    probes[#probes+1]={side*4.88,.03,-.65,.09}
    probes[#probes+1]={side*4.88,.03,-3.6,.16}
    probes[#probes+1]={side*3.13,-.26,-6.79,.21}
    probes[#probes+1]={side*.62,-1.39,-4.66,.09}
    probes[#probes+1]={side*4.04,-.47,-3.28,.13}
end
function T.step(p,keys,dt)
    region(p)
    if nNearby==0 and p.y>17 then
        AC6Flight.step(p,keys,dt)
        return false
    end
    return T.sweep(p,keys,dt,trace,AC6Flight.reset)
end
-- Both maps use the same airframe and continuous wing/nose sweeps.
function T.sweep(p,keys,dt,trace,reset)
    for _,v in ipairs(probes) do
        v.x=p.x+v[1]*p.rx+v[2]*p.ux+v[3]*p.fx
        v.y=p.y+v[1]*p.ry+v[2]*p.uy+v[3]*p.fy
        v.z=p.z+v[1]*p.rz+v[2]*p.uz+v[3]*p.fz
    end
    AC6Flight.step(p,keys,dt)
    for i,v in ipairs(probes) do
        local x=p.x+v[1]*p.rx+v[2]*p.ux+v[3]*p.fx
        local y=p.y+v[1]*p.ry+v[2]*p.uy+v[3]*p.fy
        local z=p.z+v[1]*p.rz+v[2]*p.uz+v[3]*p.fz
        local hit,surface=trace(v.x,v.y,v.z,x-v.x,y-v.y,z-v.z,v[4])
        if hit>=1 and i>1 then
            hit,surface=trace(p.x,p.y,p.z,x-p.x,y-p.y,z-p.z,v[4])
        end
        if hit<1 then
            if p.easyFlight and (surface=="ground" or surface=="hill") then
                p.damage=math.min(100,(p.damage or 0)+5)
                if p.damage>=100 then return true end
                AC6Flight.bounce(p,surface=="hill")
                return false
            end
            reset(p)
            return true
        end
    end
    return false
end

local function collect(p)
    count=0
    local slope=D.cx/D.focal
    for i=1,#list do
        local a=list[i]
        local x,z=wrap(a.x-p.x),wrap(a.z-p.z)
        local dist=x*x+z*z
        if dist<6600*6600 then
            local y=a.h*.5-p.y
            local d=x*p.fx+y*p.fy+z*p.fz
            local bound=a.r+a.h*.5
            if d+bound>5 and abs(x*p.rx+y*p.ry+z*p.rz)<d*slope+bound*(1+slope)
                and abs(x*p.ux+y*p.uy+z*p.uz)<d*.66+bound*1.66 then
                a.dx,a.dz,a.dist=x,z,dist
                local j=count+1
                while j>1 and visible[j-1].dist>dist do
                    visible[j]=visible[j-1]
                    j=j-1
                end
                visible[j]=a
                count=count+1
            end
        end
    end
    return true
end
local near=.4
local function project(v,p,x,y,z)
    local depth=x*p.fx+y*p.fy+z*p.fz
    v.d=depth
    v.u=x*p.rx+y*p.ry+z*p.rz
    v.v=x*p.ux+y*p.uy+z*p.uz
    if depth>=near then
        local k=D.focal/depth
        v.x=round(D.cx+v.u*k)
        v.y=round(D.cy-v.v*k)
    end
end

local function face(a,b,c,z,col,snow)
    local ax,ay,bx,by,cx,cy=a.x,a.y,b.x,b.y,c.x,c.y
    if (bx-ax)*(cy-ay)>=(by-ay)*(cx-ax) then return end
    D.tri(ax,ay,bx,by,cx,cy,z,col)
    if snow then
        D.tri(round(cx+(ax-cx)*.22),round(cy+(ay-cy)*.22),
            round(cx+(bx-cx)*.22),round(cy+(by-cy)*.22),cx,cy,z-.08,snow)
    end
end
local clipped={{},{},{},{}}
local function clipEdge(a,b,n)
    if (a.d>=near)~=(b.d>=near) then
        local t=(near-a.d)/(b.d-a.d)
        n=n+1
        local v=clipped[n]
        v.x=round(D.cx+(a.u+(b.u-a.u)*t)*(D.focal/near))
        v.y=round(D.cy-(a.v+(b.v-a.v)*t)*(D.focal/near))
    end
    if b.d>=near then
        n=n+1
        clipped[n].x,clipped[n].y=b.x,b.y
    end
    return n
end

local function mountain(a,p,z)
    local d=sqrt(a.dist)
    local colors=palette[min(7,floor(d/840))]
    local peak=a.peak
    project(peak,p,a.dx,a.h-p.y,a.dz)
    if d>3550 and p.y<d*.5 then
        -- Distant silhouette: two slopes share a projected base.
        local v,m,u=a.ring[1],a.ring[2],a.ring[3]
        local x,t=a.dz*a.r/d,-a.dx*a.r/d
        project(v,p,a.dx-x,-p.y,a.dz-t)
        project(m,p,a.dx*.95,-p.y,a.dz*.95)
        project(u,p,a.dx+x,-p.y,a.dz+t)
        if min(v.d,u.d,peak.d,m.d)>=near then
            face(v,m,peak,z,colors[2])
            face(m,u,peak,z,colors[4])
        end
        return
    end
    for j=1,7 do
        local v=a.ring[j]
        project(v,p,a.dx+v.ox,-p.y,a.dz+v.oz)
    end
    for j=1,7 do
        local v,u=a.ring[j],a.ring[j+1]
        local color=colors[a.tint[j]]
        if min(v.d,u.d,peak.d)>=near then
            face(v,u,peak,z,color,a.h>520 and d<3900 and colors[6])
        elseif max(v.d,u.d,peak.d)>=near then
            local n=clipEdge(u,peak,clipEdge(v,u,clipEdge(peak,v,0)))
            if n>=3 then face(clipped[1],clipped[2],clipped[3],z,color) end
            if n==4 then face(clipped[1],clipped[3],clipped[4],z,color) end
        end
    end
end

function T.draw(p,low)
    collect(p)
    D.sea(p,low)
    clouds.prepare(p,low)
    for j=min(count,low and 6 or 12),1,-1 do
        local a=visible[j]
        local y=a.h*.35-p.y
        clouds.untilRange(sqrt(a.dist+y*y))
        mountain(a,p,-56+j)
    end
    clouds.untilRange(0)
    clouds.haze()
    return true
end
AC6Islands=T
