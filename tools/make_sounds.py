#!/usr/bin/env python3
"""Generates the game's sound effects into assets/sfx/*.wav.

Everything is synthesized from scratch (sine/square/noise + envelopes), so the sounds are original
and need no third-party assets. Deterministic: the same script always writes the same files.

    python3 tools/make_sounds.py

Mono, 16-bit, 22050 Hz (the level-up is stereo, 44.1 kHz, and needs numpy). Re-run after editing; Godot re-imports the files on next launch.
"""
import math
import os
import random
import struct
import wave

RATE = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sfx")
rng = random.Random(1234)


# --------------------------------------------------------------------------- primitives

def silence(seconds):
    return [0.0] * int(seconds * RATE)


def mix(*tracks, at=None):
    """Sum tracks; `at` gives each track's start offset in seconds."""
    at = at or [0.0] * len(tracks)
    n = max(int(o * RATE) + len(t) for t, o in zip(tracks, at))
    out = [0.0] * n
    for t, o in zip(tracks, at):
        s = int(o * RATE)
        for i, v in enumerate(t):
            out[s + i] += v
    return out


def gain(track, g):
    return [v * g for v in track]


def env(n, attack=0.005, decay=0.2, hold=0.0):
    """Linear attack, optional hold, then exponential decay (time constant `decay` seconds)."""
    out = []
    a = max(1, int(attack * RATE))
    h = int(hold * RATE)
    for i in range(n):
        if i < a:
            out.append(i / a)
        elif i < a + h:
            out.append(1.0)
        else:
            out.append(math.exp(-(i - a - h) / (decay * RATE)))
    return out


def apply(track, envelope):
    return [v * e for v, e in zip(track, envelope)]


def osc(seconds, f0, f1=None, shape="sine", vibrato=0.0, vib_rate=6.0):
    """Oscillator sweeping exponentially from f0 to f1."""
    f1 = f0 if f1 is None else f1
    n = int(seconds * RATE)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / max(1, n - 1)
        f = f0 * (f1 / f0) ** t
        f *= 1.0 + vibrato * math.sin(2 * math.pi * vib_rate * i / RATE)
        phase += f / RATE
        p = phase % 1.0
        if shape == "sine":
            v = math.sin(2 * math.pi * p)
        elif shape == "square":
            v = 1.0 if p < 0.5 else -1.0
        elif shape == "tri":
            v = 4 * abs(p - 0.5) - 1
        else:  # saw
            v = 2 * p - 1
        out.append(v)
    return out


def noise(seconds):
    return [rng.uniform(-1, 1) for _ in range(int(seconds * RATE))]


def lowpass(track, cutoff0, cutoff1=None):
    """One-pole low-pass, cutoff sweeping from cutoff0 to cutoff1 Hz."""
    cutoff1 = cutoff0 if cutoff1 is None else cutoff1
    out = []
    y = 0.0
    n = len(track)
    for i, x in enumerate(track):
        c = cutoff0 + (cutoff1 - cutoff0) * i / max(1, n - 1)
        a = 1 - math.exp(-2 * math.pi * c / RATE)
        y += a * (x - y)
        out.append(y)
    return out


def highpass(track, cutoff):
    low = lowpass(track, cutoff)
    return [x - l for x, l in zip(track, low)]


def echo(track, delay=0.11, feedback=0.35, taps=4):
    out = list(track) + [0.0] * int(delay * RATE * taps)
    d = int(delay * RATE)
    for k in range(1, taps + 1):
        g = feedback ** k
        for i, v in enumerate(track):
            out[i + d * k] += v * g
    return out


def bell(seconds, freq, partials=((1, 1.0), (2.76, 0.5), (5.4, 0.25), (8.9, 0.12)), decay=0.35):
    tracks = []
    for ratio, amp in partials:
        tracks.append(gain(apply(osc(seconds, freq * ratio), env(int(seconds * RATE), 0.002, decay / ratio ** 0.5)), amp))
    return mix(*tracks)


