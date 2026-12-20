"""Build the passive AC6_music catalog from a local source, never modify the source."""
from pathlib import Path
import os
import subprocess
import sys
import tempfile
import hashlib
import base64
import json

# Explicit allowlist. 01A is the requested local selection. Append new entries to preserve legacy file paths.
# Story cutscenes and credits are not imported.
tracks = {
    '01A': 'FIRES OF LIBERATION',
    '01B': 'THROUGH THE HEART OF A NATION',
    '02': 'VITOZE AERIAL DEFENSE',
    '03': 'SIPLI FIELD',
    '04A': 'BARTOLOMEO FORTRESS',
    '04B': 'ECHOES OF BATTLE',
    '05': 'ANEA LANDING',
    '06': 'SIEGE ON SILVAT',
    '07': 'SELUMNA PEAK',
    '08': 'SAN LOMA ASSUAULT',
    '09A': 'HEAVY COMMAND CRUISER',
    '09B': 'THE DEAD SEA',
    '10': 'RAGNO FORTRESS',
    '11': 'THE MOLOCH DESERT',
    '12A': 'WEAPONS OF MASS DESTRUCTION',
    '12B': 'BOILING POINT',
    '13A': 'THE LIBERATION OF GRACEMERIA',
    '13B': 'MALEBOLGE',
    '14A': 'GRACEMERIA PATROL',
    '14B': 'CITY LIGHTS',
    '15A': 'CHANDELIER',
    '15B': 'CHANDELIER',
    'INVASION': 'INVASION OF GRACEMERIA',
    'TITLE': 'ACE COMBAT 6 MAIN THEME',
    'START': 'START UP',
    'ONLINE_MENU': 'ON LINE MENU',
    **{f'BRIEFING{i}': f'BRIEFING {i}' for i in range(1,5)},
    **{f'SORTIE{i}': f'SORTIE {i}' for i in range(1,6)},
    'RESULT': 'RESULT',
    'HANGAR': 'HANGAR',
    'ONLINE': 'ON LINE',
    'FAILED': 'MISSION FAILED',
    'CLEAR': 'GAME CLEAR',
    'CAMPAIGN_MENU1': 'CAMPAIGN MENU 1',
    'CAMPAIGN_MENU2': 'CAMPAIGN MENU 2',
    'PRACTICE': 'TOWARD REVIVAL',
}
ffmpeg = os.environ.get('FFMPEG','ffmpeg')

def packets(file, *trim):
    # Remux just the compressed MP3 frames. No album art, private tags or PCM conversion.
    return subprocess.check_output([
        str(ffmpeg), '-nostdin', '-v', 'error', '-i', str(file), *trim,
        '-map', '0:a:0', '-map_metadata', '-1', '-c:a', 'copy',
        '-write_xing', '0', '-id3v2_version', '0', '-f', 'mp3', 'pipe:1'])

def metadata(file):
    """Read ID3v2.3, keep text and the ID3v1 fallback, discard APIC."""
    b=file.read_bytes()
    if b[:4]!=b'ID3\x03' or b[-128:-125]!=b'TAG':
        raise ValueError('Unexpected tags in '+file.name)
    end=10+sum(v << (21-7*i) for i,v in enumerate(b[6:10]))
    fields={}
    pos=10
    while pos<end and b[pos]:
        tag=b[pos:pos+4].decode('ascii')
        n=int.from_bytes(b[pos+4:pos+8],'big')
        value=b[pos+10:pos+10+n]
        pos+=10+n
        if tag=='APIC':
            continue
        if tag=='COMM':
            value=value[:1]+value[5:]
        enc=('latin1','utf-16','utf-16-be','utf-8')[value[0]]
        fields[tag]=value[1:].decode(enc).rstrip('\x00')
    fields['ID3v1_base64']=base64.b64encode(b[-128:]).decode('ascii')
    return fields

def category(key,index):
    if index<=22:
        return f'{index:02}', '任务 '+key
    if key.startswith('BRIEFING'):
        return str(25+int(key[-1])), '简报 '+key[-1]
    if key.startswith('SORTIE'):
        return str(29+int(key[-1])), '出击 '+key[-1]
    return {
        'CAMPAIGN_MENU1':('23','剧情菜单 1'), 'CAMPAIGN_MENU2':('24','剧情菜单 2'),
        'PRACTICE':('38','练习 · 去重生'),
        'ONLINE_MENU':('25','在线菜单'), 'RESULT':('35','战果'),
        'HANGAR':('36','机库'), 'ONLINE':('37','在线'),
        'INVASION':('—','任务 01A 备选'), 'TITLE':('—','主题曲'),
        'START':('—','启动'), 'FAILED':('—','游戏结束 · 任务失败'),
        'CLEAR':('—','游戏结束 · 通关')
    }[key]

