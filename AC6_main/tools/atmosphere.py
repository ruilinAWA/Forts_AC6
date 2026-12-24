"""Preintegrate 3-D density and soft lighting for the Lua cloud particles."""
from pathlib import Path
import numpy as np
from PIL import Image

dest = Path(__file__).resolve().parents[1]/'media'
# Only clear air in the background. No distant cloud imagery.
t = np.linspace(0,1,768)[:,None]
sky = np.array([np.interp(t[:,0],[0,.18,.43,.55,1],col)
                for col in ([34,63,139,171,190],[91,131,183,204,217],[153,182,214,225,236])]).T
if __name__ == "__main__":
    Image.fromarray(np.repeat(sky[:,None,:],8,axis=1).astype('uint8')).save(dest/'clear.png')

def bake(index):
    rng=np.random.default_rng(720+index)
    n=208
    k=58
    z,y,x=np.ogrid[-1:1:k*1j,-1:1:n*1j,-1:1:n*1j]
    x,y,z=(a.astype('float32') for a in (x,y,z))
    def field(freq):
        grid=rng.standard_normal((freq+2,)*3,dtype=np.float32)
        def pair(coord):
            q=(coord+1)*(.5*freq)
            i=q.astype('int32')
            u=(q-i).astype('float32')
            return i,u*u*(3-2*u)
        a,u=pair(x)
        b,v=pair(y)
        c,w=pair(z)
        def row(zi,yi):
            return grid[zi,yi,a]*(1-u)+grid[zi,yi,a+1]*u
        def plane(zi):
            return row(zi,b)*(1-v)+row(zi,b+1)*v
        return plane(c)*(1-w)+plane(c+1)*w
    d=.61-np.sqrt(x*x+y*y+z*z)
    for _ in range(19):
        a,b,c=rng.uniform(-.48,.48,3).astype('float32')
        r=min(.91-(a*a+b*b+c*c)**.5,rng.uniform(.2,.46))
        d=np.maximum(d,r-np.sqrt((x-a)**2+(y-b)**2+(z-c)**2))
    for f,gain in [(5,.071),(11,.052),(23,.029),(47,.016),(95,.010)]:
        d+=field(f)*gain
    rho=np.clip((d+.06)*5,0,1)*np.clip((.98-x*x-y*y-z*z)*6,0,1)
    # Optical depth toward the sun and toward the eye.
    light=np.exp(-.080*np.cumsum(rho,axis=1))
    tau=np.cumsum(rho*.23,axis=0)
    trans=np.exp(-tau)
    weight=np.exp(-tau+rho*.23)-trans
    alpha=1-trans[-1]
    diffuse=np.sum(weight*light,axis=0)/np.maximum(.00001,alpha)
    lit=np.clip(.13+.9*diffuse-.10*y.reshape(n,1),0,1)
    rgb=np.array([125,149,176])+lit[...,None]*[133,107,77]
    rgba=np.dstack([rgb,alpha*252]).clip(0,255).astype('uint8')
    return Image.fromarray(rgba)

def orientations():
    # Clouds have support inside the unit disc, so a fixed canvas keeps
    # the centre and projected radius identical at all roll angles.
    folder = dest.parents[1]/'AC6_map/media/vapor'
    folder.mkdir(exist_ok=True)
    for variant in range(3):
        field = bake(variant+1).convert('RGBa')
        for step in range(72):
            view = field.rotate(-step*5, Image.Resampling.BILINEAR)
            view.convert('RGBA').save(folder/f'p{variant}_{step}.png')

if __name__ == "__main__":
    for i in range(1,6):
        bake(i).save(dest/f'vapor{i}.png')
    orientations()

