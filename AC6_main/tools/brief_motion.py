"""Build the timed M01 compatibility track from the clean 60 Hz game movies."""
from pathlib import Path
import os
import subprocess as sp

root=Path('../AC6_map/media/menu/m01')
dest=Path('media/menu/m01/motion')
ff=os.environ.get('FFMPEG','ffmpeg')
# All intervals are half-open and use source frame numbers. The map and
# cloud rectangles update a full 1080p still, preserving the whole viewport.
segments=[
    ('report','open',0,342,'scale=1024:576:flags=lanczos'),
    ('report','map',342,612,'crop=638:678:658:160'),
    ('report','sky',612,1080,'crop=454:304:698:318'),
    ('deploy','grid',0,180,'scale=832:468:flags=lanczos'),
    ('orbit','turn',0,1440,'scale=832:468:flags=lanczos'),
    ('outro','end',0,125,'scale=832:468:flags=lanczos'),
]
def run(src,*args):
    sp.run([str(ff),'-nostdin','-v','error','-y','-i',str(src),'-an',*map(str,args)],check=True)

def generate():
    dest.mkdir(exist_ok=True)
    for clip,key,first,last,area in segments:
        filt=f"trim=start_frame={first}:end_frame={last},select='not(mod(n,2))',{area},format=yuvj444p"
        count=(last-first+1)//2
        run(root/(clip+'.ogv'),'-vf',filt,'-vsync',0,'-q:v',3,'-start_number',0,dest/(key+'%d.jpg'))
        assert all((dest/f'{key}{i}.jpg').is_file() for i in range(count))
        print(key,count,sum(p.stat().st_size for p in dest.glob(key+'*.jpg')),flush=True)
    # Restore small, static lettering at the original pixel density.
    for name,area in [('head','304:110:202:50'),('left','458:608:200:230'),
                      ('title','506:54:200:174'),('inset','274:274:1446:450'),
                      ('right','454:284:1296:154'),('stamp','454:104:1296:738')]:
        run(root/'still_orbit.png','-vf','format=rgb24,crop='+area,'-frames:v',1,dest/(name+'.png'))

if __name__=='__main__':
    generate()