def note(freq, seconds, shape="tri", attack=0.01, decay=0.25, vibrato=0.0):
    return apply(osc(seconds, freq, shape=shape, vibrato=vibrato), env(int(seconds * RATE), attack, decay))


def hz(name):
    """'C5' -> frequency."""
    names = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}
    semis = names[name[0]]
    rest = name[1:]
    if rest.startswith("#"):
        semis += 1
        rest = rest[1:]
    elif rest.startswith("b"):
        semis -= 1
        rest = rest[1:]
    octave = int(rest)
    return 440.0 * 2 ** ((semis + (octave - 4) * 12) / 12)


# --------------------------------------------------------------------------- sounds

def s_swing():
    n = noise(0.2)
    n = lowpass(highpass(n, 400), 900, 3000)
    return gain(apply(n, env(len(n), 0.06, 0.05)), 0.5)


def s_hit():
    thump = apply(osc(0.22, 140, 50), env(int(0.22 * RATE), 0.002, 0.06))
    crack = apply(lowpass(noise(0.08), 2500, 600), env(int(0.08 * RATE), 0.001, 0.02))
    return mix(gain(thump, 0.9), gain(crack, 0.7))


def s_crit():
    base = s_hit()
    crack = apply(highpass(noise(0.1), 1500), env(int(0.1 * RATE), 0.001, 0.025))
    ring = bell(0.45, 880, decay=0.2)
    return mix(gain(base, 1.0), gain(crack, 0.6), gain(ring, 0.3), at=[0, 0, 0.01])


def s_block():
    clang = bell(0.4, 520, partials=((1, 1.0), (2.25, 0.7), (3.33, 0.5), (4.6, 0.35)), decay=0.12)
    click = apply(highpass(noise(0.02), 2000), env(int(0.02 * RATE), 0.001, 0.005))
    return mix(gain(clang, 0.55), gain(click, 0.5))


def s_spell_hit():
    zap = apply(osc(0.3, 900, 240, vibrato=0.04, vib_rate=30), env(int(0.3 * RATE), 0.003, 0.08))
    hiss = apply(lowpass(noise(0.25), 3000, 500), env(int(0.25 * RATE), 0.002, 0.05))
    return mix(gain(zap, 0.5), gain(hiss, 0.4))


def s_fire():
    roar = lowpass(noise(0.7), 600, 1800)
    roar = apply(roar, [math.sin(math.pi * min(1.0, i / (0.7 * RATE))) ** 0.7 for i in range(len(roar))])
    crackles = [0.0] * len(roar)
    for _ in range(18):
        p = rng.randrange(0, len(roar) - 200)
        for k in range(120):
            crackles[p + k] += rng.uniform(-1, 1) * math.exp(-k / 25)
    return mix(gain(roar, 0.8), gain(crackles, 0.3))


def s_frost():
    air = apply(highpass(noise(0.5), 3000), env(int(0.5 * RATE), 0.05, 0.12))
    pings = [gain(bell(0.3, rng.uniform(1800, 3600), decay=0.08), 0.25) for _ in range(6)]
    return mix(gain(air, 0.25), *pings, at=[0] + [0.03 + 0.06 * i for i in range(6)])


def s_holy():
    chord = [note(hz(n), 1.0, "sine", 0.04, 0.35, vibrato=0.004) for n in ["C5", "E5", "G5", "C6"]]
    shimmer = gain(bell(0.9, hz("G6"), decay=0.3), 0.15)
    return gain(echo(mix(*chord, shimmer, at=[0, 0.02, 0.04, 0.06, 0.1]), 0.09, 0.3, 3), 0.28)


def s_heal():
    notes = [note(hz(n), 0.45, "sine", 0.02, 0.15) for n in ["G4", "B4", "D5", "G5"]]
    return gain(echo(mix(*notes, at=[0, 0.08, 0.16, 0.24]), 0.12, 0.3, 3), 0.35)


def s_buff():
    sweep = apply(osc(0.35, 300, 700, "tri"), env(int(0.35 * RATE), 0.02, 0.12))
    return mix(gain(sweep, 0.4), gain(bell(0.35, hz("A5"), decay=0.12), 0.2), at=[0, 0.15])


