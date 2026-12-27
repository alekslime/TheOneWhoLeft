"""Makes the sounds no recording had: assets/sounds/made/*.ogg.   python tools/audio/sfx.py [names]"""
import sys
from pathlib import Path
import numpy as np
from synth import *

OUT = Path(__file__).resolve().parents[2] / "assets" / "sounds" / "made"
SOUNDS = {}


def sound(fn):
    SOUNDS[fn.__name__] = fn
    return fn


def noise(sec):
    return rng.standard_normal(int(sec * SR))


def sweep(x, f0, f1, q=1.2, shape=1.0):
    """Noise through a band that slides from f0 to f1 (in short steps, faded into each other)."""
    n, size = x.size, 1024
    out = np.zeros(n + size)
    win = np.hanning(size)
    for i in range(0, n, size // 2):
        part = x[i:i + size]
        f = f0 * (f1 / f0) ** ((i / n) ** shape)
        y = filt(part, "bandpass", [f / q, f * q])
        out[i:i + part.size] += y * win[:part.size]
    return out[:n]


def tone(f, sec, decay):
    t = t_axis(sec)
    f = np.full(t.size, float(f)) if np.isscalar(f) else f
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * decay)


def lay(sec, *parts):
    """[at, sound, gain, pan] into a stereo room of `sec` seconds."""
    room = Loop(sec)
    for at, s, gain, pan in parts:
        room.add(at, s, gain, pan)
    return room


@sound
def blink_shut():          # wet lids, and the world going down a well
    t = t_axis(0.55)
    down = np.sin(2 * np.pi * np.cumsum(30 + 210 * np.exp(-t * 9)) / SR) * np.exp(-t * 6)
    r = lay(0.8, (0, down, 0.9, 0), (0, sweep(noise(0.3), 5200, 200) * env(int(0.3 * SR), 0.004, 0.25), 0.8, 0),
            (0.05, filt(noise(0.03), "highpass", 2500) * env(int(.03 * SR), .002, .02), 0.16, .2))
    return r.verb(0.7, 0.2, 1500).x, -21


@sound
def blink_open():          # air rushing back in, and one glass note that is a tone too low
    up = sweep(noise(0.42), 180, 7000, 1.5, 1.6) * np.linspace(0, 1, int(0.42 * SR)) ** 2.2
    r = lay(1.5, (0, up, 0.9, 0), (0.4, bell(hz(34), 1.0, 0.7), 0.25, -.3), (0.41, bell(hz(35), 1.0, 0.7), 0.2, .3),
            (0.4, kick(0.5), 0.6, 0))
    return r.verb(1.1, 0.35, 5000).x, -21


@sound
def blink_heart():         # what is left to hear
    beat = lambda f: tone(f + 30 * np.exp(-t_axis(0.3) * 30), 0.3, 14)
    return lay(1.7, *[(k * 0.56 + a, beat(b), g, 0) for k in range(3) for a, b, g in [(0.1, 46, 1), (0.27, 40, .7)]]).x, -20


@sound
def heartbeat():
    beat = lambda f: filt(tone(f + 40 * np.exp(-t_axis(0.3) * 34), 0.3, 13) + 0.05 * filt(noise(0.3), "lowpass", 300) * np.exp(-t_axis(0.3) * 30), "lowpass", 400)
    return lay(0.7, (0.02, beat(52), 1, 0), (0.22, beat(44), .75, 0)).x, -20


@sound
def head():                # a skull giving way: crack, ring
    crack = filt(noise(0.09), "bandpass", [1400, 8000]) * np.exp(-t_axis(0.09) * 70)
    knock = tone(520 + 900 * np.exp(-t_axis(0.12) * 90), 0.12, 34)
    r = lay(0.7, (0, crack, 1.1, 0), (0, knock, .8, 0), (0.004, clang(1900, 0.6, .5), .16, .1), (0.012, filt(noise(.12), "lowpass", 900) * np.exp(-t_axis(.12) * 32), .7, 0))
    return r.x, -17


