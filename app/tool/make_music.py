"""구간별 배경음악을 만듭니다. 모두 코드로 합성한 소리라 외부 음원과 저작권 문제가 없습니다.

실행: python3 tool/make_music.py  (app 폴더에서, numpy와 ffmpeg 필요)
결과: assets/audio/music/{moonlight,hanji,festival,river}.mp3

음은 도·레·미·솔·라만 씁니다. 등불을 모으는 소리(make_sounds.py의 NOTES)와 같은 음계라, 언제 모아도 음악과 어울립니다.
곡의 처음과 끝은 조용히 비워 둡니다. 그 사이를 강물 소리가 이어 주므로 반복되는 자리가 튀지 않습니다.
음원을 바꾸려면 같은 이름의 mp3로 덮어쓰면 됩니다.
"""
import os, subprocess, sys, tempfile, wave
import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'audio', 'music')
LEAD = .7  # 곡 앞의 여백(초)
SEMI = {'C': 0, 'D': 2, 'E': 4, 'G': 7, 'A': 9}


def hz(name):
    return 440 * 2 ** ((SEMI[name[0]] + 12 * (int(name[1]) + 1) - 69) / 12)


class Song:
    def __init__(self, bpm, beats, seed):
        self.beat = 60 / bpm
        self.n = int(SR * (LEAD + beats * self.beat))
        self.dry = np.zeros((2, self.n))
        self.rng = np.random.default_rng(seed)

    def add(self, when, x, pan=0.0):
        """when(박)에 소리 x를 놓습니다. pan은 -1(왼쪽)~1(오른쪽)."""
        i = int((LEAD + when * self.beat) * SR)
        x = x[: max(0, self.n - i)]
        a = (pan + 1) * np.pi / 4
        self.dry[0, i : i + len(x)] += x * np.cos(a)
        self.dry[1, i : i + len(x)] += x * np.sin(a)

    def pluck(self, when, note, vel=1.0, dur=3.6, pan=0.0, bend=True):
        """가야금처럼 뜯는 소리: 높은 배음이 먼저 사라지고, 긴 음은 뒤로 갈수록 살짝 떨립니다(농현)."""
        f = hz(note)
        t = np.arange(int(dur * SR)) / SR
        cents = 14 * np.exp(-t / .03)
        if bend and dur > 3:
            cents = cents + 13 * np.clip((t - .35) / .8, 0, 1) * np.exp(-t / 2.2) * np.sin(2 * np.pi * 4.6 * t)
        phase = 2 * np.pi * np.cumsum(f * 2 ** (cents / 1200)) / SR
        x = np.zeros_like(t)
        for k in range(1, 10):
            if f * k > 9000:
                break
            amp = np.abs(np.sin(np.pi * k * .18)) / k ** 1.35  # 줄의 18% 자리를 뜯음
            x += amp * np.sin(phase * k * (1 + .00012 * k * k)) * np.exp(-t * (.95 + .42 * k) * (f / 330) ** .35)
        x *= np.clip(t / .004, 0, 1) * np.clip((dur - t) / .4, 0, 1)
        self.add(when + self.rng.uniform(-.012, .012), .30 * vel * x, pan)

    def flute(self, when, note, beats, vel=1.0, pan=.15):
        """대금처럼 부는 소리: 숨소리가 조금 섞이고 천천히 떨립니다."""
        f = hz(note)
        dur = beats * self.beat
        t = np.arange(int(dur * SR)) / SR
        cents = -25 * np.exp(-t / .09) + 11 * np.clip((t - .4) / .7, 0, 1) * np.sin(2 * np.pi * 4.9 * t)
        ph = 2 * np.pi * np.cumsum(f * 2 ** (cents / 1200)) / SR
        x = np.sin(ph) + .22 * np.sin(2 * ph) + .07 * np.sin(3 * ph)
        breath = np.convolve(self.rng.standard_normal(len(t)), np.ones(9) / 9, 'same')
        x = x + .05 * breath
        env = np.clip(t / .16, 0, 1) ** 1.5 * np.clip((dur - t) / .45, 0, 1) ** 1.5
        self.add(when, .085 * vel * x * env, pan)

    def pad(self, when, notes, beats, vel=1.0):
        """밑에 깔리는 낮은 울림. 천천히 차올랐다가 사라집니다."""
        dur = beats * self.beat
        t = np.arange(int(dur * SR)) / SR
        env = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 1.2
        for i, note in enumerate(notes):
            f = hz(note)
            for side, det in ((-.5, .9985), (.5, 1.0015)):
                p = 2 * np.pi * f * det * t
                self.add(when, .034 * vel * env * (np.sin(p) + .28 * np.sin(2 * p) + .08 * np.sin(3 * p)), side)

    def bell(self, when, note, vel=1.0, pan=0.0):
        """멀리서 울리는 풍경."""
        f = hz(note)
        t = np.arange(int(2.6 * SR)) / SR
        x = sum(v * np.sin(2 * np.pi * f * m * t) * np.exp(-t / d) for m, v, d in ((1, 1, .9), (2.76, .3, .4), (5.4, .08, .2)))
        self.add(when, .035 * vel * x * np.clip(t / .003, 0, 1), pan)

    def drum(self, when, vel=1.0, high=False, pan=0.0):
        """부드러운 장구: 낮은 북편과 가벼운 채편."""
        t = np.arange(int(.5 * SR)) / SR
        if high:
            nz = np.convolve(self.rng.standard_normal(len(t)), np.ones(6) / 6, 'same')
            x = .5 * nz * np.exp(-t / .018) + .5 * np.sin(2 * np.pi * 330 * t) * np.exp(-t / .035)
            self.add(when, .075 * vel * x, pan)
        else:
            p = 2 * np.pi * np.cumsum(78 + 42 * np.exp(-t / .03)) / SR
            self.add(when, .20 * vel * np.sin(p) * np.exp(-t / .13) * np.clip(t / .003, 0, 1), pan)

    def mix(self, wet):
        """넓은 밤 강의 울림을 더하고, 처음과 끝을 조용히 비웁니다."""
        m = int(2.6 * SR)
        t = np.arange(m) / SR
        out = np.zeros_like(self.dry)
        size = 1 << int(np.ceil(np.log2(self.n + m)))
        freq = np.fft.rfftfreq(size, 1 / SR)
        soft = 1 / (1 + (freq / 2600) ** 2)  # 울림은 어둡게
        cut = freq ** 2 / (freq ** 2 + 140 ** 2)
        for c in range(2):
            ir = self.rng.standard_normal(m) * np.exp(-t / .62) * np.clip(t / .02, 0, 1)
            ir /= np.sqrt(np.sum(ir ** 2))
            tail = np.fft.irfft(np.fft.rfft(self.dry[c], size) * np.fft.rfft(ir, size) * soft * cut, size)[: self.n]
            out[c] = self.dry[c] + wet * tail
        out[:, -int(1.6 * SR):] *= np.linspace(1, 0, int(1.6 * SR)) ** 1.5
        return out


