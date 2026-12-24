"""Build M01 finale streams from the recorded sortie, outside the game process.
Run from AC6 with the recording as argument. Never include the source MP4.
Use --success alone to regenerate the shared mission completion strike.
"""
import os, sys, subprocess, json
from pathlib import Path
ff=os.getenv('FFMPEG','ffmpeg')
src=Path(sys.argv[1])
out=Path(os.getenv('AC6_FINALE_OUT','media/finale'))
out.mkdir(parents=True,exist_ok=True)
def cut(start,duration,name,*args):
    subprocess.run([ff,'-nostdin','-v','error','-y','-ss',str(start),'-i',str(src),'-t',str(duration),*args,str(out/name)],check=True)

# Frame intervals are half open, at the original 60 Hz. Clear only the
# active burned-in caption area in the Forts copy. Never modify the MP4.
cues=[
    (232,312,610,952),
    (318,418,248,952),
    (532,618,626,952),
    (644,852,504,896),
    (1328,1502,420,896),
    (1526,1602,310,950),
    (1674,1754,410,952),
    (1804,1842,186,952),
    (1878,1918,56,952),
    (1942,1982,56,952),
    (2002,2040,56,952),
    (2062,2096,56,952),
    (2127,2167,56,952),
    (2195,2257,150,952),
    (2865,3059,568,892),
    (3087,3149,256,896,960),
    (118,278,856,952),
    (394,455,520,952),
]

def audio(name,start,length):
    # Measure the source mix first, then apply constant gain. Preserve the
    # dynamics of the radio track and leave headroom for MP3 encoding.
    stats=subprocess.run([ff,'-nostdin','-hide_banner','-ss',str(start),'-i',str(src),'-t',str(length),
        '-vn','-af','loudnorm=I=-17:TP=-2:LRA=11:print_format=json','-f','null','-'],
        stderr=subprocess.PIPE,check=True).stderr.decode(errors='replace')
    levels=json.loads(stats[stats.rindex('{'):])
    gain=min(-17-float(levels['input_i']),-2-float(levels['input_tp']))
    print(name,'gain',gain,'dB',flush=True)
    cut(start,length,name+'.mp3','-vn','-af',f'volume={gain:.2f}dB','-c:a','libmp3lame','-b:a','192k','-map_metadata','-1')

def scene(name,start,length,posters,bands):
    filters=[]
    for first,last,width,top,*bottom in bands:
        height=(bottom or [1024])[0]-top
        filters.append(f"delogo=x={960-width//2}:y={top}:w={width}:h={height}:enable='between(n,{first-1},{last})'")
    audio(name,start,length)
    cut(start,length,name+'.ogv','-an','-vf',','.join(filters),'-c:v','libtheora','-q:v','6','-pix_fmt','yuv420p','-g','60','-map_metadata','-1')
    for i,t in enumerate(posters):
        subprocess.run([ff,'-nostdin','-v','error','-y','-ss',str(t-start),'-i',str(out/(name+'.ogv')),
            '-vf','scale=960:540','-frames:v','1',str(out/(name+str(i)+'.png'))],check=True)

if 'sound' not in sys.argv and '--success' not in sys.argv:
    if '--bridge' in sys.argv:
        scene('bridge',519,7.58,[525,522,526],cues[16:])
    scene('nimbus',261.6,55.46667,[269.6,280,289,295.8,300,305,315],cues[:16])
if 'movies' in sys.argv:
    sys.exit(0)

# Gameplay warnings, impacts and the completion strike are synthesized.
import numpy as np
rate=24000
rng=np.random.default_rng(16)
def track(length):
    return np.zeros(round(length*rate))
def noise(b,start,span,level,attack,fall,cutoff,random=rng):
    first=round(start*rate)
    n=min(round(span*rate),len(b)-first)
    t=np.arange(n)/rate
    x=np.interp(t*cutoff,np.arange(int(span*cutoff)+2),random.standard_normal(int(span*cutoff)+2))
    env=np.minimum(1,t/attack)*np.exp(-t/fall)*np.minimum(1,(n/rate-t)/.14)
    b[first:first+n]+=level*x*env
def tone(b,start,hz,duration=.23,level=.19):
    i=round(start*rate)
    t=np.arange(round(duration*rate))/rate
    b[i:i+len(t)]+=level*np.sin(2*np.pi*hz*t)*np.sin(np.pi*t/duration)**2
def write(name,b,gain=1):
    subprocess.run([ff,'-nostdin','-v','error','-y','-f','f32le','-ar',str(rate),'-ac','1','-i','-',
                    '-b:a','56k',str(out/(name+'.mp3'))],input=(gain*np.tanh(b)).astype('<f4').tobytes(),check=True)
def victory():
    # One mallet impact. The high, inharmonic modes die first, leaving
    # the body and a slightly detuned pair ringing under the radio.
    b=track(.98)
    t=np.arange(len(b))/rate
    for hz,level,decay in [(188,.19,.09),(428,.26,.175),(886,.40,.245),
                            (891,.13,.215),(1369,.22,.20),(1908,.32,.165),
                            (2645,.21,.125),(3751,.19,.078),(5256,.125,.04)]:
        b+=level*np.sin(2*np.pi*hz*t)*np.exp(-t/decay)
    b*=np.minimum(1,t/.0008)*np.minimum(1,(len(b)/rate-t)/.095)
    noise(b,0,.13,.29,.00025,.006,11000,np.random.default_rng(17))
    write('mission_clear',b*1.19,.78)

victory()
if '--success' in sys.argv:
    sys.exit(0)

def blast(b,t):
    for delay,level,cutoff,fall in [(0,.23,3300,.17),(.016,.65,170,.63),(.19,.34,92,1.4),(.28,.14,730,.8)]:
        noise(b,t+delay,3.7,level,.016,fall,cutoff)
b=track(4.1)
blast(b,0)
blast(b,.54)
write('burst',b)
for name,notes in [('warning',[880,660,880,660]),('update',[740,988])]:
    b=track(1.5)
    for i,hz in enumerate(notes): tone(b,i*.22,hz,.18)
    write(name,b)