def s_debuff():
    sweep = apply(osc(0.45, 520, 180, "tri", vibrato=0.06, vib_rate=9), env(int(0.45 * RATE), 0.01, 0.18))
    return gain(lowpass(sweep, 2000), 0.5)


def s_proc():
    a = bell(0.5, hz("E6"), decay=0.15)
    b = bell(0.6, hz("B6"), decay=0.2)
    return gain(echo(mix(a, b, at=[0, 0.08]), 0.1, 0.3, 3), 0.35)


def s_cast():
    """Telegraph: an ominous swell that warns of a wind-up."""
    secs = 0.9
    n = int(secs * RATE)
    swell = [min(1.0, i / (0.7 * RATE)) * (1.0 if i < 0.75 * RATE else math.exp(-(i - 0.75 * RATE) / (0.05 * RATE)))
             for i in range(n)]
    drone = mix(osc(secs, 110, 165, "saw"), gain(osc(secs, 116, 175, "saw"), 0.8))
    drone = lowpass(drone, 300, 1400)
    rumble = lowpass(noise(secs), 200, 500)
    return gain(apply(mix(drone, gain(rumble, 0.8)), swell), 0.35)


def s_interrupt():
    zap = apply(osc(0.22, 1600, 180, "square"), env(int(0.22 * RATE), 0.001, 0.06))
    crack = apply(highpass(noise(0.06), 1200), env(int(0.06 * RATE), 0.001, 0.015))
    return mix(gain(lowpass(zap, 4000), 0.3), gain(crack, 0.6))


def s_shield():
    whomp = apply(osc(0.5, 90, 60), env(int(0.5 * RATE), 0.01, 0.15))
    shimmer = gain(bell(0.5, 660, partials=((1, 1.0), (1.5, 0.6), (2.0, 0.4)), decay=0.25), 0.25)
    return mix(gain(whomp, 0.8), shimmer)


def s_potion():
    bubbles = [apply(osc(0.1, 220 + 60 * i, 640 + 80 * i), env(int(0.1 * RATE), 0.005, 0.03)) for i in range(3)]
    return gain(mix(*bubbles, at=[0, 0.11, 0.21]), 0.45)


def s_victory():
    seq = [("C5", 0.0), ("E5", 0.12), ("G5", 0.24), ("C6", 0.36)]
    lead = [note(hz(n), 0.7 if i == 3 else 0.2, "square", 0.005, 0.25 if i == 3 else 0.08) for i, (n, _) in enumerate(seq)]
    lead = [lowpass(t, 2500) for t in lead]
    pad = [note(hz(n), 0.9, "tri", 0.02, 0.4) for n in ["C4", "G4", "E5"]]
    return gain(mix(*lead, *pad, at=[o for _, o in seq] + [0.36, 0.36, 0.36]), 0.22)


def s_defeat():
    seq = [("G4", 0.0), ("Eb4", 0.3), ("C4", 0.6)]
    tones = [note(hz(n), 0.9 if i == 2 else 0.35, "tri", 0.02, 0.5 if i == 2 else 0.15, vibrato=0.005) for i, (n, _) in enumerate(seq)]
    return gain(lowpass(mix(*tones, at=[o for _, o in seq]), 1500), 0.4)


def s_click():
    return gain(apply(highpass(noise(0.03), 1500), env(int(0.03 * RATE), 0.001, 0.006)), 0.35)


def s_rank_up():
    notes = [note(hz(n), 0.3, "tri", 0.005, 0.12) for n in ["C5", "E5", "G5", "C6", "E6"]]
    sparkle = gain(bell(0.6, hz("G6"), decay=0.2), 0.2)
    return gain(echo(mix(*notes, sparkle, at=[0, 0.07, 0.14, 0.21, 0.28, 0.35]), 0.1, 0.3, 3), 0.3)


def s_dot():
    return gain(apply(osc(0.14, 220, 120), env(int(0.14 * RATE), 0.003, 0.04)), 0.35)


