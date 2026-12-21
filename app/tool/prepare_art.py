"""원본 그림(art/river_lantern, art/river_lantern_boats, art/river_lantern_moon_post)을 앱용 그림(app/assets/images/river_lantern)으로 만듭니다.

하는 일
- 화면에 그려지는 크기의 약 3배(고해상도 폰 기준)로 줄입니다. 큰 그림을 작게 그리면 움직일 때 자글거리고
  메모리도 많이 듭니다.
- 강둑 띠는 위아래 끝을 겹쳐 섞어, 이어 붙여도 이음새가 보이지 않게 만듭니다.
- WebP로 저장해 앱 용량을 줄입니다.

실행: python3 tool/prepare_art.py   (app 폴더에서)
필요: Pillow, numpy
"""

from pathlib import Path

import numpy as np
from PIL import Image

APP = Path(__file__).resolve().parent.parent
SRC = APP.parent / 'art' / 'river_lantern' / 'assets' / 'images' / 'river_lantern'
OUT = APP / 'assets' / 'images' / 'river_lantern'
BOATS = APP.parent / 'art' / 'river_lantern_boats' / 'assets' / 'images' / 'river_lantern' / 'boats'
LETTER = APP.parent / 'art' / 'river_lantern_moon_post' / 'assets' / 'images' / 'river_lantern' / 'moonlight'

# 이름: 결과 그림의 긴 변(px). None이면 원본 크기 그대로.
# 게임에서 그리는 크기(논리 px)의 약 3배입니다. 숫자는 lib/theme.dart의 그리기 크기와 맞춰 둡니다.
THEMED = {
    'boat': 180,          # 폭 56
    'lantern': 100,       # 높이 30
    'rock': 156,          # 폭 최대 50
    'log': 360,           # 높이 26 → 원본 비율로 폭 약 110
    'water': 1460,        # 긴 변(세로) 기준. 폭 약 770px, 화면 전체 폭에 맞춰 반복
    'bank_left': None,    # 원본 폭이 이미 작음(112~176px)
    'bank_right': None,
    'hud': None, 'button': None, 'lives_panel': None, 'combo_panel': None,
    # 강둑 장식
    'willow': 400, 'reeds': 360, 'lotus': 260, 'moon_reflection': 441,
    'lily_pads': 240, 'lotus_coral': 180, 'lotus_peach': 180, 'paper_ripple': 340,
    'hanok': 330, 'maple': 330, 'persimmon': 300, 'stone_lamp': 180, 'bridge': 1400,
}
COMMON = {
    'fx/glow': 210, 'fx/reflection': 120, 'fx/wake': 200, 'fx/ripple': 160,
    'fx/foam': 160, 'fx/firefly': 48,
    'ui/life_on': None, 'ui/life_off': None, 'ui/timer_fill': None, 'ui/timer_track': None,
    'ui/sound_on': None, 'ui/sound_off': None, 'ui/pause': None, 'ui/resume': None,
}
# 첫 편지 그림(달빛 테마). 캔버스를 자르지 않아 원본 좌표(창문 중심 643,768 등)가 비율 그대로 유지됩니다.
# 집은 화면 폭 약 78, 별은 최대 약 40, 편지지는 폭 최대 약 340으로 그립니다.
LETTER_ART = {'house_off': 300, 'house_on': 300, 'star': 128, 'letter_paper': 1050}

# 레벨별 배(boats/<테마>/lvNNN_<층>.png)의 층별 긴 변. 화면에서 배 폭 56, 물결 폭 70, 발광 112×96으로 그립니다.
# 발광은 흐린 빛이라 작게 줄여도 차이가 없습니다.
BOAT_LAYERS = {'boat': 200, 'wake': 240, 'glow': 224}

# 위아래로 이어 붙여 반복하는 그림과 이음새를 섞는 높이(원본 px).
SEAMLESS = {'bank_left': 220, 'bank_right': 220, 'water': 180}

# 강둑 띠의 화면 가장자리 쪽 끝을 이 폭(원본 px)만큼 서서히 투명하게 만들어, 띠가 끝나는 곳에 세로 경계선이 생기지 않게 합니다.
FEATHER = 30

# 반복 그림으로 만들기 전에 위쪽을 잘라낼 높이(원본 px).
# 달빛 왼쪽 강둑 맨 위의 버들가지는 반복하면 이음새에 반투명하게 겹쳐 보입니다. 버들가지는 따로 배치합니다.
CROP_TOP = {('moonlight', 'bank_left'): 470}

# 고운 종이 결이 뭉개지지 않도록 수면은 화질을 높여 저장합니다.
QUALITY = {'water': 97}


def resize(im: Image.Image, longest):
    if longest is None or max(im.size) <= longest:
        return im
    k = longest / max(im.size)
    return im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)


