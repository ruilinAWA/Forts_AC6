"""Procedural game sprites, generated directly from noise and signed distances."""
from pathlib import Path
import numpy as np
from PIL import Image

out = Path(__file__).resolve().parents[1] / 'media' / 'finale'
field = np.random.default_rng(521).standard_normal((256, 256))

def noise(x, y):
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    u, v = x-i, y-j
    u, v = u*u*(3-2*u), v*v*(3-2*v)
    return ((1-u)*field[j%256,i%256]+u*field[j%256,(i+1)%256])*(1-v)+(
            (1-u)*field[(j+1)%256,i%256]+u*field[(j+1)%256,(i+1)%256])*v

def axes(size, angle):
    y,x=(np.indices((size,size))-(size-1)/2)/(size/2)
    c,s=np.cos(angle),np.sin(angle)
    return x*c+y*s,y*c-x*s

def save(name, rgb, alpha):
    rgba=np.dstack((rgb,alpha*255))
    Image.fromarray(np.clip(rgba,0,255).astype('uint8')).save(out/(name+'.png'))

# Rolling, backlit gas. The cooler interior breaks through the rim as it expands.
for i in range(24):
    x,y=axes(160,i*np.pi/12)
    u=x+.088*noise(4*x,4*y)
    v=y+.088*noise(4*x+25,4*y+31)
    f=sum(noise(u*k+11,v*k)*(.54**j) for j,k in enumerate((5,10,20,40,80)))
    r=np.hypot(x,y)
    edge=r-.082*f
    heat=.38+.32*f+.52*np.exp(-((edge-.48)/.23)**2)-.37*r
    alpha=np.clip((.83-edge)*4,0,1)*np.clip((1-r)*9,0,1)
    palette=np.array([[42,40,52],[100,68,73],[220,100,87],[255,157,112],[255,225,166],[255,252,228]])
    rgb=np.dstack([np.interp(heat,[-.12,.09,.29,.54,.78,1],col) for col in palette.T])
    save('ember'+str(i),rgb,alpha)

# Directional missile silhouette, swept wing, cruciform fins and exhaust.
for i in range(48):
    x,y=axes(96,i*np.pi/24)
    h=np.abs(y)
    width=np.minimum(.056,(.94-x)*.22)
    hull=(x>-.46)&(h<width)
    fins=((x>-.09-h*.5)&(x<.14-h*1.04)&(h<.38))|((x>-.46)&(x<-.26-h*.6)&(h<.20))
    gas=np.exp(-((x+.53)/.24)**2-(y/.069)**2)
    alpha=np.maximum((hull|fins).astype(float),gas)
    light=np.where(hull,135-y*1240,93-y*110)
    rgb=np.dstack((light*.89,light,light+13))
    rgb=np.where((hull|fins)[:,:,None],rgb,[255,192,124])
    save('cruise'+str(i),rgb,alpha)
