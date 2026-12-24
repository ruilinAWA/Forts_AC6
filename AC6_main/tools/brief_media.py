"""Bake 1080p30 silent M01 clips from 60 Hz footage. Use --voices only with 08-01-40."""
from pathlib import Path
import os
import subprocess as sp
import sys
import numpy as np

ff = os.environ.get('FFMPEG','ffmpeg')
audio = Path('media/menu/m01')
audio.mkdir(exist_ok=True, parents=True)
out = Path('../AC6_map/media/menu/m01')
out.mkdir(parents=True, exist_ok=True)


def run(*args, data=None):
    return sp.run([ff, '-nostdin', '-hide_banner', '-loglevel', 'error', '-y', *map(str, args)],
                  input=data, stdout=sp.PIPE, check=True).stdout


def mono(source):
    return np.frombuffer(run('-i', source, '-t', 25, '-vn', '-ac', 1, '-ar', 48000,
                             '-f', 'f32le', '-'), dtype='<f4')


def speech():
    # Correct the source clock drift before cancelling the inverted BRIEFING1 mix.
    rate = 48000
    recorded = mono(video)
    reference = mono('../AC6_music/music/27.mp3')
    t = np.arange(len(recorded))
    aligned = np.interp(t - (69654.45 + .39*t/rate), t, reference, left=0)
    isolated = recorded + .0469*aligned
    windows = [(1.50, 3.46), (3.48, 5.47), (5.48, 9.57), (9.57, 12.59), (12.60, 16.40),
               (22.79,24.87)]
    for i,(a,b) in enumerate(windows):
        wave = isolated[round(a*rate):round(b*rate)]
        filters = ('highpass=f=85,volume=16,alimiter=limit=0.9:level=false,'
                   f'afade=t=in:d=0.007,afade=t=out:st={b-a-.045:.3f}:d=0.045')
        run('-f','f32le','-ar',rate,'-ac',1,'-i','-','-af',filters,'-ar',44100,
            '-map_metadata','-1','-c:a','libmp3lame','-b:a','96k','-write_xing',0,
            '-id3v2_version',0, audio/f'line{i}.mp3', data=wave.astype('<f4').tobytes())
        print('cue',i,round(b-a,2), 'rms',round(float(np.std(wave)*16),4))


# 08-24-48 at 60 fps, zero-based source frames. Keep the complete image,
# including the moving foreground grid below the caption baseline.
SHOTS = {'report':(66,1146), 'deploy':(1146,1826), 'orbit':(1826,3266), 'outro':(3266,3391)}
POSTERS = {'world':157,'focus':284,'forces':457,'bay':580,'bridge':905,
           'deploy':1178,'orbit':1826,'outro':3310}
# Only interpolate the lettering. The area below each sentence contains real
# motion, so never replace the lower portion of the frame with a static strip.
LETTERS = [(187,308,506), (308,553,1032), (553,737,670), (737,3391,636)]


def clean(start, end):
    chain = ['setpts=N/(60*TB)']
    for first, last, right in LETTERS:
        if first >= end or last <= start:
            continue
        area=f'delogo=x=201:y=844:w={right-201}:h=47'
        if first>start or last<end:
            area+=f":enable='between(n,{max(first-start,0)},{last-start-1})'"
        chain.append(area)
    return ','.join(chain+['setsar=1','format=yuv420p'])


def source(start):
    # A fractional-frame margin avoids seeking past a nonintegral timestamp.
    return ['-threads','3','-ss',f'{(start-.1)/60:.8f}','-i',video]


def movie(name):
    start,end=SHOTS[name]
    # Apply the original frame-indexed subtitle removal before decimating.
    # Keep even source frames, including the last frame of the odd-length outro.
    target=out/f'{name}.ogv'
    filters=clean(start,end)+",select='not(mod(n,2))',setpts=N/(30*TB)"
    frames=(end-start+1)//2
    run(*source(start),'-map','0:v:0','-an','-map_metadata','-1','-frames:v',frames,
        '-vf',filters,'-r',30,'-c:v','libtheora','-g',24 if name=='orbit' else 32,
        '-q:v',6,target)
    print(name,frames,'frames',target.stat().st_size,'bytes',flush=True)


def poster(name):
    f=POSTERS[name]
    filt='trim=end_frame=1,'+clean(f,f+1)+',split[a][b];[a]palettegen=reserve_transparent=0[p];[b][p]paletteuse=dither=none'
    run(*source(f),'-frames:v',1,'-vf',filt,'-pix_fmt','pal8',out/f'still_{name}.png')


if __name__=='__main__':
    video = sys.argv[1]
    if '--voices' in sys.argv:
        # This extraction uses the first (08-01-40) recording only.
        speech()
    else:
        from concurrent.futures import ThreadPoolExecutor
        names=sys.argv[2:] or ['orbit','report','deploy','outro','posters']
        def build(name):
            if name=='posters':
                # Dedicated backing texture. Forts retains the last decoded frame.
                run('-f','lavfi','-i','color=c=0x0b0a1c:s=1920x1080','-frames:v',1,out/'screen.png')
                for p in POSTERS: poster(p)
            else: movie(name)
        with ThreadPoolExecutor(max_workers=3) as pool:
            list(pool.map(build,names))
