"""The band: very low guitars, bass, drums and a machine, for score.py.

What makes a guitar heavy is that ONE amplifier hears the whole performance: the strings of a chord
grind against each other inside it, and a stopped string stops dead. So a part is played clean from
beginning to end first, and only then goes through the amplifier, the speaker and the gate.

A bar of riff is written as sixteenths:
    x  xN   chug: the lowest string of eight, palm-muted (N semitones over the root)
    oN      the same string let ring, no chord on it               .   silence
    N       power chord that rings                                 -   the note before goes on
    tN      picked fast, half muted                                hN  a squeal
    sN      a chord that falls off the neck
"""
import numpy as np
from numba import njit
from scipy import signal
from synth import SR, Loop, bell, drive, env, filt, hz, peak, rng, saw, t_axis, voices


# ── Strings ──────────────────────────────────────────────────────────────────

@njit(cache=True)
def _string(freq, ex, damp, t60):
    size = 8192
    buf = np.zeros(size)
    out = np.empty(freq.size)
    last = 0.0
    for k in range(freq.size):
        per = 44100.0 / freq[k]
        d = per - damp / (1.0 - damp)                       # the damping filter is late too
        i = int(d)
        fr = d - i
        s = buf[(k - i) % size] * (1.0 - fr) + buf[(k - i - 1) % size] * fr
        last = s * (1.0 - damp) + last * damp
        v = last * 10.0 ** (-3.0 * per / 44100.0 / t60[k])
        if k < ex.size:
            v += ex[k]
        buf[k % size] = v
        out[k] = v
    return out


def chug(f, sec, vel=1.0):
    """The heel of the hand on the thickest string: a hard click, a knock from the box, and gone."""
    n = int(sec * SR)
    t = np.arange(n) / SR
    fr = f * 2 ** (.55 * vel * np.exp(-t * 38) / 12)
    ex = signal.lfilter([.8], [1, -.2], rng.uniform(-1, 1, int(SR / f)))
    k = max(int(SR / f * .09), 1)
    ex[k:] -= .9 * ex[:-k].copy()
    x = _string(fr, ex, .40, np.full(n, .22))
    pick = filt(rng.standard_normal(n), "bandpass", [1400, 5200]) * np.exp(-t * 420)
    knock = np.sin(2 * np.pi * np.cumsum(2 * f * (1 + .5 * np.exp(-t * 60))) / SR) * np.exp(-t * 34)
    return (x + .55 * pick + .4 * knock) * vel


def string(f, sec, mute=False, vel=1.0, fall=0.0, vib=0.0, glide=None):
    """One string, picked hard: it starts sharp and settles. fall: semitones it slides down by the end."""
    n = int(sec * SR)
    t = np.arange(n) / SR
    semi = .35 * vel * np.exp(-t * 28) - fall * (t / max(sec, .01)) ** 1.6
    semi += vib * np.sin(2 * np.pi * 5.4 * t) * np.clip((t - .12) / .3, 0, 1)
    if glide:
        semi += 12 * np.log2(glide / f) * np.exp(-t * 26)
    fr = f * 2 ** (semi / 12)
    per = int(SR / f)
    ex = rng.uniform(-1, 1, per)
    ex = signal.lfilter([.62], [1, -.38], ex)               # the pick
    k = max(int(per * .13), 1)                              # near the bridge: a hollow in the spectrum
    ex[k:] -= .85 * ex[:-k].copy()
    x = _string(fr, ex, .50 if mute else .22, np.full(n, .34 if mute else 5.0))
    return x * vel


# ── Amplifier and speaker ────────────────────────────────────────────────────

def _speaker():
    """Twelve inches of paper in a closed box, as an impulse: a drawn response, made minimum phase."""
    f = np.fft.rfftfreq(4096, 1 / SR)
    pts = [(1, -60), (45, -22), (75, 4), (105, 13), (150, 12), (260, 6), (430, 2.5), (700, 0), (1100, -1), (1800, 0),
           (2700, 2.5), (3600, 4), (4600, 2), (5600, -4), (7000, -14), (10000, -34), (22050, -70)]
    db = np.interp(np.log(np.maximum(f, 1)), np.log([p[0] for p in pts]), [p[1] for p in pts])
    r = np.random.default_rng(4)
    for _ in range(9):                                      # cone breakup
        c = np.exp(r.uniform(np.log(500), np.log(5000)))
        db += r.uniform(-3.5, 2.5) * np.exp(-(np.log(np.maximum(f, 1) / c) * 9) ** 2)
    mag = np.log(10 ** (db / 20))
    c = np.fft.irfft(mag)
    c[1:2048] *= 2
    c[2049:] = 0
    return np.fft.irfft(np.exp(np.fft.rfft(c)))[:2048]


