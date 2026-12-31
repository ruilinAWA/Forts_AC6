-- Render the real impact site with a detached camera and local 3D particles.
-- No replay, movie frames, gameplay RNG or changes to the shared pilot.
local D=AC6Draw
local C={}
local sin,cos,sqrt,exp,max,min,floor=math.sin,math.cos,math.sqrt,math.exp,math.max,math.min,math.floor
local fire,smoke={},{}
for i=0,2 do
    fire[i]=D.texture("crash/fire"..i)
    smoke[i]=D.texture("crash/smoke"..i)
end
local glow,wave=D.texture("crash/glow"),D.texture("crash/wave")
local label=D.texture("crash/failed")
local choices={D.texture("crash/retry"),D.texture("crash/leave")}
local cursor=D.texture("menu/cursor")
local localized={zh={choices[1],choices[2],D.texture("crash/return")}}
for _,code in ipairs({"en","ru"}) do
    local folder="menu/ui/"..code.."/"
    localized[code]={D.texture(folder.."retry"),D.texture(folder.."leave"),D.texture(folder.."return")}
end
local white=Colour(255,255,255,255)
local function sat(x) return min(1,max(0,x)) end
local function tint(r,g,b,a) return Colour(floor(r),floor(g),floor(b),floor(sat(a)*255+.5)) end
function C.event(x,y,z,fx,fz,air,plane)
    local kind=air and "air" or y<10 and not (AC6Camera.scene or AC6Bay).isLand(x,z) and "sea" or "land"
    return {x=x,y=max(1,y),z=z,bearing=math.atan2(fx,fz),kind=kind,plane=plane}
end
local function debrisFor(event)
    local debris={}
    local seed=floor(event.x*7+event.z*11+event.y*3)%65521
    local function rand()
        seed=(seed*251+97)%65521
        return seed/65521
    end
    for i=1,46 do
        local a=rand()*6.283
        local speed=9+rand()*36
        debris[i]={x=cos(a)*speed,z=sin(a)*speed,y=rand()*24+(event.kind=="air" and -11 or 4),
            spin=rand()*14+6,size=.35+rand()*1.38,phase=rand()*6.283}
    end
    return debris
end
local debris
function C.start(event,network)
    C.active,C.t,C.choice,C.network,C.eventData=true,0,1,network,event
    C.last,C.nextPaint=-1,0
    AC6Music.failure()
    debris=debrisFor(event)
end
function C.stop()
    C.active,C.eventData=false,nil
end
function C.key(k)
    if C.network or C.t<.85 then return end
    if C.t<3.6 then
        if k=="enter" or k=="space" or k=="mouseleft" or k=="backspace" then C.t=3.6 end
        return
    end
    if k=="up" or k=="down" or k=="w" or k=="s" then C.choice=3-C.choice
    elseif k=="backspace" or k=="mouseright" then C.choice=2
    elseif k=="enter" or k=="space" or k=="mouseleft" then
        if k=="mouseleft" and GetMousePos then
            local v=GetMousePos()
            if not v or v.x<D.w*.07 or v.x>D.w*.71 or v.y<D.h*.59 or v.y>D.h*.71 then return end
            C.choice=v.y<D.h*.65 and 1 or 2
        end
        return C.choice==1 and "deploy" or "home"
    end
end
-- Coordinates below are relative to the impact, with Z along the original
-- horizontal flight direction. Keep the horizon level through the pullback.
local cam={ry=0}
local distance,tilt,up,az,ax,centre
local function camera(e,t)
    local pull=1-exp(-2.7*t)
    local shake=.047*exp(-5*t)
    distance=22+27*pull+3*t
    local angle=.5+.075*t+shake*sin(77*t)
    ax,az=sin(angle),cos(angle)
    local a=e.bearing+angle
    local b=(e.kind=="air" and .098 or .195)+shake*cos(89*t)+.035*pull
    tilt,up=sin(b),cos(b)
    centre=1+pull*2.6+min(4,t*1.5)
    cam.rx,cam.rz=cos(a),-sin(a)
    cam.fx,cam.fy,cam.fz=sin(a)*up,-tilt,cos(a)*up
    cam.ux,cam.uy,cam.uz=sin(a)*tilt,up,cos(a)*tilt
    cam.x,cam.y,cam.z=e.x-distance*cam.fx,e.y+centre-distance*cam.fy,e.z-distance*cam.fz
end
local function project(x,y,z)
    local f=x*ax+z*az
    y=y-centre
    local d=distance+f*up-y*tilt
    if d<3 then return end
    local s=D.focal/d
    return D.cx+(x*az-z*ax)*s,D.cy-(f*tilt+y*up)*s,s
