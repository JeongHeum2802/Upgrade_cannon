"""Upgrade Cannon 효과음과 배경음을 수식으로 직접 합성합니다 (외부 음원 없음, 저작권 걱정 없음).

실행: python tools/audio/make_sounds.py
결과: assets/audio/sfx/*.wav, assets/audio/music/*.wav (모노 16비트)
필요: numpy, scipy
"""
import os
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt, fftconvolve

SR = 32000
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio")
SFX_DIR = os.path.join(ROOT, "sfx")
MUSIC_DIR = os.path.join(ROOT, "music")
os.makedirs(SFX_DIR, exist_ok=True)
os.makedirs(MUSIC_DIR, exist_ok=True)
rng = np.random.default_rng(1234)


# ---------------------------------------------------------------------
# 기본 도구
# ---------------------------------------------------------------------

def t_axis(dur):
    return np.arange(int(dur * SR)) / SR


def note_hz(n):
    """MIDI 번호 → Hz"""
    return 440.0 * 2 ** ((n - 69) / 12)


def sweep(f0, f1, dur, curve=3.0):
    """f0 → f1 로 지수적으로 내려가는(올라가는) 사인 위상"""
    t = t_axis(dur)
    k = np.exp(-curve * t / dur)
    f = f1 + (f0 - f1) * k
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def env_exp(n, decay, attack=0.002):
    t = np.arange(n) / SR
    e = np.exp(-t / decay)
    a = int(attack * SR)
    if a > 0:
        e[:a] *= np.linspace(0, 1, a)
    return e


def noise(dur):
    return rng.uniform(-1, 1, int(dur * SR))


def filt(x, kind, freq, order=2):
    if kind == "band":
        sos = butter(order, [freq[0] / (SR / 2), freq[1] / (SR / 2)], btype="band", output="sos")
    else:
        sos = butter(order, freq / (SR / 2), btype=kind, output="sos")
    return sosfilt(sos, x)


def tri(phase):
    return 2 * np.abs(2 * (phase - np.floor(phase + 0.5))) - 1


def square(phase, duty=0.5):
    return np.where((phase % 1.0) < duty, 1.0, -1.0)


def saw(phase):
    return 2 * (phase % 1.0) - 1


def osc(kind, freq, dur, vib=0.0, vib_rate=5.5):
    t = t_axis(dur)
    f = freq * (1 + vib * np.sin(2 * np.pi * vib_rate * t))
    ph = np.cumsum(f) / SR
    if kind == "sine":
        return np.sin(2 * np.pi * ph)
    if kind == "tri":
        return tri(ph)
    if kind == "square":
        return square(ph)
    if kind == "saw":
        return saw(ph)
    raise ValueError(kind)


def bell(freq, dur, decay=0.4, bright=1.0):
    t = t_axis(dur)
    out = np.zeros_like(t)
    for k, (ratio, amp) in enumerate([(1, 1.0), (2, 0.5), (3, 0.25), (4.2, 0.15 * bright), (5.4, 0.08 * bright)]):
        out += amp * np.sin(2 * np.pi * freq * ratio * t) * np.exp(-t / (decay / (1 + k * 0.8)))
    return out * env_exp(len(t), dur, 0.002)


def pluck(freq, dur, decay=0.35):
    t = t_axis(dur)
    out = np.zeros_like(t)
    for k in range(1, 8):
        out += (1.0 / k) * np.sin(2 * np.pi * freq * k * t) * np.exp(-t * k * 1.2 / decay)
    return out * env_exp(len(t), 10, 0.003)


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[:len(p)] += p
    return out


def at(x, sec, total):
    """x 를 sec 위치에 놓은 total 길이 배열"""
    out = np.zeros(int(total * SR))
    i = int(sec * SR)
    j = min(len(out), i + len(x))
    out[i:j] += x[:j - i]
    return out


