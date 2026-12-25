"""Plays the three songs of the truck radio and writes them to assets/music/*.ogg.

The melodies are original and written below as notes; the instruments are synthesised here, without samples.
Usage: python tools/music.py path/to/ffmpeg [cumbia bambuco currulao]      Needs numpy.
"""
import subprocess
import sys
from pathlib import Path

import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "music"
SEMITONES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
rng = np.random.default_rng(24)


def hertz(name, shift=0):
    step = SEMITONES[name[0]] + (1 if "#" in name else 0) - (1 if "b" in name else 0)
    return 440.0 * 2 ** ((step + 12 * (int(name[-1]) + 1) - 69 + shift) / 12)


# --- Instruments: each returns a mono note -------------------------------------------------------------

def fade(sound, attack=0.004, release=0.03):
    a, r = int(attack * RATE), min(len(sound), int(release * RATE))
    sound[:a] *= np.linspace(0, 1, a)
    sound[-r:] *= np.linspace(1, 0, r)
    return sound


def string(freq, seconds, bright=0.5, ring=0.996):
    """Karplus-Strong plucked string, worked out one period at a time and resampled to be in tune."""
    period = int(RATE / freq)
    true = period + 0.5
    n = int(seconds * RATE * 1.02) + 2 * period
    out = np.zeros(n + period)
    noise = rng.uniform(-1, 1, period + 1)
    for _ in range(int(1 + (1 - bright) * 5)):
        noise = (noise + np.roll(noise, 1)) / 2
    noise -= np.roll(noise, period // 5) * 0.7
    out[:period + 1] = noise
    for k in range(period + 1, n, period):
        block = min(period, n - k)
        out[k:k + block] = ring * 0.5 * (out[k - period:k - period + block] + out[k - period - 1:k - period - 1 + block])
    want = np.arange(int(seconds * RATE)) * (freq * true / RATE)
    return fade(np.interp(want, np.arange(len(out)), out), 0.001, 0.05)


def marimba(freq, seconds=1.1, soft=0.0):
    t = np.arange(int(seconds * RATE)) / RATE
    out = np.sin(2 * np.pi * freq * t) * np.exp(-t * (4.2 + freq / 260))
    out += 0.32 * np.sin(2 * np.pi * freq * 3.98 * t) * np.exp(-t * (15 + freq / 90)) * (1 - soft)
    out += 0.12 * np.sin(2 * np.pi * freq * 9.7 * t) * np.exp(-t * 48) * (1 - soft)
    out += 0.16 * np.sin(2 * np.pi * freq * 1.004 * t) * np.exp(-t * 2.6)      # The bamboo tube below the key.
    knock = rng.normal(0, 1, len(t)) * np.exp(-t * 420) * 0.12
    return fade(out + knock, 0.0015, 0.05)


def reed(freq, seconds, cents=9):
    """Accordion: two banks of reeds slightly out of tune."""
    t = np.arange(int(seconds * RATE)) / RATE
    out = np.zeros(len(t))
    for detune in (-cents, cents):
        f = freq * 2 ** (detune / 1200)
        for h in range(1, 15):
            if f * h < 9000:
                out += np.sin(2 * np.pi * f * h * t + h * 1.3) / h ** (0.95 if h % 2 else 1.25)
    swell = 1 - 0.25 * np.exp(-t * 9)
    return fade(out * swell * 0.28, 0.018, 0.05)


def flute(freq, seconds, breath=0.05):
    t = np.arange(int(seconds * RATE)) / RATE
    wobble = 0.0045 * np.sin(2 * np.pi * 5.1 * t) * np.clip((t - 0.18) * 5, 0, 1)
    phase = 2 * np.pi * np.cumsum(freq * (1 + wobble - 0.012 * np.exp(-t * 45))) / RATE
    out = np.sin(phase) + 0.34 * np.sin(2 * phase + 0.4) + 0.12 * np.sin(3 * phase) + 0.04 * np.sin(4 * phase)
    air = rng.normal(0, 1, len(t))
    air = np.convolve(air, np.ones(6) / 6, "same") * breath * (1 + 3 * np.exp(-t * 30))
    return fade((out + air) * (0.86 + 0.14 * np.sin(2 * np.pi * 5.1 * t)), 0.03, 0.06) * 0.6


def bass(freq, seconds):
    t = np.arange(int(seconds * RATE)) / RATE
    out = np.sin(2 * np.pi * freq * t) + 0.45 * np.sin(4 * np.pi * freq * t) * np.exp(-t * 5)
    out += 0.2 * np.sin(6 * np.pi * freq * t) * np.exp(-t * 9)
    return fade(out * np.exp(-t * 2.2), 0.006, 0.05)


def drum(low, high, seconds, skin=0.25, slap=60):
    t = np.arange(int(seconds * RATE)) / RATE
    pitch = low + (high - low) * np.exp(-t * 34)
    out = np.sin(2 * np.pi * np.cumsum(pitch) / RATE) * np.exp(-t * (5 / seconds))
    return fade(out + rng.normal(0, 1, len(t)) * np.exp(-t * slap) * skin, 0.001, 0.02)


def hiss(seconds, dark=2, shape=30.0, grain=0):
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    out = np.diff(rng.normal(0, 1, n + 1))
    out = np.convolve(out, np.ones(dark) / dark, "same")
    if grain:                                   # Scraped teeth of the guacharaca.
        out *= 0.35 + 0.65 * (np.sin(2 * np.pi * grain * t) > 0.1)
    return fade(out * np.sin(np.pi * np.clip(t / seconds, 0, 1)) ** 0.5 * np.exp(-t * shape * 0.2), 0.002, 0.01)


# --- Mixer ---------------------------------------------------------------------------------------------

class Song:
    def __init__(self, bars, per_bar, beat):
        self.per_bar, self.beat = per_bar, beat          # beat = seconds of one eighth note.
        self.length = int(bars * per_bar * beat * RATE)
        self.dry = np.zeros((2, self.length))
        self.wet = np.zeros((2, self.length))

    def add(self, sound, when, volume=1.0, pan=0.0, room=0.2, human=0.005):
        """`when` in eighth notes. Whatever rings past the end wraps to the start, so the loop is seamless."""
        start = int((when * self.beat + rng.normal(0, human)) * RATE)
        volume *= rng.uniform(0.9, 1.04)
        where = (start + np.arange(len(sound))) % self.length
        for side, gain in enumerate((np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4))):
            np.add.at(self.dry[side], where, sound * volume * gain)
            np.add.at(self.wet[side], where, sound * volume * gain * room)

    def tune(self, play, notes, bar, volume=0.5, pan=0.0, room=0.3, shift=0, legato=0.94):
        """Notes are written as "A4 2, - 1, C5 3": name and length in eighths. "-" is a rest."""
        at = bar * self.per_bar
        for item in notes.replace("|", ",").split(","):
            name, length = item.split()
            if name != "-":
                self.add(play(hertz(name, shift), float(length) * self.beat * legato), at, volume, pan, room)
            at += float(length)
        assert (at - bar * self.per_bar) % self.per_bar == 0, f"bar does not add up: {notes}"

    def save(self, name, ffmpeg, air=0.0):
        """`air` = decibels added to the highs."""
        size = int(1.7 * RATE)
        t = np.arange(size) / RATE
        mix = self.dry.copy()
        for side in range(2):
            tail = rng.normal(0, 1, size) * np.exp(-t * 4.2) * np.clip(t * 90, 0, 1)
            tail = np.convolve(tail, np.ones(5) / 5, "same") / 26
            spectrum = np.fft.rfft(self.wet[side]) * np.fft.rfft(np.pad(tail, (0, self.length - size)))
            mix[side] += np.fft.irfft(spectrum, self.length)
        low = np.fft.rfft(mix)
        low[:, :int(35 * self.length / RATE)] = 0        # Nothing useful below 35 Hz on a phone.
        freq = np.fft.rfftfreq(self.length, 1 / RATE)
        low *= 1 + (10 ** (air / 20) - 1) * freq ** 2 / (freq ** 2 + 2200.0 ** 2)
        mix = np.fft.irfft(low, self.length)
        mix = np.tanh(mix / np.sqrt(np.mean(mix ** 2)) * 0.16 * 1.05) / 1.05
        mix *= 0.89 / np.max(np.abs(mix))
        OUT.mkdir(parents=True, exist_ok=True)
        target = OUT / f"{name}.ogg"
        subprocess.run([ffmpeg, "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-",
                        "-c:a", "libvorbis", "-q:a", "2.5", str(target)], input=mix.T.astype("<f4").tobytes(), check=True)
        loud = 20 * np.log10(np.sqrt(np.mean(mix ** 2)))
        print(f"{name}: {self.length / RATE:.1f} s, {loud:.1f} dB, {target.stat().st_size // 1024} KB")


