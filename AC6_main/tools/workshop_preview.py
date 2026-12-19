"""Render the Workshop cover from the mod's aircraft and bay renderer."""
from pathlib import Path
from PIL import ImageDraw, ImageFont
exec(Path("tools/check.py").read_text().split("snap('launch')")[0]
     .replace("im.thumbnail((960,540))","return im")
     .replace("part=t.resize((w,h))","part=t.resize((w,h),Image.Resampling.BILINEAR)"))
lua.execute("""
local d=AC6Draw
screenW,screenH=2048,1152
d.resize()
local p={}
AC6Bay.reset(p) AC6Weapons.reset(p)
local a=math.rad(86)
p.x,p.y,p.z=640,191,-181
p.rx,p.rz,p.fx,p.fz=math.cos(a),-math.sin(a),math.sin(a),math.cos(a)
p.squad={}
for i=-1,1,2 do
    local m={}
    AC6Bay.reset(m) AC6Weapons.reset(m)
    local forward,side=35,27*i
    m.x,m.y,m.z=p.x+p.fx*forward+p.rx*side,p.y+3,p.z+p.fz*forward+p.rz*side
    m.fx,m.fz,m.rx,m.rz=p.fx,p.fz,p.rx,p.rz
    m.visible,m.vx,m.vz,m.client=true,p.fx,p.fz,i+1
    p.squad[#p.squad+1]=m
end
local c=AC6Camera.view(p,1)
d.begin() AC6Bay.draw(c,false) AC6Weapons.world(p,c) d.jet(p,c) d.finish()
""")
im=snap("Workshop")
d=ImageDraw.Draw(im,"RGBA")
for j in range(510):
    d.line((0,j,2048,j),fill=(1,16,35,int(202*(1-j/510)**1.6)))
for j in range(128):
    d.line((0,1151-j,2048,1151-j),fill=(1,16,35,int(135*(1-j/128))))
def text(x,y,word,font,size,anchor,col):
    d.text((x,y),word,anchor=anchor,font=ImageFont.truetype(font+'.ttf',size),fill=col)
white=(244,250,255)
teal=(105,251,212)
text(914,172,'AC6','ariblk',178,'rm',white)
d.polygon([(993,94),(1011,94),(969,240),(951,240)],fill=teal)
text(1043,172,'CO-OP','ariblk',164,'lm',white)
text(1024,283,'0 1    /    G R A C E M E R I A','consolab',42,'mm',teal)
for side in [-1,1]:
    d.line((1024+side*440,284,1024+side*614,284),fill=teal,width=3)
im.resize((1280,720),Image.Resampling.LANCZOS).save('preview.jpg',quality=93,optimize=True)
im.resize((768,432),Image.Resampling.LANCZOS).save(out/'workshop.png')
