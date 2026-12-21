"""Build M01 results speech from the 16-36-46 OBS recording, leaving the MP4 intact."""
from pathlib import Path
import numpy as np
import subprocess as sp
import sys, os

rate=48000
ff=os.environ.get('FFMPEG','ffmpeg')
out=Path('media/finale')
# Source times, split in the breaths between sentences. The in-game captions
# separately split the fifth sentence at the response of the political council.
cuts=[(62.20,66.85),(67.29,72.10),(72.44,75.52),(75.84,83.04),
      (83.34,86.76),(86.76,92.13),(92.46,98.29),(98.54,108.53),(108.79,114.02)]

def mono(src):
    raw=sp.check_output([ff,'-nostdin','-loglevel','error','-i',str(src),'-vn',
                         '-ac','1','-ar',str(rate),'-f','f32le','-'])
    return np.frombuffer(raw,dtype='<f4').astype(float)

def isolate(recording,music):
    # Fit the playback gain, fractional offset and EQ on music alone after
    # the narration ends. Work at the recorded clock, before downsampling.
    offset=58*rate+61229
    start=114*rate+rate//4
    n=8*rate
    side=48
    x=music[start-offset-side:start-offset+n+side].astype(float)
    y=recording[start:start+n]
    ix=np.arange(2*side+1)
    autocorr=np.array([x[:n]@x[i:i+n] for i in ix])
    cross=np.array([y@x[i:i+n] for i in ix])
    cov=autocorr[np.abs(ix[:,None]-ix)]
    taps=np.linalg.solve(cov+np.eye(len(ix))*.001*(y@y),cross)
    voice=recording.copy()
    count=min(len(voice)-offset,len(music))
    bed=np.convolve(music,taps[::-1],'same')[:count]
    voice[offset:offset+count]-=bed
    before,after=np.std(y),np.std(voice[start:start+n])
    print('Music suppression (dB)',round(20*np.log10(before/after),2))
    if after>=before*.5:
        raise ValueError('Check recording and RESULT mix alignment before writing cues')
    # Suppress remaining codec and ambience leakage only in frequency bins
    # dominated by the aligned score. Keep consonants and room tone intact.
    size,hop=2048,512
    win=np.hanning(size)
    def frames(x):
        return np.lib.stride_tricks.sliding_window_view(x,size)[::hop]
    mixed=frames(voice[offset:offset+count])
    score=frames(bed)
    cleaned=np.zeros(count)
    for j in range(0,len(mixed),128):
        v=np.fft.rfft(mixed[j:j+128]*win)
        b=np.fft.rfft(score[j:j+128]*win)
        ratio=abs(v)**2/(abs(v)**2+.28*abs(b)**2+1e-10)
        gain=.08+.92*(ratio+np.roll(ratio,1,axis=1)+np.roll(ratio,-1,axis=1))/3
        block=np.fft.irfft(v*gain)*win/1.5
        for i,row in enumerate(block):
            k=(j+i)*hop
            cleaned[k:k+size]+=row
    voice[offset:offset+count]=cleaned
    return voice

if __name__=='__main__':
    recording=mono(Path(sys.argv[1]))
    voice=isolate(recording,mono('../AC6_music/music/36.mp3'))
    for i,(a,b) in enumerate(cuts):
        clip=voice[round(a*rate):round(b*rate)]
        filters=('highpass=f=82,lowpass=f=11000,volume=15,alimiter=limit=0.9:level=false,'
                 f'afade=t=in:d=0.008,afade=t=out:st={b-a-.055:.3f}:d=0.05')
        sp.run([ff,'-nostdin','-loglevel','error','-y','-f','f32le','-ar',str(rate),'-ac','1',
                '-i','-','-af',filters,'-ar','44100','-map_metadata','-1','-c:a','libmp3lame',
                '-b:a','96k','-write_xing','0','-id3v2_version','0',str(out/f'report{i}.mp3')],
                input=clip.astype('<f4').tobytes(),check=True)
        print(i,round(b-a,2),round(np.std(clip)*15,4))
