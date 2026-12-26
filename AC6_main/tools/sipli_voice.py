"""Isolate the dialogue in the 2026-12-26 05-41-54 Sipli recording.
From AC6 run python tools/radio_media.py --sipli-flight <recording.mp4>.
Keep the earlier 2026-12-24 10-42-15 flight next to the new capture.
The MP3s use the same loudness and peak limits as the other missions.
"""
from pathlib import Path
import os
import subprocess
import tempfile
import wave

import numpy as np


RATE = 48000


def speech(x):
    # The first half has a quiet score under the mono voice channel.
    # Gate sustained low-level bins and leave the speech onsets intact.
    size, step = 1536, 384
    window = np.hanning(size)
    freq = np.fft.rfftfreq(size, 1/RATE)
    band = np.interp(freq, [0, 210, 340, 465, 4800, 6500], [0, 0, .46, 1, 1, 0])
    samples = np.pad(x, size)
    frames = np.lib.stride_tricks.sliding_window_view(samples, size)[::step]
    z = np.fft.rfft(window*frames)
    power = abs(z)**2
    # Reject residual music even in gaps between words. The radio signal
    # in this particular capture peaks around -30 dBFS before normalization.
    floor = np.minimum(np.quantile(power,.19,axis=0),.008)
    mask = power/(power+4*floor + .0016)
    envelope = np.clip((np.sqrt((power*band).sum(axis=1))-.5)/1.8,0,1)
    mask *= np.convolve(envelope,[.12,.22,.32,.22,.12],"same")[:,None]
    out = np.zeros_like(samples)
    for i,frame in enumerate(np.fft.irfft(z*band*mask)):
        out[i*step:i*step+size] += window*frame/1.5
    return out[size:-size]


def split_overlap(x,y):
    # Only the shared line has coherent phase in both recordings. Use
    # that to estimate the overlapping speaker from the cleaner take.
    size,hop=1536,384
    window=np.hanning(size)
    def stft(a):
        frames=np.lib.stride_tricks.sliding_window_view(np.pad(a,size),size)[::hop]
        return np.fft.rfft(window*frames)
    v,r=stft(x),stft(y)
    def smooth(a):
        t=np.pad(a,((1,1),(1,1)))
        return (t[:-2,1:-1]+t[2:,1:-1]+t[1:-1,2:]+t[1:-1,:-2]+a*4)/8
    cross=smooth((v*r.conj()).real)
    power=smooth(abs(v)**2)
    gain=np.clip(cross*.32/(power+.001),0,1)
    phase=cross/np.sqrt(power*smooth(abs(r)**2)+1e-7)
    mask=np.clip((phase-.11)/.68,0,1)*gain
    out=np.zeros(len(x)+size*2)
    for i,frame in enumerate(np.fft.irfft(v*mask)):
        out[i*hop:i*hop+size]+=window*frame/1.5
    return out[size:-size]


def separate_calls(a,reference,ff):
    clean={}
    # Start in the new footage, reference seek and sample-accurate lag
    # measured independently at 48 kHz (the recordings have different cuts).
    for new,old,lag,start,end,common,other in (
        (88,183,48000-27321,94.34,95.08,"spID","spStubborn"),
        (154,344,48000-38713,157.10,157.43,"spQuoxCharge","spResist"),
    ):
        raw=subprocess.check_output([ff,"-nostdin","-v","error","-ss",str(old),
            "-i",reference,"-t","10","-map","0:a:0","-ac","1","-ar",str(RATE),"-f","f32le","-"])
        x=a[new*RATE:(new+9)*RATE].astype(float)
        y=np.frombuffer(raw,"<f4")[lag:lag+len(x)]
        if np.corrcoef(x,y)[0,1]<.1:
            raise ValueError("Check the two Sipli captures and their audio alignment")
        same=split_overlap(x,y)
        t=np.arange(len(x))/RATE+new
        fade=np.clip(np.minimum(t-start,end-t)/.025,0,1)
        clean[common]=(new*RATE,x+(same-x)*fade)
        clean[other]=(new*RATE,x-same*fade)
    return clean


def finish_call(a):
    # The recording pauses mid-word. Remove the repeated background call
    # using the earlier isolated occurrence, then join the two speech tails.
    def cut(start,end):
        return a[round(start*RATE):round(end*RATE)].copy().astype(float)
    first = cut(307.33,308.504)
    ref = cut(303.298,304.472)
    first -= ref
    last = cut(316.312,318.358)
    n = round(.004*RATE)
    first[-n:] *= np.linspace(1,0,n)
    last[:n] *= np.linspace(0,1,n)
    return np.concatenate([speech(first),last])


def isolate(source,export):
    ff = os.environ.get("FFMPEG", "ffmpeg")
    blocks = Path("tools/sipli_flight.txt").read_text("utf8").strip().split("\n\n")
    with tempfile.TemporaryDirectory() as work:
        raw = Path(work)/"flight.pcm"
        subprocess.run([ff,"-nostdin","-v","error","-i",source,"-map","0:a:0",
                        "-ac","1","-ar",str(RATE),"-f","f32le",raw],check=True)
        a = np.memmap(raw,dtype="<f4",mode="r")
        try:
            shared=separate_calls(a,source.with_name("2026-12-24 10-42-15.mp4"),ff)
            for block in blocks:
                name,begin,end = block.splitlines()[0].split()
                start,stop = float(begin),float(end)
                if name in shared:
                    offset,data = shared[name]
                    x = data[round(start*RATE)-offset:round(stop*RATE)-offset]
                else:
                    x = a[round(start*RATE):round(stop*RATE)].astype(float)
                if name=="spTankFinish":
                    x = finish_call(a)
                elif start<310:
                    x = speech(x)
                assert len(x)==round((stop-start)*RATE) and np.max(abs(x))>.002, name
                wav = Path(work)/"line.wav"
                with wave.open(str(wav),"wb") as dst:
                    dst.setparams((1,2,RATE,0,"NONE","not compressed"))
                    dst.writeframes((x*26000/np.max(abs(x))).astype("<i2").tobytes())
                export(wav,name,0,round(stop-start,3))
        finally:
            del a
