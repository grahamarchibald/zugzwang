#!/usr/bin/env python3
"""Generates the game's music and ambience loops into assets/music/*.ogg.

Everything is synthesized here (additive plucks, flutes, pads, drums; shaped noise for surf, wind and fire),
and the tunes are composed by a small seeded generator over hand-picked modes and chord progressions, so the
music is original and needs no third-party assets. Deterministic: the same script writes the same loops.

Every loop is rendered *circularly*: notes, reverb tails and noise swells that run past the end wrap round to
the start, so the files loop without a seam.

    python3 tools/make_music.py            # everything
    python3 tools/make_music.py town surf  # just these

Needs numpy and ffmpeg (libvorbis). Mono, 32 kHz, Ogg Vorbis.
"""
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "music")


# --------------------------------------------------------------------------- buffers and helpers

def place(buf, sig, start):
    """Adds `sig` into the circular buffer at sample `start`, wrapping past the end."""
    n = len(buf)
    start %= n
    sig = sig[:n]
    first = min(len(sig), n - start)
    buf[start:start + first] += sig[:first]
    if first < len(sig):
        buf[:len(sig) - first] += sig[first:]


def t_axis(seconds):
    return np.arange(int(seconds * SR)) / SR


def midi_hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def adsr(n, attack=0.01, release=0.1, sustain_level=1.0, decay=0.0):
    t = np.arange(n) / SR
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    if decay > 0:
        a = a * (sustain_level + (1 - sustain_level) * np.exp(-np.maximum(t - attack, 0) / decay))
    r = np.clip((n / SR - t) / max(release, 1e-4), 0, 1)
    return a * r


def shaped_noise(n, rng, lo=20, hi=8000, tilt=0.0):
    """Circular noise with energy between lo and hi Hz; tilt < 0 darkens (dB per octave)."""
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    gain_ = ((f >= lo) & (f <= hi)).astype(float)
    edge = 0.25   # soft band edges
    gain_ = np.where(f < lo, np.exp(-((lo - f) / (lo * edge + 1)) ** 2), gain_)
    gain_ = np.where(f > hi, np.exp(-((f - hi) / (hi * edge + 1)) ** 2), gain_)
    if tilt:
        gain_ *= (np.maximum(f, 20) / 1000.0) ** (tilt / 6.02)
    out = np.fft.irfft(spec * gain_, n)
    return out / (np.std(out) + 1e-9)


def reverb(buf, seconds=2.0, mix=0.3, dark=6000, seed=7):
    """Circular convolution with a decaying-noise room (so the tail wraps into the loop's start)."""
    n = len(buf)
    rng = np.random.default_rng(seed)
    ir_len = min(int(seconds * 1.4 * SR), n)
    t = np.arange(ir_len) / SR
    ir = rng.standard_normal(ir_len) * np.exp(-t * 6.9 / seconds)
    ir[: int(0.012 * SR)] = 0   # pre-delay
    ir_full = np.zeros(n)
    ir_full[:ir_len] = ir
    spec = np.fft.rfft(ir_full)
    f = np.fft.rfftfreq(n, 1 / SR)
    spec *= 1 / (1 + (f / dark) ** 2)
    wet = np.fft.irfft(np.fft.rfft(buf) * spec, n)
    wet *= (np.std(buf) + 1e-9) / (np.std(wet) + 1e-9)
    return buf * (1 - mix * 0.5) + wet * mix


def master(buf, rms=0.11, ceiling=0.89):
    buf = buf - np.mean(buf)
    buf = buf * (rms / (np.sqrt(np.mean(buf ** 2)) + 1e-9))
    return np.tanh(buf / ceiling) * ceiling   # gentle limiter


# --------------------------------------------------------------------------- instruments

def pluck(freq, dur, bright=1.0, decay=1.2):
    """Harp / lute: harmonics that fade faster the higher they are."""
    t = t_axis(dur + 0.05)
    out = np.zeros_like(t)
    for k in range(1, 11):
        if freq * k > SR / 2.3:
            break
        out += (bright ** (k - 1)) / k ** 1.2 * np.sin(2 * np.pi * freq * k * t) * np.exp(-t * (1.0 + 0.9 * k) / decay)
    return out * adsr(len(t), 0.003, 0.05)


