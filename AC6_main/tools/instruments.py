"""Bake original HUD glyphs once, in white for runtime tinting."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
root = Path(__file__).resolve().parents[1]/"media"
S=4
def canvas(w,h):
    global image,d
    image=Image.new("RGBA",(w*S,h*S))
    d=ImageDraw.Draw(image)
def line(*pts,width=2):
    d.line(tuple(v*S for v in pts),fill='white',width=round(width*S),joint='curve')
def circle(x,y,r):
    d.ellipse(((x-r)*S,(y-r)*S,(x+r)*S,(y+r)*S),outline="white",width=2*S)
def save(name):
    image.resize((image.width//S,image.height//S),Image.Resampling.LANCZOS).save(root/(name+'.png'))
canvas(76,44)
line(3,22,26,22);line(50,22,73,22);circle(38,22,12);line(38,3,38,11)
save('nose')
canvas(76,44)
line(2,18,22,18,29,30,38,14,47,30,54,18,74,18)
line(38,3,38,9)
save('vee')
canvas(36,36)
circle(18,18,13)
save('pole')
for i in range(19):
    canvas(40,24)
    font=ImageFont.truetype("consolab.ttf",21*S)
    d.text((20*S,12*S),f"{5*i:02d}",anchor="mm",font=font,fill="white")
    save("deg"+str(i))
# Each thin line is rendered as a small precomputed rotated sprite.
# Stretching the square equally in x and y preserves its stroke width.
import math
for i in range(60):
    a=math.radians(i*3)
    dx,dy=62*math.cos(a),62*math.sin(a)
    canvas(128,128)
    line(64-dx,64-dy,64+dx,64+dy,width=2.6)
    save("bar"+str(i))
    canvas(48,48)
    line(24-22*math.cos(a),24-22*math.sin(a),24+22*math.cos(a),24+22*math.sin(a),width=4.6)
    save("dash"+str(i))
