"""The score of The One Who Left. Writes assets/music/*.ogg.
    python tools/audio/score.py [hell forge boss heaven guest title ending blind dark]
    (one process for each name at the same time is a lot faster)

ONE SHORT. Everything here is made from one tune, and the tune has a hole in it: its last note, the
one every ear waits for, is never played. They count the prisoners every night and the count comes
out one short; so does the music. It is played once, in the ending.

Each fight set is four stems of exactly the same length, heard together (music/music_manager.gd):
bed (always), rhythm, riff and rage come in as the fight gets worse. The bed is dread; the other three
are a metal band (metal.py), and its riffs are made of the notes of the tune as well: 0 1 0 7 6 3 1.
"""
import sys
import os
import numpy as np
from synth import *
import metal as m

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "music")
# beat, length, semitones over the root. Beat 7 is where the root should come back.
TUNE = [(0, 1.5, 0), (1.5, .5, 1), (2, 1, 0), (3, 1, 7), (4, 1.5, 6), (5.5, .5, 3), (6, 1, 1)]
MISSING = (7, 2, 0)


def out(name, x, db, q=4):
    write(os.path.join(OUT, name + ".ogg"), level(x, db), q)


def tune(loop, at, beat, play, root, stretch=1.0, gain=1.0, pan=0.0):
    for b, d, s in TUNE:
        loop.add(at + b * beat * stretch, play(hz(root + s), d * beat * stretch), gain, pan)


def band(name, sec, bars, step, drums, dbs=(-16.5, -16.0), gain=26.0):
    """Riff and rhythm stems from the same page. drums(kit, notes) plays the kit."""
    notes = m.read(bars, step)
    kit = m.Kit(sec, step)
    drums(kit, notes)
    out(name + "_rhythm", kit.done().x, dbs[0], 5)
    ri = m.guitars(sec, notes, gain)
    ri.x *= .8
    ri.mix(m.low_end(sec, notes), .62)
    m.duck(ri, kit.kicks)
    ri.verb(.5, .06, 4500, .012, 300)
    out(name + "_riff", ri.x, dbs[1], 5)
    return notes, kit


def melody(at, beat, root, stretch=2.0):
    return [(at + b * beat * stretch, root + s, d * beat * stretch * .97) for b, d, s in TUNE]


# ── Hell: 132, low E, everything rusted ──────────────────────────────────────

