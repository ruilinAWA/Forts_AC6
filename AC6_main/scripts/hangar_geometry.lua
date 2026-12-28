-- Projection for the flight line. Distances are metres, +Y up, +Z nose.
-- Uses the same solid, corner and line coverage masks as the flight renderer.
-- No hangar images, video controls or second UI root.
local G={}
local D=AC6Draw
local sin,cos,sqrt,abs,min,max,floor=math.sin,math.cos,math.sqrt,math.abs,math.min,math.max,math.floor
local near=.32
local left,top,right,bottom,scale
local eyeX,eyeY,eyeZ,fx,fz,cp,sp,focal,cx,cy
local sx,sy,sz=1,1,1
local disc=D.texture("hud_r_esm")
local falloff=D.texture("menu/hangar_ui/falloff")
local colors={}
function G.ink(r,g,b,a)
    a=a or 255
    local key=((r*256+g)*256+b)*256+a
    local c=colors[key]
    if not c then c=Colour(r,g,b,a) colors[key]=c end
    return c
end
function G.camera(x,y,z,yaw,pitch,lens,px,py)
    scale=min(D.w/1920,D.h/1080)
    left,top=(D.w-1920*scale)*.5,(D.h-1080*scale)*.5
    right,bottom=D.w-left,D.h-top
    cx,cy=left+px*scale,top+py*scale
    fx,fz,cp,sp,focal=cos(yaw),sin(yaw),cos(pitch),sin(pitch),lens*scale
    G.x,G.y,G.z,G.scale=x,y,z,scale
    G.fx,G.fz=fx,fz
    G.localSpace(0,0,0)
end
function G.localSpace(x,y,z,width,height,length)
    sx,sy,sz=width or 1,height or 1,length or 1
    eyeX,eyeY,eyeZ=(G.x-x)/sx,(G.y-y)/sy,(G.z-z)/sz
    G.ex,G.ey,G.ez=eyeX,eyeY,eyeZ
end
local function project(x,y,z)
    x,y,z=(x-eyeX)*sx,(y-eyeY)*sy,(z-eyeZ)*sz
    local q=x*fx+z*fz
    return x*fz-z*fx,-sp*q-cp*y,cp*q-sp*y
end
G.project=project
function G.pixel(x,y,z)
    local a,b,d=project(x,y,z)
    if d<near then return end
    local k=focal/d
    return cx+a*k,cy+b*k,k
end
-- A segment crossing the eye plane must be clipped before projection.
-- Liang-Barsky in screen space also clips rails to the menu's safe area.
local function line(col,thick,x,y,z,u,v,w)
    local a,b,d=project(x,y,z)
    local h,i,j=project(u,v,w)
    if d<near then
        if j<near then return end
        local k=(near-d)/(j-d)
        a,b,d=a+(h-a)*k,b+(i-b)*k,near
    elseif j<near then
        local k=(near-j)/(d-j)
        h,i,j=h+(a-h)*k,i+(b-i)*k,near
    end
    local x1,y1,x2,y2=cx+a*focal/d,cy+b*focal/d,cx+h*focal/j,cy+i*focal/j
    if max(x1,x2)<left or min(x1,x2)>right or max(y1,y2)<top or min(y1,y2)>bottom then return end
    local dx,dy=x2-x1,y2-y1
    local f,g=0,1
    if dx>0 then f=max(f,(left-x1)/dx) g=min(g,(right-x1)/dx)
    elseif dx<0 then f=max(f,(right-x1)/dx) g=min(g,(left-x1)/dx) end
    if dy>0 then f=max(f,(top-y1)/dy) g=min(g,(bottom-y1)/dy)
    elseif dy<0 then f=max(f,(bottom-y1)/dy) g=min(g,(top-y1)/dy) end
    if g<=f then return end
    local size=thick<0 and -thick*scale or thick*focal*((2-f-g)/d+(f+g)/j)*.5
    local id,l,t,r,s=D.lineBounds(x1+dx*f,y1+dy*f,x1+dx*g,y1+dy*g,max(1,size))
    D.sprite(id,l,t,r,s,-70,col)
