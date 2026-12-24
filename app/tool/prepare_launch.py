"""앱 아이콘과 시작 화면 원본(art/river_lantern_launch)을 아이폰, 안드로이드, 웹에 필요한 크기로 만듭니다.

- 아이폰: 아이콘 15개(투명 없음), 시작 화면 배경과 제목
- 안드로이드: 예전 폰용 아이콘, 적응형 아이콘의 앞 그림, 시스템 시작 화면 가운데 그림
- 웹: 파비콘과 홈 화면 아이콘
- 앱 안: 게임을 준비하는 동안 보여 줄 배경과 제목(assets/images/launch)

실행: python3 tool/prepare_launch.py   (app 폴더에서)
필요: Pillow, numpy
"""

import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

APP = Path(__file__).resolve().parent.parent
SRC = APP.parent / 'art' / 'river_lantern_launch'
RES = APP / 'android' / 'app' / 'src' / 'main' / 'res'
XC = APP / 'ios' / 'Runner' / 'Assets.xcassets'

# 시작 화면의 남색. colors.xml, web/index.html, web/manifest.json, lib/launch.dart와 같은 값입니다.
NAVY = (2, 18, 42)  # #02122A

icon = Image.open(SRC / 'icon.png').convert('RGB')
river = Image.open(SRC / 'river-background.png').convert('RGB')
N = icon.width


def save(img, path, **kw):
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, **kw)


def fit(img, size):
    return img.resize((size, size), Image.LANCZOS)


def smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def placed(size, scale, center=.54):
    """투명한 정사각형에 아이콘 그림을 [scale]배로 놓고 네 변을 서서히 지웁니다. center는 가운데에 둘 그림 높이(0~1)."""
    n = round(size * scale)
    a = np.linspace(0, 1, n)
    edge = smooth(np.minimum(a, 1 - a) / .08)
    pic = fit(icon, n).convert('RGBA')
    pic.putalpha(Image.fromarray((np.outer(edge, edge) * 255).astype('uint8')))
    out = Image.new('RGBA', (size, size), NAVY + (0,))
    out.paste(pic, (round((size - n) / 2), round(size / 2 - n * center)))
    return out


def on_navy(img):
    out = Image.new('RGBA', img.size, NAVY + (255,))
    out.alpha_composite(img)
    return out.convert('RGB')


def rounded(size, radius):
    big = Image.new('L', (size * 4, size * 4))
    ImageDraw.Draw(big).rounded_rectangle((0, 0, size * 4 - 1, size * 4 - 1), round(size * 4 * radius), fill=255)
    out = fit(icon, size).convert('RGBA')
    out.putalpha(big.resize((size, size), Image.LANCZOS))
    return out


# ---------- 아이폰 아이콘 ----------
iconset = XC / 'AppIcon.appiconset'
for e in json.loads((iconset / 'Contents.json').read_text())['images']:
    px = round(float(e['size'].split('x')[0]) * int(e['scale'][0]))
    save(fit(icon, px), iconset / e['filename'])

# ---------- 제목 ----------
# 원본 시작 화면과 같은 글꼴(Jua), 색, 크기. 배경과 따로 두어 큰 화면에서도 흐려지지 않습니다.
TW, TH = 1080, 390
S = TW / 517  # 원본(폭 928)에서 제목이 차지하는 폭이 517px
font = ImageFont.truetype(str(APP / 'assets' / 'fonts' / 'Jua-Regular.ttf'), round(928 * .132 * S))
glow = Image.new('L', (TW, TH))
ImageDraw.Draw(glow).text((TW / 2, TH / 2), '강물 등불', font=font, fill=150, anchor='mm')
title = Image.new('RGBA', (TW, TH), (255, 190, 100, 0))
title.putalpha(glow.filter(ImageFilter.GaussianBlur(9 * S)).point(lambda v: v // 2))
text = Image.new('RGBA', (TW, TH), (255, 237, 199, 0))
ImageDraw.Draw(text).text((TW / 2, TH / 2), '강물 등불', font=font, fill=(255, 237, 199, 255), anchor='mm')
title.alpha_composite(text)

# ---------- 아이폰 시작 화면 ----------
info = {'version': 1, 'author': 'xcode'}
save(river, XC / 'LaunchBackground.imageset' / 'LaunchBackground.jpg', quality=92, subsampling=0)
(XC / 'LaunchBackground.imageset' / 'Contents.json').write_text(
    json.dumps({'images': [{'idiom': 'universal', 'filename': 'LaunchBackground.jpg'}], 'info': info}, indent=2) + '\n')
names = []
for k in (1, 2, 3):
    n = f'LaunchTitle{"" if k == 1 else f"@{k}x"}.png'
    save(title.resize((TW * k // 3, TH * k // 3), Image.LANCZOS), XC / 'LaunchTitle.imageset' / n)
    names.append({'idiom': 'universal', 'filename': n, 'scale': f'{k}x'})
(XC / 'LaunchTitle.imageset' / 'Contents.json').write_text(json.dumps({'images': names, 'info': info}, indent=2) + '\n')

# ---------- 앱 안의 준비 화면 ----------
save(river, APP / 'assets' / 'images' / 'launch' / 'river.webp', quality=88, method=6)
save(title, APP / 'assets' / 'images' / 'launch' / 'title.webp', quality=92, method=6)

# ---------- 안드로이드 ----------
# 그림의 배는 폭의 82%라, 적응형 아이콘(108dp 중 가운데 원 72dp만 보임)에서는 .7배로 줄여야 배 끝이 잘리지 않습니다.
for name, d in {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}.items():
    save(rounded(round(48 * d), .2), RES / f'mipmap-{name}' / 'ic_launcher.png')
    save(placed(round(108 * d), .7), RES / f'mipmap-{name}' / 'ic_launcher_foreground.webp', quality=92, method=6)
    # 시스템 시작 화면: 288dp 중 가운데 원(지름 192dp)만 보입니다. 원 가장자리로 갈수록 남색으로 녹입니다.
    size = round(288 * d)
    pic = placed(size, .7, .52)
    y, x = np.mgrid[0:size, 0:size]
    r = np.hypot(x - size / 2, y - size / 2) / (size / 3)
    a = np.asarray(pic.getchannel('A')) * (1 - smooth((r - .84) / .14))
    pic.putalpha(Image.fromarray(a.astype('uint8')))
    # 바깥은 투명하게 두어 뒤의 남색이 그대로 보이게 합니다(색이 조금이라도 다르면 네모가 비칩니다).
    save(pic, RES / f'drawable-{name}' / 'launch_icon.webp', quality=92, method=6)

# ---------- 웹 ----------
save(rounded(32, .2), APP / 'web' / 'favicon.png')
for s in (192, 512):
    save(rounded(s, .2), APP / 'web' / 'icons' / f'Icon-{s}.png')
    save(on_navy(placed(s, .92)), APP / 'web' / 'icons' / f'Icon-maskable-{s}.png')
save(fit(icon, 180), APP / 'web' / 'icons' / 'apple-touch-icon.png')
