"""Check the actual release under a numeric workshop path, without uploading."""
from pathlib import Path
from PIL import Image
import os
import re
import subprocess
source=Path.cwd()
pack=source.parent/'.build/AC6_main'
maps=pack.parent/'AC6_map'
map_source=source.parent/'AC6_map'
map_id='3861990452'
assert f'Include = {{"3858208257","{map_id}"}}' in (pack/'mod.lua').read_text('utf8')
for asset in (maps/'media').rglob('*'):
    if not asset.is_file(): continue
    rel=asset.relative_to(maps)
    assert not (pack/rel).exists(),rel
    assert re.fullmatch(r'media/(?:(?:bay|vapor)/.+\.png|menu/chart\.png|menu/m0[123]/[^/]+\.(?:png|ogv))',rel.as_posix()),rel
    assert asset.read_bytes()==(map_source/rel).read_bytes(),rel
for name in ('f16','menu/hangar_f16','weapons'):
    for file in (source/'media'/name).glob('*.png'):
        assert file.read_bytes()==(pack/file.relative_to(source)).read_bytes(),file
assert (pack/'media/cockpit.png').read_bytes()==(source/'media/cockpit.png').read_bytes()
assert (pack/'media/finale/mission_clear.mp3').is_file()
assert not (pack/'media/finale/strike.mp3').exists()
music=source.parent/'AC6_music'
assert (music/'catalog.lua').exists()
os.chdir(pack)
entry = Path("script.lua").read_text(encoding="utf-8")
modules = set(re.findall(r'dofile\(path\.\."/([^"]+\.lua)"\)', entry))
assert modules and all(p.startswith("scripts/") and Path(p).is_file() for p in modules)
assert modules == {p.as_posix() for p in Path("scripts").glob("*.lua")}
assert not ({p.name for p in Path(".").glob("*.lua")} -
            {"script.lua","mod.lua","displayname.lua","itemversion.lua","publishedfileid.lua"})
if os.environ.get('LUAPLUSC'):
    subprocess.run([os.environ['LUAPLUSC'], '-p', 'script.lua', 'displayname.lua', 'mod.lua',
                'db/sprites.lua', *sorted(modules)], check=True)
print(len(modules),"nested modules found, root entries preserved")
assert not (pack/'media/menu/m01/departure.ogv').exists()
for name in ('report.ogv','deploy.ogv','orbit.ogv','outro.ogv','screen.png','departure.png','intro.png',*(f'line{i}.mp3' for i in range(1,8))):
    file = Path('media/menu/m02') / name
    owner=pack if name.endswith(".mp3") else maps
    assert (owner/file).read_bytes()==((source if owner==pack else map_source)/file).read_bytes(),file
for folder,prefix,indices in [('menu/m03','line',range(1,14)),('finale','sreport',range(5))]:
    for index in indices:
        file=Path('media')/folder/f'{prefix}{index}.mp3'
        assert (pack/file).read_bytes()==(source/file).read_bytes(),file
for sound in ('select','confirm','back','garuda','reveal','wingplane','wingweapon','wingready'):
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
map_prefix=prefix.rsplit('/',1)[0]+'/'+map_id
def resolves(uri):
    for folder,owner in ((prefix,pack),(map_prefix,maps)):
        if uri.startswith(folder+'/'):
            return (owner/uri[len(folder)+1:]).is_file()
    return False
for mission in ('m01','m02','m03'):
    for clip in ('report','deploy','orbit','outro'):
        assert resolves(g.AC6Media('menu/'+mission+'/'+clip)+'.ogv')
assert resolves(g.AC6Media('menu/chart')+'.png')
assert resolves(g.AC6Media('f16/body')+'.png')
lua.execute('Sprites={} dofile(path.."/db/sprites.lua")')
assert g.Sprites[1].Name == g.AC6FlightSpriteName
names=set()
for sprite in g.Sprites.values():
    assert sprite.Name not in names, sprite.Name
    names.add(sprite.Name)
    for state in sprite.States.values():
        uri=state.Frames[1].texture
        assert resolves(uri),uri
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
    assert resolves(uri),(i,uri)
for owner in (pack,maps):
    for png in (owner/'media').rglob("*.png"):
        with Image.open(png) as im: im.verify()
# Run the shipped resolver unchanged in local and numeric Workshop installations.
resolver=(pack/'scripts/map_assets.lua').read_text('utf8')
for root,expected in (('mods/AC6_main','mods/AC6_map'),('mods/9999999999','mods/'+map_id)):
    g.path=root
    lua.execute(resolver)
    assert g.AC6Media('bay/vitoze/overview')==expected+'/media/bay/vitoze/overview'
    assert g.AC6Media('bay/sipli/overview')==expected+'/media/bay/sipli/overview'
    assert g.AC6Media('menu/m03/start3')==expected+'/media/menu/m03/start3'
    assert g.AC6Media('menu/m03/zh/c12')==root+'/media/menu/m03/zh/c12'
    assert g.AC6Media('menu/m01/zh/ready')==root+'/media/menu/m01/zh/ready'
    assert g.AC6Media('f16/body')==root+'/media/f16/body'
print("Numeric event route, sibling Steam music package, cover and PNG integrity passed;",len(atlas),"texture bindings resolved")
