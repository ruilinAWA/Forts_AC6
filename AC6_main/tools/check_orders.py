"""Flight D-pad and formation orders through the actual Lua callbacks."""
from pathlib import Path
import sys
import os

base = Path("tools/check.py").read_text().split("tex={}")[0]
if "--release" in sys.argv:
    os.chdir("../.build/AC6_main")
exec(base)
lua.execute("""
local w,b,d=AC6Weapons,AC6Bay,AC6Draw
local step=w.step
function w.step(p,k,...) actor=p step(p,k,...) end
local function key(name,down)
    assert(OnKey(name,down))
end
local function tap(name)
    key(name,true) key(name,false) run(2)
end
run(5)
local p=actor
local s=p.weapons
local wing=s.friends[s.wingman]
local heading=p.heading
local original=s.selected
assert(s.operation==0 and s.wing=="cover" and active("hud_r_mission"))
key("Left Arrow",true)
key("Left Arrow",true)
run(6)
assert(s.operation==4 and active("hud_r_op4"))
key("Left Arrow",false)
for op=0,4 do
    tap("Right Arrow")
    assert(s.operation==op)
end
tap("arrowright") tap("D-pad Right")
assert(s.operation==1 and active("hud_r_op1") and s.selected==original)
assert(p.roll==0 and math.abs(p.heading-heading)<.001)
tap("Up Arrow")
assert(s.wing=="attack" and active("hud_r_attack") and wing.tactic=="attack")
local t=s.targets[wing.focus]
assert(AC6Orders.matches(t,1) and not t.unmarked)
local before=(wing.x-t.x)^2+(wing.z-t.z)^2
run(210)
assert((wing.x-t.x)^2+(wing.z-t.z)^2<before)
tap("Down Arrow")
assert(s.wing=="cover" and wing.tactic=="formation" and active("hud_r_cover"))
assert(p.command==0 and p.throttle==0)
key("UP",true) run(40) key("UP",false) run(2)
assert(not s.support and s.charge==0 and s.wing=="cover" and active("hud_r_no_support"))
s.charge=3
key("up",true) run(6)
tap("enter") assert(AC6Menu.paused)
key("up",false)
tap("enter") run(40)
assert(not s.support and s.charge==3 and s.wing=="cover")
key("Up",true) run(33)
assert(not s.support and s.charge==3 and p.command==0)
key("Up",true) run(7)
assert(s.support and s.charge==2 and active("hud_r_all_attack"))
for _,o in ipairs(s.friends) do
    if o.kind=="air" and o.health>0 then
        assert(o.tactic=="attack" and AC6Orders.matches(s.targets[o.focus],1))
    end
end
run(45)
key("Up",false) run(2)
assert(s.charge==2 and s.wing=="cover" and s.support.mode=="attack")
tap("down")
assert(wing.tactic=="formation" and s.support.mode=="attack" and active("hud_r_cover"))
key("down",true) run(42) key("down",false)
assert(s.charge==1 and s.support.mode=="cover" and active("hud_r_all_cover"))
assert(p.command==0 and p.roll==0)
for _,o in ipairs(s.friends) do
    if o.role=="guard" and o.health>0 then assert(o.tactic=="cover") end
end
local untilTick=s.support.expires
while s.tick<untilTick do
    assert(not b.step(p,{},1/120))
    step(p,{},b)
end
assert(not s.support and s.wing=="cover" and wing.tactic=="formation")
local back=(p.x-wing.x)*p.fx+(p.z-wing.z)*p.fz
local side=(wing.x-p.x)*p.rx+(wing.z-p.z)*p.rz
assert(math.abs(back-210)<4 and math.abs(side-145)<4)
print("Operation cycle, selected-sector attack, short cover, interrupted hold and regroup passed")
-- Exactly one activation at the threshold, including a press across 120 Hz ticks.
local q={score=0}
b.reset(q) w.reset(q)
q.weapons.charge=1
local k={}
AC6Orders.input(q,k,"up",true)
for i=1,AC6Orders.hold-1 do step(q,k,b) end
assert(not q.weapons.support and q.weapons.charge==1)
step(q,k,b)
assert(q.weapons.support and q.weapons.charge==0)
AC6Orders.input(q,k,"up",false)
assert(q.weapons.wing=="cover" and q.weapons.support.mode=="attack")
local alpha=AC6Camera.external
local count=0
local tri=d.tri
d.tri=function(...) count=count+1 return tri(...) end
local function render(external)
    count=0
    AC6Camera.external=external
    d.begin() w.hud(q,AC6Camera.view(q,1)) d.finish()
    return count
end
local countWith=render(false)
local countWithout=render(true)
assert(countWith>=countWithout+5)
d.tri=tri
AC6Camera.external=alpha
OnExit()
print("72-tick threshold, shared charge rules, arrow-only flight input and wing bearing passed")
""")
