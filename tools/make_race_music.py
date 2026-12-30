"""Komponiert die drei Rennstücke (eigene Komposition, reine Synthese, keine Samples).

Aufruf: python tools/make_race_music.py   (braucht ffmpeg)
"""
import array, math, os, random, subprocess, wave

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "music")
random.seed(7)


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def kick():
    out, ph = [], 0.0
    for i in range(int(SR * 0.22)):
        t = i / SR
        ph += (48 + 130 * math.exp(-t * 34)) / SR
        out.append(math.tanh(2.2 * math.sin(math.tau * ph)) * math.exp(-t * 13))
    return out


def snare():
    out, prev = [], 0.0
    for i in range(int(SR * 0.2)):
        t = i / SR
        n = random.uniform(-1, 1)
        hp, prev = n - prev * 0.6, n
        out.append(hp * 0.62 * math.exp(-t * 19) + math.sin(math.tau * 188 * t) * 0.55 * math.exp(-t * 26))
    return out


def hat(decay):
    out, a, b = [], 0.0, 0.0
    for i in range(int(SR * min(0.25, 5 / decay))):
        n = random.uniform(-1, 1)
        hp = n - 2 * a + b
        b, a = a, n
        out.append(hp * 0.28 * math.exp(-i / SR * decay))
    return out


_cache = {}


def synth(midi, dur, kind):
    key = (midi, round(dur, 4), kind)
    if key in _cache:
        return _cache[key]
    f = hz(midi)
    n = int(SR * dur)
    out, low = [0.0] * n, 0.0
    detune = {"bass": (1.0, 1.006), "lead": (0.996, 1.0, 1.005), "pad": (0.993, 1.0, 1.008), "arp": (1.0,)}[kind]
    phases = [random.random() for _ in detune]
    for i in range(n):
        t = i / SR
        s = 0.0
        vib = 1.0 + (0.004 * math.sin(math.tau * 5.5 * t) if kind == "lead" and t > 0.14 else 0.0)
        for k, d in enumerate(detune):
            phases[k] = (phases[k] + f * d * vib / SR) % 1.0
            p = phases[k]
            s += (1.0 if p < 0.32 else -0.47) if kind == "arp" else 2 * p - 1
        s /= len(detune)
        if kind == "bass":
            cut = 0.05 + 0.30 * math.exp(-t * 14)
            low += cut * (s - low)
            s = math.tanh(2.4 * (low * 1.2 + 0.5 * math.sin(math.tau * f * 0.5 * t)))
            env = min(1.0, t * 300) * math.exp(-t * 3.0)
        elif kind == "lead":
            low += 0.34 * (s - low)
            s = low
            env = min(1.0, t * 70) * (0.75 + 0.25 * math.exp(-t * 6))
        elif kind == "pad":
            low += 0.09 * (s - low)
            s = low
            env = min(1.0, t * 3.5)
        else:
            low += 0.5 * (s - low)
            s = low
            env = min(1.0, t * 400) * math.exp(-t * 17)
        out[i] = s * env * min(1.0, (dur - t) * 60)
    _cache[key] = out
    return out


class Mix:
    def __init__(self, length):
        self.n = length
        self.l = [0.0] * length
        self.r = [0.0] * length

    def add(self, sample, at, gain, pan=0.0):
        gl, gr = gain * min(1.0, 1 - pan), gain * min(1.0, 1 + pan)
        for i, v in enumerate(sample):
            j = (at + i) % self.n  # Ausklang läuft an den Anfang: nahtlose Schleife
            self.l[j] += v * gl
            self.r[j] += v * gr


