"""Typeset the live return-flight controls in the three UI languages.
Run with the same fonts and dependencies as gallery_ui.py from the AC6 folder.
"""
from pathlib import Path

from gallery_ui import blank, label, tr, LANGS
from hangar_data import SP

ROOT = Path("media/menu/resupply")
WHITE = (255, 255, 255)
LABELS = {
    "menu": "[补给选择]|[Resupply]|[Снабжение]",
    "fly": "起飞|Take off|Взлёт",
    "pilot": "武器 [玩家]|Weapons [Player]|Оружие [Игрок]",
    "wing": "武器 [僚机]|Weapons [Wingman]|Оружие [Ведомый]",
    "stores": "[武器名称/弹药数]|[Weapon / Ammunition]|[Оружие / Боезапас]",
    "flyHint": "弹药补充和机体修复完毕。起飞，返回作战区域。|Rearmed and repaired. Take off to rejoin the operation.|Боезапас пополнен. Самолёт отремонтирован. Взлететь и вернуться в бой.",
    "pilotHint": "更改你飞机的特殊武器。|Change your special weapon.|Сменить своё спецоружие.",
    "wingHint": "更改僚机的特殊武器。|Change your wingman's special weapon.|Сменить спецоружие ведомого.",
    "controls": "方向键 / WASD 选择     左键 确认     右键 返回|Arrows / WASD   Select     LMB   Confirm     RMB   Back|Стрелки / WASD   Выбор     ЛКМ   Принять     ПКМ   Назад",
}
BANNERS = {
    "return": ("RETURN TO BASE",302),
    "request": ("REQUEST LANDING",304),
    "landed": ("LANDING SUCCESSFUL",370),
    "failed": ("LANDING FAILED",300),
    "overrun": ("TAKEOFF FAILED",300),
    "takeoff": ("CLEARED TO TAKEOFF",370),
    "skip": ("PRESS SPACE TO SKIP",420),
}


def build():
    ROOT.mkdir(exist_ok=True,parents=True)
    for i,lang in enumerate(LANGS):
        folder = ROOT/lang
        folder.mkdir(exist_ok=True)
        for key,words in LABELS.items():
            hint = key.endswith("Hint") or key=="controls"
            im = blank(1540 if hint else 740,56)
            size = 23 if key in {"menu","stores","controls"} else 33 if not hint else 30
            label(im,6,28,tr(words,i),size,WHITE,im.width-16,3 if i==0 else 1)
            im.save(folder/(key+".png"))
        for code,(_,name) in SP.items():
            im = blank(750,53)
            label(im,6,26,tr(name,i),29,WHITE,734,3 if i==0 else 0)
            im.save(folder/(code+".png"))
    for key,(word,width) in BANNERS.items():
        im = blank(width,42)
        label(im,width/2,21,word,28,WHITE,width-12,1,angular=True,center=True,blur=.35,glow=False)
        im.save(ROOT/(key+".png"))
    # Slash between the live weapon code and its difficulty-adjusted count.
    im = blank(23,46)
    label(im,11,23,"/",37,WHITE,20,center=True)
    im.save(ROOT/"slash.png")


if __name__ == "__main__":
    build()
