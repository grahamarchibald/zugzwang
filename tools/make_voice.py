#!/usr/bin/env python3
"""Records every German word the game can say aloud (tools/voice_lines.txt, written by tests/dump_speech.gd) with
espeak-ng's German voice, into one Ogg Vorbis file and an index:

    assets/voice/de.ogg    all the recordings, one after another, with a little silence between
    assets/voice/de.json   {"der hund": [start_seconds, length_seconds], ...} (keys lower-case)

Speech.say() plays a word by seeking into the pack. Needs espeak-ng, ffmpeg and numpy.
Run from the project folder:  python3 tools/make_voice.py
"""
import json
import subprocess
import sys
import wave
import io
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
LINES = ROOT / "tools" / "voice_lines.txt"
OUT = ROOT / "assets" / "voice"
RATE = 22050
GAP = 0.35          # seconds of silence between recordings, so a seek never catches the next word
SPEED = 125         # words per minute: a little slower than espeak's default, for learners
VOICE = "de"


def record(text: str) -> np.ndarray:
    wav = subprocess.run(["espeak-ng", "-v", VOICE, "-s", str(SPEED), "-p", "45", "--stdout", text],
                         check=True, capture_output=True).stdout
    with wave.open(io.BytesIO(wav)) as w:
        assert w.getframerate() == RATE and w.getnchannels() == 1
        a = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768.0
    loud = np.nonzero(np.abs(a) > 0.01)[0]
    if loud.size == 0:
        return a[:0]
    pad = int(0.02 * RATE)
    a = a[max(0, loud[0] - pad):loud[-1] + pad]
    peak = float(np.max(np.abs(a))) or 1.0
    return a * (0.85 / peak)


def main() -> None:
    lines = [l.strip() for l in LINES.read_text(encoding="utf-8").splitlines() if l.strip()]
    gap = np.zeros(int(GAP * RATE), dtype=np.float32)
    parts = [gap]
    pos = len(gap)
    index = {}
    for text in lines:
        key = text.lower()
        if key in index:
            continue
        a = record(text)
        if a.size == 0:
            print("nothing recorded for", text, file=sys.stderr)
            continue
        index[key] = [round(pos / RATE, 4), round(len(a) / RATE, 4)]
        parts += [a, gap]
        pos += len(a) + len(gap)
    audio = np.concatenate(parts)
    pcm = (np.clip(audio, -1, 1) * 32767).astype(np.int16).tobytes()
    OUT.mkdir(parents=True, exist_ok=True)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "2", str(OUT / "de.ogg")], input=pcm, check=True)
    (OUT / "de.json").write_text(json.dumps(index, ensure_ascii=False, sort_keys=True, indent=0) + "\n",
                                 encoding="utf-8")
    print(f"{len(index)} recordings, {len(audio) / RATE:.0f} s, {(OUT / 'de.ogg').stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
