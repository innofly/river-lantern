"""다리 그림(lib/bridge.dart)을 만듭니다.

- <달빛, 한지>/stone_bridge.webp: 아치가 두 개인 돌다리. 폭 390 화면에 맞춘 크기입니다.
- <달빛, 한지>/stone_bridge_end.webp: 넓은 화면에서 돌다리 양 끝을 화면 가장자리까지 잇는 조각(왼쪽용, 되풀이됨).
- festival/pier.webp: 붉은 나무다리를 받치는 주춧돌과 나무 기둥.
- common/fx/pier_foam.webp: 기둥 밑동의 물살.

실행: python3 tool/make_bridge.py   (app 폴더에서)
필요: Pillow, numpy
"""

import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

APP = Path(__file__).resolve().parent.parent
OUT = APP / 'assets' / 'images' / 'river_lantern'

K = 6                 # 그리는 배율. 끝에 SCALE로 줄입니다.
SCALE = 3
STONE_SCALE = 2.6     # 돌다리는 커서, 풀어 놓은 그림 전체가 40MB를 넘지 않게 조금 줄입니다(test/art_test.dart).
END = 60              # 끝 조각의 폭
W = 390
# 세로 0은 lib/game.dart의 Deck.y입니다. 아래 값은 lib/bridge.dart와 같습니다.
TOP, BOTTOM = -26, 72
BASE = 62             # 기둥 밑동
PIERS = (40.3, 195, 349.7)
ARCH_W, ARCH_H = 154.7 / 2 - 12.5, 37   # 아치의 반폭과 높이

PW, PH = (W + 2 * END) * K, (BOTTOM - TOP) * K
rnd = np.random.default_rng(5)