def reverb(x, size=0.6, wet=0.25):
    n = int(size * SR)
    ir = rng.uniform(-1, 1, n) * np.exp(-np.arange(n) / (n / 5))
    ir = filt(ir, "low", 6000)
    ir /= np.sqrt(np.sum(ir ** 2))
    y = fftconvolve(x, ir)[: len(x) + n]
    out = np.zeros(len(y))
    out[: len(x)] += x
    return out * (1 - wet) + y * wet


def fade_out(x, sec=0.01):
    n = min(len(x), int(sec * SR))
    x = x.copy()
    x[-n:] *= np.linspace(1, 0, n)
    return x


def save(dirn, name, x, peak=0.89):
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x))
    if m > 0:
        x = x / m * peak
    wavfile.write(os.path.join(dirn, name + ".wav"), SR, (x * 32767).astype(np.int16))
    print("wrote", name, f"{len(x) / SR:.2f}s")


def sfx(name, x, peak=0.89):
    save(SFX_DIR, name, fade_out(x), peak)


# ---------------------------------------------------------------------
# 효과음
# ---------------------------------------------------------------------

def make_sfx():
    # 대포 발사: 낮은 쿵 + 짧은 폭음
    d = 0.32
    boom = sweep(170, 48, d, 4) * env_exp(int(d * SR), 0.09)
    crack = filt(noise(d), "band", (400, 3500)) * env_exp(int(d * SR), 0.025)
    sfx("fire", mix(boom * 1.0, crack * 0.6))
    # 개틀링 같은 빠른 연사: 짧고 가벼운 탕
    d = 0.1
    sfx("fire_light", mix(sweep(420, 120, d, 5) * env_exp(int(d * SR), 0.03),
                          filt(noise(d), "band", (1500, 6000)) * env_exp(int(d * SR), 0.012) * 0.7), 0.7)
    # 곡사포: 묵직한 쿵
    d = 0.5
    sfx("fire_heavy", mix(sweep(120, 35, d, 3) * env_exp(int(d * SR), 0.16),
                          filt(noise(d), "low", 900) * env_exp(int(d * SR), 0.08) * 1.2))
    # 레일건: 전기 지잉
    d = 0.38
    ph = np.cumsum(1800 * np.exp(-6 * t_axis(d)) + 300) / SR
    zap = saw(ph) * env_exp(int(d * SR), 0.12)
    sfx("railgun", mix(filt(zap, "band", (500, 7000)), filt(noise(d), "high", 4000) * env_exp(int(d * SR), 0.05) * 0.5))
    # 레이저 지속음 (반복 재생용, 끊김 없이 이어지도록 정수 주기)
    d = 0.5
    t = t_axis(d)
    hum = (np.sin(2 * np.pi * 220 * t) * 0.6 + np.sin(2 * np.pi * 440 * t) * 0.25
           + np.sin(2 * np.pi * 662 * t) * 0.12) * (0.85 + 0.15 * np.sin(2 * np.pi * 8 * t))
    save(SFX_DIR, "laser_loop", hum, 0.6)

    # 명중: 짧은 탁
    d = 0.06
    sfx("hit", filt(noise(d), "band", (900, 4000)) * env_exp(int(d * SR), 0.012), 0.6)
    # 치명타: 쨍
    d = 0.18
    sfx("crit", mix(bell(1760, d, 0.08) * 0.6, filt(noise(d), "high", 3000) * env_exp(int(d * SR), 0.02) * 0.5), 0.7)
    # 폭발
    d = 0.8
    rumble = filt(noise(d), "low", 700) * env_exp(int(d * SR), 0.22, 0.004)
    sfx("explosion", mix(rumble * 1.4, sweep(90, 30, d, 3) * env_exp(int(d * SR), 0.2) * 0.9,
                         filt(noise(d), "band", (1500, 5000)) * env_exp(int(d * SR), 0.04) * 0.4))
    # 대포 피격 (폭탄벌레 자폭): 쇠 쾅
    d = 0.5
    t = t_axis(d)
    clang = sum(np.sin(2 * np.pi * f * t) * a for f, a in [(310, 1), (523, 0.6), (887, 0.4), (1290, 0.25)])
    sfx("cannon_hurt", mix(clang * env_exp(len(t), 0.12), rumble[: len(t)] * 0.8))

    # 처치: 종류별
    d = 0.25
    t = t_axis(d)
    wob = np.sin(2 * np.pi * np.cumsum(600 * np.exp(-9 * t) + 140 + 40 * np.sin(2 * np.pi * 30 * t)) / SR)
    sfx("die_slime", wob * env_exp(len(t), 0.07), 0.7)  # 말랑한 퓽
    d = 0.22
    sfx("die_zombie", mix(sweep(240, 80, d, 4) * env_exp(int(d * SR), 0.07),
                          filt(noise(d), "low", 1200) * env_exp(int(d * SR), 0.05) * 0.6), 0.7)
    d = 0.45
    grains = np.zeros(int(d * SR))
    for i in range(14):
        g = filt(noise(0.05), "band", (300 + i * 60, 2500)) * env_exp(int(0.05 * SR), 0.012)
        grains += at(g, rng.uniform(0, 0.3), d)
    sfx("die_golem", mix(grains, sweep(140, 60, d, 3) * env_exp(int(d * SR), 0.1) * 0.6), 0.75)
    d = 0.4
    sparkle = mix(*[at(bell(f, 0.2, 0.06), i * 0.04, d) for i, f in enumerate([1568, 1976, 2349, 2637])])
    sfx("die_mage", mix(filt(noise(d), "band", (2000, 8000)) * env_exp(int(d * SR), 0.08) * 0.5, sparkle * 0.5), 0.7)

    # 자원 회수: 고철 짤랑, 코어 맑은 소리
    d = 0.16
    sfx("pickup_scrap", mix(bell(1318, d, 0.05), at(bell(1760, 0.12, 0.05), 0.04, d)), 0.45)
    d = 0.45
    sfx("pickup_core", mix(*[at(bell(f, 0.3, 0.12), i * 0.06, d) for i, f in enumerate([1046, 1568, 2093])]), 0.55)

    # 강화 구매, 카드 화면 열림, 카드 선택은 make_ui_clean() 에서 만듭니다.
    # 다른 소리가 예전과 똑같이 나오도록, 예전 소리가 쓰던 난수 자리만 그대로 비워 둡니다.
    rng.uniform(-1, 1, int(0.5 * SR))  # 예전 level_up 의 잔향
    rng.uniform(-1, 1, int(0.4 * SR))  # 예전 card_pick 의 휙
    # 진화: 웅장한 상승
    d = 1.4
    rise = mix(*[at(pluck(note_hz(n), 0.8, 0.4), i * 0.08, d) for i, n in enumerate([60, 64, 67, 72, 76, 79, 84])])
    sfx("evolve", reverb(mix(rise, osc("saw", 130.8, d) * env_exp(int(d * SR), 0.6, 0.2) * 0.15), 0.8, 0.3)[: int(d * SR)])
    # 다시 뽑기: 카드 섞는 소리
    d = 0.35
    shuf = np.zeros(int(d * SR))
    for i in range(6):
        shuf += at(filt(noise(0.04), "band", (1500, 6000)) * env_exp(int(0.04 * SR), 0.01), i * 0.045, d)
    sfx("reroll", shuf, 0.6)
    # UI 클릭: 나무 톡
    d = 0.07
    sfx("click", mix(osc("sine", 900, d) * env_exp(int(d * SR), 0.012), filt(noise(d), "band", (1500, 4000)) * env_exp(int(d * SR), 0.006) * 0.5), 0.5)
    # 살 수 없음: 낮은 툭
    d = 0.14
    sfx("deny", osc("square", 160, d) * env_exp(int(d * SR), 0.05) * 0.5, 0.4)

    # 웨이브 시작: 뿔나팔 두 음
    def horn(freq, dur):
        x = filt(osc("saw", freq, dur, 0.004) + 0.5 * osc("saw", freq * 1.005, dur), "low", 1800)
        e = np.minimum(1, t_axis(dur) / 0.06) * np.minimum(1, (dur - t_axis(dur)) / 0.15)
        return x * e
    d = 1.1
    sfx("wave_start", reverb(mix(at(horn(196, 0.35), 0, d), at(horn(293.7, 0.7), 0.35, d)), 0.6, 0.3)[: int(d * SR)], 0.7)
    # 웨이브 끝: 밝은 차임
    d = 0.9
    sfx("wave_clear", reverb(mix(*[at(bell(note_hz(n), 0.6, 0.25), i * 0.1, d) for i, n in enumerate([79, 84, 88])]), 0.5, 0.3)[: int(d * SR)], 0.6)
    # 보스 등장: 낮은 나팔 + 북
    d = 2.4
    drums = np.zeros(int(d * SR))
    for i in range(10):
        k = sweep(110, 45, 0.3, 4) * env_exp(int(0.3 * SR), 0.1)
        drums += at(k * (0.5 + i * 0.05), i * 0.12, d)
    sfx("boss_appear", reverb(mix(at(horn(98, 1.6), 0.6, d) * 0.9, at(horn(92.5, 1.6), 0.6, d) * 0.6, drums), 0.9, 0.3)[: int(d * SR)])
    # 보스 처치
    d = 2.0
    sfx("boss_down", reverb(mix(rumble * 1.2, *[at(bell(note_hz(n), 0.9, 0.35), 0.3 + i * 0.12, d) for i, n in enumerate([72, 76, 79, 84, 88])]), 0.8, 0.3)[: int(d * SR)])
    # 승리 / 패배 징글
    d = 3.0
    v = mix(*[at(pluck(note_hz(n), 0.6, 0.3), s, d) for s, n in [(0, 67), (0.15, 72), (0.3, 76), (0.45, 79), (0.75, 84), (0.9, 79), (1.05, 84)]],
            at(osc("tri", note_hz(48), 1.6) * env_exp(int(1.6 * SR), 0.8, 0.05) * 0.4, 0.75, d),
            at(bell(note_hz(88), 1.5, 0.6) * 0.5, 1.05, d))
    sfx("victory", reverb(v, 1.0, 0.3)[: int(d * SR)])
    d = 3.0
    l = mix(*[at(pluck(note_hz(n), 0.8, 0.45), s, d) for s, n in [(0, 67), (0.35, 66), (0.7, 65), (1.05, 64)]],
            at(osc("tri", note_hz(40), 1.8) * env_exp(int(1.8 * SR), 0.9, 0.05) * 0.5, 1.05, d))
    sfx("defeat", reverb(l, 1.0, 0.35)[: int(d * SR)])

    # 스킬
    d = 0.9
    whistle = np.sin(2 * np.pi * np.cumsum(np.linspace(2200, 700, int(d * SR))) / SR) * np.minimum(1, t_axis(d) / 0.05) * 0.35
    sfx("barrage_call", whistle, 0.6)
    d = 0.7
    sfx("shockwave", mix(sweep(60, 220, d, -2) * env_exp(int(d * SR), 0.25) * 0.4, filt(noise(d), "low", 500) * env_exp(int(d * SR), 0.2),
                         sweep(200, 40, d, 3) * env_exp(int(d * SR), 0.15)))
    d = 1.0
    ph = np.cumsum(np.linspace(150, 900, int(d * SR))) / SR
    sfx("overdrive", filt(saw(ph) + saw(ph * 1.01), "low", 3000) * np.minimum(1, t_axis(d) / 0.05) * env_exp(int(d * SR), 0.6), 0.7)


