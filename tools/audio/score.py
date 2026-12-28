"""The score of The One Who Left. Writes assets/music/*.ogg.
    python tools/audio/score.py [hell forge boss heaven guest title ending blind dark won under]
    (one process for each name at the same time is a lot faster)

ONE SHORT. Everything here is made from one tune, and the tune has a hole in it: its last note, the
one every ear waits for, is never played. They count the prisoners every night and the count comes
out one short; so does the music. It is played once, in the ending.

Each fight set is five stems of exactly the same length, heard together (music/music_manager.gd):
bed (always; dread) and, from engine.py, pulse, rhythm, riff and rage, which come in as the fight gets
worse. Their riffs are made of the notes of the tune as well: 0 1 0 7 6 3 1. Mostly the first one.
"""
import sys
import os
import numpy as np
from synth import *
import synth
import engine

ONLY = os.environ.get("ONLY", "").split()                    # ONLY="rhythm riff" renders just those stems
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "music")
# beat, length, semitones over the root. Beat 7 is where the root should come back.
TUNE = [(0, 1.5, 0), (1.5, .5, 1), (2, 1, 0), (3, 1, 7), (4, 1.5, 6), (5.5, .5, 3), (6, 1, 1)]
MISSING = (7, 2, 0)


def wanted(name):
    return not ONLY or name.split("_")[-1] in ONLY


def out(name, x, db, q=4):
    if not wanted(name):
        return
    write(os.path.join(OUT, name + ".ogg"), level(x, db), q)


def tune(loop, at, beat, play, root, stretch=1.0, gain=1.0, pan=0.0):
    for b, d, s in TUNE:
        loop.add(at + b * beat * stretch, play(hz(root + s), d * beat * stretch), gain, pan)


REST = " -" * 15


def fight(name, sec, song, step, low=0, size=16, snare=(8,), saucers=(), bar=0.0, slow=2):
    """The four stems of a fight. saucers: (bar, semitones over E1); slow: how much longer its tune takes."""
    if ONLY and "bed" in ONLY:
        return
    song = [(h, c, low + (up[0] if up else 0)) for h, c, *up in song]
    beat = step * 4
    stems = engine.song(sec, song, step, size, snare, [(b * bar, n) for b, n in saucers], beat * slow)
    for stem, x in stems.items():
        write(os.path.join(OUT, "%s_%s.ogg" % (name, stem)), x, 5)


# ── Hell: 140, low C, everything rusted ──────────────────────────────────────

def hell():
    hz = lambda n: synth.hz(n - 4)                          # C, as low as a string goes and still is a note
    beat = 60 / 140
    bar = beat * 4
    six = beat / 4
    bars = 48
    sec = bars * bar

    bed = Loop(sec)
    bed.add(0, drone(hz(0), sec, 90, 420), 1.0)
    bed.add(0, drone(hz(7), sec, 70, 260, .7), .35)
    for i, (s, l) in enumerate([(24, 8), (25, 8), (22, 8), (18, 8), (25, 8), (19, 8)]):   # six long breaths of strings
        bed.add(i * 8 * bar, strings(hz(s), l * bar * .8, 900, 6, 3.0, 4.0), .35)
        bed.add(i * 8 * bar + bar, voices(hz(s + 7), l * bar * .6, "oo", 6, 3.0, 4.0), .22)
    for b in (3, 11, 19, 27, 35, 43):
        bed.add(b * bar, clang(rng.uniform(140, 260), 3.0, .3), .22, rng.uniform(-.8, .8))
    tune(bed, 12 * bar, beat, lambda f, d: bell(f, 5.0, .4), 20, 2.0, .22, -.3)
    tune(bed, 28 * bar, beat, lambda f, d: bell(f, 5.0, .4), 20, 1.0, .22, .3)
    tune(bed, 40 * bar, beat, lambda f, d: bell(f, 5.0, .4), 20, 2.0, .22, .3)
    bed.verb(4.5, .5, 2200)
    out("hell_bed", bed.x, -24, 3)

    # held, chugged. The first bar is the hook; the fourth is the only one that leaves it.
    A = [("0 - - - - - - - - - b1 - - - - -", "x x x . x x . x x . x1 x1 . x1 x1 ."), ("0 - - - - - 3 - - - 1 - - - - -", "x x x . x x x3 . x3 x3 x1 x1 . x1 x1 x1"),
         ("0 - - - - - - - - - b1 - - - - -", "x x x . x x . x x . x1 x1 . x1 x1 ."), ("0 - - - - - 7 - - - 6 - - - - -", "x x x . x x x7 . x7 x7 x6 x6 x6 x6 x6 x6")]
    C = [("0" + REST, "o0 - - - - - . . . . x x x . x x"), ("b1" + REST, "o1 - - - - - . . . . x1 x1 x1 . x1 x1"),
         ("0" + REST, "o0 - - - - - . . . . x x x . x x"), ("s6" + REST, "o6 - - - - - . . x6 x6 x6 x6 x6 x6 x6 x6")]
    fight("hell", sec, (A * 4 + C + A * 2 + C + A * 4), six, low=-4, saucers=[(8, 32), (32, 32), (40, 44)], bar=bar)


