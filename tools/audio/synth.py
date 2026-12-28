"""Instruments for the game's score and synthesized sound effects. numpy + scipy + numba.

Everything for a loop is written into a buffer that wraps round: a note's tail, and the reverb, run
off the end and back in at the start, so a stem loops with no seam.
"""
import subprocess
import tempfile
import os
import numpy as np
from numba import njit
from scipy import signal

SR = 44100
rng = np.random.default_rng(9)


def hz(semitones_from_e1):
    return 41.2034 * 2.0 ** (semitones_from_e1 / 12.0)


def t_axis(sec):
    return np.arange(int(sec * SR)) / SR


def filt(x, kind, f, order=2):
    f = np.asarray(f, dtype=float)
    return signal.sosfilt(signal.butter(order, np.minimum(f, SR * 0.45), kind, fs=SR, output="sos"), x, axis=-1)


def peak(x, f, q, db):
    a = 10 ** (db / 40)
    w = 2 * np.pi * f / SR
    al = np.sin(w) / (2 * q)
    b = [1 + al * a, -2 * np.cos(w), 1 - al * a]
    c = [1 + al / a, -2 * np.cos(w), 1 - al / a]
    return signal.lfilter(np.array(b) / c[0], np.array(c) / c[0], x, axis=-1)


def env(n, a, r, curve=4.0):
    """Attack and release in seconds, over n samples."""
    e = np.ones(n)
    na, nr = max(int(a * SR), 1), max(int(r * SR), 1)
    na, nr = min(na, n), min(nr, n)
    e[:na] *= np.linspace(0, 1, na) ** 1.5
    e[n - nr:] *= np.exp(-curve * np.linspace(0, 1, nr)) * np.linspace(1, 0, nr) ** 0.5
    return e


@njit(cache=True)
def _saw(freq, phase):
    out = np.empty(freq.size)
    p = phase
    for i in range(freq.size):
        d = freq[i] / 44100.0
        p += d
        if p >= 1.0:
            p -= 1.0
        v = 2.0 * p - 1.0
        if p < d:
            u = p / d
            v -= u + u - u * u - 1.0
        elif p > 1.0 - d:
            u = (p - 1.0) / d
            v -= u * u + u + u + 1.0
        out[i] = v
    return out


def saw(f, n, phase=None):
    f = np.full(n, float(f)) if np.isscalar(f) else f
    return _saw(f, rng.random() if phase is None else phase)


@njit(cache=True)
def _pluck(noise, period, n, damp, decay):
    buf = noise.copy()
    size = buf.size
    out = np.empty(n)
    i = 0
    last = 0.0
    frac = period - int(period)
    prev = 0.0
    for k in range(n):
        a = buf[i]
        b = buf[(i + 1) % size]
        s = a * (1.0 - frac) + b * frac
        last = s * (1.0 - damp) + last * damp
        out[k] = a
        buf[i] = last * decay
        i = (i + 1) % size
    return out


def pluck(f, sec, damp=0.3, decay=0.996, bright=1.0):
    """A plucked string (Karplus-Strong)."""
    period = SR / f
    ex = rng.uniform(-1, 1, int(period) + 1)
    if bright < 1.0:
        ex = signal.lfilter([bright], [1, bright - 1], ex)
    return _pluck(ex, period, int(sec * SR), damp, decay)


def drive(x, gain, bias=0.0):
    up = signal.resample_poly(x, 4, 1)
    up = np.tanh(up * gain + bias) - np.tanh(bias)
    return signal.resample_poly(up, 1, 4)[: x.size]


def cab(x):
    """A guitar speaker: no lows, no highs, a hump where it bites."""
    x = filt(x, "highpass", 70, 2)
    x = peak(x, 120, 0.9, 4)
    x = peak(x, 420, 0.8, -4)
    x = peak(x, 2300, 0.9, 6)
    return filt(x, "lowpass", 4600, 4)


# ── The buffer ───────────────────────────────────────────────────────────────

