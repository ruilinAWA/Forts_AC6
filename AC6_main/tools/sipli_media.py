"""Extract Mission 03 briefing, voice cues and launch cards from the 30 Hz capture."""
import os
import sys
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import subprocess
import numpy as np

source=Path(sys.argv[1]).resolve()
ff=os.environ.get('FFMPEG','ffmpeg')
audio=Path('media/menu/m03')
audio.mkdir(exist_ok=True,parents=True)
out=Path('../AC6_map/media/menu/m03')
out.mkdir(exist_ok=True,parents=True)
rate=30
# Frame numbers in the original recording. The table animation repeats every 720 frames.
shots={'report':(405,1368),'deploy':(1368,1500),'orbit':(1500,2220),'outro':(2822,2885)}
posters={'world':555,'forces':715,'plain':870,'front':1161,'grid':1436,'orbit':1548,
         'ready':1914,'outro':2861}
cards={'intro':276,'start1':3480,'start2':3540,'start3':3570}
segments=[(565,640),(644,804),(806,949),(950,1075),(1078,1303),(1306,1498),
          (1502,1701),(1705,1861),(1864,2026),(2029,2160),(2163,2302),(2304,2338),(2822,2883)]

def run(*args):
    return subprocess.check_output([ff,'-nostdin','-v','error','-y',*map(str,args)])

def seek(i):
    return ['-threads',3,'-ss',f'{(i-.1)/rate:.8f}','-i',source]

def rms(*args):
    return np.std(np.frombuffer(run(*args,'-vn','-ar',44100,'-ac',1,'-f','f32le','-'),np.float32))

def voices():
    reference=rms('-i',audio.parent/'m01/line2.mp3')
    for n,(i,j) in enumerate(segments,1):
        span=(j-i)/rate
        args=seek(i)+['-t',span]
        scale=min(20,reference/rms(*args))
        run(*args,'-vn','-map_metadata',-1,'-ac',1,'-ar',44100,
            '-af',f'highpass=f=75,volume={scale:.4f},alimiter=limit=0.77:level=false,volume=0.85,afade=t=in:d=0.008,afade=t=out:st={span-.05:.3f}:d=0.05',
            '-c:a','libmp3lame','-b:a','160k','-write_xing',0,'-id3v2_version',0,audio/f'line{n}.mp3')

def clean():
    # Cover only the bright typewriter glyphs. Preserve the moving grid behind
    # transparent subtitles, including the interval after the last sentence.
    def planes(expr):
        return 'lut2='+':'.join(f"c{i}='{expr}'" for i in range(3))
    erase=planes('if(gt(y,127),0,x)')
    area=planes('if(gt(x,127),0,255)')
    blur='boxblur=12:2:6:2'
    return ('settb=1/30,setpts=N,split[frame][text];[text]crop=1040:120:180:840,'
            'split[base][mask];[mask]extractplanes=y,'
            "lut=y='if(gt(val,82),255,0)',dilation,dilation,split[m1][m2];"
            '[m2]scale=iw/2:ih/2[m3];[m1][m3]mergeplanes=0x001010:yuv420p,'
            'split=4[erase][area][area2][edges];[base]split[raw][pixels];'
            f'[pixels][erase]{erase},{blur}[sum];[area][area2]{area},{blur}[weight];'
            "[sum][weight]lut2=c0='if(lt(y,35),30,255*x/y)'"
            ":c1='if(lt(y,35),147,255*x/y)':c2='if(lt(y,35),128,255*x/y)'[clean];"
            '[edges]dilation,boxblur=2:1[soft];[raw][clean][soft]maskedmerge[patch];'
            '[frame][patch]overlay=180:840:shortest=1,setsar=1,format=yuv420p')

def encode(name):
    i,j=shots[name]
    dest=out/f'{name}.ogv'
    vf=f'trim=end_frame={j-i},'+clean()+',scale=1280:720:flags=lanczos,setsar=1,format=yuv420p'
    run(*seek(i),'-map','0:v:0','-an','-map_metadata',-1,'-frames:v',j-i,
        '-vf',vf,'-r',rate,'-c:v','libtheora','-g',24,'-q:v',6.25,dest)
    print(name,j-i,dest.stat().st_size,flush=True)

def stills():
    run('-f','lavfi','-i','color=c=0x0b0a1c:s=1280x720','-frames:v',1,out/'screen.png')
    palette='split[a][b];[a]palettegen=reserve_transparent=0[p];[b][p]paletteuse=dither=none'
    for tag,frame in {**posters,**cards}.items():
        vf=clean() if tag in posters else 'setsar=1'
        run(*seek(frame),'-frames:v',1,'-vf','trim=end_frame=1,'+vf+','+palette,
            '-pix_fmt','pal8',out/f'{tag}.png')

def build(part):
    if part=='voices': voices()
    elif part=='stills': stills()
    else: encode(part)

if __name__=='__main__':
    with ThreadPoolExecutor(3) as pool:
        list(pool.map(build,sys.argv[2:] or [*shots,'stills','voices']))