# ---------------------------------------------------------------------
# 강화·카드 UI 소리 (깔끔한 버전: 음정, 화음, 울림 없이 짧은 질감만).
# 전용 난수를 써서 다른 소리에 영향이 없습니다.
# ---------------------------------------------------------------------

def make_ui_clean():
    r = np.random.default_rng(2802)

    def rnoise(dur):
        return r.uniform(-1, 1, int(dur * SR))

    def swish(dur, f_lo, f_hi, peak_at=0.45, grain=0.35):
        """카드가 스치는 '스윽': 대역이 위로 쓸려 올라가는 잡음 + 종이결 같은 잔떨림"""
        n = int(dur * SR)
        t = np.arange(n) / n
        x = rnoise(dur)
        # 대역 중심을 작은 블록 단위로 옮기며 걸러서 '쓸리는' 느낌을 냅니다
        out = np.zeros(n)
        blk = 256
        zi = None
        for i in range(0, n, blk):
            c = f_lo + (f_hi - f_lo) * float(np.mean(t[i:i + blk]))
            sos = butter(2, [c * 0.55 / (SR / 2), min(c * 1.8, SR / 2 - 100) / (SR / 2)], btype="band", output="sos")
            if zi is None:
                zi = np.zeros((sos.shape[0], 2))
            out[i:i + blk], zi = sosfilt(sos, x[i:i + blk], zi=zi)
        # 올라갔다 내려가는 부드러운 모양 (앞은 빠르게, 뒤는 천천히)
        e = np.where(t < peak_at, np.sin(0.5 * np.pi * t / peak_at) ** 2, np.cos(0.5 * np.pi * (t - peak_at) / (1 - peak_at)) ** 2)
        g = filt(np.abs(rnoise(dur)), "low", 90)
        g = 1 - grain + grain * g / (np.max(g) + 1e-9)
        return out * e * g

    def tap(dur=0.09, body=180, click_band=(2000, 6000)):
        """짧고 마른 '탁': 아주 짧은 잡음 + 금방 사라지는 낮은 몸통"""
        n = int(dur * SR)
        click = filt(rnoise(dur), "band", click_band) * env_exp(n, 0.004, 0.0003)
        thump = sweep(body * 1.6, body, dur, 6) * env_exp(n, 0.018, 0.0005)
        return fade_out(mix(click * 0.8, thump), 0.02)

    def even(x, drive):
        """튀는 봉우리만 살짝 눌러 같은 최대 음량에서 또렷하게 들리게 합니다"""
        return np.tanh(drive * x / np.max(np.abs(x)))

    # 강화 구매: 단단한 '탁' 한 번
    sfx("upgrade", even(tap(0.09, 190, (1800, 5500)), 2.0), 0.75)

    # 카드 화면 열림: 카드가 손끝에서 '스윽' 미끄러져 나오고, 뒤따라 한 장이 가볍게 스침
    d = 0.42
    x = mix(at(swish(0.28, 1400, 5200, 0.35), 0.0, d), at(swish(0.2, 1800, 5500, 0.3) * 0.45, 0.17, d))
    sfx("level_up", even(filt(x, "low", 7000), 1.8), 0.75)

    # 카드 선택: 짧게 '슥' 하고 내려놓는 '탁'
    d = 0.19
    sfx("card_pick", even(mix(at(swish(0.1, 1500, 4500, 0.6), 0.0, d), at(tap(0.1, 160, (1500, 4500)) * 0.9, 0.085, d)), 1.8), 0.75)