class Loop:
    def __init__(self, sec):
        self.n = int(round(sec * SR))
        self.x = np.zeros((2, self.n))

    def add(self, at, s, gain=1.0, pan=0.0):
        """Put s (mono, or 2 x n) at `at` seconds, wrapping round the end."""
        if s.ndim == 1:
            a = (pan + 1) * np.pi / 4
            s = np.stack([s * np.cos(a), s * np.sin(a)]) * 1.4142
        i = int(round(at * SR)) % self.n
        s = s * gain
        while s.shape[1] > 0:
            k = min(self.n - i, s.shape[1])
            self.x[:, i:i + k] += s[:, :k]
            s = s[:, k:]
            i = 0
        return self

    def run(self, fn):
        """A filter or distortion over the loop, warmed up by the end of it."""
        w = min(SR * 2, self.n)
        y = np.concatenate([self.x[:, -w:], self.x], axis=1)
        y = np.stack([fn(y[0]), fn(y[1])])
        self.x = y[:, w:]
        return self

    def verb(self, sec, wet, dark=3500, pre=0.02, low=180):
        n = int(sec * SR)
        r = np.random.default_rng(int(sec * 1000))
        ir = r.standard_normal((2, n)) * np.exp(-6.9 * np.arange(n) / n)
        ir = filt(filt(ir, "lowpass", dark, 1), "highpass", low, 1)
        ir = np.concatenate([np.zeros((2, int(pre * SR))), ir], axis=1)
        ir /= np.sqrt((ir ** 2).sum(axis=1, keepdims=True))
        m = self.n
        if ir.shape[1] > m:
            ir = ir[:, :m]
        f = np.fft.irfft(np.fft.rfft(self.x, m) * np.fft.rfft(ir, m), m)
        self.x = self.x * (1 - wet * 0.35) + f * wet
        return self

    def mix(self, other, gain=1.0):
        self.x += other.x * gain
        return self


def loudness(x):
    """Roughly LUFS: the ear barely hears the lows and leans on the highs; the quiet half is ignored."""
    w = filt(x, "highpass", 60, 2)
    w = w + 0.58 * filt(w, "highpass", 1500, 1)
    k = int(SR * 0.4)
    m = max(x.shape[1] // k, 1)
    p = (w[:, : m * k].reshape(2, m, -1) ** 2).mean(axis=2).sum(axis=0)
    p = p[p > p.max() * 0.03]
    return -0.7 + 10 * np.log10(p.mean() + 1e-12)


def level(x, lufs):
    """To a loudness, with a soft ceiling for the peaks."""
    x = x * 10 ** ((lufs - loudness(x)) / 20)
    over = np.abs(x) > 0.7
    return np.where(over, np.sign(x) * (0.7 + 0.27 * np.tanh((np.abs(x) - 0.7) / 0.27)), x)


def write(path, x, q=4):
    """x: mono or 2 x n, to Ogg Vorbis."""
    x = np.atleast_2d(x)
    pcm = (np.clip(x.T, -1, 1) * 32767).astype("<i2").tobytes()
    os.makedirs(os.path.dirname(path), exist_ok=True)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", str(x.shape[0]), "-i", "-",
                    "-c:a", "libvorbis", "-q:a", str(q), "-map_metadata", "-1", path], input=pcm, check=True)
    print(f"{os.path.basename(path):28s} {x.shape[1] / SR:6.2f} s  peak {np.abs(x).max():.2f}  {os.path.getsize(path) // 1024} kB", flush=True)


# ── Instruments ──────────────────────────────────────────────────────────────

def kick(punch=1.0, sec=0.42):
    t = t_axis(sec)
    f = 44 + 150 * np.exp(-t * 34) + 700 * np.exp(-t * 220)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 8.5)
    click = filt(rng.standard_normal(t.size), "bandpass", [1800, 6000]) * np.exp(-t * 260)
    return np.tanh((x * 1.5 + click * 0.9 * punch) * 1.5)


def snare(sec=0.34, tone=185):
    t = t_axis(sec)
    body = np.sin(2 * np.pi * np.cumsum(tone + 120 * np.exp(-t * 60)) / SR) * np.exp(-t * 22)
    wires = filt(rng.standard_normal(t.size), "bandpass", [900, 9500]) * np.exp(-t * 15)
    crack = filt(rng.standard_normal(t.size), "highpass", 3000) * np.exp(-t * 120)
    return np.tanh((body * 0.9 + wires * 0.75 + crack * 0.8) * 1.6)


def tom(f, sec=0.7):
    t = t_axis(sec)
    x = np.sin(2 * np.pi * np.cumsum(f * (1 + 0.7 * np.exp(-t * 28))) / SR) * np.exp(-t * 6.5)
    skin = filt(rng.standard_normal(t.size), "bandpass", [200, 1800]) * np.exp(-t * 45)
    return np.tanh((x + skin * 0.6) * 1.4)


def hat(sec=0.05):
    t = t_axis(sec + 0.02)
    return filt(rng.standard_normal(t.size), "highpass", 7500, 3) * np.exp(-t / sec * 3.0)