@sound
def sure():                # a hit nobody saw coming
    r = lay(1.4, (0, kick(1.0, .5), 1, 0), (0, clang(440, 1.1), .3, -.3), (0, bell(hz(22), 1.3), .5, .2),
            (0, filt(noise(.12), "bandpass", [900, 7000]) * np.exp(-t_axis(.12) * 40), .8, 0))
    return r.verb(1.0, .3, 3500).x, -16


@sound
def dash():
    n = int(0.3 * SR)
    x = sweep(noise(0.3), 500, 3800, 1.7) * env(n, 0.012, 0.24)
    return lay(0.34, (0, x, .9, -.4), (0.008, sweep(noise(0.29), 900, 300, 1.8) * env(int(.29 * SR), .01, .25), .9, .4)).x, -21


@sound
def jump():
    return lay(0.2, (0, sweep(noise(.16), 260, 900, 1.6) * env(int(.16 * SR), .01, .12), 1, 0)).x, -27


@sound
def land():
    return lay(0.35, (0, tone(62 + 90 * np.exp(-t_axis(.25) * 40), .25, 17), 1, 0), (0, filt(noise(.12), "bandpass", [150, 1700]) * np.exp(-t_axis(.12) * 38), .7, 0)).x, -23


@sound
def slam():                # the floor remembers this one
    r = lay(1.5, (0, tone(34 + 130 * np.exp(-t_axis(.9) * 20), .9, 5), 1.2, 0), (0, filt(noise(.5), "lowpass", 1400) * np.exp(-t_axis(.5) * 11), 1.0, 0),
            *[(0.05 + rng.random() * .5, filt(noise(.05), "bandpass", [700, 4500]) * np.exp(-t_axis(.05) * 90), .3 * rng.random(), rng.uniform(-.8, .8)) for _ in range(22)])
    return r.verb(1.0, .3, 2200).x, -15


@sound
def slide():               # loops: 1 s of boots over stone
    r = Loop(1.0)
    r.x += rng.standard_normal((2, r.n))
    grit = 0.55 + 0.45 * np.abs(np.sin(np.arange(r.n) / r.n * np.pi * 9))
    r.run(lambda x: filt(x, "bandpass", [320, 2600]))
    r.x *= grit
    return r.x, -24


@sound
def draw():                # a gun coming up
    tick = lambda f: filt(noise(.04), "bandpass", [f, f * 2.4]) * np.exp(-t_axis(.04) * 120)
    r = lay(0.32, (0, sweep(noise(.16), 700, 2200, 1.5) * env(int(.16 * SR), .03, .1), .35, 0), (0.09, tick(1800), 1, -.1), (0.15, tick(2700), .8, .15), (.15, clang(900, .15, .4), .1, 0))
    return r.x, -25


def _brass(f):
    t = t_axis(.35)
    ring = sum(a * np.sin(2 * np.pi * f * k * t) * np.exp(-t * d) for k, a, d in [(1, 1, 16), (2.71, .7, 22), (5.1, .4, 34)])
    return ring


@sound
def casing_1():
    return lay(.6, (0, _brass(4100), .5, 0), (.11, _brass(4250), .3, .1), (.18, _brass(4180), .16, .1), (.22, _brass(4300), .08, 0)).x, -33


@sound
def casing_2():
    return lay(.6, (0, _brass(3500), .5, 0), (.14, _brass(3620), .28, -.1), (.23, _brass(3560), .12, 0)).x, -33


@sound
def casing_3():
    return lay(.6, (0, _brass(4700), .45, 0), (.08, _brass(4600), .3, 0), (.13, _brass(4750), .2, .1), (.17, _brass(4640), .1, 0)).x, -33


