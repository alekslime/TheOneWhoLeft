"""Makes the sounds no recording had: assets/sounds/made/*.ogg.   python tools/audio/sfx.py [names]"""
import sys
from pathlib import Path
import numpy as np
from synth import *

OUT = Path(__file__).resolve().parents[2] / "assets" / "sounds" / "made"
SOUNDS = {}
LOOPS = ("slide", "lodger_breath", "bulb")          # left exactly as long as they are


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


# ── Behind the lids ──────────────────────────────────────────────────────────

@sound
def lodger_breath():       # loops: in through a throat with nothing on the end of it, and out
    r = Loop(4.0)
    air = sweep(noise(1.5), 420, 1500, 2.2, .8) * env(int(1.5 * SR), .7, .5)
    out_ = sweep(noise(1.8), 900, 260, 2.0) * env(int(1.8 * SR), .25, 1.3)
    t = t_axis(1.7)
    rattle = filt(noise(1.7), "bandpass", [120, 700]) * (np.sin(2 * np.pi * 17 * t) > .35) * env(t.size, .4, .9)
    r.add(.1, air, .8)
    r.add(1.9, out_, 1.0)
    r.add(1.95, rattle, .55)
    return r.verb(.8, .2, 1800).x, -24


@sound
def lodger_step():         # a bare foot, too long, on a hard floor, and the weight coming after it
    slap = filt(noise(.09), "bandpass", [500, 2600]) * np.exp(-t_axis(.09) * 55)
    toes = filt(noise(.12), "bandpass", [1500, 5200]) * env(int(.12 * SR), .03, .08)
    r = lay(.9, (0, slap, .7, 0), (.05, toes, .13, .1), (.015, kick(.35, .4), .9, 0), (.2, filt(noise(.25), "bandpass", [200, 800]) * env(int(.25 * SR), .1, .14), .2, 0))
    return r.verb(1.0, .28, 1700).x, -19


@sound
def lodger_near():         # it is very close, and you know it before you hear it
    t = t_axis(1.5)
    f = np.sin(2 * np.pi * np.cumsum(38 + 26 * (t / 1.5) ** 2) / SR) * env(t.size, .5, .3)
    hiss = strings(hz(43), 1.5, 5200, 7, .6, .2, 15) + strings(hz(44), 1.5, 5200, 7, .7, .2, 13)
    r = lay(1.6, (0, f, 1, 0), (0, hiss, .22, 0))
    return r.verb(.8, .2, 3000).x, -21


@sound
def lodger_catch():        # everything at once, right in the face
    t = t_axis(1.1)
    wail = sum(voices(f * 2 ** (np.sin(k) * .02), 1.1, "ah", 7, .005, .5, 2.5) for k, f in enumerate([hz(50), hz(51), hz(57), hz(62)]))
    rip = drive(sweep(noise(1.1), 5000, 300, 2.4, .6) * np.exp(-t * 2.4), 5)
    r = lay(2.6, (0, kick(1.0, .5), 1.2, 0), (0, wail / 4, 1.1, 0), (0, rip, .7, 0), (0, clang(190, 1.6), .5, 0),
            (.02, strings(hz(55), 1.0, 7000, 9, .004, .6, 22), .9, .3), (.02, strings(hz(56), 1.0, 7000, 9, .004, .6, 19), .9, -.3))
    return r.verb(1.6, .3, 4500).x, -13


@sound
def lights_out():          # a big switch thrown a long way off, and the tube dying
    hum = tone(100, .5, 7) + .4 * tone(200, .5, 9)
    r = lay(1.8, (0, kick(.8, .5), 1, 0), (0, clang(150, 1.1, .8), .5, 0), (0, filt(noise(.06), "bandpass", [700, 4500]) * np.exp(-t_axis(.06) * 70), .9, 0), (.03, hum, .25, 0))
    return r.verb(2.2, .45, 2200).x, -17


@sound
def bulb():                # loops: a lamp that is still on
    t = t_axis(2.0)
    x = .6 * np.sin(2 * np.pi * 100 * t) + .3 * np.sin(2 * np.pi * 200 * t) + .16 * np.sin(2 * np.pi * 300 * t) + .06 * np.sin(2 * np.pi * 1200 * t)
    return x * (1 + .12 * np.sin(2 * np.pi * 1.5 * t)), -33


@sound
def stitched():            # a shot going into something that does not notice
    thud = filt(noise(.14), "lowpass", 500) * np.exp(-t_axis(.14) * 34)
    thread = tone(1250 - 500 * t_axis(.12) / .12, .12, 30)
    return lay(.4, (0, thud, 1, 0), (.01, thread, .14, 0), (0, kick(.3, .2), .5, 0)).x, -22


