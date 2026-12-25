"""앱과 웹 버전에 넣을 글꼴을 만듭니다. 원본(art/fonts)에서 실제로 쓰는 글자만 남겨 용량을 줄입니다.

실행: python3 tool/make_fonts.py   (pip install fonttools brotli 필요)
결과: assets/fonts/*.ttf, 그리고 ../index.html의 "글꼴 시작"~"글꼴 끝" 사이

앱에 새 글자를 쓰면 다시 실행해야 합니다. 잊어도 test/release_test.dart가 알려 줍니다.
"""
import base64
import io
import re
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont

APP = Path(__file__).resolve().parent.parent
SRC = APP.parent / 'art' / 'fonts'
WEB = APP.parent / 'index.html'
# 라이선스 화면의 영문과 흔한 기호는 소스에 없어도 넣습니다.
LATIN = set(range(0x20, 0x7F)) | set(range(0xA0, 0x180)) | set(range(0x2010, 0x2027)) | {0x2060, 0x20AC, 0x2122}


def cut(name, chars, flavor=None):
    font = TTFont(SRC / f'{name}-Regular.ttf')
    o = subset.Options(layout_features=['*'], hinting=False, notdef_outline=True, name_IDs=['*'], name_languages=['*'], glyph_names=False)
    o.drop_tables += ['vhea', 'vmtx']  # 세로쓰기는 쓰지 않습니다.
    s = subset.Subsetter(o)
    s.populate(unicodes=chars)
    s.subset(font)
    font.flavor = flavor
    out = io.BytesIO()
    font.save(out)
    return out.getvalue()


used = {ord(c) for f in (APP / 'lib').rglob('*.dart') for c in f.read_text(encoding='utf-8')}
for name in ('Jua', 'GowunDodum'):
    data = cut(name, used | LATIN)
    (APP / 'assets' / 'fonts' / f'{name}-Regular.ttf').write_bytes(data)
    print(f'{name}: {(SRC / f"{name}-Regular.ttf").stat().st_size:,} → {len(data):,}바이트')

html = WEB.read_text(encoding='utf-8')
mark = re.compile(r'/\* 글꼴 시작.*?글꼴 끝 \*/', re.S)
assert len(mark.findall(html)) == 1
chars = {ord(c) for c in mark.sub('', html)} | set(range(0x20, 0x7F))
face = ['/* 글꼴 시작(app/tool/make_fonts.py가 만듦): Jua, Gowun Dodum. SIL Open Font License 1.1, https://openfontlicense.org',
        '   Copyright 2018 The BM JUA Project Authors / Copyright 2021 The Gowun Dodum Project Authors */']
for family, name in (('Jua', 'Jua'), ('Gowun Dodum', 'GowunDodum')):
    b = base64.b64encode(cut(name, chars, 'woff2')).decode()
    face.append(f'@font-face{{font-family:"{family}";font-display:block;src:url(data:font/woff2;base64,{b}) format("woff2")}}')
face.append('/* 글꼴 끝 */')
html = mark.sub(lambda _: '\n'.join(face), html)
WEB.write_text(html, encoding='utf-8')
print(f'index.html: {len(html.encode()):,}바이트')