CHORDS = {
    "Am": "A3 C4 E4", "Dm": "A3 D4 F4", "E7": "G#3 D4 E4", "C": "G3 C4 E4", "G": "G3 B3 D4", "F": "A3 C4 F4",
    "D": "A3 D4 F#4", "A7": "G3 C#4 E4", "D7": "A3 C4 F#4", "Bm": "B3 D4 F#4", "F#7": "A#3 C#4 E4", "Em": "G3 B3 E4",
}
ROOTS = {"Am": "A2 E3", "Dm": "D3 A2", "E7": "E2 B2", "C": "C3 G2", "G": "G2 D3", "F": "F2 C3", "D": "D3 A2", "A7": "A2 E3",
         "D7": "D3 A2", "Bm": "B2 F#2", "F#7": "F#2 C#3", "Em": "E2 B2"}


# --- Cumbia: the sugar cane plain ----------------------------------------------------------------------

def cumbia(ffmpeg):
    s = Song(40, 8, 0.3125)
    a = ("- 1, A4 1, C5 1, E5 1, E5 2, D5 1, C5 1 | E5 3, - 2, C5 1, D5 1, E5 1 | D5 2, B4 1, G#4 1, B4 2, D5 1, C5 1 | "
         "B4 4, - 2, B4 1, C5 1 | D5 1, D5 1, D5 1, C5 1, B4 2, C5 1, D5 1 | E5 2, D5 1, C5 1, B4 2, G#4 2 | "
         "A4 2, C5 1, B4 1, A4 2, E4 2 | A4 4, - 4")
    b = ("F5 2, D5 1, F5 1, A5 2, G5 1, F5 1 | E5 1, F5 1, D5 2, - 2, D5 1, E5 1 | E5 2, C5 1, E5 1, A5 2, G5 1, E5 1 | "
         "E5 4, - 2, C5 1, D5 1 | D5 1, B4 1, D5 1, F5 1, E5 2, D5 1, B4 1 | G#4 2, B4 2, D5 2, C5 1, B4 1 | "
         "C5 2, B4 1, C5 1, A4 2, E5 2 | A4 4, - 4")
    c = ("G5 3, E5 1, G5 2, E5 1, D5 1 | D5 3, B4 1, D5 2, G5 2 | C5 2, E5 1, A5 1, G5 2, E5 2 | E5 4, - 1, E5 1, F5 1, E5 1 | "
         "A5 2, F5 1, A5 1, C6 2, A5 2 | G5 2, E5 1, G5 1, E5 4 | D5 1, E5 1, D5 1, B4 1, G#4 2, B4 2 | A4 6, - 2")
    ca, cb = "Am Am E7 E7 E7 E7 Am Am", "Dm Dm Am Am E7 E7 Am Am"
    chords = f"Am Am E7 Am {ca} {ca} {cb} C G Am E7 F C E7 Am Am Am E7 E7".split()
    for bar, chord in enumerate(chords):
        at = bar * 8
        root, fifth = ROOTS[chord].split()
        for step, note, long in ((0, root, 3.2), (4, fifth, 1.7), (6, root, 1.7)):
            s.add(bass(hertz(note), long * s.beat), at + step, 0.36, 0, 0.04)
        if bar < 36:
            for step in (2, 6):                          # Accordion left hand, always off the beat.
                for note in CHORDS[chord].split():
                    s.add(reed(hertz(note), s.beat * 0.8), at + step, 0.16, -0.25, 0.25)
        for beat in range(4):
            s.add(hiss(0.2, 3, 8, 62), at + beat * 2, 0.085, 0.45, 0.1)
            s.add(hiss(0.07, 2, 30, 70), at + beat * 2 + 1, 0.075, 0.45, 0.1)
            s.add(hiss(0.07, 2, 30, 70), at + beat * 2 + 1.5, 0.055, 0.45, 0.1)
            s.add(drum(210, 260, 0.16, 0.1), at + beat * 2 + 1, 0.2, -0.45, 0.2)      # Llamador.
        for step, volume in ((0, 0.55), (4, 0.42), (5, 0.24), (7, 0.34)):             # Tambora.
            s.add(drum(68, 130, 0.42, 0.12), at + step, volume * 0.72, 0.05, 0.16)
        for step in ((3, 3.5, 7) if bar % 4 != 3 else (3, 3.5, 5, 5.5, 6, 6.5, 7, 7.5)):  # Tambor alegre.
            s.add(drum(rng.choice([150, 180, 230]), 330, 0.2, 0.22, 90), at + step, 0.22, 0.3, 0.25)
    s.tune(reed, a, 4, 0.52, 0.12)
    s.tune(reed, a, 12, 0.46, 0.12)
    s.tune(flute, a, 12, 0.26, -0.3, 0.45, 12)
    s.tune(reed, b, 20, 0.52, 0.12)
    s.tune(flute, c, 28, 0.56, -0.15, 0.5)
    s.save("cumbia", ffmpeg, 8)


