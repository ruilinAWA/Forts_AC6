"""Check actual HUD slots, camera axes and head cue geometry without a live game."""
from pathlib import Path

exec(Path('tools/check.py').read_text('utf8').split("snap('launch')")[0])
lua.execute("""
dofile("tools/weapon_fixture.lua")
local C,D,W,R=AC6Camera,AC6Draw,AC6Weapons,AC6Radar
local p,s=spawn(1,1)
local function eq(a,b) assert(math.abs(a-b)<.015,tostring(a).." vs "..b) end
local function bounds(name)
    local o=assert(active(name),name)
    return table.concat({o.pos.x,o.pos.y,o.size.x,o.size.y},",")
end
local function look(mode,a,b)
    C.reset()
    if a then
        C.look({c=true,l=a>=0,j=a<0},math.abs(a)/2.2,mode)
        C.look({c=true,i=b>=0,k=b<0},math.abs(b)/1.55,mode)
        for i=1,90 do C.look({c=true},1/120,mode) end
    end
    return C.view(p,mode)
end
local function draw(c,mode,radar)
    D.begin() D.airspace()
    C.hud(p,c,mode,mode==2 and D.cockpit)
    W.hud(p,c)
    if radar then R.hud(p,c.alert,c.scopeLevel,.01) end
    D.finish()
    assert(not active("hud_orbit"))
end

screenW,screenH=1920,1080
D.resize()
local initial=look(1)
draw(initial,1,true)
local panel=bounds("hud_simple")
local function corners()
    return bounds("hud_r_destroyed")..bounds("hud_r_scope_wide")..bounds("hud_w_xma4")
end
local fixed=corners()
for _,angle in ipairs({0,.18,-.22,math.pi/2,math.pi}) do
    local c=look(1,angle,0)
    draw(c,1,true)
    assert(C.external and not c.head and corners()==fixed)
    if angle==0 then
        assert(panel==bounds("hud_simple") and c.mix==0)
    elseif math.abs(angle)<1 then
        assert(c.hudX and (c.hudX-D.cx)*angle>0 and active("hud_simple"))
    else
        assert(not c.hudX and not active("hud_simple") and not active("nose"))
    end
end
-- Switch to the fixed cockpit from an active orbit. No held motion or
-- return easing may leak into a subsequent first-person view.
C.look({c=true,i=true,j=true},.15,2)
local c=C.view(p,2)
draw(c,2,true)
assert(c.cockpit and not (c.head or c.free or C.external))
assert(active("cockpit") and active("hud_full") and corners()==fixed)
eq(c.fx,p.fx) eq(c.fy,p.fy) eq(c.fz,p.fz)
assert(not C.view(p,3).free)

-- A normal contact, NEXT, a ground X with a TGT tag, a main lock,
-- its secondary and two friendlies all remain visible during an orbit.
local function contacts(mode,angle)
    local cam=look(mode,angle,0)
    s.targets,s.friends={},{}
    local function place(x,y,kind)
        local d=1500
        local dx,dy=(x-D.cx)*d/D.focal,(D.cy-y)*d/D.focal
        local o=contact(s,cam.x+cam.fx*d+cam.rx*dx+cam.ux*dy,
            cam.y+cam.fy*d+cam.ry*dx+cam.uy*dy,
            cam.z+cam.fz*d+cam.rz*dx+cam.uz*dy,kind)
        o.visible=true
        return o
    end
    local main=place(500,310,"air")
    local aux=place(700,405,"air")
    local nextOne=place(1110,350,"air")
    local ground=place(975,555,"ground")
    ground.required=true
    main.locked,aux.secondary=true,true
    s.selected,s.salvo,s.nextId=main,{main,aux},nextOne.id
    local escort=place(1280,560,"air")
    local ally=place(1400,330,"air")
    s.targets[5],s.targets[6]=nil,nil
    s.friends,s.wingman={escort,ally},1
    escort.role,ally.role="wing","windhover"
    draw(cam,mode)
    for _,key in ipairs({"tgt","blocked","next","special","secondary","f4e",
        "friendly_air","windhover","wingman","garuda2"}) do
        assert(active("hud_w_"..key),key.." missing in view "..mode)
    end
    eq(main.hx,500) eq(main.hy,310) eq(aux.hx,700)
    assert(s.selected==main and main.locked and s.salvo[2]==aux)
    local label=assert(active("hud_w_f4e"))
    eq(label.pos.x,518) eq(label.pos.y,290)
    s.salvo={main}
    local edge=place(D.w-1,3,"air")
    main.x,main.y,main.z=edge.x,edge.y,edge.z
    edge.visible=false
    draw(cam,mode)
    -- A label clips naturally at the edge instead of flipping to the other side.
    eq(main.hx,D.w-1) eq(main.hy,3)
    assert(not active("hud_w_f4e"))
    edge=place(D.w-45,15,"air")
    main.x,main.y,main.z=edge.x,edge.y,edge.z
    edge.visible=false
    draw(cam,mode)
    label=assert(active("hud_w_f4e"))
    eq(label.pos.x,D.w-27) eq(label.pos.y,-5)
end
for _,view in ipairs({1,3}) do
    for _,a in ipairs({0,-math.pi/2,math.pi}) do contacts(view,a) end
end
print("PASS fixed corner HUD, chase, cockpit and contacts through 180 degrees")

-- The head reference uses the aircraft's right, forward and down axes.
-- Sample the endpoints before antialiasing and compare with camera dot
-- products, including a rolled aircraft and edge-on views.
s.targets,s.friends,s.selected,s.salvo,s.wingman={},{},nil,{},nil
local line=D.lineBounds
local function point(c,r,u,f)
    local x,y,z=r*p.rx+u*p.ux+f*p.fx,r*p.ry+u*p.uy+f*p.fy,r*p.rz+u*p.uz+f*p.fz
    return D.cx+x*c.rx+y*c.ry+z*c.rz,D.h*.735-x*c.ux-y*c.uy-z*c.uz
end
local function cue(a,b)
    local c=look(3,a,b)
    local edges={}
    D.lineBounds=function(x,y,u,v,w)
        edges[#edges+1]={x,y,u,v}
        return line(x,y,u,v,w)
    end
    D.begin() C.hud(p,c,3) D.finish()
    D.lineBounds=line
    local k=math.min(D.w/1920,D.h/1080)
    local function vertex(r,u,f)
        local x,y=point(c,r*k,u*k,f*k)
        for _,edge in ipairs(edges) do
            for i=1,3,2 do
                if math.abs(edge[i]-x)<.02 and math.abs(edge[i+1]-y)<.02 then return end
            end
        end
        error("missing reference point "..r.."/"..u.."/"..f)
    end
    if b==0 then
        assert(#edges==3)
        eq(edges[1][2],D.h*.735) eq(edges[1][4],D.h*.735)
    else
        assert(#edges==5)
        vertex(-90,0,-90) vertex(90,0,-90)
    end
    vertex(0,0,90) vertex(0,-45,-67.5)
end
for _,size in ipairs({{1280,720},{1920,1080},{3440,1440},{1024,768}}) do
    screenW,screenH=unpack(size) D.resize()
    for _,a in ipairs({0,.27,-1.31,math.pi/2,math.pi}) do
        for _,b in ipairs({-math.pi/2,-.81,0,.28,math.pi/2}) do cue(a,b) end
    end
    for _,axis in ipairs({"x","y","z"}) do
        p["r"..axis],p["u"..axis]=p["u"..axis],-p["r"..axis]
    end
end
print("PASS 100 head-reference projections across four HUD sizes")
""")
