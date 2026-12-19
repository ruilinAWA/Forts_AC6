"""Extract two player missile launch cues from the supplied 07-35-07 gameplay capture.
Run with the MP4 path. Requires NumPy and the Forts ffmpeg executable.
Only the repeated, aligned launch effects are exported.
"""
from pathlib import Path
import subprocess
import sys
import numpy as np

root=Path(__file__).resolve().parents[1]
import os
ff=os.environ.get('FFMPEG','ffmpeg')
fs=48000
audio=subprocess.check_output([str(ff),'-nostdin','-v','error','-i',sys.argv[1],
    '-vn','-t','74','-ac','2','-ar',str(fs),'-f','f32le','-'])
a=np.frombuffer(audio,dtype='<f4').reshape(-1,2)
if len(a)<73*fs:
    raise ValueError("Expected the 78 s gameplay capture")

def section(t,d):
    return a[round(t*fs):round(t*fs)+round(d*fs)]

# Sound events in this capture are aligned in 256-sample mixer blocks.
def chunks(t,d,samples):
    return np.array([section(t+i*256/fs,d).mean(1) for i in samples],dtype=np.float64)
xp=[0,431,951,1433,1919,2381,2869,3276,3758]
mp=[0,-463,363,962]


def isolate(t,d,shifts,lo=60,hi=11300,n=1536):
    x=chunks(t,d,shifts) if shifts else engine(t,d)
    hop=n//4
    size=x.shape[1]
    win=np.hanning(n)
    frames=np.lib.stride_tricks.sliding_window_view(np.pad(x,((0,0),(n,n))),n,axis=-1)[:,::hop]
    X=np.fft.rfft(frames*win)
    mag=np.abs(X)
    X*=np.minimum(1,1.6*np.median(mag,axis=0)/(mag+1e-9))
    mu=X.mean(0)
    def blur(y):
        q=np.pad(y,((1,1),(1,1)),mode='edge')
        return (q[:-2,1:-1]+q[2:,1:-1]+q[1:-1,2:]+q[1:-1,:-2]+4*y)/8
    power=blur(np.mean(abs(X)**2,axis=0))
    r=blur(abs(mu)**2)/(power+1e-10)
    coh=(len(X)*r-1)/(len(X)-1)
    f=np.fft.rfftfreq(n,1/fs)
    gain=np.clip((coh-.06)*1.5,.018,1)
    gain=blur(gain)*np.clip((f-lo)/60,0,1)*np.clip((hi-f)/1100,0,1)
    out=np.zeros(size+n*2)
    for i,frm in enumerate(np.fft.irfft(mu*gain)):
        out[i*hop:i*hop+n]+=frm*win
    return out[n:n+size]

def engine(t,d):
    # Compensate the Doppler drift between the three XMA4 flyaways.
    times=t+np.arange(round(fs*d))/fs
    mid=a.mean(1)
    points=[22.19,22.29,22.365,22.44,22.515,22.565,22.59,22.64,22.69]
    x=[mid[round(t*fs):round(t*fs)+len(times)]]
    for offset,delay in [
        (17.747,[.32,.25,.19,.13,.07,-.04,-.10,-.18,-.30]),
        (15.175,[.78,.65,.54,.38,.19,.04,-.06,-.24,-.45])]:
        idx=(times+offset+.001*np.interp(times,points,delay))*fs
        j=idx.astype(int)
        x.append(mid[j]+(idx-j)*(mid[j+1]-mid[j]))
    return np.array(x)

def xma4():
    launch=fade(isolate(19.557,.33,xp,75),.003,.116)
    jet=fade(isolate(22.192,.49,None,125,5300),.048,.11)
    # Preserve the release and ignition as distinct events.
    start=round(.29*fs)
    result=np.zeros(start+len(jet))
    result[:len(launch)]=launch
    result[start:]+=jet
    return result

def fade(x,attack=.005,release=.04):
    x=x.copy()
    for m,y in [(int(attack*fs),x),(int(release*fs),x[::-1])]:
        y[:m]*=np.sin(np.linspace(0,np.pi/2,m))**2
    return x*(.87/max(abs(x)))

def extract():
    return dict(mssl=fade(isolate(62.028,.62,mp,95,5950),.004,.115),
        xma4=xma4())

for name,samples in extract().items():
    output=root/'media'/('fx_'+name+'.mp3')
    subprocess.run([str(ff),'-nostdin','-v','error','-f','f32le','-ar',str(fs),
        '-ac','1','-i','pipe:0','-codec:a','libmp3lame','-b:a','128k',
        '-map_metadata','-1','-write_xing','0','-id3v2_version','0','-y',str(output)],
        input=samples.astype('<f4').tobytes(),check=True)
    print(output.name,round(len(samples)/fs,3),output.stat().st_size)
