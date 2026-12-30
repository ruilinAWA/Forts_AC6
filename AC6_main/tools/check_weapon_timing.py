"""Video-timed player weapons: slant range, seeker art, expenditure and independent rails."""
from pathlib import Path
exec(Path('tools/check.py').read_text('utf-8').split("snap('launch')")[0])
lua.execute('dofile("tools/weapon_fixture.lua")')
lua.execute("""
local W,D=AC6Weapons,AC6Draw
local function near(a,b) assert(math.abs(a-b)<.001,a.." vs "..b) end
local function draw(p)
    local c=AC6Camera.view(p,3)
    D.begin()
    W.hud(p,c)
    D.finish()
end
local function visible(name) return active("hud_w_"..name) end
local function tally(name)
    local n=0
    for _,c in pairs(controls) do
        if c.show and c.file==AC6Media("hud_w_"..name)..".png" then n=n+1 end
    end
    return n
end
local function selectStore(plane,slot,code)
    local p,s,r=spawn(plane,slot)
    if code=="MSSL" then
        W.press(p,{},"1")
        r=s.racks[1]
    end
    assert(r.code==code)
    return p,s,r
end
local function point(p,o,d)
    local x,y=o.x-p.x,o.y-p.y
    o.z=p.z+math.sqrt(d*d-x*x-y*y)
end
-- Range is measured to the target, not horizontally on the map. In particular
-- 3,800 m and 6,000 m are not whole numbers of HUD feet.
local locks={
    {1,1,"MSSL","air",2500,"seeker_diamond","lock"},
    {2,1,"MSSL","ground",2500,"seeker_diamond","ground_lock"},
    {3,1,"MSSL","air",2500,"seeker_diamond","lock"},
    {1,1,"XMA4","air",8000,"seeker_cross","special"},
    {2,2,"XMA4","air",8000,"seeker_cross","special"},
    {2,1,"LASM","ground",8000,"seeker_cross","ground_sp"},
    {2,3,"GPB","ground",3800,"gpb_lock","gpb_lock"},
    {3,3,"XAGM","ground",6000,"seeker_cross","ground_sp"}
}
for _,size in ipairs({{1920,1080},{1280,720}}) do
    screenW,screenH=unpack(size)
    D.resize()
    for _,v in ipairs(locks) do
        local plane,slot,code,kind,range,cursor,locked=unpack(v)
        local p,s,r=selectStore(plane,slot,code)
        local o=contact(s,range*.12,kind=="air" and p.y or 10,range,kind)
        o.required=true
        point(p,o,range+.05)
        step(p,80)
        draw(p)
        assert(s.selected==o and not o.inRange and not o.locked and not visible(locked),code)
        assert(visible("tgt"))
        point(p,o,range)
        step(p,1)
        draw(p)
        assert(o.inRange and o.since==s.tick and not o.locked and visible(cursor),code)
        local start=visible(cursor).pos.x
        step(p,o.seekTicks-1)
        draw(p)
        assert(not o.locked and visible(cursor).pos.x>start+20,code)
        step(p,1)
        draw(p)
        local mark=visible(locked)
        assert(mark and #s.salvo==1 and s.salvo[1]==o and o.locked and visible("tgt"),code)
        assert(mark.color[1]>mark.color[2] and mark.color[4]>0)
        if code~="MSSL" then assert(mark.color[4]>=225,code.." SP capture too dim") end
        if code=="GPB" then
            assert(o.seekTicks==4 and tally("gpb_lock")==1 and not visible("ccip"))
            assert(not visible("ground_sp") and not visible("ground_lock") and not visible("ground"))
            assert(math.abs(mark.size.x-74*size[2]/1080)<1)
            assert(math.abs(mark.pos.x+mark.size.x*.5-o.hx)<1)
            assert(math.abs(mark.pos.y+mark.size.y*.5-o.hy)<1)
        else
            assert(not visible(cursor))
        end
        point(p,o,range-.05)
        step(p,1)
        assert(o.locked and o.inRange)
        point(p,o,range+.05)
        step(p,1)
        draw(p)
        assert(not o.locked and not visible(locked) and #s.salvo==0 and not o.inRange,code)
    end
end
print("PASS 8 air and ground captures, 2 HUD sizes, 5 cm inside/outside checks, GPB art and TGT")

screenW,screenH=1920,1080
D.resize()
-- Filled icons turn into empty outlines on the trigger frame. Inspect the
-- actual HUD digits, not just the simulation's physical rounds on the wings.
local function currentSP(p)
    local sprite=D.sprite
    local ammo,count=0,0
    D.sprite=function(id,x,y,w,h,...)
        if id>=220 and id<=229 and h==30 and y==1080-255+126-15 then
            local col=math.floor((x-1330-383+10)/20+.5)
            assert(col>=0 and col<4)
            count=count+1
            ammo=ammo+(id-220)*10^(3-col)
        end
        return sprite(id,x,y,w,h,...)
    end
    draw(p)
    D.sprite=sprite
    assert(count==4,"SP digits "..count)
    return ammo
end
local stores={
    -- Plane, selection, code, cycles ready at once, reload (s), rockets per press.
    {1,1,"MSSL",2,4},{2,1,"MSSL",2,4},{3,1,"MSSL",2,4},
    {1,1,"XMA4",4,8},{1,2,"UGB",4,4},{1,3,"RCL",1,4,12},
    {2,1,"LASM",2,8},{2,2,"XMA4",4,8},{2,3,"GPB",2,6},{2,4,"SFFS",2,12},
    {3,1,"RCL",1,4,24},{3,2,"FAEB",2,12},{3,3,"XAGM",4,8}
}
for _,v in ipairs(stores) do
    local plane,slot,code,count,seconds,rockets=unpack(v)
    local p,s,r=selectStore(plane,slot,code)
    local ammo=r.ammo
    assert(#r==count and r.delay==seconds*120)
    step(p,48)
    for j=1,count do
        fire(p)
        assert(r.ammo==ammo-j and #s.replay.shots==j and r[j]==seconds*120,code)
    end
    if rockets then
        step(p,(rockets-1)*24-1)
        assert(s.burst and #s.replay.shots==rockets-1 and r[1]==seconds*120)
        step(p,1)
        assert(not s.burst and #s.replay.shots==rockets and r[1]==seconds*120)
        for i,a in ipairs(s.shots) do assert(a.born==s.tick-24*(rockets-i)) end
        assert(currentSP(p)==ammo-1)
    end
    fire(p)
    assert(r.ammo==ammo-count and r[1]==seconds*120-count,code)
    step(p,r[1]-1)
    assert(r[1]==1 and r.ammo==ammo-count)
    fire(p)
    assert(r.ammo==ammo-count-1 and r[1]==seconds*120,code)
    if count>=2 then assert(r[2]==1) end
end
print("PASS all 13 loadouts, single untracked shots, empty rails, 12/24 rockets and first reuse tick")

-- Both aircraft have triple launchers, but only the A-10 empties a
-- triple before moving to the next pylon. The orbit mesh must coincide
-- with each actual release even when the other weapon is selected.
for _,plane in ipairs({1,3}) do
    local p,s,r=spawn(plane,plane==1 and 3 or 1)
    local banks=AC6Airframes[plane].rocketStores
    local order=plane==1 and {5,6} or {4,3,6,5}
    local rounds=plane==1 and 12 or 24
    assert(#banks==2+3*#order)
    fire(p)
    W.press(p,{},"1")
    for i=0,rounds-1 do
        if i>0 then step(p,24) end
        local a=s.shots[i+1]
        local slot=plane==1 and order[i%2+1] or order[math.floor(i/3)%4+1]
        local tube=plane==1 and math.floor(i/2)%3+1 or i%3+1
        local offset=AC6Flight.rocketTubes[tube]
        local origin=AC6Flight.mount(p,slot)
        near(a.x,p.x+origin.x+offset[1])
        near(a.y,p.y+origin.y+offset[2])
        near(a.z,p.z+origin.z)
        local mesh=banks[2+(slot-(plane==1 and 5 or 3))*3+tube]
        assert(mesh.mount==slot)
        near(mesh[1].x,a.x-p.x)
        near(mesh[1].y,a.y-p.y)
        assert(mesh[1].z<a.z-p.z and mesh[2].z>a.z-p.z)
    end
    assert(not s.burst and r.ammo==r.capacity-1)
end
print("PASS F-16 and A-10, all 36 rocket origins match the live orbit models")

for _,v in ipairs({{1,1,"XMA4","air"},{2,2,"XMA4","air"},{3,3,"XAGM","ground"}}) do
    local plane,slot,code,kind=unpack(v)
    local p,s,r=selectStore(plane,slot,code)
    for i=1,4 do
        local o=contact(s,(i-2.5)*490,kind=="air" and 700 or 3,3400,kind)
        o.required=true
    end
    local incompatible=contact(s,0,300,2700,kind=="air" and "ground" or "air")
    incompatible.required=true
    step(p,3)
    draw(p)
    assert(tally("seeker_cross")==4 and tally("tgt")==5)
    assert(tally("blocked")==1 and not incompatible.since and s.nextId~=incompatible.id)
    assert(tally("next")==1 and not s.targets[s.nextId].seen)
    local wanted=s.nextId
    W.press(p,{},"x")
    step(p,1)
    assert(s.selected.id==wanted and s.nextId~=wanted)
    step(p,40)
    draw(p)
    assert(#s.salvo==4 and not visible("seeker_cross"))
    if code=="XAGM" then
        assert(tally("ground_sp")==4 and not visible("special"))
    else assert(tally("special")==1 and tally("secondary")==3) end
    local reserve=r.ammo-4
    fire(p)
    local launch=s.tick
    assert(currentSP(p)==reserve and #s.queue==3 and #s.shots==1)
    near(s.shots[1].x,p.x+AC6Flight.mount(p,4).x)
    assert(tally(code=="XAGM" and "xagm_dry" or "empty")==4)
    for j=1,3 do
        step(p,19)
        assert(currentSP(p)==reserve and #s.queue==4-j and #s.shots==j)
        step(p,1)
        near(s.shots[j+1].x,p.x+AC6Flight.mount(p,({3,6,5})[j]).x)
        assert(s.shots[j+1].born==launch+j*20 and #s.shots==j+1 and currentSP(p)==reserve)
    end
    assert(#s.queue==0 and r.ammo==reserve)
    for i,slot in ipairs({4,3,6,5}) do
        local m=AC6Flight.mount(p,slot)
        assert(W.station(r,i)==slot and m.x*(i%2==1 and 1 or -1)>0)
    end
    step(p,900)
    for j=1,4 do assert(r[j]==(j-1)*20) end
end
-- A parachuting IFV is no longer a valid XMA4 target after touchdown.
-- The reserved rail and its round must become available without firing.
do
    local p,s,r=spawn(1,1)
    contact(s,0,p.y,2800,"air")
    local ifv=contact(s,500,p.y,2850,"air")
    step(p,45)
    fire(p)
    assert(currentSP(p)==38 and #s.queue==1 and s.queue[1].target==ifv)
    ifv.kind="ground"
    step(p,20)
    assert(currentSP(p)==39 and #s.queue==0 and #s.shots==1 and r[2]==0)
    assert(tally("ready")==3 and tally("blocked")==1)
end
print("PASS simultaneous XMA4 / XAGM crosshairs, NEXT, immediate HUD reservation, independent releases and cancelled shot")
for _,spec in ipairs({{1,2},{1,3},{2,4},{3,1},{3,2}}) do
    local p,s,r=spawn(spec[1],spec[2])
    local o=contact(s,40,3,1820,"ground")
    step(p,50)
    draw(p)
    assert(o.visible and not o.locked and #s.salvo==0 and not visible("seeker_cross"))
    assert(visible("ccip") and not visible("gpb_lock"),r.code)
end
print("PASS UGB, SFFS, FAEB and both RCL variants retain the unguided centre dot")
""")
