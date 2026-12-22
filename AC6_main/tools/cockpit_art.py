"""Build the F-16's instrument scales as transparent, independent game sprites."""
from math import sin, cos, radians
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

dest = Path('media/f16')
scale = 3
white = '#e8e6d8'
blue = '#88d5ed'
green = '#a2ff83'
yellow = '#ffbf69'


def start(w, h):
    global img, pen
    img = Image.new('RGBA', (w*scale, h*scale))
    pen = ImageDraw.Draw(img)


def save(name):
    img.save(dest / ('pit_' + name + '.png'), optimize=True)


def line(points, color=white, width=2):
    pen.line([(round(x*scale), round(y*scale)) for x, y in points], color, round(width*scale))


def circle(x, y, r, color, width=1, fill=None):
    pen.ellipse(tuple(round(c*scale) for c in (x-r,y-r,x+r,y+r)), fill, color, round(width*scale))


def label(x, y, text, size, color=white, anchor='mm'):
    font = ImageFont.truetype('consolab.ttf', round(size*scale))
    pen.text((x*scale, y*scale), text, font=font, fill=color, anchor=anchor)


def polar(x, y, r, a):
    return x+r*sin(radians(a)), y-r*cos(radians(a))


# The graduations and digital labels share one artwork sheet in cockpit coordinates.
start(1536, 320)
for r in (21, 40, 60):
    circle(414, 89, r, '#568b51', 1.4)
for i in range(36):
    line([polar(414,89,r,i*10) for r in (52 if i%3 == 0 else 57, 61)], green, 1.8)
for a in range(0, 360, 90):
    line([polar(414,89,r,a) for r in (6,51)], '#48793e', 1.2)
circle(414,89,4,green,2)
# Fixed radio page on the DED.
for j, row in enumerate(('UHF  305.000   STPT  4', 'VHF  137.500   MAN   7',
                         'IFF  4 1200   MODE 3/A', 'MISC             30.0')):
    label(1052,36+j*21,row,18,green,'lm')

# Recessed DDI rims. The map centre has to clear the bottom of the viewport
# even though only the upper panel is visible (cut at source row 778).
for cx, name, span in ((364,'HSD','33'),(1174,'MAP','103')):
    for w,y,colour,radius in ((114,208,'#343638',11),(112,210,'#101314',10),
                              (108,212,'#1c1e20',8),(76,213,'#060908',4)):
        pen.rounded_rectangle(((cx-w)*scale,y*scale,(cx+w)*scale,320*scale),
                              radius=radius*scale,fill=colour)
    label(cx-92,234,name,13,green)
    label(cx+92,234,span,13,green)
    label(cx+92,247,'KM',11,green)
    for x in (cx-92,cx+92):
        for y in (265,293):
            pen.rounded_rectangle(((x-10)*scale,(y-9)*scale,(x+10)*scale,(y+9)*scale),
                                  radius=3*scale,fill='#444443',outline='#a09a8f',width=scale)
            line([(x-8,y+7),(x+8,y+7)],'#292928',2)
# The right-hand power gauge is still partly visible below the DED.
circle(1400,275,46,'#080b0c',3,'#39383a')
circle(1400,275,41,'#596365',2,'#10161a')
for i in range(17):
    a=-138+i*276/16
    line([polar(1400,275,v,a) for v in (38,31 if i%4==0 else 36)],white,2 if i%4==0 else 1.2)
for a,sign in ((-138,'-'),(138,'+')):
    label(*polar(1400,275,22,a),sign,17)
label(1400,294,'PWR',13,blue)
save('panel')

# Fixed power needle and standby horizon for static mode.
line([(1400,275),(1400,241)],'#ffe9ac',3)
circle(1400,275,4,'#ffe9ac',1,'#ffe9ac')
x,y,r=1077,163,31
circle(x,y,r+3,'#15191b',3,'#134175')
pen.pieslice(((x-r)*scale,(y-r)*scale,(x+r)*scale,(y+r)*scale),0,180,fill='#7a3310')
line([(x-r,y),(x+r,y)],white,2)
for a in range(-90,91,15):
    line([polar(x,y,r*t,a) for t in (.86,1)],white,1.8)
for step in (-3,-2,-1,1,2,3):
    line([(x+r*t,y+r*step/5) for t in (-.23,.23)],white,1.4)
line([(x+dx*r,y+dy*r) for dx,dy in ((-.63,0),(-.24,0),(0,.11),(.24,0),(.63,0))],yellow,3)
save('static')

# Opaque corners of the bezel mask a moving horizon. Only the antialiased
# inner edge of this circular aperture is visible, never the polygon edges.
start(160,160)
pen.rectangle((0,0,160*scale,160*scale),fill='#15191b')
circle(80,80,79,'#41403c',2,'#0b0d11')
circle(80,80,74,'#63605d',1,'#10141a')
circle(80,80,66,'#090d12',1,(0,0,0,0))
for a in range(-90,91,10):
    line([polar(80,80,r,a) for r in (68,55 if a%30==0 else 62)],white,2.5)
for a in (-45,45):
    line([polar(80,80,r,a) for r in (68,59)],white,2.5)
line([(74,13),(80,21),(86,13)],yellow,3)
for sign in (-1,1):
    pts=[(80+sign*d,80+h) for d,h in [(46,0),(24,0),(24,6),(10,0),(0,7)]]
    line(pts,'#281e16',7)
    line(pts,yellow,3)
circle(80,80,2,yellow,1,yellow)
# Supersample the aperture edge before it reaches the in-game texture filter.
img = img.resize((160,160), Image.Resampling.LANCZOS)
save('index')
start(100,100)
circle(50,50,49,'white',1,'white')
save('disc')
for n in range(10):
    start(14,25)
    label(7,12,str(n),24,'white')
    save(str(n))
for name,shape in [('search',[(2,11),(9,4),(16,11)]),('track',[(9,1),(17,9),(9,17),(1,9),(9,1)]),
                   ('missile',[(2,2),(16,16),(9,9),(16,2),(2,16)])]:
    start(18,18)
    line(shape,'white',3)
    save(name)