def crash(sec=2.6):
    t = t_axis(sec)
    x = filt(rng.standard_normal(t.size), "bandpass", [2800, 14000]) * np.exp(-t * 1.9)
    for f in rng.uniform(2500, 8500, 14):
        x += 0.12 * np.sin(2 * np.pi * f * t + rng.random() * 6) * np.exp(-t * rng.uniform(1.5, 4))
    return x * np.minimum(t * 900, 1)


def clang(f=310, sec=1.5, hard=1.0):
    """Struck iron: a few partials that agree on nothing."""
    t = t_axis(sec)
    x = np.zeros(t.size)
    for r, a, d in [(1, 1, 3), (1.51, .8, 4), (2.27, .7, 5), (2.93, .6, 6), (4.21, .5, 8), (5.77, .4, 11), (7.9, .3, 16)]:
        x += a * np.sin(2 * np.pi * f * r * t * (1 + rng.uniform(-.004, .004)) + rng.random() * 6) * np.exp(-t * d)
    x += filt(rng.standard_normal(t.size), "highpass", 2500) * np.exp(-t * 90) * hard
    return x * 0.4


def bell(f, sec=4.0, bright=1.0):
    t = t_axis(sec)
    x = np.zeros(t.size)
    for r, a, d in [(0.5, .5, .7), (1, 1, 1.0), (1.19, .55, 1.4), (1.5, .35, 1.7), (2, .6, 1.9), (2.51, .3 * bright, 3), (3.01, .25 * bright, 3.6), (4.1, .2 * bright, 5)]:
        x += a * np.sin(2 * np.pi * f * r * t + rng.random() * 6) * np.exp(-t * d * 4 / sec)
    return x * np.minimum(t * 500, 1) * 0.35


def musicbox(f, sec=1.8):
    t = t_axis(sec)
    f = f * (1 + rng.uniform(-.0035, .0035))              # an old comb, not quite in tune
    x = np.sin(2 * np.pi * f * t) * np.exp(-t * 3.2) + 0.35 * np.sin(2 * np.pi * f * 3.01 * t) * np.exp(-t * 8) + 0.16 * np.sin(2 * np.pi * f * 6.2 * t) * np.exp(-t * 18)
    x += filt(rng.standard_normal(t.size), "bandpass", [2500, 7000]) * np.exp(-t * 300) * 0.35
    return x * np.minimum(t * 1500, 1) * 0.5


def felt_piano(f, sec=3.5, vel=1.0):
    t = t_axis(sec)
    x = np.zeros(t.size)
    for k in range(1, 11):
        fk = f * k * np.sqrt(1 + 0.0004 * k * k)
        if fk > 9000:
            break
        a = vel ** (0.4 * k) / k ** 1.25
        x += a * (np.sin(2 * np.pi * fk * t + k) + 0.6 * np.sin(2 * np.pi * fk * 1.0013 * t)) * np.exp(-t * (0.9 + 0.55 * k))
    thump = filt(rng.standard_normal(t.size), "lowpass", 380) * np.exp(-t * 40)
    return (x * 0.4 + thump * 0.5) * np.minimum(t * 300, 1)


def voices(f, sec, vowel="ah", n=7, attack=0.5, release=0.9, spread=0.7):
    """A choir on one note: detuned throats, each with its own vibrato, through a mouth."""
    m = int((sec + release) * SR)
    t = np.arange(m) / SR
    forms = {"ah": [(700, 90, 1.0), (1150, 110, .55), (2600, 180, .22), (3300, 250, .12)],
             "oo": [(330, 70, 1.0), (800, 90, .35), (2300, 180, .06), (3000, 250, .04)],
             "oh": [(480, 80, 1.0), (880, 100, .5), (2500, 180, .12), (3200, 250, .07)]}[vowel]
    out = np.zeros((2, m))
    for i in range(n):
        vib = 1 + 0.006 * np.sin(2 * np.pi * rng.uniform(4.6, 5.8) * t + rng.random() * 6) * np.minimum(t / 0.8, 1)
        drift = 1 + rng.uniform(-.007, .007) + 0.002 * np.sin(2 * np.pi * rng.uniform(.1, .4) * t + rng.random() * 6)
        src = saw(f * vib * drift, m) + 0.05 * rng.standard_normal(m)
        v = np.zeros(m)
        k = rng.uniform(.94, 1.07)
        for fc, bw, a in forms:
            b, c = signal.iirpeak(min(fc * k, 9000), fc / bw * 0.8, fs=SR)
            v += a * signal.lfilter(b, c, src)
        a = (rng.uniform(-spread, spread) + 1) * np.pi / 4
        out += np.stack([v * np.cos(a), v * np.sin(a)])
    return out * env(m, attack, release, 3.0) / np.sqrt(n) * 1.6


