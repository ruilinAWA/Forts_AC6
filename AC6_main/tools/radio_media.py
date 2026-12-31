"""Build mission radio from local recordings. Run from AC6_main with python tools/radio_media.py recording.mp4"""
from pathlib import Path
from functools import lru_cache
import os
import re
import subprocess
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

out = Path("media/radio")
ff = os.environ.get("FFMPEG", "ffmpeg")
speakers = {
    "atc": ("Emmerian 基地空中管制员", "Emmerian Base Control", "Диспетчер авиабазы Эммерии"),
    "khesed": ("Khesed 指挥官", "Khesed Commander", "Командующий Хеседа"),
    "station": ("Emmerian 雷达站人员", "Emmerian Radar Station", "РЛС Эммерии"),
    "redbase": ("Estovakian 基地指挥官", "Estovakian Base Commander", "Командир базы Эстовакии"),
    "warlock": ("Warlock 独立营 营长", "Warlock Battalion", "Командир батальона Warlock"),
    "steel": ("Steel Gunners",)*3, "yellow": ("Yellow Jacket",)*3,
    "bird": ("Bird Eater",)*3, "saker": ("Saker",)*3,
    "quox": ("Quox 装甲营", "Quox Armored Battalion", "Бронебатальон Quox"),
    "serac": ("Serac",)*3,
    "quoxGround": ("Quox Armored 地面部队","Quox Armored Forces","Наземные силы Quox"),
    "ground": ("Estovakian 地面部队", "Estovakian Ground Forces", "Наземные силы Эстовакии"),
    "lanner": ("Lanner",)*3, "blizzard": ("Blizzard",)*3,
    "forces": ("Emmerian 部队", "Emmerian Forces", "Силы Эммерии"),
    "enemy": ("Estovakian 部队", "Estovakian Forces", "Силы Эстовакии"),
    "tanks": ("Emmerian 坦克营", "Emmerian Tank Battalion", "Танковый батальон Эммерии"),
    "unknown": ("未知", "Unknown", "Неизвестный"),
    "awacs": ("AWACS",)*3, "wing": ("Garuda 2",)*3,
    "wind": ("Windhover",)*3, "av": ("Avalanche",)*3,
    "fleet": ("Emmerian 舰队", "Emmerian Navy", "Флот Эммерии"),
    "army": ("Emmerian 地面部队", "Emmerian Army", "Армия Эммерии"),
    "air": ("Emmerian 空军", "Emmerian Air Force", "ВВС Эммерии"),
    "dj": ("Gracemeria 电台", "Gracemeria Radio", "Радио Грейсмерии"),
    "police": ("警察", "Police", "Полиция"),
    "toscha": ("Toscha",)*3, "voy": ("Voychek",)*3, "two": ("Strigon 2",)*3,
}

def run(*args):
    r = subprocess.run([ff, "-nostdin", "-hide_banner", "-nostats", "-y", *args],
                       stderr=subprocess.PIPE)
    log = r.stderr.decode("utf8", errors="replace")
    if r.returncode:
        raise RuntimeError(log)
    return log

def measure(*args):
    log = run(*args, "-af", "ebur128=peak=true", "-f", "null", "-")
    return tuple(float(re.findall(key + r":\s+(-?[\d.]+)", log)[-1]) for key in ("I", "Peak"))

