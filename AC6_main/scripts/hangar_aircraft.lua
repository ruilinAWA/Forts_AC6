-- Parked aircraft, independent of the simulation's moving pivots, flight
-- camera, lighting and store inventory. Local origin is the fuselage axis.
local G=AC6HangarGeometry
local D=AC6Draw
local ink,face,line,ellipse=G.ink,G.face,G.line,G.ellipse
local cos,sin,pi,sqrt,abs,min,max,floor=math.cos,math.sin,math.pi,math.sqrt,math.abs,math.min,math.max,math.floor
local A={}
local function grey(q) return ink(q,q+24,q+30) end
local gray,spine,panel,upper,seam,edge=grey(78),grey(64),grey(54),grey(96),grey(34),grey(123)
local dark,black,rubber,metal,steel=ink(19,35,43),ink(6,15,21),ink(13,23,28),ink(115,133,133),ink(49,67,76)
local white,glint,brass=ink(166,184,181),ink(205,220,216),ink(158,136,77)
local shadow=ink(2,11,17,72)
local sides={-1,1}
local profiles=AC6Mesh.profiles
local function point(mesh,x,y,z)
    local p={x,y,z}
    mesh[#mesh+1]=p
    return p
end
-- A loft is a set of parallel rings. The camera can see either side of
-- each station, so traverse from each end to the eye's Z. Cull quads by
-- their plane rather than sorting the two triangles of a panel separately.
local function loft(n,rows,mat,start,finish,half)
    local t={points={},n=n}
    local prev
    for i=start or 1,finish or #rows do
        local row=rows[i]
        local ring={}
        local count=half and (n/2+1) or n
        for j=1,count do
            local a=(j-1)*2*pi/n
            local v=sin(a)
            ring[j]=point(t.points,row[3]*cos(a),row[2]+(v<0 and row[5] or row[4])*v,row[1])
        end
        if not half then ring[n+1]=ring[1] end
        if prev then
            local band={z=row[1]}
            for j=1,#ring-1 do
                local a,b,c,d=prev[j],prev[j+1],ring[j+1],ring[j]
                local u,v,w=c[1]-a[1],c[2]-a[2],c[3]-a[3]
                local r,s=b[1]-d[1],b[2]-d[2]
                local nx,ny,nz=w*(v+s),-w*(u+r),v*r-u*s
                local f={a,b,c,d,nx=nx,ny=ny,nz=nz,col=mat(i,2*pi*(j-.5)/n,j),seal=true}
                f.k=.5*((a[1]+c[1])*nx+(a[2]+c[2])*ny+(a[3]+c[3])*nz)
                band[j]=f
            end
            t[#t+1]=band
        end
        prev=ring
    end
    return t
end
local function strip(band)
    local x,y,z=G.ex,G.ey,G.ez
    for j=1,#band do
        local f=band[j]
        if x*f.nx+y*f.ny+z*f.nz>f.k then G.surface(f) end
    end
end
local function skin(t)
    D.bayPart()
    G.mesh(t.points)
    local i=1
    while i<=#t and t[i].z<G.ez do strip(t[i]) i=i+1 end
    for j=#t,i,-1 do strip(t[j]) end
end
local function paint(i,a)
    local v=sin(a)
    local b=i>=9 and 49 or i>=6 and 82 or i>=4 and 73 or 64
    return grey(floor(b+28*v+6*cos(a)+9*max(0,v)^6))
end
local function glass(i,a)
    local v=sin(a)
    if i==2 or i==8 then return v>.62 and upper or spine end
    if i==4 then return black end
    if v>.91 then return ink(94,133,148) end
    if v>.63 then return ink(44,83,100) end
    return ink(15,39,50)
end
local function intake(i,a) return grey(floor(52+22*sin(a))) end
local function petal(i,a,j) return grey(floor((i==3 and 44 or j%2==1 and 82 or 61)+26*sin(a))) end
local tube={{-7.25,-.08,.50,.50,.50},{-6.61,-.08,.666,.666,.666},{-6.34,-.08,.677,.677,.677}}
local function build(n)
    return {
        hull=loft(n,profiles[""],paint),glass=loft(n,profiles.canopy,glass,1,8,true),
        intake=loft(n,profiles.intake,intake,1,4),
        nozzle=loft(n==12 and 16 or 8,tube,petal)
    }
end
local full,far=build(12),build(8)
-- Circular faces perpendicular to Z are ellipses only when viewed along a
-- principal axis. Use the projected rim for off-axis engine and pod caps.
local caps={}
local function endPlate(c,x,y,z,w,h,n)
    local count=n or 12
    local cap=caps[count]
    if not cap then cap={} caps[count]=cap end
    for i=1,count do
        local a=i*2*pi/count
        local p=cap[i]
        if not p then p={} cap[i]=p end
        p[1],p[2],p[3]=x+w*cos(a),y+h*sin(a),z
    end
    cap.col=c
    G.mesh(cap)
    G.surface(cap)
end
local function engine(t,x)
    if x==0 then skin(t.nozzle)
    else
        line(steel,1.19,x,-.08,-5.44,x,-.08,-7.26)
        line(gray,.68,x,.11,-5.64,x,.11,-7.16)
    end
    if G.ez<-7.25 then
        endPlate(metal,x,-.08,-7.25,.504,.504,16)
        endPlate(black,x,-.08,-7.26,.466,.466,16)
        if t==full and G.ez<-10 and abs(G.ex)<9 then
            endPlate(dark,x,-.08,-7.27,.372,.372)
            endPlate(black,x,-.08,-7.28,.334,.334)
            endPlate(steel,x,-.08,-7.29,.113,.113,8)
        end
    end
end
local function duct(t)
    skin(t.intake)
    if G.ez>2.85 then
        endPlate(edge,0,-.652,2.86,.70,.43)
        endPlate(black,0,-.652,2.88,.635,.384)
        line(steel,.027,0,-.29,2.89,0,-1.05,2.89)
    end
end
local function cockpit(t,s)
    skin(t.glass)
    if t==far then return end
    -- Sill, seat, headrest, windscreen, canopy hoop and reflected lights.
    line(dark,.039,.35*s,.66,2.15,.37*s,.60,3.91)
    line(dark,.031,.37*s,.60,3.91,.19*s,.49,4.65)
    if abs(G.ex)>3 then
        face(dark,.38*s,.65,2.53,.38*s,.98,2.44,.38*s,1.02,2.71,.38*s,.66,2.89)
        line(steel,.043,.39*s,.92,2.55,.39*s,.72,2.77)
        line(brass,.022,.395*s,.74,2.91,.395*s,.87,2.81)
        line(edge,.026,.27*s,.63,3.84,.28*s,.88,3.76)
        line(glint,.021,.27*s,1.105,3.42,.23*s,1.075,3.90)
        line(metal,.019,.23*s,1.075,3.90,.18*s,.858,4.27)
    end
    line(steel,.052,.394*s,.664,2.28,.29*s,1.01,2.28)
    line(steel,.045,.29*s,1.01,2.28,0,1.133,2.28)
    line(edge,.033,0,1.133,2.28,-.29*s,1.01,2.28)
end
local function wheel(x,y,z,r,s,detail)
    local u,v=G.ex-x,G.ez-z
    local facing=abs(u)/sqrt(max(.01,u*u+v*v))
    local wide=.34+.66*facing
    ellipse(black,x,y,z,r*wide,r)
    ellipse(rubber,x+.072*s,y,z,r*wide*.96,r*.92)
    if facing>.2 then
        ellipse(metal,x+.09*s,y,z,r*facing*.52,r*.52)
        ellipse(steel,x+.10*s,y,z,r*facing*.42,r*.42)
        if detail then
            ellipse(gray,x+.11*s,y,z,r*facing*.21,r*.21)
            for j=1,6 do
                local a=j*pi/3
                ellipse(white,x+.11*s,y+.31*r*sin(a),z+.31*r*cos(a),r*.045,r*.045)
            end
        end
    end
end
local function gear(s,detail)
    line(steel,.17,.34*s,-.78,-.31,1.1*s,-1.63,-1.08)
    line(metal,.108,.36*s,-.78,-.30,1.102*s,-1.59,-1.08)
    line(white,.06,.18*s,-1.1,0,1.04*s,-1.58,-1.07)
    line(steel,.078,.17*s,-.45,-1.62,1.04*s,-1.54,-1.04)
    line(edge,.074,1.07*s,-1.49,-1.03,1.23*s,-1.71,-1.13)
    face(panel,.45*s,-.7,-.95,.93*s,-.8,-1.38,.93*s,-1.12,-.18,.45*s,-1.12,.21)
    wheel(1.21*s,-1.675,-1.12,.345,s,detail)
end
local function noseGear(s,detail)
    line(steel,.147,0,-.35,3.86,0,-1.46,3.95)
    line(white,.073,.035*s,-.35,3.86,.035*s,-1.69,3.91)
    line(edge,.057,0,-1.16,3.91,0,-.45,3.24)
    line(steel,.063,0,-1.49,3.93,.09*s,-1.81,3.85)
    face(gray,-.25,-.48,3.42,-.25,-.48,4.4,-.31,-.97,4.21,-.31,-1.04,3.4)
    if detail then
        line(black,.032,-.072,-.57,3.9,-.072,-1.49,3.99)
        ellipse(dark,0,-1.02,4.02,.109,.094)
        ellipse(metal,0,-1.02,4.03,.064,.057)
    end
    wheel(0,-1.78,3.86,.24,s,detail)
end
local bombTypes={UGB=true,GPB=true,SFFS=true,FAEB=true,BDSP=true}
local olive,oliveDark=ink(77,88,67),ink(39,55,50)
local function ordnance(x,y,z,code,detail)
    local bomb,pod=bombTypes[code],code=="RCL"
    local r=pod and AC6Flight.rocketRadius or code=="FAEB" and .30 or code=="LASM" and .182 or code=="XAGM" and .13 or bomb and .185 or .087
    local len=pod and 1.03 or code=="LASM" and 1.87 or bomb and 1.18 or 1.53
    local a,b=z-len,z+len
    local u,v=G.ex-x,G.ey-y
    local q=r/sqrt(max(.001,u*u+v*v))
    local dx,dy=-v*q,u*q
    if dy<0 then dx,dy=-dx,-dy end
    local tip=pod and .02 or bomb and .37 or .51
    local back=a+(bomb and .59 or 0)
    local fore=b-tip
    local c=bomb and olive or pod and gray or metal
    local shade=bomb and oliveDark or pod and seam or spine
    local function skinPart(col,z1,r1,z2,r2)
        face(col,x+dx*r1,y+dy*r1,z1,x+dx*r2,y+dy*r2,z2,
            x-dx*r2,y-dy*r2,z2,x-dx*r1,y-dy*r1,z1)
    end
    if detail and not pod then
        face(shade,x,y,a,x,y+.265,a,x,y+.245,a+.13,x,y,a+.57)
        face(shade,x,y,a,x,y-.265,a,x,y-.245,a+.13,x,y,a+.57)
        face(c,x-.264,y,a,x+.264,y,a,x+.10,y,a+.44,x-.10,y,a+.44)
        if not bomb then
            face(edge,x,y,fore-.53,x,y-.207,fore-.61,x,y-.207,fore-.49,x,y,fore-.1)
        else skinPart(shade,a,.54,back,1) end
    end
    skinPart(c,back,1,fore,1)
    if detail then
        face(shade,x,y,back,x,y,fore,x-dx,y-dy,fore,x-dx,y-dy,back)
        line(bomb and brass or white,.024,x+dx*.75,y+dy*.75,back,x+dx*.75,y+dy*.75,fore)
    end
    if not pod then
        skinPart(bomb and olive or edge,fore,1,b,bomb and .34 or .10)
        if detail then skinPart(bomb and brass or dark,fore-.12,1.02,fore-.083,1.02) end
    end
    if abs(G.ez-z)>len+.2 and (pod or detail and abs(G.ez-z)>abs(G.ex-x)) then
        local front=G.ez>z
        local capZ=front and b or a
        local f=(front and not pod and .4 or 1)*r
        endPlate(front and not pod and c or dark,x,y,capZ,f,f,8)
        if pod and detail then
            for j=1,7 do
                local t=j*pi/3
                local rad=j==7 and 0 or r*.57
                ellipse(front and metal or black,x+cos(t)*rad,y+sin(t)*rad,capZ+(front and .02 or -.02),.034,.035)
            end
        end
    end
end
local function triplePod(x,y,z,detail)
    for _,offset in ipairs(AC6Flight.rocketTubes) do
        ordnance(x+offset[1],y+offset[2],z,"RCL",detail)
    end
end
local function stores(s,code,detail)
    -- Same station indices and weapon choice as the in-flight model.
    for k=1,3 do
        local j=G.ex*s>3 and (4-k) or k
        local p=AC6Mesh.mounts[2*j-(s<0 and 1 or 0)]
        local x,y,z=p.x,p.y,p.z
        if j>1 then
            face(spine,x,.04,z+.78,x,.04,z-.62,x,y,z-.44,x,y,z+.49)
            line(steel,.074,x,y+.055,z-.55,x,y+.055,z+.56)
        end
        if code=="RCL" and j>1 then
            if j==3 then triplePod(x,y,z,detail) end
        elseif code then ordnance(x,y,z,j==1 and "MSSL" or code,detail) end
    end
end
-- Trolleys remain separate from the wing stations during inspection.
function A.display(code,x,plane)
    G.localSpace(x,0,0)
    local isPod=code=="RCL"
    local count=(isPod and plane==3 or code=="XAGM" or code=="XMA4" or code=="UGB") and 2 or 1
    for i=count,1,-1 do
        local z=9.25-(i-1)*.31
        local y=isPod and .74 or code=="FAEB" and .52 or bombTypes[code] and .40 or code=="LASM" and .39 or .33
        for k=1,2 do
            local u=(.73+(i-1)*(isPod and .86 or 1.26))*sides[k]
            ellipse(ink(0,9,14,171),u,.01,z,.81,1.35,true)
            line(steel,.094,u,.12,z-.76,u,.12,z+.72)
            for s=-1,1,2 do
                local p=z+s*.58
                line(dark,.15,u-.269,.139,p,u+.269,.139,p)
                line(brass,.035,u-.261,.198,p+.05,u+.261,.198,p+.05)
                for dir=-1,1,2 do
                    ellipse(black,u+.21*dir,.073,p,.047,.073)
                    line(steel,.055,u+.20*dir,.16,p,u+.25*dir,y-.095,p)
                end
            end
            if isPod then triplePod(u,y,z,true) else ordnance(u,y,z,code,true) end
        end
    end
    G.localSpace(0,0,0)
end
local function stabilizer(s)
    face(spine,s*.62,.09,-3.0,s*1.12,.03,-3.1,s*1.07,.03,-6.89,s*.71,.09,-6.9)
    face(gray,s*.96,-.07,-3.87,s*3.16,-.25,-5.76,s*3.1,-.27,-6.81,s*.96,-.07,-7.035)
    line(edge,.037,s*.96,-.07,-3.87,s*3.16,-.25,-5.76)
    line(seam,.022,s*.96,-.07,-7.03,s*3.1,-.27,-6.81)
    face(seam,s*.62,-.4,-2.16,s*.62,-1.41,-4.04,s*.62,-1.41,-4.75,s*.62,-.45,-4.54)
end
local nav={[-1]=ink(172,78,57),[1]=ink(85,174,137)}
local function wing(s,code,shape,detail)
    D.bayPart()
    local below=G.ey<.04
    local z=shape.sweep or -1.34
    local x=4.78*s
    local tip=z+.025
    local a=shape.delta and 3.4 or 1.68
    local b=shape.delta and -4.26 or -3.12
    local c=shape.delta and -3.72 or -3.12
    if not below then stores(s,code,detail) end
    face(below and panel or spine,.47*s,.30,4.02,s*1.25,.09,a,s*1.29,.075,b,.66*s,.24,-5.5)
    face(below and panel or gray,s*1.01,.14,a,x,.05,tip,x,.047,c,1.14*s,.135,b)
    face(below and seam or spine,1.14*s,.135,b+.68,x,.047,c+.58,x,.027,c,1.14*s,.12,b)
    line(edge,.042,s*1.01,.14,a,x,.05,tip)
    line(steel,.047,s*1.14,.12,b,x,.027,c)
    if detail then
        line(panel,.021,1.14*s,.14,b+.68,x,.047,c+.58)
        line(upper,.019,1.14*s,.14,a-.24,x,.047,tip-.18)
        line(panel,.014,s*3.23,.08,a+(tip-a)*.59,s*3.23,.08,b+.62)
        line(upper,.09,s*.49,.29,4.03,s*1.23,.10,a)
        line(seam,.025,s*.72,.27,2.67,s*1.24,.14,.6)
    end
    if shape.canard then
        face(gray,s*.65,.37,4.1,s*2.36,.2,2.84,s*2.20,.18,2.38,s*.7,.29,2.28)
    end
    line(nav[s],.068,x,.047,tip,x,.047,tip-.12)
    if below then stores(s,code,detail) end
end
-- Small stencils are lines in fin space. Their perspective and visibility
-- follow the surface, even when the camera passes directly behind the jet.
local letters={
    G={6,0,0,0,0,9,6,9,6,5,3,5},M={0,9,0,0,3,4,6,0,6,9},
    {0,0,6,0,6,9,0,9,0,0},{0,0,6,0,6,4,0,4,0,9,6,9},
    {0,4,6,4,6,0,0,0,0,9,6,9,6,4},{0,4,6,4,6,0,0,0,0,4,6,4,6,9,0,9}
}
local function tailCode(s,x,wingman,offset)
    local function stamp(points,y,z,k)
        z=z+(offset or 0)
        for j=3,#points,2 do
            line(seam,k*1.12,x,y-k*points[j-1],z+s*k*points[j-2],x,y-k*points[j+1],z+s*k*points[j])
        end
    end
    stamp(letters.G,2.62,-5.13-s*.32,.043)
    stamp(letters.M,2.62,-5.13+s*.045,.043)
    stamp(letters[1],2.12,-5.04-s*.33,.031)
    stamp(letters[2],2.12,-5.04-s*.09,.031)
    stamp(letters[wingman and 4 or 3],2.12,-5.04+s*.15,.031)
end
local function rudder(x,tilt,s,detail,wingman)
    local u=x+tilt
    face(spine,x-.14,.61,-1.45,x+.14,.61,-1.45,x+.12,1.09,-3.1,x-.12,1.09,-3.1)
    face(spine,x+.14*s,.6,-1.44,x+.127*s,1.12,-3,x+.12*s,1.1,-6.03,x+.18*s,.55,-6.1)
    face(gray,x+.128*s,1.05,-2.93,u+.052*s,3.3,-5.08,u+.052*s,3.3,-5.89,x+.128*s,1.06,-5.16)
    face(panel,x+.12*s,1.1,-5.16,u+.055*s,3.24,-5.86,u+.05*s,3.24,-6.27,x+.07*s,1.1,-6.07)
    line(upper,.092,x,1.06,-2.93,u,3.3,-5.08)
    line(steel,.11,u,3.3,-5,u,3.3,-6.48)
    line(brass,.036,u,3.36,-5.1,u,3.36,-5.86)
    line(spine,.115,x,1.11,-6.04,u,3.23,-6.27)
    if detail and abs(G.ex)>6 and tilt==0 then tailCode(s,x+.137*s,wingman) end
end
local function details(s)
    if abs(G.ex)<3 then return end
    line(panel,.017,s*.507,.015,5.36,s*.38,.31,5.36)
    line(panel,.017,s*.507,.015,5.36,s*.37,-.27,5.36)
    line(seam,.052,s*.568,.06,4.73,s*.568,.06,4.94)
    line(spine,.02,s*.645,.073,3.39,s*.75,.065,1.54)
    face(brass,s*.633,.35,3.37,s*.633,.22,3.46,s*.633,.22,3.22)
    line(dark,.051,s*.773,.18,1.63,s*.751,.18,1.81)
    for i=1,4 do
        line(dark,.018,s*.778,.074,1.78+i*.049,s*.778,.173,1.78+i*.049)
    end
    for i=1,2 do
        local d=i*2-3
        face(metal,s*.785,.43,.35,s*.79,.37,.35-.13*d,s*.817,.33,.35-.44*d,s*.785,.51,.35-.23*d)
    end
    face(white,.78*s,.27,.35,.76*s,.52,.54,.76*s,.52,.18)
    line(panel,.014,s*.85,.23,-.76,s*.91,.21,-2.92)
    line(upper,.017,s*.78,.46,-.62,s*.83,.45,-2.35)
    line(edge,.046,s*.57,.72,-3.54,s*.49,.68,-4.62)
end
-- Catalogue aircraft other than the flyable Falcon are hangar previews.
-- Dimensions are relative to the Falcon, with separate wing/tail layouts.
local shapes={
    {1,1,1},{.96,1,.95,delta=true,sweep=-1.94},{1.68,.92,1.08,sweep=1.34,twin=true,high=true},
    {1.24,1,1.09,sweep=-1.82,dual=true},{1.25,1.04,1.19,twin=true,dual=true},
    {1.13,1,1.03},{1.50,1.09,1.24,sweep=-2.2,dual=true,twin=true},
    {1.46,1.08,1.39,twin=true,dual=true,canard=true},{1.30,1.06,1.26,twin=true,dual=true},
    {1.12,1,1,delta=true,canard=true,dual=true},{1.31,.84,1.26,delta=true,twin=true,angular=true},
    {1.12,1.04,1.05,delta=true,dual=true,canard=true},{1.43,1.05,1.33,twin=true,dual=true,sweep=3.0,canard=true},
    {1.35,1,1.24,twin=true,dual=true,angular=true},{1.41,1.03,1.31,twin=true,dual=true,canard=true,angular=true}
}
local function origin(i,x,z)
    if i==2 or i==3 then
        local model=AC6Airframes[i]
        G.localSpace(x,model.doorHeight,z)
        return model
    end
    local model=shapes[i]
    G.localSpace(x,2.02*model[2],z,model[1],model[2],model[3])
    return model
end
function A.shadow(i,x,z)
    local model=origin(i,x,z)
    local y=-(model.doorHeight or 2.02)+.004
    local function pool(u,v,r,d,alpha)
        local h=G.ey-y
        local length=sqrt((G.ex-u)^2+h*h+(G.ez-v)^2)
        ellipse(alpha,u,y,v,r*1.82,max(.026,1.82*d*h/max(.1,length)),true)
    end
    -- Contact shadows stay under the three wheels. Broader soft penumbra
    -- is formed from overlapping disks along the fuselage and under each wing.
    local soft=ink(6,18,23,73)
    for j=-2,2 do pool(.11,j*2,2.9,2.56,soft) end
    pool(0,0,3,3,soft)
    for j=1,2 do
        local s=sides[j]
        pool(2.8*s,i==3 and 0 or -1.7,2.1,1.85,soft)
        if i==3 then pool(6*s,-.37,2.05,1.4,soft) end
        pool((model.gearSpan or 1.21)*s,model.gearZ or -1.12,.75,.84,shadow)
        pool((model.gearSpan or 1.21)*s,model.gearZ or -1.12,.28,.32,black)
    end
    pool(0,model.noseZ or 3.86,.60,.60,shadow)
    pool(0,model.noseZ or 3.86,.20,.25,black)
end
-- Keep the hangar's points independent from the flying mesh's live pivots.
-- Merge adjacent halves of loft quads so a lit panel stays one colour.
local parked={}
local function parkedModel(m,low)
    local key=m.index+(low and 4 or 0)
    if parked[key] then return parked[key] end
    local src=low and m or AC6Airframes.build(m.index,"bay")
    local t={points={},panels={},visible={}}
    for _,v in ipairs(src.points) do point(t.points,v.x,v.y,v.z) end
    local i=1
    while i<=#src.faces do
        local f,b=src.faces[i],src.faces[i+1]
        local first=f[1]
        local nx,ny,nz=f[5],f[6],f[7]
        local col=AC6Mesh.paint[f[4]]
        local light=.37+.18*ny+.22*max(0,ny-.38*nx+.14*nz)
        if f[4]==7 then light=.29+.53*max(0,ny)
        elseif f[4]==13 then light=.76 end
        local panel={t.points[first.id],t.points[f[2].id],t.points[f[3].id],
            col=ink(floor(col[1]*light),floor(col[2]*light)+14,floor(col[3]*light)+21),
            nx=nx,ny=ny,nz=nz,two=f[8],seal=true,id=i,section=f.section}
        if b and b[1]==first and b[2]==f[3] and b[4]==f[4] and
                b[5]*nx+b[6]*ny+b[7]*nz>.82 then
            panel[4]=t.points[b[3].id]
            i=i+1
        end
        t.panels[#t.panels+1]=panel
        i=i+1
    end
    for k=1,6 do
        local pos=m.mounts[k]
        t.panels[#t.panels+1]={id=5000+k,slot=k,x=pos.x,y=pos.y,z=pos.z}
    end
    for s=-1,1 do
        t.panels[#t.panels+1]={id=5010+s,wheel=s,x=s*m.gearSpan,y=-1.31,z=s==0 and m.noseZ or m.gearZ}
    end
    -- Sort the unit codes together with the geometry, so they disappear
    -- behind the near fin, engine or fuselage as the camera orbits.
    if not low then
        local twin=m.index==3
        for i=twin and -1 or 0,twin and 1 or 0,2 do
            t.panels[#t.panels+1]={id=5020+i,mark=true,x=i*3.23,y=2.32,z=twin and -6.96 or -4.62}
        end
    end
    parked[key]=t
    return t
end
local function parkedWheel(m,v,detail)
    local s,x,z=v.wheel,v.x,v.z
    local side=G.ex<x and -1 or 1
    local r=s==0 and .238 or m.index==3 and .394 or .328
    local y=r-m.doorHeight
    local root=s*(m.index==3 and 2.55 or .42)
    line(steel,.148,root,-.31,z,x,y,z)
    line(white,.076,root+side*.036,-.31,z,x+side*.036,y,z)
    line(metal,.058,root,-.35,z+(s==0 and -.76 or .72),x,y+.28,z)
    if detail then
        line(steel,.063,x,y+.09,z,x+side*.134,y-.01,z-.06)
        line(edge,.042,root-side*.067,-.46,z,x-side*.067,y,z)
    end
    wheel(x,y,z,r,side,detail)
end
local function backFirst(a,b)
    if a.depth==b.depth then return a.id<b.id end
    return a.depth>b.depth
end
local function drawParked(m,code,low,wingman)
    local t=parkedModel(m,low)
    G.mesh(t.points)
    local n=0
    for _,f in ipairs(t.panels) do
        local a=f[1]
        local d
        if a then
            if f.two or f.nx*(G.ex-a[1])+f.ny*(G.ey-a[2])+f.nz*(G.ez-a[3])>0 then
                d=(a.d+f[2].d+f[3].d+(f[4] and f[4].d or 0))/#f
                if f.section=="canopy" and G.ey>0 then d=d-.63 end
            end
        elseif f.mark then
            if abs(G.ex-f.x)>6 then
                local _,_,depth=G.project(f.x,f.y,f.z)
                d=depth-.52
            end
        elseif not f.slot or (code and (f.slot<3 or f.slot>4 or code=="XMA4" or code=="XAGM" or code=="RCL")) then
            local _,_,depth=G.project(f.x,f.y,f.z)
            d=depth+(G.ey>0 and .22 or -.07)
        end
        if d then
            f.depth=d
            n=n+1
            t.visible[n]=f
        end
    end
    for k=#t.visible,n+1,-1 do t.visible[k]=nil end
    table.sort(t.visible,backFirst)
    for k,f in ipairs(t.visible) do
        if f.slot and f.slot>2 and code=="RCL" then triplePod(f.x,f.y,f.z,not low)
        elseif f.slot then ordnance(f.x,f.y,f.z,f.slot<=2 and "MSSL" or code,not low)
        elseif f.mark then
            local side=G.ex<f.x and -1 or 1
            tailCode(side,f.x+side*(m.index==3 and .10 or .146),wingman,f.z+5.1)
        elseif f.wheel then parkedWheel(m,f,not low)
        else G.surface(f) end
        if k%64==0 then D.bayPart() end
    end
    D.bayPart()
end
function A.draw(i,code,x,z,wingman,low)
    local shape=origin(i,x,z)
    if shape.index then return drawParked(shape,code,low,wingman) end
    local t=low and far or full
    local s=G.ex<0 and -1 or 1
    local rear=G.ez<=-2.85
    local broad=abs(G.ex)>1.4
    local function surfaces(dir)
        if not rear and not shape.delta then stabilizer(dir) end
        wing(dir,code,shape,not low)
        if rear and not shape.delta then stabilizer(dir) end
        if shape.high then
            local a=1.18*dir
            line(steel,1.12,a,.63,-3.2,a,.63,-5.36)
            if G.ez>-3 then endPlate(dark,a,.63,-3.2,.49,.49,10) end
        end
    end
    local noseInFront=G.ez>=3 and G.ey<1.68
    -- Looking along the fuselage, both stabilizers are painted before
    -- the hull. Keep the entire undercarriage behind them on a rear view.
    -- From below and to the side the near leg instead overlaps the intake.
    local legInFront=G.ey<=-.2 and (broad or not rear)
    if rear then noseGear(s,not low) end
    gear(-s,false)
    surfaces(-s)
    if not rear and not noseInFront then noseGear(s,not low) end
    if not legInFront then gear(s,not low) end
    if not broad then surfaces(s) end
    local function engines()
        if shape.dual then engine(t,-.59) engine(t,.59)
        elseif not shape.high then engine(t,0) end
    end
    D.bayPart()
    if not rear then engines() end
    if G.ey>-.25 then duct(t) end
    skin(t.hull)
    if G.ey<=-.25 then duct(t) end
    line(metal,.028,0,-.145,7.44,0,-.17,7.96)
    D.bayPart()
    if not low then details(s) end
    if rear then cockpit(t,s) end
    if shape.twin then
        for j=1,2 do
            local dir=sides[j]*s
            rudder(1.05*dir,dir*(shape.angular and 1.09 or .46),s,false,wingman)
        end
    else rudder(0,0,s,not low,wingman) end
    if not rear then cockpit(t,s) end
    if legInFront then gear(s,not low) end
    if noseInFront then noseGear(s,not low) end
    D.bayPart()
    if broad then surfaces(s) end
    if rear then engines() end
    G.localSpace(0,0,0)
end
AC6HangarAircraft=A