def hell():
    beat = 60 / 132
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
    tune(bed, 12 * bar, beat, lambda f, d: bell(f, 5.0, .4), 24, 2.0, .22, -.3)
    tune(bed, 28 * bar, beat, lambda f, d: bell(f, 5.0, .4), 24, 1.0, .22, .3)
    tune(bed, 40 * bar, beat, lambda f, d: bell(f, 5.0, .4), 24, 2.0, .22, .3)
    bed.verb(4.5, .5, 2200)
    out("hell_bed", bed.x, -24, 3)

    A = ["x . x x . x 1 - x x . x 6 - 3 1", "x . x x . x 1 - x x . x 7 - - 6",
         "x . x x . x 1 - x x . x 6 - 3 1", "x . x x . x 1 - x x . x h12 - - -"]
    A2 = A[:3] + ["x x . x x . 3 - 6 - 7 - s13 - - -"]
    B = ["0 - - - . . x x 1 - - - . x x .", "0 - - - . . x x 6 - - 3 - - 1 -",               # half the speed, twice the weight
         "0 - - - . . x x 1 - - - . x x .", "0 - - . 7 - - . 6 - - . s3 - - -"]
    C = ["t0 t0 t0 t0 t0 t0 1 - t0 t0 t0 t0 t0 t0 0 -", "t0 t0 t0 t0 7 - - - 6 - - - 3 - 1 -"]
    D = ["0 - . x . . x . . x . . 1 - . .", "0 - . x . . x . . x . . h12 - - -",
         "0 - . x . . x . . x . . 6 - . .", "x . x . x x . x x . x x 3 - 1 -"]
    song = A + A2 + A + A2 + B + B + C * 4 + A + A2 + D + D

    def drums(kit, notes):
        kit.feet(m.hits([n for n in notes if n[3] != "t"]))
        for b in range(bars):
            at, part = b * bar, b // 8
            if part == 2:
                kit.bar(at, (8,), "china", 4, b % 4 == 0)
            elif part == 3:                                 # two feet, and the snare on every beat
                kit.feet([at + x * six for x in range(0, 16, 2 if b % 4 < 2 else 1)], .85)
                kit.bar(at, (2, 6, 10, 14) if b % 4 < 2 else (4, 12), "open", 4, b % 4 == 0)
            elif part == 5:
                kit.bar(at, (8,), "hat", 4, b % 4 == 0, (12,))
            else:
                kit.bar(at, (4, 12), "hat", 2, b % 4 == 0, (14,) if b % 4 == 3 else ())
            if b % 8 == 7:
                kit.fill(at + 8 * six, 8)
    band("hell", sec, [(t, 0) for t in song], six, drums)

    pulses = [(i * six, [0, 0, 0, 12, 0, 0, 1, 0][i % 8], six * .7) for i in range(bars * 16) if i // 128 != 2 or i % 16 < 6]
    ra = m.machine(sec, pulses, 6)
    ra.x *= .8
    line = []
    for start in (0, 4, 8, 12, 24, 28, 32, 36):
        line += melody(start * bar, beat, 36 if start < 24 else 48)
    ra.mix(m.solo(sec, line, echo=beat * .75, pan=.15), 1.2)
    for b in (*range(16, 24), *range(40, 48)):               # when the riff halves, a crowd comes in on top
        ra.add(b * bar, m.shout(24 + [0, 1, 0, 6][b % 4], bar * .4), .5)
        ra.add(b * bar + 8 * six, m.shout(24 + [1, 3, 7, 3][b % 4], bar * .3), .4)
    ra.verb(1.3, .16, 5000, .02, 300)
    out("hell_rage", ra.x, -17)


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

    # Everything in threes and fives against a drummer who counts to four.
    A = ["x . . x . . x . . x . . 1 - x x", ". x . . x . . x . . 6 - - 3 - 1",
         "x . . x . . x . . x . . 1 - x x", ". x . . x . . x h12 - - - s7 - - -"]
    B = ["x x x . x x x . x x x . 1 - 3 -", "x x x . x x x . 6 - - . 7 - - .",
         "x x x . x x x . x x x . 1 - 3 -", "x x x . 7 - 6 - 3 - 1 - . . x x"]
    C = ["0 - - - - - - . . . . . x x x x", "1 - - - - - - . . . . . x x x x",
         "0 - - - - - - . . . . . x x x x", "6 - - - - . 3 - - - - . 1 - - -"]
    song = A * 4 + B * 2 + C * 2 + B * 2

    def drums(kit, notes):
        kit.feet(m.hits(notes))
        for b in range(bars):
            at, part = b * bar, b // 8
            if part == 3:
                kit.bar(at, (8,), "china", 4, True)
            elif part in (2, 4):
                kit.bar(at, (4, 12), "open", 4, b % 4 == 0, (14,) if b % 2 else ())
            else:
                kit.bar(at, (8,), "hat", 2, b % 4 == 0, (12,) if b % 4 == 1 else ())
            if b % 8 == 7:
                kit.fill(at + 10 * six, 6, 140)
            kit.lp.add(at + 4 * six, clang(410, .6), .16, -.6)
    band("forge", sec, [(t, -1) for t in song], six, drums, gain=30.0)

    ra = m.machine(sec, [(i * six, -1 + [0, 0, 12, 0, 0, 12][i % 6], six * .6) for i in range(bars * 16)], 5, 160, 3200, 7.0, 7)
    ra.mix(m.solo(sec, [n for s, r in ((0, 35), (4, 35), (8, 35), (12, 47), (16, 35), (20, 47), (32, 35), (36, 47)) for n in melody(s * bar, beat, r)],
                  echo=beat * .75, pan=-.15), 1.1)
    for b in range(bars):
        if b // 8 in (1, 3, 4):
            ra.add(b * bar, m.shout(23 + [0, 1, 0, 6][b % 4], bar * .35), .5)
    ra.verb(1.2, .15, 5000, .02, 300)
    out("forge_rage", ra.x, -17)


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

    roots = [0, 0, 1, 1, 0, 0, 6, 3]
    R = ["x x x 3 - x x 6 - x x 7 - 6 3 1", "x x x 3 - x x 6 - x x 1 - - - -",
         "x x x 3 - x x 6 - x x 7 - 6 3 1", "x x x 3 - x x 6 - x x h12 - - - -"]
    T = ["t0 t0 t0 t0 t0 t0 t0 t0 t1 t1 t1 t1 t0 t0 t0 t0", "t7 t7 t7 t7 t6 t6 t6 t6 t3 t3 t3 t3 1 - - -"]
    F = "0 - - . 1 - - . 3 - - . s6 - - -"
    song = R + R[:3] + [F] + T * 3 + [T[0], F] + R + R[:3] + [F] + T * 3 + [T[0], F]

    def drums(kit, notes):
        kit.feet([a for a, _, _, k in notes if k in "xcs"])
        for b in range(bars):
            at = b * bar
            if b % 8 == 7:
                kit.bar(at, (4, 12), "china", 4, True)
                kit.fill(at + 8 * six, 8, 190)
            elif b // 8 in (1, 3):                          # a blast: hands and feet by turns
                kit.feet([at + x * six for x in range(0, 16, 1 if b // 8 == 3 else 2)], .85)
                kit.bar(at, (2, 6, 10, 14), "open", 2, b % 4 == 0)
            else:
                kit.bar(at, (4, 12), "hat", 2, b % 4 == 0, (12,) if b % 2 else ())
    band("boss", sec, [(t, roots[b // 4]) for b, t in enumerate(song)], six, drums, (-16.0, -15.5), 30.0)

    pulses = [(i * six, roots[i // 64] + (12 if i % 8 == 6 else 0), six * .65) for i in range(bars * 16)]
    ra = m.machine(sec, pulses, 4, 180, 3600, 6.0, 4)
    for i in (0, 1):                                         # two of them, and they do not like each other
        line = []
        for start, root in ((0, 36), (4, 36), (8, 37), (16, 48), (20, 36), (24, 42)):
            line += melody(start * bar, beat, root + i * (12 if start % 8 else 7))
        ra.mix(m.solo(sec, line, echo=beat * .75, pan=-.4 + .8 * i), .8)
    for b in range(bars):
        ra.add(b * bar, m.shout(24 + roots[b // 4], bar * .4), .5)
        if b % 2:
            ra.add(b * bar + 12 * six, m.shout(25 + roots[b // 4], bar * .2), .5)
    ra.verb(1.3, .16, 5000, .02, 300)
    out("boss_rage", ra.x, -16.5)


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
    low = [0, 1, -2, 0, 6, -1]
    P = ["0 - - . x x 0 - - . x x 1 - 0 -", "0 - - . x x 0 - - . 7 - 6 - 3 -",
         "0 - - . x x 0 - - . x x 1 - 0 -", "0 - - - - - - . x x x x x x x x"]

    def drums(kit, notes):
        kit.feet(m.hits(notes))
        for b in range(bars):
            at = b * bar
            kit.bar(at, (4, 12), "open", 4, b % 2 == 0, (8,) if b % 4 == 3 else ())
            for x, g in [(3, .55), (6, .6), (14, .6), (15, .7)]:
                kit.lp.add(at + x * six, tom(62 if x < 8 else 78, 1.0), g, -.3 if x < 8 else .3)
            if b % 4 == 0:
                kit.lp.add(at, bell(hz(12), 5, 1.2), .6)
            if b // 4 in (2, 5):                             # the last chords of each half do not rest
                kit.feet([at + x * six for x in range(16)], .7)
            if b % 4 == 3:
                kit.fill(at + 8 * six, 8, 150)
    band("heaven", sec, [(P[b % 4], low[b // 4]) for b in range(bars)], six, drums, (-17, -16.5))

    ra = Loop(sec)
    for i, c in enumerate(chords):                           # the organ has started to grind its teeth
        for b in range(4):
            for x in range(8):
                n = c[0] + [0, 12, 0, 7, 0, 12, 1, 7][x]
                y = organ(hz(n + 12), beat * .4, .01, .08)
                ra.add((i * 4 + b) * bar + x * beat / 2, np.stack([drive(y[0], 4), drive(y[1], 4)]), .22, -.3 + .08 * x)
    line = []
    for start, root in ((0, 36), (4, 37), (8, 34), (12, 36), (16, 42), (20, 35)):
        tune(ra, start * bar, beat, lambda f, d: voices(f, d, "ah", 12, .06, .4), root, 2.0, .9)
        tune(ra, start * bar, beat, lambda f, d: strings(f * 2, d, 5200, 7, .03, .2, 6.4), root, 2.0, .6, .2)
        line += melody(start * bar, beat, root)
        ra.add(start * bar, m.shout(root - 12, bar * .8), .5)
    ra.mix(m.solo(sec, line, echo=beat * .75, pan=.1), 1.0)
    ra.verb(2.4, .26, 5000, .02, 250)
    out("heaven_rage", ra.x, -17)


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
    W = ["0 - . x x . 1 - . x x .", "0 - . x x . 7 - 6 - 3 -", "0 - . x x . 1 - . x x .", "0 - - - x x x x 6 - 1 -"]

    def drums(kit, notes):                                    # one, two, three, on somebody's head
        kit.feet(m.hits(notes))
        for b in range(bars):
            at = b * bar
            for x in (4, 8):
                kit.hit(kit.s, at + x * six, .85)
            for x in range(0, 12, 2):
                kit.hit(kit.h, at + x * six, .28 if x % 4 == 0 else .18, .35)
            if b % 4 == 0:
                kit.hit(kit.c, at, .4, -.4)
            if b % 4 == 3:
                kit.fill(at + 6 * six, 6, 150)
            kit.lp.add(at + 4 * six, clang(900, .25), .12, .5)
    band("guest", sec, [(W[b % 4], roots[b % 16]) for b in range(bars)], six, drums, (-17, -16.5))

    ra = Loop(sec)
    line = []
    for b in range(bars):
        r = roots[b % 16]
        for i, n in enumerate(box[b % 16]):                  # the music box, played by the guitar
            if n is not None:
                ra.add(b * bar + i * beat, strings(hz(n + 24), beat * .95, 5200, 6, .02, .15, 8), .5, .2)
                line.append((b * bar + i * beat, n + 24, beat * .95))
        for i, n in enumerate([0, 7, 12, 7, 6, 7]):          # cellos sawing in circles
            ra.add(b * bar + i * beat / 2, strings(hz(12 + r + n), beat * .42, 2600, 5, .012, .08), .6, -.25)
        if b % 2 == 0:
            ra.add(b * bar, m.shout(24 + r, bar * .6), .5)
    ra.mix(m.solo(sec, line, echo=beat, pan=.1), .9)
    ra.verb(1.6, .22, 4800, .02, 250)
    out("guest_rage", ra.x, -17)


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
    # Sixty beats a minute, tuned down to where the notes come apart.
    D = ["0 - - - - - - - - - . . x . x .", "1 - - - - - - - 0 - - - - - . .",
         "0 - - - - - - - - - . . x . x .", "6 - - - - . 7 - - - 6 - s3 - - -"]

    def drums(kit, notes):
        kit.feet(m.hits(notes))
        for b in range(12):
            at = b * 4.0
            for i in range(4):                               # the heart does not stop for the band
                for d, g in ((0, .55), (.28, .38)):
                    kit.lp.add(at + i + d, kick(.1, .5), g)
            kit.bar(at, (8,), "open", 4, True, (12,) if b % 2 else ())
            if b % 4 == 3:
                kit.fill(at + 12 / 4, 4, 110)
    band("blind", sec, [(D[b % 4], -5) for b in range(12)], .25, drums, (-17.5, -17), 34.0)

    ra = m.machine(sec, [(i * .25, -5 + (12 if i % 7 == 6 else 0), .16) for i in range(192)], 3, 110, 1900, 8.0, 8)
    ra.x *= .7
    for start in (0, 16, 32):
        tune(ra, start, 1.0, lambda f, d: voices(f, d, "ah", 12, .05, .5), 31, 2.0, .8)
        for i in range(4):
            ra.add(start + i * 4, m.shout(19 + [0, 1, 0, 6][i], 1.6), .6)
    ra.mix(m.solo(sec, [n for s in (0, 16, 32) for n in melody(s, 1.0, 31)], echo=.75, pan=.2), .9)
    ra.verb(2.2, .24, 3800, .02, 200)
    out("blind_rage", ra.x, -17.5)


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
    # The slowest one. Long enough between the blows to hear what is behind you.
    D = ["0 - - - - - - . . . . . . . . .", "0 - - - - - - . . . x x 1 - - .",
         "0 - - - - - - . . . . . . . . .", "6 - - - 7 - - - 3 - - - s1 - - -"]

    def drums(kit, notes):
        kit.feet(m.hits(notes))
        for b in range(12):
            at = b * 4.0
            for half in (0, 2):                              # a heart, and one that is not yours half a beat behind
                for d, g in ((0, .7), (.3, .45), (.92, .32), (1.2, .22)):
                    kit.lp.add(at + half + d, kick(.12, .5), g, 0 if d < .9 else .5)
            kit.bar(at, (8,), "china", 8, True)
            kit.lp.add(at + 3.5, clang(96, 2.0, .4), .2, -.6)
            if b % 4 == 3:
                kit.fill(at + 3, 4, 100)
    band("dark", sec, [(D[b % 4], -7) for b in range(12)], .25, drums, (-18, -17), 38.0)

    ra = m.machine(sec, [(b * 4 + x * .25, -7, .14) for b in range(12) for x in (7, 8, 10, 11, 13, 14, 15)], 4, 100, 2400, 9.0, 9)
    ra.x *= .8
    for start in (0, 16, 32):
        tune(ra, start, 1.0, lambda f, d: voices(f, d, "ah", 10, .03, .4), 29, 2.0, .8, .3)
        tune(ra, start, 1.0, lambda f, d: musicbox(f, 1.6), 53, 2.0, .35)
        for i in range(4):
            ra.add(start + i * 4, m.shout(17 + [0, 0, 0, 6][i], 1.4), .6)
    ra.mix(m.solo(sec, [n for s in (0, 16, 32) for n in melody(s, 1.0, 41)], echo=.75, pan=-.2), .9)
    ra.verb(2.2, .26, 3900, .02, 200)
    out("dark_rage", ra.x, -17.5)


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


if __name__ == "__main__":
    for name in sys.argv[1:] or ["hell", "forge", "boss", "heaven", "guest", "blind", "dark", "title", "ending"]:
        rng.bit_generator.state = np.random.default_rng(9).bit_generator.state
        globals()[name]()