# ── The forge: 112, a machine that stamps people ─────────────────────────────

def forge():
    beat = 60 / 112
    bar = beat * 4
    six = beat / 4
    bars = 40
    sec = bars * bar
    bed = Loop(sec)
    bed.add(0, drone(hz(-1), sec, 80, 380), 1.0)
    bed.add(0, drone(hz(5), sec, 60, 220, .7), .35)
    for b in range(0, bars, 2):                             # the hammer, a long way down
        bed.add(b * bar, clang(92, 3.5, .5), .5, -.3)
        bed.add((b + 1.75) * bar, clang(138, 2.0, .3), .2, .5)
    for i, s in enumerate([23, 24, 29, 26, 24]):
        bed.add(i * 8 * bar, strings(hz(s), 6.5 * bar, 1000, 7, 4.0, 4.0), .35)
        bed.add((i * 8 + 4) * bar, voices(hz(s), 3 * bar, "oh", 7, 2.0, 2.5), .22)
    tune(bed, 20 * bar, beat, lambda f, d: bell(f, 5.0, .4), 23, 2.0, .2, .3)
    bed.verb(5.0, .5, 2000)
    out("forge_bed", bed.x, -24, 3)

    # Threes against a drummer who counts to four. A press does not get tired.
    A = [("0" + REST, "x x . x x . x x . x x . x x . x"), ("0 - - - - - - - - - - - b1 - - -", "x x . x x . x x . x x . x1 x1 x1 x1"),
         ("0" + REST, "x x . x x . x x . x x . x x . x"), ("3 - - - - - - - 1 - - - - - - -", "x3 x3 . x3 x3 . x3 x3 x1 x1 . x1 x1 . x1 x1")]
    C = [("0" + REST, "o0 - - - . . o0 - - - . . x x x x"), ("6" + REST, "o6 - - - . . o6 - - - . . x6 x6 x6 x6"),
         ("0" + REST, "o0 - - - . . o0 - - - . . x x x x"), ("b1 - - - - - - - s0 - - - - - - -", "o1 - - - . . x1 x1 x x x x x x x x")]
    fight("forge", sec, A * 4 + C * 2 + A * 4, six, low=-1, saucers=[(8, 35), (24, 35), (32, 47)], bar=bar)


# ── The wardens: 164, no air at all ──────────────────────────────────────────