def export(source, name, start, duration, directory=out, mixed=False):
    dest = directory / (name + ".mp3")
    args = ["-ss", str(start), "-t", str(duration), "-i", source, "-vn"]
    if mixed:
        # The first capture includes the aircraft engine. Keep the radio
        # band and measure again after filtering, before limiting the peaks.
        import tempfile
        with tempfile.TemporaryDirectory() as temp:
            voice = Path(temp)/"voice.wav"
            run(*args, "-af", "highpass=f=400,highpass=f=310,lowpass=f=4000",
                "-ac", "1", "-ar", "48000", "-c:a", "pcm_s24le", voice)
            return export(voice, name, 0, duration, directory)
    level, _ = measure(*args)
    # Measure the decoded stereo MP3 again, including codec overshoot.
    gain, limit = -16-level, 0.68
    tempo = speed(name)
    for attempt in range(4):
        filters = (f"volume={gain}dB,alimiter=limit={limit}:level=0:attack=3:release=65,"
                   f"afade=t=in:d=0.015,afade=t=out:st={duration-.035}:d=0.035")
        if tempo != 1:
            filters += f",atempo={tempo}"
        run(*args, "-af", filters, "-ar", "48000", "-ac", "2", "-b:a", "128k",
            "-map_metadata", "-1", "-id3v2_version", "0", dest)
        loudness, peak = measure("-i", dest)
        if abs(loudness+16) <= .5 and peak <= -2:
            print(f"{name:14s} {loudness:5.1f} LUFS  {peak:5.1f} dBTP")
            return
        gain += -16-loudness
        if peak > -2:
            limit *= 10**((-2.6-peak)/20)
    raise ValueError((name, loudness, peak))

@lru_cache(None)
def font(lang, size):
    return ImageFont.truetype("C:/Windows/Fonts/"+("msyh.ttc" if lang==0 else "segoeui.ttf"), size)

@lru_cache(None)
def bracket(mark, height):
    # Use the same double angle brackets for every locale, fitted to the
    # visible ink of the adjacent line rather than the font's em square.
    glyph = Image.new("L", (160,160))
    ImageDraw.Draw(glyph).text((80,80),mark,anchor="mm",font=font(0,128),fill=255)
    glyph = glyph.crop(glyph.getbbox())
    return glyph.resize((round(height*.55),height),Image.Resampling.LANCZOS)

def caption(name, speaker, lines):
    color = ("#83ffb0" if speaker == "wing" else "#ff898c" if speaker in ("enemy","ground","redbase","unknown","toscha","voy","two","strigon4","redradar","redunit","redtrain","redrotor")
             else "#ffef89" if speaker in ("dj","police") else "#83e9ff")
    for i, (lang, message) in enumerate(zip(("zh","en","ru"), lines)):
        im = Image.new("RGBA",(1152,140))
        d = ImageDraw.Draw(im)
        outline = "#081321"
        d.text((576,24),"–   "+speakers[speaker][i]+"   –",anchor="mm",
               font=font(i,30),fill=color,stroke_width=2,stroke_fill=outline)
        rows = message.split("/")
        assert len(rows)<=2
        size = 33
        while max(font(i,size).getlength(row) for row in rows)>1068:
            size -= 1
        assert size >= 26, (name, message)
        face = font(i,size)
        for j, row in enumerate(rows):
            left,top,_,_ = face.getbbox(row,anchor="lt")
            x0,y0,x1,y1 = face.getmask(row).getbbox()
            width,height = x1-x0,y1-y0
            x,y = (im.width-width)//2,65+40*j-height//2
            d.text((x-left-x0,y-top-y0),row,anchor="lt",font=face,fill="white",
                   stroke_width=2,stroke_fill=outline)
            for mark,show in (("《",j==0),("》",j==len(rows)-1)):
                if show:
                    mask = bracket(mark,height)
                    pos = x-12-mask.width if mark=="《" else x+width+12
                    border = Image.new("L",(mask.width+4,height+4))
                    border.paste(mask,(2,2))
                    d.bitmap((pos-2,y-2),border.filter(ImageFilter.MaxFilter(5)),fill=outline)
                    d.bitmap((pos,y),mask,fill=color)
        im.save(out/(lang+"_"+name+".png"), optimize=True)

def speed(name):
    # Both Warlock exchanges (including the teamwork line) must finish
    # within the existing 13.4 s regroup window.
    if name in ("spWarlockWon","spWarlockSplit"):
        return 1.08
    # Fit the complete exchange into the existing eight-second checkpoint hold.
    return 1.07 if name == "turning" else 1