SPEAKER = _speaker()


def amp(x, gain=26.0, depth=0.0):
    """Tight in front, filthy behind. x: a clean performance at about full scale."""
    x = x / (np.sqrt((x[np.abs(x) > 1e-4] ** 2).mean()) + 1e-9) * .22
    low = x
    x = filt(x, "highpass", 125, 1)
    x = peak(filt(x, "highpass", 70, 2), 850, .6, 7)        # the pedal in front: lows out, middle up
    up = signal.resample_poly(x, 4, 1)
    sos = signal.butter(1, 90, "highpass", fs=SR * 4, output="sos")
    up = np.tanh(up * gain * .35)
    up = signal.sosfilt(sos, up + .12 * up * up)
    up = np.tanh(up * 3.2 + .18) - np.tanh(.18)
    up = signal.sosfilt(sos, up)
    up = np.clip(up * 1.5, -.95, .9)
    y = signal.resample_poly(up, 1, 4)[: x.size]
    y = y + depth * np.tanh(filt(low, "bandpass", [70, 210], 1) * 5)   # what the tight front end took away, put back behind it
    return signal.fftconvolve(y, SPEAKER)[: x.size]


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
                kind = tok[0] if tok[0] in "xthso" else "c"
                num = tok if kind == "c" else tok[1:]
                notes.append((at * step, int(num or 0) + up, step, kind))
            at += 1
    return notes


def hits(notes):
    """Where the feet go: with the guitars."""
    return [a for a, _, _, k in notes if k != "h"]


def guitars(sec, notes, gain=26.0, width=1.0):
    """The part played four times, two in each ear, by hands that do not quite agree."""
    out = Loop(sec)
    for take in range(4):
        side = take % 2
        di = Loop(sec)
        gate = np.zeros(di.n)
        for a, n, d, kind in notes:
            late = rng.uniform(0, .005)
            f = hz(n) * (1 + rng.uniform(-.0012, .0012))
            vel = rng.uniform(.9, 1.0)
            if kind == "x":
                x = 1.25 * chug(f, d * .92, vel)
                on = min(d * .74, .13)
            elif kind == "o":
                x = 1.2 * string(f, d, False, vel) + .3 * chug(f, d, vel)
                on = d * .93
            elif kind == "t":
                x = np.concatenate([string(f * 2, d / 2, True, vel) + .5 * string(f * 2.997, d / 2, True, vel) for _ in (0, 1)])
                on = d
            elif kind == "h":
                x = .8 * string(f * 4, d, False, vel, 0, .55) + .5 * string(f * 5.997, d, False, vel, 0, .55)
                on = d * .97
            else:
                fall = 9.0 if kind == "s" else 0.0
                x = string(f, d, False, vel, fall) + .8 * string(f * 1.498, d, False, vel, fall) + .55 * string(f * 2.002, d, False, vel, fall)
                on = d * .96
            x = x * env(x.size, .0005, .004)
            di.add(a + late, x)
            i, m = int((a + late) * SR), int(on * SR)
            fade = .30 + .70 * np.exp(-np.maximum(np.arange(m) / SR - .022, 0) * 30) if kind == "x" else 1.0
            gate[np.arange(i, i + m) % di.n] = fade          # a chug is all front
        w = SR * 2                                          # warmed up by the end of the loop
        wet = amp(np.concatenate([di.x[0][-w:], di.x[0]]), gain * (1.0, .9, .55, .6)[take], .24)[w:]
        soft = signal.fftconvolve(np.concatenate([gate[-w:], gate]), np.hanning(265) / np.hanning(265).sum(), "same")
        wet *= np.roll(soft, 100)[w:]
        out.add(0, wet, .36 if take < 2 else .24, width * (1 if side else -1) * (1 if take < 2 else .6))
    return out


def low_end(sec, notes, grit=5.0):
    """The bass: a clean floor, and on top of it a second amplifier."""
    di = Loop(sec)
    sub = Loop(sec)
    for a, n, d, kind in notes:
        if kind == "h":
            continue
        on = d * (.85 if kind in "xt" else .97)
        f = hz(n)
        x = string(f, on, kind in "xt", 1.0, 9.0 if kind == "s" else 0.0)
        di.add(a, x * env(x.size, .001, .01), .7)
        m = int(on * SR)
        t = np.arange(m) / SR
        deep = f if f > 38 else f * 2                       # below this nobody's speaker moves
        sub.add(a, np.sin(2 * np.pi * deep * t) * env(m, .004, .02) * (np.exp(-t * 5) if kind in "xt" else 1), .5)
    di.run(lambda c: peak(filt(filt(drive(filt(c, "highpass", 80, 1), grit * 3), "lowpass", 2400, 2), "highpass", 90, 1), 900, .8, -5))
    return di.mix(sub, 1.3)


