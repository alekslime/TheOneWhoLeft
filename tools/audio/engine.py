"""What a fight sounds like. score.py says what is played; this plays it on the band in metal.py.

It only feels slow: the snare falls once a bar, and under it a bass and two feet never stop. Two
guitar parts at the same time: one holds, one chugs. And over it a saw that has learned to fly.

A song is a list of bars (held, chugs, transpose). Out of it come four stems that fit together:
pulse (the engine alone), rhythm (drums), riff (guitars and bass), rage (both feet, and the saucer).
"""
import os
import numpy as np
from scipy import signal
import metal as M
from synth import SR, Loop, env, filt, loudness, peak, rng, write

# How loud each half octave is, middle and sides (dB): a heavy bottom, a hollow middle, wide guitars.
TONE_AT = [31, 45, 62, 88, 125, 177, 250, 354, 500, 707, 1000, 1414, 2000, 2828, 4000, 5657, 8000, 11300, 15000]
TONE_MID = [10, 12, 18, 20, 16, 9, 5, -3, -7, -13, -14, -9, -6, -8, -8, -13, -20, -26, -32]
TONE_SIDE = [-9, -9, -2, -1, 6, 8, 4, -1, -7, -14, -14, -11, -8, -7, -8, -13, -20, -25, -31]
W = SR * 2                                                   # loops are warmed up by their last two seconds


def looped(fn, x):
    return fn(np.concatenate([x[..., -W:], x], axis=-1))[..., W:]


# ── Guitars and bass ─────────────────────────────────────────────────────────

def held(kind, n, d, guitar, cents):
    """A chord that does not end, and after a while starts to feed back."""
    if kind == "b":
        t = np.arange(int(d * SR)) / max(int(d * SR), 1)
        up = np.clip((t - .15) / .35, 0, 1) - np.clip((t - .7) / .25, 0, 1)
        return M._read(held("c", n, d + .6, guitar, cents), 2 ** (up / 12), t.size)
    fall = 9.0 if kind == "s" else 0.0
    t = np.arange(int(d * SR)) / SR
    x = .35 * M.string("bass", n, d, cents, fall) + M.string(guitar, n + 12, d, cents, fall, .12) + .8 * M.string(guitar, n + 19, d, cents, fall, .12)
    return M.alive(x, .95) + np.clip((t - .5) / 1.2, 0, 1) * .45 * M.alive(M.string(guitar, n + 24, d, cents, fall, .2), .95)


def scoop(x):
    return np.stack([peak(peak(peak(c, 85, .8, 5), 750, .45, -9), 3600, .6, 4) for c in x])


def bass(sec, notes):
    """Picked, ringing into the next note, and an octave up as well, where small speakers can follow."""
    di = Loop(sec)
    for i, (a, n, d, k) in enumerate(notes):
        ring = max((notes[i + 1][0] if i + 1 < len(notes) else sec) - a - .012, .05)
        x = M.alive(.55 * M.string("bass", n, ring + .02) + M.string("bass", n + 12, ring + .02), .6)
        di.add(a, x * env(x.size, .0004, .02))
    x = np.concatenate([di.x[0][-W:], di.x[0]])
    one = lambda y: y / np.sqrt((y ** 2).mean())
    low = one(np.tanh(filt(x, "lowpass", 210, 2) * 4))
    grit = one(peak(filt(filt(M.amp(x, M.SECOND, "7 Engl Fireball SC140", .6, 110), "highpass", 170, 2), "lowpass", 4200, 2), 850, .8, 5))
    y = peak(peak((low * .75 + grit * .62) * .2, 80, .7, 5), 600, .6, -5)[W:]
    return np.stack([y, y])


# ── The kit, made huge ───────────────────────────────────────────────────────

