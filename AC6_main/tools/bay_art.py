"""Bake the bridge smoke and anti-aliased line profiles used in bay.lua."""
from pathlib import Path
from PIL import Image
import numpy as np
out=Path(__file__).resolve().parents[2] / 'AC6_map'/'media'/'bay'
out.mkdir(exist_ok=True)
def save(im,name): im.save(out/(name+'.png'))

# A normalized beam starts and ends half its thickness from the edge.
# This keeps nearly horizontal and vertical cable joints on the curve.
def rails():
    y,x=np.mgrid[0:256,0:256]+.5
    for i in range(1,26):
        f=2**(-i/3)
        alpha=np.clip(.5+128*f-np.abs(y-128*f-x*(1-f)),0,1)
        tile=Image.new('RGBA',(256,256),'white')
        tile.putalpha(Image.fromarray((alpha*255).astype('uint8')))
        for k in range(4):
            a=tile.transpose(Image.Transpose.TRANSPOSE) if k>=2 else tile
            if k%2: a=a.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            save(a,'rail'+str(i*4+k))

if __name__=='__main__':
    rails()
    # A compact layered smoke puff for the ruptured span.
    y,x=np.mgrid[0:256,0:256]
    r=np.random.default_rng(41)
    noise=sum(np.array(Image.fromarray(r.random((k,k)).astype('float32')).resize((256,256),Image.Resampling.BICUBIC)) for k in (5,11,22,48))/4
    a=np.clip(1-((x-128)**2+(y-128)**2)/15100,0,1)
    im=Image.new('RGBA',(256,256),(60,67,72))
    im.putalpha(Image.fromarray((np.clip(a*(noise*1.9-.23),0,1)*223).astype('uint8')))
    save(im,'smoke')