def strings(f, sec, bright=2200, n=6, attack=0.35, release=0.6, trem=0.0):
    m = int((sec + release) * SR)
    t = np.arange(m) / SR
    out = np.zeros((2, m))
    for i in range(n):
        vib = 1 + 0.004 * np.sin(2 * np.pi * rng.uniform(5, 6) * t + rng.random() * 6)
        v = saw(f * (1 + rng.uniform(-.005, .005)) * vib, m)
        a = (rng.uniform(-.8, .8) + 1) * np.pi / 4
        out += np.stack([v * np.cos(a), v * np.sin(a)])
    out = filt(filt(out, "lowpass", bright, 2), "highpass", 90, 1)
    if trem:
        out *= 0.55 + 0.45 * np.abs(np.sin(np.pi * trem * t)) ** 0.5
    return out * env(m, attack, release, 3.0) / np.sqrt(n) * 0.6


def organ(f, sec, attack=0.06, release=0.35):
    m = int((sec + release) * SR)
    t = np.arange(m) / SR
    x = np.zeros((2, m))
    for r, a in [(0.5, .5), (1, 1), (2, .7), (3, .28), (4, .4), (6, .14), (8, .18)]:
        if f * r < 9000:
            for ch in (0, 1):
                x[ch] += a * np.sin(2 * np.pi * f * r * (1 + (ch - .5) * .0016) * t + rng.random() * 6)
    x += filt(rng.standard_normal((2, m)), "bandpass", [1500, 5000]) * 0.02
    return x * env(m, attack, release, 3.0) * 0.28


def drone(f, sec, lo=140, hi=700, rate=1.0):
    """A bed that breathes a whole number of times over the loop, so it closes."""
    m = int(round(sec * SR))
    t = np.arange(m) / SR
    out = np.zeros((2, m))
    cyc = lambda want: max(round(want * sec), 1) / sec
    for i, det in enumerate([-.13, 0, .09, .21]):
        fr = cyc(f + det * 1.6)
        ph = 2 * np.pi * fr * t
        for k in range(1, 22):
            amp = 1.0 / k ** 1.15
            fk = fr * k
            open_ = lo + (hi - lo) * (0.5 + 0.5 * np.sin(2 * np.pi * cyc(0.04 * rate) * t + i * 1.7))
            g = 1.0 / (1.0 + (fk / open_) ** 4)
            pan = (np.sin(i * 2.1 + k) * .6 + 1) * np.pi / 4
            s = amp * g * np.sin(k * ph + i * k)
            out[0] += s * np.cos(pan)
            out[1] += s * np.sin(pan)
    return out * 0.3


def chug(f, sec, mute=True, gain=9.0):
    """A power chord on a very low guitar, through too much amplifier. Two takes, left and right."""
    takes = []
    for side in range(2):
        d, dec = (0.62, 0.972) if mute else (0.42, 0.9988)
        x = np.zeros(int(sec * SR))
        for r, a in [(1, 1.0), (1.498, .8), (2.0, .6)]:
            x += a * pluck(f * r * (1 + rng.uniform(-.0015, .0015)), sec, d, dec, 0.6)
        x = filt(x, "highpass", 90, 1)
        x = cab(drive(x, gain))
        x *= env(x.size, 0.001, 0.03)
        takes.append(x)
    return np.stack(takes) * 0.5


def bass(f, sec, grit=2.5, mute=False):
    m = int(sec * SR)
    x = pluck(f, sec, 0.55, 0.985 if mute else 0.9975, 0.7) * 1.4 + 0.5 * saw(f, m) * np.exp(-np.arange(m) / SR * (9 if mute else 2))
    x = filt(x, "lowpass", 900, 2)
    x = drive(x, grit)
    x += 0.7 * np.sin(2 * np.pi * f * np.arange(m) / SR) * env(m, .003, .05)
    return x * env(m, 0.002, 0.04) * 0.6


def lead(f, sec, glide_from=None, gain=5.0):
    """A held, screaming string with feedback under it."""
    m = int((sec + .25) * SR)
    t = np.arange(m) / SR
    fr = np.full(m, float(f))
    if glide_from:
        fr = f + (glide_from - f) * np.exp(-t * 22)
    fr = fr * (1 + 0.009 * np.sin(2 * np.pi * 5.6 * t) * np.minimum(t / .35, 1))
    x = saw(fr, m) + 0.5 * saw(fr * 2.003, m)
    x = cab(drive(filt(x, "lowpass", 3200), gain))
    return x * env(m, 0.008, 0.25) * 0.4
