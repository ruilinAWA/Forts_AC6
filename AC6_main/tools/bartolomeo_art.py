"""Bake the noon sky and a north-up Marcello relief from the actual triangle mesh."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from lupa.lua51 import LuaRuntime
from sea import sky

root = Path(__file__).resolve().parents[1]
maps = root.parent/'AC6_map/media'
dest = maps/'bay/barto'


def terrain():
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute('AC6Draw={texture=function() return 1 end} function Colour(...) return {...} end')
    lua.execute((root/'scripts/bartolomeo.lua').read_text(encoding='utf8'))
    return lua.globals().AC6Bartolomeo


def relief(scene, side=768, blue=False):
    step = scene.overview.span/side
    height = scene.height
    # Deployment crosses use the planner origin, independent of the radar crop.
    ox, oz = (0, 0) if blue else (scene.overview.x, scene.overview.z)
    coords = (np.arange(side)-(side-1)*.5)*step
    z = np.asarray([[height(x+ox, oz-y) for x in coords] for y in coords])
    rng = np.random.default_rng(12272015)
    grain = np.zeros_like(z)
    for width, strength in [(10, 1.1), (32, 1.3), (90, 2), (196, 1.7), (side, 1.35)]:
        noise = rng.normal(0, strength, (width, width)).astype('float32')
        grain += np.asarray(Image.fromarray(noise).resize((side,side), Image.Resampling.BICUBIC))
    dz, dx = np.gradient(z/step)
    sun = (.62*dx-.63*dz+.28)/np.sqrt(dx**2+dz**2+1)
    v = (z-1150)*.008+sun*22+grain*(1+np.abs(dx)+np.abs(dz))
    v = np.clip(v, -22, 41)
    if blue:
        colors = [45+v*.85, 66+v*.97, 85+v]
        inks = {'road':(26,45,61), 'apron':(18,38,50), 'bridge':(121,155,178)}
    else:
        colors = [8+.13*v, 49+v*.77, 21+.47*v]
        inks = {'road':(13,72,33), 'apron':(21,93,48), 'bridge':(73,162,91)}
    img = Image.fromarray(np.stack(colors, axis=2).astype('uint8'))
    brush = ImageDraw.Draw(img)
    def route(kind, vertices):
        if kind in inks:
            points=[(round(side/2+(vertices[i]-ox)/step), round(side/2-(vertices[i+1]-oz)/step))
                    for i in range(1, len(vertices)+1, 2)]
            brush.polygon(points, fill=inks[kind])
    scene.chart(route)
    return img.quantize(224, dither=Image.Dither.NONE)


def scatter(folder):
    """Small symmetric terrain masks. Six-degree headings keep the same
    native sprite rooted on each slope when the pilot banks."""
    size=192
    rng=np.random.default_rng(58647)
    angles=30
    y,x=np.mgrid[-1:1:size*1j,-1:1:size*1j]
    # Rotate each profile from its slope direction, not the view centre.
    seed=rng.normal(0,1,(141,141)).astype('float32')
    noise=[]
    for s in [7,21,58,119]:
        noise.append(np.asarray(Image.fromarray(seed[:s,:s]).resize((size,size),Image.Resampling.BICUBIC)))
    for i in range(angles):
        a=i*np.pi/angles
        co,si=np.cos(a),np.sin(a)
        u=x*co+y*si
        v=-x*si+y*co
        # A symmetric field stays continuous as heading wraps at 180 deg.
        ix=np.clip(np.round(95.5+95.5*u),0,191).astype('int32')
        iy=np.clip(np.round(95.5+95.5*v),0,191).astype('int32')
        f=sum(k*(n[ix,iy]+n[191-ix,191-iy]) for k,n in zip([.31,.16,.19,.14],noise))
        dist=u*u+((v-.084*np.sin(6*u))*2.08)**2
        a=np.clip((.91-f-dist)*1.24,0,1)*np.clip(1.19-dist,0,1)
        a=np.where(x*x+y*y<.98,a,0)
        q=Image.new('RGBA',(size,size),'white')
        q.putalpha(Image.fromarray(np.round(a*254).astype('uint8')))
        q.save(folder/('scrub%d.png'%i),optimize=True)



def build():
    dest.mkdir(exist_ok=True)
    scatter(dest)
    sky(dest,[(41,68,99),(53,82,116),(92,130,165),(146,166,187),
              (196,202,210),(197,199,210),(159,178,199),(119,143,166),
              (95,121,153),(86,110,136),(85,104,126),(85,104,126)])
    y,x = np.mgrid[-1:1:512j,-1:1:512j]
    r = np.hypot(x,y)
    alpha = np.maximum(103*np.clip(1-r,0,1)**4+114*np.exp(-r*11), 255*np.clip((.034-r)*242,0,1))
    sun = Image.new('RGBA',(512,512),(249,252,255))
    sun.putalpha(Image.fromarray(alpha.astype('uint8')))
    sun.save(dest/'sun.png')
    scene = terrain()
    relief(scene).save(dest/'overview.png')
    relief(scene, 900, True).save(maps/'menu/m04/relief.png')


if __name__ == '__main__':
    build()