def moonlight():
    """달빛 갈대밭: 뜯는 소리 몇 개와 긴 여백."""
    s = Song(58, 48, 1)
    for w, ch in ((0, ('C3', 'G3')), (11, ('A2', 'E3')), (23, ('G2', 'D3')), (34, ('C3', 'G3', 'E4'))):
        s.pad(w, ch, 13)
    for w, n, v in ((1, 'G4', .8), (2.5, 'A4', .7), (4, 'C5', .95), (8, 'A4', .7), (9.5, 'G4', .65), (11, 'E4', .9),
                    (15.5, 'D4', .7), (17, 'E4', .7), (18.5, 'G4', .9), (22.5, 'E4', .65), (24, 'D4', .75), (25.5, 'C4', .9),
                    (30, 'E4', .65), (31, 'G4', .7), (32.5, 'A4', .95), (36, 'G4', .7), (37.5, 'E4', .65), (39, 'D4', .7),
                    (40.5, 'C4', .9)):
        s.pluck(w, n, v, 4.2, -.2)
    for w, n in ((1, 'C3'), (4, 'G3'), (11, 'A2'), (18.5, 'D3'), (25.5, 'G2'), (32.5, 'A2'), (40.5, 'C3')):
        s.pluck(w, n, .75, 4.6, .15, bend=False)
    for w, n in ((6, 'G5'), (20.5, 'E5'), (34.5, 'C6')):
        s.bell(w, n, .55, .5)
    return s.mix(.55)


