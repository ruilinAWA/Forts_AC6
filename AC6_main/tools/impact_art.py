"""Bake original transparent particle materials for the in-engine crash renderer.

No movie frames or source images. Integrate density along rays through an
octave-noise volume. Fire and smoke use the same density field per seed.
"""
from pathlib import Path
import numpy as np
from PIL import Image

out=Path(__file__).resolve().parents[1]/'media'/'crash'
out.mkdir(exist_ok=True)
def sat(x):return np.clip(x,0.,1.)
def save(name,c,a):
    rgba=np.dstack([*c,a])
    rgba[a<.002]=0
    Image.fromarray((255*sat(rgba)+.5).astype('uint8')).save(out/(name+'.png'))

def cloud(seed):
    rng=np.random.default_rng(seed)
    n=384
    y,x=np.mgrid[-1:1:complex(n),-1:1:complex(n)].astype('f')
    # Interpolate a succession of noise planes instead of storing a full cube.
    def plane(scale):
        t=np.linspace(0,scale,n,endpoint=False,dtype='f')
        i=t.astype('i')
        f=t-i.astype('f')
        f=f*f*(3-2*f)
        while True:
            p=rng.uniform(-1,1,(scale+1,scale+1)).astype('f')
            r=p[:,i]*(1-f)+p[:,i+1]*f
            yield r[i,:]*(1-f[:,None])+r[i+1,:]*f[:,None]
    grids=[plane(k) for k in [5,10,20,40,80,160]]
    layers=[[next(g),next(g)] for g in grids]
    alpha=np.zeros_like(x)
    heat=np.zeros_like(x)
    light=np.zeros_like(x)
    for step,z in enumerate(np.linspace(-1,1,81)):
        turbulence=0
        for j,g in enumerate(grids):
            interval=max(1,16>>j)
            if step and step%interval==0:
                layers[j]=layers[j][1],next(g)
            t=(step%interval)/interval
            t=t*t*(3-2*t)
            a,b=layers[j]
            v=a+(b-a)*t
            turbulence+=((.33-abs(v))+.22*v)*(.61**j)
        r=np.sqrt(x*x+y*y+float(z*z))
        depth=.66-r+.41*turbulence
        density=sat(depth*6)*sat((.978-r)*10)
        transp=np.exp(-density*.94)
        weight=(1-alpha)*(1-transp)
        alpha+=weight
        heat+=weight*(.88-.60*r+.69*turbulence+.35*depth)
        light+=weight*(.57-.49*y-.21*x-.29*z+.30*turbulence)
    # Shade the accumulated surface relief from the upper left.
    norm=1/np.maximum(alpha,.0001)
    relief=light*norm
    u,v=np.gradient(relief)
    light=sat(relief+2.5*u+1.4*v)
    temp=sat(heat*norm+.046*light-.16)
    palette=np.array([[24,20,23],[49,32,28],[105,38,12],[208,52,6],
                      [255,113,12],[255,190,50],[255,237,139],[255,255,235]])/255
    hot=[np.interp(temp,np.linspace(.12,.88,len(col)),col) for col in palette.T]
    save('fire'+str(seed),hot,alpha)
    smoke=.14+.84*light**2
    save('smoke'+str(seed),[smoke*.94,smoke*.96,smoke],alpha)

for seed in range(3):cloud(seed)
y,x=np.mgrid[-1:1:256j,-1:1:256j]
r=np.hypot(x,y)
save('glow',[np.ones_like(x)]*3,sat(1-r)**2.4)
save('wave',[np.ones_like(x)]*3,np.exp(-((r-.85)*24)**2)*.65+np.exp(-((r-.80)*9)**2)*.28)
