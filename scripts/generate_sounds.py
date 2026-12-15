#!/usr/bin/env python3
"""Synthesizes the small set of original WAV sounds used by Lucky Twelve."""
from array import array
from math import sin, pi, exp, tau
from random import Random
from pathlib import Path
import struct
import wave

SR = 44100
ROOT = Path(__file__).resolve().parent.parent / "Sources/LuckyTwelveApp/Resources/Sounds"
ROOT.mkdir(parents=True, exist_ok=True)


def mixer(duration):
    return array("f", [0.0]) * int(SR * duration)


def add(buf, start, samples):
    i0 = int(start * SR)
    for i, v in enumerate(samples):
        j = i0 + i
        if 0 <= j < len(buf):
            buf[j] += v


def env_ad(t, attack, tau, total, floor=0.0):
    if t < 0 or t > total:
        return 0.0
    a = min(1.0, t / max(attack, 1e-5))
    d = exp(-max(0.0, t - attack) / max(tau, 1e-5))
    # short fade at the very end to avoid clicks
    end_fade = min(1.0, (total - t) / 0.008) if total - t < 0.008 else 1.0
    return a * (floor + (1 - floor) * d) * end_fade


def tone(freq, dur, amp=0.2, kind="sine", attack=0.005, tau=0.2, vibrato=0.0, vibrato_rate=5.0, glide=1.0):
    n = int(dur * SR)
    out = array("f", [0.0]) * n
    phase = 0.0
    for i in range(n):
        t = i / SR
        f = freq * (glide ** (t / max(dur, 1e-5))) if glide != 1.0 else freq
        if vibrato:
            f *= 1 + vibrato * sin(tau * vibrato_rate * t)
        phase += tau * f / SR
        s = sin(phase)
        if kind == "tri":
            s = (2 / pi) * (sin(phase) + sin(3 * phase) / 9 + sin(5 * phase) / 25)
        elif kind == "bell":
            s = 0.68 * sin(phase) + 0.2 * sin(2.01 * phase) + 0.09 * sin(3.99 * phase) + 0.03 * sin(6.0 * phase)
        elif kind == "warm":
            s = 0.78 * sin(phase) + 0.18 * sin(2 * phase) + 0.04 * sin(3 * phase)
        out[i] = amp * env_ad(t, attack, tau, dur) * s
    return out


def noise(dur, amp=0.1, tau=0.05, attack=0.001, seed=1, lowpass=0.22):
    rnd = Random(seed)
    n = int(dur * SR)
    out = array("f", [0.0]) * n
    state = 0.0
    for i in range(n):
        state += (rnd.uniform(-1, 1) - state) * lowpass
        out[i] = amp * env_ad(i / SR, attack, tau, dur) * state
    return out