def flute(freq, dur, rng, breath=0.05, vib=0.004):
    t = t_axis(dur)
    ph = 2 * np.pi * freq * t + (vib * freq / 5.2) * np.sin(2 * np.pi * 5.2 * t) * np.clip(t / 0.4, 0, 1)
    out = np.sin(ph) + 0.22 * np.sin(2 * ph) + 0.07 * np.sin(3 * ph)
    out += breath * shaped_noise(len(t), rng, freq * 0.8, freq * 3.0)
    return out * adsr(len(t), 0.06, min(0.12, dur * 0.4))


def saw(freq, t, n_harm=14, bright=0.8):
    out = np.zeros_like(t)
    for k in range(1, n_harm + 1):
        if freq * k > SR / 2.3:
            break
        out += (bright ** (k - 1)) / k * np.sin(2 * np.pi * freq * k * t)
    return out


def pad(freqs, dur, bright=0.55, attack=0.6, release=0.8):
    t = t_axis(dur)
    out = np.zeros_like(t)
    for f in freqs:
        for det in (-0.0025, 0.0025):
            out += saw(f * (1 + det), t, 10, bright)
    return out / max(1, len(freqs)) * adsr(len(t), attack, release)


def organ(freqs, dur, attack=0.15, release=0.4):
    t = t_axis(dur)
    out = np.zeros_like(t)
    for f in freqs:
        for k, a in ((1, 1.0), (2, 0.5), (3, 0.25), (4, 0.18), (6, 0.08)):
            if f * k < SR / 2.3:
                out += a * np.sin(2 * np.pi * f * k * t)
    return out / max(1, len(freqs)) * adsr(len(t), attack, release)


def strings(freq, dur, bright=0.7, attack=0.04, release=0.15):
    t = t_axis(dur)
    vib = 1 + 0.003 * np.sin(2 * np.pi * 5.5 * t)
    out = saw(freq, t * vib, 12, bright) + saw(freq * 1.004, t * vib, 12, bright)
    return out * 0.5 * adsr(len(t), attack, release)


def bass(freq, dur, decay=0.6):
    t = t_axis(dur)
    out = np.sin(2 * np.pi * freq * t) + 0.35 * np.sin(4 * np.pi * freq * t) + 0.12 * np.sin(6 * np.pi * freq * t)
    return out * np.exp(-t / decay) * adsr(len(t), 0.006, 0.04)


def bell(freq, dur=2.5):
    t = t_axis(dur)
    out = np.zeros_like(t)
    for ratio, amp, d in ((1, 1.0, 1.0), (2.76, 0.45, 0.5), (5.4, 0.22, 0.3), (8.93, 0.1, 0.18)):
        out += amp * np.sin(2 * np.pi * freq * ratio * t) * np.exp(-t / (d * dur * 0.4))
    return out * adsr(len(t), 0.002, 0.05)


def kick(rng):
    t = t_axis(0.4)
    f = 45 + 85 * np.exp(-t / 0.04)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.13)


def frame_drum(rng, pitch=95):
    t = t_axis(0.35)
    f = pitch * (1 + 0.35 * np.exp(-t / 0.03))
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.12)
    slap = shaped_noise(len(t), rng, 300, 3000) * np.exp(-t / 0.02) * 0.35
    return body + slap


def snare(rng):
    t = t_axis(0.25)
    return shaped_noise(len(t), rng, 900, 7000) * np.exp(-t / 0.06) * 0.8 + np.sin(2 * np.pi * 190 * t) * np.exp(-t / 0.05) * 0.5


def shaker(rng, length=0.07):
    t = t_axis(length)
    return shaped_noise(len(t), rng, 4000, 12000) * np.exp(-t / 0.018) * 0.35


# --------------------------------------------------------------------------- composition

