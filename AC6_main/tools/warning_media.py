"""Isolate lock and inbound warnings from the 03-06-24 recording."""
from pathlib import Path
import subprocess
import sys
import numpy as np
from radio_media import ff, measure

RATE = 48000
DEST = Path("media/weapons")


def fold(track, start, count, period, bands):
    # Align repeated waveforms to sub-sample precision. Engine noise and
    # dialogue do not repeat at this interval, unlike the warning tones.
    offsets = round(start * RATE) + np.arange(count) * period
    n = round(period)
    blocks = np.stack([track[round(i):round(i)+n] for i in offsets])
    freq = np.fft.rfftfreq(n, 1/RATE)
    spec = np.fft.rfft(blocks)
    spec *= np.exp(2j*np.pi*(offsets - np.rint(offsets))[:, None]*freq/RATE)
    # Limit sporadic radio peaks before averaging the aligned cycles.
    mag = abs(spec)
    spec *= np.minimum(1, 1.65*np.median(mag, axis=0)/(mag+1e-12))
    mean = spec.mean(axis=0)
    coherence = abs(mean)**2 / (np.mean(abs(spec)**2, axis=0)+1e-20)
    mask = np.zeros_like(freq)
    for lo, hi in bands:
        mask = np.maximum(mask, np.clip(np.minimum(freq-lo, hi-freq)/60, 0, 1))
    mask *= np.clip((coherence-2/count)*7, 0, 1)
    return np.fft.irfft(mean*mask, n)


def render(name, cycle, target):
    samples = np.tile(cycle, round(6*RATE/len(cycle)))
    samples[:144] *= np.linspace(0, 1, 144)
    samples[-144:] *= np.linspace(1, 0, 144)
    samples *= .6/max(abs(samples))
    dest = DEST/(name+".mp3")
    gain = 0
    for _ in range(3):
        subprocess.run([ff, "-nostdin", "-y", "-v", "error", "-f", "f32le",
                        "-ar", str(RATE), "-ac", "1", "-i", "pipe:0",
                        "-af", f"volume={gain}dB", "-ac", "2", "-b:a", "160k",
                        "-map_metadata", "-1", "-id3v2_version", "0", dest],
                       input=samples.astype("<f4").tobytes(), check=True)
        level, peak = measure("-i", dest)
        if abs(level-target) < .4:
            break
        gain += target-level
    assert abs(level-target) < .6 and peak < -2, (name, level, peak)
    print(name, len(cycle)/RATE, level, peak)


def build(source):
    DEST.mkdir(exist_ok=True, parents=True)
    raw = subprocess.check_output([ff, "-nostdin", "-v", "error", "-i", source,
                                   "-vn", "-ar", str(RATE), "-ac", "2", "-f", "f32le", "-"])
    track = np.frombuffer(raw, "<f4").reshape(-1, 2).mean(axis=1)
    assert 59 < len(track)/RATE < 60, "Expected the 03-06-24 recording"
    # CAUTION is a continuous buzz. Stop before the first missile pulse.
    lock = fold(track, 45.24, 64, 1403, [(1100, 3350), (8450, 9220)])
    render("tracked", lock, -25)
    pulse = fold(track, 47.3, 48, 9447.62,
                 [(2130, 2480), (2880, 3260), (3650, 4030), (4420, 4790)])
    # Cut at the quietest 10 ms, keeping the complete original beep and
    # lengthening only its silence. Preserve perceived per-beep volume.
    gap = np.convolve(pulse**2, np.ones(480), "valid").argmin()+240
    pulse = np.roll(pulse, -gap)
    pulse[:192] *= np.linspace(0, 1, 192)
    pulse[-192:] *= np.linspace(1, 0, 192)
    for i, (delay, level) in enumerate([(0, -21), (.15, -23.5), (.35, -25.5)], 1):
        render(f"inbound{i}", np.pad(pulse, (0, round(delay*RATE))), level)


if __name__ == "__main__":
    build(Path(sys.argv[1]))