def finish(buf, name, peak=0.82, fade=0.012):
    n = len(buf)
    # Normalize and apply start/end de-click.
    m = max(1e-9, max(abs(v) for v in buf))
    gain = peak / m
    f1 = max(1, int(fade * SR))
    data = array("h")
    for i, v in enumerate(buf):
        g = 1.0
        if i < f1: g = i / f1
        if i > n - f1: g = (n - i) / f1
        s = max(-1.0, min(1.0, v * gain * g))
        data.append(int(s * 32767))
    with wave.open(str(ROOT / (name + ".wav")), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print(name, round(n / SR, 2), "s")


def seq(buf, notes, kind="bell", amp=0.22, attack=0.005, tau=0.25, spacing=0.07, dur=None):
    for idx, freq in enumerate(notes):
        d = dur if dur else max(0.25, spacing * 4.5)
        add(buf, idx * spacing, tone(freq, d, amp, kind, attack, tau))


# ----- Simple mechanical and UI sounds -----
b = mixer(0.045)
add(b, 0, tone(1750, 0.045, 0.5, "sine", 0.001, 0.012))
add(b, 0, noise(0.03, 0.25, 0.008, 0.0005, seed=3, lowpass=0.5))
finish(b, "tick", 0.6, 0.004)

b = mixer(0.06)
add(b, 0, tone(1220, 0.06, 0.55, "sine", 0.001, 0.017))
add(b, 0, noise(0.03, 0.25, 0.009, 0.0005, seed=4, lowpass=0.5))
finish(b, "roll_tick", 0.55, 0.004)

b = mixer(0.1)
for j, f in enumerate([2150, 2580, 1980]):
    add(b, j * 0.018, tone(f, 0.05, 0.35, "sine", 0.001, 0.013))
finish(b, "stake_tick", 0.45, 0.004)

b = mixer(0.32)
for j, f in enumerate([1480, 1975, 2637]):
    add(b, j * 0.055, tone(f, 0.3, 0.4, "bell", 0.003, 0.09))
add(b, 0.005, tone(200, 0.1, 0.3, "tri", 0.003, 0.04))
finish(b, "stake_max", 0.72)

b = mixer(0.56)
add(b, 0, tone(120, 0.26, 0.65, "tri", 0.003, 0.08, glide=0.75))
add(b, 0.015, noise(0.18, 0.2, 0.05, 0.002, seed=8, lowpass=0.25))
seq(b, [523.25, 659.25, 783.99, 1046.5], "bell", 0.26, 0.003, 0.16, 0.052, 0.46)
finish(b, "lamp_lock", 0.8)

b = mixer(0.95)
seq(b, [392.0, 493.88, 587.33, 783.99, 987.77, 1174.66], "bell", 0.26, 0.003, 0.22, 0.07, 0.55)
add(b, 0.16, noise(0.5, 0.045, 0.25, 0.03, seed=12, lowpass=0.55))
finish(b, "warm_lamp", 0.76)

b = mixer(0.56)
add(b, 0, noise(0.16, 0.3, 0.05, 0.001, seed=13, lowpass=0.32))
add(b, 0.02, tone(150, 0.22, 0.55, "tri", 0.002, 0.06, glide=0.76))
# spring boing
add(b, 0.10, tone(240, 0.42, 0.7, "tri", 0.004, 0.22, vibrato=0.12, vibrato_rate=12, glide=1.75))
add(b, 0.16, noise(0.3, 0.09, 0.15, 0.06, seed=14, lowpass=0.4))
finish(b, "plunger", 0.82)

b = mixer(0.62)
add(b, 0, tone(240, 0.18, 0.4, "tri", 0.003, 0.04, glide=1.3))
add(b, 0.06, tone(330, 0.15, 0.3, "tri", 0.003, 0.04, glide=0.8))
add(b, 0.15, tone(180, 0.3, 0.25, "tri", 0.01, 0.13, glide=0.8))
add(b, 0.08, noise(0.25, 0.08, 0.06, 0.01, seed=7, lowpass=0.2))
finish(b, "lever_pull", 0.55)

for i, f in enumerate([1180, 1500, 1790, 1390], start=1):
    b = mixer(0.075)
    add(b, 0, tone(f, 0.07, 0.42, "sine", 0.0008, 0.015))
    add(b, 0.0, noise(0.04, 0.22, 0.007, 0.0002, seed=20 + i, lowpass=0.55))
    finish(b, f"peg_{i}", 0.55, 0.003)

# ----- Wins and misses -----
b = mixer(1.1)
seq(b, [523.25, 659.25, 783.99, 1046.5], "bell", 0.3, 0.004, 0.3, 0.095, 0.8)
add(b, 0.28, tone(1567.98, 0.54, 0.18, "bell", 0.004, 0.18))
add(b, 0.28, noise(0.4, 0.04, 0.2, 0.05, seed=22, lowpass=0.6))
finish(b, "win_small", 0.8)

b = mixer(2.0)
seq(b, [523.25, 659.25, 783.99, 1046.5, 1318.5, 1568.0, 2093.0], "bell", 0.28, 0.004, 0.34, 0.095, 1.1)
seq(b, [261.63, 329.63, 392.0, 523.25], "warm", 0.14, 0.04, 0.62, 0.095, 1.4)
add(b, 0.47, tone(1046.5, 1.3, 0.16, "bell", 0.01, 0.4))
for k in range(9):
    add(b, 0.47 + k * 0.075, tone(2093 + (k % 3) * 260, 0.18, 0.07, "bell", 0.002, 0.05))
add(b, 0.32, noise(0.95, 0.055, 0.38, 0.08, seed=23, lowpass=0.6))
finish(b, "win_big", 0.86)

b = mixer(0.85)
# A soft, falling two-note sigh.
add(b, 0, tone(392.0, 0.32, 0.42, "warm", 0.006, 0.18, glide=0.92))
add(b, 0.22, tone(293.66, 0.58, 0.36, "warm", 0.01, 0.25, glide=0.73))
add(b, 0.22, tone(146.83, 0.58, 0.16, "tri", 0.02, 0.28, glide=0.78))
add(b, 0.06, noise(0.25, 0.035, 0.1, 0.02, seed=31, lowpass=0.2))
finish(b, "lose", 0.5)

# ----- Background loop: 8 bars, 96 BPM, 20.00 seconds -----
BPM = 84.0
BEAT = 60.0 / BPM
BAR = 4 * BEAT
DUR = 8 * BAR
b = mixer(DUR)

N = {"C": 261.63, "D": 293.66, "E": 329.63, "F": 349.23, "G": 392.0,
     "A": 440.0, "B": 493.88}
def hz(name, octave):
    base = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}[name]
    # semitones relative to A4=440. C4 = 60 => offset from A4.
    semis = {'C': 3, 'D': -7, 'E': -5, 'F': -4, 'G': -2, 'A': 0, 'B': 2}[name]
    semis += 12 * (octave - 4)
    return 440.0 * (2 ** (semis / 12))