end
local function puff(id,x,y,z,w,h,color)
    local u,v,k=project(x,y,z)
    if not k then return end
    w,h=w*k,h*k
    D.sprite(id,floor(u-w*.5),floor(v-h*.5),floor(w),floor(h),-61,color)
end
local function shard(x,y,u,v,a,b,c)
    D.tri(floor(x),floor(y),floor(u),floor(v),floor(a),floor(b),-63,c)
end
-- Detach the actual flying mesh. Never transform the shared flight vertices.
local broken={}
local function wreckage(t,air,plane)
    local model=AC6Airframes and AC6Airframes[plane] or AC6Mesh
    local pieces=broken[model]
    if not pieces then
        local w=plane==3 and 5 or 2.8
        pieces={{x=-w,y=0,z=-1},{x=w,y=0,z=-1},{x=0,y=2,z=plane==3 and -7 or -5}}
        for _,face in ipairs(model.faces) do
            local a,b,c=face[1],face[2],face[3]
            local index
            if face.section=="wing" and min(math.abs(a.x),math.abs(b.x),math.abs(c.x))>=1 then
                index=a.x<0 and 1 or 2
            elseif face.section=="fin" or (plane==3 and face.section=="tail") then index=3 end
            if index then
                local piece=pieces[index]
                piece[#piece+1]=face
            end
        end
        broken[model]=pieces
    end
    local travel=(1-exp(-1.45*t))/1.45
    for i,piece in ipairs(pieces) do
        local side=i==1 and -1 or i==2 and 1 or 0
        local vx,vy,vz=side*26,(i==3 and 17 or 9+side*3)-(air and 6 or 0),side*4+3
        local x,y,z=piece.x+vx*travel,piece.y+vy*t-4.9*t*t,piece.z+vz*travel
        if air or y>0 then
            local a,b=(3.7+i)*t,(side==0 and 4.3 or side*7)*t
            local sa,ca,sb,cb=sin(a),cos(a),sin(b),cos(b)
            local function vertex(v)
                local u,h,f=v.x-piece.x,v.y-piece.y,v.z-piece.z
                u,h=u*cb-h*sb,h*cb+u*sb
                return project(x+u,y+h*ca-f*sa,z+f*ca+h*sa)
            end
            for j=1,#piece do
                local face=piece[j]
                local x1,y1=vertex(face[1])
                local x2,y2=vertex(face[2])
                local x3,y3=vertex(face[3])
                if x1 and x2 and x3 and (x2-x1)*(y3-y1)>(y2-y1)*(x3-x1)+.5 then
                    local n=(face[6]*cb+face[5]*sb)*ca-face[7]*sa
                    local col=AC6Mesh.paint[face[4]]
                    local l=.58+.34*n
                    shard(x1,y1,x2,y2,x3,y3,tint(col[1]*l+95*exp(-3*t),col[2]*l,col[3]*l,1))
                end
            end
            if t<1.65 then
                for j=1,5 do
                    local k=j*.024
                    local d=1.4+k*19
                    puff(smoke[j%3],x-vx*k,y-(vy-9.8*t)*k,z-vz*k,d,d,tint(82,70,65,(1-t*.6)*(.68-j*.102)))
                end
                puff(glow,x,y,z,3,3,tint(255,105,17,1.26-t))
            end
        end
    end
end
local function fragments(t,air,items)
    local drag=(1-exp(-1.22*t))/1.22
    for i,p in ipairs(items) do
        local x,y,z=p.x*drag,p.y*t-4.9*t*t,(p.z+10)*drag
        if (air or y>0) and (i<=11 or t<1.25) then
            local u,v,k=project(x,y,z)
            if k then
                local a=p.phase+t*p.spin
                local s=k*p.size*.58
                if i<=11 then
                    -- Tumbling pieces of wing skin with a contrasting underside.
                    local dx,dy=s*cos(a),s*sin(a)
                    local roll=sin(a*.58)
                    local l=54+32*roll
                    shard(u+dx,v+dy,u-dx,v-dy,u+dy*.62*roll,v-dx*.62*roll,tint(l,l+6,l+10,1))
                    shard(u+dx,v+dy,u+.2*dx,v+.2*dy,u-dy*.36,v+dx*.36,tint(41,41,42,1))
                    if t<1.65 then
                        puff(glow,x,y,z,2,2,tint(255,114,26,.95-t*.47))
                    end
                else
                    local du,dv=project(x-p.x*.035,y-(p.y-9.8*t)*.035,z-(p.z+10)*.035)
                    if du then
                        local r=max(.65,s*.055)
                        shard(u-r,v,u+r,v+r,du,dv,tint(255,178,61,1.35-t))
                        puff(glow,x,y,z,.55,.55,tint(255,224,136,1.3-t))
                    end
                end
            end
        end
    end
end
local function blast(e,t,items)
    local sea,air=e.kind=="sea",e.kind=="air"
    local rise=1-exp(-5*t)
    local burn=sat(1-t/(sea and .97 or 1.78))
    local spread=1-exp(-3.6*t)
    local drift=air and 12*spread or 0
    if not air then
        local r=6+44*spread
        puff(glow,0,0,0,r,r*.31,tint(255,153,56,.89*burn))
        puff(wave,0,0,0,r,r*.25,tint(255,236,189,.92-t))
        -- Water jets or a ground-hugging expanding dust skirt.
        for i=1,12 do
            local a=i*2.4
            local h=sea and max(0,(14+6*sin(i))*rise-6*t*t) or 2*rise
            local size=4+11*spread
            local color=sea and tint(218,241,255,.93-.34*t) or tint(148,122,93,.83-.18*t)
            puff(smoke[i%3],cos(a)*16*spread,h*.48,sin(a)*11*spread,size*.8,4+h,color)
        end
    end
    -- Each eddy rises and cools independently. A late dark plume remains
    -- visible beneath the retry controls after the bright core dies away.
    for i=0,12 do
        local age=t-.083*i
        if age>=0 then
            local a=i*2.4
            local r=(1-exp(-age*3))*(4+i%4)
            local x=cos(a)*r+age*2
            local y=age*(4.8+sin(i)*1.7)+1.7
            local z=drift+sin(a)*r
            local size=3+13*(1-exp(-age*2.9))+age*2
            local l=sea and 131 or 55+13*cos(i)
            puff(smoke[i%3],x,y,z,size,size*1.07,tint(l+28*burn,l,l+4,.96-age*.1))
        end
    end
    if burn>0 then
        puff(glow,0,3,drift,38,34,tint(255,100,9,burn))
        for i=0,8 do
            local age=t-.036*i
            if age>=0 then
                local a=i*2.4
                local x=cos(a)*spread*7
                local y=2+age*(4+sin(i)*3)
                local d=(i==0 and 9 or 1)+rise*(10+3*sin(a))
                local heat=sat(burn+.18*cos(i+age*5))
                puff(fire[i%3],x,y,drift+sin(a)*4*rise,d,d,tint(173+82*heat,65+190*heat,54+201*heat,heat*1.7*sat(burn*4)))
            end
        end
        puff(glow,0,3,drift,24,20,tint(255,223,127,1.4-2.6*t))
    end
    wreckage(t,air,e.plane)
    fragments(t,air,items)
    if sea then
        for i=1,7 do
            local h=max(0,(10+7*sin(7*i))*rise-5*t*t)
            puff(smoke[i%3],(i-4)*4*spread,h*.35,-9*spread,7+4*rise,4+h,tint(217,243,255,.88-.34*t))
        end
    end
end
-- Airport mishaps share the impact camera and particles while the
-- mission, failure music and the normal crash menu stay untouched.
function C.runwayImpact(event,t,scenery)
    event.pieces=event.pieces or debrisFor(event)
    camera(event,t)
    scenery(cam)
    D.airspace()
    blast(event,t,event.pieces)
    return cam
end
function C.draw(dt)
    C.t=C.t+dt
    local t,w,h=C.t,D.w,D.h
    local frame=floor(min(t,4)*60)
    if w==C.width and h==C.height and C.choice==C.lastChoice then
        if t<3.6 and frame==C.last then return end
        if t>=3.6 and t<C.nextPaint then return end
    end
    C.last,C.width,C.height,C.lastChoice=frame,w,h,C.choice
    C.nextPaint=t+1/60
    local age=min(t,4)
    camera(C.eventData,age)
    local scene=AC6Camera.scene or AC6Bay
    D.begin(false,scene==AC6Bartolomeo)
    scene.draw(cam,true)
    D.sprite(1,0,0,w,h,-60,tint(17,13,21,.12+.26*sat(age-1)))
    blast(C.eventData,age,debris)
    if t<.19 then D.sprite(1,0,0,w,h,-70,tint(255,236,187,.67*(1-t/.19)^2)) end
    D.sprite(label,.422*w,.408*h,.156*w,.044*h,-70,white)
    local lang=localized[AC6Settings.locale]
    if C.network then
        if t>2 then D.sprite(lang[3],.35*w,.81*h,.3*w,.045*h,-70,white) end
    elseif t>=3.6 then
        D.sprite(lang[C.choice],.07*w,.546*h,.64*w,.366*h,-70,white)
        local v=GetMousePos and GetMousePos()
        if v and v.x then D.sprite(cursor,v.x,v.y,h*.026,h*.032,-70,white) end
    end
    D.finish()
end
AC6Crash=C