def build(source, extra=None, only_extra=False, vitoze=False, sipli=False, flight=False):
    out.mkdir(exist_ok=True, parents=True)
    lua = ["-- Generated by tools/radio_media.py. Times in seconds from the start of each clip."]
    files = ("vitoze_lines.txt","vitoze_extra.txt") if vitoze else ("radio_lines.txt","radio_extra.txt")
    table = "vitoze_clips" if vitoze else "radio_clips"
    if sipli:
        files,table=("sipli_lines.txt","sipli_extra.txt","sipli_flight.txt"),"sipli_clips"
    append_clips=vitoze or sipli
    if not append_clips:
        lua.append("AC6RadioClips={")
    entries = [(p, filename, block) for p,filename in enumerate(files)
               for block in Path("tools",filename).read_text("utf8").strip().split("\n\n")]
    names = set()
    for supplement, filename, block in entries:
        header,*rows = block.splitlines()
        flight_line = filename=="sipli_flight.txt"
        if flight_line:
            recording = None  # Flight audio is isolated in sipli_voice.py.
        elif vitoze:
            origin, header = header.split(maxsplit=1)
            # Additional cuts include overlapping transmissions. The separate
            # tools/vitoze_voice.py pass removes crosstalk before encoding.
            recording = None if supplement else {"A":source, "B":extra}[origin]
        else:
            recording = extra if supplement else source
        name,begin,end = header.split()
        start = float(begin)
        duration = round(float(end)-start, 3)
        assert name not in names, (name, filename)
        names.add(name)
        if recording:
            export(recording,name,start,duration,mixed=bool(sipli and supplement))
        prefix = "AC6RadioClips." if append_clips else "    "
        lua.append(f"{prefix}{name}={{length={round(duration/speed(name),3)},")
        last = -1
        for j, row in enumerate(rows):
            stamp,zh,en,ru = row.split("|")
            at,who = stamp.split()
            t = round((float(at)-start)/speed(name),3)
            assert last<t<duration and (j or t==0), row
            last = t
            key = f"{name}{j+1}"
            if flight_line or (not flight and (supplement or not only_extra)):
                caption(key,who,(zh,en,ru))
            lua.append(f'        {{{t},"{key}","{who}"}},')
        lua.append("}" if append_clips else "    },")
    if not append_clips:
        lua.append("}")
    Path(f"scripts/{table}.lua").write_text("\n".join(lua+[""]),encoding="ascii")
    if source and not append_clips:
        for name,stamp in (("awacs",480),("wing",112)):
            run("-ss",str(stamp),"-i",source,"-frames:v","1","-vf","crop=316:220:1468:48",out/(name+".png"))

if __name__ == "__main__":
    if sys.argv[1]=="--sipli-flight":
        from sipli_voice import isolate
        if len(sys.argv)!=3:
            raise SystemExit("Use --sipli-flight 05-41-54.mp4")
        isolate(Path(sys.argv[2]), export)
        build(None,sipli=True,flight=True)
    elif sys.argv[1]=="--sipli":
        # 25 December voice bus, then 24 December flight and debrief.
        if len(sys.argv) not in (2,4):
            raise SystemExit("Use --sipli [04-24-22.mp4 10-42-15.mp4]")
        build(*(map(Path,sys.argv[2:]) if len(sys.argv)>2 else (None,None)),sipli=True)
        # The 24 December capture includes the uninterrupted five-line debrief.
        if len(sys.argv)>3:
            for i,(start,end) in enumerate(((482.05,485.80),(486.04,491.99),
                    (492.34,499.86),(500.14,504.15),(504.55,508.88))):
                export(Path(sys.argv[3]),"sreport"+str(i),start,round(end-start,3),Path("media/finale"))
    elif sys.argv[1]=="--vitoze":
        # A = 07-26-32, B = 09-28-18. Omit both paths to rebuild only the captions.
        if len(sys.argv) not in (2,4):
            raise SystemExit("Use --vitoze [recording-A.mp4 recording-B.mp4]")
        build(*(map(Path,sys.argv[2:]) if len(sys.argv)>2 else (None,None)),vitoze=True)
    elif sys.argv[1]=="--extra":
        build(None,Path(sys.argv[2]),only_extra=True)
    else:
        build(None if sys.argv[1]=="--text-only" else Path(sys.argv[1]),
              Path(sys.argv[2]) if len(sys.argv)>2 else None)
