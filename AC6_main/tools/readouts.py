"""Static flight markings and composable digits on a 1000-unit HUD grid."""
from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
import sys
root=Path(__file__).resolve().parents[1]/"media"
S=3
alert='--alert' in sys.argv
ink=(255,132,133,255) if alert else (112,255,168,255)
shadow=(71,18,22,185) if alert else (5,45,51,185)
def make(w,h):
    global img,d
    img=Image.new('RGBA',(S*w,S*h))
    d=ImageDraw.Draw(img)
def save(name):
    if alert:name='alert_'+name
    img.save(root/('hud_'+name+'.png'),optimize=True)
def label(x,y,s,size,spacing=1):
    font=ImageFont.truetype('consolab.ttf',size*S)
    advance=font.getlength('0')/S+spacing
    for i,c in enumerate(s):
        u=(x+(i-(len(s)-1)*.5)*advance)*S
        b=font.getbbox(c)
        d.text((u-(b[0]+b[2])*.5,y*S-(b[1]+b[3])*.5),c,font=font,fill=ink,stroke_width=2,stroke_fill=shadow)
def line(*p):
    q=[(round(x*S),round(y*S)) for x,y in zip(p[::2],p[1::2])]
    d.line(q,fill=shadow,width=9,joint='curve')
    d.line(q,fill=ink,width=5,joint='curve')
def box(x,y,w,h):
    line(x,y,x+w,y,x+w,y+h,x,y+h,x,y)
def panel(ladder,orbit=False,no_score=False):
    mid=670 if orbit else 440
    make(2*mid,530)
    for sign,title in [(-1,'SCORE'),(1,'TIME')]:
        x=mid+sign*350
        if not no_score or sign>0:
            label(x,20,title,27,2)
            box(x-75,39,150,37)
        # The arrow point is exactly 30 units outside the 267-unit rail.
        x=mid+sign*(590 if orbit else 365)
        label(x,237,'SPEED' if sign<0 else 'ALT',27,1.6)
        l=x-sign*52
        r=x+sign*52
        line(l,256,r,256,r,292,l,292,l-sign*16,274,l,256)
        if ladder:
            a=440+sign*267
            line(a-sign*22,50,a,50,a,496,a-sign*22,496)
            for j in (-1,0,1):
                line(a-sign*(28 if j==0 else 17),274+j*110,a,274+j*110)
            # Fixed index. Both moving scales share one strip grid below.
            line(a,274,a+sign*30,274)
    # Heading window, zero bearing index and clock separators.
    box(mid-30,36,60,30)
    line(mid-4,71,mid,76,mid+4,71)
    line(mid+329,45,mid+327,51)
    line(mid+370,45,mid+368,51)
    line(mid+375,45,mid+373,51)
    name='orbit' if orbit else ('full' if ladder else 'simple')
    save(name+('_retreat' if no_score else ''))
for ladder,orbit in [(False,False),(True,False),(False,True)]:
    panel(ladder,orbit)
    panel(ladder,orbit,True)
# Twenty divisions per strip, five possible alignments of the long marks.
# Bake both sides together to keep sampling and stroke weights identical.
for phase in range(5):
    make(30,120)
    for j in range(20):
        y=3+6*j
        line(0,y,30 if (phase-j)%5==0 else 15,y)
    save('alt'+str(phase))
    img=img.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    save('speed'+str(phase))
make(54,26)
d.rectangle((0,0,S*54-1,S*26-1),fill=ink,outline=shadow,width=2)
d.text((27*S,13*S),'A/B',anchor='mm',font=ImageFont.truetype('consolab.ttf',21*S),
       fill=(71,18,22,255) if alert else (12,67,64,255))
save('ab')
standard=ink,shadow
make(114,40)
ink=(255,107,89,255)
shadow=(66,16,15,210)
box(3,3,108,34)
label(57,20,'STALL',28,2)
if alert:
    ink,shadow=standard
    make(270,40)
    box(2,2,266,36)
    label(135,20,'MISSILE ALERT',30,1.45)
    save('warning')
else:save('stall')
ink,shadow=standard
for i in range(10):
    make(20,32)
    label(10,16,str(i),31)
    save(str(i))
for i,tag in enumerate(['N','NE','E','SE','S','SW','W','NW']):
    make(44,26)
    label(22,13,tag,23)
    save('dir'+str(i))
