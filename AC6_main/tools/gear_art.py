"""Bake the rear projection of the articulated F-16 undercarriage."""
from pathlib import Path
from lupa.lua51 import LuaRuntime
from PIL import Image, ImageDraw, ImageFont

lua=LuaRuntime()
lua.execute("dofile('scripts/gear.lua')")
gear=lua.globals().AC6Gear
out=Path('media/f16')
scale=4
for j in range(33):
    gear.pose(j/32)
    im=Image.new('RGBA',(400*scale,220*scale))
    draw=ImageDraw.Draw(im)
    def project(p):
        k=1440/(17.6+p.z)
        return ((200+1.44*p.x*k)*scale,(-24-(1.44*p.y+.172*p.z)*k)*scale)
    for face in sorted(gear.faces.values(),key=lambda f: -sum(f[i].z for i in (1,2,3))):
        draw.polygon([project(face[i]) for i in (1,2,3)],tuple(gear.paint[face.tone].values()))
    im.resize((400,220),Image.Resampling.LANCZOS).save(out/f'gear{j}.png')
for key,label in [('down','GEAR DOWN'),('up','GEAR UP')]:
    im=Image.new('RGBA',(528,104),(110,255,166,225))
    draw=ImageDraw.Draw(im)
    draw.text((264,50),label,font=ImageFont.truetype('consolab.ttf',91),anchor='mm',fill='#08271f')
    im.resize((264,52),Image.Resampling.LANCZOS).save(out/f'gear_{key}.png')
