"""Compare cold and staged return-line frames with the Forts sprite mock.
Count native calls instead of inferring the game's FPS from Python timings.
"""
from pathlib import Path

exec(Path("tools/check_render.py").read_text(encoding="utf8").split('scene = """')[0])
program = fixture.replace("Load(true)", "swaps,changes=0,0\n" + native + "\nLoad(true)")
scenario = """
local D,B,W,M=AC6Draw,AC6Resupply,AC6Weapons,AC6Menu
local P=mission==4 and AC6Bartolomeo or AC6Sipli
local p
local step=W.step
function W.step(pilot,...)
    p=pilot
    return step(pilot,...)
end
screenW,screenH=width,height
-- A fresh Forts game clears the previous campaign before the first paint.
OnRestart()
M.mission,M.view,M.level=mission,view,2
AC6Sortie.start()
run(3)
local s=p.weapons
W.equip(s,slot)
for i=1,240 do D.prepareVitoze(true,mission==4) end
local function south(d)
    p.x,p.y,p.z=mission==4 and -21000 or 415,mission==4 and 5400 or 1930,P.returnZ+d
    p.rx,p.ry,p.rz=-1,0,0
    p.ux,p.uy,p.uz=0,1,0
    p.fx,p.fy,p.fz=0,0,-1
    p.trackX,p.trackY,p.trackZ=nil,nil,nil
    p.speed=950
end
local function frame()
    local rows={}
    for i=1,D.capacity() do
        local o=controls[(mission==4 and "ac6_range_" or "ac6_slot_")..i]
        if o.show then
            assert(o.file and o.color)
            rows[#rows+1]=table.concat({o.file,o.pos.x,o.pos.y,o.size.x,o.size.y,unpack(o.color)},",")
        end
    end
    return table.concat(rows,"|")
end

if not warm then B.prepare=function() end end
south(8400) run(2)
local cap=D.capacity()
for i=1,4 do B.prepare(p) end
assert(D.capacity()==cap and not p.returnAt and not p.service)
south(7350) run(2)
local visible,tick=frame(),s.tick
local old=D.capacity()
for i=1,12 do
    B.prepare(p)
    assert(D.capacity()-old<=12)
    old=D.capacity()
end
assert(frame()==visible and tick==s.tick and not p.returnAt and not p.service)
-- Finish in actual update callbacks. At full speed these frames use
-- less than one fifth of the distance available for staging.
for i=1,130 do
    run(1)
    assert(D.capacity()-old<=12)
    old=D.capacity()
end
assert(not p.returnAt and not p.service and p.z>P.returnZ+5000)
if warm then
    assert(mission==4 and D.capacity()>=cap or D.capacity()>cap)
    local runway={}
    for _,o in pairs(controls) do
        if o.file and not o.show then runway[o.file]=true end
    end
    for _,name in ipairs({"bay/vitoze/b7_0","bay/vitoze/b14_0","menu/resupply/skip","menu/resupply/request"}) do
        assert(runway[AC6Media(name)..".png"],name)
    end
end

-- Current ammo, damage and score must be observed at crossing time.
south(125) run(3)
p.damage,p.score,s.gunAmmo=23,8670,101
south(.1)
local before=D.capacity()
swaps,calls=0,0
run(2)
local b=p.service
assert(b and b.phase=="request" and b.pilot.score==p.score and b.pilot.damage==p.damage)
assert(b.pilot.weapons.gunAmmo==s.gunAmmo and b.pilot.weapons.slot==slot)
if warm then assert(b.shotStart) end
local n,binds,work=D.capacity()-before,swaps,calls
local frames={visible,frame()}
local function paint()
    B.render(p,b,.01,{},false)
    frames[#frames+1]=frame()
end
b.hold=0
for i=1,480 do
    B.step(b,{})
    if i==14 or i==160 or i==299 or i==425 or i==480 then paint() end
end
assert(b.phase=="approach")
B.key(p,"space") paint()
B.key(p,"down") B.key(p,"enter") paint()
B.key(p,"mouseright") B.key(p,"up") B.key(p,"enter") paint()
B.key(p,"space") run(4)
assert(not p.service)
frames[#frames+1]=frame()
return frames,n,binds,work
"""


def simulate(case, warm):
    env = {}
    exec(program, env)
    vm = env["lua"]
    env["g"].mission, env["g"].width, env["g"].height, env["g"].view, env["g"].slot = case
    env["g"].warm = warm
    frames, *counts = vm.execute(scenario)
    return list(frames.values()), counts


sizes = [(1067,600,2,1), (1280,720,1,1), (1024,768,3,2), (1920,1080,2,3), (3440,1440,1,2)]
for case in [(mission,*size) for mission in (3,4) for size in sizes]:
    cold, previous = simulate(case, False)
    staged, current = simulate(case, True)
    assert len(cold) == len(staged) == 11
    for i, (x, y) in enumerate(zip(cold, staged)):
        assert x == y, (case, i, len(x), len(y))
    assert current[0] == 0 and current[1] < previous[1] / 2
    if case[0] == 3: assert previous[0] > 0
    assert current[2] < previous[2]
    print(case, "identical frames, first draw (new controls, swaps, setters)", previous, "->", current)