# --- Bambuco: coffee mountains -------------------------------------------------------------------------

def bambuco(ffmpeg):
    s = Song(72, 6, 0.19)
    a = ("- 1, F#5 1, A5 1, A5 1, G5 1, F#5 1 | F#5 2, D5 1, D5 3 | - 1, E5 1, G5 1, G5 1, F#5 1, E5 1 | E5 2, C#5 1, C#5 3 | "
         "- 1, C#5 1, E5 1, G5 1, F#5 1, E5 1 | A5 2, G5 1, E5 2, C#5 1 | D5 2, F#5 1, A5 2, F#5 1 | D5 3, - 3 | "
         "- 1, D5 1, F#5 1, A5 1, C6 1, A5 1 | B5 3, B5 2, A5 1 | - 1, G5 1, B5 1, B5 1, A5 1, G5 1 | A5 3, F#5 3 | "
         "- 1, E5 1, G5 1, B5 1, A5 1, G5 1 | E5 2, F#5 1, G5 2, E5 1 | D5 2, C#5 1, D5 2, F#5 1 | D5 4, - 2")
    b = ("- 1, B4 1, D5 1, F#5 2, E5 1 | D5 2, C#5 1, B4 3 | - 1, C#5 1, E5 1, G5 1, F#5 1, E5 1 | F#5 3, A#4 3 | "
         "- 1, F#4 1, A#4 1, C#5 1, E5 1, D5 1 | C#5 2, B4 1, A#4 2, C#5 1 | B4 2, D5 1, F#5 3 | B4 3, - 3 | "
         "- 1, E5 1, G5 1, B5 2, A5 1 | G5 2, F#5 1, E5 3 | - 1, D5 1, F#5 1, B5 2, A5 1 | F#5 3, D5 3 | "
         "- 1, C#5 1, E5 1, G5 1, F#5 1, E5 1 | F#5 1, E5 1, D5 1, C#5 2, A#4 1 | B4 3, D5 2, C#5 1 | E5 2, C#5 1, A4 3")
    ca = "D D A7 A7 A7 A7 D D D7 G G D A7 A7 D D"
    cb = "Bm Bm F#7 F#7 F#7 F#7 Bm Bm Em Em Bm Bm F#7 F#7 Bm A7"
    chords = f"D G A7 D {ca} {ca} {cb} {ca} D G A7 D".split()
    for bar, chord in enumerate(chords):
        at = bar * 6
        root, fifth = ROOTS[chord].split()
        s.add(string(hertz(root), 0.9, 0.25), at, 0.6, -0.2, 0.15)
        s.add(string(hertz(fifth), 0.6, 0.25), at + 4, 0.5, -0.2, 0.15)
        for step, volume in ((1, 0.12), (2, 0.2), (3, 0.09), (4, 0.13), (5, 0.2)):    # Tiple: bright double strings.
            for k, note in enumerate(CHORDS[chord].split()):
                for shift in (0, 12):
                    s.add(string(hertz(note, shift), 0.5 if step in (2, 5) else 0.22, 0.85, 0.99), at + step + k * 0.05,
                          volume, 0.35, 0.22, 0.003)
        if bar % 2 == 0:
            s.add(hiss(0.09, 2, 25), at + 3, 0.03, 0.5, 0.2)
    pluck = lambda f, seconds: string(f, max(0.5, seconds * 1.4), 0.75, 0.9965)

    def bandola(f, seconds):                             # Long notes are held with a tremolo.
        if seconds < 0.5:
            return pluck(f, seconds)
        out = np.zeros(int(seconds * RATE))
        for k in range(int(seconds / 0.095)):
            hit = pluck(f, 0.3)[:len(out) - int(k * 0.095 * RATE)]
            out[int(k * 0.095 * RATE):][:len(hit)] += hit * (0.8 if k % 2 else 1.0)
        return fade(out, 0.002, 0.05)
    s.tune(flute, a, 4, 0.42, 0.05, 0.45)
    s.tune(bandola, a, 20, 0.62, -0.1, 0.3)
    s.tune(bandola, b, 36, 0.62, -0.1, 0.3)
    s.tune(flute, a, 52, 0.36, 0.1, 0.45)
    s.tune(bandola, a, 52, 0.36, -0.25, 0.3, -12)
    s.save("bambuco", ffmpeg)


