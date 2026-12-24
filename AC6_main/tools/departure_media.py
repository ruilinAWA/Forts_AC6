"""Build the M01 confirmation card, map cue and localized menu labels."""
import os
import shutil
import subprocess
import sys
from pathlib import Path

import brief_ui as ui
from ui_text import missions


def labels():
    for ui.lang, code in enumerate(('zh', 'en', 'ru')):
        ui.out = ui.root / code
        for index, name in enumerate(ui.levels, 1):
            if not ui.lang and index == 2:
                continue
            ui.begin(360, 30, '#0f0926')
            ui.label(4, 15, name, 20, '#bbb6bd', 350)
            ui.save('sortie_level' + str(index))
        for index, mode in enumerate(('战役|Campaign|Кампания', '自由任务|Free mission|Свободная миссия')):
            if not ui.lang and not index:
                continue
            ui.begin(275, 30, '#0f0926')
            ui.label(4, 15, mode, 20, '#bbb6bd', 265)
            ui.save('sortie_mode' + str(index))
        ui.begin(910, 95, '#080e2c')
        ui.label(4, 20, '[ 练习 ]|[ PRACTICE ]|[ ТРЕНИРОВКА ]', 22, ui.muted)
        ui.label(4, 62, ui.levels[5], 32)
        ui.save('sortie_practice')
        if not ui.lang:
            continue
        ui.begin(720, 32, '#0f0926')
        ui.label(4, 16, '|Mission 01 / Invasion of Gracemeria|Задание 01 / Вторжение в Грейсмерию', 21)
        ui.save('sortie_head')
        ui.begin(910, 103, '#060820')
        ui.label(4, 20, '|[ MISSION 01 ]|[ ЗАДАНИЕ 01 ]', 22, ui.muted)
        ui.label(4, 70, missions[0], 35)
        ui.save('sortie_title')
        ui.begin(910, 95, '#080e2c')
        ui.label(4, 20, '|[ MISSION OBJECTIVE ]|[ ЗАДАЧА ]', 22, ui.muted)
        ui.label(4, 62, '|Air defense (air-to-air)|ПВО (воздух-воздух)', 32)
        ui.save('sortie_goal')
        ui.begin(188, 46, '#08071b')
        ui.label(5, 23, '|A  Confirm|A  Принять', 24, ui.fg, 180)
        ui.save('sortie_accept')


def build(recording, card):
    # Only the map cue is taken from this recording. The hangar stays static.
    subprocess.run([os.environ.get('FFMPEG','ffmpeg'), '-nostdin', '-v', 'error',
                    '-y', '-ss', '23.42', '-i', recording, '-vn', '-t', '0.75', '-map_metadata', '-1',
                    '-af', 'volume=26dB,afade=t=in:d=0.01,afade=t=out:st=0.68:d=0.06',
                    '-c:a', 'libmp3lame', '-b:a', '192k', ui.root.parent / 'reveal.mp3'], check=True)
    shutil.copyfile(card, Path('../AC6_map/media/menu/m01/departure_card.png'))
    labels()


if __name__ == '__main__':
    build(*sys.argv[1:])