# ---------------------------------------------------------------------
# 배경음 (끊김 없이 반복되도록 끝의 잔향을 앞에 겹칩니다)
# ---------------------------------------------------------------------

def kick(dur=0.35):
    return sweep(130, 45, dur, 5) * env_exp(int(dur * SR), 0.12)


def snare(dur=0.25):
    return mix(filt(noise(dur), "band", (1200, 6000)) * env_exp(int(dur * SR), 0.06), osc("tri", 190, dur) * env_exp(int(dur * SR), 0.04) * 0.5)


def hat(dur=0.06):
    return filt(noise(dur), "high", 7000) * env_exp(int(dur * SR), 0.015)


def flute(freq, dur):
    t = t_axis(dur)
    vib = 1 + 0.006 * np.sin(2 * np.pi * 5.2 * t) * np.minimum(1, t / 0.3)
    ph = np.cumsum(freq * vib) / SR
    x = np.sin(2 * np.pi * ph) + 0.25 * np.sin(4 * np.pi * ph) + 0.08 * np.sin(6 * np.pi * ph)
    x += filt(noise(dur), "band", (freq * 0.9, freq * 1.2)) * 0.05
    e = np.minimum(1, t / 0.04) * np.minimum(1, (dur - t) / 0.08)
    return x * e


