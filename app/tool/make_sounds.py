"""웹 버전(index.html)의 Web Audio 효과음을 같은 소리의 WAV 파일로 만듭니다.

실행: python3 tool/make_sounds.py  (app 폴더에서)
결과: assets/audio/*.wav
"""
import math, os, random, struct, wave

SR = 44100
MASTER = 0.8
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'audio')


def buf(sec):
    return [0.0] * int(SR * sec)


def env(i, n, att, vol):
    """지수형 엔벨로프: 0.0001 -> vol (att초) -> 0.0001 (끝)."""
    t = i / SR
    dur = n / SR
    if t < att:
        return 0.0001 * (vol / 0.0001) ** (t / att)
    return vol * (0.0001 / vol) ** ((t - att) / max(dur - att, 1e-6))


def osc(kind, phase):
    p = phase % 1.0
    if kind == 'sine':
        return math.sin(2 * math.pi * p)
    if kind == 'triangle':
        return 4 * abs(p - 0.5) - 1
    raise ValueError(kind)


def tone(out, f, dur, kind='sine', vol=0.2, when=0.0, slide=None):
    start = int(when * SR)
    n = int(dur * SR)
    phase = 0.0
    for i in range(n):
        if start + i >= len(out):
            break
        ff = f * (slide / f) ** (i / n) if slide else f
        phase += ff / SR
        out[start + i] += osc(kind, phase) * env(i, n, 0.012, vol)


def lowpass(xs, cutoff):
    rc = 1 / (2 * math.pi * cutoff)
    a = (1 / SR) / (rc + 1 / SR)
    y = 0.0
    res = []
    for x in xs:
        y += a * (x - y)
        res.append(y)
    return res


def thud(out, vol, when=0.0):
    n = int(SR * 0.35)
    noise = [(random.random() * 2 - 1) * (1 - i / n) ** 2 for i in range(n)]
    noise = lowpass(lowpass(noise, 500), 500)
    start = int(when * SR)
    for i, v in enumerate(noise):
        if start + i < len(out):
            out[start + i] += v * vol * 2.2


def save(name, xs):
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b''.join(struct.pack('<h', int(max(-1, min(1, v * MASTER)) * 32767)) for v in xs))


random.seed(7)

s = buf(0.45)
tone(s, 523, 0.16, 'triangle', 0.16)
tone(s, 784, 0.3, 'triangle', 0.16, 0.1)
save('start.wav', s)

NOTES = [523, 587, 659, 784, 880, 1047, 1175, 1319]
for i, f in enumerate(NOTES):
    s = buf(0.4)
    tone(s, f, 0.22, 'triangle', 0.17)
    tone(s, f * 1.5, 0.3, 'sine', 0.08, 0.06)
    save(f'coin{i}.wav', s)

s = buf(0.5)
thud(s, 0.9)
tone(s, 160, 0.4, 'sine', 0.35, 0, 55)
save('hit.wav', s)

s = buf(1.4)
thud(s, 0.7)
tone(s, 440, 0.28, 'triangle', 0.16, 0.15)
tone(s, 370, 0.28, 'triangle', 0.16, 0.37)
tone(s, 294, 0.7, 'triangle', 0.16, 0.59)
save('over.wav', s)

s = buf(0.75)
for i, f in enumerate([523, 659, 784, 1047]):
    tone(s, f, 0.3, 'triangle', 0.14, i * 0.1)
save('best.wav', s)

# 아슬아슬: 짧게 스치는 바람 소리 + 높은 맑은 음
s = buf(0.35)
n = int(SR * 0.22)
g = random.Random(11)  # 강물 소리가 바뀌지 않도록 따로 씀
noise = [(g.random() * 2 - 1) for _ in range(n)]
lo = lowpass(noise, 3000)
lo2 = lowpass(noise, 900)
for i in range(n):
    k = i / n
    s[i] += (lo[i] - lo2[i]) * math.sin(math.pi * k) * 0.5
tone(s, 1568, 0.18, 'sine', 0.07, 0.06)
save('graze.wav', s)

# 구간 전환: 부드러운 세 음 아르페지오
s = buf(0.8)
for i, f in enumerate([659, 784, 988]):
    tone(s, f, 0.4, 'triangle', 0.1, i * 0.12)
save('section.wav', s)

# 연속 배율 상승: 짧게 두 음 올라감
s = buf(0.45)
tone(s, 784, 0.12, 'triangle', 0.15)
tone(s, 1047, 0.25, 'triangle', 0.15, 0.08)
tone(s, 1568, 0.22, 'sine', 0.05, 0.08)
save('combo.wav', s)

