import csv
import hashlib
import math
import os
import random
import wave
from array import array

SR = 22050
TAU = 2.0 * math.pi
XUN = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
AUDIO = os.path.join(XUN, "assets", "audio")
MANIFEST = os.path.join(XUN, "data", "numbers", "audio_manifest.csv")
HEADER = ["id", "kind", "file", "title", "loop", "duration_sec", "source", "license", "attribution", "used_in", "notes"]
ROWS = []

# 目标峰值余量：所有 WAV 峰值不高于 -1.5 dBFS（约 0.841 满刻度），留 1.5 dB 以上余量
PEAK_TARGET_DBFS = -1.5
PEAK_TARGET = 10 ** (PEAK_TARGET_DBFS / 20.0)


def stable_seed(key):
    # 用 MD5 摘要派生种子，不依赖 Python 内置 hash()（后者受 PYTHONHASHSEED 随机化影响，跨进程不可复现）
    return int(hashlib.md5(key.encode("utf-8")).hexdigest()[:8], 16) % 100000


def soft_limit(buf):
    # 软限幅：膝点之上用 tanh 渐变压缩，不做 ±1.0 硬削波；峰值超目标时归一化到目标余量
    peak = max(abs(v) for v in buf)
    if peak <= 1e-9 or peak <= PEAK_TARGET:
        return buf
    knee = PEAK_TARGET * 0.9
    out = []
    for v in buf:
        if abs(v) > knee:
            v = knee * math.tanh(v / knee)
        out.append(v)
    limited = max(abs(v) for v in out)
    if limited > 1e-9:
        scale = PEAK_TARGET / limited
        out = [v * scale for v in out]
    return out


def blank(dur):
    return [0.0] * max(1, int(dur * SR))