MODES = {
    "ionian": [0, 2, 4, 5, 7, 9, 11], "dorian": [0, 2, 3, 5, 7, 9, 10], "phrygian": [0, 1, 3, 5, 7, 8, 10],
    "lydian": [0, 2, 4, 6, 7, 9, 11], "mixolydian": [0, 2, 4, 5, 7, 9, 10], "aeolian": [0, 2, 3, 5, 7, 8, 10],
    "harmonic": [0, 2, 3, 5, 7, 8, 11],
}

RHYTHMS = {   # one bar of 4 beats
    "calm": [[2, 2], [3, 1], [4], [2, 1, 1], [1, 1, 2], [1.5, 0.5, 2]],
    "lively": [[1, 1, 1, 1], [1.5, 0.5, 1, 1], [0.5, 0.5, 1, 2], [1, 0.5, 0.5, 2], [2, 1, 1], [1, 1, 2]],
    "drive": [[0.5, 0.5, 1, 0.5, 0.5, 1], [1, 1, 0.5, 0.5, 1], [1.5, 0.5, 1.5, 0.5], [0.5] * 4 + [2], [1, 1, 1, 1]],
}


class Song:
    def __init__(self, cfg):
        self.cfg = cfg
        self.rng = np.random.default_rng(cfg["seed"])
        self.root = cfg["root"]
        self.scale = MODES[cfg["mode"]]
        self.beat = 60.0 / cfg["bpm"]
        self.bar = self.beat * 4
        self.bars = len(cfg["chords"])
        self.n = int(round(self.bars * self.bar * SR))
        self.buf = {}

    def deg(self, d):
        return self.root + 12 * (d // 7) + self.scale[d % 7]

    def chord(self, bar):
        r = self.cfg["chords"][bar % self.bars]
        return [r, r + 2, r + 4]

    def track(self, name):
        if name not in self.buf:
            self.buf[name] = np.zeros(self.n)
        return self.buf[name]

    def at(self, bar, beat):
        return int(round((bar * self.bar + beat * self.beat) * SR))

    # ---- melody: phrases of 4 bars, AA'BA; chord tones on strong beats, steps between
    def phrase(self, first_bar, end_deg, style, start):
        notes = []
        cur = start
        lo, hi = self.cfg.get("range", (5, 13))
        for b in range(4):
            bar = first_bar + b
            rhythm = list(RHYTHMS[style][self.rng.integers(len(RHYTHMS[style]))])
            if b == 3:
                rhythm = [2, 2] if style == "calm" else [1, 1, 2]
            beat = 0.0
            for i, length in enumerate(rhythm):
                tones = [c + 7 * o for c in self.chord(bar) for o in (0, 1, 2)]
                if b == 3 and i == len(rhythm) - 1:
                    target = min((d for d in range(lo, hi + 1) if (d - end_deg) % 7 == 0), key=lambda d: abs(d - cur))
                    cur = target
                elif beat in (0.0, 2.0):
                    near = sorted((d for d in tones if lo <= d <= hi), key=lambda d: abs(d - cur))
                    cur = near[min(len(near) - 1, int(self.rng.integers(0, 2)))]
                else:
                    cur = int(np.clip(cur + self.rng.choice([-2, -1, -1, 1, 1, 2]), lo, hi))
                rest = self.rng.random() < self.cfg.get("rests", 0.08) and not (b == 3 and i == len(rhythm) - 1)
                if not rest:
                    notes.append((bar, beat, length, cur))
                beat += length
        return notes

    def melody(self, style):
        a = self.phrase(0, 4, style, 9)
        out = list(a)
        a2 = [n for n in a if n[0] < 3]
        out += [(bar + 4, beat, ln, d) for bar, beat, ln, d in a2]
        out += self.phrase(7, 0, style, a2[-1][3] if a2 else 7)
        if self.bars >= 16:
            out += self.phrase(8, 4, style, 11)
            out += self.phrase(12, 0, style, 9)
        return out

    def render_melody(self, inst, style, gain_=0.5, octave=0, every=1):
        tr = self.track("melody")
        for bar, beat, length, d in self.melody(style):
            if bar >= self.bars or bar % every:
                continue
            f = midi_hz(self.deg(d) + 12 * octave)
            dur = length * self.beat * 0.95
            if inst == "flute":
                sig = flute(f, dur, self.rng)
            elif inst == "strings":
                sig = strings(f, dur)
            elif inst == "bell":
                sig = bell(f, max(dur, 1.5))
            else:
                sig = pluck(f, max(dur, 1.0), 0.75, 1.0)
            place(tr, sig * gain_, self.at(bar, beat))

    def render_chords(self, inst, gain_=0.3, octave=-1):
        tr = self.track("chords")
        for bar in range(self.bars):
            fs = [midi_hz(self.deg(d) + 12 * octave) for d in self.chord(bar)]
            dur = self.bar + 0.6
            sig = pad(fs, dur) if inst == "pad" else organ(fs, dur)
            place(tr, sig * gain_, self.at(bar, 0) - int(0.1 * SR))

    def render_arp(self, gain_=0.3, step=0.5, octave=0, pattern=(0, 1, 2, 3, 2, 1, 0, 1)):
        tr = self.track("arp")
        per_bar = int(4 / step)
        for bar in range(self.bars):
            c = self.chord(bar)
            tones = [c[0], c[1], c[2], c[0] + 7]
            for i in range(per_bar):
                d = tones[pattern[i % len(pattern)]]
                f = midi_hz(self.deg(d) + 12 * octave)
                place(tr, pluck(f, 1.2, 0.6, 0.8) * gain_ * (1.0 if i % 2 == 0 else 0.75), self.at(bar, i * step))

    def render_bass(self, gain_=0.45, pattern=(0, 2), eighths=False):
        tr = self.track("bass")
        for bar in range(self.bars):
            r = self.chord(bar)[0]
            f = midi_hz(self.deg(r) - 24)
            if eighths:
                for i in range(8):
                    ff = f * (2 if i in (3, 7) else 1)
                    place(tr, bass(ff, self.beat * 0.48, 0.25) * gain_, self.at(bar, i * 0.5))
            else:
                for b in pattern:
                    place(tr, bass(f, self.beat * 1.8) * gain_, self.at(bar, b))

    def render_drone(self, gain_=0.2):
        tr = self.track("drone")
        t = np.arange(self.n) / SR
        loop_s = self.n / SR
        wob = 1 + 0.25 * np.sin(2 * np.pi * t * (round(loop_s / 6) / loop_s))
        for m in (self.root - 24, self.root - 17):
            f = round(midi_hz(m) * loop_s) / loop_s   # a whole number of cycles, so the loop has no click
            tr += gain_ * wob * (np.sin(2 * np.pi * f * t) + 0.3 * np.sin(4 * np.pi * f * t) + 0.12 * np.sin(6 * np.pi * f * t))

    def render_drums(self, pattern, gain_=0.5):
        """pattern: {instrument: [beats within a bar]}, repeated every bar."""
        tr = self.track("drums")
        for bar in range(self.bars):
            for inst, beats in pattern.items():
                for b in beats:
                    if inst == "kick":
                        s = kick(self.rng)
                    elif inst == "drum":
                        s = frame_drum(self.rng)
                    elif inst == "low":
                        s = frame_drum(self.rng, 70) * 1.2
                    elif inst == "snare":
                        s = snare(self.rng)
                    else:
                        s = shaker(self.rng)
                    place(tr, s * gain_ * (0.8 + 0.2 * self.rng.random()), self.at(bar, b))

    def mix(self, levels, room=2.0, wet=0.3):
        out = np.zeros(self.n)
        for name, buf in self.buf.items():
            out += buf * levels.get(name, 1.0)
        return master(reverb(out, room, wet, seed=self.cfg["seed"]), self.cfg.get("rms", 0.1))


# --------------------------------------------------------------------------- the tunes

def tune(cfg, build):
    s = Song(cfg)
    build(s)
    return s.mix(cfg.get("levels", {}), cfg.get("room", 2.0), cfg.get("wet", 0.3))


def m_title():
    cfg = {"seed": 11, "root": 57, "mode": "aeolian", "bpm": 72, "range": (6, 13), "rms": 0.09, "room": 2.6, "wet": 0.38,
           "chords": [0, 5, 2, 6, 0, 5, 3, 4, 5, 2, 6, 3, 0, 5, 3, 4]}

    def build(s):
        s.render_chords("pad", 0.32)
        s.render_arp(0.22, 0.5, -1)
        s.render_melody("flute", "calm", 0.36)
        s.render_bass(0.3, (0,))
    return tune(cfg, build)


def m_abbey():
    cfg = {"seed": 3, "root": 62, "mode": "dorian", "bpm": 64, "range": (5, 12), "rms": 0.085, "room": 3.2, "wet": 0.45,
           "rests": 0.15, "chords": [0, 6, 3, 0, 0, 4, 6, 0, 3, 0, 6, 4, 0, 6, 3, 0]}

    def build(s):
        s.render_chords("organ", 0.3)
        s.render_melody("flute", "calm", 0.3)
        s.render_arp(0.12, 1.0, 0, (0, 2, 1, 3))
    return tune(cfg, build)


def m_town():
    cfg = {"seed": 21, "root": 67, "mode": "mixolydian", "bpm": 108, "range": (4, 12), "rms": 0.1, "room": 1.4, "wet": 0.22,
           "chords": [0, 3, 6, 0, 0, 3, 4, 0, 3, 0, 6, 4, 0, 3, 6, 0]}

    def build(s):
        s.render_arp(0.22, 0.5, -1, (0, 2, 1, 2, 3, 2, 1, 2))
        s.render_melody("flute", "lively", 0.34)
        s.render_bass(0.36, (0, 2))
        s.render_drums({"drum": [0, 2.5], "low": [1.5], "shaker": [0.5, 1, 1.5, 2, 3, 3.5]}, 0.32)
    return tune(cfg, build)


def m_wilds():
    cfg = {"seed": 5, "root": 65, "mode": "lydian", "bpm": 84, "range": (5, 12), "rms": 0.09, "room": 2.2, "wet": 0.32,
           "rests": 0.12, "chords": [0, 1, 0, 4, 0, 1, 5, 4, 3, 1, 0, 4, 5, 1, 4, 0]}

    def build(s):
        s.render_chords("pad", 0.2)
        s.render_arp(0.2, 0.5, 0, (0, 1, 2, 3, 2, 1, 2, 1))
        s.render_melody("flute", "calm", 0.33)
        s.render_bass(0.26, (0,))
    return tune(cfg, build)


def m_coast():
    cfg = {"seed": 17, "root": 57, "mode": "dorian", "bpm": 76, "range": (4, 11), "rms": 0.09, "room": 2.8, "wet": 0.36,
           "chords": [0, 0, 6, 6, 3, 3, 4, 4, 0, 6, 3, 4, 5, 3, 4, 0]}

    def build(s):
        s.render_chords("pad", 0.3)
        s.render_melody("strings", "calm", 0.25, 0)
        s.render_bass(0.34, (0, 2.5))
        s.render_drums({"low": [0], "drum": [2.5]}, 0.2)
    return tune(cfg, build)


def m_mine():
    cfg = {"seed": 29, "root": 52, "mode": "phrygian", "bpm": 58, "range": (5, 12), "rms": 0.075, "room": 3.5, "wet": 0.5,
           "rests": 0.4, "chords": [0, 0, 1, 0, 0, 6, 1, 0, 0, 0, 1, 0]}

    def build(s):
        s.render_drone(0.25)
        s.render_melody("bell", "calm", 0.16, 0, every=2)
        s.render_arp(0.1, 2.0, -1, (0, 1))
        s.render_drums({"low": [0]}, 0.18)
    return tune(cfg, build)


def m_battle():
    cfg = {"seed": 41, "root": 62, "mode": "harmonic", "bpm": 132, "range": (5, 13), "rms": 0.12, "room": 1.2, "wet": 0.18,
           "rests": 0.03, "chords": [0, 0, 5, 4, 0, 0, 5, 4, 3, 3, 0, 4, 5, 3, 4, 4]}

    def build(s):
        s.render_bass(0.4, eighths=True)
        s.render_chords("pad", 0.18)
        s.render_melody("strings", "drive", 0.3)
        s.render_drums({"kick": [0, 1.5, 2.5], "snare": [1, 3], "shaker": [0.5, 1.5, 2.5, 3.5], "drum": [3.75]}, 0.42)
    return tune(cfg, build)


def m_boss():
    cfg = {"seed": 43, "root": 60, "mode": "phrygian", "bpm": 144, "range": (4, 12), "rms": 0.125, "room": 1.8, "wet": 0.22,
           "rests": 0.03, "chords": [0, 0, 1, 1, 0, 0, 6, 1, 5, 5, 1, 1, 0, 6, 1, 0]}

    def build(s):
        s.render_bass(0.45, eighths=True)
        s.render_chords("organ", 0.26)
        s.render_melody("strings", "drive", 0.32)
        s.render_drums({"kick": [0, 0.5, 2, 2.5], "low": [1.5, 3.5], "snare": [1, 3], "shaker": [0.5, 1.5, 2.5, 3.5]}, 0.45)
    return tune(cfg, build)


# --------------------------------------------------------------------------- ambience (32 s circular loops)

AMB_LEN = 32.0


def periodic(n, cycles, phase=0.0):
    """A smooth 0..1 swell that repeats a whole number of times over the loop."""
    t = np.arange(n) / n
    return 0.5 + 0.5 * np.sin(2 * np.pi * (cycles * t + phase))


def gull(rng):
    out = []
    for i in range(int(rng.integers(2, 5))):
        dur = rng.uniform(0.22, 0.42)
        t = t_axis(dur)
        f0 = rng.uniform(1500, 1900)
        f = f0 * (1.05 - 0.35 * (t / dur)) * (1 + 0.015 * np.sin(2 * np.pi * 34 * t))
        ph = 2 * np.pi * np.cumsum(f) / SR
        s = np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.3 * np.sin(3 * ph) + 0.15 * np.sin(4 * ph)
        out.append(s * np.sin(np.pi * t / dur) ** 0.7)
        out.append(np.zeros(int(rng.uniform(0.06, 0.14) * SR)))
    return np.concatenate(out)


def a_surf():
    rng = np.random.default_rng(101)
    n = int(AMB_LEN * SR)
    buf = np.zeros(n)
    wash = shaped_noise(n, rng, 60, 1400, -3)
    hiss = shaped_noise(n, rng, 1500, 7000)
    env_w = np.zeros(n)
    env_h = np.zeros(n)
    for k, at in enumerate([0.5, 8.6, 16.2, 24.4]):   # four waves, a little uneven
        t = t_axis(9.0)
        rise = np.clip(t / 2.6, 0, 1) ** 2
        fall = np.exp(-np.maximum(t - 2.6, 0) / 2.2)
        w = rise * fall * (0.85 + 0.15 * (k % 2))
        place(env_w, w, int(at * SR))
        place(env_h, np.exp(-np.maximum(t - 2.6, 0) / 0.9) * (t > 2.5), int(at * SR))
    buf += wash * (0.25 + env_w) + hiss * env_h * 0.35
    for at in [3.0, 11.5, 19.0, 27.6]:
        place(buf, gull(rng) * 0.35, int(at * SR))
    return master(reverb(buf, 1.6, 0.25), 0.09)


def a_wind():
    rng = np.random.default_rng(102)
    n = int(AMB_LEN * SR)
    low = shaped_noise(n, rng, 80, 600, -3) * (0.45 + 0.55 * periodic(n, 2, 0.1))
    mid = shaped_noise(n, rng, 500, 1600) * (0.15 + 0.5 * periodic(n, 3, 0.6) ** 2)
    whistle = shaped_noise(n, rng, 880, 960) * 0.4 * periodic(n, 1, 0.3) ** 3
    return master(low + mid + whistle, 0.08)


def a_drips():
    rng = np.random.default_rng(103)
    n = int(AMB_LEN * SR)
    buf = shaped_noise(n, rng, 30, 220, -4) * 0.12
    for i in range(22):
        f0 = rng.uniform(900, 2400)
        t = t_axis(0.18)
        f = f0 * (1 + 0.6 * np.clip(t / 0.04, 0, 1))
        s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.035)
        place(buf, s * rng.uniform(0.3, 0.8), int(rng.uniform(0, AMB_LEN) * SR))
    return master(reverb(buf, 3.0, 0.55), 0.06)


