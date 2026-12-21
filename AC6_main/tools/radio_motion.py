"""Crop the live radio windows. Arguments: 02-04-13.mp4 02-39-00.mp4."""
from pathlib import Path
import sys
import tempfile
from radio_media import out, run

# Full-height windows only. The HUD performs the opening/closing transition.
# Lengths are in 20 fps frames.
takes = {
    "awacs": (2,71.90,68), "bank": (1,479.55,58), "command": (1,388.35,140),
    "wing": (1,110.42,56), "promise": (1,483.80,70),
    "special": (2,34.85,52), "wind": (2,28.40,86),
    "av": (2,79.45,62), "fleet": (2,42.65,82),
}

if __name__ == "__main__":
    dest = out / "motion"
    dest.mkdir(exist_ok=True)
    for key,(source,start,n) in takes.items():
        # Give the entire take a shared palette to avoid flicker between frames.
        # Separate passes avoid the 64-frame split queue of Forts' FFmpeg.
        capture=["-ss",str(start),"-t",str(n/20),"-i",sys.argv[source]]
        # Discard the recording's compressed border and game pixels bleeding
        # into it. Build an opaque, stationary bezel in RGB at the original size.
        crop=("crop=304:208:1474:54,fps=20,format=rgb24,"
              "pad=312:216:4:4:color=0x214A3C,pad=316:220:2:2:color=0x83E3A9")
        with tempfile.TemporaryDirectory() as tmp:
            palette=Path(tmp)/"colors.png"
            run(*capture,"-vf",crop+",palettegen=max_colors=192:reserve_transparent=0",
                "-frames:v","1",palette)
            run(*capture,"-i",palette,"-an","-filter_complex",
                "[0:v]"+crop+"[v];[v][1:v]paletteuse=dither=none",
                "-frames:v",str(n),"-start_number","1",dest/(key+"%d.png"))
        assert all((dest/f"{key}{j}.png").exists() for j in range(1,n+1))
        print(key,n)
