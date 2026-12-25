"""물수제비 돌과 연잎 그림(lib/items.dart)을 만듭니다. 종이배와 어울리게 한지 결과 접은 자국을 넣습니다.

- fx/pebble.webp: 종이로 접은 납작한 돌.
- fx/leaf_back.webp: 오목한 연잎 그릇의 안쪽과 뒤쪽 벽. 배보다 먼저 그립니다.
- fx/leaf_front.webp: 그릇의 앞쪽 바깥 벽. 배보다 나중에 그려 배 밑을 감쌉니다.

실행: python3 tool/make_items.py   (app 폴더에서)
필요: Pillow, numpy
"""

import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / 'assets' / 'images' / 'river_lantern' / 'common' / 'fx'


def vec(*c):
    return np.array(c, float)


LIGHT = vec(-.35, -.62, .70) / np.linalg.norm((-.35, -.62, .70))


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ramp(t, colors):
    colors = np.array(colors, float)
    t = np.clip(t, 0, 1) * (len(colors) - 1)
    i = np.minimum(np.asarray(t).astype(int), len(colors) - 2)
    f = (t - i)[..., None]
    return colors[i] * (1 - f) + colors[i + 1] * f


def grain(w, h, seed):
    """한지 결: 부드러운 얼룩과 짧은 섬유. 0 근처의 값."""
    r = np.random.default_rng(seed)
    out = np.zeros((h, w))
    for s, k in ((3, .35), (9, .35), (40, .5)):
        im = Image.fromarray((r.random((h // s + 2, w // s + 2)) * 255).astype('uint8'))
        out += k * (np.asarray(im.resize((w, h), Image.BICUBIC)) / 255 - .5)
    fibers = Image.new('L', (w, h), 0)
    d = ImageDraw.Draw(fibers)
    for _ in range(w * h // 2200):
        x, y, a, n = r.random() * w, r.random() * h, r.random() * 6.3, r.random() * 22 + 8
        b = a + r.normal() * .5
        mx, my = x + math.cos(a) * n, y + math.sin(a) * n
        d.line([(x, y), (mx, my), (mx + math.cos(b) * n, my + math.sin(b) * n)], fill=int(60 + r.random() * 90))
    return out + np.asarray(fibers.filter(ImageFilter.GaussianBlur(.7))) / 255 * .35


def save(rgb, alpha, size, name):
    """투명한 가장자리에 검은 테가 생기지 않게 알파를 곱한 채로 줄입니다."""
    rgb, alpha = np.clip(rgb, 0, 255), np.clip(alpha, 0, 1)
    ch = [rgb[..., i] * alpha for i in range(3)] + [alpha * 255]
    q = np.dstack([np.asarray(Image.fromarray(c.astype('float32')).resize(size, Image.LANCZOS)) for c in ch])
    a = np.clip(q[..., 3:], 0, 255)
    q[..., :3] = np.where(a > .5, q[..., :3] / np.maximum(a, 1e-3) * 255, 0)
    p = OUT / f'{name}.webp'
    Image.fromarray(np.clip(q, 0, 255).astype('uint8'), 'RGBA').save(p, 'WEBP', quality=90, method=6)
    print(p.name, size, p.stat().st_size)


def pebble():
    """넓은 윗면(top)과 둘레(rim)를 잇는 접힌 면들. 가로 1 = 430px, 세로 1 = 262px."""
    w, h = 880, 560
    rim = [(-.98, .02), (-.72, -.62), (-.16, -.95), (.46, -.86), (.92, -.34), (.97, .22), (.55, .78), (-.08, .94), (-.66, .68)]
    top = [(-.52, -.10), (-.10, -.56), (.44, -.42), (.52, .06), (.02, .30)]
    r = [(*p, 0.) for p in rim]
    t = [(*p, .62) for p in top]
    faces = [t]
    # 윗면의 꼭짓점마다 맞닿는 둘레 꼭짓점의 범위
    spans = [(8, 10), (1, 3), (3, 4), (4, 6), (6, 8)]
    for i, (a, b) in enumerate(spans):
        faces += [[t[i], r[k % 9], r[(k + 1) % 9]] for k in range(a, b)]
        faces.append([t[i], r[b % 9], t[(i + 1) % 5]])
    color, mask, crease = Image.new('RGB', (w, h)), Image.new('L', (w, h)), Image.new('L', (w, h))
    dc, dm, de = map(ImageDraw.Draw, (color, mask, crease))
    for f in faces:
        a, b, c = map(np.array, f[:3])
        n = np.cross(b - a, c - a)
        n = n / np.linalg.norm(n) * (1 if n[2] > 0 else -1)
        lit = (np.clip(n @ LIGHT, 0, 1) - .05) / .95
        fill = ramp(np.array([lit]), ((176, 140, 108), (214, 182, 142), (242, 222, 184), (255, 248, 228)))[0]
        ps = [(w / 2 + x * 430, h / 2 + y * 262) for x, y, _ in f]
        dc.polygon(ps, fill=tuple(int(v) for v in fill))
        dm.polygon(ps, fill=255)
        de.line(ps + ps[:1], fill=255, width=5)
    fall = np.linspace(-1, 1, w)[None, :] * 8 + np.linspace(-1, 1, h)[:, None] * 14
    col = (np.asarray(color).astype(float) - fall[..., None]) * (1 + .24 * grain(w, h, 1))[..., None]
    e = np.asarray(crease.filter(ImageFilter.GaussianBlur(2)))[..., None] / 255
    col += (vec(255, 252, 238) - col) * .62 * e
    save(col, np.asarray(mask.filter(ImageFilter.GaussianBlur(1.2))) / 255, (88, 56), 'pebble')


def cup():
    """반지름 1 = 480px. 가장자리로 갈수록 물결치며 솟는 그릇을 비스듬히 봅니다."""
    k, w, h, cx, cy = 480, 1200, 1000, 600, 670
    nr, nt, veins = 60, 420, 11

    def point(rho, t):
        rise = smooth(.40, .92, rho)
        e = rho * (1 - .10 * rise) * (1 + .02 * math.sin(7 * t))
        return e * math.cos(t), e * math.sin(t), .62 * rise * (1 + .16 * math.sin(5 * t + .7) + .10 * math.sin(8 * t + 2))

    p = np.array([[point(i / nr, j * 2 * math.pi / nt) for j in range(nt + 1)] for i in range(nr + 1)])
    sx = cx + p[..., 0] * k
    sy = cy + p[..., 1] * k * .6 - p[..., 2] * k * .8
    light = vec(-.4, -.35, .85) / np.linalg.norm((-.4, -.35, .85))
    layers = [Image.new('RGBA', (w, h)) for _ in range(2)]
    draws = [ImageDraw.Draw(im) for im in layers]
    # 먼 쪽부터 그립니다. 화면에서 뒤집힌 조각이 앞쪽 벽의 바깥면입니다.
    for i, j in sorted(((i, j) for i in range(nr) for j in range(nt)), key=lambda c: p[c][1]):
        outer = ((sx[i + 1, j] - sx[i, j]) * (sy[i + 1, j + 1] - sy[i, j])
                 - (sy[i + 1, j] - sy[i, j]) * (sx[i + 1, j + 1] - sx[i, j])) < 0
        n = np.cross(p[i + 1, j] - p[i, j], p[i + 1, j + 1] - p[i, j])
        n /= np.linalg.norm(n) + 1e-9
        rho, v = (i + .5) / nr, ((j + .5) / nt * veins) % 1
        fold = 1 if v < .5 else -1  # 잎맥 양쪽이 접힌 종이처럼 조금 다른 밝기
        if outer:
            base = vec(126, 166, 112) * .55 + vec(176, 198, 132) * .45 * smooth(.6, 1, rho)
            shade = .72 + .36 * max(0, n @ vec(0, .75, -.4)) + .05 * fold
        else:
            base = ramp(np.array([rho]), ((182, 196, 104), (96, 150, 96), (50, 114, 88), (58, 126, 94)))[0]
            shade = .62 + .5 * max(0, n @ light) + .07 * fold
        away = min(v, 1 - v) / veins * 2 * math.pi * rho
        vein = math.exp(-(away / (.02 * (1.3 - rho))) ** 2) * (.55 if outer else .9) * (1 - smooth(.88, .96, rho))
        vein = max(vein, math.exp(-(rho / .06) ** 2))
        col = base * shade * (1 - vein) + vec(238, 206, 112) * vein
        if rho > .965:
            col = vec(222, 232, 160)
        fill = tuple(int(c) for c in np.clip(col, 0, 255)) + (255,)
        quad = [(sx[c], sy[c]) for c in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]
        draws[int(outer)].polygon(quad, fill=fill, outline=fill)
    g = grain(w, h, 2)
    # 자르는 자리(px). lib/items.dart의 _leafBack, _leafFront와 같습니다.
    for im, box, name in zip(layers, ((150, 160, 1050, 808), (168, 360, 1032, 808)), ('leaf_back', 'leaf_front')):
        a = np.asarray(im.filter(ImageFilter.GaussianBlur(1.6))).astype(float)
        x0, y0, x1, y1 = box
        assert a[..., 3].sum() == a[y0:y1, x0:x1, 3].sum(), f'{name}이 잘림'
        rgb = a[..., :3] * (1 + .30 * g)[..., None]
        save(rgb[y0:y1, x0:x1], a[y0:y1, x0:x1, 3] / 255, ((x1 - x0) // 4, (y1 - y0) // 4), name)


pebble()
cup()