@sound
def lance():               # forty rounds' worth of ash in one line
    t = t_axis(1.1)
    ray = drive(saw(60 + 1500 * np.exp(-t * 13), t.size) * np.exp(-t * 5), 3.0)
    r = lay(1.7, (0, filt(ray, "lowpass", 5200), .7, 0), (0, filt(noise(.5), "highpass", 1800) * np.exp(-t_axis(.5) * 12), .6, 0), (0, kick(1.2, .5), 1, 0),
            (.05, sweep(noise(.9), 6000, 400) * np.exp(-t_axis(.9) * 4), .5, .2))
    return r.verb(1.2, .3, 4000).x, -14


@sound
def swing():               # something heavy being raised at you
    n = int(.34 * SR)
    return lay(.4, (0, sweep(noise(.34), 160, 1100, 1.7, 1.5) * np.linspace(0, 1, n) ** 1.5 * env(n, .01, .05), 1, 0)).x, -22


@sound
def parry():
    r = lay(1.2, (0, clang(740, 1.0), .8, -.2), (0, clang(1180, .8), .5, .25), (0, kick(1, .35), .9, 0), (0, crash(.6), .25, 0))
    return r.verb(.8, .25, 6000).x, -16


@sound
def hole():                # the hollow round opening: everything leaning in
    n = int(1.2 * SR)
    t = t_axis(1.2)
    pull = sweep(noise(1.2), 90, 2400, 1.6, 2.0) * np.linspace(0, 1, n) ** 2.4
    moan = np.sin(2 * np.pi * np.cumsum(150 * np.exp(-t * 1.6) + 28) / SR) * np.linspace(.3, 1, n) * env(n, .02, .02)
    return lay(1.25, (0, pull, 1.1, 0), (0, moan, .8, 0)).x, -18


@sound
def ui_move():
    return lay(.09, (0, filt(noise(.05), "bandpass", [1500, 3800]) * np.exp(-t_axis(.05) * 130), 1, 0)).x, -36


@sound
def ui_pick():
    r = lay(.8, (0, kick(.5, .25), .8, 0), (0, clang(310, .5, .5), .25, 0), (0, filt(noise(.05), "bandpass", [800, 4000]) * np.exp(-t_axis(.05) * 90), .7, 0))
    return r.verb(.6, .25, 2500).x, -23


@sound
def dry():                 # nothing to do it with
    tick = filt(noise(.03), "bandpass", [2000, 6000]) * np.exp(-t_axis(.03) * 160)
    return lay(.16, (0, tick, 1, 0), (.045, tick, .5, 0)).x, -27


@sound
def ready():               # the eye is open again
    return lay(.7, (0, bell(hz(39), .6, .3), .5, 0), (0.05, sweep(noise(.12), 900, 2600) * env(int(.12 * SR), .04, .06), .15, 0)).x, -30


@sound
def name():                # a name comes back: five voices, the tune, and the note it lacks
    r = Loop(6.5)
    for i, k in enumerate([24, 31, 36, 39, 43]):
        r.add(.12 * i, voices(hz(k), 3.4, "ah", 5, .5, 1.8), .3, (-.6, .5, -.2, .3, 0)[i])
    r.add(0, bell(hz(24), 4.5), .6)
    for i, k in enumerate([43, 41, 39, 36]):
        r.add(.5 + i * .42, musicbox(hz(k + 12), 1.8), .35, .2)
    return r.verb(3.0, .45, 4500).x, -19


@sound
def rank():
    r = lay(.9, (0, clang(620, .7, .7), .5, 0), (0, bell(hz(36), .8), .4, 0), (0, kick(.7, .3), .6, 0))
    return r.x, -23


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for n in sys.argv[1:] or SOUNDS:
        x, loud = SOUNDS[n]()
        x = level(np.atleast_2d(x) if x.ndim > 1 else np.stack([x, x]), loud)
        k = min(int(.006 * SR), x.shape[1])
        if n != "slide":
            x[:, -k:] *= np.linspace(1, 0, k)
        write(OUT / (n + ".ogg"), x)
        print("%-12s %.2f s  peak %.2f" % (n, x.shape[1] / SR, np.abs(x).max()))