def boss():
    beat = 60 / 164
    bar = beat * 4
    six = beat / 4
    bars = 32
    sec = bars * bar
    bed = Loop(sec)
    bed.add(0, drone(hz(-2 + 2), sec, 110, 600, 2), 1.0)
    for b in range(0, bars, 4):
        root = [0, 0, 1, 1, 0, 0, 6, 3][b // 4]
        bed.add(b * bar, voices(hz(24 + root), bar * 3.6, "oh", 9, .4, 1.0), .5)
        bed.add(b * bar, voices(hz(31 + root), bar * 3.6, "oh", 7, .4, 1.0), .35)
        bed.add(b * bar, bell(hz(12 + root), 5, .8), .8)
    bed.verb(3.5, .45, 2600)
    out("boss_bed", bed.x, -22, 3)

    A = [("0 - - - - - - - 3 - - - 1 - - -", "x x x x x . x x x3 x3 . x3 x1 x1 . x1"), ("0 - - - - - - - 6 - - - b3 - - -", "x x x x x . x x x6 x6 . x6 x3 x3 x3 x3"),
         ("0 - - - - - - - 3 - - - 1 - - -", "x x x x x . x x x3 x3 . x3 x1 x1 . x1"), ("7 - - - - - - - s6 - - - - - - -", "x7 x7 x7 x7 x7 . x7 x7 x6 x6 x6 x6 x6 x6 x6 x6")]
    C = [("0" + REST, "o0 - - - - - - - . . . . x x x x"), ("b1" + REST, "o1 - - - - - - - . . . . x1 x1 x1 x1"),
         ("6" + REST, "o6 - - - - - - - . . . . x6 x6 x6 x6"), ("s3" + REST, "x3 x3 x3 x3 x3 x3 x3 x3 x3 x3 x3 x3 x3 x3 x3 x3")]
    fight("boss", sec, A * 3 + C + A * 4, six, saucers=[(4, 36), (16, 48)], bar=bar)


# ── Heaven: 96, an organ and a choir that has nobody in it ───────────────────

def heaven():
    beat = 60 / 96
    bar = beat * 4
    bars = 24
    sec = bars * bar
    # Each chord slides out from under the one before; nothing is ever at rest.
    chords = [[12, 24, 31, 35, 38], [13, 25, 29, 32, 37], [10, 22, 29, 34, 37], [12, 24, 27, 31, 36], [6, 18, 30, 34, 37], [11, 23, 30, 35, 39]]
    bed = Loop(sec)
    for i, c in enumerate(chords):
        for j, n in enumerate(c):
            bed.add(i * 4 * bar, voices(hz(n + 12 if j else n), 4 * bar * .92, "ah" if i % 2 else "oo", 7, 1.6, 2.4), .4 if j else .5)
        bed.add(i * 4 * bar, organ(hz(c[0]), 4 * bar * .95, 1.0, 1.5), .5)
    tune(bed, 8 * bar, beat, lambda f, d: bell(f, 6, .7), 48, 2.0, .16, .4)
    tune(bed, 20 * bar, beat, lambda f, d: bell(f, 6, .7), 48, 2.0, .16, -.4)
    bed.verb(6.5, .6, 4200)
    out("heaven_bed", bed.x, -23, 3)

    six = beat / 4
    under = [0, 1, -2, 0, 6, -1]
    A = [("0" + REST, "x . x x x . x x x . x x x x . x"), ("0 - - - - - - - b1 - - - - - - -", "x . x x x . x x x1 . x1 x1 x1 x1 . x1"),
         ("0" + REST, "x . x x x . x x x . x x x x . x"), ("0 - - - - - - - - - - - - - - -", "o0 - - - . . x x x x x x x x x x")]
    song = [(*A[b % 4], under[b // 4]) for b in range(bars)]
    fight("heaven", sec, song, six, saucers=[(4, 37), (12, 36)], bar=bar, slow=1)


# ── The Guest House: a waltz on a music box, 104 ─────────────────────────────

def guest():
    beat = 60 / 104
    bar = beat * 3
    bars = 32
    sec = bars * bar
    roots = [0, 0, 1, 1, 0, 0, 3, 1, 5, 5, 6, 6, 0, 0, 1, 1]
    box = [[12, 19, 15], [15, 19, 24], [13, 20, 17], [17, 13, 20], [12, 19, 15], [24, 19, 15], [15, 22, 18], [13, 20, 17],
           [17, 24, 20], [20, 24, 29], [18, 25, 21], [21, 18, 25], [12, 19, 15], [24, 22, 19], [13, 20, 25], [17, 13, None]]
    bed = Loop(sec)
    for b in range(bars):
        for i, n in enumerate(box[b % 16]):
            if n is not None and not (b >= 16 and (b * 3 + i) % 11 == 7):   # the comb is missing teeth
                late = rng.uniform(0, .025) + (.05 * (b % 16) / 16 if b >= 16 else 0)
                bed.add(b * bar + i * beat + late, musicbox(hz(n + 36)), .42, .25 * np.sin(b))
        bed.add(b * bar, musicbox(hz(roots[b % 16] + 24), 2.6), .5, -.2)
    bed.add(0, drone(hz(0), sec, 60, 200, .6), .4)
    bed.verb(2.8, .4, 3000)
    out("guest_bed", bed.x, -23, 3)

    six = beat / 4
    A = [("0 - - - - - - - - - - -", "x . x x x x x . x x x x"), ("0 - - - - - - - b1 - - -", "x . x x x x x . x1 x1 x1 x1"),
         ("0 - - - - - - - - - - -", "x . x x x x x . x x x x"), ("0 - - - 7 - - - 6 - - -", "x x x x x7 x7 x7 x7 x6 x6 x6 x6")]
    song = [(*A[b % 4], roots[b % 16]) for b in range(bars)]
    fight("guest", sec, song, six, size=12, snare=(4, 8), bar=bar)


# ── The Blind Spot: the bed only, and a heartbeat in the other stems ─────────

def blind():
    sec = 48.0
    beat = 1.0
    bed = Loop(sec)
    bed.add(0, drone(hz(-5), sec, 50, 190, .8), 1.0)
    bed.add(0, drone(hz(-4.6), sec, 50, 150, .5), .5)            # beats against the first one, slowly
    for i, s in enumerate([24, 23, 25, 18]):
        x = strings(hz(s), 7, 1200, 7, 4.5, .1)                    # played backwards: it swells, and stops dead
        bed.add(i * 12, x, .5, .5 if i % 2 else -.5)
    for b, d, s in TUNE:
        v = felt_piano(hz(36 + s), 4)[::-1].copy()                # the tune, backwards
        bed.add(16 + (8 - b) * 2 - 4, v, .16, -.3)
    bed.verb(5, .5, 1800)
    out("blind_bed", bed.x, -25, 3)
    # A hundred and twenty now: the heart in the bed is the slow half of it.
    A = [("0" + REST, "x x x . . . x x x . . . x x . x"), ("0 - - - - - - - b1 - - - - - - -", "x x x . . . x x x1 . . . x1 x1 . x1"),
         ("0" + REST, "x x x . . . x x x . . . x x . x"), ("6 - - - - - - - s7 - - - - - - -", "x6 x6 x6 . . . x6 x6 x7 x7 x7 x7 x7 x7 x7 x7")]
    fight("blind", sec, A * 6, .125, low=-5, saucers=[(8, 31), (16, 43)], bar=2.0)


# ── Lights out: a music box in another room, and something breathing in step with it ──────────

def dark():
    sec = 48.0
    bed = Loop(sec)
    bed.add(0, drone(hz(-7), sec, 36, 130, .5), 1.0)
    bed.add(0, drone(hz(-6.7), sec, 36, 110, .3), .6)
    for i in range(6):                                          # in, and out
        x = filt(rng.standard_normal(int(3.4 * SR)), "bandpass", [180, 620]) * env(int(3.4 * SR), 1.5, 1.6)
        bed.add(i * 8 + 1, x, .07, -.5 if i % 2 else .5)
    for at, slow in ((6, 1.5), (30, 1.9)):                      # it is winding down
        for b, d, s in TUNE:
            bed.add(at + b * slow, musicbox(hz(48 + s) * (1 - .004 * b), 2.6), .13, .55 - .1 * b)
    bed.add(26, strings(hz(41), 6, 2600, 6, 5, .1), .12, -.4)
    bed.verb(5.5, .55, 1700)
    out("dark_bed", bed.x, -27, 3)
    # Fewer blows than anywhere, and longer ones. Long enough between them to hear what is behind you.
    A = [("0" + REST, "o0 - - - - - - - . . . . x x x x"), ("0" + REST, "o0 - - - - - - - . . x x . . x x"),
         ("b1" + REST, "o1 - - - - - - - . . . . x1 x1 x1 x1"), ("6 - - - - - - - s3 - - - - - - -", "o6 - - - . . x6 x6 x3 x3 x3 x3 x3 x3 x3 x3")]
    fight("dark", sec, A * 6, .125, low=-7, saucers=[(8, 29)], bar=2.0)


# ── Alone, on a piano, in a locked room ──────────────────────────────────────

def title():
    beat = 60 / 62
    sec = 16 * 4 * beat
    x = Loop(sec)
    x.add(0, drone(hz(0), sec, 60, 240, .6), .7)
    for i, s in enumerate([24, 20, 25, 23]):
        x.add(i * 16 * beat, strings(hz(s), 13 * beat, 1100, 7, 4, 4), .35)
        x.add(i * 16 * beat, strings(hz(s + 7), 13 * beat, 1100, 5, 5, 4), .2)
    for rep, (root, oct_) in enumerate([(24, 0), (24, 12), (24, 0), (24, 12)]):
        at = (rep * 16 + 2) * beat
        for b, d, s in TUNE:
            x.add(at + b * beat * 1.5, felt_piano(hz(root + 12 + s), 5, .8), .8, .1)
            if rep in (1, 3):
                x.add(at + b * beat * 1.5, musicbox(hz(root + 24 + s), 3), .13, -.4)
        for b, n in [(0, 0), (4, -4), (8, 1)]:
            x.add(at + b * beat * 1.5, felt_piano(hz(root - 12 + n), 7, .7), .7, -.2)
    x.verb(4.0, .45, 2800)
    out("title", x.x, -20, 4)


# The tune once more, slowly, and this time all of it.
def ending():
    sec = 46.0
    beat = 60 / 54
    x = Loop(sec + 8)
    for i, (n, l) in enumerate([(12, 8), (8, 8), (13, 6), (11, 4)]):
        at = 1 + sum([8, 8, 6, 4][:i]) * beat
        x.add(at, strings(hz(n + 12), l * beat, 1500, 8, 2, 2.5), .35)
        x.add(at, strings(hz(n + 19), l * beat, 1500, 6, 2.5, 2.5), .22)
    for rep, at in enumerate([1.0, 1 + 13 * beat]):
        for b, d, s in TUNE:
            x.add(at + b * beat * 1.5, felt_piano(hz(36 + s), 6, .75), .85)
            if rep:
                x.add(at + b * beat * 1.5, voices(hz(36 + s), d * beat * 1.5, "oo", 8, .3, .8), .35)
    home = 1 + 13 * beat + 7 * beat * 1.5                       # the note
    x.add(home, felt_piano(hz(36), 9, .9), 1.1)
    for n, g in [(0, .9), (12, .8), (19, .5), (24, .5), (28, .5), (31, .4)]:
        x.add(home, strings(hz(n + (12 if n < 12 else 0)), 7, 2600, 9, 1.2, 5), g * .55)
        x.add(home, voices(hz(n + 12), 7, "ah", 9, 1.6, 5), g * .3)
    for i, n in enumerate([24, 28, 31, 36, 40, 43, 48]):
        x.add(home + 1.2 + i * .45, bell(hz(n + 12), 5, .3), .12, -.6 + i * .2)
    x.verb(4.8, .45, 3800)
    y = level(x.x, -19)
    y[:, -SR * 4:] *= np.linspace(1, 0, SR * 4) ** 2
    y[:, : SR // 20] *= np.linspace(0, 1, SR // 20)
    write(os.path.join(OUT, "ending.ogg"), y, 5)
    print("the note falls at %.2f s" % home)


# The last blow of a fight, left to ring. In C; the game tunes it to whatever was playing.
def won():
    sec = 6.0
    kit = engine.Kit(sec, .1)
    kit.foot(0, 1.1, False)
    kit.hit(kit.s, 0, 1.2)
    kit.crash_(0, 1.2)
    notes = [(0.0, -4, 4.6, "c")]
    engine.M._note = engine.held
    ring = engine.scoop(engine.M.guitars(sec, notes, .8, 1.0, 170).x) * .7 + engine.bass(sec, notes) * .6
    n = ring.shape[1]
    ring *= np.clip(1 - np.arange(n) / SR / 5.2, 0, 1) ** .8
    x = level((ring + kit.done())[:, : int(5.6 * SR)], -14)
    x[:, -SR // 2:] *= np.linspace(1, 0, SR // 2)
    write(os.path.join(OUT, "won.ogg"), x, 5)


# ── The other side ───────────────────────────────────────────────────────────

def under():
    """Only heard with the eyes shut, and as long as the afterimage lasts: a very long way down. The
    saucer is a whale here, and the tune goes backwards, so the note it lacks is the first."""
    sec = 40.0
    x = Loop(sec)
    x.add(0, drone(hz(-4), sec, 60, 170, .8), .9)
    x.add(0, drone(hz(-3.6), sec, 50, 130, .5), .5)
    t = t_axis(sec)
    swell = .5 + .5 * np.sin(2 * np.pi * 5 / sec * t) * np.sin(2 * np.pi * 2 / sec * t)
    water = np.stack([filt(rng.standard_normal(t.size), "bandpass", [90, 420]) for _ in (0, 1)]) * swell
    x.add(0, water, .16)
    whale = engine.saucer(24.0, [(6.0, 32)], .5, 5.0)         # and then at half the speed
    slow = np.stack([np.interp(np.arange(int(sec * SR)) * .6, np.arange(c.size), c) for c in whale])
    x.add(0, filt(slow, "lowpass", 900, 2), 1.1)
    for b, d, s in TUNE:
        v = felt_piano(hz(20 + s), 5)[::-1].copy()
        x.add(8 + (8 - b) * 3, v, .5, .5 * np.sin(b))
    for _ in range(26):                                       # what comes out of a mouth
        f0, n = rng.uniform(260, 700), int(rng.uniform(.05, .13) * SR)
        q = np.arange(n) / SR
        x.add(rng.uniform(0, sec), np.sin(2 * np.pi * (f0 * q + f0 * 5 * q * q)) * np.sin(np.pi * np.arange(n) / n) ** 2, rng.uniform(.02, .07), rng.uniform(-.8, .8))
    x.verb(6.0, .6, 1100, .03, 40)
    x.run(lambda c: filt(c, "lowpass", 1500, 2))
    out("under", x.x, -20, 4)


if __name__ == "__main__":
    for name in sys.argv[1:] or ["hell", "forge", "boss", "heaven", "guest", "blind", "dark", "title", "ending", "won", "under"]:
        rng.bit_generator.state = np.random.default_rng(9).bit_generator.state
        globals()[name]()
