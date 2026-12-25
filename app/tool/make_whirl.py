"""소용돌이 그림(lib/whirl.dart)을 만듭니다: 테마마다 도는 물살 한 장과 휘말리는 잎 한 장, 함께 쓰는 구멍 한 장.

- whirl.webp: 똑바로 위에서 본 물살. 게임이 돌린 뒤 납작하게 눌러 그립니다. 그래서 빛의 방향이 없습니다.
- fx/whirl_hole.webp: 가운데 구멍과 안쪽 벽의 빛. 돌지 않고 그대로 겹쳐 그립니다.
- whirl_petal.webp: 연꽃잎(달빛, 한지)은 여기서 그리고, 단풍잎(가을)은 원본 그림에서 잎 하나를 오립니다.

실행: python3 tool/make_whirl.py   (app 폴더에서)
필요: Pillow, numpy
"""

import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

APP = Path(__file__).resolve().parent.parent
OUT = APP / 'assets' / 'images' / 'river_lantern'
MAPLE = APP.parent / 'art' / 'river_lantern' / 'assets' / 'images' / 'river_lantern' / 'festival' / 'maple.png'

N = 1080        # 그리는 크기. 끝에 SIZE로 줄입니다.
SIZE = 400
HALF = 86.0     # 그림 한 변의 절반에 해당하는 거리. 아래 숫자는 모두 이 단위입니다.
SQUASH = .64    # lib/whirl.dart의 whirlSquash와 같습니다.

# 바깥 물, 가운데 물, 깊은 물, 물마루
THEMES = {
    'moonlight': ((26, 64, 98), (10, 36, 62), (1, 8, 20), (172, 206, 232)),
    'hanji': ((24, 84, 80), (9, 52, 52), (1, 14, 17), (150, 196, 176)),
    'festival': ((38, 35, 90), (23, 20, 62), (4, 3, 17), (178, 176, 214)),
}
PETALS = {
    'moonlight': ((226, 164, 176), (250, 228, 226)),
    'hanji': ((236, 132, 112), (247, 176, 150)),
}

g = (np.arange(N) + .5) / N * 2 - 1
X, Y = np.meshgrid(g * HALF, g * HALF)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t)[..., None]
    return np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t


def noise(u, v, nu, seed):
    """u 방향으로 한 바퀴(0~1) 이어지는 부드러운 잡음."""
    nv = 64
    r = np.random.default_rng(seed).random((nv, nu))
    x, y = (u % 1) * nu, v % nv
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - x0, y - y0
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)

    def at(i, j):
        return r[(y0 + j) % nv, (x0 + i) % nu]

    return (at(0, 0) * (1 - fx) + at(1, 0) * fx) * (1 - fy) + (at(0, 1) * (1 - fx) + at(1, 1) * fx) * fy


class Layers:
    def __init__(self):
        self.c = np.zeros((N, N, 3))
        self.a = np.zeros((N, N))

    def over(self, color, alpha):
        alpha = np.clip(alpha, 0, 1)
        color = np.clip(np.broadcast_to(np.asarray(color, float), (N, N, 3)), 0, 255) / 255
        self.c = color * alpha[..., None] + self.c * (1 - alpha[..., None])
        self.a = alpha + self.a * (1 - alpha)

    def image(self):
        out = np.zeros((N, N, 4))
        m = self.a > 1e-4
        out[m, :3] = self.c[m] / self.a[m][:, None]
        out[..., 3] = self.a
        return Image.fromarray((np.clip(out, 0, 1) * 255).round().astype(np.uint8), 'RGBA')


