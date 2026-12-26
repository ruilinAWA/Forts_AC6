"""Drive high-frequency Forts callbacks with simulated engine and draw costs."""
from pathlib import Path

# Use the same real M02 menu / sandbox entry as the campaign tests.
exec(Path('tools/check_vitoze.py').read_text(encoding='utf8').split('lua.execute("""')[0])
lua.execute(Path('tools/check_vitoze.py').read_text(encoding='utf8').split('lua.execute("""')[1].split("OnKey('ctrl',true)")[0])

lua.execute("""
local C,D=AC6Camera,AC6Draw
-- Interpolation should preserve the basis, never overwrite the simulation.
C.beforeStep(p)
p.x,p.fx,p.fz,p.rx,p.rz=4,.02,math.sqrt(1-.02^2),math.sqrt(1-.02^2),-.02
local a=C.presentation(p,.25)
assert(a~=p and a.weapons==p.weapons and a.x==1 and p.x==4)
assert(math.abs(a.fx*a.rx+a.fz*a.rz)<1e-9)
assert(math.abs(a.ux^2+a.uy^2+a.uz^2-1)<1e-9 and a.uy>0)
p.x,p.fx,p.fz,p.rx,p.rz=0,0,1,1,0
C.reset()
assert(C.presentation(p,.5)==p)
local finish=D.finish
local speech=AC6Radio.hud
function AC6Radio.hud(owner,cam)
    assert(owner==p,"radio was given an interpolated render pose")
    speech(owner,cam)
end
local count,delay=0,0
function D.finish()
    local n=finish()
    count=count+1
    now=now+delay
    return n
end
local function simulate(render,base,length)
    delay=render
    local start,old=now,p.weapons.tick
    count=0
    while now-start<length do
        now=now+base
        OnUpdate(now-start)
    end
    assert(math.abs(p.weapons.tick-old-120*(now-start))<4)
    return count/(now-start)
end
simulate(.003,.001,1)
local fast=simulate(.003,.001,1)
simulate(.012,.002,1)
local heavy=simulate(.012,.002,1)
simulate(.003,.001,1)
local again=simulate(.003,.001,1)
assert(fast>160 and heavy>55 and heavy<63 and again>160)
assert(not AC6Menu.page and not AC6Crash.active)
print('Mock fast / busy / recovered paints per second',fast,heavy,again)
""")
