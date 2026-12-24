"""Bake the dawn gradients and the north-up chart from the flight terrain."""
from pathlib import Path
from PIL import Image, ImageDraw
from lupa.lua51 import LuaRuntime
import numpy as np
from sea import sky

root=Path(__file__).resolve().parents[1]
dest=root.parent/'AC6_map/media/bay/sipli'
dest.mkdir(exist_ok=True)
sky(dest,[(49,53,75),(58,63,87),(83,77,101),(136,112,124),
          (178,149,142),(144,123,126),(101,93,109),(81,76,100),
          (139,128,148),(127,121,141),(114,115,134),(107,111,130)])
y,x=np.mgrid[-1:1:512j,-1:1:512j]
r=np.hypot(x,y)
glow=np.clip(1-r,0,1)**3
alpha=np.maximum(119*glow+110*np.exp(-r*13),255*np.clip((.030-r)*256,0,1))
sun=Image.new('RGBA',(512,512),(255,252,234))
sun.putalpha(Image.fromarray(alpha.astype('uint8')))
sun.save(dest/'sun.png')

lua=LuaRuntime(unpack_returned_tuples=True)
lua.execute('AC6Draw={texture=function() return 1 end} function Colour(...) return {...} end')
lua.execute((root/'scripts/sipli.lua').read_text(encoding='utf8'))
scene=lua.globals().AC6Sipli
scale=1032/scene.overview.span
chart=Image.new('RGBA',(1032,1032))
draw=ImageDraw.Draw(chart)
colors={'land':(4,57,21,249),'water':(1,12,12,247),'hill':(8,73,34,244),
        'road':(16,90,43,228),'bridge':(52,157,84,235),'apron':(33,110,63,236)}
def add(kind,vertices):
    points=[(round(516+vertices[i]*scale),round(516-vertices[i+1]*scale))
            for i in range(1,len(vertices)+1,2)]
    draw.polygon(points,fill=colors[kind])
scene.chart(add)
# Bake the relief once from the same heights that the aircraft collides with.
altitude=lua.eval("function(x,z) return AC6Sipli.height(x,z) end")
z,x=np.mgrid[0:516,0:516]
h=np.array([altitude((j-257.5)*2/scale,(257.5-i)*2/scale)
            for i,j in zip(z.flat,x.flat)]).reshape(x.shape)
relief=np.clip(np.gradient(h,axis=1)*.44+h*.007,-9,13)
pixels=np.array(chart)
detail=np.repeat(np.repeat(relief,2,axis=1),2,axis=0)
detail+=np.random.default_rng(2711).normal(0,2.9,detail.shape)
pixels[:,:,1]=np.clip(pixels[:,:,1]+detail,0,255)
Image.fromarray(pixels).save(dest/'overview.png')