@sound
def twin():                # not me
    a = voices(hz(41), .45, "ah", 4, .01, .3, .8)
    b = voices(hz(40), .5, "ah", 4, .03, .3, .8)
    r = lay(1.0, (0, a, .5, -.5), (.07, b, .5, .5), (0, sweep(noise(.4), 3200, 500) * env(int(.4 * SR), .01, .36), .5, 0))
    return r.verb(.9, .35, 3000).x, -20


@sound
def liar_bite():
    snap = filt(noise(.05), "bandpass", [900, 6500]) * np.exp(-t_axis(.05) * 85)
    r = lay(1.1, (0, snap, 1.2, 0), (.03, snap, .9, .1), (0, kick(.8, .35), 1, 0), (.05, filt(noise(.35), "bandpass", [180, 1200]) * env(int(.35 * SR), .02, .3), .8, 0),
            (.02, drive(voices(hz(28), .7, "ah", 5, .01, .5, 2.4), 4), .4, 0))
    return r.x, -15


@sound
def liar_found():          # a kettle that is ashamed of itself
    t = t_axis(.9)
    f = 1700 * np.exp(-t * 1.6) + 120 + 60 * np.sin(2 * np.pi * 13 * t)
    squeal = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 3)
    r = lay(1.4, (0, drive(squeal, 3), .5, 0), (0, sweep(noise(.8), 2600, 220) * np.exp(-t_axis(.8) * 4), .8, 0), (.55, kick(.4, .3), .7, 0))
    return r.verb(.9, .25, 3000).x, -19


@sound
def two_worlds():          # a wall that is not there any more
    r = lay(1.1, (0, sweep(noise(.6), 240, 1900, 1.6) * env(int(.6 * SR), .3, .28), .9, 0), (.05, bell(hz(27), .9, .3), .35, -.2), (.1, bell(hz(28), .8, .3), .25, .2))
    return r.verb(1.2, .4, 2400).x, -26


@sound
def roll_call():           # a chair pushed back, and a bell they all have to get up for
    t = t_axis(.5)
    scrape = filt(noise(.5), "bandpass", [300, 1700]) * (.5 + .5 * np.sign(np.sin(2 * np.pi * np.cumsum(46 + 20 * t) / SR))) * env(t.size, .03, .15)
    r = lay(3.0, (0, scrape, .8, 0), (.42, bell(hz(31), 2.4), .7, 0), (.42, kick(.5, .4), .6, 0))
    return r.verb(2.0, .4, 3000).x, -18


@sound
def wheel_blink():         # a lid the size of a church, coming down
    t = t_axis(2.6)
    down = np.sin(2 * np.pi * np.cumsum(24 + 90 * np.exp(-t * 2.2)) / SR) * env(t.size, .02, 1.8)
    r = lay(4.6, (0, sweep(noise(1.4), 2600, 90, 1.8) * env(int(1.4 * SR), .5, .3), .9, 0), (1.05, kick(1.0, .6), 1.4, 0), (1.05, down, 1.2, 0),
            (1.05, clang(82, 3.0), .5, 0), (1.05, voices(hz(7), 2.6, "oo", 9, .1, 1.8), .5, 0))
    return r.verb(3.4, .45, 1800).x, -14


@sound
def wheel_scream():        # there is something in it now
    n = 4.5
    r = Loop(7.0)
    for i, k in enumerate([19, 26, 31, 32, 38, 43, 44, 50]):
        r.add(.05 * i, voices(hz(k), n, "ah", 9, .08, 2.4, 2.6), .35, (-.7 + i * .2))
    t = t_axis(n)
    r.add(0, drive(sweep(noise(n), 260, 3800, 2.2, .7) * env(t.size, .2, 2.5), 4), .5)
    r.add(0, kick(1.0, .7), 1.2)
    for i in range(5):
        r.add(.5 + i * .5, clang(140 + 31 * i, 2.0), .3, .5 - .25 * i)
    return r.verb(3.8, .4, 4200).x, -13


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for n in sys.argv[1:] or SOUNDS:
        x, loud = SOUNDS[n]()
        x = level(np.atleast_2d(x) if x.ndim > 1 else np.stack([x, x]), loud)
        k = min(int(.006 * SR), x.shape[1])
        if n not in LOOPS:
            x[:, -k:] *= np.linspace(1, 0, k)
        write(OUT / (n + ".ogg"), x)
        print("%-12s %.2f s  peak %.2f" % (n, x.shape[1] / SR, np.abs(x).max()))
