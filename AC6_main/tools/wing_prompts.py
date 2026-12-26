"""Cut the three wingman prompts from the supplied 2026-12-26 hangar recording."""
from pathlib import Path
from tempfile import TemporaryDirectory
import sys

from radio_media import measure, run


def build(source):
    dest = Path("media/menu")
    target, _ = measure("-i", dest/"garuda.mp3")
    with TemporaryDirectory() as folder:
        temp = Path(folder)/"speech.wav"
        for name, start, end in (
            ("wingplane", 22.04, 24.15),
            ("wingweapon", 25.035, 26.16),
            ("wingready", 26.74, 28.67),
        ):
            length = end - start
            run("-ss", str(start), "-t", str(length), "-i", source, "-vn",
                "-af", "highpass=f=125,highpass=f=90,"
                f"afade=t=in:d=0.018,afade=t=out:st={length-.055}:d=0.055",
                "-ar", "48000", "-ac", "1", "-c:a", "pcm_s24le", temp)
            level, _ = measure("-i", temp)
            output = dest/(name+".mp3")
            # FFmpeg duplicates mono to stereo with a -3 dB pan law.
            run("-i", temp, "-af", f"volume={target-level}dB,alimiter=limit=0.78:level=0",
                "-ac", "2", "-b:a", "128k", "-map_metadata", "-1", "-id3v2_version", "0", output)
            level, peak = measure("-i", output)
            print(name, level, "LUFS", peak, "dBTP")
            assert abs(target-level) < .65 and peak <= -2


if __name__ == "__main__":
    build(Path(sys.argv[1]))