def documentation(source,root,items):
    files={f.stem:f for f in source.glob('*.mp3')}
    tags={k:metadata(f) for k,f in files.items()}
    used=set(tracks.values())
    size=sum(files[k].stat().st_size for k in used)
    audio=sum(p.stat().st_size for p in (root/'music').glob('*.mp3'))
    common=tags[tracks['01A']]
    lines=['# AC6-通用音频资源包','',
           '这是本机 AC6 主包的被动资源依赖。只需启用主包。资源包不注册游戏回调，也不自行播放。请将两个文件夹并排放在 Forts 的 data/mods 下。','',
           '## 对局与曲目调用','',
           '主包出击时从头循环播放 **任务 01A · FIRES OF LIBERATION**。该曲按本模组的指定配置选择。F、R、V、M 不重复开音轨。对局结算或退出时停止。','',
           '主包可调用 `AC6Music.play("01B")` 切换并循环，调用 `AC6Music.play("RESULT", false)` 播放一次，调用 `AC6Music.stop()` 停止。播放键由 `catalog.lua` 映射到相对文件名。','',
           '## BGM 音乐列表','',
           '文件名连续编号。播放器序号和列表类型参照提供的中文版截图。破折号表示附加资源或未核定原版序号。专辑曲号与播放器序号分开保留。','',
           f'原唱片集为 **{common["TALB"]}**。打包的 {len(used)} 首源曲合计 {size/1048576:.2f} MiB，输出 {len(items)} 个 MP3 共 {audio/1048576:.2f} MiB，减少 {(size-audio)/1048576:.2f} MiB。保留原始 MPEG 音频帧，删除内嵌封面和标签，未重新编码。','',
           '| 文件名 | 播放器序号 | 列表类型 | 播放键 | 原标题 | 艺术家 | 碟号 | # |',
           '|---|---:|---|---|---|---|---:|---:|']
    for i,(key,title) in enumerate(items,1):
        f=tags[title]
        number,label=category(key,i)
        lines.append(f'| {i}.mp3 | {number} | {label} | {key} | {f["TIT2"]} | {f["TPE1"]} | {f["TPOS"]} | {f["TRCK"]} |')
    lines+=['','15A、15B 来自同一首 CHANDELIER，按约 02:29 的 MP3 帧边界拆分。拼接两个文件可还原该曲全部音频帧。[关卡分段资料](https://acecombat.wiki.gg/wiki/Chandelier_%28AC6%29)','',
            '### 截图中的其他列表类型','',
            '| 播放器序号 | 列表类型 | 本包处理 |','|---|---|---|',
            '| 23、24 | 剧情菜单 1、2 | 对应 41.mp3 与 42.mp3，旧版文件编号保留 |',
            '| 38 | 练习 | 标题为「去重生」，对应 43.mp3 |',
            '| 39、40 | 游戏结束 1、2 | 由主包提供音效。本包的 39.mp3 和 40.mp3 为独立的专辑曲目 |',
            '','### 未收录的源文件','',
            '仅记录来源信息，H 盘文件均保留。下表包含剧情、片尾和未确认用途的曲目。','',
            '| 碟号 | # | 原文件名 | 艺术家 |','|---:|---:|---|---|']
    for title in sorted(set(files)-used,key=lambda t:(tags[t]['TPOS'],int(tags[t]['TRCK']))):
        f=tags[title]
        lines.append(f'| {f["TPOS"]} | {f["TRCK"]} | {files[title].name} | {f["TPE1"]} |')
    lines+=['','## 原始标签存档','',
            '原文件名为索引，保留唱片集 TALB、标题 TIT2、艺术家 TPE1、碟号 TPOS、曲号 TRCK、编码器 TSSE、备注 COMM、存在时的流派 TCON 和年份 TYER。ID3v1 原始 128 字节以 Base64 记录。封面 APIC 不保留。备注仅供本机存档。','',
            '<details><summary>查看原始文字标签</summary>','','~~~json',
            json.dumps({files[k].name:v for k,v in tags.items()},indent=2,ensure_ascii=False),
            '~~~','','</details>','']
    (root/'README.md').write_text('\n'.join(lines),encoding='utf-8')

def build(source):
    source = source.resolve(strict=True)
    root = Path(tempfile.mkdtemp(prefix='ac6_audio_'))
    media = root/'music'
    media.mkdir()
    catalog = ['-- Data only. The main AC6 mod owns the playback channel.', 'AC6MusicTracks = {']
    split = {'15A': ('-t','149'), '15B': ('-ss','149')}
    hashes = set()
    for index,(key,title) in enumerate(tracks.items(),1):
        src = source/(title+'.mp3')
        dst = media/f'{index}.mp3'
        payload = packets(src,*split.get(key,()))
        if len(payload)<1000 or not payload.startswith(b'\xff'):
            raise ValueError(f'No MPEG audio in {src}')
        digest = hashlib.sha256(payload).hexdigest()
        if digest in hashes:
            raise ValueError(f'Duplicate audio at {src}')
        hashes.add(digest)
        dst.write_bytes(payload)
        catalog.append(f'    ["{key}"] = "music/{dst.name}",')
    if b''.join((media/f'{n}.mp3').read_bytes() for n in (21,22)) != packets(source/'CHANDELIER.mp3'):
        raise ValueError('15A/15B frame boundary mismatch')
    catalog += ['}', '']
    (root/'catalog.lua').write_text('\n'.join(catalog),encoding='ascii')
    documentation(source,root,tracks.items())
    print(f'{len(set(tracks.values()))} source tracks, {len(hashes)} files, 15A + 15B verified')
    print(root)

if __name__=='__main__':
    build(Path(sys.argv[1]))
