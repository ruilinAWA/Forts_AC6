"""Extract player weapon sounds from 2026-12-22 02-39-00.mp4, at 48 kHz."""
from pathlib import Path
import subprocess
import sys
import numpy as np
from radio_media import ff, measure

fs=48000
dest=Path("media/weapons")

def isolate(track,start,duration,offsets,low,high):
    # The repeated effects line up at these sample offsets. Reject components
    # that have unrelated phases (engine, wind, radio and other weapons).
    first=round(start*fs)
    length=round(duration*fs)
    x=np.stack([track[first+i:first+i+length] for i in offsets])
    n,hop=2048,512
    win=np.hanning(n)
    blocks=np.lib.stride_tricks.sliding_window_view(
        np.pad(x,((0,0),(n,n))),n,axis=1)[:,::hop]
    X=np.fft.rfft(blocks*win)
    amp=np.abs(X)
    X*=np.minimum(1,1.65*np.median(amp,axis=0)/(amp+1e-12))
    mean=X.mean(0)
    def smooth(y):
        p=np.pad(y,1,mode="edge")
        return (4*y+p[1:-1,2:]+p[1:-1,:-2]+p[2:,1:-1]+p[:-2,1:-1])/8
    ratio=smooth(abs(mean)**2)/(smooth(np.mean(abs(X)**2,axis=0))+1e-16)
    coherence=(len(x)*ratio-1)/(len(x)-1)
    mask=smooth(np.clip((coherence-.04)*1.8,.008,1))
    f=np.fft.rfftfreq(n,1/fs)
    mask*=np.clip((f-low)/65,0,1)*np.clip((high-f)/1100,0,1)
    result=np.zeros(length+n*2)
    for i,block in enumerate(np.fft.irfft(mean*mask)):
        result[i*hop:i*hop+n]+=block*win
    return result[n:n+length]

def sustain(x,period,count):
    # Retain the onset, joining identical phases of the recorded steady sound.
    overlap=2400
    b=x[-period-overlap:].copy()
    w=np.sin(np.linspace(0,np.pi/2,overlap))**2
    b[:overlap]=w*b[:overlap]+(1-w)*b[-overlap:]
    return np.concatenate([x[:-overlap],np.tile(b[:period],count),b[-overlap:]])

def lock_tone(track):
    # The red MSSL diamond at 2.8 s and 78 s coincides with this tone.
    # Retain the original modulation and upper partials, without gun harmonics.
    n=42771
    start=round(3.74*fs)
    x=np.mean([track[start+i:start+i+n] for i in (0,-n,3604736,3604736-n)],axis=0)
    spectrum=np.fft.rfft(x)
    f=np.fft.rfftfreq(n,1/fs)
    weight=np.zeros_like(f)
    for center,half in [(2304,145),(8722,145)]:
        weight+=np.clip((half+34-abs(f-center))/34,0,1)
    floor=np.median(abs(spectrum[(f>2090)&(f<2520)]))
    spectrum*=weight*np.clip(1-floor/(abs(spectrum)+1e-12),0,1)
    return np.tile(np.fft.irfft(spectrum,n),5)

def render(key,x,level):
    x=x.copy()
    for y,n in ((x,240),(x[::-1],2400)):
        y[:n]*=np.sin(np.linspace(0,np.pi/2,n))**2
    x*=.7/max(abs(x))
    file=dest/f"{key}.mp3"
    gain=0
    for _ in range(3):
        subprocess.run([ff,"-nostdin","-y","-v","error","-f","f32le","-ac","1","-ar",str(fs),
            "-i","pipe:0","-af",f"volume={gain}dB,alimiter=limit=0.70:level=false:attack=3:release=60",
            "-ac","2","-b:a","160k","-map_metadata","-1","-id3v2_version","0",file],
            input=x.astype("<f4").tobytes(),check=True)
        loud,peak=measure("-i",file)
        if abs(loud-level)<.4: break
        gain+=level-loud
    assert abs(loud-level)<.8 and peak<-1,(key,loud,peak)
    print(key,round(len(x)/fs,3),"s",loud,"LUFS",peak,"dBTP")

if __name__=="__main__":
    dest.mkdir(exist_ok=True)
    raw=subprocess.check_output([ff,"-nostdin","-v","error","-i",sys.argv[1],"-vn",
        "-ac","2","-ar",str(fs),"-f","f32le","-"])
    x=np.frombuffer(raw,"<f4").reshape(-1,2).mean(1)
    assert 100<len(x)/fs<101, "Expected the 02-39-00 capture"
    gun=isolate(x,2.075,1.425,[0,233728,390400,751872,996864,3996928],60,8800)
    # Compress the spin-up slightly so short taps are audible at 8 shots/s.
    gun=gun[round(.058*fs):]
    render("gun",sustain(gun,31416,6),-17)
    render("lock",lock_tone(x),-27)
    render("mssl",isolate(x,24.77,.66,[0,19200,203008,242944,411136,457472,2996480,3011072],65,9400),-14.5)
    render("xma4",isolate(x,38.15,.78,[0,80128,156672,240128,512000,593664,668672,742400],55,10800),-15)