def duck(loop, times, by=.55, sec=.11):
    """Everything low steps aside when the kick lands."""
    g = np.ones(loop.n)
    m = int(sec * SR)
    dip = 1 - by * (1 - np.linspace(0, 1, m)) ** 1.5
    for a in times:
        i = np.arange(int(a * SR), int(a * SR) + m) % loop.n
        g[i] = np.minimum(g[i], dip)
    loop.x = loop.x * filt(np.concatenate([g, g]), "lowpass", 400, 1)[loop.n:]
    return loop


# ── The machine ──────────────────────────────────────────────────────────────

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
        out[i] = lo_ + .4 * b
    return out


def machine(sec, pulses, sweep, lo=120, hi=2600, q=5.0, crush=5):
    """A broken generator that has learned the riff. pulses: (seconds, semitones, seconds);
    sweep: how many times the filter opens and shuts over the loop."""
    lp = Loop(sec)
    for a, n, d in pulses:
        f = hz(n)
        m = int(d * SR)
        t = np.arange(m) / SR
        fr = f * (1 + .6 * np.exp(-t * 70))
        lp.add(a, (saw(fr, m, 0.0) + saw(fr * 1.006, m, .5) + np.sign(np.sin(np.pi * np.cumsum(fr) / SR))) * env(m, .001, .012), .3)
    x = lp.x[0]
    t = np.arange(lp.n) / lp.n
    cut = lo * (hi / lo) ** (.5 - .5 * np.cos(2 * np.pi * sweep * t))
    y = _svf(np.concatenate([x, x]) * 2, np.concatenate([cut, cut]), q)
    y = drive(y, 3.0, .2)
    y = np.repeat(y[::crush], crush)[: y.size] * .55 + y * .45
    y = filt(filt(drive(y, 2.5), "lowpass", 6500, 2), "highpass", 85, 2)[lp.n:]
    late = np.roll(y, int(.011 * SR))
    lp.x = np.stack([y * .8 + late * .35, y * .8 - late * .35]) * .5
    return lp


# ── Drums ────────────────────────────────────────────────────────────────────

def kick(sec=.30, click=1.0):
    t = t_axis(sec)
    f = 49 + 120 * np.exp(-t * 45) + 1100 * np.exp(-t * 330)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 19)
    beater = filt(rng.standard_normal(t.size), "bandpass", [2600, 7500]) * np.exp(-t * 330)
    beater += np.sin(2 * np.pi * 3900 * t) * np.exp(-t * 480) * .7
    x = peak(np.tanh(x * 1.9), 330, .8, -7) + beater * click * 1.3
    return np.tanh(x * 1.1) * env(t.size, .0002, .03)


def snare(sec=.42, tone=192):
    t = t_axis(sec)
    body = np.sin(2 * np.pi * np.cumsum(tone + 170 * np.exp(-t * 75)) / SR) * np.exp(-t * 19)
    body += .45 * np.sin(2 * np.pi * tone * 1.72 * t) * np.exp(-t * 30)
    wires = filt(rng.standard_normal(t.size), "bandpass", [1500, 10500]) * (np.exp(-t * 17) + .8 * np.exp(-t * 90))
    room = filt(rng.standard_normal(t.size), "bandpass", [350, 5000]) * np.clip(t / .012, 0, 1) * np.clip((.19 - t) / .025, 0, 1)
    return np.tanh((body * 1.25 + wires * .85 + room * .30) * 1.5) * 1.15


def tom(f, sec=.6):
    t = t_axis(sec)
    x = np.sin(2 * np.pi * np.cumsum(f * (1 + .9 * np.exp(-t * 34))) / SR) * np.exp(-t * 8)
    skin = filt(rng.standard_normal(t.size), "bandpass", [1500, 6000]) * np.exp(-t * 110)
    return np.tanh((x * 1.2 + skin) * 1.7)


def cymbal(sec=2.2, trash=0.0):
    """trash: 0 a crash, 1 a china."""
    t = t_axis(sec)
    x = filt(rng.standard_normal(t.size), "bandpass", [2400 - 900 * trash, 15000]) * (np.exp(-t * (2.0 + 2.5 * trash)) + .8 * np.exp(-t * 25))
    for f in rng.uniform(1400 if trash else 2600, 9500, 26):
        x += .10 * np.sin(2 * np.pi * f * t + 3 * trash * np.sin(2 * np.pi * f * .37 * t)) * np.exp(-t * rng.uniform(1.5, 5))
    return np.tanh(x * (1 + trash)) * np.minimum(t * 1200, 1) * env(t.size, .0005, .3)


