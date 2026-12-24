"""Bake Vitoze coverage masks and projected buildings. Run from the mod root."""
import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

OUTPUT = Path(__file__).resolve().parents[2] / 'AC6_map' / 'media' / 'bay' / 'vitoze'
OUTPUT.mkdir(exist_ok=True)


def arcs():
    # The curved part of a clipped quadrant normalizes to
    # u + a*u*(u-1) + v + b*v*(v-1) <= 1. All scales use this same atlas.
    n = 128
    u = (np.arange(n) + .5) / n
    v = u[:, None]
    for a in range(5):
        for b in range(5):
            x = u + .25*a*u*(u-1)
            y = v + .25*b*v*(v-1)
            normal = np.hypot(1+.25*a*(2*u-1), 1+.25*b*(2*v-1))
            coverage = np.clip(.5 + (1-x-y)*n / np.maximum(.01,normal), 0, 1)
            for side in range(4):
                alpha = coverage[::(-1 if side&2 else 1), ::(-1 if side&1 else 1)]
                pixels = np.full((n,n,4), 255, np.uint8)
                pixels[:,:,3] = np.rint(alpha*255)
                Image.fromarray(pixels).save(OUTPUT / f'arc{4*(5*a+b)+side}.png')


# One orthographic view per azimuth/elevation. Rasterize at 4x resolution
# to keep narrow roof strips, windows and the antenna visible in a roll.
def building(profile, frame):
    tower = profile >= 13
    if tower:
        az, el = 26, (2, 20, 42, 75)[profile-13]
        span, centre = 68, 28.5
    elif profile == 12:
        az, el, span, centre = 0, 90, 146, 9
    else:
        az = (0, 45, -45, 90)[profile%4]
        el, span, centre = (2, 15, 40)[profile//4], 146, 9
    n = 160 if tower else 144
    size = n*4
    image = Image.new('RGBA', (size,size))
    paint = ImageDraw.Draw(image)
    a,e,r = map(math.radians,(az,el,10*frame))
    ca,sa = math.cos(a),math.sin(a)
    ce,se = math.cos(e),math.sin(e)
    cr,sr = math.cos(r),math.sin(r)
    def point(x,y,z):
        u,v = ca*z-sa*x, ce*(y-centre)-se*(ca*x+sa*z)
        return (size*(.5+(u*cr+v*sr)/span), size*(.5+(u*sr-v*cr)/span))
    def face(color,*vertices):
        paint.polygon([point(*v) for v in vertices],color)
    def panel(x,y,z,w,h,color):
        face(color,(x,y,z),(x,y+h,z),(x,y+h,z+w),(x,y,z+w))
    def roof(x,y,z,w,d,color):
        face(color,(x,y,z),(x+w,y,z),(x+w,y,z+d),(x,y,z+d))
    def box(x,z,b,t,top,front,side):
        panel(x,b,-z,2*z,t-b,front)
        k = -z if sa < 0 else z
        face(side,(-x,b,k),(x,b,k),(x,t,k),(-x,t,k))
        roof(-x,t,-z,2*x,2*z,top)
    if tower:
        box(7,7,0,32,'#8d9a98','#a3b1af','#697779')
        panel(7,0,-5,2,32,'#839394')
        for j in range(4,32,5):
            panel(7,j,1,3.6,1.4,'#374c55')
        box(8,8,31,35,'#738382','#626e71','#435558')
        box(12.5,12.5,34,36,'#afb5af','#bfc4bd','#798589')
        box(11.8,11.8,36,42,'#607987','#345867','#243e4b')
        for j in range(-11,12,4):
            panel(11.8,36,j,.55,6,'#94a6a8')
            face('#6c8083',(j,36,11.8),(j+.55,36,11.8),(j+.55,42,11.8),(j,42,11.8))
        box(13,13,42,44,'#a9b8b5','#d9d7c7','#969d96')
        panel(13,42,-13,26,.85,'#c06e4a')
        box(4,4,44,46,'#889697','#788483','#4c605f')
        box(.42,.42,46,56,'#ceeee5','#4c5459','#293740')
        box(.95,.95,55,57,'#ffe298','#f55231','#e1412e')
    else:
        box(53,44,0,17,'#97a5a4','#879290','#677373')
        panel(53,0,-44,88,2,'#586464')
        panel(53,0,-38,76,14,'#35474d')
        for j in range(-37,38,9):
            panel(53,0,j,7.8,13,'#556568')
            panel(53,9,j,7.8,2,'#304751')
        panel(53,14,-39,78,.9,'#c5a46a')
        for j in range(-48,50,12):
            z = -44 if sa < 0 else 44
            face('#39515b',(j,10,z),(j+8,10,z),(j+8,13,z),(j,13,z))
        box(53,44,16.5,18,'#9ba8a8','#c3cbc4','#a3b1ac')
        for j in range(-40,44,8):
            roof(-53,18,j,106,.85,'#839192')
        for j in (-32,-4,24):
            roof(-47,18,j,94,6,'#7d8d90')
            roof(-46,18,j+1,92,3,'#c3d0c9')
    image.resize((n,n),Image.Resampling.LANCZOS).save(OUTPUT/f'b{profile}_{frame}.png')


def overview():
    # The north-up 3rd view has an invariant extent. Bake only the static
    # land layer. All tracks, bounds and the aircraft stay in Lua.
    env = {}
    exec(Path('tools/check.py').read_text(encoding='utf8').split('tex={}')[0],env)
    scene = env['g'].AC6Vitoze
    m = scene.overview
    palette = dict(land=(4,57,21,249),water=(1,12,12,247),hill=(8,73,34,244),
                   apron=(33,110,63,236),runway=(102,184,126,235))
    n = 2064
    layers = {key:Image.new('RGBA',(n,n)) for key in palette}
    def draw(kind,v):
        pts=[(round(n*(.5+(v[i]-m.x)/m.span)),round(n*(.5-(v[i+1]-m.z)/m.span)))
             for i in range(1,len(v)+1,2)]
        ImageDraw.Draw(layers[kind]).polygon(pts,palette[kind])
    scene.chart(draw)
    result=Image.new('RGBA',(n,n),(1,12,12,222))
    for key in ('land','hill','water','apron','runway'):
        result.alpha_composite(layers[key])
    result.resize((1032,1032),Image.Resampling.LANCZOS).save(OUTPUT/'overview.png')


if __name__ == '__main__':
    arcs()
    overview()
    for profile in range(17):
        for frame in range(36):
            building(profile,frame)