end
G.line=line
-- Most steel wall panels, cabinet doors and window reveals have parallel
-- vertical edges. The centre rectangle and two end wedges meet exactly.
local function band(col,x,y,n)
    if n~=4 or abs(x[1]-x[4])>.75 or abs(x[2]-x[3])>.75 then return false end
    local a,b=floor(x[1]+.5),floor(x[2]+.5)
    local t,u=floor(y[1]+.5),floor(y[2]+.5)
    local v,w=floor(y[4]+.5),floor(y[3]+.5)
    if a>b then a,b,t,u,v,w=b,a,u,t,w,v end
    if a<left or b>right or min(t,u,v,w)<top or max(t,u,v,w)>bottom then return false end
    if t>v then t,u,v,w=v,w,t,u end
    local high,low=max(t,u),min(v,w)
    if low<high then return false end
    D.sprite(1,a,high,b-a,low-high,-70,col)
    if t~=u then D.sprite(t<u and 4 or 5,a,min(t,u),b-a,abs(u-t),-70,col) end
    if v~=w then D.sprite(v>w and 2 or 3,a,low,b-a,abs(v-w),-70,col) end
    return true
end
local X,Y,Z,A,B={},{},{},{},{}
local function polygon(col,n,seal)
    local m=0
    local u,v,w=X[n],Y[n],Z[n]
    for j=1,n do
        local a,b,d=X[j],Y[j],Z[j]
        if (w<near)~=(d<near) then
            local t=(near-w)/(d-w)
            m=m+1
            A[m],B[m]=cx+(u+t*(a-u))*focal/near,cy+(v+t*(b-v))*focal/near
        end
        if d>=near then
            m=m+1
            A[m],B[m]=cx+a*focal/d,cy+b*focal/d
        end
        u,v,w=a,b,d
    end
    if m>=3 and not band(col,A,B,m) then D.face(A,B,m,-70,col,seal,left,top,right,bottom,true) end
end
function G.face(col,x,y,z,u,v,w,i,j,k,r,s,t)
    X[1],Y[1],Z[1]=project(x,y,z)
    X[2],Y[2],Z[2]=project(u,v,w)
    X[3],Y[3],Z[3]=project(i,j,k)
    if not r then return polygon(col,3) end
    X[4],Y[4],Z[4]=project(r,s,t)
    polygon(col,4)
end
-- Aircraft points are shared between adjacent faces and projected once.
function G.mesh(points)
    for j=1,#points do
        local p=points[j]
        local x,y,z=project(p[1],p[2],p[3])
        p.d=z
        if z>=near then p.x,p.y=cx+x*focal/z,cy+y*focal/z end
    end
end
function G.surface(f)
    local n=#f
    for i=1,n do
        local p=f[i]
        if p.d<near then
            for j=1,n do
                local q=f[j]
                X[j],Y[j],Z[j]=project(q[1],q[2],q[3])
            end
            polygon(f.col,n,f.seal)
            return
        end
        A[i],B[i]=p.x,p.y
    end
    D.face(A,B,n,-70,f.col,f.seal,left,top,right,bottom,true)
end
-- Keep the original radius of partial glows and wheels. The menu masks
-- both margins after drawing, so a shadow slides off the frame smoothly.
function G.ellipse(col,x,y,z,rx,ry,glow)
    local a,b,k=G.pixel(x,y,z)
    if not k then return end
    local u,v=max(.5,k*rx),max(.5,k*ry)
    if a+u<=left or a-u>=right or b+v<=top or b-v>=bottom then return end
    D.sprite(glow and falloff or disc,a-u,b-v,2*u,2*v,-70,col)
end
function G.block(side,front,lid,x,y,z,w,h,d)
    local l,r,b,t=x-w*.5,x+w*.5,y-h*.5,y+h*.5
    local a,c=z-d*.5,z+d*.5
    local p=eyeX>x and r or l
    local q=eyeZ>z and c or a
    if eyeX<l or eyeX>r then G.face(side,p,t,a,p,t,c,p,b,c,p,b,a) end
    if eyeZ<a or eyeZ>c then G.face(front,l,t,q,r,t,q,r,b,q,l,b,q) end
    if eyeY>t then G.face(lid,l,t,a,r,t,a,r,t,c,l,t,c)
    elseif eyeY<b then G.face(side,l,b,a,r,b,a,r,b,c,l,b,c) end
end
AC6HangarGeometry=G