def pad(notes, dur):
    t = t_axis(dur)
    x = sum(np.sin(2 * np.pi * note_hz(n) * t) + 0.3 * np.sin(2 * np.pi * note_hz(n) * 2.003 * t) for n in notes)
    e = np.minimum(1, t / 0.4) * np.minimum(1, (dur - t) / 0.4)
    return x * e


def compose(name, bpm, bars, chords, scale, style, seed, lead_oct=0):
    r = np.random.default_rng(seed)
    beat = 60.0 / bpm
    bar = beat * 4
    total = bar * bars
    n = int(total * SR)
    tail = int(1.5 * SR)
    out = {k: np.zeros(n + tail) for k in ("drums", "bass", "pad", "arp", "lead")}

    def put(track, x, sec):
        i = int(sec * SR)
        j = min(len(out[track]), i + len(x))
        out[track][i:j] += x[: j - i]

    # 선율: 박자 패턴을 정하고 화음 음 위주로 고릅니다. 앞 4마디와 뒤 4마디가 대구를 이룹니다.
    rhythm_bank = [[1, 1, 1, 1], [1.5, 0.5, 1, 1], [2, 1, 1], [1, 0.5, 0.5, 2], [0.5, 0.5, 1, 2], [3, 1]]
    phrase = [r.choice(len(rhythm_bank)) for _ in range(4)]
    prev = 72 + lead_oct
    for b in range(bars):
        root, quality = chords[b % len(chords)]
        tones = [root + i for i in ([0, 4, 7] if quality == "M" else [0, 3, 7])]
        t0 = b * bar
        # 북
        if style.startswith("desert"):
            # 사막: 둠(D)-텍(T) 리듬 (D T . T D . T .), 보스는 끝에 둠 하나 더
            hits = [(0, "D"), (0.5, "T"), (1.5, "T"), (2, "D"), (3, "T")] + ([(3.5, "D")] if style == "desert_boss" else [])
            for pos, kd in hits:
                put("drums", kick() * 0.85 if kd == "D" else filt(snare(0.12), "high", 1500) * 0.6, t0 + pos * beat)
            for q in range(8):
                put("drums", hat() * 0.2, t0 + q * beat / 2)
        elif style == "winter":
            # 겨울: 북은 거의 없이, 마디 첫 박의 낮은 울림과 작은 방울 소리만
            put("drums", kick() * 0.22, t0)
            put("drums", filt(hat(0.12), "high", 9000) * 0.12, t0 + 1.5 * beat)
            put("drums", filt(hat(0.12), "high", 9000) * 0.12, t0 + 3.5 * beat)
        elif style == "winter_boss":
            # 겨울 보스: 느린 행진 북 (긴장감은 있되 시끄럽지 않게)
            for q in range(4):
                put("drums", kick() * (0.75 if q % 2 == 0 else 0.4), t0 + q * beat)
                if q % 2 == 1:
                    put("drums", snare() * 0.3, t0 + q * beat)
                put("drums", hat() * 0.15, t0 + q * beat + beat / 2)
        elif style != "calm":
            for q in range(4):
                if q % 2 == 0:
                    put("drums", kick() * 0.9, t0 + q * beat)
                else:
                    put("drums", snare() * 0.55, t0 + q * beat)
                put("drums", hat() * 0.35, t0 + q * beat + beat / 2)
                if style == "boss":
                    put("drums", kick() * 0.5, t0 + q * beat + beat * 0.75)
        else:
            put("drums", kick() * 0.35, t0)
            put("drums", hat() * 0.15, t0 + 2 * beat)
        # 베이스
        bnote = root - 24
        if style in ("calm", "winter"):
            put("bass", osc("tri", note_hz(bnote), bar * 0.95) * env_exp(int(bar * 0.95 * SR), 1.2, 0.02) * 0.6, t0)
        else:
            for e in range(8):
                nn = bnote + (12 if e % 4 == 3 else 0)
                put("bass", osc("tri", note_hz(nn), beat * 0.45) * env_exp(int(beat * 0.45 * SR), 0.15, 0.005) * 0.7, t0 + e * beat / 2)
        # 화음 깔개
        put("pad", pad([tn - 12 for tn in tones], bar * 1.02) * 0.12, t0)
        # 아르페지오 (밝은 뜯는 소리)
        step = beat / (2 if style in ("calm", "winter", "winter_boss") else 4)
        seq = tones + [tones[1] + 12, tones[2], tones[1]]
        for k in range(int(bar / step)):
            if style.startswith("winter"):
                # 겨울: 뜯는 소리 대신 맑은 종소리 (오르골 느낌)
                put("arp", bell(note_hz(seq[k % len(seq)] + 24), step * 3.0, 0.5, 0.7) * 0.1, t0 + k * step)
            else:
                put("arp", pluck(note_hz(seq[k % len(seq)] + 12), step * 1.8, 0.2) * 0.22, t0 + k * step)
        # 선율 (8마디 중 마지막 마디는 길게 쉬어 반복 이음새를 부드럽게)
        rh = rhythm_bank[phrase[b % 4]]
        tt = t0
        for i, dur_b in enumerate(rh):
            pool = [x + 12 + lead_oct for x in tones] + [s + 12 + lead_oct for s in scale]
            cand = sorted(pool, key=lambda x: abs(x - prev) + r.uniform(0, 4))
            nn = cand[0] if i == 0 else cand[r.integers(0, 3)]
            if b % 4 == 3 and i == len(rh) - 1:
                nn = tones[0] + 12 + lead_oct
            prev = nn
            dur_s = dur_b * beat
            put("lead", flute(note_hz(nn), dur_s * 0.95) * 0.32, tt)
            tt += dur_s

    gains = {"drums": 0.8, "bass": 0.8, "pad": 1.0, "arp": 0.8, "lead": 0.9}
    x = sum(out[k] * gains[k] for k in out)
    x = reverb(x, 1.2, 0.22)
    # 반복 이음새: 길이 total 이후의 잔향을 앞에 더합니다.
    loop = x[:n].copy()
    rest = x[n:]
    loop[: len(rest)] += rest[: n]
    save(MUSIC_DIR, name, loop, 0.8)


