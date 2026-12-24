"""Build Mission 02 extra radio and debrief. Pass the 07-26-32, 09-28-18
and 06-20-48 recordings in that order. No separate runtime audio dependency.
"""
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np
import radio_media as radio

rate = 48000
# Four spoken sentences share the three cards shown in the results screen.
report = [(238.39,245.10), (245.27,250.30), (250.40,252.58)]


def cut(path, start, end):
    raw = subprocess.check_output([radio.ff, "-loglevel", "error", "-nostdin",
        "-i", path, "-vn", "-ac", "1", "-ar", str(rate), "-f", "f32le",
        "-ss", str(start), "-t", str(round(end-start, 6)), "-"])
    return np.frombuffer(raw, dtype="<f4").astype(float)


def cancel(mix, reference, offset, minimum):
    # Align within one audio block, then match each recorded playback gain.
    n = len(mix)
    start = round(offset*rate)
    probe = reference[start-24:start+n+24]
    assert len(probe)==n+48
    best = np.argmax(np.correlate(probe, mix))
    matched = probe[best:best+n]
    if np.corrcoef(mix, matched)[0,1] < minimum:
        raise ValueError("Unexpected recording or edit. Check the dialogue alignment.")
    return mix-matched*((mix @ matched)/(matched @ matched))


def build(src):
    radio.build(None, only_extra=True, vitoze=True)
    for i,(a,b) in enumerate(report):
        radio.export(src["C"], "vreport"+str(i), a, round(b-a,3), Path("media/finale"))

    # Use the other takes of the same overlapping speech. The cleaned
    # enemy order in B is itself the interfering voice in C.
    pilots = cancel(cut(src["B"],210.29,213.80), cut(src["C"],154.30,158.0), .07208, .55)
    clean = {
        "vpilots": pilots,
        "vfind": cancel(cut(src["C"],67.70,70.61), np.pad(pilots,(0,2*rate)), 2.0639, .12),
        "vcapital": cancel(cut(src["C"],133.54,142.66), cut(src["A"],143.70,153.1), .097, .15),
    }
    with tempfile.TemporaryDirectory() as tmp:
        stem = Path(tmp)/"isolated.wav"
        for block in Path("tools/vitoze_extra.txt").read_text("utf8").strip().split("\n\n"):
            origin,name,start,end = block.splitlines()[0].split()
            duration = round(float(end)-float(start),3)
            if name not in clean:
                radio.export(src[origin], name, float(start), duration)
                continue
            data = clean[name]
            assert abs(len(data)-round(duration*rate))<2
            with wave.open(str(stem),"wb") as wav:
                wav.setparams((1,2,rate,0,"NONE","not compressed"))
                wav.writeframes((data.clip(-1,1)*32767).astype("<i2").tobytes())
            radio.export(stem, name, 0, duration)


if __name__ == "__main__":
    if len(sys.argv)!=4:
        raise SystemExit("Expected the three Mission 02 recordings in chronological order")
    build(dict(zip("ABC",map(Path,sys.argv[1:]))))
