-- In-flight visual LOD. Reuse the actual wingtip mesh, including the four
-- fins, cap and nose. Scratch buffers are shared across every projected round.
local D,M=AC6Draw,AC6Mesh
local R={}
local sqrt,min,max,floor,abs=math.sqrt,math.min,math.max,math.floor,math.abs
local function round(v) return floor(v+.5) end
local vertices,faces,index={},{},{}
local origin=M.mounts[1]
for _,f in ipairs(M.faces) do
    if f.mount==1 then
        local face={both=f[8]}
        for j=1,3 do
            local v=f[j]
            if not index[v] then
                local t={x=v.x-origin.x,y=v.y-origin.y,z=v.z-origin.z}
                vertices[#vertices+1]=t
                index[v]=t
            end
            face[j]=index[v]
        end
        local rgb=M.paint[f[4]]
        local light=.72+.38*max(0,f[6]-.32*f[5])
        face.color=Colour(round(light*rgb[1]),round(light*rgb[2]),round(light*rgb[3]),255)
        faces[#faces+1]=face
    end
end
local white=Colour(255,255,255,255)
local metal=Colour(194,209,222,255)
local shade=Colour(124,143,156,255)
local fin=Colour(78,96,111,255)
local nozzle=Colour(55,61,69,255)
local fire=Colour(255,182,82,249)
local olive=Colour(119,129,87,255)
local drab=Colour(72,79,53,255)
local flame=Colour(255,134,62,245)
local flameCore=Colour(255,233,154,246)
local smoke=Colour(202,194,181,127)
local puff=D.texture("hud_w_exhaust")
local trails={}
for i=0,47 do trails[i]=D.texture("hud_w_trail"..i) end
R.trails=trails
local length=16
local fade={}
for i=1,length do fade[i]=Colour(230,238,244,round(203*(1-(i-1)/length))) end
function R.sample(a)
    local i=a.samples%length+1
    local t=a.trail[i] or {}
    t.x,t.y,t.z=a.x-1.47*a.fx,a.y-1.47*a.fy,a.z-1.47*a.fz
    a.trail[i]=t
    a.samples=a.samples+1
end

-- Match the aircraft's longer virtual lens at the rail. Blend to the scene
-- lens over the first 55 units, so the store never jumps between cameras.
local function project(p,c,x,y,z)
    local a,b,d=x-c.x,y-c.y,z-c.z
    local depth=a*c.fx+b*c.fy+d*c.fz
    if depth<1 then return end
    local k=D.focal/depth
    local u=D.cx+(a*c.rx+b*c.ry+d*c.rz)*k
    local v=D.cy-(a*c.ux+b*c.uy+d*c.uz)*k
    if c.chase and depth<90 then
        a,b,d=x-p.x,y-p.y,z-p.z
        local q=min(1,max(0,(sqrt(a*a+b*b+d*d)-8)/55))
        if q<1 then
            q=q*q*(3-2*q)
            local focus,range,cy,offset=D.chaseLens(p,c)
            local h=a*c.fx+b*c.fy+d*c.fz
            range=range+h
            if range>1 then
                local sx=D.cx+focus*(a*c.rx+b*c.ry+d*c.rz)/range
                local sy=cy-(focus*(a*c.ux+b*c.uy+d*c.uz)+offset*h)/range
                return sx+(u-sx)*q,sy+(v-sy)*q,focus/range*(1-q)+k*q
            end
        end
    end
    return u,v,k
end
-- At chase distance the casing spans only 2-10 pixels. Project its two
-- end sections and nose, plus four actual fin tips in the launch frame.
-- Reconstruct the silhouette instead of submitting hidden cylinder faces.
local function slim(p,c,a,rx,ry,rz,ux,uy,uz,x,y,s)
    local fx,fy,fz=a.fx,a.fy,a.fz
    local bx,by,bz=a.x+fx*1.04,a.y+fy*1.04,a.z+fz*1.04
    local u,v,k=project(p,c,bx,by,bz)
    if not u then return end
    local dx,dy=u-x,v-y
    local length=sqrt(dx*dx+dy*dy)
    local bomb=a.profile and a.profile.bomb
    local r=max(.65,s*(bomb and .17 or .078))
    if r>=1 then
        -- The projected fins also rotate when the missile flies along
        -- the line of sight, where a screen-space roll is undefined.
        local tx,ty,tz=a.x-fx*1.42,a.y-fy*1.42,a.z-fz*1.42
        local j,l=project(p,c,a.x-fx*.88,a.y-fy*.88,a.z-fz*.88)
        if j then
            for sign=-1,1,2 do
                local ax,ay,az=(rx+sign*ux)*.174,(ry+sign*uy)*.174,(rz+sign*uz)*.174
                for side=-1,1,2 do
                    local h,g=project(p,c,tx+side*ax,ty+side*ay,tz+side*az)
                    if h then
                        local sx,sy=h-x,g-y
                        local scale=1.1*r/max(1,sqrt(sx*sx+sy*sy))
                        D.tri(round(x+sy*scale),round(y-sx*scale),round(h),round(g),
                              round(j-sy*scale),round(l+sx*scale),-61,fin)
                    end
                end
            end
        end
    end
    if length>.5 then
        local nx,ny=-dy/length,dx/length
        local t=max(.6,k*.082)
        local x0,y0,x1,y1=round(x+nx*r),round(y+ny*r),round(x-nx*r),round(y-ny*r)
        local u0,v0,u1,v1=round(u+nx*t),round(v+ny*t),round(u-nx*t),round(v-ny*t)
        D.tri(x0,y0,x1,y1,u1,v1,-61,bomb and drab or shade)
        D.tri(x0,y0,u1,v1,u0,v0,-61,bomb and olive or metal)
        local h,g=project(p,c,bx+.47*fx,by+.47*fy,bz+.47*fz)
        if h then D.tri(u0,v0,u1,v1,round(h),round(g),-61,bomb and olive or white) end
    end
    if not a.lit or length<r then
        local rear=s>=k
        local radius=rear and r or max(.6,.082*k)
        D.sprite(1,round((rear and x or u)-radius),round((rear and y or v)-radius),
                 round(2*radius),round(2*radius),-61,rear and nozzle or metal)
    end
end
local function body(p,c,a,x,y,s,k)
    local fx,fy,fz=a.fx,a.fy,a.fz
    local rx,ry,rz=a.uy*fz-a.uz*fy,a.uz*fx-a.ux*fz,a.ux*fy-a.uy*fx
    local len=sqrt(rx*rx+ry*ry+rz*rz)
    if len<.001 then rx,ry,rz=a.rx,a.ry,a.rz
    else rx,ry,rz=rx/len,ry/len,rz/len end
    local ux,uy,uz=fy*rz-fz*ry,fz*rx-fx*rz,fx*ry-fy*rx
    if max(k,s)<80 or a.store then
        slim(p,c,a,rx,ry,rz,ux,uy,uz,x,y,s)
        return
    end
    for _,v in ipairs(vertices) do
        local u,w=project(p,c,a.x+rx*v.x+ux*v.y+fx*v.z,
            a.y+ry*v.x+uy*v.y+fy*v.z,a.z+rz*v.x+uz*v.y+fz*v.z)
        if not u then return end
        v.u,v.v=round(u),round(w)
    end
    for _,f in ipairs(faces) do
        local j,k,l=f[1],f[2],f[3]
        local area=(k.u-j.u)*(l.v-j.v)-(k.v-j.v)*(l.u-j.u)
        if area>0 or (area<0 and f.both) then
            D.tri(j.u,j.v,k.u,k.v,l.u,l.v,-61,f.color)
        end
    end
end
local function stamp(id,x,y,w,color)
    local n=max(1,round(w))
    D.sprite(id,round(x-n*.5),round(y-n*.5),n,n,-61,color)
end
local function streak(rays,x,y,u,v,color)
    local dx,dy=u-x,v-y
    local width=sqrt(dx*dx+dy*dy)
    if width>2 and width<D.w*.8 then
        stamp(rays[round(math.atan2(dy,dx)*24/math.pi)%24],(x+u)*.5,(y+v)*.5,width,color)
    end
end
local function trail(p,c,a,x,y,k,budget)
    -- Retain the actual swept path. Combine nearby samples on the same
    -- track, keeping the near end attached to the nozzle even in a turn.
    local stride=k<2 and 4 or k<12 and 3 or 2
    for i=1,min(length,a.samples),stride do
        if budget<=0 then break end
        local t=a.trail[(a.samples-i)%length+1]
        local u,v,s=project(p,c,t.x,t.y,t.z)
        if not u or s>100 then break end
        local dx,dy=u-x,v-y
        if abs(dx)+abs(dy)>2 then
            -- Short spans keep the plume narrow even in a broadside fly-by.
            local width=sqrt(dx*dx+dy*dy)
            local n=min(budget,12,1+floor(width/100))
            local id=trails[round(math.atan2(dy,dx)*48/math.pi)%48]
            for j=1,n do
                local t=(j-.5)/n
                stamp(id,x+dx*t,y+dy*t,min(190,width*1.28/n),fade[i])
            end
            if width<28 and s>1.2 and (i==1 or width>9) then
                stamp(puff,u,v,min(16,(.62+i*.16)*s),fade[i])
            end
            budget=budget-n
        end
        x,y=u,v
    end
    return budget
end
-- Project the back of the plume only as far as the camera plane. Draw
-- the hot core near the nozzle, a diffused flame and the cooling exhaust
-- on the same projected axis. No trail history or per-shot mesh required.
local function rocketTrail(p,c,a,x,y,budget)
    local depth=(a.x-c.x)*c.fx+(a.y-c.y)*c.fy+(a.z-c.z)*c.fz
    local cosine=a.fx*c.fx+a.fy*c.fy+a.fz*c.fz
    local span=min(410,a.travel)
    if cosine>0 then span=min(span,(depth-8)/cosine) end
    if span<=2 then return budget end
    local u,v=project(p,c,a.x-a.fx*span,a.y-a.fy*span,a.z-a.fz*span)
    if not u then return budget end
    local dx,dy=u-x,v-y
    local length=sqrt(dx*dx+dy*dy)
    if length<2 then return budget end
    local id=trails[round(math.atan2(dy,dx)*48/math.pi)%48]
    local tail=min(length,D.h*.46)
    local hot=min(tail,260,tail*min(1,160/span))
    dx,dy=dx/length,dy/length
    if tail-hot>5 and budget>=3 then
        local mid=(tail+hot)*.5
        stamp(id,x+dx*mid,y+dy*mid,(tail-hot)*1.28,smoke)
        budget=budget-1
    end
    stamp(id,x+dx*hot*.5,y+dy*hot*.5,hot*1.28,flame)
    stamp(id,x+dx*hot*.23,y+dy*hot*.23,hot*.61,flameCore)
    return budget-2
end
function R.draw(p,c,shots,rays,spark,budget)
    budget=budget or 52
    for i=#shots,1,-1 do
        local a=shots[i]
        if a.kind~=0 then
            local x,y,k=project(p,c,a.x,a.y,a.z)
            if x and x>-k*2 and x<D.w+k*2 and y>-k*2 and y<D.h+k*2 then
                local u,v,s=project(p,c,a.x-a.fx*1.47,a.y-a.fy*1.47,a.z-a.fz*1.47)
                if u then
                    if a.lit and budget>0 then
                        if a.store=="RCL" then
                            budget=rocketTrail(p,c,a,u,v,budget)
                        else budget=trail(p,c,a,u,v,s,budget) end
                    end
                    if a.fragment then
                        stamp(1,x,y,min(5,max(1,k*.25)),olive)
                    elseif k>=11 then body(p,c,a,u,v,s,k)
                    elseif k>=1 then
                        local l,m=project(p,c,a.x+a.fx*1.5,a.y+a.fy*1.5,a.z+a.fz*1.5)
                        local bomb=a.profile and a.profile.bomb
                        local bodyInk=bomb and olive or metal
                        if l then streak(rays,u,v,l,m,bodyInk) end
                        stamp(1,x,y,max(1,(bomb and .34 or .17)*k),bodyInk)
                    end
                    if a.lit then
                        stamp(spark,u,v,min(44,max(3,s*.91)),fire)
                        if s>3 then stamp(spark,u,v,min(18,s*.38),white) end
                    end
                end
            end
        end
    end
    return budget
end
AC6Missile=R