def seamless_vertical(im: Image.Image, overlap: int) -> Image.Image:
    """아래 끝이 위 끝으로 자연스럽게 이어지는 반복 그림을 만듭니다. 높이는 overlap만큼 줄어듭니다."""
    a = np.asarray(im.convert('RGBA')).astype(np.float64) / 255
    # 반투명 가장자리에 색이 번지지 않도록 알파를 곱한 상태에서 섞습니다.
    a[..., :3] *= a[..., 3:4]
    h = a.shape[0]
    t = a[overlap:h].copy()
    n = t.shape[0]
    w = np.linspace(0, 1, overlap)[:, None, None]
    t[n - overlap:] = a[h - overlap:h] * (1 - w) + a[0:overlap] * w
    alpha = t[..., 3:4]
    t[..., :3] = np.where(alpha > 1e-6, t[..., :3] / np.maximum(alpha, 1e-6), 0)
    return Image.fromarray(np.clip(t * 255 + .5, 0, 255).astype(np.uint8), 'RGBA')


def feather_outer(im: Image.Image, width: int, left: bool) -> Image.Image:
    a = np.asarray(im.convert('RGBA')).astype(np.float64)
    ramp = np.linspace(0, 1, width)
    if left:
        a[:, :width, 3] *= ramp[None, :]
    else:
        a[:, -width:, 3] *= ramp[::-1][None, :]
    return Image.fromarray(np.clip(a + .5, 0, 255).astype(np.uint8), 'RGBA')


def clear_faint(im: Image.Image, below: int = 8) -> Image.Image:
    """눈에 보이지 않는 아주 옅은 픽셀(알파 below 미만)을 완전히 투명하게 만듭니다."""
    a = np.asarray(im.convert('RGBA')).copy()
    a[a[..., 3] < below] = 0
    return Image.fromarray(a, 'RGBA')


def save(im: Image.Image, path: Path, lossless=False, quality=90):
    path.parent.mkdir(parents=True, exist_ok=True)
    if im.mode not in ('RGB', 'RGBA'):
        im = im.convert('RGBA')
    im.save(path, 'WEBP', quality=quality, method=6, lossless=lossless, exact=False)


def main():
    total = 0
    for theme in ('moonlight', 'hanji', 'festival'):
        for f in sorted((SRC / theme).glob('*.png')):
            name = f.stem
            if name not in THEMED:
                raise SystemExit(f'처리 규칙이 없는 그림: {f}')
            im = Image.open(f)
            top = CROP_TOP.get((theme, name), 0)
            if top:
                im = im.crop((0, top, im.width, im.height))
            if name in SEAMLESS:
                im = seamless_vertical(im, SEAMLESS[name])
            if name in ('bank_left', 'bank_right'):
                im = feather_outer(im, FEATHER, left=name == 'bank_left')
            im = resize(im, THEMED[name])
            out = OUT / theme / f'{name}.webp'
            # 작은 UI 판은 무손실로 저장해 가장자리를 깨끗하게 둡니다.
            save(im, out, lossless=name in ('hud', 'button', 'lives_panel', 'combo_panel'),
                 quality=QUALITY.get(name, 90))
            total += out.stat().st_size
            print(f'{out.relative_to(APP)}  {im.size[0]}x{im.size[1]}  {out.stat().st_size // 1024}KB')
    for name, longest in LETTER_ART.items():
        im = resize(clear_faint(Image.open(LETTER / f'{name}.png')), longest)
        out = OUT / 'moonlight' / f'{name}.webp'
        save(im, out, quality=92)
        total += out.stat().st_size
        print(f'{out.relative_to(APP)}  {im.size[0]}x{im.size[1]}  {out.stat().st_size // 1024}KB')
    for key, longest in COMMON.items():
        im = resize(Image.open(SRC / 'common' / f'{key}.png'), longest)
        out = OUT / 'common' / f'{key}.webp'
        save(im, out, lossless=key.startswith('ui/'))
        total += out.stat().st_size
        print(f'{out.relative_to(APP)}  {im.size[0]}x{im.size[1]}  {out.stat().st_size // 1024}KB')
    for theme in ('moonlight', 'hanji', 'festival'):
        for f in sorted((BOATS / theme).glob('lv*.png')):
            layer = f.stem.split('_', 1)[1]
            if layer not in BOAT_LAYERS:
                raise SystemExit(f'처리 규칙이 없는 그림: {f}')
            im = resize(Image.open(f), BOAT_LAYERS[layer])
            out = OUT / 'boats' / theme / f'{f.stem}.webp'
            save(im, out, quality=92)
            total += out.stat().st_size
            print(f'{out.relative_to(APP)}  {im.size[0]}x{im.size[1]}  {out.stat().st_size // 1024}KB')
    print(f'합계 {total / 1024 / 1024:.2f}MB')


if __name__ == '__main__':
    main()