class Kit(M.Kit):
    def __init__(self, sec, step):
        super().__init__(sec, step)
        tone = lambda x: np.tanh(peak(peak(peak(filt(x, "highpass", 34, 2), 58, .9, 7), 330, .7, -10), 3800, .7, 13) * 1.6)
        self.k = M._mics([("kick_24/kick/kick/*vl14*", 1.0), ("kick_24/kick/oh/*vl14*", .3)], .42, tone)
        for i, x in enumerate(self.k):                       # more click than it has, and the room under the floor
            t = np.arange(x.shape[1]) / SR
            c = filt(filt(x, "highpass", 2200, 2), "lowpass", 9000, 1)
            low = np.sin(2 * np.pi * np.cumsum(50 + 38 * np.exp(-t * 30)) / SR) * np.exp(-t * 9) * np.minimum(t * 400, 1)
            self.k[i] = np.tanh(filt(x, "highpass", 45, 1) * .75 + c / np.abs(c).max() * np.exp(-t * 55) + .30 * low)
        n = int(.2 * SR)
        self.short = [x[:, :n] * env(n, .0001, .12) for x in self.k]
        self.feet_lp = Loop(sec)

    def foot(self, at, gain=1.0, short=True):
        d = self.short if short else self.k
        self.feet_lp.add(at + rng.uniform(0, .002), d[rng.integers(len(d))], gain * rng.uniform(.93, 1.0))
        self.kicks.append(at)

    def crash_(self, at, gain=.95):
        self.hit(self.c, at, gain, -.35)
        self.hit(self.ch, at, gain * .5, .35)

    def fill(self, at, count=8, hi=0):
        for i in range(count):
            self.hit(self.t[min(i * 4 // count, 3)], at + i * self.step, 1.1, -.5 + i / max(count - 1, 1))

    def done(self, room=0):
        dry = self.lp.x.copy()
        self.lp.verb(.9, 1.0, 6500, .012, 200)
        x = dry + (self.lp.x - dry * .65) * .38
        x = x + .6 * filt(x, "highpass", 4000, 1)
        return self.feet_lp.x * .95 + (x * .75 + np.tanh(x * 5) * .22) * .75


# ── The saucer ───────────────────────────────────────────────────────────────

# beat, beats, semitones over the root, how far it shakes
LINE = [(0, 3, 0, .35), (3, 1, 3, .2), (4, 4, 1, .7), (8, 3, 0, .35), (11, 1, 6, .2), (12, 2.5, 7, .8), (14.5, 1.5, 6, .6)]


def saucer(sec, phrases, beat, rise=5.0):
    """One string that never stops, slid from note to note by something without fingers, with an engine
    in it. phrases: (second it starts, semitones over E1). It takes off before each and dives after the last."""
    n = int(sec * SR) + W * 3
    t = np.arange(n) / SR
    semi, loud, shake = np.full(n, np.nan), np.zeros(n), np.zeros(n)
    long = 16 * beat
    for at, base in phrases:
        for b, d, s, w in LINE:
            i, j = int((at + b * beat) * SR), int((at + (b + d) * beat) * SR)
            semi[i:j], loud[i:j], shake[i:j] = base + s, 1, w
    k = np.maximum.accumulate(np.where(~np.isnan(semi), np.arange(n), 0))
    semi = semi[k]
    semi[np.isnan(semi)] = phrases[0][1]
    slow = lambda x, f: signal.sosfiltfilt(signal.butter(1, f, fs=SR, output="sos"), x)
    semi, shake, loud = slow(semi, 2.6), slow(shake, 1.5), np.clip(slow(loud, 3), 0, 1)
    f = semi + shake * np.sin(2 * np.pi * np.cumsum(4.6 + 1.6 * np.sin(2 * np.pi * .13 * t)) / SR)
    starts = [a for a, _ in phrases]
    for a in starts:
        if any(abs(a - (b + long)) < .1 for b in starts):
            continue
        i, j = int(max(a - rise, 0) * SR), int(a * SR)
        q = np.linspace(0, 1, j - i)
        f[i:j] += -19 * (1 - q) ** 1.5 + 1.2 * np.sin(2 * np.pi * np.cumsum(3 + 9 * q) / SR) * q
        loud[i:j] = np.maximum(loud[i:j], q ** 1.5 * .8)
    for a in starts:
        if not any(abs(a + long - b) < .1 for b in starts):
            i = int((a + long) * SR)
            q = np.linspace(0, 1, min(int(rise * .65 * SR), n - i))
            f[i:i + q.size] -= 24 * q ** 1.3
            loud[i:i + q.size] = np.maximum(loud[i:i + q.size], (1 - q) ** .7)
    y = np.zeros(n)
    mid = int(np.median(f[loud > .5]))
    seg, fade = int(1.9 * SR), int(.35 * SR)
    for guitar, off, vol in (("green", 0, 1.0), ("black", .06, .7), ("green", 12.03, .45)):
        files, o = M.note_file("guitar/%s/ord/*_%%s_f_*.wav" % guitar, mid, 12, 55)
        for pos in range(0, n, seg):                         # re-picked where nobody hears it
            m = min(seg + fade, n - pos)
            x = M.picked(files[rng.integers(len(files))])[int(.35 * SR):]
            x = x / (np.sqrt(np.maximum(filt(x * x, "lowpass", 6, 1), 0)) + .004) * .16
            x = M._read(x, 2 ** ((f[pos:pos + m] - mid + o + off) / 12), m)
            c = min(fade, m)
            if pos:
                x[:c] *= np.sin(np.linspace(0, np.pi / 2, c))
            if m > seg:
                x[seg:] *= np.cos(np.linspace(0, np.pi / 2, m - seg))
            y[pos:pos + m] += x * vol
    rev = 2 * np.pi * np.cumsum(27 + 1.7 * np.clip(f - phrases[0][1], -12, 24) + 5 * np.sin(2 * np.pi * .31 * t)) / SR
    y *= (.66 + .34 * np.clip(np.sin(rev) + .35 * np.sin(2 * rev + 1), 0, 1) ** .6) * np.minimum(loud * 1.2, 1)
    y = M.amp(y, M.SECOND, "4 Engl Fireball SM48", .75, 200)
    y = peak(filt(filt(y, "highpass", 230, 2), "lowpass", 7000, 1), 1500, .8, 3) * loud ** .8
    lp = Loop(sec)
    lp.add(0, np.stack([y, np.roll(y, int(.012 * SR))]))
    dry = lp.x.copy()
    for i in range(1, 5):
        lp.x[i % 2] += np.roll(dry[0], int(i * beat * .75 * SR)) * .33 ** i
    return lp.verb(3.2, .42, 4200, .03, 300).x


# ── All of it ────────────────────────────────────────────────────────────────

def engine_of(bars, size):
    """What the bass plays: every sixteenth, on the note that is being held."""
    out = []
    for h, _, up in bars:
        now, line = "0", []
        for tok in h.split():
            if tok not in "-.":
                now = tok.lstrip("bso") or "0"
            line.append("x" + now)
        assert len(line) == size, (len(line), h)
        out.append((" ".join(line), up))
    return out


def song(sec, bars, step, size=16, snare=(8,), saucers=(), beat=None, crash=4):
    """-> {stem: 2 x n}, all of them through the same last filter."""
    for h, c, _ in bars:
        assert len(h.split()) == len(c.split()) == size, (h, c)
    bar = step * size
    chugs = M.read([(c, up) for _, c, up in bars], step)
    pulse = M.read(engine_of(bars, size), step)
    kit = Kit(sec, step)
    more = Kit(sec, step)
    on = {round(a / step) for a, _, _, k in chugs if k != "h"}
    for b, (h, c, _) in enumerate(bars):
        at = b * bar
        for x in snare:
            kit.hit(kit.s, at + x * step, 1.25)
        for x in range(size):
            if b * size + x in on:
                kit.foot(at + x * step, 1.0 if x % 8 == 0 else .88)
            else:
                more.foot(at + x * step, .88)
        for x in range(0, size, 4):
            kit.hit(kit.o, at + x * step, .62 if x % 8 == 0 else .45, .3)
            kit.hit(kit.h, at + (x + 2) * step, .35, -.3)
            more.hit(more.ch, at + x * step, .45, .3)
        if b % crash == 0:
            kit.crash_(at)
        if b % 8 == 7:
            kit.fill(at + (size - 8) * step)
    note, M._note = M._note, held
    hold = M.guitars(sec, M.read([(h, up) for h, _, up in bars], step), .8, 1.0, 170).x
    M._note = note
    riff = scoop(M.guitars(sec, chugs, .7, .9, 190).x * 1.05 + hold * .62) * .62
    low = bass(sec, pulse)
    turn = M.machine(sec, [(a, n, step * .8) for a, n, _, _ in pulse], max(round(sec / 12), 1)).x
    duck = lambda x, by=.42: M.duck(_L(x), kit.kicks, by, .10).x * .92
    stems = {"pulse": duck(low * .75 + turn * .5), "rhythm": kit.done(), "riff": duck(riff + low * .45)}
    rage = more.done() * .8 + turn * .2
    if saucers:
        rage += saucer(sec, saucers, beat or step * 8) * .42 * duck(np.ones((2, kit.lp.n)), .25)
    stems["rage"] = rage
    return finish(stems)


class _L:
    def __init__(self, x):
        self.x = x
        self.n = x.shape[1]


def finish(stems, loud=-14.5):
    """The same tone for every song, and one volume. The stems still add up to the mix afterwards."""
    full = stems["pulse"] + stems["rhythm"] + stems["riff"]

    def octaves(x):
        f, q = signal.welch(x, SR, nperseg=16384)
        return np.array([10 * np.log10(q[(f >= c / 1.19) & (f < c * 1.19)].mean() + 1e-15) for c in TONE_AT])
    ms = lambda x: ((x[0] + x[1]) / 2, (x[0] - x[1]) / 2)
    have = [octaves(x) for x in ms(full)]
    off = have[0][2:15].mean()
    irs = []
    for h, want in zip(have, (TONE_MID, TONE_SIDE)):
        d = np.clip(np.array(want) - (h - off), -10, 10) * .85
        fr = np.fft.rfftfreq(8192, 1 / SR)
        irs.append(np.roll(np.fft.irfft(10 ** (np.interp(np.log(np.maximum(fr, 1)), np.log(TONE_AT), d) / 20)), 4096) * np.hanning(8192))
    out = {}
    for name, x in stems.items():
        parts = [looped(lambda y, ir=ir: signal.fftconvolve(np.pad(y, (0, 8192)), ir)[4096:4096 + y.size], np.concatenate([c, c[:W]]))[: c.size] for c, ir in zip(ms(x), irs)]
        out[name] = np.stack([parts[0] + parts[1], parts[0] - parts[1]])
    g = 10 ** ((loud - loudness(out["pulse"] + out["rhythm"] + out["riff"])) / 20)
    for name in out:
        out[name] = np.tanh(out[name] * g * 1.1) / 1.1
    return out
