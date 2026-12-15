#!/usr/bin/env python3
"""Synthesize the game's sound effects into assets/audio/sfx/*.wav (16-bit mono, 44.1 kHz).

Everything is generated from oscillators, noise and simple filters, so there are no
third-party licensing questions. Re-run after editing: python3 tools/gen_sfx.py
"""
import math
import os
import random
import struct
import wave

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio", "sfx")
rng = random.Random(1313)


def save(name, samples, gain=0.9):
    peak = max(1e-9, max(abs(s) for s in samples))
    k = gain / peak
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s * k)) * 32767)) for s in samples))


def n(sec):
    return int(SR * sec)


def env(i, total, a=0.005, r=None):
    t = i / SR
    T = total / SR
    e = min(1.0, t / a) if a > 0 else 1.0
    if r is not None:
        e *= max(0.0, 1.0 - max(0.0, t - (T - r)) / r)
    return e


def lowpass(x, cutoff):
    rc = 1.0 / (2 * math.pi * cutoff)
    a = (1.0 / SR) / (rc + 1.0 / SR)
    y, out = 0.0, []
    for s in x:
        y += a * (s - y)
        out.append(y)
    return out


def highpass(x, cutoff):
    lp = lowpass(x, cutoff)
    return [a - b for a, b in zip(x, lp)]


def noise(count):
    return [rng.uniform(-1, 1) for _ in range(count)]


def loop_fade(x, fade=0.05):
    """Crossfade the tail into the head so the sample loops without a click."""
    f = n(fade)
    head = x[:f]
    body = x[f:]
    for i in range(f):
        t = i / f
        body[len(body) - f + i] = body[len(body) - f + i] * (1 - t) + head[i] * t
    return body


def scan_beep():
    N = n(0.11)
    return [math.sin(2 * math.pi * 1850 * i / SR) * env(i, N, 0.002, 0.03) for i in range(N)]


def coin():
    N = n(0.35)
    out = []
    for i in range(N):
        t = i / SR
        s = sum(math.sin(2 * math.pi * f * t) * math.exp(-t * d) for f, d in [(3100, 9), (4700, 14), (6900, 20)])
        out.append(s * env(i, N, 0.001))
    return out


def bag_rustle():
    N = n(0.28)
    x = highpass(noise(N), 1500)
    return [x[i] * (0.5 + 0.5 * math.sin(i / SR * 90)) * env(i, N, 0.01, 0.12) for i in range(N)]


def register_open():
    N = n(0.7)
    slide = lowpass(noise(N), 900)
    out = []
    for i in range(N):
        t = i / SR
        bell = 0.0
        if t > 0.18:
            tb = t - 0.18
            bell = (math.sin(2 * math.pi * 2200 * tb) + 0.6 * math.sin(2 * math.pi * 3310 * tb)) * math.exp(-tb * 6)
        out.append(slide[i] * 0.6 * max(0, 1 - t / 0.25) + bell * 0.8)
    return out


def register_close():
    N = n(0.22)
    x = lowpass(noise(N), 400)
    return [(x[i] * 2 + math.sin(2 * math.pi * 110 * i / SR) * 0.6) * math.exp(-i / SR * 25) for i in range(N)]


def error():
    N = n(0.3)
    return [(1 if math.sin(2 * math.pi * 196 * i / SR) > 0 else -1) * 0.4 * env(i, N, 0.005, 0.05) for i in range(N)]


def door_chime():
    # A shop-door bell whose second note is a quarter-tone flat. Wrong in a way you feel.
    N = n(1.6)
    out = []
    for i in range(N):
        t = i / SR
        a = math.sin(2 * math.pi * 1318.5 * t) * math.exp(-t * 3) if t < 1.6 else 0
        t2 = t - 0.32
        b = math.sin(2 * math.pi * 1017.0 * t2) * math.exp(-t2 * 2.5) if t2 > 0 else 0
        out.append((a + b) * env(i, N, 0.002))
    return out


def fluorescent_hum():
    N = n(4.0)
    nz = lowpass(noise(N), 3000)
    out = []
    for i in range(N):
        t = i / SR
        s = 0.5 * math.sin(2 * math.pi * 120 * t) + 0.25 * math.sin(2 * math.pi * 240 * t)
        s += 0.08 * math.sin(2 * math.pi * 9800 * t) + 0.05 * nz[i]
        out.append(s)
    return loop_fade(out)


def freezer_hum():
    N = n(4.0)
    nz = lowpass(noise(N), 500)
    out = []
    for i in range(N):
        t = i / SR
        wob = 1 + 0.1 * math.sin(2 * math.pi * 0.5 * t)
        out.append((0.6 * math.sin(2 * math.pi * 58 * t) + 0.3 * math.sin(2 * math.pi * 116.5 * t)) * wob + 0.4 * nz[i])
    return loop_fade(out)


def drone():
    N = n(8.0)
    nz = lowpass(noise(N), 200)
    out = []
    for i in range(N):
        t = i / SR
        s = sum(math.sin(2 * math.pi * f * t + p) for f, p in [(41.2, 0), (41.9, 1.1), (61.7, 2.0), (82.0, 0.4)])
        swell = 0.6 + 0.4 * math.sin(2 * math.pi * t / 8.0)
        out.append(s * 0.25 * swell + nz[i] * 1.5)
    return loop_fade(out, 0.3)


def heartbeat():
    N = n(0.9)
    out = []
    for i in range(N):
        t = i / SR
        s = 0.0
        for start in (0.0, 0.28):
            tt = t - start
            if tt > 0:
                s += math.sin(2 * math.pi * 52 * tt) * math.exp(-tt * 18)
        out.append(s)
    return lowpass(out, 150)