# 강물 소리는 tool/make_music.py에서 길게 만듭니다. 뒤에 나오는 소리의 난수 순서가 바뀌지 않게 쓰던 만큼만 넘깁니다.
for _ in range(SR * 4 + SR // 2):
    random.random()

# 레벨 업: 위로 오르는 다섯 음 + 맑은 여운. 강물 소리 뒤에 만들어 다른 소리의 난수 순서를 바꾸지 않음
s = buf(1.3)
for i, f in enumerate([523, 659, 784, 1047, 1319]):
    tone(s, f, 0.32, 'triangle', 0.12, i * 0.08)
tone(s, 1568, 0.8, 'sine', 0.06, 0.4)
tone(s, 2093, 0.6, 'sine', 0.035, 0.48)
save('levelup.wav', s)

# 뱃고동: 낮고 둥근 소리가 짧게 두 번("뿌뿌")
s = buf(1.1)
for when in (0.0, 0.42):
    tone(s, 147, 0.32, 'triangle', 0.22, when)
    tone(s, 294, 0.32, 'sine', 0.08, when)
    tone(s, 220, 0.3, 'sine', 0.05, when + 0.01)
save('horn.wav', lowpass(s, 1200))

# 별이 창문에 닿음: 맑게 반짝이며 올라가는 네 음
s = buf(1.2)
for i, f in enumerate([1047, 1319, 1568, 2093]):
    tone(s, f, 0.5, 'sine', 0.07, i * 0.07)
tone(s, 2637, 0.7, 'sine', 0.03, 0.3)
save('star.wav', s)

# 풍경(두 번째 편지): 놋쇠 방울처럼 배음이 어긋난 맑은 소리. 미·솔·도 세 음.
def bell(out, f, when=0.0, vol=0.11):
    for mul, v, dur in ((1, 1.0, 1.6), (2.76, .45, .9), (5.4, .22, .5), (8.93, .1, .3)):
        tone(out, f * mul, dur, 'sine', vol * v, when)
    tone(out, f * 1.003, 1.6, 'sine', vol * .5, when)  # 살짝 어긋난 음으로 떨림


BELLS = [659, 784, 1047]
for i, f in enumerate(BELLS):
    s = buf(1.8)
    bell(s, f)
    save(f'bell{i + 1}.wav', s)

# 소리를 되찾은 풍경: 세 음이 차례로(0.28초 간격, 화면의 물결 고리와 같은 간격)
s = buf(2.5)
for i, f in enumerate(BELLS):
    bell(s, f, i * 0.28, 0.1)
save('chime.wav', s)

# 다리에 등을 거는 소리: 낮은 북 한 번과 따뜻하게 쌓이는 화음(도·솔·도·미)
s = buf(2.2)
tone(s, 98, .35, 'sine', .22, 0)
for i, f in enumerate([262, 392, 523, 659]):
    tone(s, f, 1.5, 'triangle', .09, .08 + i * .09)
    tone(s, f * 2, .8, 'sine', .03, .08 + i * .09)
save('lamp.wav', s)

# 물수제비: 돌이 물을 튀기며 나아가는 '퐁, 퐁, 퐁, 퐁'. 간격은 화면의 돌이 물에 닿는 간격(70px / 640px/s)과 같습니다.
s = buf(0.9)
for i, v in enumerate([.2, .17, .13, .09]):
    f = 430 + i * 70
    tone(s, f, .13, 'sine', v, i * 70 / 640, slide=f * 2.1)
    tone(s, f * 2.5, .06, 'sine', v * .25, i * 70 / 640)
save('skip.wav', s)

# 장애물이 치워지는 물보라: 부드러운 첨벙과 맑은 물방울 둘
s = buf(0.6)
thud(s, .5)
tone(s, 300, .16, 'sine', .16, 0, slide=720)
tone(s, 880, .1, 'sine', .07, .1, slide=1500)
tone(s, 1175, .1, 'sine', .05, .19, slide=1900)
save('splash.wav', s)

# 연잎: 배를 감싸는 따뜻한 두 음
s = buf(0.9)
tone(s, 392, .5, 'triangle', .12)
tone(s, 587, .65, 'triangle', .11, .11)
tone(s, 1175, .4, 'sine', .03, .11)
save('leaf.wav', s)

# 급류: 밀려왔다 잦아드는 물소리. 물방울이 점점 높아지며 몇 번 섞입니다.
n = int(SR * 2.4)
raw = [random.random() * 2 - 1 for _ in range(n)]
hi, lo = lowpass(lowpass(raw, 1500), 1500), lowpass(raw, 220)
s = [(a - b) * .9 * math.sin(math.pi * (i / n) ** .6) ** 2 for i, (a, b) in enumerate(zip(hi, lo))]
for i, f in enumerate([392, 494, 587, 784]):
    tone(s, f, .22, 'sine', .07, .08 + i * .11, slide=f * 1.5)
save('rapids.wav', s)

# 소용돌이: 두 번 감기며 빨라지는 물소리와, 빨려 들며 낮아지는 음. 끝나는 때(1.1초)에 배가 튀어 오릅니다.
n = int(SR * 1.15)
raw = [random.random() * 2 - 1 for _ in range(n)]
hi, lo = lowpass(lowpass(raw, 1300), 1300), lowpass(raw, 200)
s = buf(1.2)
phase = 0.0
for i in range(n):
    q = i / n
    turn = math.cos(4 * math.pi * q ** 1.35)
    fade = min(1, q / .08) * min(1, (1 - q) / .1)
    s[i] += (hi[i] - lo[i]) * (.62 - .38 * turn) * (.55 + .45 * q) * fade
    phase += (560 * (240 / 560) ** q + 38 * turn) / SR
    s[i] += .085 * math.sin(2 * math.pi * phase) * fade
save('whirl.wav', s)
print('done')
