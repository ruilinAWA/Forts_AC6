"""Silent AC6 tests from mod root. Optionally pass the local source folder."""
from pathlib import Path
import json
import subprocess
import sys
from build_music import tracks, packets, ffmpeg

pack=Path('../AC6_music')
files=list((pack/'music').glob('*'))
assert not (pack/'script.lua').exists()
assert len(files)==len(tracks)==43
runtime_only='--runtime-only' in sys.argv
if not runtime_only:
    readme=(pack/'README.md').read_text('utf8')
    metadata=json.loads(readme.split('~~~json\n')[1].split('\n~~~')[0])
    assert all('APIC' not in record for record in metadata.values())
# The published passive pack can also be selected directly in the lobby.
if (pack/'publishedfileid.lua').exists():
    assert 'PublishedFileId = "3858208257"' in (pack/'publishedfileid.lua').read_text('utf8')
assert 'Include = {"3858208257","3861990452"}' in Path('mod.lua').read_text('utf8')
for i,(key,title) in enumerate(tracks.items(),1):
    path=pack/'music'/f'{i}.mp3'
    raw=path.read_bytes()
    assert raw[:1]==b'\xff' and raw[-128:-125]!=b'TAG'
    if not runtime_only: assert title+'.mp3' in metadata and f'| {i}.mp3 |' in readme
    assert f'["{key}"] = "music/{i}.mp3"' in (pack/'catalog.lua').read_text('utf8')
    decoded=subprocess.run([str(ffmpeg),'-nostdin','-v','error','-i',str(path),'-f','null','-'],
                           capture_output=True,check=True)
    assert not decoded.stderr,(path,decoded.stderr[:120])
    if not runtime_only and len(sys.argv)>1 and key!='15B':
        if key=='15A':
            raw+=(pack/'music'/'22.mp3').read_bytes()
        assert raw==packets(Path(sys.argv[1])/(title+'.mp3')),key
print("43 MP3s decoded and catalog verified.", "Runtime only." if runtime_only else "README and tag checks passed.")

exec(Path('tools/check.py').read_text().split('tex={}')[0])
lua.execute("""
local calls,disabled,stops=0,0,0
local current
function Log() end
function FileExists(path) return path:match("^mods/AC6_music/music/%d+%.mp3$")~=nil end
function DisableMusic() disabled=disabled+1 end
function StartMusic(file,loop,random)
    assert(not current and random==false)
    current=file
    calls=calls+1
    return calls
end
function StopStream(id)
    assert(current and id==calls)
    current=nil
    stops=stops+1
    OnStreamComplete(id,false)
end
local first="mods/AC6_music/music/1.mp3"
Load(true) run(3)
assert(calls==1 and current==first and disabled==1)
for _,k in ipairs({"v","c","r","m","x","f","f"}) do
    OnKey(k,true) run(1) OnKey(k,false) run(1)
end
assert(calls==1 and stops==0)
OnStreamComplete(9999,false)
OnStreamComplete(1,true)
assert(calls==1)
assert(AC6Music.play("01A") and calls==1)
assert(not AC6Music.play("UNKNOWN") and current==first)
assert(AC6Music.play("01B") and current=="mods/AC6_music/music/2.mp3")
current=nil OnStreamComplete(2,false)
assert(current=="mods/AC6_music/music/2.mp3" and calls==3)
AC6Music.play("RESULT",false)
current=nil OnStreamComplete(4,false)
assert(not current and calls==4)
OnRestart() assert(current==first)
OnGameResult(1) assert(not current)
OnRestart() assert(current==first)
OnExit() assert(not current)
function InReplay() return true end
Load(true) assert(not current)
function InReplay() return false end
StartMusic=nil
function StartStream(file,volume)
    assert(math.abs(volume-.70)<1e-6 and not current)
    current=file calls=calls+1
    return calls
end
Load(true) assert(current==first)
Cleanup() assert(not current)
function FileExists() return false end
Load(true) run(1)
assert(not current and active('hud_simple'))
print("01A, switches, completion, restart, result, replay, fallback and cleanup passed")
""")
