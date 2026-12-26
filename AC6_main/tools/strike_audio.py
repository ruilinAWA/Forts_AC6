"""Build single-shot RCL and release-rack effects. Pass 2026-12-24 10-42-15.mp4."""
import sys
import subprocess
import numpy as np
from weapon_media import fs, ff, isolate, render


def rocket(capture):
    # Sample-aligned plumes across different passes; the radio and engine
    # have unrelated phase. Play just one impulse at each rail, not a loop.
    raw=subprocess.check_output([ff,"-nostdin","-v","error","-i",capture,"-vn",
        "-ac","1","-ar",str(fs),"-f","f32le","-"])
    samples=np.frombuffer(raw,"<f4")
    offsets=[0,643072,9886464,10443264,9600000,1425664,9915392,10499584,
             9942784,27392,47872,96000,10518784,9924864,36864,651264,
             9894656,9579264,9588992,9638400,10481664,76800,10462464,
             84992,9904384,9667072,10470656,10489856]
    return isolate(samples,180.052,.43,offsets,55,10100)


def shackle():
    # The bomb pass has heavy voice bleed. A dry latch and a short
    # wind transient give the player a clean, non-propulsive release cue.
    t=np.arange(round(.48*fs))/fs
    rng=np.random.default_rng(16)
    def noise(cutoff):
        sound=np.fft.rfft(rng.normal(size=len(t)))
        sound/=1+(np.fft.rfftfreq(len(t),1/fs)/cutoff)**4
        out=np.fft.irfft(sound)
        return out/out.std()
    x=.16*noise(750)*(1-np.exp(-t*60))*np.exp(-t*11)
    for start,level in ((.009,1.),(.061,.68)):
        q=np.maximum(0,t-start)
        x+=level*(1-np.exp(-q*1800))*(noise(5700)*.24*np.exp(-q*140)
           +noise(370)*.47*np.exp(-q*39)+.18*np.sin(2*np.pi*1187*q)*np.exp(-q*61)
           +.36*np.sin(2*np.pi*q*(160-322*q))*np.exp(-q*38))
    return np.tanh(2.5*x)


if __name__=="__main__":
    render("rcl",rocket(sys.argv[1]),-17.5)
    render("ugb",shackle(),-18.5)