def hat(sec=.05):
    t = t_axis(sec * 1.6)
    x = filt(rng.standard_normal(t.size), "highpass", 6800, 3)
    x += .3 * np.sign(np.sin(2 * np.pi * 5230 * t)) * np.sign(np.sin(2 * np.pi * 7411 * t))
    return filt(x, "highpass", 6000, 2) * np.exp(-t / sec * 3)


class Kit:
    """A drummer. Two of each drum, so that no two hits in a row are the same."""

    def __init__(self, sec, step):
        self.lp = Loop(sec)
        self.step = step
        self.k = [kick() for _ in range(3)]
        self.s = [snare() for _ in range(3)]
        self.h = [hat() for _ in range(3)]
        self.o = [hat(.22) for _ in range(2)]
        self.c = [cymbal() for _ in range(3)]
        self.ch = [cymbal(1.3, 1.0) for _ in range(2)]
        self.kicks = []

    def hit(self, drums, at, gain=1.0, pan=0.0):
        self.lp.add(at + rng.uniform(0, .002), drums[rng.integers(len(drums))], gain * rng.uniform(.93, 1.0), pan)

    def feet(self, times, gain=1.0):
        for a in times:
            self.hit(self.k, a, gain)
            self.kicks.append(a)

    def bar(self, at, snares=(4, 12), ride="hat", every=2, crash=False, china=()):
        for x in snares:
            self.hit(self.s, at + x * self.step, .95)
        for x in range(0, 16, every):
            what, g, pan = {"hat": (self.h, .24, .35), "open": (self.o, .17, .35), "china": (self.ch, .16, .5)}[ride]
            self.hit(what, at + x * self.step, g * (1.0 if x % 4 == 0 else .7), pan)
        if crash:
            self.hit(self.c, at, .24, -.45)
            self.hit(self.c, at, .18, .5)
        for x in china:
            self.hit(self.ch, at + x * self.step, .25, .55)

    def fill(self, at, count=8, hi=165):
        for i in range(count):
            f = hi - i * (hi - 70) / max(count - 1, 1)
            self.lp.add(at + i * self.step, tom(f), .75, -.6 + 1.2 * i / max(count - 1, 1))

    def done(self, room=.12):
        self.lp.verb(.7, room, 6000, .006, 220)
        self.lp.x = np.tanh(self.lp.x * .75)                 # the desk, just into the red
        return self.lp


# ── Over the top ─────────────────────────────────────────────────────────────

def solo(sec, notes, gain=22.0, echo=.36, pan=0.0):
    """notes: (seconds, semitones, seconds). Slides from one to the next, and shakes."""
    di = Loop(sec)
    prev = None
    for a, n, d in notes:
        f = hz(n)
        x = string(f, d, False, 1.0, 0.0, .45, prev)
        m = x.size
        x += .55 * saw(np.full(m, f) * (1 + .013 * np.sin(2 * np.pi * 5.4 * np.arange(m) / SR) * np.clip((np.arange(m) / SR - .12) / .3, 0, 1)), m) * .3
        di.add(a, x * env(m, .001, .012))
        prev = f
    w = SR * 2
    y = filt(amp(np.concatenate([di.x[0][-w:], di.x[0]]), gain), "highpass", 220, 2)[w:]
    l, r = np.zeros_like(y), np.zeros_like(y)
    for i in range(1, 5):
        (l if i % 2 else r)[:] += np.roll(y, int(i * echo * SR)) * .42 ** i
    a = (pan + 1) * np.pi / 4
    di.x = np.stack([y * np.cos(a) + l, y * np.sin(a) + r]) * .5
    return di


def shout(n, sec, many=10):
    """A crowd with no lips, on one note, through the same amplifier."""
    x = voices(hz(n), sec, "oh", many, .015, .12) + .8 * voices(hz(n + 12), sec, "ah", many, .02, .12)
    m = x.shape[1]
    breath = filt(rng.standard_normal((2, m)), "bandpass", [600, 3200]) * env(m, .01, .15) * .25
    y = (x + breath) * 1.0
    return np.stack([filt(drive(c, 3.0), "highpass", 110, 1) for c in y]) * .5


def toll(n):
    return drive(bell(hz(n), 5, 1.0), 2.5) * .8
