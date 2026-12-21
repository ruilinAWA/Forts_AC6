"""Build the sandbox terminal's printable ASCII sprites on Windows."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

folder = Path(__file__).resolve().parents[1] / 'media' / 'console'
folder.mkdir(exist_ok=True)
font = ImageFont.truetype('consola.ttf', 34)
for code in range(33, 127):
    glyph = Image.new('RGBA', (20, 40), (255, 255, 255, 0))
    ImageDraw.Draw(glyph).text((10, 30), chr(code), font=font, anchor='ms', fill='white')
    assert glyph.getbbox(), code
    glyph.save(folder / f'g{code}.png', optimize=True)
