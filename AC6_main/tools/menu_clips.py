"""Extract local audio cues and menu reference material from the supplied recording."""
from pathlib import Path
import os
import subprocess
import sys

video=Path(sys.argv[1])
ff=os.environ.get('FFMPEG','ffmpeg')
def clip(t,out,*args):
    subprocess.run([str(ff),'-v','error','-y','-ss',str(t),'-i',str(video),*args,str(out)],check=True)

def still(t,file,width=1280):
    clip(t,file,'-an','-frames:v','1','-vf',f'scale={width}:-2:flags=lanczos','-pix_fmt','rgb24')

def sound(t,end,name,volume,fade):
    dur=end-t
    clip(t,'media/'+name+'.mp3','-vn','-t',str(dur),'-af',
         f'volume={volume},afade=t=in:d=0.005,afade=t=out:st={dur-fade}:d={fade}',
         '-map_metadata','-1','-c:a','libmp3lame','-b:a','192k','-write_xing','0','-id3v2_version','0')

for folder in ['crash','menu']:
    Path('media',folder).mkdir(exist_ok=True)
# Cut before either radio transmission. The later smoke plates follow the subtitle.
sound(210.331,211.253,'impact',2.45,.17)
sound(270.95,281.94,'gameover_1',7,.4)
sound(287.22,299.58,'gameover_2',7,.4)
for name,t in [('world',68),('brief',72),('hangar',152),('intro',62)]:
    still(t,'media/menu/'+name+'.png',1600)
# Hangar previews only. The flyable loadout remains F-16C.
for i,t in enumerate([106,108,109.8,111,112.65,114,116,117,119,120,122,123,125,127],2):
    still(t,f'media/menu/jet{i}.png',1280)

# Reuse the existing campaign selector art without requiring another active mod.
from shutil import copyfile
for src in Path('../campaign-AC6/select/art').glob('*.png'):
    if src.stem.startswith(('title','scene','caption','records')) or src.stem in {
        'chart','focus','pointer','footer','locked','hint','select','yes','no','prev','next'}:
        folder = Path('../AC6_map/media/menu' if src.stem=='chart' else 'media/menu')
        copyfile(src,folder/src.name)