def hanji():
    """연꽃 못: 물방울처럼 번갈아 오르내리는 소리와 풍경."""
    s = Song(66, 52, 2)
    chords = (('C3', 'G3', 'C4', 'E4', 'G4'), ('A2', 'E3', 'A3', 'C4', 'E4'), ('G2', 'D3', 'G3', 'D4', 'G4'), ('C3', 'E3', 'A3', 'C4', 'E4'))
    for bar in range(6):
        ch = chords[(0, 1, 2, 3, 1, 0)[bar]]
        w = bar * 8
        s.pad(w, ch[:2], 10, .8)
        for i, k in enumerate((0, 2, 3, 4, 3, 2)):
            s.pluck(w + .5 + i, ch[k], .42 + .1 * (i == 0), 2.8, -.35 + .14 * i, bend=False)
    for w, n, b in ((4.5, 'E5', 3), (7.5, 'D5', 2), (9.5, 'C5', 4), (17, 'A4', 2), (19, 'C5', 2), (21, 'D5', 4.5),
                    (28, 'G5', 2.5), (30.5, 'E5', 2), (32.5, 'D5', 2), (34.5, 'C5', 5), (41, 'A4', 2), (43, 'G4', 5)):
        s.flute(w, n, b, .8)
    for w, n in ((2, 'G5'), (14.5, 'C6'), (15, 'E6'), (26, 'D6'), (38.5, 'E6'), (39, 'C6'), (46, 'G5')):
        s.bell(w, n, .7, .45)
    return s.mix(.5)


def festival():
    """가을 축제: 멀리서 들리는 잔치. 장구가 느린 세 박으로 가볍게 받쳐 줍니다."""
    s = Song(92, 78, 3)
    roots = ('C3', 'C3', 'A2', 'A2', 'G2', 'G2', 'C3', 'C3', 'A2', 'G2', 'C3', 'C3')
    fifth = {'C3': 'G3', 'A2': 'E3', 'G2': 'D3'}
    for bar, r in enumerate(roots):
        w = bar * 6
        s.pad(w, (r, fifth[r]), 7.5, .7)
        s.pluck(w, r, .7, 2.6, .1, bend=False)
        s.pluck(w + 3, fifth[r], .5, 2.2, .1, bend=False)
        if 0 < bar < 11:
            s.drum(w, .85)
            s.drum(w + 2, .4, True, .3)
            s.drum(w + 3, .5)
            s.drum(w + 4, .35, True, .3)
            if bar % 2:
                s.drum(w + 5, .45, True, .3)
    tune = ((6, 'G4', .8), (8, 'A4', .7), (9, 'C5', .95), (12, 'D5', .8), (14, 'C5', .7), (15, 'A4', .9), (18, 'C5', .8),
            (20, 'A4', .65), (21, 'G4', .8), (24, 'E4', .75), (26, 'G4', .7), (27, 'A4', .95), (30, 'G4', .75), (32, 'E4', .65),
            (33, 'D4', .85), (36, 'E4', .75), (38, 'G4', .7), (39, 'C5', .95), (42, 'E5', .85), (44, 'D5', .7), (45, 'C5', .9),
            (48, 'A4', .8), (50, 'C5', .7), (51, 'A4', .8), (54, 'G4', .75), (56, 'E4', .65), (57, 'D4', .8), (60, 'E4', .7),
            (62, 'D4', .65), (63, 'C4', .95))
    for w, n, v in tune:
        s.pluck(w, n, v * .85, 2.8, -.2, bend=n[1] == '5')
    for w, n, b in ((36, 'G4', 3), (39, 'C5', 3), (42, 'E5', 2), (44, 'D5', 1), (45, 'C5', 3.5), (48, 'A4', 5)):
        s.flute(w, n, b, .5, .35)
    return s.mix(.42)


