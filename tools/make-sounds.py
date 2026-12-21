"""Synthesizes the game's sound effects into TidalTycoon/Sounds/*.wav (mono, 16-bit, 44.1 kHz).
Everything is generated here, so there are no audio licenses to worry about.
Usage: python3 tools/make-sounds.py"""
import math, random, struct, wave, pathlib

RATE = 44100
OUT = pathlib.Path(__file__).resolve().parent.parent / "TidalTycoon" / "Sounds"
random.seed(7)

def tone(freq, dur, vol=0.5, attack=0.004, decay=None, harmonics=((1, 1.0),), sweep_to=None):
    """A note with a fast attack and an exponential fade. `sweep_to` glides the pitch."""
    n = int(RATE * dur)
    decay = decay or dur / 4
    out, phase = [], 0.0
    for i in range(n):
        t = i / RATE
        f = freq if sweep_to is None else freq * (sweep_to / freq) ** (t / dur)
        phase += 2 * math.pi * f / RATE
        env = min(1.0, t / attack) * math.exp(-t / decay)
        out.append(vol * env * sum(a * math.sin(phase * h) for h, a in harmonics))
    return out

def noise(dur, vol=0.3, attack=0.05):
    n, out, last = int(RATE * dur), [], 0.0
    for i in range(n):
        t = i / RATE
        last = last * 0.85 + random.uniform(-1, 1) * 0.15  # soft low-pass: sounds like water
        env = min(1.0, t / attack) * math.sin(math.pi * min(1.0, t / dur))
        out.append(vol * env * last * 3)
    return out

def mix(*parts):
    """parts: (start_seconds, samples)"""
    length = max(int(start * RATE) + len(s) for start, s in parts)
    out = [0.0] * length
    for start, s in parts:
        o = int(start * RATE)
        for i, v in enumerate(s):
            out[o + i] += v
    return out

def save(name, samples):
    peak = max(1e-9, max(abs(v) for v in samples))
    scale = min(1.0, 0.9 / peak)
    tail = int(RATE * 0.004)  # fade the last few ms to avoid clicks
    data = bytearray()
    for i, v in enumerate(samples):
        if i >= len(samples) - tail:
            v *= (len(samples) - i) / tail
        data += struct.pack("<h", int(max(-1, min(1, v * scale)) * 32767))
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE); w.writeframes(bytes(data))

bell = ((1, 1.0), (2, 0.35), (3, 0.12))
OUT.mkdir(parents=True, exist_ok=True)
# Bubble pop when you tap a business.
save("tap", tone(340, 0.12, 0.6, sweep_to=820, decay=0.04))
# Coin ding when you buy.
save("buy", mix((0, tone(988, 0.07, 0.35, harmonics=bell, decay=0.03)),
                (0.055, tone(1319, 0.28, 0.4, harmonics=bell, decay=0.08))))
# Two-note "welcome aboard" when you hire a manager.
save("hire", mix((0, tone(784, 0.16, 0.4, harmonics=bell, decay=0.06)),
                 (0.11, tone(1047, 0.35, 0.4, harmonics=bell, decay=0.1))))
# Rising arpeggio for milestones.
save("milestone", mix(*[(k * 0.075, tone(f, 0.3, 0.35, harmonics=bell, decay=0.09))
                        for k, f in enumerate([523, 659, 784, 1047])],
                      (0.3, tone(1568, 0.5, 0.18, harmonics=bell, decay=0.15))))
# Whoosh of water plus a rising tone for the tide surge.
save("surge", mix((0, noise(0.8, 0.35)), (0.05, tone(220, 0.7, 0.3, sweep_to=660, decay=0.4, attack=0.1))))
# Deep, slow chord for the high tide reset.
save("tide", mix((0, noise(1.2, 0.25, attack=0.2)),
                 *[(k * 0.12, tone(f, 1.4, 0.25, harmonics=bell, decay=0.5, attack=0.02))
                   for k, f in enumerate([196, 247, 294, 392])]))
for f in sorted(OUT.glob("*.wav")):
    print(f.name, f.stat().st_size, "bytes")