def a_birds():
    rng = np.random.default_rng(104)
    n = int(AMB_LEN * SR)
    buf = shaped_noise(n, rng, 2000, 9000) * 0.03 * (0.5 + periodic(n, 4, 0.2))   # leaves
    for i in range(26):
        kind = int(rng.integers(3))
        if kind == 0:   # quick rising chips
            parts = []
            for j in range(int(rng.integers(3, 7))):
                t = t_axis(0.05)
                f = np.linspace(2600, 4600, len(t)) * rng.uniform(0.9, 1.1)
                parts += [np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * t / 0.05), np.zeros(int(0.035 * SR))]
            s = np.concatenate(parts)
        elif kind == 1:   # two-note whistle
            a, b = rng.uniform(2600, 3200), rng.uniform(2000, 2500)
            t = t_axis(0.16)
            env_ = np.sin(np.pi * t / 0.16)
            s = np.concatenate([np.sin(2 * np.pi * a * t) * env_, np.zeros(int(0.05 * SR)), np.sin(2 * np.pi * b * t) * env_])
        else:   # warble
            t = t_axis(rng.uniform(0.4, 0.8))
            f = 3100 + 450 * np.sin(2 * np.pi * rng.uniform(18, 28) * t)
            s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * t / t[-1]) ** 0.5
        place(buf, s * rng.uniform(0.15, 0.45), int(rng.uniform(0, AMB_LEN) * SR))
    return master(reverb(buf, 1.2, 0.3), 0.05)