def static():
    N = n(1.0)
    x = noise(N)
    crackle = [x[i] * (1.0 if rng.random() > 0.02 else 3.0) for i in range(N)]
    return loop_fade(highpass(crackle, 300), 0.02)


def whisper():
    N = n(2.5)
    x = highpass(lowpass(noise(N), 5000), 1800)
    out = []
    for i in range(N):
        t = i / SR
        syll = max(0, math.sin(2 * math.pi * 3.3 * t)) ** 2 * (0.5 + 0.5 * math.sin(2 * math.pi * 0.7 * t))
        out.append(x[i] * syll * env(i, N, 0.2, 0.4))
    return out


def stinger():
    # Death sting: a rising, beating cluster with a noise scream on top.
    N = n(1.8)
    nz = highpass(noise(N), 2000)
    out = []
    for i in range(N):
        t = i / SR
        rise = 1 + t * 0.6
        s = sum(math.sin(2 * math.pi * f * rise * t) for f in (311, 329.6, 349.2, 466.2, 493.9))
        s = math.tanh(s * 0.9)
        out.append((s * 0.7 + nz[i] * 0.6 * min(1, t * 3)) * env(i, N, 0.003, 0.5))
    return out


def thud():
    N = n(0.3)
    return lowpass([math.sin(2 * math.pi * 70 * i / SR) * math.exp(-i / SR * 14) + rng.uniform(-0.3, 0.3) * math.exp(-i / SR * 40) for i in range(N)], 300)


def door_creak():
    N = n(1.3)
    out, ph = [], 0.0
    for i in range(N):
        t = i / SR
        f = 180 + 60 * math.sin(2 * math.pi * 1.3 * t) + 30 * math.sin(2 * math.pi * 7 * t)
        ph += 2 * math.pi * f / SR
        saw = (ph / math.pi) % 2 - 1
        out.append(saw * (0.6 + 0.4 * rng.random()) * env(i, N, 0.05, 0.3))
    return lowpass(out, 1800)


def bus_engine():
    """Old diesel idling: a lumpy low firing pulse, valve clatter, exhaust rumble. Loops."""
    N = n(3.0)
    rumble = lowpass(noise(N), 120)
    clat = highpass(noise(N), 2500)
    out = []
    for i in range(N):
        t = i / SR
        fire = 0.5 + 0.5 * math.cos(2 * math.pi * 12.0 * t)
        s = (fire ** 6) * math.sin(2 * math.pi * 36 * t) * 1.2 + 0.5 * math.sin(2 * math.pi * 24 * t)
        s += rumble[i] * 3.0 + clat[i] * 0.05 * (fire ** 3)
        out.append(s)
    return loop_fade(out, 0.2)


def air_brake():
    """Hiss of the air brakes / pneumatic door: a burst of bright noise that sighs away."""
    N = n(1.4)
    hiss = highpass(noise(N), 1800)
    out = []
    for i in range(N):
        t = i / SR
        e = (1 - math.exp(-t * 60)) * math.exp(-t * 2.6)
        out.append(hiss[i] * e)
    thump = [math.sin(2 * math.pi * 55 * i / SR) * math.exp(-i / SR * 18) * 0.8 for i in range(n(0.25))]
    for i, v in enumerate(thump):
        out[i] += v
    return out


def night_wind():
    """Wind across an empty lot, gusting. Loops."""
    N = n(10.0)
    a = lowpass(noise(N), 380)
    b = lowpass(noise(N), 900)
    out = []
    for i in range(N):
        t = i / SR
        gust = 0.55 + 0.35 * math.sin(2 * math.pi * t / 10.0) + 0.1 * math.sin(2 * math.pi * t / 2.5 + 1)
        out.append(a[i] * 2.5 * gust + b[i] * 0.6 * gust * gust)
    return loop_fade(out, 0.5)



def radio_tune():
    """A tinny old waltz from a cheap speaker, under crackle. Loops."""
    N = n(12.0)
    notes = [(0, 0), (1, 4), (2, 7), (3, 4), (4, 2), (5, 5), (6, 9), (7, 5), (8, 0), (9, 4), (10, 7), (11, 12)]
    out = [0.0] * N
    beat = n(1.0)
    for b, semi in notes:
        f = 261.6 * 2 ** (semi / 12)
        for k in range(beat):
            i = b * beat + k
            t = k / SR
            e = math.exp(-t * 2.2)
            out[i] += e * (math.sin(2 * math.pi * f * t) + 0.4 * math.sin(2 * math.pi * f * 2 * t)) * 0.5
            out[i] += 0.25 * math.sin(2 * math.pi * (f / 2) * t) * (1 if k < beat // 3 else 0.4)
    out = highpass(lowpass(out, 2800), 300)
    crackle = noise(N)
    for i in range(N):
        out[i] += crackle[i] * 0.03 + (0.6 if rng.random() < 0.0004 else 0.0) * rng.uniform(-1, 1)
    return loop_fade(out, 0.3)


SOUNDS = {
    "scan_beep": scan_beep, "coin": coin, "bag_rustle": bag_rustle, "register_open": register_open,
    "register_close": register_close, "error": error, "door_chime": door_chime,
    "fluorescent_hum": fluorescent_hum, "freezer_hum": freezer_hum, "drone": drone,
    "heartbeat": heartbeat, "static": static, "whisper": whisper, "stinger": stinger,
    "thud": thud, "door_creak": door_creak,
    "bus_engine": bus_engine, "air_brake": air_brake, "night_wind": night_wind,
    "radio_tune": radio_tune,
}

if __name__ == "__main__":
    for name, fn in SOUNDS.items():
        save(name, fn(), 0.6 if name in ("drone", "fluorescent_hum", "freezer_hum", "static", "bus_engine", "night_wind") else 0.9)
        print("wrote", name)
