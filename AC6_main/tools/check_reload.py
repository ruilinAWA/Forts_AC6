"""Check reload clipping against the actual weapon art at five HUD scales."""
from pathlib import Path
from PIL import Image

exec(Path('tools/check.py').read_text('utf8').split("snap('launch')")[0])
lua.execute("""
dofile("tools/weapon_fixture.lua")
local D,W,A=AC6Draw,AC6Weapons,AC6Strike
local sprite,indicator=D.sprite,A.indicator
local station,items
local textures
for i=1,16 do
    local key,value=debug.getupvalue(D.texture,i)
    if key=="images" then textures=value break end
end
assert(textures)
-- Collect the instrument's final per-pixel commands, after HUD rounding.
A.indicator=function(r,art,x,y,k,red,mark,queue)
    items={}
    D.sprite=function(id,l,t,w,h,z,color)
        if id==art.ready or id==art.empty or red and (id==red[art.ready] or id==red[art.empty]) then
            station={x=l,y=t,w=w,h=h,ready=id==(red and red[art.ready] or art.ready)}
            items[#items+1]=station
        else
            assert(w>0 and h>0 and (color[1]>color[2])==(not not red))
            assert(l==station.x and t==station.y and w==station.w and h==station.h)
            station[#station+1]=textures[id]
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
        if i~=1 or progress==1 or progress==0 then assert(#station==0) else assert(#station==1) end
    end
    return items[1]
end
""")

from functools import lru_cache
from PIL import ImageChops
@lru_cache(None)
def alpha(name,w,h):
    with Image.open(name) as im:
        return im.getchannel('A').resize((w,h),Image.Resampling.BILINEAR)

sizes=((1280,720),(1024,768),(1920,1080),(2560,1440),(3840,2160))
total=0
checked=set()
for plane,slots in ((1,3),(2,4),(3,3)):
    for slot in range(slots+1):
        code=g.racks(plane,slot or 1,slot==0)
        mask='mssl' if code in ('MSSL','XMA4') else code.lower()
        ready='media/hud_w_'+('' if mask=='mssl' else mask+'_')+'ready.png'
        if mask not in checked:
            checked.add(mask)
            # The last partially filled icon and the full one must join
            # without the outline cutting back into the finished colour.
            for prefix,channel in (('', 'G'),('alert_', 'R')):
                with Image.open(ready.replace('hud_w_', 'hud_w_'+prefix)) as icon:
                    with Image.open(f'media/hud_reload/{mask}47.png') as frame:
                        core=frame.getchannel("A").resize(icon.size,Image.Resampling.NEAREST)
                        inner=core.point(lambda a: 255 if a>242 else 0)
                        assert inner.getbbox()
                        assert ImageChops.lighter(icon.getchannel(channel),ImageChops.invert(inner)).getextrema()[0]>=210, (code,prefix)
        for size in sizes:
            previous=None
            for level in range(49):
                meter=g.sample(*size,level/48,False)
                other=g.sample(*size,level/48,True)
                total+=2
                if level in (0,48): continue
                assert meter[1]==other[1]==f'./media/hud_reload/{mask}{level}.png', (code,meter[1])
                im=alpha(meter[1],meter.w,meter.h)
                if previous is not None:
                    assert not ImageChops.subtract(previous,im).getbbox()
                previous=im
                # The bright area must be continuous, including narrow waists
                # and the join from each fin to the central body. No spill.
                bounds=im.getbbox()
                assert bounds and abs((bounds[3]-bounds[1])/meter.h-level/48)<.065
                if size==(1920,1080) or level==47:
                    body=alpha(ready,*im.size)
                    for y in range(bounds[1],bounds[3]):
                        row=[x for x in range(im.width) if im.getpixel((x,y))>=100]
                        if not row: continue
                        # MSSL / GPB / LASM fins overhang the fuselage.
                        # A cut-out is valid only where the real outline
                        # has one. Never allow an internal horizontal slit.
                        assert im.getpixel((im.width//2,y))>=80, (code,level,y)
                        for x in range(min(row),max(row)+1):
                            if im.getpixel((x,y))<65:
                                assert mask in ('mssl','lasm','gpb') and abs(x-im.width/2)>im.width*.1, (code,level,y,x)
                        assert all(body.getpixel((x,y))>90 for x in row)
print('PASS',total,'normal/alert rack displays: all steps, 13 loadouts, five sizes and contiguous silhouettes')