def noise(cell, seed):
    """부드러운 얼룩. 끝 조각이 되풀이되어도 이어지도록 양 끝 END 폭마다 같은 무늬를 씁니다."""
    r = np.random.default_rng(seed)
    small = (r.random((PH // cell + 2, PW // cell + 2)) * 255).astype(np.uint8)
    n = np.asarray(Image.fromarray(small).resize((PW, PH), Image.BICUBIC), float) / 255 - .5
    # 끝 조각의 바깥쪽 가장자리를 안쪽 가장자리와 서서히 섞어 이음새를 없앱니다.
    e, m = END * K, 12 * K
    k = (np.arange(m) / m)[None, :]
    n = n.copy()
    n[:, :m] = n[:, :m] * k + n[:, e:e + m] * (1 - k)
    return n


TEX = .55 * noise(44, 1) + .5 * noise(16, 2) + .35 * noise(6, 3)
FIBER = .6 * noise(5, 4) + .4 * noise(30, 6)

THEMES = {
    'moonlight': dict(stone=[(98, 116, 140), (84, 102, 128), (112, 128, 148), (76, 94, 120)],
                      light=(214, 222, 226), dark=(16, 28, 48), moss=(62, 90, 72), grain=.34),
    'hanji': dict(stone=[(96, 122, 122), (80, 108, 110), (112, 136, 132), (70, 98, 102)],
                  light=(206, 224, 206), dark=(5, 26, 28), moss=(82, 122, 84), grain=.14),
    'festival': dict(stone=[(92, 88, 122), (78, 76, 112), (106, 98, 128), (70, 68, 102)],
                     light=(255, 206, 160), dark=(12, 8, 34), moss=(120, 88, 60), grain=.34),
}


def blur(a, s):
    im = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
    return np.asarray(im.filter(ImageFilter.GaussianBlur(s)), float) / 255


def px(points):
    return [((x + END) * K, (y - TOP) * K) for x, y in points]


class Sheet:
    def __init__(self, theme):
        self.t = THEMES[theme]
        self.im = Image.new('RGBA', (PW, PH), (0, 0, 0, 0))

    def put(self, color, alpha, x, y):
        a = np.dstack([np.clip(color, 0, 255), np.clip(alpha, 0, 1) * 255]).astype(np.uint8)
        self.im.alpha_composite(Image.fromarray(a, 'RGBA'), (x, y))

    def stone(self, points, color=None, soft=.8, bevel=1.3, lift=1.0, moss=0, clip=None, shadow=True):
        """왼쪽 위에서 달빛을 받는 돌 하나."""
        t, q = self.t, px(points)
        # 화면 밖으로 나가는 돌도 난수를 똑같이 써서, 배치가 바뀌지 않게 합니다.
        pick, shade, ang, fx, fy = rnd.integers(4), rnd.uniform(-.08, .08), rnd.uniform(-.6, .6), rnd.uniform(.3, .7), rnd.uniform(.35, .6)
        xs, ys = [p[0] for p in q], [p[1] for p in q]
        pad = 3 * K
        x0, y0 = int(max(0, min(xs) - pad)), int(max(0, min(ys) - pad))
        x1, y1 = int(min(PW, max(xs) + pad)), int(min(PH, max(ys) + pad))
        if x1 - x0 < 8 or y1 - y0 < 8:
            return
        m = Image.new('L', (x1 - x0, y1 - y0), 0)
        ImageDraw.Draw(m).polygon([(x - x0, y - y0) for x, y in q], fill=255)
        a = np.asarray(m.filter(ImageFilter.GaussianBlur(soft * K)), float) / 255
        a = np.clip((a - .5) * K * soft * 1.4 + .5, 0, 1)
        cut = 1 if clip is None else clip[y0:y1, x0:x1]
        a = a * cut
        if a.max() < .05:
            return
        tex, fiber = TEX[y0:y1, x0:x1], FIBER[y0:y1, x0:x1]
        height = blur(a, bevel * K) + (.10 if t['grain'] > .2 else .03) * tex
        gy, gx = np.gradient(height)
        lit = np.clip((gy * .9 + gx * .45) * K * bevel * 2.4, -1.1, 1.1)
        yy, xx = np.mgrid[0:y1 - y0, 0:x1 - x0]
        facet = np.where((yy - (y1 - y0) * fy) + (xx - (x1 - x0) * fx) * ang > 0, -.09, .05)
        base = np.array(color if color is not None else t['stone'][pick], float) * (1 + shade)
        c = base[None, None] * (1 + facet + t['grain'] * tex + .10 * fiber)[..., None] * lift
        up, down = np.clip(lit, 0, 1)[..., None] * .62, np.clip(-lit, 0, 1)[..., None] * .68
        c = c * (1 - up) + np.array(t['light'], float) * up
        c = c * (1 - down) + np.array(t['dark'], float) * down
        if moss:
            k = np.clip((tex * 1.7 + moss - .5 + np.clip(lit, 0, 1) * .4) * 1.7, 0, 1)[..., None] * .6
            c = c * (1 - k) + np.array(t['moss'], float) * (1 + .5 * fiber + .35 * lit)[..., None] * k
        if shadow:
            sh = np.roll(np.roll(blur(a, .8 * K), int(1.2 * K), 0), int(.6 * K), 1) * .55 * cut
            self.put(np.broadcast_to(np.array(t['dark'], float), c.shape), sh * (1 - a), x0, y0)
        self.put(c, a, x0, y0)

    def water_shadow(self, boxes):
        m = Image.new('L', (PW, PH), 0)
        d = ImageDraw.Draw(m)
        for x0, y0, x1, y1 in boxes:
            (ax, ay), (bx, by) = px([(x0, y0), (x1, y1)])
            d.rounded_rectangle([ax, ay, bx, by], 4 * K, fill=255)
        a = np.asarray(m.filter(ImageFilter.GaussianBlur(3.2 * K)), float) / 255 * .55
        self.put(np.zeros((PH, PW, 3)) + np.array(self.t['dark']) * .4, a, 0, 0)

    def wood(self, x, top, bot, w, tone=1.0):
        """붉은 칠을 한 둥근 나무 기둥."""
        (x0, y0), (x1, y1) = px([(x - w / 2 - 1, top), (x + w / 2 + 1, bot)])
        x0, y0, x1, y1 = map(int, (x0, y0, x1, y1))
        u = (np.arange(x1 - x0) / K - 1 - w / 2) / (w / 2)
        u = np.broadcast_to(u, (y1 - y0, x1 - x0))
        r = np.random.default_rng(int(x * 7))
        lines = np.asarray(Image.fromarray((r.random((4, x1 - x0)) * 255).astype(np.uint8))
                           .filter(ImageFilter.GaussianBlur(1.6)).resize((x1 - x0, y1 - y0), Image.BICUBIC), float) / 255 - .5
        shade = np.linspace(.62, 1.05, y1 - y0)[:, None]    # 상판 바로 아래는 그늘
        c = np.array([158, 42, 32], float) * tone * ((1.12 - .5 * np.clip(u + .15, -1, 1) ** 2 - .25 * u + .5 * lines) * shade)[..., None]
        rim = (np.exp(-((u + .66) / .17) ** 2) * .5 * shade)[..., None]
        c = c * (1 - rim) + np.array([255, 150, 84], float) * rim
        self.put(c, np.clip((1 - np.abs(u)) * w / 2 * K / 1.5, 0, 1), x0, y0)

    def crop(self, x0, x1, y0=TOP, y1=BOTTOM, scale=SCALE):
        (ax, ay), (bx, by) = px([(x0, y0), (x1, y1)])
        im = self.im.crop((round(ax), round(ay), round(bx), round(by)))
        return im.resize((round((x1 - x0) * scale), round((y1 - y0) * scale)), Image.LANCZOS)


def road(x):
    """다릿길 앞 가장자리의 높이. 화면 끝부터는 평평합니다."""
    x = np.clip(x, 0, W)
    return 6 - 13 * (1 - ((x - 195) / 195) ** 2)


def joints(period, inner):
    """돌이 갈라지는 자리. 양 끝은 되풀이되는 간격으로, 가운데는 들쭉날쭉하게 놓습니다. 오른쪽은 왼쪽을 뒤집은 것입니다."""
    outer = [-END * 2 + sum(period[:i % len(period)]) + END * (i // len(period)) for i in range(2 * len(period) + 1)]
    outer = [x for x in outer if x <= 0]
    left = outer + ([period[0]] if outer[-1] == 0 else [])
    right = [W - x for x in reversed(left)]
    a, b = left[-1], right[0]
    n = max(1, round((b - a) / inner))
    mid = [a + (b - a) * i / n + rnd.uniform(-.13, .13) * inner for i in range(1, n)]
    return left + mid + right


def jitter(points, k):
    return [(x + rnd.uniform(-k, k), y + rnd.uniform(-k, k)) for x, y in points]


def stone_bridge(theme):
    global rnd
    rnd = np.random.default_rng(5)
    s = Sheet(theme)
    centers = [(PIERS[0] + PIERS[1]) / 2, (PIERS[1] + PIERS[2]) / 2]
    yy, xx = np.mgrid[0:PH, 0:PW]
    x, y = xx / K - END, yy / K + TOP
    body = (y > road(x)) & (y < BASE)
    for c in centers:
        body &= ((x - c) / ARCH_W) ** 2 + ((y - BASE) / ARCH_H) ** 2 >= 1
    clip = np.asarray(Image.fromarray((body * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2)), float) / 255
    s.put(np.zeros((PH, PW, 3)) + np.array(s.t['dark'], float) * 1.3, clip, 0, 0)

    # 쌓은 돌. 한 줄 걸러 반씩 어긋납니다.
    bottom, row = float(BASE), 0
    while bottom > -10:
        js = joints([20, 18, 22] if row % 2 == 0 else [10, 21, 19, 10], 19)
        for a, b in zip(js, js[1:]):
            s.stone(jitter([(a, bottom - 8.6), (b - .5, bottom - 8.6), (b - .5, bottom), (a, bottom)], .4), bevel=1.2, clip=clip,
                    lift=.86 if row == 0 else .8, moss=.42 if row < 2 else .12, shadow=False)
        bottom -= 9
        row += 1
    # 아치를 두른 쐐기돌
    n = 15
    for c in centers:
        for i in range(n):
            a0, a1 = math.pi * (i + .03) / n, math.pi * (i + .97) / n
            q = [(c - (ARCH_W + g * .72) * math.cos(a), BASE - (ARCH_H + g) * math.sin(a))
                 for a, g in ((a0, 0), (a1, 0), (a1, 8.6), (a0, 8.6))]
            s.stone(q, color=s.t['stone'][2 if i % 2 else 0], soft=.7, lift=1.16)
    # 다릿길의 윗면과 앞 가장자리 돌
    js = joints([20, 20, 20], 24)
    for a, b in zip(js, js[1:]):
        s.stone([(a, road(a) - 11), (b - .3, road(b) - 11), (b - .3, road(b) - 1), (a, road(a) - 1)], soft=.7, bevel=1, lift=1.05, moss=.22, shadow=False)
    js = joints([30, 30], 30)
    for a, b in zip(js, js[1:]):
        s.stone([(a, road(a) - 3), (b - .4, road(b) - 3), (b - .4, road(b) + 4.5), (a, road(a) + 4.5)], color=s.t['stone'][2], bevel=1.5, lift=1.26)
    return s.crop(0, W, scale=STONE_SCALE), s.crop(-END, 0, scale=STONE_SCALE)


def pier():
    """주춧돌 위의 나무 기둥 둘. 위쪽은 다리에 가립니다. 폭 44, 높이는 18부터 BOTTOM까지."""
    global rnd
    rnd = np.random.default_rng(5)
    s = Sheet('festival')
    x = 195
    s.water_shadow([(x - 19, 50, x + 19, BASE + 7)])
    s.wood(x - 8.2, 18, 54, 7.4)
    s.wood(x + 8.2, 18, 54, 7.4)
    s.stone([(x - 13.5, 38), (x + 13.5, 38), (x + 13.5, 42.5), (x - 13.5, 42.5)], color=(150, 44, 32), soft=.4, bevel=1.2)
    s.stone([(x - 13, 49), (x + 13, 49), (x + 16.5, 54), (x + 16.5, 63), (x - 16.5, 63), (x - 16.5, 54)], soft=1, bevel=2.2, lift=1.15)
    return s.crop(x - 22, x + 22, 18, BOTTOM)


def foam():
    """끝이 뾰족한 휜 획 셋. 폭 52, 높이 14."""
    im = Image.new('RGBA', (52 * K, 14 * K), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for k, (dy, w, fat, alpha) in enumerate([(1.4, 40, 2.0, 215), (4.8, 48, 1.5, 130), (8.0, 36, 1.1, 80)]):
        up, low = [], []
        for i in range(41):
            q = i / 40
            x = 26 - w / 2 + w * q
            y = dy + 4 * q * (1 - q) * 3.4 + .5 * math.sin(q * 15 + k * 2)
            h = fat * math.sin(math.pi * q) ** .6 * (.55 + .45 * math.sin(q * 9 + k) ** 2) if 0 < i < 40 else 0
            up.append((x * K, (y - h / 2) * K))
            low.append((x * K, (y + h / 2) * K))
        d.polygon(up + low[::-1], fill=(190, 212, 232, alpha))
    return im.filter(ImageFilter.GaussianBlur(.9)).resize((52 * SCALE, 14 * SCALE), Image.LANCZOS)


def save(im, name):
    p = OUT / name
    im.save(p, 'WEBP', quality=88, method=6)
    print(name, im.size, p.stat().st_size)


for theme in ('moonlight', 'hanji'):
    full, end = stone_bridge(theme)
    save(full, f'{theme}/stone_bridge.webp')
    save(end, f'{theme}/stone_bridge_end.webp')
save(pier(), 'festival/pier.webp')
save(foam(), 'common/fx/pier_foam.webp')
