"""Build the Vitoze briefing from the supplied 07-26-32 recording, 720p30 motion with 1080p text."""
import os
import subprocess as sp
import sys
from pathlib import Path
import numpy as np

source = Path(sys.argv[1]).resolve()
ff = os.environ.get('FFMPEG','ffmpeg')
audio = Path('media/menu/m02')
audio.mkdir(exist_ok=True, parents=True)
out = Path('../AC6_map/media/menu/m02')
out.mkdir(exist_ok=True, parents=True)

def run(*cmd):
    return sp.run([str(ff),'-nostdin','-loglevel','error','-y',*map(str,cmd)],
                  check=True,stdout=sp.PIPE).stdout

def shot(t):
    return ['-ss',str(t),'-i',source]

def rms(file, start=0, length=12):
    raw=run('-ss',start,'-i',file,'-t',length,'-vn','-ac',1,'-ar',44100,'-f','f32le','-')
    signal=np.frombuffer(raw,dtype='<f4')
    return np.std(signal)

# The recording has isolated speech. Level-match it to the existing briefing.
reference=rms(audio.parent/'m01/line2.mp3')
if '--video-only' not in sys.argv:
    for n,(begin,end) in enumerate([(13.32,16.35),(16.37,20.72),(21.12,28.17),
                                (28.54,36.05),(36.33,41.5),(41.74,50.35),(52.65,54.05)],1):
        gain=min(20,reference/max(.001,rms(source,begin,end-begin)))
        run(*shot(begin),'-t',end-begin,'-vn','-map_metadata','-1','-ac',1,'-ar',44100,
            '-af',f'highpass=f=75,volume={gain:.4f},alimiter=limit=0.77:level=false,volume=0.85,afade=t=in:d=0.008,afade=t=out:st={end-begin-.05:.3f}:d=0.05',
            '-c:a','libmp3lame','-b:a','160k','-write_xing',0,'-id3v2_version',0,audio/f'line{n}.mp3')

if '--audio-only' in sys.argv: sys.exit(0)


# Time zero is frame 342 of the 30 Hz recording. Only the exit
# clip includes the map retraction. The orbit clip pans back while idle.
from concurrent.futures import ThreadPoolExecutor

shots={'report':(0,522),'deploy':(522,618),'orbit':(618,1237),'outro':(1236,1299)}
posters={'world':42,'forces':201,'city':261,'base':444,'grid':576,
         'orbit':822,'ready':1233,'outro':1275}
# First and last video frame, right edge of each line. The Chinese
# subtitles are burnt into the supplied recording and include a cursor.
captions=[(57,149,[800]),(149,291,[984]),(291,515,[1130,862]),(516,522,[854,1145])]

def seek(i):
    return ['-threads','3','-ss',f'{(342+i-.1)/30:.8f}','-i',source]

def clean(a,b):
    # The old typewriter cursor reaches slightly beyond the last glyph.
    # The early world map has a dark, flat margin under the text.
    if b<=522:
        lines=[]
        for start,stop,edges in captions:
            if a>=stop or b<=start: continue
            for j,right in enumerate(edges):
                piece=f'delogo=x=19:y={3+j*48}:w={min(958,right+26-199)}:h=47'
                lines.append(piece+f":enable='between(n,{max(0,start-a)},{stop-1-a})'")
        if not lines: return 'settb=1/30,setpts=N,setsar=1,format=yuv420p'
        patch=','.join(lines)
    else:
        # Once the moving grid enters the caption area, a rectangular
        # interpolation would stretch its lines. Instead, only interpolate
        # the bright glyphs using the unmasked neighbours of each pixel.
        # Normalise the sum by the actual area sampled, including chroma.
        def planes(expr):
            return 'lut2='+':'.join(f"c{i}='{expr}'" for i in range(3))
        erase=planes('if(gt(y,127),0,x)')
        area=planes('if(gt(x,127),0,255)')
        blur='boxblur=12:2:6:2'
        patch=('split[base][mask];[mask]extractplanes=y,'
               "lut=y='if(gt(val,84),255,0)',dilation,dilation,split[m1][m2];"
               '[m2]scale=iw/2:ih/2[m3];[m1][m3]mergeplanes=0x001010:yuv420p,'
               'split=4[erase][area][area2][edges];[base]split[raw][pixels];'
               f'[pixels][erase]{erase},{blur}[sum];[area][area2]{area},{blur}[weight];'
               "[sum][weight]lut2=c0='if(lt(y,35),30,255*x/y)'"
               ":c1='if(lt(y,35),147,255*x/y)':c2='if(lt(y,35),128,255*x/y)'[clean];"
               '[edges]dilation,boxblur=2:1[soft];[raw][clean][soft]maskedmerge')
    return ('settb=1/30,setpts=N,split[frame][text];[text]crop=980:150:180:840,'
            +patch+'[patch];[frame][patch]overlay=180:840:shortest=1,setsar=1,format=yuv420p')

def encode(name):
    a,b=shots[name]
    frames=b-a
    dest=out/(name+'.ogv')
    # Only buffer the reduced map during the offline build. No runtime
    # seeking, repeated end frames or cuts to the retracted map while idle.
    vf=f'trim=end_frame={frames},'+clean(a,b)+',scale=1280:720:flags=lanczos,setsar=1,format=yuv420p'
    if name=='orbit':
        vf+=(',split[forward][turn];[turn]trim=start_frame=1:end_frame='
             f'{frames-1},reverse,setpts=N/(30*TB)[back];'
             '[forward][back]concat=n=2:v=1:a=0,settb=1/30,setpts=N')
        frames=2*frames-2
    run(*seek(a),'-map','0:v:0','-an','-map_metadata','-1','-frames:v',frames,
        '-vf',vf,'-r',30,'-c:v','libtheora','-g',24 if name=='orbit' else 32,
        '-q:v',6.25,dest)
    print(name,frames,dest.stat().st_size,flush=True)

def still(name,args,vf):
    pal='split[a][b];[a]palettegen=reserve_transparent=0[p];[b][p]paletteuse=dither=none'
    run(*args,'-frames:v',1,'-vf','trim=end_frame=1,'+vf+','+pal,
        '-pix_fmt','pal8',out/(name+'.png'))

def build(name):
    if name!='posters':
        encode(name)
        return
    run('-f','lavfi','-i','color=c=0x0b0a1c:s=1280x720','-frames:v',1,out/'screen.png')
    for tag,i in posters.items(): still(tag,seek(i),clean(i,i+1))
    for tag,t in [('intro',2.8),('departure',72.5)]: still(tag,shot(t),'setsar=1')

if __name__=='__main__':
    parts=[arg for arg in sys.argv[2:] if not arg.startswith('--')]
    with ThreadPoolExecutor(max_workers=3) as pool:
        list(pool.map(build,parts or [*shots,'posters']))