def make_music():
    C, D, E, F, G, A = 60, 62, 64, 65, 67, 69
    major = [0, 2, 4, 5, 7, 9, 11]
    minor = [0, 2, 3, 5, 7, 8, 10]
    # 기지: 느긋한 장조 (I - V - vi - IV)
    compose("lobby", 92, 16, [(C, "M"), (G - 12, "M"), (A - 12, "m"), (F - 12, "M")], [C - 12 + s for s in major], "calm", 7)
    # 전투: 밝고 빠른 장조 (I - IV - V - vi ...)
    compose("battle", 132, 16, [(D, "M"), (G - 12, "M"), (A - 12, "M"), (D, "M"), (59, "m"), (G - 12, "M"), (E, "m"), (A - 12, "M")],
            [D - 12 + s for s in major], "drive", 21)
    # 보스: 단조, 더 빠르고 무거움
    compose("boss", 146, 16, [(A - 12, "m"), (F - 12, "M"), (G - 12, "M"), (E - 12, "M")], [A - 24 + s for s in minor], "boss", 33, -5)


def make_region2():
    """지역 2(모래 유적) 전용 소리. 기존 소리의 난수 순서를 바꾸지 않도록 맨 뒤에 따로 만듭니다."""
    # 처치: 껍데기가 바스러지는 소리 (전갈, 풍뎅이)
    d = 0.22
    clicks = np.zeros(int(d * SR))
    for i in range(7):
        g = filt(noise(0.03), "band", (1800 + i * 300, 7000)) * env_exp(int(0.03 * SR), 0.006)
        clicks += at(g, rng.uniform(0, 0.12), d)
    sfx("die_shell", mix(clicks, sweep(500, 180, d, 4) * env_exp(int(d * SR), 0.04) * 0.4), 0.7)
    # 처치: 토기 항아리가 깨지는 소리
    d = 0.4
    shards = np.zeros(int(d * SR))
    for i in range(10):
        shards += at(bell(rng.uniform(1800, 3600), 0.12, 0.03, 0.6) * 0.3, rng.uniform(0.02, 0.2), d)
    sfx("die_pot", mix(sweep(220, 90, d, 4) * env_exp(int(d * SR), 0.06), filt(noise(d), "band", (600, 3000)) * env_exp(int(d * SR), 0.05) * 0.6, shards), 0.75)
    # 배경음: 프리지안 도미넌트 음계(사막풍), 둠-텍 북
    phryg = [0, 1, 4, 5, 7, 8, 10]
    E, F, D, A = 64, 65, 62, 57
    compose("battle_desert", 124, 16, [(E - 12, "M"), (F - 12, "M"), (E - 12, "M"), (D - 12, "m"), (A - 12, "m"), (F - 12, "M"), (E - 12, "M"), (E - 12, "M")],
            [E - 12 + x for x in phryg], "desert", 44)
    compose("boss_desert", 140, 16, [(A - 12, "M"), (58 - 12, "M"), (A - 12, "M"), (55 - 12, "m")],
            [A - 24 + x for x in phryg], "desert_boss", 55, -5)


