"""Bake the scalar turbulent density field in 48 orientations for Forts."""
from pathlib import Path
import numpy as np
from PIL import Image

dest=Path(__file__).resolve().parents[1]/'media'/'finale'
field=np.random.default_rng(1741).standard_normal((256,256))
def noise(x,y):
    i,j=np.floor(x).astype(int),np.floor(y).astype(int)
    u,v=x-i,y-j
    u,v=u*u*(3-2*u),v*v*(3-2*v)
    return ((1-u)*field[j%256,i%256]+u*field[j%256,(i+1)%256])*(1-v)+(
            (1-u)*field[(j+1)%256,i%256]+u*field[(j+1)%256,(i+1)%256])*v

def density(x,y):
    u=x+.14*noise(x*4+35,y*4)
    v=y+.14*noise(x*4,y*4+24)
    turbulence=sum(noise(u*w+2*w,v*w)*(.55**j) for j,w in enumerate([4,8,16,32,64]))
    r=np.hypot(x,y)
    body=1-1.32*r+.21*turbulence
    alpha=np.clip(body*3,0,1)*np.clip((1-r)*7,0,1)
    lum=np.clip(.63+body*.33+.19*turbulence+.08*noise(x*36,y*36),.12,1)
    return (np.stack((lum,alpha),axis=-1)*255).astype('uint8')

y,x=(np.indices((128,128))-63.5)/64
for n in range(48):
    a=n*np.pi/24
    co,si=np.cos(a),np.sin(a)
    plate=density(x*co+y*si,y*co-x*si)
    Image.fromarray(plate).convert('RGBA').save(dest/f'puff{n}.png',optimize=True)
