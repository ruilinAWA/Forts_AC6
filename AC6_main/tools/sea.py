"""Bake sky/sea gradients and soft, finite footprints for the ocean renderer."""
from pathlib import Path
import numpy as np
from PIL import Image

dest = Path(__file__).resolve().parents[2] / 'AC6_map' / 'media' / 'bay' / 'sea'
dest.mkdir(exist_ok=True)

# Signed elevation of a camera ray. The runtime changes the two scales
# independently so the horizon is continuous even when flying inverted.
def sky(dest=dest, colours=None):
    stops = [-.56,-.46,-.21,-.06,-.006,0,.006,.027,.082,.19,.37,.56]
    rgb = [(30,69,115),(46,94,141),(94,141,177),(143,177,201),
           (187,203,212),(177,195,206),(110,139,158),(89,116,136),
           (73,99,119),(56,81,101),(43,68,86),(34,57,72)]
    if colours is not None: rgb=colours
    for n,span in enumerate([1.8/1.65**i for i in range(15)]+[0]):
        h=max(2,round(span*256))
        x=(np.arange(768)+.5)/768-.5
        y = (np.arange(h)+.5)/h-.5
        q = 3*x[None,:]+span*y[:,None]
        im = Image.fromarray(np.stack([np.interp(q,stops,c) for c in zip(*rgb)],axis=-1).round().astype('uint8'))
        for i in range(8):
            v=im
            if i&1: v=v.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            if i&2: v=v.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
            if i&4: v=v.transpose(Image.Transpose.TRANSPOSE)
            v.save(dest/f'air{8*n+i}.png')

def sea(seed):
    # Surface displacement with ripples, short wind waves and swells.
    rng=np.random.default_rng(856+seed)
    n=384
    y,x=np.mgrid[-1:1:n*1j,-1:1:n*1j]
    def field(dx,dy):
        a=rng.standard_normal((dy,dx)).astype('float32')
        return np.asarray(Image.fromarray(a).resize((n,n),Image.Resampling.BICUBIC))
    bend=.065*field(4,4)+.019*field(10,12)+.013*field(24,24)
    amplitude=np.clip(.76+.24*field(6,7),.15,1.5)
    wave=field(14,33)*.65+field(39,115)*.43+field(99,266)*.32
    for j in range(13):
        k=rng.uniform(6,36)
        phase=k*(y+bend*.52+x*rng.uniform(-.19,.19))+rng.uniform(-1,1)
        wave+=np.cos(phase*np.pi)*.14
    slope=wave*amplitude
    shine=np.clip((slope-1.26)*.72,0,1)**2
    ripple=np.clip(.34+slope*.23+field(4,4)*.06,0,1)
    light=15+45*ripple+107*shine
    # Broader breaker in some cells. Most of the patch is dark water.
    foam=np.zeros_like(x)
    if seed<2:
        for j in range(5):
            t=rng.uniform(-.27,.27)
            d=(y+bend*.34+t*x+rng.uniform(-.11,.11))/.04
            crest=np.exp(-d*d)*np.exp(-((x+rng.uniform(-.18,.18))/.35)**2)
            foam+=crest*np.clip((field(44,64)+.1)*.57,0,1)
    light+=np.clip(foam,0,1)*72
    # Half-turn symmetry keeps 175 -> 0 degrees continuous when banking.
    light=27+(light+light[::-1,::-1]-54)*.66
    rgb=np.stack([light*.97,light+23,light+37],axis=-1)
    a=np.clip(1-x*x-y*y,0,1)
    a=a*a*(3-2*a)
    return Image.fromarray(np.dstack([rgb,a*242]).clip(0,255).astype('uint8')).convert('RGBa')

def waves():
    # Pre-rotate the compressed disc. Transparent borders never tile.
    for variant in range(4):
        base=sea(variant)
        for shape,squash in enumerate([.24,.74]):
            im=base.resize((320,round(320*squash)),Image.Resampling.LANCZOS)
            for step in range(36):
                rot=im.rotate(-step*5,Image.Resampling.BILINEAR,expand=True)
                a=np.deg2rad(step*5)
                w=round(320*np.hypot(np.cos(a),squash*np.sin(a)))
                h=round(320*np.hypot(np.sin(a),squash*np.cos(a)))
                x,y=(rot.width-w)//2,(rot.height-h)//2
                rot.crop((x,y,x+w,y+h)).convert('RGBA').save(dest/f'swell{variant}_{shape}_{step}.png')

def breakers():
    rng=np.random.default_rng(381)
    y,x=np.mgrid[-1:1:192j,-1:1:192j]
    # Projected in world units independently from the wider surface texture.
    for k in range(2):
        crest=np.zeros_like(x)
        for _ in range(36):
            u=rng.uniform(-.84,.84)
            v=rng.normal()*.044+.08*u*u
            fleck=((x-u)/rng.uniform(.03,.17))**2+((y-v)/rng.uniform(.009,.04))**2
            crest+=np.exp(-fleck)*rng.uniform(.45,1.12)
        a=np.clip(crest*(.65+.55*rng.random(x.shape)),0,1)
        a=np.maximum(a,a[::-1,::-1])
        tile=Image.new('RGBA',(192,192),(204,229,236))
        tile.putalpha(Image.fromarray((a*241).astype('uint8')))
        for step in range(36):
            im=tile.rotate(-step*5,Image.Resampling.BILINEAR)
            im.save(dest/f'crest{k}_{step}.png')

if __name__=='__main__':
    sky()
    waves()
    breakers()