def make_region3():
    """지역 3(얼어붙은 설원) 전용 소리. 앞 소리들의 난수 순서를 바꾸지 않도록 맨 뒤에 따로 만듭니다."""
    # 처치: 눈이 푸석 흩어지는 소리 (눈덩이)
    d = 0.3
    sfx("die_snow", mix(filt(noise(d), "band", (1500, 6000)) * env_exp(int(d * SR), 0.06) * 0.8,
                        filt(noise(d), "low", 800) * env_exp(int(d * SR), 0.04) * 0.5), 0.65)
    # 처치: 얼음이 쨍그랑 깨지는 소리 (서리 정령)
    d = 0.5
    tinkle = np.zeros(int(d * SR))
    for i in range(8):
        tinkle += at(bell(rng.uniform(2400, 4800), 0.25, 0.08, 0.5) * 0.3, rng.uniform(0.0, 0.18), d)
    sfx("die_ice", mix(tinkle, filt(noise(d), "high", 5000) * env_exp(int(d * SR), 0.03) * 0.5), 0.7)
    # 배경음: 잔잔한 겨울 (느린 단조, 종소리 아르페지오, 북 거의 없음)
    minor = [0, 2, 3, 5, 7, 8, 10]
    A, F, C, G, E, D = 57, 53, 60, 55, 52, 50
    compose("battle_winter", 84, 16, [(A, "m"), (F, "M"), (C, "M"), (G, "M"), (A, "m"), (D, "m"), (E, "M"), (A, "m")],
            [A - 12 + x for x in minor], "winter", 61)
    compose("boss_winter", 108, 16, [(D, "m"), (58, "M"), (C, "M"), (A, "M")],
            [D - 12 + x for x in minor], "winter_boss", 73, -5)


if __name__ == "__main__":
    make_sfx()
    make_ui_clean()
    make_music()
    make_region2()
    make_region3()
