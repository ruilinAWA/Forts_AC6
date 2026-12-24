"""Small projected building profiles for the distant LOD. No runtime image transforms."""
from PIL import Image, ImageDraw
from pathlib import Path
from math import sin,cos,radians

target=Path(__file__).resolve().parents[2] / 'AC6_map'/'media'/'bay'/'towers'
target.mkdir(exist_ok=True)
for profile in range(4):
    # Orthographic tower, two approach angles and two roof-dominant views.
    pitch=radians((10,12,42,90)[profile])
    yaw=radians((23,-29,25,0)[profile])
    height=(1.05,1.85,1.25,1)[profile]
    scale=152
    im=Image.new('RGBA',(384,384))
    draw=ImageDraw.Draw(im)
    def pt(x,y,z):
        u=x*cos(yaw)+z*sin(yaw)
        d=z*cos(yaw)-x*sin(yaw)
        return (round(192+u*scale),round(192-((y-.5)*height*cos(pitch)+d*sin(pitch))*scale))
    def wall(a,b,color,shade):
        def at(t,h):
            return pt(a[0]+t*(b[0]-a[0]),h,a[1]+t*(b[1]-a[1]))
        def panel(u,v,w,h,col):
            draw.polygon([at(u,v),at(w,v),at(w,h),at(u,h)],col)
        panel(0,0,1,1,color)
        levels=int(height*7)
        for n in range(1,levels):
            y=n/levels
            panel(.035,y,.965,y+.52/levels,shade)
            for j in range(1,7):
                panel(j/7,y,j/7+.029,y+.52/levels,color)
        panel(0,.963,1,.99,(193,204,199))
    def roof(x,z,w,d,h,col):
        draw.polygon([pt(x,h,z),pt(x+w,h,z),pt(x+w,h,z+d),pt(x,h,z+d)],col)
    if profile<3:
        x=-.5 if yaw<0 else .5
        wall((x,-.5),(x,.5),(92,111,126),(59,80,96))
        wall((-.5,-.5),(.5,-.5),(158,171,172),(98,120,133))
    roof(-.5,-.5,1,1,1,(205,208,196))
    roof(-.45,-.45,.9,.9,1,(166,179,176))
    roof(-.31,-.23,.48,.42,1,(111,125,131))
    roof(-.29,-.19,.43,.36,1.034,(212,210,192))
    # Profile 3 is oriented by the projected X axis of the city.
    premul=im.convert('RGBa')
    for i in range(72):
        tile=premul.rotate(-i*5,Image.Resampling.BILINEAR).resize((96,96),Image.Resampling.LANCZOS)
        tile.convert('RGBA').save(target/f'b{profile}_{i}.png')
