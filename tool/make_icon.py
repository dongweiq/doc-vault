# -*- coding: utf-8 -*-
"""生成 DocVault 应用图标：Android 各密度 mipmap（含自适应图标前景）与 Windows ico。

用法（需要 Pillow）：
    python tool/make_icon.py

设计：靛蓝渐变圆角方块 + 白色盾牌 + 蓝色对勾（"证件档案 · 安心保管"）。
"""
import math
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res')
WIN = os.path.join(ROOT, 'windows', 'runner', 'resources')
DOCS = os.path.join(ROOT, 'docs')

C1 = (47, 107, 255)     # #2F6BFF
C2 = (22, 46, 128)      # #162E80
CHECK = (37, 86, 245)   # #2556F5
SS = 4                  # 超采样倍数
BASE = 1024


def bezier(p0, p1, p2, p3, n=40):
    pts = []
    for i in range(n + 1):
        t = i / n
        x = (1 - t) ** 3 * p0[0] + 3 * (1 - t) ** 2 * t * p1[0] + 3 * (1 - t) * t ** 2 * p2[0] + t ** 3 * p3[0]
        y = (1 - t) ** 3 * p0[1] + 3 * (1 - t) ** 2 * t * p1[1] + 3 * (1 - t) * t ** 2 * p2[1] + t ** 3 * p3[1]
        pts.append((x, y))
    return pts


def shield_points(scale=1.0, dx=0.0, dy=0.0, cx=512.0, cy=512.0):
    """以 (512,512) 为中心的盾牌轮廓，返回点列表。"""
    raw = []
    raw += bezier((512, 168), (582, 208), (664, 234), (742, 246))
    raw += [(742.0, 500.0)]
    raw += bezier((742, 500), (742, 668), (640, 772), (512, 844), n=48)
    raw += bezier((512, 844), (384, 772), (282, 668), (282, 500), n=48)
    raw += [(282.0, 246.0)]
    raw += bezier((282, 246), (360, 234), (442, 208), (512, 168))
    out = []
    for x, y in raw:
        out.append(((x - cx) * scale + cx + dx, (y - cy) * scale + cy + dy))
    return out


def draw_bg(size):
    """靛蓝对角渐变 + 柔和光斑，返回 RGBA 图。"""
    small = Image.new('RGB', (96, 96))
    px = small.load()
    for y in range(96):
        for x in range(96):
            t = (x + y) / (2 * 95)
            px[x, y] = (
                int(C1[0] + (C2[0] - C1[0]) * t),
                int(C1[1] + (C2[1] - C1[1]) * t),
                int(C1[2] + (C2[2] - C1[2]) * t),
            )
    bg = small.resize((size, size), Image.BICUBIC).convert('RGBA')

    # 右上角柔光
    glow = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    g = ImageDraw.Draw(glow)
    g.ellipse(
        [int(size * 0.55), int(size * -0.32), int(size * 1.42), int(size * 0.55)],
        fill=(255, 255, 255, 30),
    )
    g.ellipse(
        [int(size * -0.35), int(size * 0.66), int(size * 0.42), int(size * 1.43)],
        fill=(255, 255, 255, 20),
    )
    return Image.alpha_composite(bg, glow)


def draw_mark(layer_size):
    """透明底上的盾牌 + 对勾，按 1024 坐标系绘制。"""
    img = Image.new('RGBA', (layer_size, layer_size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    k = layer_size / 1024.0
    pts = [(x * k, y * k) for x, y in shield_points()]
    # 盾牌轻微投影
    shadow = [(x + 10 * k, y + 16 * k) for x, y in pts]
    d.polygon(shadow, fill=(10, 22, 70, 60))
    d.polygon(pts, fill=(255, 255, 255, 255))

    # 对勾（圆头折线）
    stroke = 74 * k
    a = (404 * k, 522 * k)
    b = (482 * k, 602 * k)
    c = (622 * k, 434 * k)
    for p, q in ((a, b), (b, c)):
        d.line([p, q], fill=CHECK + (255,), width=int(stroke))
    r = stroke / 2.0
    for p in (a, b, c):
        d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=CHECK + (255,))
    return img


def rounded_mask(size, radius_ratio=0.225):
    m = Image.new('L', (size, size), 0)
    md = ImageDraw.Draw(m)
    r = int(size * radius_ratio)
    md.rounded_rectangle([0, 0, size - 1, size - 1], radius=r, fill=255)
    return m


def render_legacy(px_size):
    """圆角方块完整图标（含背景），px_size 为最终边长。"""
    s = px_size * SS
    base = draw_bg(s)
    mark = draw_mark(s)
    base = Image.alpha_composite(base, mark)
    base.putalpha(rounded_mask(s))
    out = base.resize((px_size, px_size), Image.LANCZOS)
    return out


def render_round(px_size):
    """纯圆形完整图标。"""
    s = px_size * SS
    base = draw_bg(s)
    mark = draw_mark(s)
    base = Image.alpha_composite(base, mark)
    mask = Image.new('L', (s, s), 0)
    ImageDraw.Draw(mask).ellipse([0, 0, s - 1, s - 1], fill=255)
    base.putalpha(mask)
    return base.resize((px_size, px_size), Image.LANCZOS)


def render_foreground(px_size):
    """自适应图标前景：透明底，盾牌放在 108dp 画布中央安全区内。"""
    s = px_size * SS
    canvas = Image.new('RGBA', (s, s), (0, 0, 0, 0))
    mark_size = int(s * 0.568)
    mark = draw_mark(mark_size)
    off = (s - mark_size) // 2
    # 让盾牌视觉中心（约 505/1024）居中
    off_y = int(off - s * 0.012)
    canvas.alpha_composite(mark, (off, off_y))
    return canvas.resize((px_size, px_size), Image.LANCZOS)


def main():
    densities = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
    for name, f in densities.items():
        folder = os.path.join(RES, 'mipmap-' + name)
        os.makedirs(folder, exist_ok=True)
        render_legacy(int(48 * f)).save(os.path.join(folder, 'ic_launcher.png'))
        render_round(int(48 * f)).save(os.path.join(folder, 'ic_launcher_round.png'))
        render_foreground(int(108 * f)).save(os.path.join(folder, 'ic_launcher_foreground.png'))

    # 自适应图标描述
    anydpi = os.path.join(RES, 'mipmap-anydpi-v26')
    os.makedirs(anydpi, exist_ok=True)
    xml = '''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
'''
    for fn in ('ic_launcher.xml', 'ic_launcher_round.xml'):
        with open(os.path.join(anydpi, fn), 'w', encoding='utf-8', newline='\n') as fh:
            fh.write(xml)

    drawable_bg = '''<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <gradient
        android:angle="315"
        android:startColor="#2F6BFF"
        android:endColor="#162E80"
        android:type="linear" />
</shape>
'''
    with open(os.path.join(RES, 'drawable', 'ic_launcher_background.xml'), 'w', encoding='utf-8', newline='\n') as fh:
        fh.write(drawable_bg)

    # Windows ico
    os.makedirs(WIN, exist_ok=True)
    master = render_legacy(1024)
    os.makedirs(DOCS, exist_ok=True)
    master.save(os.path.join(DOCS, 'app_icon.png'))
    master.save(
        os.path.join(WIN, 'app_icon.ico'),
        format='ICO',
        sizes=[(256, 256), (128, 128), (64, 64), (48, 48), (32, 32), (24, 24), (16, 16)],
    )
    # README 用的预览图
    render_legacy(256).save(os.path.join(ROOT, 'screenshots', 'app_icon.png'))
    print('icon done')


if __name__ == '__main__':
    sys.exit(main())
