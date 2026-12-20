"""Build the F-16 store media from hangar_scene.py output outside the mod.
Run from AC6 with python tools/hangar_media.py STAGE.
"""
import argparse
import shutil
from pathlib import Path
import os
import subprocess
import numpy as np
from PIL import Image, ImageDraw

SIZE=(1920,1080)

def verify_pose(src):
    with Image.open(src) as im:
        if im.size!=SIZE or im.format!='PNG':
            raise ValueError(f'{src}: expected {SIZE} PNG, got {im.size} {im.format}')
        im.verify()


def overlay(file,weapons=False):
    """Draw a single lighting mask behind the original, localized UI."""
    y,x=np.ogrid[:1080,:1920]
    def ramp(t):
        v=np.clip(t,0,1)
        return v*v*(3-2*v)
    def zone(left,top,right,bottom,dx,dy):
        return ramp(1-np.maximum(left-x,x-right)/dx)*ramp(1-np.maximum(top-y,y-bottom)/dy)
    shade=36+89*ramp((abs(x-930)-460)/515)+30*ramp((y-540)/320)
    shade=np.maximum(shade,172*ramp((245-y)/122))
    shade=np.maximum(shade,178*zone(90,162,550 if weapons else 698,306,188,97))
    shade=np.maximum(shade,171*zone(104,334,274,496 if weapons else 583,197 if weapons else 72,124))
    shade=np.maximum(shade,180*zone(128,562 if weapons else 598,548,809,151,145 if weapons else 63))
    shade=np.maximum(shade,173*zone(1200,161,1433,296,135,116))
    shade=np.maximum(shade,177*zone(1248 if weapons else 917,640,1432,831,62 if weapons else 167,107))
    shade=np.maximum(shade,211*ramp((y-722)/121))
    pixels=np.empty((1080,1920,4),dtype=np.uint8)
    pixels[:,:,:3]=(4,19,28)
    pixels[:,:,3]=shade
    band=np.exp(-((y-446)/353)**2)
    pixels[:,1462:1784,:]=np.stack([6+13*band,11+30*band,25+68*band,230-8*band],axis=2)
    sheet=Image.fromarray(pixels)
    d=ImageDraw.Draw(sheet)
    if not weapons:
        for u in (158,196,234):
            d.rectangle((u-2,444,u+25,471),(76,113,118,197))
    for u in (1461,1784):d.line((u,0,u,1079),(91,122,159,185))
    d.line((1476,160,1770,160),(107,141,181,130))
    d.line((1247,266,1410,266),(215,238,222,160),width=2)
    d.line((153,157,1410,157),(92,137,145,142))
    d.line((157,157,270,157),(159,226,214,188),width=2)
    for u in range(156,1411,48):d.line((u,157,u,162),(134,184,187,130))
    sheet.save(file,optimize=True)


def stills(stage,folder):
    """Bake the fixed mask once, keeping only interactive UI in Forts."""
    folder.mkdir(parents=True,exist_ok=True)
    for key in ('formation','solo'):
        src=stage/(key+'_1920.png')
        verify_pose(src)
        shutil.copyfile(src,folder/(key+'.png'))
    for weapons in (False,True):
        mask=stage/('stores.png' if weapons else 'overlay.png')
        overlay(mask,weapons)
        for key in (('XMA4','UGB','RCL') if weapons else ('aircraft',)):
            src=stage/(key+'_1920.png')
            verify_pose(src)
            dst=folder/(key+'.png')
            subprocess.run([os.environ.get('FFMPEG','ffmpeg'),'-nostdin','-v','error','-y',
                            '-i',str(src),'-i',str(mask),'-filter_complex',
                            'overlay=format=rgb,format=rgb24','-frames:v','1',
                            '-pred','mixed','-compression_level','9',str(dst)],check=True)
            verify_pose(dst)
            print(dst,dst.stat().st_size)


if __name__=='__main__':
    cli=argparse.ArgumentParser()
    cli.add_argument('stage',type=Path)
    cli.add_argument('--out',type=Path,default=Path('media/menu/hangar_f16'))
    args=cli.parse_args()
    stills(args.stage,args.out)
