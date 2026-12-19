"""Bake original flight sprites once. Python + Pillow, no source artwork needed."""
from pathlib import Path
from PIL import Image, ImageDraw
from math import hypot
ROOT = Path(__file__).resolve().parents[1] / "media"
ROOT.mkdir(exist_ok=True)

def save(im, name):
    im.save(ROOT/(name + ".png"), optimize=True)

save(Image.new("RGBA",(4,4),"white"), "solid")
for i in range(4):
    im=Image.new("RGBA",(512,512),(255,255,255,0))
    p=im.load()
    for y in range(512):
        for x in range(512):
            d=(511-x if i&1 else x)+(511-y if i&2 else y)
            p[x,y]=(255,255,255,255 if d<511 else 128 if d==511 else 0)
    save(im,"corner"+str(i))
# A narrow wedge with a horizontal base, mirrored into each corner.
# Each mask fits one oblique half of a projected triangle.
for j in range(1,16):
    im=Image.new("RGBA",(1024,1024),(255,255,255,0))
    ImageDraw.Draw(im).polygon([(0,0),(j*64,1023),(1023,1023)],fill="white")
    tile=im.resize((256,256),Image.Resampling.BOX)
    for i in range(4):
        variant=tile
        if i&1: variant=variant.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        if i&2: variant=variant.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
        save(variant,"w"+str(j*4+i))
for name in ["sun","flame"]:
    im=Image.new("RGBA",(256,256))
    for y in range(256):
        for x in range(256):
            r=hypot(x-127.5,y-127.5)/128
            if name=="sun":
                a=max(0,1-r)**3*155
                if r<.2: a=255
                col=(255,249,217)
            else:
                a=max(0,1-r)**2*255
                if r<.33: a=255
                col=(255,min(255,int(86+185*max(0,1-2*r))),min(255,int(48+175*max(0,1-2*r))))
            im.putpixel((x,y),(*col,int(a)))
    save(im,name)

# Symmetric swept-wing twin jet. Coordinates are relative to the fuselage centre.
S=3
im=Image.new("RGBA",(1024*S,384*S))
draw=ImageDraw.Draw(im)
def poly(col,*xy):
    draw.polygon([((512+side*x)*S,y*S) for x,y in zip(*[iter(xy)]*2)],fill="#"+col)
def ellipse(x,y,w,h,col):
    x=512+side*x
    draw.ellipse(((x-w)*S,(y-h)*S,(x+w)*S,(y+h)*S),fill="#"+col)
for side in (-1,1):
    poly("26384b",0,63,21,90,42,143,98,168,474,263,492,281,460,286,117,251,0,311)
    poly("d6e3e6",35,148,106,170,473,263,489,277,145,233)
    poly("93aab7",41,154,462,273,457,281,146,248)
    poly("657c91",137,200,307,237,367,256,196,229)
    poly("45566a",110,218,438,273,444,280,144,249)
    poly("f5582e",339,228,408,246,429,279,376,273)
    poly("ffac50",402,244,413,247,437,280,428,279)
    poly("edf8f8",67,163,167,185,453,258,461,262,168,191)
    poly("20303e",468,252,487,263,499,289,482,286)
    poly("7c91a6",469,254,486,264,493,279,483,274)
    ellipse(489,282,6,3,"ff634a" if side<0 else "87fff3")
    poly("354959",0,82,27,121,99,189,111,268,95,315,0,337)
    poly("bcced8",0,74,24,121,96,189,104,257,21,239)
    poly("6c859b",27,149,84,190,101,230,42,205)
    poly("122941",0,80,12,88,26,126,21,164,0,179)
    poly("35768c",0,85,10,92,20,126,0,119)
    poly("99ecec",0,88,7,94,11,102,0,100)
    poly("394c62",90,253,149,62,188,23,208,24,176,258,134,284)
    poly("e4eff1",94,245,153,62,189,23,204,24,159,192)
    poly("93adbe",102,241,183,65,203,39,174,250,132,271)
    poly("ee5228",149,77,188,23,208,24,202,66,137,118)
    poly("253b50",141,112,201,65,198,87,132,141)
    poly("f0f5eb",152,144,181,121,162,163,145,178)
    poly("283d51",102,240,154,193,171,250,116,276)
    poly("293b4e",95,243,306,323,298,335,114,306,62,279)
    poly("cedee3",98,242,299,321,252,314,110,283)
    poly("73899f",111,275,292,325,239,320,108,297)
    poly("e4502d",231,295,258,305,282,330,259,326)
    poly("36475a",21,223,55,187,94,206,115,268,98,310,10,301)
    poly("8da5b9",23,224,52,190,78,201,104,257,40,243)
    poly("d3e1e7",27,194,56,187,79,197,87,208,60,200)
    poly("182c41",0,156,26,153,48,242,18,301,0,356)
    poly("b0c4d2",0,157,17,154,25,212,9,282,0,293)
    poly("e2edf0",0,157,6,166,9,234,0,274)
    poly("4a6178",0,278,13,254,14,307,0,349)
    for r,col in [(50,"253545"),(45,"5f7283"),(41,"1b2b39"),(35,"384257"),(30,"151f2b"),(24,"f0743c"),(18,"ffb867"),(11,"fff3cf")]:
        ellipse(64,285,r,round(r*.90),col)
    ellipse(106,240,5,3,"fcffe7")
save(im.resize((1024,384),Image.Resampling.LANCZOS),"jet")

