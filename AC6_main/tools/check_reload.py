"""Check reload clipping against the actual weapon art at five HUD scales."""
from pathlib import Path
from PIL import Image

exec(Path('tools/check.py').read_text('utf8').split("snap('launch')")[0])
lua.execute("""
dofile("tools/weapon_fixture.lua")
local D,W,A=AC6Draw,AC6Weapons,AC6Strike
local sprite,indicator=D.sprite,A.indicator
local station,items
-- Collect the instrument's final per-pixel commands, after HUD rounding.
A.indicator=function(r,art,x,y,k,red,mark,queue)
    items={}
    D.sprite=function(id,l,t,w,h,z,color)
        if id~=1 then
            station={x=l,y=t,w=w,h=h,ready=id==(red and red[art.ready] or art.ready)}
            items[#items+1]=station
        else
            assert(w>0 and h>0 and (color[1]>color[2])==(not not red))
            station[#station+1]={l-station.x,t-station.y,w,h}
        end
    end
    indicator(r,art,x,y,k,red,mark,queue)
    D.sprite=sprite
    assert(#items==#r)
end
function racks(plane,slot,standard)
    p,s,r=spawn(plane,slot)
    if standard then W.press(p,{},"1") r=s.racks[1] end
    return r.code
end
function sample(width,height,progress,alert)
    screenW,screenH=width,height
    D.resize()
    local cam=AC6Camera.view(p,3)
    cam.alert=alert
    for i=1,#r do r[i]=(1-progress)*r.delay end
    if #r>=2 then r[2]=0 end
    if #r>=3 then r[3]=-1 end
    if #r==4 then r[4]=0 s.queue={{slot=4}} end
    D.begin() W.hud(p,cam) D.finish()
    for i,station in ipairs(items) do
        assert(station.ready==(i==2 or (i==1 and progress==1)))
        if i~=1 or progress==1 or progress==0 then assert(#station==0) end
    end
    return items[1]
end
""")

def bands(station):
    rows={}
    for i in range(1,len(station)+1):
        rect=station[i]
        x,y,w,h=(rect[j] for j in range(1,5))
        assert 0<=x and x+w<=station.w and 0<=y and y+h<=station.h
        assert x*2+w==station.w
        for row in range(y,y+h):
            assert row not in rows
            rows[row]=(x,x+w)
    return rows

sizes=((1280,720),(1024,768),(1920,1080),(2560,1440),(3840,2160))
total=0
for plane,slots in ((1,3),(2,4),(3,3)):
    for slot in range(slots+1):
        code=g.racks(plane,slot or 1,slot==0)
        prefix='' if code in ('MSSL','XMA4') else code.lower()+'_'
        with Image.open(f'media/hud_w_{prefix}ready.png') as ready:
            for size in sizes:
                previous={}
                for progress in (0,.10,.25,.50,.75,.90,.99,1):
                    meter=g.sample(*size,progress,False)
                    rows=bands(meter)
                    assert rows==bands(g.sample(*size,progress,True))
                    if 0<progress<1:
                        assert previous.items()<=rows.items()
                        assert abs(len(rows)/meter.h-progress)<.10,(code,size,progress,len(rows))
                        assert max(rows)-min(rows)+1==len(rows)
                        previous=rows
                    total+=2
                alpha=ready.getchannel('A').resize((meter.w,meter.h))
                for y,(l,r) in previous.items():
                    for x in range(l,r):
                        assert alpha.getpixel((x,y))>100,(code,size,x,y)
                if code=='FAEB':
                    widths=[r-l for l,r in previous.values()]
                    assert min(widths)<meter.w*.45 and max(widths)>meter.w*.70
                    assert len(set(widths))>=4
print('PASS',total,'normal/alert rack displays across 13 loadouts and five sizes')