def a_hearth():
    rng = np.random.default_rng(105)
    n = int(AMB_LEN * SR)
    roar = shaped_noise(n, rng, 40, 380, -3) * (0.5 + 0.2 * periodic(n, 5) + 0.1 * periodic(n, 13, 0.3))
    buf = roar * 0.5
    for i in range(380):
        ln = int(rng.uniform(0.002, 0.009) * SR)
        click = rng.standard_normal(ln) * np.exp(-np.arange(ln) / (ln / 3))
        place(buf, click * rng.exponential(0.35), int(rng.uniform(0, AMB_LEN) * SR))
    for at in [6.0, 19.5, 27.0]:   # a mug set down somewhere
        place(buf, bell(rng.uniform(1700, 2300), 0.5) * 0.12, int(at * SR))
    return master(reverb(buf, 0.9, 0.2), 0.06)


TRACKS = {
    "title": m_title, "abbey": m_abbey, "town": m_town, "wilds": m_wilds, "coast": m_coast, "mine": m_mine,
    "battle": m_battle, "boss": m_boss,
    "surf": a_surf, "wind": a_wind, "drips": a_drips, "birds": a_birds, "hearth": a_hearth,
}


def write(name, samples):
    os.makedirs(OUT, exist_ok=True)
    pcm = (np.clip(samples, -1, 1) * 32767).astype("<i2")
    with tempfile.TemporaryDirectory() as tmp:
        wav_path = os.path.join(tmp, name + ".wav")
        with wave.open(wav_path, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        out = os.path.join(OUT, name + ".ogg")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav_path, "-c:a", "libvorbis", "-q:a", "3",
                        "-map_metadata", "-1", "-fflags", "+bitexact", out], check=True)
    print("wrote %-7s %5.1fs  %4d KB" % (name, len(samples) / SR, os.path.getsize(out) // 1024))


def main():
    names = sys.argv[1:] or list(TRACKS)
    for name in names:
        write(name, TRACKS[name]())


if __name__ == "__main__":
    main()