def even(x):
    """튀는 순간을 부드럽게 눌러 등불 소리를 덮지 않게 합니다(0.3초 평균 크기 기준, 큰 쪽만 약 1/3로)."""
    w = int(.3 * SR)
    pw = np.concatenate((np.zeros(w // 2 + 1), np.cumsum(np.mean(x ** 2, axis=0)), np.full(w - w // 2, 0)))
    pw[-(w - w // 2):] = pw[-(w - w // 2) - 1]
    env = np.sqrt(np.maximum(pw[w:w + x.shape[1]] - pw[: x.shape[1]], 0) / w) + 1e-9
    ref = np.median(env[env > env.max() * .1])
    return x * np.minimum(1, (env / ref) ** -.65)


def save(name, x, mono=False):
    os.makedirs(OUT, exist_ok=True)
    x = x if mono else level(even(x))
    with tempfile.TemporaryDirectory() as d:
        p = os.path.join(d, 'x.wav')
        with wave.open(p, 'wb') as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((x.T * 32767).astype('<i2').tobytes())
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', p, '-c:a', 'libmp3lame', '-b:a', '64k' if mono else '96k',
                        '-ac', '1' if mono else '2', '-map_metadata', '-1', os.path.join(OUT, name + '.mp3')], check=True)
    print(f'{name}: {x.shape[1] / SR:.1f}초, 최대 {20 * np.log10(np.abs(x).max()):.1f}dBFS')


def level(x):
    """세 곡의 크기를 맞춥니다(소리가 나는 부분의 평균 -24dBFS, 순간 최대 -3dBFS 이하)."""
    power = np.concatenate(([0], np.cumsum(np.mean(x ** 2, axis=0))))
    half = SR // 2
    frame = np.sqrt((power[half:] - power[:-half])[:: SR // 4] / half)
    rms = np.sqrt(np.mean(frame[frame > frame.max() * .1] ** 2))
    x = x * 10 ** (-24 / 20) / rms
    peak = np.abs(x).max()
    if peak > .7:
        x = x * .7 / peak
    return x


def river():
    """강물 소리 40초: 낮게 거른 잡음이 느린 물결처럼 커졌다 작아집니다. 처음과 끝은 잦아들어 반복되는 자리가 튀지 않습니다."""
    n = SR * 40
    noise = np.random.default_rng(11).uniform(-.02, .02, n)
    # 브라운 잡음(1/1.02씩 잦아드는 누적)과 700Hz 저역 통과를 한 번에 겁니다.
    rc = 1 / (2 * np.pi * 700)
    a = (1 / SR) / (rc + 1 / SR)
    x, b, y = np.empty(n), 0.0, 0.0
    for i, v in enumerate(noise.tolist()):
        b = (b + v) / 1.02
        y += a * (b - y)
        x[i] = y
    t = np.arange(n) / SR
    x *= 1 + .22 * np.sin(2 * np.pi * t / 9.1) + .12 * np.sin(2 * np.pi * t / 5.3 + 1)
    edge = np.clip(np.minimum(t, t[-1] - t) / 2.2, 0, 1)
    x *= .5 - .5 * np.cos(np.pi * edge)
    # 예전 4초짜리 강물 소리와 같은 크기(-20.4dBFS)로 맞춥니다.
    mid = x[4 * SR:-4 * SR]
    x *= 10 ** (RIVER_DB / 20) / np.sqrt(np.mean(mid ** 2))
    return np.stack([x, x])


RIVER_DB = -20.0
songs = {'moonlight': moonlight, 'hanji': hanji, 'festival': festival, 'river': river}
if __name__ == '__main__':
    for n in sys.argv[1:] or songs:
        save(n, songs[n](), mono=n == 'river')