# --- Currulao: the Pacific coast -----------------------------------------------------------------------

def currulao(ffmpeg):
    s = Song(64, 6, 0.212)
    p1 = "A5 2, F5 1, D5 2, F5 1 | E5 3, C#5 2, E5 1 | G5 2, E5 1, C#5 2, E5 1 | F5 2, E5 1, D5 3"
    p2 = "- 1, D5 1, F5 1, A5 1, F5 1, A5 1 | G5 1, E5 1, G5 1, E5 1, C#5 1, E5 1 | - 1, C#5 1, E5 1, G5 1, E5 1, G5 1 | F5 1, D5 1, F5 1, D5 3"
    p3 = "D6 2, A5 1, F5 2, A5 1 | G5 2, A5 1, E5 3 | C#5 1, E5 1, G5 1, A5 1, G5 1, E5 1 | D5 3, - 3"
    p4 = "A5 6 | G5 4, E5 2 | E5 4, G5 2 | F5 5, - 1"
    p5 = "F5 1, A5 1, D6 1, C6 1, A5 1, F5 1 | E5 1, G5 1, A5 1, G5 1, E5 1, C#5 1 | E5 1, A5 1, G5 1, E5 1, C#5 1, A4 1 | D5 2, F5 1, D5 3"
    bordon = {"Dm": ("D3", "A3", "D4", "F4", "D4", "A3"), "A7": ("A2", "E3", "A3", "C#4", "G3", "E3")}
    chords = ("Dm A7 A7 Dm " * 16).split()
    for bar, chord in enumerate(chords):
        at = bar * 6
        quiet = bar < 4 or bar >= 60
        for step, note in enumerate(bordon[chord]):
            s.add(marimba(hertz(note), 0.9, 0.35), at + step, 0.42 if step in (0, 3) else 0.27, -0.3, 0.3)
        root = ROOTS[chord].split()[0]
        s.add(bass(hertz(root, -12 if chord == "Dm" else 0), 0.55), at, 0.34, 0, 0.05)
        s.add(bass(hertz(root, -12 if chord == "Dm" else 0), 0.35), at + 4, 0.24, 0, 0.05)
        for step, volume in ((0, 0.2), (2, 0.34), (3, 0.42), (5, 0.24)):              # Bombo golpeador and arrullador.
            s.add(drum(58, 105, 0.5, 0.06), at + step, volume, 0.1, 0.3)
        for step in (0, 1, 2.5, 3, 4, 5):                                             # Cununos.
            low = step in (0, 3)
            s.add(drum(140 if low else 245, 300 if low else 390, 0.18, 0.2, 100), at + step, 0.2 if low else 0.15, 0.4, 0.3)
        for step in range(6):                                                         # Guasá: seeds inside bamboo.
            s.add(hiss(0.17 if step % 3 == 0 else 0.1, 2, 14), at + step, 0.11 if step % 3 == 0 else 0.07, -0.5, 0.25)
        if quiet and bar % 2:
            s.add(marimba(hertz("D5"), 0.7), at + 3, 0.3, 0.25, 0.4)
            s.add(marimba(hertz("F5" if chord == "Dm" else "E5"), 0.7), at + 5, 0.3, 0.25, 0.4)
    ring = lambda f, seconds: marimba(f, 0.95)
    plan = [p1, p1, p2, p1, p3, p4, p3, p4, p2, p5, p1, p5, p4, p3]
    for i, phrase in enumerate(plan):
        bar = 4 + i * 4
        if phrase is p4:
            s.tune(flute, phrase, bar, 0.36, 0.1, 0.6)
            s.tune(flute, phrase, bar, 0.2, -0.3, 0.6, -12)
        else:
            s.tune(ring, phrase, bar, 0.62, 0.25, 0.35)
            s.tune(ring, phrase, bar, 0.26, 0.3, 0.35, -12)
    s.save("currulao", ffmpeg, 8)


if __name__ == "__main__":
    songs = {"cumbia": cumbia, "bambuco": bambuco, "currulao": currulao}
    for title in sys.argv[2:] or songs:
        songs[title](sys.argv[1])