def song(name, bpm, root, chords, riff, hook, four_on_floor):
    step = 60 / bpm / 4
    bar = 16 * step
    bars = 48
    total = int(SR * bar * bars)
    drums, music = Mix(total), Mix(total)
    k, s, ch, oh = kick(), snare(), hat(90), hat(22)
    kicks = []
    for b in range(bars):
        section = (b // 8) % 6  # Intro, Strophe, Refrain, Strophe, Break, Refrain
        chorus = section in (2, 5)
        breakdown = section == 4
        offset, minor = chords[(b // 2) % len(chords)]
        base = root + offset
        triad = [0, 3 if minor else 4, 7]
        start = int(SR * bar * b)
        at = lambda i: start + int(SR * step * i)
        for i in range(16):
            is_kick = (i % 4 == 0) if four_on_floor else (i in (0, 3, 10) or (i == 8 and chorus))
            if is_kick and not (breakdown and b % 8 < 4):
                drums.add(k, at(i), 0.95)
                kicks.append(at(i))
            if i in (4, 12) and section != 0:
                drums.add(s, at(i), 0.7)
            if i % 2 == 0 or chorus:
                drums.add(oh if i % 4 == 2 and section != 0 else ch, at(i), 0.55 if i % 4 == 2 else 0.35, 0.25)
            if riff[i] is not None and not (breakdown and b % 8 < 4):
                music.add(synth(base - 24 + riff[i], step * 1.6, "bass"), at(i), 0.42)
            if chorus or section in (0, 3):
                note = base + 12 + triad[(i * (2 if chorus else 1)) % 3] + (12 if i % 8 >= 4 else 0)
                music.add(synth(note, step * 1.4, "arp"), at(i), 0.13, -0.5 if i % 2 else 0.5)
                music.add(synth(note, step * 1.4, "arp"), at(i + 3), 0.05, 0.6 if i % 2 else -0.6)
        for j, iv in enumerate(triad):
            music.add(synth(base + iv, bar, "pad"), start, 0.085 if chorus or breakdown else 0.055, (j - 1) * 0.6)
        if chorus or (breakdown and b % 8 >= 4):
            for i, iv, length in hook[b % len(hook)]:
                note = synth(root + 12 + iv, step * length, "lead")
                music.add(note, at(i), 0.24)
                music.add(note, at(i + 3), 0.075, -0.7)
                music.add(note, at(i + 6), 0.04, 0.7)
        if b % 8 == 7:  # Übergang: Snare-Wirbel
            for i in range(8, 16):
                drums.add(s, at(i), 0.18 + 0.05 * (i - 8))
    # Seitenketten-Effekt: Die Musik atmet mit der Bassdrum
    duck = [1.0] * total
    shape = [0.38 + 0.62 * min(1.0, i / (SR * 0.2)) for i in range(int(SR * 0.2))]
    for start in kicks:
        for i, v in enumerate(shape):
            j = (start + i) % total
            duck[j] = min(duck[j], v)
    pcm = array.array("h", bytes(total * 4))
    for i in range(total):
        pcm[i * 2] = int(30000 * math.tanh((drums.l[i] + music.l[i] * duck[i]) * 0.9))
        pcm[i * 2 + 1] = int(30000 * math.tanh((drums.r[i] + music.r[i] * duck[i]) * 0.9))
    tmp = os.path.join(OUT, name + ".wav")
    with wave.open(tmp, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "4", os.path.join(OUT, name + ".ogg")], check=True)
    os.remove(tmp)
    print(name, round(total / SR, 1), "s", flush=True)


_ = None
# Overdrive Alley (A-Moll, treibend)
song("match1", 150, 57, [(0, True), (-4, False), (3, False), (-2, False)],
     [0, _, 12, 0, _, 0, 12, _, 0, _, 12, 0, 10, _, 7, 12],
     [[(0, 12, 3), (3, 15, 3), (6, 19, 4), (10, 17, 2), (12, 15, 4)], [(0, 12, 6), (8, 10, 2), (10, 12, 6)],
      [(0, 15, 3), (3, 19, 3), (6, 22, 4), (10, 20, 2), (12, 19, 4)], [(0, 17, 4), (4, 15, 4), (8, 14, 8)]], True)
# Chrome Pursuit (E-Moll, Breakbeat)
song("match2", 168, 52, [(0, True), (0, True), (-4, False), (-2, False)],
     [0, 0, _, 0, 12, _, 0, 0, _, 0, 3, _, 5, _, 7, 10],
     [[(0, 19, 2), (2, 19, 2), (4, 22, 4), (8, 24, 2), (10, 22, 6)], [(0, 19, 4), (4, 17, 4), (8, 15, 4), (12, 17, 4)],
      [(0, 19, 2), (2, 19, 2), (4, 22, 4), (8, 27, 4), (12, 26, 4)], [(0, 24, 8), (8, 22, 8)]], False)
# Last Lap Voltage (D-Moll, hymnisch)
song("match3", 140, 50, [(0, True), (8, False), (10, False), (7, True)],
     [0, _, 0, 12, _, 0, _, 12, 0, _, 0, 12, _, 10, 12, _],
     [[(0, 24, 4), (4, 19, 2), (6, 22, 6), (12, 24, 4)], [(0, 27, 6), (6, 26, 2), (8, 24, 8)],
      [(0, 22, 4), (4, 24, 4), (8, 26, 4), (12, 29, 4)], [(0, 31, 6), (6, 29, 4), (10, 26, 6)]], True)
