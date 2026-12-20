"""Run from mod root. Shares Lua 5.1 Forts mocks with check.py."""
from pathlib import Path
exec(Path('tools/check.py').read_text().split('tex={}')[0])
lua.execute("""
local d,f,t,c=AC6Draw,AC6Flight,AC6Bay,AC6Camera
screenW,screenH=1920,1080
d.resize()
local p={}
assert(c.scene==t)
local function key(k)
    assert(OnKey(k,true)) OnKey(k,false) run(2)
end
assert(OnKey("m",true))
key("x") assert(c.scene==t)
-- All four edges are inclusive. Check actual crossings on both fast
-- paths and on the low-level swept-probe path, without a camera.
local bounds=t.bounds
assert(AC6Region.inside(bounds.west,bounds.north) and AC6Region.inside(bounds.east,bounds.south))
for _,edge in ipairs({{bounds.west,0,-1,0},{bounds.east,0,1,0},
        {2400,bounds.south,0,-1},{2400,bounds.north,0,1}}) do
    for _,height in ipairs({10,160,9500}) do
        t.reset(p)
        p.fx,p.fz=edge[3],edge[4]
        p.rx,p.rz=p.fz,-p.fx
        p.x,p.y,p.z=edge[1]-p.fx*.1,height,edge[2]-p.fz*.1
        assert(t.step(p,{},1/120) and p.x==AC6Mission.centreX and p.y==4740/f.feetPerMetre and p.z==AC6Mission.centreZ)
    end
end
assert(t.shot(4880,600,13400,0,-100,0)<1)
assert(t.shot(4880,600,13400,0,-30,0)==1)
t.reset(p)
p.x,p.y,p.z=4880,562,13400
assert(t.step(p,{},1/120) and p.y==4740/f.feetPerMetre)
print("Chart bounds, four-way resets and hillside sweeps passed")
-- Spawn, bridge gap, deck edge, low passes, collapsed deck, towers and buildings.
for _,shortcut in ipairs({false,true}) do
    t.reset(p,shortcut)
    for i=1,(shortcut and 1600 or 9800) do
        assert(not t.step(p,{},1/120),"spawn route collision")
    end
end
local function pass(x,y,z,mode)
    f.reset(p)
    p.x,p.y,p.z=x,y,z
    for i=1,160 do
        local cam=c.view(p,mode)
        if t.step(p,{},1/120) then
            assert(p.x==AC6Mission.centreX and p.y==4740/f.feetPerMetre)
            return i
        end
    end
    return 0
end
for _,case in ipairs({{1840,31,-90,false},{1840,90,-90,true},{1840,110,-90,false},
        {4380,90,-90,false},{4020,40,-90,true},{3570,128,-100,true},
        {3578,128,-100,true},{3585,128,-100,false},{-2090,52,-815,true},{4100,.52,-480,true}}) do
    local i=pass(case[1],case[2],case[3],1)
    assert((i>0)==case[4],"hit test at "..case[1].."/"..case[2])
    for m=2,3 do assert(i==pass(case[1],case[2],case[3],m)) end
end
f.reset(p)
p.x,p.y,p.z=1840,90,30
assert(c.view(p,1).arm<1 and not t.step(p,{},1/120))
local ap=AC6Sites.airport
for dx=-1600,1600,100 do
    assert(t.isLand(ap.x+dx,ap.z-290) and t.isLand(ap.x+dx,ap.z+640))
end
assert(t.shot(ap.x-1500,4,ap.z,3000,0,0)==1)
assert(t.shot(ap.x,50,ap.z+516,0,-40,0)<1)
assert(t.shot(ap.x+725,90,ap.z+434,0,-65,0)<1)
print("Bay spawn, controls, bridge gap, tower, wing, city and boom checks passed")
-- ALT and the swept collision planes use the same rebuilt geometry.
t.reset(p,true)
assert(math.abs(f.altitude(p.y,p)-864)<.01)
assert(math.abs(f.altitude(94,p)-308.399)<.01)
assert(math.abs(f.altitude(264,p)-866.142)<.01)
p.y=f.worldY(41999,p) p.fy,p.fz,p.uy,p.uz=1,0,0,-1
t.step(p,{},1/120)
assert(f.altitude(p.y,p)==42000 and p.y<=f.worldY(42000,p))
for _,x in ipairs({1090,2330,3570,4810}) do
    p.x,p.z=x-14,0
    for _,h in ipairs({151,204,255}) do
        p.y=h
        assert(t.arm(p,28,0,0)<1,"no collision at beam "..h)
    end
    p.y=120
    assert(t.arm(p,28,0,0)==1,"blocked tower opening")
    p.z=20 p.y=238
    assert(t.arm(p,28,0,0)<1,"missing upper tower")
end
-- At the middle of the first main span the hanger extends from Y=94 to
-- Y=108. Verify both world positions in the real painter's output.
local function pair(x,z,fx,fz,low,orbit)
    t.reset(p)
    p.x,p.y,p.z=x,125,z
    p.fx,p.fz,p.rx,p.rz=fx,fz,fz,-fx
    c.external=orbit
    d.begin() t.draw(p,low) local n=d.finish()
    c.external=false
    for side=-20,20,40 do
        local dx,dz=1710-x,side-z
        local k=d.focal/(dx*fx+dz*fz)
        local u,v=d.cx+(dx*fz-dz*fx)*k,d.cy+24*k
        local hit=false
        for i=1,n do
            local o=controls["ac6_slot_"..i]
            if o.color[1]==54 and o.color[2]==49 and o.color[3]==49
                and math.abs(o.pos.x+o.size.x*.5-u)<1.1
                and math.abs(o.pos.y+o.size.y*.5-v)<1.1 then hit=true break end
        end
        assert(hit,"missing hanger at Z="..side.." from "..x.."/"..z)
    end
end
for _,low in ipairs({false,true}) do
    pair(810,0,1,0,low,false)
    pair(-440,0,1,0,low,false)
    pair(1890,-780,0,1,low,false)
    pair(1890,780,0,-1,low,false)
end
pair(810,0,1,0,false,true)
print("Bay ALT, tower collision and paired hanger projection passed")
-- Back-project the whitecaps in three independent frames. Advancing the
-- aircraft or changing ALT must not move those crests in world space.
local function footprints(y,z,low)
    f.reset(p)
    p.y,p.z=y,z
    d.begin() d.sea(p,low) local n=d.finish()
    local points={}
    for i=1,n do
        local o=controls["ac6_slot_"..i]
        if o.file:find("/sea/crest") then
            local u=o.pos.x+o.size.x*.5-d.cx
            local v=o.pos.y+o.size.y*.5-d.cy
            assert(v>0)
            points[#points+1]={u*y/v,z+d.focal*y/v,o.size.x}
        end
    end
    return points
end
for _,low in ipairs({false,true}) do
    local base=footprints(25,0,low)
    for _,z in ipairs({0,25}) do
        local count=0
        local pts=footprints(z==0 and 75 or 25,z,low)
        for _,a in ipairs(base) do
            for _,b in ipairs(pts) do
                if (a[1]-b[1])^2+(a[2]-b[2])^2<16 and (z==0 or b[3]>a[3]) then
                    count=count+1 break
                end
            end
        end
        assert(count>=5,"missing water parallax")
    end
end
print("World-space whitecaps, height and forward parallax passed")
-- Compare the actual water effects on a low pass through each channel.
for _,low in ipairs({false,true}) do
    for _,pt in ipairs({{10100,3030},{2260,8510}}) do
        f.reset(p)
        p.x,p.y,p.z=pt[1],65,pt[2]
        p.fy,p.fz,p.uy,p.uz=-.42,math.sqrt(1-.42^2),math.sqrt(1-.42^2),.42
        assert(not AC6Region.mainland(p.x,p.z))
        d.begin() t.draw(p,low)
        local waves,foam=0,0
        for j=1,d.finish() do
            local s=controls["ac6_slot_"..j]
            if s.file:find("/sea/swell") then waves=waves+1 end
            if s.file:find("/sea/crest") then foam=foam+1 end
        end
        assert(waves>0 and foam>0,"river missing surface detail at "..p.z)
    end
end
print("Both tributaries use swells and whitecaps at both detail settings")
-- Same pose, different roll. Verify the actual drawable files and screen
-- centres, including upside-down flight. Restrict checks to the shared FOV.
local function bank(step,low)
    local a,b,r=math.rad(271),math.rad(-3),math.rad(step*5)
    local sa,ca,sb,cb,sr,cr=math.sin(a),math.cos(a),math.sin(b),math.cos(b),math.sin(r),math.cos(r)
    p.x,p.y,p.z=-720,396,50
    p.rx,p.ry,p.rz=ca*cr+sa*sb*sr,-cb*sr,-sa*cr+ca*sb*sr
    p.fx,p.fy,p.fz=sa*cb,sb,ca*cb
    p.ux,p.uy,p.uz=ca*sr-sa*sb*cr,cb*cr,-sa*sr-ca*sb*cr
    d.begin() t.draw(p,low) d.finish()
    local set={}
    for _,o in pairs(controls) do
        if o.show and o.file and o.parent=="ac6_flight" then
            for _,old in ipairs({"city","trees","skyline","facade","water"}) do
                assert(not o.file:find("/bay/"..old),"screen-space terrain regression")
            end
            local kind,frame=o.file:match("/([bp]%d)_(%d+)%.png$")
            if kind then
                local x,y=o.pos.x+o.size.x*.5-d.cx,o.pos.y+o.size.y*.5-d.cy
                set[#set+1]={kind,tonumber(frame),x,y,o.size.x}
            end
        end
    end
    return set,cr,sr
end
for _,low in ipairs({false,true}) do
    local base=bank(0,low)
    for _,step in ipairs({3,13,18,36,54}) do
        local shot,cr,sr=bank(step,low)
        local hits={p=0,b=0}
        for _,v in ipairs(base) do
            local x,y=v[3]*cr+v[4]*sr,v[4]*cr-v[3]*sr
            if math.abs(x)<d.cx-5 and math.abs(y)<d.cy-5 then
                local ok=false
                for _,w in ipairs(shot) do
                    if w[1]==v[1] and w[2]==(v[2]-step)%72 and math.abs(w[3]-x)<2
                        and math.abs(w[4]-y)<2 and w[5]==v[5] then ok=true break end
                end
                assert(ok,"lost or upright "..v[1].." at roll "..step*5)
                local k=v[1]:sub(1,1)
                hits[k]=hits[k]+1
            end
        end
        assert(hits.p>0 and hits.b>0,"empty roll sample")
    end
end
print("Cloud and city world alignment passed at 15, 65, 90, 180 and 270 degrees")
print("route low mean-slots max-slots peak-frame mean-mutations max-mutations")
function route(kind,low)
 local max,sum,changes,peak=0,0,0,0
 local worst=0
 t.reset(p)
 for i=1,480 do
   local q=i/480
   local a,b,r=0,0,0
   if kind==1 then p.x,p.y,p.z=-3400+q*13500,335,-446+q*1418 a=math.rad(84)
   elseif kind==2 then p.x,p.y,p.z=7900-q*8300,56-q*24,-330 a=math.rad(267)
   elseif kind==3 then p.x,p.y,p.z=4200,67,-1200+2400*q a=math.rad(6)
   elseif kind==4 then p.x,p.y,p.z=-1210,650,14 a=6.28*q b=-.3-.8*math.sin(6.28*q) r=6.28*q
   elseif kind==5 then p.x,p.y,p.z=5750,370,250 a=6.28*q b=-.15 r=12.56*q
   elseif kind==6 then p.x,p.y,p.z=2530,130,-360 a=6.28*q b=-.18 r=q*12.56
   elseif kind==7 then p.x,p.y,p.z=-720,396,50 a=math.rad(271) b=-.052 r=q*6.28
   elseif kind==8 then p.x,p.y,p.z=-3400+3500*q,375,-550 a=math.rad(84) b=-.23 r=6.28*q*3
   elseif kind==9 then p.x,p.y,p.z=100+7350*q,95,-20 a=math.rad(90) b=-.095 r=6.28*q*2
   elseif kind==10 then p.x,p.y,p.z=7830-7850*q,172-65*q,-540-380*q a=math.rad(267) b=-.01
   elseif kind==11 then p.x,p.y,p.z=3650-3000*q,171,112 a=math.rad(270) r=math.rad(-5)
   elseif kind==12 then p.x,p.y,p.z=2020,6+350*q,-1740-3700*q a=math.rad(180) b=-.09
   elseif kind==13 then p.x,p.y,p.z=2110+1780*q,228,-1770-7700*q a=math.rad(170) b=1.57*math.sin(q*12.56) r=18.85*q
   elseif kind==14 then p.x,p.y,p.z=4380-2900*q,172,210 a=math.rad(270) r=q*6.28
   elseif kind==15 then p.x,p.y,p.z=3800,4800+q*7700,-5850+q*14200 a=q*6.28 b=-1.1 r=q*6.28
   elseif kind==16 then p.x,p.y,p.z=-15300+q*57000,1280,5580 a=q*12.56 b=-.40 r=q*6.28
   elseif kind==17 then p.x,p.y,p.z=12700,8200,19200 a=q*6.28 b=-.8 r=q*12.56
   elseif kind==18 then p.x,p.y,p.z=-20900+q*64800,570,-2800 a=6.28*q b=-.18 r=q*6.28
   elseif kind==19 then p.x,p.y,p.z=5700,1840,10900+12400*q a=6.28*q b=-.27 r=q*6.28
   elseif kind==21 then p.x,p.y,p.z=-10500+q*5200,145+q*100,2200 a=math.rad(90) b=-.17
   elseif kind==22 then p.x,p.y,p.z=-7900,1200,600+q*3000 a=q*6.28 b=-.94 r=q*6.28
   elseif kind==23 then p.x,p.y,p.z=13000,380,3200 a=q*6.28 b=-.16 r=q*6.28
   elseif kind==20 then p.x,p.y,p.z=3700,12500,11000 a=6.28*q b=-1.58 r=q*6.28
   end
   local sa,ca,sb,cb,sr,cr=math.sin(a),math.cos(a),math.sin(b),math.cos(b),math.sin(r),math.cos(r)
   p.rx,p.ry,p.rz=ca*cr+sa*sb*sr,-cb*sr,-sa*cr+ca*sb*sr
   p.fx,p.fy,p.fz=sa*cb,sb,ca*cb
   p.ux,p.uy,p.uz=ca*sr-sa*sb*cr,cb*cr,-sa*sr-ca*sb*cr
   d.begin() calls=0
   t.draw(p,low)
   local n=d.finish()
   local bg=controls.ac6_slot_1
   assert(bg.pos.x<=0 and bg.pos.y<=0 and bg.pos.x+bg.size.x>=d.w and bg.pos.y+bg.size.y>=d.h)
   assert(bg.size.x<=3.1*d.h and bg.size.y<=3.1*d.h)
   if n>max then max=n worst=i end
   sum=sum+n
   if i>1 then changes=changes+calls peak=math.max(peak,calls) end
 end
 assert(max<=(low and 250 or 330),"city budget regression")
 print(kind,low,math.floor(sum/480),max,worst,math.floor(changes/479),peak)
end
for i=1,23 do route(i,false) route(i,true) end
""")
