"""The band, for score.py. Nothing in here is synthesized: real strings, real drums, and neural
captures of real amplifiers (fetch_samples.py gets them, and says whose they are).

What makes a guitar heavy is that ONE amplifier hears the whole performance. So a part is played
clean from beginning to end first, and only then goes through the amplifier and the speaker.
The lowest string of an eight-string guitar is the low E of a bass: that is what plays it here,
with a guitar an octave above for the pick.

A bar of riff is written as sixteenths:
    x  xN   chug: the lowest string of eight, palm-muted (N semitones over the root)
    oN      the same string let ring, no chord on it               .   silence
    N       power chord that rings                                 -   the note before goes on
    tN      picked twice as fast                                   hN  a squeal
    sN      a chord that falls off the neck                       bN  one that is pushed up and let back
"""
import functools
import glob
import json
import os
import subprocess
from fractions import Fraction
import numpy as np
from numba import njit
from scipy import signal
from synth import SR, Loop, bell, drive, env, filt, hz, peak, rng

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "samples")
NAMES = ["c", "db", "d", "eb", "e", "f", "gb", "g", "ab", "a", "bb", "b"]
AMP_SR = 48000
RHYTHM = "Helga B 5150 BlockLetter - Boosted.nam"
SECOND = "Helga B 6505+ Red ch - MXR Drive.nam"


# ── Recordings ───────────────────────────────────────────────────────────────

@functools.lru_cache(maxsize=None)
def load(path, channels=1):
    name = os.path.relpath(path, HERE).replace(os.sep, "~").replace("/", "~")
    kept = os.path.join(HERE, "opened", "%s.%d.npy" % (name, channels))      # opened once, ever
    if os.path.exists(kept):
        return np.load(kept).astype(float)
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-f", "f32le", "-ac", str(channels), "-ar", str(SR), "-"],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, "<f4")
    x = x if channels == 1 else x.reshape(-1, channels).T
    os.makedirs(os.path.dirname(kept), exist_ok=True)
    part = kept.replace(".npy", ".%d.part.npy" % os.getpid())
    np.save(part, x)
    os.replace(part, kept)
    return x.astype(float)


@functools.lru_cache(maxsize=None)
def takes(pattern):
    found = sorted(glob.glob(os.path.join(HERE, pattern)))
    assert found, "missing: %s (run tools/audio/fetch_samples.py)" % pattern
    return found