bars = [
    ("A2", [("C", 4), ("E", 4), ("G", 4), ("B", 4)], [("C", 4), ("E", 4), ("G", 4), ("B", 4), ("E", 5), ("D", 5), ("B", 4), ("G", 4)]),
    ("F2", [("A", 3), ("C", 4), ("E", 4), ("G", 4)], [("F", 4), ("A", 4), ("C", 5), ("E", 5), ("G", 4), ("C", 5), ("E", 5), ("A", 4)]),
    ("C2", [("E", 4), ("G", 4), ("B", 4), ("D", 5)], [("C", 4), ("E", 4), ("G", 4), ("B", 4), ("D", 5), ("B", 4), ("G", 4), ("E", 4)]),
    ("G2", [("B", 3), ("D", 4), ("E", 4), ("A", 4)], [("B", 3), ("D", 4), ("G", 4), ("B", 4), ("D", 5), ("G", 4), ("E", 4), ("D", 4)]),
]

for pass_no in range(2):
    for bar_index, (bass, chord, arp) in enumerate(bars):
        bar_start = (pass_no * 4 + bar_index) * BAR
        # warm pad: slow swell, very low
        for nname, octave in chord:
            f = hz(nname, octave)
            d = BAR * 0.96
            pad = tone(f, d, 0.017, "warm", 0.35, 2.2)
            # fade the tail gently
            for i in range(int(0.45 * SR)):
                idx = len(pad) - int(0.45 * SR) + i
                if 0 <= idx < len(pad):
                    pad[idx] *= (1 - i / (0.45 * SR))
            add(b, bar_start, pad)
        # bass on beats one and three
        bf = hz(bass[0], int(bass[1:]))
        for beat_offset in (0.0, 2.0):
            add(b, bar_start + beat_offset * BEAT, tone(bf, 1.35 * BEAT, 0.21, "tri", 0.02, 0.55 * BEAT))
        # music-box arpeggio, an eighth note apart
        for step, (nname, octave) in enumerate(arp):
            f = hz(nname, octave)
            at = bar_start + step * (BEAT / 2)
            add(b, at, tone(f, 0.72, 0.115 if pass_no == 0 else 0.095, "bell", 0.004, 0.17))
            if pass_no == 1 and step in (2, 5):
                add(b, at, tone(f * 2, 0.55, 0.04, "bell", 0.003, 0.12))
        # a quiet wood tick on beats 2 and 4
        add(b, bar_start + 1 * BEAT, noise(0.045, 0.032, 0.012, 0.001, seed=50 + bar_index, lowpass=0.16))
        add(b, bar_start + 3 * BEAT, noise(0.045, 0.028, 0.012, 0.001, seed=60 + bar_index, lowpass=0.16))

# Gentle roll-off at loop ends is intentionally absent: every envelope ends at zero before DUR.
finish(b, "music", 0.55, 0.04)

print("Generated", len(list(ROOT.glob("*.wav"))), "WAV files in", ROOT)