def s_phase():
    secs = 1.1
    growl = lowpass(mix(osc(secs, 70, 55, "saw", vibrato=0.05, vib_rate=11), gain(osc(secs, 105, 82, "saw"), 0.6)), 500)
    rumble = lowpass(noise(secs), 300)
    e = env(int(secs * RATE), 0.15, 0.4)
    return gain(apply(mix(growl, gain(rumble, 0.7)), e), 0.5)


def s_coin():
    """Loot: a few coins clinking into the purse."""
    return mix(bell(0.25, 2350, decay=0.07), bell(0.25, 2780, decay=0.06), bell(0.3, 2500, decay=0.08), at=[0.0, 0.07, 0.15])


def s_bell():
    """A great bell, far off (the opening, 0.72.5)."""
    b = bell(3.6, 196.0, partials=((0.5, 0.8), (1, 1.0), (1.19, 0.55), (1.5, 0.35), (2, 0.5), (2.67, 0.2), (4.1, 0.1)), decay=1.1)
    return gain(lowpass(b, 2200, 700), 0.42)


def s_stamp():
    """A seal pressed into wax."""
    thump = apply(osc(0.3, 105, 42), env(int(0.3 * RATE), 0.002, 0.09))
    press = apply(lowpass(noise(0.16), 1400, 300), env(int(0.16 * RATE), 0.004, 0.05))
    return mix(gain(thump, 0.95), gain(press, 0.6))


SOUNDS = {
    "swing": s_swing, "hit": s_hit, "crit": s_crit, "block": s_block, "spell_hit": s_spell_hit,
    "fire": s_fire, "frost": s_frost, "holy": s_holy, "heal": s_heal, "buff": s_buff, "debuff": s_debuff,
    "proc": s_proc, "cast": s_cast, "interrupt": s_interrupt, "shield": s_shield, "potion": s_potion,
    "victory": s_victory, "defeat": s_defeat, "click": s_click, "rank_up": s_rank_up, "dot": s_dot,
    "phase": s_phase, "coin": s_coin, "bell": s_bell, "stamp": s_stamp,
}


def write(name, samples):
    peak = max(1e-6, max(abs(v) for v in samples))
    scale = min(1.0, 0.95 / peak)  # never clip; quieter sounds stay quieter
    tail = int(0.01 * RATE)  # 10 ms fade-out avoids clicks
    for i in range(1, min(tail, len(samples)) + 1):
        samples[-i] *= (i - 1) / tail
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, v * scale)) * 32767)) for v in samples))
    return path