@functools.lru_cache(maxsize=None)
def note_file(pattern, semi, lo, hi):
    """The recording nearest to a note. semi: over E1. -> (files, semitones they are off by)"""
    s = int(np.clip(round(semi), lo, hi))
    name = NAMES[(s + 4) % 12] + str(2 + (s + 4) // 12)     # the library calls E1 "e2"
    return takes(pattern % name), semi - s


@functools.lru_cache(maxsize=None)
def picked(path):
    """A note from just before the pick, at a standard loudness."""
    x = load(path)
    x = filt(x, "highpass", 25, 2)
    start = max(np.argmax(np.abs(x) > .12 * np.abs(x).max()) - int(.0025 * SR), 0)
    x = x[start:].copy()
    x[:60] *= np.linspace(0, 1, 60)
    return x / np.sqrt((x[: int(.12 * SR)] ** 2).mean()) * .16


@njit(cache=True)
def _read(x, rate, n):
    out = np.zeros(n)
    p = 1.0
    for k in range(n):
        i = int(p)
        if i + 2 >= x.size:
            break
        f = p - i
        a, b, c, d = x[i - 1], x[i], x[i + 1], x[i + 2]
        out[k] = b + .5 * f * (c - a + f * (2 * a - 5 * b + 4 * c - d + f * (3 * (b - c) + d - a)))
        p += rate[k]
    return out


def string(kind, semi, sec, cents=0.0, fall=0.0, vib=0.0, glide=None):
    """kind: bass, bass_short, black, black_short, green, green_short."""
    lib = {"bass": ("bass/darkblack/reg/*_%s_f_*.wav", -5, 19), "bass_short": ("bass/darkblack/stac/*_%s_stac_*.wav", -5, 19),
           "black": ("guitar/black/ord/*_%s_f_*.wav", 12, 55), "black_short": ("guitar/black/stac/*_%s_*.wav", 12, 57),
           "green": ("guitar/green/ord/*_%s_f_*.wav", 12, 55), "green_short": ("guitar/green/stac/*_%s_*.wav", 12, 57)}[kind]
    files, off = note_file(lib[0], semi, lib[1], lib[2])
    x = picked(files[rng.integers(len(files))])
    n = int(sec * SR)
    t = np.arange(n) / SR
    bend = np.full(n, off + cents / 100.0) - fall * (t / max(sec, .01)) ** 1.6
    if vib:
        bend += vib * np.sin(2 * np.pi * 5.2 * t) * np.clip((t - .18) / .35, 0, 1)
    if glide is not None:
        bend += (glide - semi) * np.exp(-t * 22)
    return _read(x, 2.0 ** (bend / 12), n)


def palm(x):
    """The heel of the hand on the string: what is bright dies first, and then the rest."""
    t = np.arange(x.size) / SR
    dark = filt(x, "lowpass", 2500, 1)
    return (dark + (x - dark) * np.exp(-t * 12)) * np.exp(-np.maximum(t - .015, 0) * 7) * (1 + 1.6 * np.exp(-t * 160))


# ── Amplifier and speaker ────────────────────────────────────────────────────

@functools.lru_cache(maxsize=None)
def _capture(name):
    """A Neural Amp Modeler file (WaveNet), read into torch."""
    import torch
    torch.set_num_threads(3)
    d = json.load(open(os.path.join(HERE, "amp", name)))
    w = torch.tensor(d["weights"], dtype=torch.float32)
    at = 0

    def take(*shape):
        nonlocal at
        n = int(np.prod(shape))
        at += n
        return w[at - n:at].reshape(shape)
    arrays = []
    for a in d["config"]["layers"]:
        c = a["channels"]
        layers = []
        first = take(c, a["input_size"], 1)
        for dil in a["dilations"]:
            layers.append((dil, take(c, c, a["kernel_size"]), take(c), take(c, a["condition_size"], 1), take(c, c, 1), take(c)))
        head = take(a["head_size"], c, 1), take(a["head_size"]) if a["head_bias"] else None
        arrays.append((first, layers, head))
    scale = float(take(1)[0])
    assert at == w.numel()
    return arrays, scale


def _run(arrays, scale, x):
    import torch
    import torch.nn.functional as F
    with torch.inference_mode():
        c = torch.from_numpy(x.astype("f4"))[None, None]
        y, head = c, None
        for first, layers, (hw, hb) in arrays:
            y = F.conv1d(y, first)
            for dil, w, b, mix, w1, b1 in layers:
                z = torch.tanh(F.conv1d(F.pad(y, (dil * (w.shape[2] - 1), 0)), w, b, dilation=dil) + F.conv1d(c, mix))
                head = z if head is None else head + z
                y = y + F.conv1d(z, w1, b1)
            head = F.conv1d(head, hw, hb)
        return (scale * head)[0, 0].numpy().astype(float)


def _rate(x, a, b):
    f = Fraction(b, a)
    return signal.resample_poly(x, f.numerator, f.denominator)


def amp(x, name=RHYTHM, speaker="Res Dauntless X", level=.5, tight=280):
    """x: a clean performance, 44.1 kHz. level: how hard it hits the input. tight: a string this low
    turns to mud in an amplifier, so everything under this goes round it (that is what the bass is for)."""
    n = x.size
    x = peak(filt(x, "highpass", tight, 2), 900, .6, 4)
    x = x / (np.percentile(np.abs(x[np.abs(x) > 1e-4]), 99) + 1e-9) * level
    x = _rate(x, SR, AMP_SR)
    model = _capture(name)
    past, step = 4096, AMP_SR * 8                           # it remembers a tenth of a second
    pad = np.concatenate([np.zeros(past), x])
    y = np.concatenate([_run(*model, pad[i:i + step + past])[past:] for i in range(0, x.size, step)])
    y = _rate(y, AMP_SR, SR)[:n]
    ir = load(takes("speaker/*/%s.wav" % glob.escape(speaker))[0])[: SR // 10]
    y = signal.fftconvolve(y, ir)[:n]
    y = peak(peak(filt(filt(y, "highpass", 70, 2), "lowpass", 10500, 2), 128, 1.1, -6), 480, .9, 2)
    return y / (np.sqrt((y[np.abs(y) > 1e-4] ** 2).mean()) + 1e-9) * .3


@njit(cache=True)
def _gate(want, up, down):
    out = np.empty(want.size)
    g = want[0]
    for i in range(want.size):
        g += (want[i] - g) * (up if want[i] > g else down)
        out[i] = g
    return out


# ── Reading a riff ───────────────────────────────────────────────────────────

def read(bars, step):
    """bars: (text, transpose) one after the other. -> [(seconds, semitones, seconds, kind)]"""
    notes = []
    at = 0
    for text, up in bars:
        for tok in text.split():
            if tok == "-":
                a, n, d, k = notes[-1]
                notes[-1] = (a, n, d + step, k)
            elif tok != ".":
                kind = tok[0] if tok[0] in "xthsob" else "c"
                num = tok if kind == "c" else tok[1:]
                notes.append((at * step, int(num or 0) + up, step, kind))
            at += 1
    return notes


def hits(notes):
    """Where the feet go: with the guitars."""
    return [a for a, _, _, k in notes if k != "h"]


def alive(x, how=.75):
    """A held note that does not die: what a loud amplifier in the same room does to a string."""
    e = np.sqrt(np.maximum(filt(x * x, "lowpass", 5, 1), 0)) + .004
    t = np.arange(x.size) / SR
    g = np.minimum((.16 / e) ** how, 12.0)
    return x * (1 + (g - 1) * np.clip((t - .08) / .3, 0, 1))


def _note(kind, n, d, guitar, cents):
    """One note of the rhythm guitar, clean."""
    if kind == "x":
        return palm(.8 * string("bass_short", n, d, cents) + .6 * string(guitar + "_short", n + 12, d, cents))
    if kind == "t":
        return np.concatenate([palm(.8 * string("bass_short", n, d / 2, cents) + .6 * string(guitar + "_short", n + 12, d / 2, cents)) for _ in (0, 1)])
    if kind == "o":
        return alive(.8 * string("bass", n, d, cents) + .6 * string(guitar, n + 12, d, cents, 0, .08))
    if kind == "h":
        return .9 * string(guitar, n + 24, d, cents, 0, .5) + .5 * string(guitar, n + 31, d, cents, 0, .5)
    fall = 9.0 if kind == "s" else 0.0
    if kind == "b":                                         # pushed up a semitone and let back, slowly
        t = np.arange(int(d * SR)) / max(int(d * SR), 1)
        up = np.clip((t - .15) / .35, 0, 1) - np.clip((t - .7) / .25, 0, 1)
        return _read(_note("c", n, d + .6, guitar, cents), 2 ** (up / 12), t.size)
    return alive(.6 * string("bass", n, d, cents, fall) + .8 * string(guitar, n + 12, d, cents, fall, .10) + .6 * string(guitar, n + 19, d, cents, fall, .10))


def guitars(sec, notes, level=.5, width=1.0, tight=280):
    """The part played four times, two in each ear: two guitars, two amplifiers, hands that do not quite agree."""
    out = Loop(sec)
    for take in range(4):
        side = take % 2
        guitar = ("black", "green")[(take + take // 2) % 2]
        di = Loop(sec)
        want = np.zeros(di.n)
        for a, n, d, kind in notes:
            late = rng.uniform(0, .007)
            ring = min(d * .88, .19) if kind in "x" else d + .012
            x = _note(kind, n, ring + .02, guitar, rng.uniform(-4, 4)) * rng.uniform(.88, 1.0)
            di.add(a + late, x * env(x.size, .0003, .02))
            i, m = int((a + late) * SR), int(ring * SR)
            t = np.arange(m) / SR
            want[np.arange(i, i + m) % di.n] = .85 + .6 * np.exp(-np.maximum(t - .03, 0) * 22) if kind in "xt" else 1.0
        w = SR * 2                                          # warmed up by the end of the loop
        y = amp(np.concatenate([di.x[0][-w:], di.x[0]]), RHYTHM if take < 2 else SECOND,
                "Res Dauntless X" if take < 2 else "1 Engl Fireball B906", level, tight)
        y *= _gate(np.concatenate([want[-w:], want]), .05, 1 / (.013 * SR))
        out.add(0, y[w:], .62 if take < 2 else .40, width * (1 if side else -1) * (1 if take < 2 else .75))
    return out


def duck(loop, times, by=.35, sec=.09):
    """Everything low steps aside when the kick lands."""
    g = np.ones(loop.n)
    m = int(sec * SR)
    dip = 1 - by * (1 - np.linspace(0, 1, m)) ** 1.5
    for a in times:
        i = np.arange(int(a * SR), int(a * SR) + m) % loop.n
        g[i] = np.minimum(g[i], dip)
    loop.x = loop.x * filt(np.concatenate([g, g]), "lowpass", 400, 1)[loop.n:]
    return loop


# ── Drums ────────────────────────────────────────────────────────────────────

def _mics(parts, sec, tone=None):
    """The same hit from several microphones, mixed. parts: (pattern, gain). -> one 2 x n per take"""
    out = []
    files = [takes("drums/" + p) for p, _ in parts]
    for i in range(len(files[0])):
        x = np.zeros((2, int(sec * SR)))
        for f, (_, g) in zip(files, parts):
            y = load(f[i], 2)[:, : x.shape[1]]
            x[:, : y.shape[1]] += y * g
        if tone:
            x = tone(x)
        x *= env(x.shape[1], .0001, sec * .3)
        out.append(x / np.abs(x).max())
    return out


class Kit:
    """A real one (Big Rusty Drums), hit as hard as it was ever hit, never the same take twice running."""

    def __init__(self, sec, step):
        self.lp = Loop(sec)
        self.step = step
        k = lambda x: np.tanh(peak(peak(peak(filt(x, "highpass", 38, 2), 62, 1.0, 2), 380, .8, -9), 4200, .8, 11) * 1.3)
        s = lambda x: np.tanh(peak(peak(peak(filt(x, "highpass", 110, 2), 205, 1.0, 4), 520, 1.0, -4), 5200, .7, 5) * 1.4)
        t = lambda x: np.tanh(peak(peak(filt(x, "highpass", 55, 2), 420, .8, -7), 4500, .8, 6) * 1.3)
        c = lambda x: filt(x, "highpass", 420, 2)
        self.k = _mics([("kick_24/kick/kick/*vl14*", 1.0), ("kick_24/kick/sn/*vl14*", .15), ("kick_24/kick/oh/*vl14*", .35)], .38, k)
        self.s = _mics([("snare_14/rimshot/top/*vl6*", 1.0), ("snare_14/rimshot/btm/*vl6*", .5), ("snare_14/rimshot/oh/*vl6*", 1.0)], .7, s)
        self.t = [_mics([("tom_%d/center/cl/*" % d, 1.0), ("tom_%d/center/oh/*" % d, .5)], 1.3, t) for d in (14, 15, 18, 22)]
        self.h = _mics([("hihat_14/cl/cl/*", 1.0), ("hihat_14/cl/oh/*", .4)], .3, c)
        self.o = _mics([("hihat_14/ho/cl/*", 1.0), ("hihat_14/ho/oh/*", .5)], .6, c)
        self.c = _mics([("crash_17/cr/oh/*", 1.0), ("crash_17/cr/cl/*", .4)], 3.5, c)
        self.ch = _mics([("china_18/cn/oh/*", 1.0), ("china_18/cn/cl/*", .4)], 2.0, c)
        self.kicks = []
        self.last = {}

    def hit(self, drums, at, gain=1.0, pan=0.0):
        i = int(rng.integers(len(drums)))
        if self.last.get(id(drums)) == i:
            i = (i + 1) % len(drums)
        self.last[id(drums)] = i
        x = drums[i] * np.array([[1 - max(pan, 0)], [1 + min(pan, 0)]])
        self.lp.add(at + rng.uniform(0, .004), x, gain * rng.uniform(.88, 1.0))


# ── A pedal ──────────────────────────────────────────────────────────────────

@njit(cache=True)
def _svf(x, cut, q):
    lo = 0.0
    bp = 0.0
    out = np.empty(x.size)
    for i in range(x.size):
        g = np.tan(np.pi * cut[i] / 44100.0)
        h = (x[i] - (1.0 / q + g) * bp - lo) / (1.0 + g / q + g * g)
        v = g * h
        b = v + bp
        bp = v + b
        v = g * b
        lo_ = v + lo
        lo = v + lo_
        out[i] = lo_ + .5 * b
    return out


def machine(sec, pulses, sweep, lo=160, hi=2600, q=2.5):
    """One more bass, muted, through an amplifier and a pedal that somebody very slowly opens and
    shuts. pulses: (seconds, semitones, seconds); sweep: how many times over the loop."""
    di = Loop(sec)
    for a, n, d in pulses:
        di.add(a, palm(string("bass_short", n + 12, d)) * env(int(d * SR), .0005, .01))
    w = SR * 2
    y = amp(np.concatenate([di.x[0][-w:], di.x[0]]), SECOND, "7 Engl Fireball SC140", .5)
    t = (np.arange(y.size) - w) / di.n
    y = _svf(y, lo * (hi / lo) ** (.5 - .5 * np.cos(2 * np.pi * sweep * t)), q)[w:]
    late = np.roll(y, int(.013 * SR))
    di.x = np.stack([y * .75 + late * .45, y * .75 - late * .45])
    return di
