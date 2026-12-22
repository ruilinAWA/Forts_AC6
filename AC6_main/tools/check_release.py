"""Check the actual release under a numeric workshop path, without uploading."""
from pathlib import Path
from PIL import Image
import os
import re
source=Path.cwd()
pack=source.parent/'.build/AC6_main'
music=source.parent/'AC6_music'
assert (music/'catalog.lua').exists()
os.chdir(pack)
entry = Path("script.lua").read_text(encoding="utf-8")
modules = set(re.findall(r'dofile\(path\.\."/([^"]+\.lua)"\)', entry))
assert modules and all(p.startswith("scripts/") and Path(p).is_file() for p in modules)
assert modules == {p.as_posix() for p in Path("scripts").glob("*.lua")}
assert not ({p.name for p in Path(".").glob("*.lua")} -
            {"script.lua","mod.lua","displayname.lua","itemversion.lua","publishedfileid.lua"})
print(len(modules),"nested modules found, root entries preserved")
assert not (pack/'media/menu/m01/departure.ogv').exists()
for sound in ('select','confirm','back','garuda','reveal'):
    file = Path('media/menu') / (sound + '.mp3')
    assert file.stat().st_size > 4096 and file.read_bytes() == (source / file).read_bytes()
with Image.open('preview.jpg') as im:
    assert im.width*9==im.height*16 and im.format=='JPEG'
    im.verify()
prefix=(source.parent/'9999999999').as_posix()
base=(source/'tools/check.py').read_text().split("tex={}")[0]
base=base.replace("path='.'","path='"+prefix+"'").replace('    if s:sub(1,5)=="mods/" then return raw("../"..s:sub(6)) end',"""
    if s:sub(1,#path+1)==path.."/" then return raw(s:sub(#path+2)) end
    if s:find("/3858208257/") then return raw((s:gsub("/3858208257/", "/AC6_music/"))) end
    if s:find("^mods/") then error("virtual path unavailable") end
""")
exec(base)
lua.execute('Sprites={} dofile(path.."/db/sprites.lua")')
assert g.Sprites[1].Name == g.AC6FlightSpriteName
for state in g.Sprites[1].States.values():
    uri=state.Frames[1].texture
    assert uri.startswith(prefix+'/') and (pack/uri[len(prefix)+1:]).is_file(),uri
lua.execute("""
data={}
function GetGameMode() return 'Multiplayer' end
function GetLocalClientIndex() return 0 end
function GetLocalTeamId() return 101 end
function StartMusic(f) bgm=f return 1 end
function Log(x) if x:find("lua:") then error(x) end end
function SendScriptEvent(name,params,file,self)
    assert(file=="mods/9999999999/script.lua" and self)
    local args={}
    for v in params:gmatch("%d+") do table.insert(args,tonumber(v)) end
    _G[name](unpack(args))
end
OnRestart() run(2) Update(0) OnUpdate(0,.5)
assert(data.ac6Flight.pilots[0] and locked)
function atlas()
    for i=1,40 do
        local k,v=debug.getupvalue(AC6Draw.sprite,i)
        if k=="images" then return v end
    end
end
""")
assert Path(g.bgm.replace("/3858208257/", "/AC6_music/")).resolve()==(music/'music/1.mp3').resolve(),g.bgm
atlas=g.atlas()
assert atlas and len(atlas)>500
for i,uri in atlas.items():
    assert uri.startswith(prefix+'/') and (pack/uri[len(prefix)+1:]).exists(),(i,uri)
for png in Path("media").rglob("*.png"):
    assert not (pack/'media/menu/m01/departure.ogv').exists()
for sound in ('select','confirm','back','garuda','reveal'):
    file = Path('media/menu') / (sound + '.mp3')
    assert file.stat().st_size > 4096 and file.read_bytes() == (source / file).read_bytes()
with Image.open(png) as im: im.verify()
print("Numeric event route, sibling Steam music package, cover and PNG integrity passed;",len(atlas),"texture bindings resolved")
