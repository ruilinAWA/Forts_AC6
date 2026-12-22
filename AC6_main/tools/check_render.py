"""Check native flight states against the direct PNG path, frame by frame."""
from pathlib import Path
import os
import sys

dev = Path.cwd()
fixture = (dev / 'tools/check.py').read_text(encoding='utf8').split('tex={}')[0]
training = (dev / 'tools/training.lua').read_text(encoding='utf8')
if '--release' in sys.argv:
    os.chdir(dev.parent / '.build/AC6_main')

# Forts provides control functions after module initialization.
native = """
Sprites={}
dofile('db/sprites.lua')
local database={}
for _,sp in ipairs(Sprites) do database[sp.Name]=sp.States end
local add,swap=AddSpriteControl,SetControlSpriteByParent
function AddSpriteControl(parent,id,file,...)
    local t=database[file]
    add(parent,id,t and t.Normal.Frames[1].texture or file,...)
    controls[id].db=t
end
function SetControlSpriteByParent(parent,id,file)
    local t=database[file]
    swaps=swaps+1
    swap(parent,id,t and t.Normal.Frames[1].texture or file)
    controls[id].db=t
end
function SetSpriteState(root,id,key)
    local o=controls[id]
    assert(o.parent==root and o.db and o.db[key],key)
    -- Emulate a frame change that resets tint. Normal belongs to the UI.
    assert(key~="Normal")
    o.color=nil
    o.file=o.db[key].Frames[1].texture
    changes=changes+1
end
"""
scene = """
local B,C,D,F,M,W=AC6Bay,AC6Camera,AC6Draw,AC6Flight,AC6Missile,AC6Weapons
local p={score=0}
local scene={shot=function() return 1 end}
local rays={}
for i=0,23 do rays[i]=D.texture('hud_w_ray'..i) end
local spark=D.texture('hud_w_spark')
local frames={}
local function save()
    D.finish()
    local words={}
    for i=1,D.count() do
        local c=controls['ac6_slot_'..i]
        if c.show then
            words[#words+1]=table.concat({i,c.file,c.pos.x,c.pos.y,c.size.x,c.size.y,
                                         unpack(c.color)},',')
        end
    end
    frames[#frames+1]=table.concat(words,'|')
end
for _,route in ipairs({'cloud','city'}) do
    B.reset(p)
    if route=='cloud' then F.reset(p) p.z=1200 else
        p.x,p.y,p.z=-720,396,50
        p.fx,p.fz,p.rx,p.rz=-1,0,0,1
    end
    for j=1,165 do
        for i=1,2 do F.step(p,{d=true},1/120) end
        local c=C.view(p,1)
        D.begin() B.draw(c,false) D.jet(p,c) save()
    end
end
for _,keys in ipairs({{}, {w=true}, {d=true,s=true}}) do
    F.reset(p) W.reset(p)
    local s=p.weapons
    s.mode=2
    for i=1,50 do W.step(p,{},scene) end
    local alive,peak=0,0
    for j=1,60 do
        for i=1,2 do
            F.step(p,keys,1/120)
            W.step(p,j==1 and i==1 and {launch=2} or {},scene)
        end
        local c=C.view(p,1)
        D.begin()
        M.draw(p,c,s.shots,rays,spark)
        peak=math.max(peak,D.count())
        alive=math.max(alive,#s.shots)
        D.jet(p,c) save()
    end
    assert(alive==4 and peak>0 and peak<=110,peak)
end
-- Full low-altitude HUD pass. Vary aircraft brackets before the radar
-- and contacts after its frame while keeping the support command active.
B.reset(p)
p.x,p.y,p.z=-720,110,50
p.fx,p.fz,p.rx,p.rz=-1,0,0,1
W.reset(p)
local s=p.weapons
s.radar,s.mode,s.charge=3,2,3
s.support={mode="attack",expires=AC6Orders.duration,started=0,operation=0}
local first,previous
for j=1,180 do
    for i=1,2 do F.step(p,{d=true},1/120) W.step(p,{},scene) end
    p.remainingTicks=216000-s.tick
    local c=C.view(p,1)
    D.begin() B.draw(c,false) W.world(p,c) D.jet(p,c)
    C.hud(p,c,1) W.hud(p,c)
    AC6Radar.hud(p,c.alert,c.scopeLevel,1/60)
    save()
    local edges,bars,timer=0,0,0
    local charge=active("hud_r_charge")
    local map=active("hud_r_overview")
    assert(charge and map)
    for i=1,D.count() do
        local o=controls["ac6_slot_"..i]
        if o.show and o.file=="./media/solid.png" then
            local col=o.color
            if col[1]==63 and col[2]==237 and col[3]==100 and col[4]==162 then
                edges=edges+1
            elseif col[1]==25 and col[2]==229 and col[3]==255 and col[4]==142 then
                if o.pos.y>charge.pos.y and o.pos.y<charge.pos.y+charge.size.y then bars=bars+1 end
            elseif col[1]==106 and col[2]==255 and col[3]==159 and col[4]==255 then
                if o.size.x>100 and o.size.y==1 and o.pos.x>map.pos.x+map.size.x then timer=timer+1 end
            end
        end
    end
    assert(edges==4 and bars==3 and timer==1,table.concat({j,edges,bars,timer},","))
    if j==30 then first=swaps end
    if j>30 then
        if previous then assert(charge.serial==previous,"support moved during roll") end
        previous=charge.serial
    end
end
assert(swaps==first,"low roll rebound "..(swaps-first).." textures")
return frames
"""

def run(hooks):
    env = {}
    exec(fixture.replace('Load(true)', 'swaps=0 changes=0\n'+hooks+'\nLoad(true)'), env)
    lua = env['lua']
    lua.execute(training)
    result = lua.execute(scene)
    return result, lua.globals()

direct, _ = run('')
fast, runtime = run(native)
assert len(direct)==len(fast)==690
for index in range(1,len(fast)+1):
    assert direct[index]==fast[index],index
assert runtime.changes>30000 and runtime.swaps<1000,(runtime.changes,runtime.swaps)
for sprite in runtime.Sprites.values():
    for state in sprite.States.values():
        assert Path(state.Frames[1].texture).is_file(),state.Frames[1].texture
print(len(fast),'matching frames,',runtime.changes,'state changes,',runtime.swaps,'rebinds')