def swirl(outer, mid, deep, crest):
    r, th = np.hypot(X, Y) + 1e-6, np.arctan2(Y, X)

    def strands(nu, nv, seed):
        # 나선을 따라 길게 늘인 결: 바깥에서 안으로 시계 방향으로 감깁니다.
        return noise((th + 3 * np.log(r)) / (2 * math.pi), np.log(r) * nv, nu, seed)

    fine = strands(90, 2.6, 2)
    s = .62 * strands(34, 1.6, 1) + .38 * fine
    depth = 1 - smooth(9, 54, r)
    col = mix(mix(outer, mid, smooth(0, .45, depth)), deep, smooth(.42, 1, depth))
    col = col * (1 + 1.1 * (s - .5))[..., None]
    img = Layers()
    img.over(col, (1 - smooth(50, 75, r + 6 * noise(th / (2 * math.pi), r * 0, 9, 8))) * .96)
    img.over(crest, smooth(.60, .80, s) * (1 - smooth(50, 68, r)) * smooth(12, 26, r) * .34)
    # 끊어진 물마루 두 겹
    for r0, a, ph in ((55, .85, 0), (38, .7, 2.2)):
        w = smooth(-.15, .7, np.sin(th * 2 + ph + .05 * r0))
        rr = r0 * (1 + .035 * np.sin(th * 3 + ph))
        img.over(crest, np.exp(-((r - rr) / (1 + 1.3 * w)) ** 2) * w * a * (.35 + .65 * smooth(.3, .62, fine)))
    return img.image().resize((SIZE, SIZE), Image.LANCZOS)


def hole():
    """납작하게 본 모양 그대로 그립니다. 먼 쪽(위) 안쪽 벽에 달빛이 조금 닿고 가까운 쪽은 그늘집니다."""
    yf = Y / SQUASH
    r = np.hypot(X, yf) + 1e-6
    up = np.clip(-yf / (r + 4), -1, 1)
    ring = smooth(16, 30, r) * (1 - smooth(38, 60, r))
    img = Layers()
    img.over((0, 0, 0), ring * np.clip(-up, 0, 1) * .30)
    img.over((214, 236, 246), ring * np.clip(up, 0, 1) * .10)
    img.over((1, 5, 12), (1 - smooth(6, 24, r)) * .92)
    im = img.image().resize((SIZE, SIZE), Image.LANCZOS)
    h = round(SIZE * SQUASH)
    return im.crop((0, (SIZE - h) // 2, SIZE, (SIZE - h) // 2 + h))


def petal(base, tip):
    n = 240
    y, x = np.mgrid[0:n, 0:n] / n * 2 - 1
    x = x * 1.04
    width = .46 * np.clip(np.cos(np.clip(x, -1, 1) * math.pi / 2), 0, 1) ** .8 * (1 - .25 * x)
    a = smooth(0, .04, width - np.abs(y))
    c = mix(base, tip, np.clip((x + 1) / 2, 0, 1)) * (1 - .22 * smooth(0, .5, y + .1))[..., None]
    c = c + (255 - c) * (np.exp(-(y / .03) ** 2) * .25)[..., None]
    return Image.fromarray(np.dstack([np.clip(c, 0, 255), a * 255]).astype(np.uint8), 'RGBA')


def maple():
    """단풍 가지 그림의 오른쪽 아래 주황 잎 하나."""
    leaf = Image.open(MAPLE).convert('RGBA').crop((294, 212, 440, 356))
    big = Image.new('L', (leaf.width * 4, leaf.height * 4), 0)
    outline = [(52, 36), (58, 10), (70, 22), (104, 16), (92, 34), (136, 47), (106, 52), (146, 80), (112, 74),
               (146, 134), (92, 98), (90, 143), (58, 92), (12, 116), (38, 72), (6, 76), (8, 60), (26, 44)]
    ImageDraw.Draw(big).polygon([(x * 4, y * 4) for x, y in outline], fill=255)
    mask = big.filter(ImageFilter.GaussianBlur(3)).resize(leaf.size, Image.LANCZOS)
    a = np.asarray(leaf).astype(float)
    a[..., 3] *= np.asarray(mask) / 255
    im = Image.fromarray(a.astype(np.uint8), 'RGBA')
    im = im.crop(im.getbbox())
    side = max(im.size)
    sq = Image.new('RGBA', (side, side), (0, 0, 0, 0))
    sq.paste(im, ((side - im.width) // 2, (side - im.height) // 2))
    return sq


def save(im, path):
    im.save(path, 'WEBP', quality=88, method=6)
    print(path.relative_to(APP), im.size, path.stat().st_size)


for theme, colors in THEMES.items():
    save(swirl(*colors), OUT / theme / 'whirl.webp')
    leaf = petal(*PETALS[theme]) if theme in PETALS else maple()
    save(leaf.resize((60, 60), Image.LANCZOS), OUT / theme / 'whirl_petal.webp')
save(hole(), OUT / 'common' / 'fx' / 'whirl_hole.webp')
