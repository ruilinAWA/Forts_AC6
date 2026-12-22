"""Verify both Forts sprite routes, receiver ownership and the two live maps."""
from pathlib import Path
import os
import sys
from PIL import Image

fixture = Path('tools/check.py').read_text().split('tex={}')[0]
native = Path('tools/check_render.py').read_text().split('native = """')[1].split('"""')[0]
if '--release' in sys.argv:
    os.chdir('../.build/AC6_main')
with Image.open('media/cockpit.png') as image:
    assert image.size == (1536, 1024)
    assert image.getchannel('A').crop((560, 60, 960, 414)).getextrema() == (0, 0)

test = """
local B,D,C,F,W,R=AC6Bay,AC6Draw,AC6Camera,AC6Flight,AC6Weapons,AC6Radar
assert(AC6Settings.instruments==1)
local results={}
local function paint(p,mode)
    D.begin()
    local c=C.view(p,mode)
    B.draw(c,false)
    W.world(p,c)
    if mode==1 then D.jet(p,c) else D.airspace() end
    C.hud(p,c,mode,mode==2 and D.cockpit)
    W.hud(p,c)
    R.hud(p,c.alert,c.scopeLevel,1/60)
    D.finish()
    if mode==2 then
        local frame=assert(active("cockpit"))
        if AC6Settings.instruments==1 then
            assert(active("f16/pit_static") and active("hud_r_sheet9"))
            assert(not active("f16/pit_index") and not active("f16/pit_search"))
        else
            assert(active("f16/pit_panel") and active("f16/pit_index") and not active("f16/pit_static"))
        end
        local chart
        for _,o in pairs(controls) do
            if o.show and o.file=="./media/hud_r_overview.png" and o.pos.x>D.cx then chart=o end
        end
        assert(chart and math.abs(D.h-chart.pos.y-chart.size.y*82/140)<1)
        assert(chart.pos.x>D.cx and chart.pos.y>D.h*.91)
        assert(chart.pos.y+chart.size.y/2+3<D.h)
        local scale=frame.size.y/1024
        assert(math.abs((D.h-frame.pos.y)/scale-778)<2)
        assert(not D.behindPanel(c,D.cx,D.h*.68))
        assert(D.behindPanel(c,D.cx,D.h*.73))
        if D.w/D.h>=1.5 then
            assert(math.abs(frame.pos.y/D.h-.36)<.003)
            assert(math.abs((frame.pos.y+417*scale)/D.h-.703)<.003)
        end
        if AC6Settings.instruments==2 then
            local index=active("f16/pit_index")
            assert(index.pos.x>D.cx and index.pos.y+index.size.y<D.h)
            local gauges=0
            for _,o in pairs(controls) do
                if o.show and o.file=="./media/f16/pit_index.png" then gauges=gauges+1 end
            end
            assert(gauges==1)
        end
        assert(chart.pos.x+chart.size.x<=frame.pos.x+frame.size.x)
        assert(math.abs(frame.pos.x+frame.size.x/2-D.cx)<=1 and frame.pos.y+frame.size.y>D.h)
    else assert(not active("cockpit") and not active("f16/pit_panel")) end
    local row={}
    for i=1,D.count() do
        local o=controls["ac6_slot_"..i]
        if o.show then
            assert(o.color and o.size.x>0 and o.size.y>0)
            row[#row+1]=table.concat({o.file,o.pos.x,o.pos.y,o.size.x,o.size.y,unpack(o.color)},',')
        end
    end
    results[#results+1]=table.concat(row,'|')
    return c
end
local p={score=0,client=2,sortie=5}
B.reset(p) W.reset(p)
local s=p.weapons
local contact={x=p.x+1000,y=p.y,z=p.z,kind="air",health=1,vx=1,vz=0,visible=false}
s.targets={contact}
s.selected=nil
s.tick=1200
p.fx,p.fz,p.rx,p.rz=0,1,1,0
for _,size in ipairs({{2560,1440},{1920,1080},{1280,720},{1024,768},{2560,1080}}) do
    screenW,screenH=size[1],size[2]
    D.resize()
    -- The cockpit must not move the HUD, weapon panel or support controls.
    local function layout()
        local r={}
        for _,name in ipairs({"hud_full","hud_w_mssl","hud_r_charge","hud_r_destroyed","hud_r_mission"}) do
            local o=assert(active(name),name)
            r[#r+1]=table.concat({o.pos.x,o.pos.y,o.size.x,o.size.y},",")
        end
        return table.concat(r,"|")
    end
    paint(p,3)
    local clean=layout()
    AC6Settings.instruments=1
    paint(p,2)
    assert(layout()==clean)
    AC6Settings.instruments=2
    paint(p,2)
    assert(layout()==clean)
    assert(active("f16/pit_search"))
    paint(p,2)
    assert(results[#results]==results[#results-1],"stationary display changed")
    for j=1,40 do
        local a=j*math.pi/20
        p.ry,p.uy,p.rx,p.ux=math.sin(a),math.cos(a),math.cos(a),-math.sin(a)
        p.x=p.x+3
        p.throttle=math.sin(a)
        p.speed=450+300*math.sin(a)
        p.trackY=.5*math.sin(a)
        p.y=1500+600*math.cos(a)
        s.radar=1+math.floor(j/14)
        paint(p,2)
    end
    paint(p,3)
    paint(p,1)
    s.radar=1
end
contact.unmarked=true
paint(p,2)
assert(not active("f16/pit_search"))
contact.unmarked,contact.stealthBit=false,1
paint(p,2)
assert(not active("f16/pit_search"))
contact.lastSeen,contact.clientId,contact.tracked=s.tick,1,s.tick
paint(p,2)
assert(not active("f16/pit_track") and active("f16/pit_search"))
contact.clientId=2
paint(p,2)
local mark=assert(active("f16/pit_track"))
local right,ahead=mark.pos.x,mark.pos.y+mark.size.y/2
p.fx,p.fz=1,0
paint(p,2)
assert(active("f16/pit_track").pos.x<right)
local m={x=p.x-500,z=p.z,y=p.y,dx=1,dz=0,player=true,sortie=5,target=1}
s.airMissiles={m}
paint(p,2)
assert(not active("f16/pit_missile"))
m.target=2
m.sortie=4
paint(p,2)
assert(not active("f16/pit_missile"))
m.sortie=5
local c=paint(p,2)
assert(c.missileAlert and active("f16/pit_missile") and active("hud_alert_full"))
local behind=active("f16/pit_missile")
assert(behind.pos.y+behind.size.y/2>ahead)
s.airMissiles={}
s.tick=s.tick+10
paint(p,2)
assert(not active("f16/pit_missile") and not active("f16/pit_track"))
-- Project both sides of a contact pair through glass and over the dashboard.
p.fx,p.fy,p.fz=0,0,1
p.rx,p.ry,p.rz=1,0,0
p.ux,p.uy,p.uz=0,1,0
s.wingman,s.selected=nil,nil
local function markers(mode,down,alpha,red)
    D.begin()
    local c=C.view(p,mode)
    C.hud(p,c,mode,mode==2 and D.cockpit)
    local function plane(dx)
        return {x=c.x+dx,y=c.y-down*1000/D.focal,z=c.z+1000,
            kind="air",model="f16",vx=0,vz=1,health=1,maxHealth=1,visible=true,required=true}
    end
    s.targets,s.friends={plane(-30)},{plane(30)}
    W.hud(p,c)
    D.finish()
    local edges=0
    for _,o in pairs(controls) do
        if o.show and o.file=="./media/solid.png" and o.color[1]==0 and o.color[2]==255 and o.color[3]==0 then
            edges=edges+1
            assert(o.color[4]==alpha)
        end
    end
    assert(edges==4)
    assert(active("hud_w_friendly_air").color[4]==alpha)
    assert(active("hud_w_tgt").color[4]==red)
end
for j=1,2 do
    AC6Settings.instruments=j
    markers(2,0,255,250)
    markers(2,D.h*.3,128,125)
    markers(3,D.h*.3,255,250)
end
-- Move one contact by fractions of a pixel. All four edges must meet,
-- with no overlap at corners and a monotonic range fade in every view size.
local cam={x=p.x,y=p.y,z=p.z,fx=0,fy=0,fz=1,rx=1,ry=0,rz=0,ux=0,uy=1,uz=0}
s.friends,s.salvo={},{}
local o={kind="air",model="f16",visible=true,health=3}
s.targets={o}
for _,size in ipairs({{1280,720},{1024,768},{1920,1080},{2560,1440},{3840,2160}}) do
    screenW,screenH=size[1],size[2]
    D.resize()
    for mode=1,3 do
        o.required,o.secondary=mode==2,mode==3
        local last=256
        for _,distance in ipairs({1000,2500,5000,10000,20000,32000}) do
            local alpha
            for j=0,8 do
                o.x,o.y,o.z=p.x+j*.23*distance/D.focal,p.y+j*.14*distance/D.focal,p.z+distance
                D.begin() W.hud(p,cam) D.finish()
                local edges={}
                for i=1,D.count() do
                    local e=controls["ac6_slot_"..i]
                    if e.show and e.file=="./media/solid.png" and
                        ((e.color[1]==0 and e.color[2]==255 and e.color[3]==0)
                         or (e.color[1]==255 and e.color[2]==121 and e.color[3]==113)) then
                        edges[#edges+1]=e
                        assert(e.pos.x%1==0 and e.pos.y%1==0 and e.size.x>=1 and e.size.y>=1)
                        alpha=alpha or e.color[4]
                        assert(e.color[4]==alpha)
                    end
                end
                assert(#edges==4)
                local t,b,l,r=unpack(edges)
                assert(t.pos.x==b.pos.x and l.pos.x==t.pos.x and t.size.x==b.size.x)
                assert(r.pos.x+r.size.x==t.pos.x+t.size.x)
                assert(l.pos.y==t.pos.y+t.size.y and r.pos.y==l.pos.y)
                assert(l.size.y==r.size.y and l.pos.y+l.size.y==b.pos.y)
            end
            assert(alpha>0 and alpha<last)
            last=alpha
        end
    end
end
return results
"""

def run(hooks):
    env = {}
    exec(fixture.replace('Load(true)', 'swaps=0 changes=0\n' + hooks + '\nLoad(true)'), env)
    return env['lua'].execute(test)

plain, registered = run(''), run(native)
assert len(plain) == len(registered)
for i in range(1, len(plain)+1):
    assert plain[i] == registered[i], i
print(len(plain), 'matching cockpit frames, 5 resolutions, RWR, warning and view checks passed')
