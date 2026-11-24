"""Generates the showcase audio from scratch (no samples, no licences): a quiet ambient bed and four UI sounds.
Run: python3 make-audio.py  ->  music.wav, pop.wav, click.wav, whoosh.wav, chime.wav (48 kHz, 16-bit)."""
import math
import random
import struct
import sys
import wave
from pathlib import Path

SR = 48000
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).parent
random.seed(7)


def write(name, left, right=None):
    right = right or left
    peak = max(1e-9, max(max(abs(x) for x in left), max(abs(x) for x in right)))
    gain = 0.89 / peak
    with wave.open(str(OUT / name), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<hh", int(l * gain * 32767), int(r * gain * 32767))
                               for l, r in zip(left, right)))


def lowpass(xs, cutoff):
    a = 1 - math.exp(-2 * math.pi * cutoff / SR)
    y, out = 0.0, []
    for x in xs:
        y += a * (x - y)
        out.append(y)
    return out


def midi(n):
    return 440 * 2 ** ((n - 69) / 12)


# ---------- Music: 45 s, 84 bpm, four soft chords with a slow pad and a sparse pluck ----------
DUR = 45.5
N = int(DUR * SR)
beat = 60 / 84
bar = beat * 4
chords = [[53, 57, 60, 64], [57, 60, 64, 67], [48, 55, 59, 64], [55, 59, 62, 66]]   # Fmaj7 Am7 Cmaj7 G(add#11)
L = [0.0] * N
R = [0.0] * N


def add_tone(start, length, freq, amp, attack, release, pan=0.0, detune=0.0, harmonics=(1.0, 0.25, 0.08)):
    s0, n = int(start * SR), int(length * SR)
    for i in range(n):
        j = s0 + i
        if j >= N:
            break
        t = i / SR
        env = min(1.0, t / attack) * min(1.0, (length - t) / release) if length - t > 0 else 0
        env = max(env, 0.0)
        v = 0.0
        for k, h in enumerate(harmonics, start=1):
            v += h * math.sin(2 * math.pi * freq * k * t * (1 + detune))
        v *= amp * env
        L[j] += v * (1 - pan) * 0.5
        R[j] += v * (1 + pan) * 0.5


t = 0.0
ci = 0
while t < DUR:
    ch = chords[ci % 4]
    for k, n in enumerate(ch):
        # pad: two slightly detuned voices per note, slow swell
        add_tone(t, bar * 1.15, midi(n), 0.10, 1.4, 1.2, pan=-0.35 + 0.23 * k, detune=0.0012)
        add_tone(t, bar * 1.15, midi(n), 0.08, 1.6, 1.2, pan=0.35 - 0.23 * k, detune=-0.0012)
    add_tone(t, bar, midi(ch[0] - 12), 0.12, 0.6, 0.8, harmonics=(1.0, 0.1))           # soft bass
    for s in range(8):                                                                     # sparse pluck, 8th notes
        if random.random() < 0.55:
            note = ch[(s * 3) % 4] + 12
            add_tone(t + s * beat / 2, 0.9, midi(note), 0.05, 0.005, 0.85, pan=random.uniform(-0.5, 0.5),
                     harmonics=(1.0, 0.35, 0.12, 0.05))
    t += bar
    ci += 1

L, R = lowpass(L, 3200), lowpass(R, 3200)
fade_in, fade_out = int(1.2 * SR), int(3.0 * SR)
for i in range(N):
    g = min(1.0, i / fade_in) * min(1.0, (N - i) / fade_out)
    L[i] *= g
    R[i] *= g
write("music.wav", L, R)


# ---------- UI sounds ----------
def sound(length, fn):
    return [fn(i / SR) for i in range(int(length * SR))]


# pop: the wheel opening (short, round, rising)
pop = sound(0.18, lambda t: math.sin(2 * math.pi * (520 + 900 * t) * t) * math.exp(-t * 34))
write("pop.wav", lowpass(pop, 4000))

# click: a drop landing (soft woody tick)
click = sound(0.09, lambda t: (math.sin(2 * math.pi * 1800 * t) * 0.5 + math.sin(2 * math.pi * 420 * t))
              * math.exp(-t * 70))
write("click.wav", lowpass(click, 5000))

# whoosh: filtered noise swell for transitions
noise = [random.uniform(-1, 1) for _ in range(int(0.55 * SR))]
env = [math.sin(math.pi * min(1.0, i / len(noise))) ** 2 for i in range(len(noise))]
wl = lowpass([n * e for n, e in zip(noise, env)], 900)
wr = lowpass([n * e for n, e in zip(reversed(noise), env)], 900)
write("whoosh.wav", wl, wr)

# chime: two soft bells for the call to action
chime = sound(1.8, lambda t: (math.sin(2 * math.pi * midi(84) * t) + 0.6 * math.sin(2 * math.pi * midi(91) * max(0, t - 0.12))
                              * (t > 0.12)) * math.exp(-t * 2.4))
write("chime.wav", lowpass(chime, 6000))
print("wrote audio to", OUT)