def fade_edges(buf, ms=4.0):
    n = int(SR * ms / 1000.0)
    n = min(n, len(buf) // 2)
    for i in range(n):
        g = i / float(n)
        buf[i] *= g
        buf[-1 - i] *= g


def write_wav(path, buf):
    folder = os.path.dirname(path)
    if folder and not os.path.isdir(folder):
        os.makedirs(folder)
    buf = soft_limit(buf)
    peak = max(abs(v) for v in buf)
    if peak >= 0.999:
        raise RuntimeError("audio peak over ceiling: %.4f" % peak)
    pcm = array("h", (int(max(-1.0, min(1.0, v)) * 32767.0) for v in buf))
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    return len(buf) / float(SR)


def env_ar(t, dur, atk, rel):
    a = min(1.0, t / atk) if atk > 0.0 else 1.0
    left = dur - t
    r = min(1.0, left / rel) if rel > 0.0 else 1.0
    if r < 0.0:
        r = 0.0
    return a * r


def env_pluck(t, dur, atk, decay):
    a = min(1.0, t / atk) if atk > 0.0 else 1.0
    tail = min(1.0, max(0.0, (dur - t) / 0.02))
    return a * math.exp(-t / decay) * tail


def add_tone(buf, start, dur, freq, amp, shape="sine", atk=0.01, rel=None, decay=None):
    i0 = int(start * SR)
    n = int(dur * SR)
    if n <= 0:
        return
    rel = rel if rel is not None else min(0.08, dur * 0.4)
    step = TAU * freq / SR
    for i in range(n):
        idx = i0 + i
        if idx >= len(buf):
            break
        t = i / SR
        e = env_pluck(t, dur, atk, decay) if decay is not None else env_ar(t, dur, atk, rel)
        if e <= 0.0:
            continue
        ph = step * i
        s = math.sin(ph)
        if shape == "triangle":
            s = 2.0 / math.pi * math.asin(s)
        elif shape == "pluck":
            s = (math.sin(ph) + 0.45 * math.sin(2.0 * ph + 0.3) + 0.22 * math.sin(3.0 * ph) + 0.1 * math.sin(4.0 * ph)) / 1.77
        elif shape == "bell":
            s = (math.sin(ph) + 0.5 * math.sin(2.76 * ph) + 0.25 * math.sin(5.4 * ph)) / 1.75
        buf[idx] += amp * e * s


def add_sweep(buf, start, dur, f0, f1, amp, atk=0.005, rel=None):
    i0 = int(start * SR)
    n = int(dur * SR)
    if n <= 0:
        return
    rel = rel if rel is not None else min(0.08, dur * 0.5)
    phase = 0.0
    for i in range(n):
        idx = i0 + i
        if idx >= len(buf):
            break
        f = f0 + (f1 - f0) * (i / float(n))
        phase += TAU * f / SR
        e = env_ar(i / SR, dur, atk, rel)
        buf[idx] += amp * e * math.sin(phase)


def add_noise(buf, start, dur, amp, lp=0.7, hp=0.0, atk=0.003, rel=None, rng=None):
    rng = rng if rng is not None else random
    i0 = int(start * SR)
    n = int(dur * SR)
    if n <= 0:
        return
    rel = rel if rel is not None else min(0.08, dur * 0.5)
    y = 0.0
    prev = 0.0
    for i in range(n):
        idx = i0 + i
        if idx >= len(buf):
            break
        x = rng.uniform(-1.0, 1.0)
        y += lp * (x - y)
        v = y - hp * prev if hp > 0.0 else y
        prev = y
        e = env_ar(i / SR, dur, atk, rel)
        buf[idx] += amp * e * v * 1.7


def T(freq, dur, amp, shape="sine", atk=0.01, rel=0.08):
    return ("tone", freq, dur, amp, shape, atk, rel)


def S(f0, f1, dur, amp, atk=0.005, rel=0.08):
    return ("sweep", f0, f1, dur, amp, atk, rel)


def N(dur, amp, lp=0.7, hp=0.0, atk=0.003, rel=0.08):
    return ("noise", dur, amp, lp, hp, atk, rel)


def P(freq, dur, amp):
    return ("pluck", freq, dur, amp)


def B(freq, dur, amp):
    return ("bell", freq, dur, amp)


def K(dur, amp, f0=140.0, f1=48.0):
    return ("kick", dur, amp, f0, f1)


def op_dur(op):
    k = op[0]
    if k == "tone":
        return op[2]
    if k == "sweep":
        return op[3]
    if k == "noise":
        return op[1]
    if k == "pluck" or k == "bell":
        return op[2]
    if k == "kick":
        return op[1]
    return 0.0


def render(ops, seed=0, tail=0.02):
    rng = random.Random(seed)
    end = max((d + op_dur(o) for d, o in ops), default=0.0) + tail
    buf = blank(end)
    for d, o in ops:
        k = o[0]
        if k == "tone":
            add_tone(buf, d, o[2], o[1], o[3], o[4], o[5], o[6])
        elif k == "sweep":
            add_sweep(buf, d, o[3], o[1], o[2], o[4], o[5], o[6])
        elif k == "noise":
            add_noise(buf, d, o[1], o[2], o[3], o[4], o[5], o[6], rng)
        elif k == "pluck":
            add_tone(buf, d, o[2], o[1], o[3], "pluck", 0.005, decay=o[2] * 0.45)
        elif k == "bell":
            add_tone(buf, d, o[2], o[1], o[3], "bell", 0.006, decay=o[2] * 0.55)
        elif k == "kick":
            add_sweep(buf, d, o[1], o[3], o[4], o[2], 0.002, min(0.1, o[1] * 0.6))
    fade_edges(buf, 2.0)
    return buf


BGM_SPECS = [
    ("menu_theme", "主菜单·醺", 146.83, 68, 34.0, 11, "slow", "主菜单/标题画面"),
    ("village_day", "古村·白日", 196.00, 94, 34.0, 12, "airy", "第一区古村白日"),
    ("village_night", "古村·夜", 174.61, 62, 34.0, 13, "slow", "第一区古村夜晚"),
    ("tavern", "酒肆·喧", 220.00, 108, 34.0, 14, "lively", "酒肆/酒馆"),
    ("road_travel", "赶路·山道", 164.81, 100, 34.0, 15, "airy", "大地图赶路"),
    ("encounter", "遭遇战·起", 155.56, 118, 34.0, 16, "tense", "野外遭遇战"),
    ("boss_soul", "主祟战·压祟", 130.81, 132, 34.0, 17, "dark", "主祟 Boss 战"),
    ("wine_cellar", "酒窖·酿酒", 184.99, 82, 34.0, 18, "slow", "酒窖/酿酒"),
    ("ferry", "渡口·水边", 207.65, 76, 34.0, 19, "airy", "渡口/河岸"),
    ("forest", "山林·风过", 196.00, 88, 34.0, 20, "airy", "山林区域"),
    ("shrine", "祠堂·庙", 146.83, 60, 34.0, 21, "slow", "祠堂/庙宇"),
    ("sad_ending", "悲凉·结局", 138.59, 56, 34.0, 22, "slow", "悲凉结局"),
    ("shop_rest", "商店·歇脚", 220.00, 80, 34.0, 23, "airy", "商店/休息点"),
    ("tavern_late", "酒肆·深夜", 174.61, 72, 34.0, 24, "slow", "酒肆深夜"),
    ("chase", "追逐·逃", 164.81, 140, 34.0, 25, "tense", "追逐/逃离"),
    ("dawn", "破晓·归", 196.00, 92, 34.0, 26, "lively", "结局破晓/希望"),
    # —— M7 补：七区探索曲（area_02..08 专属）——
    ("area02_bamboo", "幽篁·风过", 196.00, 88, 34.0, 27, "airy", "第二区幽篁迷雾林"),
    ("area03_shrine", "道观·钟寂", 146.83, 60, 34.0, 28, "slow", "第三区破败道观"),
    ("area04_ferry", "渡口·渡头", 207.65, 76, 34.0, 29, "airy", "第四区古镇渡口"),
    ("area05_cellar", "酒窖·幽光", 184.99, 70, 34.0, 30, "slow", "第五区地底酒窖·矿洞"),
    ("area06_grave", "剑冢·霜寒", 164.81, 96, 34.0, 31, "tense", "第六区剑冢古战场"),
    ("area07_mountain", "山脉·云隐", 174.61, 84, 34.0, 32, "airy", "第七区妖隐山脉"),
    ("area08_pass", "古道·破晓", 220.00, 92, 34.0, 33, "lively", "第八区登天古道"),
    # —— M7 补：八区 Boss 专属曲 ——
    ("boss_area01", "祟战·一", 130.81, 128, 34.0, 34, "dark", "第一区 Boss 战"),
    ("boss_area02", "祟战·二", 123.47, 132, 34.0, 35, "dark", "第二区 Boss 战"),
    ("boss_area03", "祟战·三", 116.54, 126, 34.0, 36, "dark", "第三区 Boss 战"),
    ("boss_area04", "祟战·四", 138.59, 134, 34.0, 37, "dark", "第四区 Boss 战"),
    ("boss_area05", "祟战·五", 110.00, 120, 34.0, 38, "dark", "第五区 Boss 战"),
    ("boss_area06", "祟战·六", 146.83, 138, 34.0, 39, "tense", "第六区 Boss 战"),
    ("boss_area07", "祟战·七", 103.83, 124, 34.0, 40, "dark", "第七区 Boss 战"),
    ("boss_area08", "祟战·八", 155.56, 140, 34.0, 41, "tense", "第八区 Boss 战"),
    # —— M7 补：普通战斗第二轮换曲 ——
    ("encounter_b", "遭遇战·二", 164.81, 122, 34.0, 42, "tense", "普通野外遭遇战·轮换二"),
]

SCALE = [0, 2, 4, 7, 9]


def make_bgm(spec):
    key, title, root, bpm, target, seed, mood, used = spec
    rng = random.Random(seed)
    beat = 60.0 / bpm
    bar_dur = beat * 4.0
    bars = max(4, int(round(target / bar_dur)))
    total = bars * bar_dur
    buf = blank(total)
    pad_gain = {"slow": 0.15, "airy": 0.11, "lively": 0.11, "tense": 0.09, "dark": 0.13}.get(mood, 0.12)
    perc = {"slow": 0.0, "airy": 0.25, "lively": 0.85, "tense": 0.95, "dark": 0.7}.get(mood, 0.4)
    mel_gain = 0.20
    bass_gain = 0.23
    motif = [rng.randrange(8) for _ in range(8)]
    for b in range(bars):
        b0 = b * bar_dur
        bass_deg = SCALE[(b % 4) % len(SCALE)]
        add_tone(buf, b0, bar_dur * 0.92, root * math.pow(2, bass_deg / 12.0) / 2.0, bass_gain, "triangle", 0.02, 0.25)
        if b % 2 == 0:
            for k in (0, 2, 4):
                f = root * math.pow(2, SCALE[k] / 12.0)
                add_tone(buf, b0, bar_dur * 1.9, f, pad_gain / 3.0, "sine", 0.4, 0.7)
        for beat_i in range(4):
            t = b0 + beat_i * beat
            chance = 0.7 if mood in ("lively", "tense", "dark") else 0.5
            if rng.random() < chance:
                d = motif[(b * 4 + beat_i) % len(motif)]
                octave = 12 if d >= 5 else 0
                sd = SCALE[d % 5] + octave
                f = root * math.pow(2, sd / 12.0) * 2.0
                add_tone(buf, t, beat * 0.92, f, mel_gain, "pluck", 0.006, decay=beat * 0.55)
            if perc > 0.0:
                if beat_i in (0, 2):
                    add_sweep(buf, t, min(0.22, beat * 0.5), 130.0, 48.0, 0.26 * perc, 0.002, min(0.12, beat * 0.3))
                if beat_i in (1, 3) and perc > 0.5 and rng.random() < 0.7:
                    add_noise(buf, t + beat * 0.5, 0.06, 0.09 * perc, 0.35, 0.5, 0.002, 0.05, rng)
    fade_edges(buf, 6.0)
    return buf, used


AMBIENT_SPECS = [
    ("night_insects", "夜色虫鸣", 31, "古村夜晚/野外夜晚"),
    ("wind_forest", "风过林", 32, "山林/树林"),
    ("hearth", "火塘灯笼", 33, "酒肆火塘/灯笼"),
    ("distant_water", "远水河面", 34, "渡口/河岸/水边"),
    ("tavern_crowd", "酒肆人声底噪", 35, "酒肆室内"),
    ("rain", "雨", 36, "雨天/室外"),
    ("thunder", "雷", 37, "雷雨/天气"),
    ("temple_echo", "庙堂空响", 38, "祠堂/庙宇"),
]


def make_ambient(kind, seed):
    rng = random.Random(seed)
    dur = 18.0
    buf = blank(dur)
    n = int(dur * SR)
    if kind == "night_insects":
        add_noise(buf, 0.0, dur, 0.03, 0.5, 0.0, 0.2, 0.4, rng)
        for _ in range(75):
            t = rng.uniform(0.0, dur - 0.5)
            f = rng.uniform(3500.0, 6200.0)
            for k in range(rng.randint(2, 5)):
                tt = t + k * 0.055
                if tt < dur - 0.06:
                    add_tone(buf, tt, 0.035, f, 0.09, "sine", 0.004, 0.02)
    elif kind == "wind_forest":
        y = 0.0
        for i in range(n):
            y += 0.06 * (rng.uniform(-1.0, 1.0) - y)
            t = i / SR
            g = 0.55 + 0.45 * math.sin(TAU * 0.09 * t + 0.4) * math.sin(TAU * 0.13 * t)
            buf[i] += y * g * 0.5
    elif kind == "hearth":
        y = 0.0
        for i in range(n):
            y += 0.08 * (rng.uniform(-1.0, 1.0) - y)
            buf[i] += y * 0.18
        for _ in range(95):
            t = rng.uniform(0.0, dur - 0.1)
            add_noise(buf, t, rng.uniform(0.01, 0.05), rng.uniform(0.15, 0.4), 0.6, 0.2, 0.001, 0.02, rng)
    elif kind == "distant_water":
        y = 0.0
        for i in range(n):
            y += 0.12 * (rng.uniform(-1.0, 1.0) - y)
            t = i / SR
            g = 0.5 + 0.3 * math.sin(TAU * 0.17 * t) + 0.15 * math.sin(TAU * 0.07 * t + 1.0)
            buf[i] += y * g * 0.45
        for _ in range(18):
            t = rng.uniform(0.0, dur - 0.9)
            add_noise(buf, t, 0.7, 0.06, 0.25, 0.0, 0.2, 0.4, rng)
    elif kind == "tavern_crowd":
        y = 0.0
        for i in range(n):
            y += 0.045 * (rng.uniform(-1.0, 1.0) - y)
            t = i / SR
            g = 0.45 + 0.25 * math.sin(TAU * 0.23 * t) + 0.2 * math.sin(TAU * 0.11 * t + 2.0)
            buf[i] += y * g * 0.5
        for _ in range(26):
            t = rng.uniform(0.0, dur - 0.5)
            add_tone(buf, t, rng.uniform(0.2, 0.5), rng.uniform(110.0, 240.0), 0.02, "sine", 0.08, 0.2)
    elif kind == "rain":
        y = 0.0
        prev = 0.0
        for i in range(n):
            x = rng.uniform(-1.0, 1.0)
            y += 0.75 * (x - y)
            v = y - 0.5 * prev
            prev = y
            buf[i] += v * 0.16
        for _ in range(130):
            t = rng.uniform(0.0, dur - 0.06)
            add_noise(buf, t, 0.045, 0.12, 0.9, 0.3, 0.001, 0.03, rng)
    elif kind == "thunder":
        y = 0.0
        for i in range(n):
            y += 0.03 * (rng.uniform(-1.0, 1.0) - y)
            buf[i] += y * 0.2
        for t0 in (1.5, 8.0, 14.0):
            add_sweep(buf, t0, 1.8, 70.0, 32.0, 0.30, 0.25, 0.9)
            add_noise(buf, t0, 1.6, 0.16, 0.08, 0.0, 0.3, 0.9, rng)
    elif kind == "temple_echo":
        y = 0.0
        for i in range(n):
            y += 0.02 * (rng.uniform(-1.0, 1.0) - y)
            buf[i] += y * 0.15
        for t0 in (0.5, 4.5, 9.0, 13.5):
            add_tone(buf, t0, 3.0, 220.0, 0.16, "bell", 0.01, 1.6)
            add_tone(buf, t0 + 0.02, 3.0, 330.0, 0.08, "bell", 0.01, 1.6)
        add_tone(buf, 0.0, dur, 82.0, 0.05, "sine", 0.5, 1.0)
    fade_edges(buf, 8.0)
    return buf


BATTLE_SPECS = [
    ("hit_light_01", "普攻命中·轻", [(0, S(420, 95, 0.20, 0.75, 0.003, 0.10)), (0, N(0.14, 0.35, 0.45, 0.2, 0.002, 0.09))], "普攻命中"),
    ("hit_light_02", "普攻命中·实", [(0, S(300, 70, 0.24, 0.85, 0.003, 0.12)), (0, N(0.18, 0.4, 0.3, 0.1, 0.002, 0.12))], "普攻命中"),
    ("hit_light_03", "普攻命中·脆", [(0, P(880, 0.22, 0.7)), (0, N(0.10, 0.3, 0.8, 0.4, 0.002, 0.07))], "普攻命中"),
    ("swing_whiff_01", "挥空·一", [(0, N(0.22, 0.5, 0.55, 0.5, 0.01, 0.16)), (0.02, S(700, 300, 0.2, 0.18, 0.02, 0.14))], "挥空"),
    ("swing_whiff_02", "挥空·二", [(0, N(0.26, 0.45, 0.5, 0.45, 0.02, 0.2)), (0.03, S(250, 600, 0.22, 0.2, 0.03, 0.18))], "挥空"),
    ("crit_hit_01", "暴击·重击", [(0, K(0.28, 0.9, 150, 48)), (0, N(0.26, 0.6, 0.5, 0.25, 0.002, 0.2)), (0.02, B(1320, 0.4, 0.35))], "暴击"),
    ("crit_hit_02", "暴击·破甲", [(0, S(850, 70, 0.34, 0.85, 0.003, 0.2)), (0, N(0.3, 0.55, 0.4, 0.3, 0.002, 0.22))], "暴击"),
    ("hurt_01", "受击·闷", [(0, K(0.24, 0.8, 120, 50)), (0, N(0.18, 0.4, 0.2, 0.0, 0.003, 0.14))], "受击"),
    ("hurt_02", "受击·痛", [(0, S(280, 100, 0.26, 0.75, 0.003, 0.16)), (0, N(0.14, 0.4, 0.5, 0.2, 0.002, 0.1))], "受击"),
    ("hurt_03", "受击·跌", [(0, K(0.4, 0.9, 110, 40)), (0, N(0.3, 0.45, 0.25, 0.0, 0.005, 0.24))], "受击"),
    ("roll", "翻滚", [(0, N(0.38, 0.55, 0.4, 0.3, 0.04, 0.3)), (0.05, S(180, 420, 0.3, 0.22, 0.05, 0.24))], "翻滚"),
    ("drink", "喝酒", [(0, T(180, 0.12, 0.35, "sine", 0.01, 0.08)), (0.14, T(150, 0.14, 0.35, "sine", 0.01, 0.1)), (0.3, T(130, 0.16, 0.3, "sine", 0.01, 0.12)), (0, N(0.42, 0.12, 0.3, 0.0, 0.02, 0.3))], "喝酒"),
    ("wine_pour", "酒壶倒酒", [(0, N(0.7, 0.42, 0.35, 0.2, 0.06, 0.5)), (0.1, S(600, 900, 0.5, 0.1, 0.1, 0.4))], "酒壶"),
    ("wine_bottle_break", "酒瓶碎", [(0, N(0.3, 0.7, 0.85, 0.5, 0.001, 0.24)), (0.03, P(1800, 0.3, 0.5)), (0.09, P(2400, 0.24, 0.4)), (0.16, N(0.2, 0.4, 0.9, 0.6, 0.001, 0.16))], "酒壶破碎"),
    ("burn", "灼烧", [(0, N(0.9, 0.4, 0.7, 0.4, 0.05, 0.6)), (0, S(120, 70, 0.9, 0.18, 0.1, 0.5))], "灼烧"),
    ("dodge", "闪避", [(0, N(0.2, 0.55, 0.7, 0.6, 0.005, 0.15)), (0, S(500, 1100, 0.18, 0.2, 0.01, 0.14))], "闪避"),
    ("skill_generic", "技能通用", [(0, S(250, 900, 0.5, 0.5, 0.05, 0.35)), (0.15, B(990, 0.6, 0.3))], "技能通用"),
    ("skill_fire", "火技", [(0, N(0.7, 0.55, 0.6, 0.3, 0.02, 0.5)), (0, S(160, 80, 0.7, 0.25, 0.05, 0.5)), (0.2, N(0.3, 0.2, 0.8, 0.5, 0.01, 0.24))], "技能·火"),
    ("skill_water", "水技", [(0, N(0.6, 0.5, 0.3, 0.0, 0.03, 0.45)), (0.05, S(700, 180, 0.55, 0.35, 0.04, 0.4))], "技能·水"),
    ("skill_wine", "酒技", [(0, P(660, 0.5, 0.6)), (0.12, T(150, 0.5, 0.28, "sine", 0.03, 0.35)), (0.2, N(0.35, 0.2, 0.4, 0.0, 0.02, 0.28))], "技能·酒"),
    ("skill_wind", "风技", [(0, N(0.75, 0.6, 0.65, 0.55, 0.12, 0.55)), (0.1, S(360, 820, 0.6, 0.2, 0.12, 0.45))], "技能·风"),
    ("skill_earth", "土技", [(0, K(0.4, 0.9, 130, 42)), (0, T(90, 0.5, 0.35, "triangle", 0.01, 0.4))], "技能·土"),
    ("suppress_verse", "压祟句", [(0, B(440, 1.1, 0.35)), (0, T(110, 1.1, 0.22, "sine", 0.1, 0.7)), (0.05, N(0.9, 0.18, 0.3, 0.2, 0.08, 0.6))], "压祟句"),
    ("soul_awaken", "祟醒", [(0, S(60, 220, 1.0, 0.5, 0.3, 0.6)), (0.2, B(233, 1.0, 0.3)), (0, N(0.9, 0.35, 0.2, 0.0, 0.2, 0.6))], "祟醒"),
    ("boss_phase_01", "Boss阶段·二", [(0, K(0.5, 1.0, 150, 45)), (0, S(90, 180, 0.9, 0.3, 0.2, 0.6)), (0.3, B(330, 0.8, 0.3))], "Boss阶段"),
    ("boss_phase_02", "Boss阶段·三", [(0, K(0.6, 1.0, 160, 42)), (0, S(80, 260, 1.0, 0.35, 0.15, 0.7)), (0.2, B(196, 1.0, 0.35))], "Boss阶段"),
    ("boss_phase_03", "Boss狂暴", [(0, K(0.25, 0.9, 170, 50)), (0.22, K(0.25, 0.9, 170, 50)), (0.44, K(0.3, 1.0, 180, 45)), (0, N(0.8, 0.3, 0.5, 0.2, 0.02, 0.6))], "Boss阶段"),
    ("boss_down", "Boss倒地", [(0, S(300, 40, 1.2, 0.7, 0.01, 0.8)), (0, K(0.6, 1.0, 120, 35)), (0, N(1.0, 0.4, 0.3, 0.0, 0.02, 0.7))], "Boss倒地"),
    ("pickup_item", "拾取·物", [(0, B(1320, 0.45, 0.5)), (0.08, P(1760, 0.35, 0.35))], "拾取"),
    ("pickup_gold", "拾取·钱", [(0, B(990, 0.4, 0.45)), (0.09, B(1480, 0.4, 0.4))], "拾取"),
    ("block", "格挡", [(0, P(1100, 0.3, 0.6)), (0, N(0.16, 0.4, 0.7, 0.4, 0.002, 0.12))], "格挡"),
    ("parry", "格挡·锐响", [(0, B(1760, 0.5, 0.55)), (0, N(0.2, 0.5, 0.8, 0.5, 0.002, 0.16))], "格挡"),
    ("dodge_chime", "闪避·叮", [(0, B(1568, 0.5, 0.5)), (0.06, B(2093, 0.4, 0.3))], "无敌帧吃伤害提示"),
    ("guard_break", "破防", [(0, K(0.32, 0.9, 140, 46)), (0, N(0.26, 0.55, 0.5, 0.3, 0.002, 0.2)), (0.04, S(600, 120, 0.3, 0.4, 0.003, 0.22))], "破防"),
    ("gasp", "破防·喘息", [(0, T(196, 0.5, 0.32, "sine", 0.02, 0.3)), (0.18, T(155, 0.5, 0.28, "sine", 0.02, 0.3)), (0, N(0.6, 0.22, 0.3, 0.1, 0.02, 0.4))], "破防喘气"),
    ("stun", "眩晕", [(0, S(700, 400, 0.6, 0.3, 0.03, 0.45)), (0.05, B(880, 0.5, 0.25)), (0.3, S(400, 700, 0.3, 0.2, 0.03, 0.24))], "眩晕"),
    ("poison", "中毒", [(0, N(0.8, 0.35, 0.25, 0.0, 0.05, 0.6)), (0.1, S(200, 150, 0.7, 0.22, 0.06, 0.5))], "中毒"),
    ("heal", "治疗", [(0, P(523, 0.4, 0.45)), (0.12, P(659, 0.4, 0.45)), (0.24, P(784, 0.5, 0.45))], "治疗"),
    ("revive", "复活", [(0, B(392, 0.9, 0.4)), (0.14, B(523, 0.9, 0.4)), (0.28, B(659, 1.0, 0.4))], "复活"),
    ("sprint", "冲刺", [(0, N(0.5, 0.55, 0.5, 0.4, 0.08, 0.36)), (0, S(120, 320, 0.45, 0.25, 0.08, 0.32))], "冲刺"),
    ("footstep", "脚步", [(0, K(0.12, 0.55, 120, 60)), (0, N(0.08, 0.3, 0.4, 0.1, 0.002, 0.06))], "脚步"),
    ("weapon_draw", "武器出鞘", [(0, N(0.45, 0.45, 0.6, 0.6, 0.03, 0.34)), (0.05, S(400, 1000, 0.4, 0.25, 0.05, 0.3))], "武器出鞘"),
    ("heavy_strike", "重击", [(0, K(0.4, 1.0, 130, 44)), (0, S(360, 60, 0.42, 0.65, 0.003, 0.28)), (0, N(0.3, 0.5, 0.4, 0.2, 0.002, 0.24))], "重击"),
    ("combo_03", "连击·三", [(0, S(400, 120, 0.16, 0.7, 0.002, 0.12)), (0.18, S(450, 120, 0.16, 0.7, 0.002, 0.12)), (0.36, S(520, 90, 0.22, 0.85, 0.002, 0.18))], "连击"),
    ("counter", "反击", [(0, P(1100, 0.2, 0.5)), (0.14, S(500, 90, 0.24, 0.8, 0.003, 0.18)), (0.14, N(0.18, 0.4, 0.4, 0.2, 0.002, 0.14))], "反击"),
    ("execute", "处决", [(0, K(0.45, 0.95, 140, 40)), (0, S(700, 60, 0.5, 0.7, 0.003, 0.34)), (0.1, B(220, 0.7, 0.3))], "处决"),
    ("defeat", "战败", [(0, T(220, 0.6, 0.4, "triangle", 0.03, 0.45)), (0.22, T(165, 0.7, 0.4, "triangle", 0.03, 0.5)), (0.44, T(110, 0.9, 0.4, "triangle", 0.03, 0.7))], "战败"),
    ("victory", "胜利", [(0, B(523, 0.6, 0.4)), (0.14, B(659, 0.6, 0.4)), (0.28, B(784, 0.8, 0.4))], "胜利"),
    ("flee", "逃跑", [(0, N(0.2, 0.5, 0.6, 0.5, 0.02, 0.16)), (0.22, N(0.2, 0.5, 0.6, 0.5, 0.02, 0.16)), (0.44, N(0.26, 0.5, 0.6, 0.5, 0.02, 0.22))], "逃跑"),
    ("horn", "号角", [(0, T(147, 0.55, 0.45, "triangle", 0.06, 0.4)), (0.5, T(196, 0.6, 0.45, "triangle", 0.06, 0.45))], "号角"),
    ("ghost_cry", "鬼哭", [(0, S(1200, 400, 0.8, 0.35, 0.1, 0.55)), (0.2, B(1660, 0.6, 0.2)), (0.3, S(900, 1500, 0.5, 0.2, 0.1, 0.4))], "妖祟"),
    ("beast_growl", "妖兽低吼", [(0, N(0.9, 0.5, 0.18, 0.0, 0.15, 0.65)), (0, S(110, 70, 0.9, 0.35, 0.15, 0.65))], "妖兽"),
    ("demon_laugh", "祟笑", [(0, P(880, 0.18, 0.4)), (0.16, P(990, 0.18, 0.4)), (0.32, P(740, 0.2, 0.4)), (0.5, P(660, 0.24, 0.4))], "妖祟"),
    ("flame_burst", "火焰喷发", [(0, N(0.7, 0.6, 0.7, 0.35, 0.01, 0.55)), (0, S(200, 60, 0.7, 0.3, 0.02, 0.55)), (0.15, N(0.3, 0.25, 0.85, 0.6, 0.01, 0.24))], "火"),
    ("frost", "冰霜", [(0, B(1320, 0.7, 0.4)), (0.1, B(1760, 0.5, 0.3)), (0, N(0.5, 0.3, 0.85, 0.6, 0.02, 0.4))], "冰"),
    ("lightning", "雷电", [(0, N(0.22, 0.75, 0.9, 0.5, 0.001, 0.18)), (0.04, K(0.7, 0.6, 100, 35)), (0.1, N(0.6, 0.25, 0.15, 0.0, 0.05, 0.5))], "雷"),
    ("shield_up", "护盾", [(0, B(660, 0.7, 0.4)), (0, S(220, 440, 0.6, 0.25, 0.08, 0.45))], "护盾"),
    ("buff", "增益", [(0, P(523, 0.3, 0.4)), (0.1, P(659, 0.3, 0.4)), (0.2, P(784, 0.4, 0.4))], "增益"),
    ("debuff", "减益", [(0, T(392, 0.35, 0.35, "triangle", 0.02, 0.25)), (0.14, T(330, 0.4, 0.35, "triangle", 0.02, 0.3)), (0.28, T(262, 0.5, 0.35, "triangle", 0.02, 0.4))], "减益"),
    ("dispel", "驱散", [(0, B(880, 0.6, 0.4)), (0, N(0.5, 0.35, 0.6, 0.4, 0.02, 0.4)), (0.05, S(900, 300, 0.45, 0.25, 0.03, 0.35))], "驱散"),
    ("time_freeze", "定身", [(0, B(1760, 1.2, 0.35)), (0, T(82, 1.2, 0.22, "sine", 0.1, 0.8))], "定身"),
    ("soul_loss", "失魂", [(0, S(440, 55, 1.2, 0.6, 0.02, 0.8)), (0, N(1.0, 0.3, 0.3, 0.0, 0.05, 0.7))], "失魂"),
]

UI_SPECS = [
    ("panel_open", "面板开启", [(0, T(440, 0.16, 0.32, "sine", 0.01, 0.12)), (0.04, T(660, 0.18, 0.24, "sine", 0.01, 0.14))], "面板开"),
    ("panel_close", "面板关闭", [(0, T(660, 0.16, 0.32, "sine", 0.01, 0.12)), (0.04, T(440, 0.18, 0.24, "sine", 0.01, 0.14))], "面板关"),
    ("tab_switch", "页签切换", [(0, P(880, 0.12, 0.4))], "页签"),
    ("button_hover", "按钮悬停", [(0, T(990, 0.07, 0.2, "sine", 0.005, 0.05))], "hover"),
    ("button_press", "按钮按下", [(0, P(660, 0.12, 0.45)), (0, N(0.05, 0.15, 0.8, 0.4, 0.001, 0.04))], "press"),
    ("confirm", "确认", [(0, P(660, 0.16, 0.45)), (0.1, P(880, 0.2, 0.45))], "确认"),
    ("cancel", "取消", [(0, P(440, 0.16, 0.4)), (0.1, P(330, 0.2, 0.4))], "取消"),
    ("error", "错误", [(0, T(180, 0.22, 0.4, "triangle", 0.005, 0.16)), (0.1, T(160, 0.22, 0.35, "triangle", 0.005, 0.16))], "错误"),
    ("success", "成功", [(0, P(523, 0.2, 0.4)), (0.1, P(659, 0.2, 0.4)), (0.2, P(784, 0.3, 0.4))], "成功"),
    ("quest_update", "任务更新", [(0, B(784, 0.5, 0.4)), (0.08, P(988, 0.3, 0.3))], "任务更新"),
    ("codex_add", "规则收录", [(0, B(523, 0.6, 0.35)), (0.06, B(659, 0.6, 0.3))], "规则收录"),
    ("save", "存档", [(0, P(660, 0.18, 0.4)), (0.14, P(523, 0.2, 0.4))], "存档"),
    ("load", "读档", [(0, P(523, 0.18, 0.4)), (0.14, P(660, 0.2, 0.4))], "读档"),
    ("brew_perfect_1", "酿酒完美·一", [(0, P(523, 0.3, 0.5))], "酿酒判定一"),
    ("brew_perfect_2", "酿酒完美·二", [(0, P(659, 0.3, 0.5))], "酿酒判定二"),
    ("brew_perfect_3", "酿酒完美·三", [(0, P(784, 0.4, 0.55)), (0.08, B(1175, 0.4, 0.25))], "酿酒判定三"),
    ("brew_good", "酿酒良好", [(0, P(587, 0.24, 0.4))], "酿酒良好"),
    ("brew_fail", "酿酒失败", [(0, T(190, 0.26, 0.4, "triangle", 0.006, 0.2))], "酿酒失败"),
    ("level_up", "升级", [(0, B(392, 0.5, 0.35)), (0.12, B(523, 0.5, 0.35)), (0.24, B(659, 0.7, 0.35))], "升级"),
    ("item_get", "获得道具", [(0, B(988, 0.4, 0.45))], "获得道具"),
    ("gold_get", "获得铜钱", [(0, B(880, 0.35, 0.4)), (0.09, B(1320, 0.4, 0.35))], "获得铜钱"),
    ("achievement", "成就", [(0, B(523, 0.7, 0.35)), (0.08, B(659, 0.7, 0.3)), (0.16, B(784, 0.8, 0.3))], "成就"),
    ("dialogue_next", "对话推进", [(0, T(880, 0.06, 0.22, "sine", 0.004, 0.05))], "对话"),
    ("dialogue_option", "对话选项", [(0, P(740, 0.14, 0.35))], "对话"),
    ("map_open", "地图开启", [(0, T(330, 0.2, 0.25, "sine", 0.04, 0.16)), (0.08, T(494, 0.2, 0.2, "sine", 0.04, 0.16))], "地图开"),
    ("map_close", "地图关闭", [(0, T(494, 0.2, 0.25, "sine", 0.04, 0.16)), (0.08, T(330, 0.2, 0.2, "sine", 0.04, 0.16))], "地图关"),
    ("pause", "暂停", [(0, T(330, 0.18, 0.3, "sine", 0.01, 0.14))], "暂停"),
    ("resume", "继续", [(0, T(494, 0.18, 0.3, "sine", 0.01, 0.14))], "继续"),
]


def emit(ident, kind, rel, title, loop, dur, used, notes):
    ROWS.append([ident, kind, rel, title, loop, "%.3f" % dur, "generated", "自制免限制", "自制·ext01-audio", used, notes])


def main():
    for spec in BGM_SPECS:
        buf, used = make_bgm(spec)
        rel = "assets/audio/bgm/%s.wav" % spec[0]
        dur = write_wav(os.path.join(XUN, rel.replace("/", os.sep)), buf)
        emit("bgm_%s" % spec[0], "bgm", rel, spec[1], 1, dur, used, "程序化有结构循环片段·试听版")
    for spec in AMBIENT_SPECS:
        buf = make_ambient(spec[0], spec[2])
        rel = "assets/audio/ambient/%s.wav" % spec[0]
        dur = write_wav(os.path.join(XUN, rel.replace("/", os.sep)), buf)
        emit("amb_%s" % spec[0], "ambient", rel, spec[1], 1, dur, spec[3], "程序化环境底噪·可循环")
    for spec in BATTLE_SPECS:
        buf = render(spec[2], seed=stable_seed(spec[0]))
        rel = "assets/audio/sfx/battle/%s.wav" % spec[0]
        dur = write_wav(os.path.join(XUN, rel.replace("/", os.sep)), buf)
        emit("sfx_battle_%s" % spec[0], "sfx_battle", rel, spec[1], 0, dur, spec[3], "程序化短音效·试听版")
    for spec in UI_SPECS:
        buf = render(spec[2], seed=stable_seed(spec[0]))
        rel = "assets/audio/sfx/ui/%s.wav" % spec[0]
        dur = write_wav(os.path.join(XUN, rel.replace("/", os.sep)), buf)
        emit("sfx_ui_%s" % spec[0], "sfx_ui", rel, spec[1], 0, dur, spec[3], "程序化短音效·试听版")
    with open(MANIFEST, "w", encoding="utf-8", newline="") as f:
        writer = csv.writer(f, lineterminator="\n")
        writer.writerow(HEADER)
        writer.writerows(ROWS)
    counts = {}
    total_bytes = 0
    for row in ROWS:
        counts[row[1]] = counts.get(row[1], 0) + 1
        total_bytes += os.path.getsize(os.path.join(XUN, row[2].replace("/", os.sep)))
    print("AUDIO GENERATE rows=%d bgm=%d ambient=%d battle=%d ui=%d total_bytes=%d" % (
        len(ROWS), counts.get("bgm", 0), counts.get("ambient", 0), counts.get("sfx_battle", 0), counts.get("sfx_ui", 0), total_bytes))


if __name__ == "__main__":
    main()