def level_up():
    """The level-up moment (0.73.5), 44.1 kHz stereo, timed to scripts/ui/level_up.gd: air drawn in, then at 0.38 s a
    deep bloom, horns climbing into an open D major chord with a wordless choir over it, and bells ringing out above."""
    import numpy as np
    sr, length, burst = 44100, 4.2, 0.38
    n = int(sr * length)
    t = np.arange(n) / sr
    g = np.random.default_rng(735)

    def swell(start, attack, hold, decay):
        x = t - start
        up = np.clip(x / attack, 0, 1) ** 1.5
        return np.where(x < 0, 0, up * np.where(x < attack + hold, 1, np.exp(-(x - attack - hold) / decay)))

    def band(sig, lo, hi):   # a gentle band-pass over the whole signal
        f = np.fft.rfftfreq(len(sig), 1 / sr)
        h = 1 / (1 + (f / hi) ** 4) * (1 - 1 / (1 + (f / max(lo, 1e-3)) ** 4))
        return np.fft.irfft(np.fft.rfft(sig) * h, len(sig))

    def tone(freq, bright, drift=0.0, rate=5.2, phase=0.0):   # partials that fall off: soft brass or a voice
        ph = 2 * np.pi * freq * t + drift * np.sin(2 * np.pi * rate * t + phase) * freq / rate
        return sum(np.sin(k * ph + phase * k) * np.exp(-(k - 1) / bright) / k ** 0.6 for k in range(1, 13) if k * freq < 15000)

    left, right = np.zeros(n), np.zeros(n)

    def put(sig, pan=0.0, vol=1.0):
        left[:] += sig * vol * np.sqrt((1 - pan) / 2)
        right[:] += sig * vol * np.sqrt((1 + pan) / 2)

    # air drawn in, brighter and brighter, then let go
    for i, (lo, hi) in enumerate([(300, 900), (900, 2600), (2600, 7000)]):
        rise = np.clip((t - i * 0.08) / (burst - i * 0.08), 0, 1) ** 2.2 * np.where(t < burst, 1, np.exp(-(t - burst) / (0.34 - i * 0.07)))
        put(band(g.standard_normal(n), lo, hi) * rise, (-0.4, 0.4, 0.0)[i], (1.1, 0.9, 0.5)[i])
    # the bloom: a soft deep drum under it all
    x = np.clip(t - burst, 0, None)
    put(np.sin(2 * np.pi * (46 * x + 34 * 0.09 * (1 - np.exp(-x / 0.09)))) * swell(burst, 0.006, 0.03, 0.42), 0, 1.5)
    # horns: D, A, D, F sharp, A climb quickly and stay
    for i, name in enumerate(["D3", "A3", "D4", "F#4", "A4"]):
        at = burst + 0.055 * i
        for d in (-0.0016, 0.0017):
            put(tone(hz(name) * (1 + d), 2.6, 0.0025, 5.0, i + d * 900) * swell(at, 0.05, 0.55, 0.62), (i - 2) * 0.16 + d * 120, 0.30)
    # the choir: open vowels an octave up, slow to come and slow to go
    for i, name in enumerate(["D4", "A4", "D5", "F#5", "A5"]):
        v = sum(tone(hz(name) * (1 + d), 3.2, 0.006, 4.6 + 0.3 * j, j * 1.7 + i) for j, d in enumerate((-0.004, 0.0, 0.0045)))
        vowel = band(v, 500, 1150) + 0.35 * band(v, 2300, 3100)
        put(vowel * swell(burst + 0.05, 0.38, 0.75, 0.75), (-0.6, 0.5, -0.2, 0.3, 0.0)[i], 0.26)
    # bells above, running up and ringing out
    for i, name in enumerate(["D6", "F#6", "A6", "D7", "F#6", "A6", "D7", "F#7"]):
        at = burst + 0.10 + 0.085 * i + (0.22 if i > 3 else 0)
        f = hz(name)
        b = sum(a * np.sin(2 * np.pi * f * r * np.clip(t - at, 0, None)) * np.exp(-np.clip(t - at, 0, None) * (1.9 + 1.5 * r))
                for r, a in ((1, 1.0), (2.01, 0.35), (2.76, 0.3), (5.4, 0.12)))
        put(np.where(t < at, 0, b), -0.7 + 0.2 * i, 0.32 if i < 4 else 0.24)
    # a stone hall round it
    out = []
    for dry in (left, right):
        ir = g.standard_normal(int(sr * 1.9)) * np.exp(-np.arange(int(sr * 1.9)) / sr / 0.42)
        ir = band(ir, 180, 5200)
        size = 1 << int(np.ceil(np.log2(n + len(ir))))
        wet = np.fft.irfft(np.fft.rfft(dry, size) * np.fft.rfft(ir, size), size)[:n]
        out.append(dry + wet * 0.30 * np.sqrt(np.mean(dry ** 2) / np.mean(wet ** 2)))
    both = np.stack(out, 1)
    both = np.tanh(both / np.abs(both).max() * 1.5)
    both *= np.clip((length - t) / 0.7, 0, 1)[:, None] ** 1.5 * 0.8 / np.abs(both).max()
    path = os.path.join(OUT, "level_up.wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes((both * 32767).astype("<i2").tobytes())


def main():
    os.makedirs(OUT, exist_ok=True)
    level_up()
    total = 0
    for name, fn in SOUNDS.items():
        rng.seed(sum(map(ord, name)))
        path = write(name, fn())
        total += os.path.getsize(path)
    print("wrote %d sounds (%d KB) to %s" % (len(SOUNDS), total // 1024, os.path.normpath(OUT)))


if __name__ == "__main__":
    main()
