"""Extract two interface sounds from a local Sipli recording.
Run from AC6_main. Only the short, filtered MP3s belong in the mod.
"""
import os
from pathlib import Path
import subprocess
import sys
import numpy as np

rate = 48000
ff = os.getenv("FFMPEG", "ffmpeg")


def audio(source, start, seconds):
    # Retain a quiet lead-in for measuring the engine floor.
    raw = subprocess.check_output([ff, "-nostdin", "-v", "error", "-ss", str(start),
        "-i", str(source), "-t", str(seconds), "-map", "0:a:0", "-vn",
        "-ac", "1", "-ar", str(rate), "-f", "f32le", "-"])
    a = np.frombuffer(raw, dtype="<f4")
    if len(a) < round(rate*seconds)-5:
        raise ValueError("The selected video ends before the cue")
    return a.astype("f8")


def extract(source, start, length, clear):
    lead = .24
    a = audio(source, start-lead, lead+length+.08)
    # Subtract the stationary background in each band, keeping the recorded
    # phase and attack. The clear chime overlaps a bass-heavy battlefield blast.
    size, hop = 2048, 256
    frames = np.lib.stride_tricks.sliding_window_view(a, size)[::hop]
    window = np.hanning(size)
    f = np.fft.rfftfreq(size, 1/rate)
    t = (np.arange(len(frames))*hop+size/2)/rate-lead
    z = np.fft.rfft(window*frames)
    power = abs(z)**2
    bg = np.mean(power[t<-.045], axis=0)
    floor = np.convolve(bg, [0.2,0.6,0.2], mode="same")
    mask = power / (power + 3*floor + 1e-13)
    if clear:
        # Only the recorded metal hit. A broad attack gives way to the
        # ringing partials before the overlapping rumble and rush of air.
        eq = np.interp(f,[0,640,950,1330,1950,3200,4750,5700,9400,12500],
                        [0,0,.65,1,.66,.94,.88,.26,.12,0])
        bands = np.interp(f,[0,930,1020,1065,1130,1320,1390,1460,1530,2730,2820,
                           2910,2990,4160,4250,4360,4470,6000],
                          [0,0,.64,.64,0,0,1,1,0,0,1,1,0,0,.86,.86,0,0])
        attack = np.clip((.075-t[:,None])/.043,0,1)
        mask *= attack + (1-attack)*bands
    else:
        eq = np.interp(f,[0,2100,3100,4550,5200,6700,12500,15100],[0,0,.85,1,.32,.83,.6,0])
    out = np.zeros_like(a)
    for i, frame in enumerate(np.fft.irfft(z*mask*eq)):
        out[i*hop:i*hop+size] += frame*window
    out = out[round(lead*rate):round((lead+length)*rate)]
    times = np.arange(len(out))/rate
    out *= np.clip(times/.005,0,1)*np.clip((length-times)/(.145 if clear else .018),0,1)
    if clear:
        out *= np.exp(-np.maximum(times-.056,0)/.39)
    peak = np.max(abs(out))
    if peak < 1e-5:
        raise ValueError("No cue found in source")
    rms = np.sqrt((out[:round(.32*rate)]**2).mean())
    return out*min(.76/peak, 10**((-17 if clear else -23)/20)/rms)


def build(source, dest):
    dest.mkdir(parents=True, exist_ok=True)
    for key, start, length in [("update",474.818,.384), ("mission_clear",547.746,.700)]:
        a = extract(source, start, length, key=="mission_clear")
        file = dest/(key+".mp3")
        subprocess.run([ff,"-nostdin","-v","error","-y","-f","f32le","-ar",str(rate),
            "-ac","1","-i","-","-b:a","128k",str(file)],input=a.astype("<f4").tobytes(),check=True)
        print(file, f"{len(a)/rate:.3f}s peak {20*np.log10(np.max(abs(a))):.1f} dBFS")


if __name__=="__main__":
    if len(sys.argv)!=2:
        raise SystemExit("Usage: python tools/sipli_audio.py <Sipli recording.mp4>")
    build(Path(sys.argv[1]),Path(os.environ.get("AC6_FINALE_OUT","media/finale")))
