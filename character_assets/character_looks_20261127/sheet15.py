"""얼굴 12방향 + 위에서 3컷 묶음. usage: sheet15.py <dir> <out.png> <size> tag...   (tag = 파일 앞 이름, 예: jun · jun_h3)"""
import os, sys
from PIL import Image, ImageDraw
D, out, size = sys.argv[1], sys.argv[2], int(sys.argv[3])
tags = sys.argv[4:]
names = [f't_face_{a:03d}' for a in range(0, 360, 30)] + ['t_top_000', 't_top_045', 't_top_180']
sheet = Image.new('RGB', (size * len(names), size * len(tags)), 'white')
for r, tag in enumerate(tags):
    for c, n in enumerate(names):
        p = os.path.join(D, f'{tag}_{n}.png')
        if not os.path.exists(p):
            continue
        im = Image.open(p).convert('RGBA')
        bg = Image.new('RGBA', im.size, 'white'); bg.alpha_composite(im)
        sheet.paste(bg.convert('RGB').resize((size, size), Image.LANCZOS), (c * size, r * size))
d = ImageDraw.Draw(sheet)
for c in range(12, 15):
    d.line([(c * size, 0), (c * size, sheet.height)], fill=(200, 200, 200), width=2)
sheet.save(out)
print('ok', sheet.size)
