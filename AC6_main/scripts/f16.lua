-- Original F-16C visual mesh. Coordinates in aircraft space, nose +Z, starboard +X.
-- One indexed mesh shared by the game renderer and the offline GLB exporter.
local M={points={},faces={},parts={},mounts={},profiles={}}
local P,F=M.points,M.faces
local sin,cos,pi,sqrt=math.sin,math.cos,math.pi,math.sqrt
local part
local function joint(name,x,y,z,axis)
    part={name=name,x=x or 0,y=y or 0,z=z or 0,axis=axis,angle=0}
    M.parts[name]=part
end
local function point(x,y,z)
    local p={x=x,y=y,z=z,joint=part,id=#P+1}
    P[p.id]=p
    return p
end
local section=""
local function face(c,a,b,d,two)
    local x,y,z=b.x-a.x,b.y-a.y,b.z-a.z
    local u,v,w=d.x-a.x,d.y-a.y,d.z-a.z
    local i,j,k=y*w-z*v,z*u-x*w,x*v-y*u
    local l=sqrt(i*i+j*j+k*k)
    if l<.000001 then return end
    F[#F+1]={a,b,d,c,i/l,j/l,k/l,two,id=#F+1,section=section}
end
local function quad(c,a,b,d,e,two)
    face(c,a,b,d,two)
    face(c,a,d,e,two)
end
-- Longitudinal sections, from tail to nose. Each station is
-- z, centre height, half width, upper radius, lower radius, material.
local function loft(n,rows,x,cap)
    -- Share the original cross-sections with the parked model. Later
    -- pitot, detail and flight LOD passes must not replace the source.
    if (section=="" or section=="canopy" or section=="intake") and not M.profiles[section] then
        M.profiles[section]=rows
    end
    local prev
    for r,s in ipairs(rows) do
        local ring={}
        for i=1,n do
            local t=(i-1)*2*pi/n
            local u=sin(t)
            ring[i]=point(x+s[3]*cos(t),s[2]+(u<0 and s[5] or s[4])*u,s[1])
        end
        ring[n+1]=ring[1]
        if prev then
            for i=1,n do
                local c=s[6]
                if type(c)=="table" then c=c[(i-1)%#c+1] end
                quad(c,prev[i],prev[i+1],ring[i+1],ring[i])
            end
        end
        if cap and (r==1 or r==#rows) then
            for i=2,n-1 do
                if r==1 then face(cap,ring[1],ring[i+1],ring[i])
                else face(cap,ring[1],ring[i],ring[i+1]) end
            end
        end
        prev=ring
    end
end
-- Thin tapered lifting surfaces. Each station is x, height, front, rear, thickness.
local function foil(s,rows,top,bottom,edge)
    local last
    for r,v in ipairs(rows) do
        local x,y,a,b,t=s*v[1],v[2],v[3],v[4],v[5]
        local row={point(x,y,a),point(x,y+t,b+(a-b)*.65),point(x,y+t*.26,b),point(x,y-t*.62,b+(a-b)*.55)}
        if last then
            for i=1,4 do
                local j=i%4+1
                local c=i==1 and edge or (i==2 and top or bottom)
                if s==1 then quad(c,last[i],row[i],row[j],last[j])
                else quad(c,last[i],last[j],row[j],row[i]) end
            end
        end
        if r==#rows or r==1 then quad(edge,row[1],row[2],row[3],row[4],true) end
        last=row
    end
end
-- Swept vertical surfaces with a ridge along the chord.
local function fin(x,rows,col)
    local last
    for _,v in ipairs(rows) do
        local y,a,b,t=v[1],v[2],v[3],v[4]
        local row={point(x,y,a),point(x+t,y,a*.66+b*.34),point(x,y,b),point(x-t,y,a*.66+b*.34)}
        if last then
            for i=1,4 do
                local j=i%4+1
                quad(col,last[i],last[j],row[j],row[i])
            end
        end
        last=row
    end
    quad(col,last[1],last[2],last[3],last[4],true)
end

joint("Hull")
local hull=part
local skin,light,dark,slate=1,2,3,4
local metal,black,glass,rim=5,6,7,8
-- Blended spine, radome and pitot.
loft(12,{
    {-6.38,-.08,.68,.72,.67},
    {-5.14,-.02,.83,.88,.82,slate},
    {-2.85,0,.9,.99,.93,slate},
    {-.25,.035,.85,.91,.96,skin},
    {1.55,.075,.73,.78,.86,skin},
    {3.5,.09,.615,.6,.62,light},
    {4.72,.05,.56,.49,.5,light},
    {5.35,.012,.505,.46,.43,light},
    {6.48,-.055,.344,.31,.295,dark},
    {7.46,-.145,.041,.045,.041,dark}
},0,black)
loft(5,{{7.43,-.145,.032,.032,.032},{7.96,-.17,.006,.006,.006,metal}},0)
-- Bubble canopy with seal, breaker hoop and smoked windscreen.
section="canopy"
loft(10,{
    {1.28,.69,.18,.13,.19},
    {2.15,.67,.364,.435,.25,rim},
    {2.27,.67,.374,.462,.25,glass},
    {2.32,.67,.381,.476,.25,black},
    {3.31,.64,.423,.641,.27,glass},
    {3.94,.594,.38,.591,.255,glass},
    {4.46,.538,.304,.327,.21,glass},
    {4.88,.477,.12,.042,.15,rim}
},0)
-- Underslung intake, recessed dark throat and rolled lip.
section="intake"
loft(10,{
    {-3.34,-.41,.38,.3,.35},
    {-.5,-.61,.77,.55,.62,skin},
    {2.62,-.644,.733,.31,.59,light},
    {2.86,-.652,.7,.29,.566,light},
    {2.88,-.652,.635,.226,.498,rim},
    {2.52,-.652,.594,.203,.442,black}
},0,black)
-- Single fin, leading edge fairing and moveable rudder.
section="fin"
fin(0,{{.62,-1.44,-6.09,.26},{1.05,-2.72,-6.01,.157},{1.22,-3.1,-5.84,.12}},slate)
fin(0,{{1.05,-2.93,-5.19,.128},{2.84,-4.67,-5.79,.065},{3.22,-5.06,-5.89,.054}},skin)
fin(0,{{3.22,-5.06,-5.89,.054},{3.36,-5.1,-5.93,.042}},13)
loft(6,{{-6.46,3.33,.06,.056,.056},{-4.95,3.33,.064,.054,.054,dark}},0,rim)
M.beacon=point(0,3.39,-6.32)
joint("Rudder",0,1.14,-5.16,"swept")
fin(0,{{1.14,-5.16,-6.07,.055},{3.21,-5.87,-6.27,.027}},slate)
part=hull
-- Nozzle shroud, segmented petals and recessed burner.
section="nozzle"
loft(16,{{-7.25,-.08,.5,.5,.5},{-6.61,-.08,.666,.666,.666,{metal,8}},
    {-6.34,-.08,.677,.677,.677,dark}},0)
loft(16,{{-6.86,-.08,.39,.39,.39},{-7.25,-.08,.461,.461,.461,black},
    {-7.25,-.08,.5,.5,.5,rim}},0)
local hot=point(0,-.08,-6.865)
local prev
for i=0,16 do
    local a=2*pi*i/16
    local v=point(.406*cos(a),-.08+.406*sin(a),-6.865)
    if prev then face(9,hot,v,prev) end
    prev=v
end
M.burner=point(0,-.08,-7.26)
M.lights={}
for s=-1,1,2 do
    part=hull
    section="wing"
    -- Leading edge extensions, mainplane and separate trailing flaperon.
    foil(s,{{.42,.04,4.04,-6.14,.37},{1.035,.025,2.21,-5.82,.163},
        {1.22,.028,1.39,-3.12,.106}},skin,skin,light)
    foil(s,{{1.01,.047,1.68,-2.39,.138},{2.66,.041,.33,-2.41,.103},
        {4.46,.03,-1.16,-2.49,.06}},skin,skin,light)
    foil(s,{{4.46,.03,-1.16,-2.49,.06},{4.59,.03,-1.27,-2.5,.055}},13,dark,13)
    foil(s,{{4.59,.03,-1.27,-2.5,.055},{4.83,.03,-1.46,-2.51,.049}},dark,dark,slate)
    joint("Flaperon"..s,0,.049,-2.44,"x")
    foil(s,{{1.18,.041,-2.37,-3.136,.05},{4.78,.03,-2.48,-3.11,.025}},slate,dark,skin)
    joint("Stabilator"..s,0,-.084,-5.57,"x")
    section="tail"
    foil(s,{{1.015,-.084,-3.87,-7.035,.082},{2.96,-.25,-5.54,-6.98,.058},
        {3.17,-.27,-5.76,-6.76,.03}},skin,slate,light)
    part=hull
    -- Aft shoulder and twin ventral strakes.
    foil(s,{{.52,.005,-2.92,-6.47,.233},{1.09,-.016,-3.08,-5.937,.13}},slate,dark,skin)
    fin(.622*s,{{-1.414,-4.04,-4.75,.024},{-.48,-2.14,-4.51,.058}},dark)
    for j=-1,1,2 do
        section="brake"
        joint("Brake"..s.."_"..j,.873*s,.012+j*.074,-5.875,"x")
        local function plate(u,v,h)
            return point(s*(.702+u*.395),.012+j*(.074+h),-5.875-v)
        end
        local a,b,c,d=plate(0,0,0),plate(1,0,0),plate(.94,1.02,-.058),plate(.065,1.02,-.058)
        quad(skin,a,b,c,d,true)
        local function inner(c,x1,y1,x2,y2,h)
            local l,r=x1,x2
            if s==j then l,r=r,l end
            quad(c,plate(l,y1,-.057*y1-h),plate(r,y1,-.057*y1-h),
                plate(r,y2,-.057*y2-h),plate(l,y2,-.057*y2-h))
        end
        inner(11,.08,.03,.92,.98,.012)
        inner(8,.18,.26,.82,.81,.018)
        inner(5,.45,.05,.55,.65,.03)
        for u=.24,.7,.4 do
            for v=.31,.8,.19 do inner(6,u,v,u+.12,v+.10,.022) end
        end
    end
    part=hull
    -- Keep rails and pylons on the shell. Number stores from tips inward,
    -- port before starboard, in the same order as the two weapon racks.
    for n=1,3 do
        section=n==1 and "rail" or "store"
        local x=({4.88,4.04,3.16})[n]
        local y=n==1 and .027 or -.37
        local z=({-2.155,-1.863,-1.36})[n]
        local slot=2*n-(s<0 and 1 or 0)
        M.mounts[slot]={x=x*s,y=y,z=z}
        if n==1 then
            fin(4.68*s,{{-.042,z+.68,z-.51,.095},{.07,z+.73,z-.47,.09}},dark)
        else
            fin(x*s,{{y,z+.52,z-.58,.036},{.027,z+.82,z-.38,.074}},dark)
        end
        local start=#F+1
        loft(6,{{z-1.473,y,.078,.078,.078},{z+1.04,y,.082,.082,.082,12},
            {z+1.51,y,.019,.019,.019,2}},x*s,black)
        for k=0,3 do
            local a=k*pi*.5+pi*.25
            local function tip(r,h) return point(s*x+cos(a)*r,y+sin(a)*r,z+h) end
            quad(dark,tip(.069,-.88),tip(.246,-1.344),tip(.246,-1.5),tip(.069,-1.424),true)
        end
        for j=start,#F do F[j].mount=slot end
    end
    M.lights[s]=point(s*4.78,.11,-2.36)
end
-- Keep the wingtip missiles and replace each RCL station with three slim
-- bodies. Falcon stores are indexed by wing, A-10 stores by station pair.
function M.rocketBanks(mesh,v,firstSlot)
    local stores={}
    for _,obj in ipairs(mesh.stores) do
        if obj.mount<=2 then stores[#stores+1]=obj end
    end
    for slot=firstSlot,6 do
        local pos=mesh.mounts[slot]
        for _,off in ipairs(AC6Flight.rocketTubes) do
            local x,y,z=pos.x+off[1],pos.y+off[2],pos.z
            local i=#stores+1
            stores[i]={v(x,y,z-1.47),v(x,y,z+1.48),section="store",mount=slot,id=4100+i}
        end
    end
    mesh.rocketStores=stores
end
-- The orbit LOD shares all pivots with the source mesh. Give it separate
-- vertex and face lists so it never sorts or transforms hidden source geometry.
function M.orbitMesh(build)
    M.stores={}
    local oldP,oldF=P,F
    P,F={},{}
    local function bind(name,group)
        part,section=M.parts[name],group or ""
    end
    build(bind,point,face,quad,loft)
    M.orbitPoints,M.orbitFaces=P,F
    P,F=oldP,oldF
end
-- Reuse the same indexed lofts and hinges for other aircraft without
-- appending a single vertex to the Falcon or changing its orbit mesh.
function M.build(build)
    local master,points,faces,piece,group=M,P,F,part,section
    M={points={},faces={},parts={},profiles={},lights={},stores={}}
    P,F,section=M.points,M.faces,""
    local function bind(name,tag)
        part,section=M.parts[name],tag or ""
    end
    joint("Hull")
    build(M,bind,joint,point,face,quad,loft,foil,fin)
    local result=M
    M,P,F,part,section=master,points,faces,piece,group
    return result
end
AC6Mesh=M
