"""The score of The One Who Left. Writes assets/music/*.ogg.
    python tools/audio/score.py [hell boss heaven guest title ending blind dark]

ONE SHORT. Everything here is made from one tune, and the tune has a hole in it: its last note, the
one every ear waits for, is never played. They count the prisoners every night and the count comes
out one short; so does the music. It is played once, in the ending.

Each fight set is four stems of exactly the same length, heard together (music/music_manager.gd):
bed (always), rhythm, riff and rage fade in as the fight gets worse.
"""
import sys
import os
import numpy as np
from synth import *

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "music")
# beat, length, semitones over the root. Beat 7 is where the root should come back.
TUNE = [(0, 1.5, 0), (1.5, .5, 1), (2, 1, 0), (3, 1, 7), (4, 1.5, 6), (5.5, .5, 3), (6, 1, 1)]
MISSING = (7, 2, 0)


def out(name, x, db, q=4):
    write(os.path.join(OUT, name + ".ogg"), level(x, db), q)


def tune(loop, at, beat, play, root, stretch=1.0, gain=1.0, pan=0.0):
    for b, d, s in TUNE:
        loop.add(at + b * beat * stretch, play(hz(root + s), d * beat * stretch), gain, pan)


# ── Hell: 132, low E, everything rusted ──────────────────────────────────────

def hell():
    beat = 60 / 132
    bar = beat * 4
    six = beat / 4
    bars = 32
    sec = bars * bar

    bed = Loop(sec)
    bed.add(0, drone(hz(0), sec, 90, 420), 1.0)
    bed.add(0, drone(hz(7), sec, 70, 260, .7), .35)
    for i, (s, l) in enumerate([(24, 8), (25, 8), (22, 8), (18, 8)]):           # four long breaths of strings
        bed.add(i * 8 * bar, strings(hz(s), l * bar * .8, 900, 6, 3.0, 4.0), .35)
        bed.add(i * 8 * bar + bar, voices(hz(s + 7), l * bar * .6, "oo", 6, 3.0, 4.0), .22)
    for b in (3, 11, 19, 27):
        bed.add(b * bar, clang(rng.uniform(140, 260), 3.0, .3), .22, rng.uniform(-.8, .8))
    tune(bed, 12 * bar, beat, lambda f, d: bell(f, 5.0, .4), 24, 2.0, .22, -.3)
    tune(bed, 28 * bar - bar * 0, beat, lambda f, d: bell(f, 5.0, .4), 24, 1.0, .22, .3)
    bed.verb(4.5, .5, 2200)
    out("hell_bed", bed.x, -24, 3)

    rh = Loop(sec)
    k, s, h = kick(), snare(), hat()
    for b in range(bars):
        at = b * bar
        part = b // 8
        if part == 2:                                       # the floor drops to half time
            ks, ss = [0, 3, 6, 10], [8]
        elif b % 4 == 3:
            ks, ss = [0, 2, 3, 6, 8, 10, 11], [4, 12, 14]
        else:
            ks, ss = [0, 3, 6, 8, 11], [4, 12]
        for x in ks:
            rh.add(at + x * six, k, .95 if x % 4 == 0 else .8)
        for x in ss:
            rh.add(at + x * six, s, .75)
        for x in range(0, 16, 2):
            rh.add(at + x * six, h, .20 if x % 4 else .3, .35)
        if b % 2 == 0:
            rh.add(at + 14 * six, clang(330, .9), .28, -.5)
        rh.add(at + 7 * six, clang(520, .35), .14, .6)
        if b % 8 == 7:
            for i, x in enumerate(range(8, 16)):
                rh.add(at + x * six, tom(150 - i * 11), .6, .6 - i * .16)
        if b % 8 == 0:
            rh.add(at, crash(), .3, -.2)
    rh.verb(.9, .16, 5000, .004, 250)
    out("hell_rhythm", rh.x, -17.5)

    # sixteenth, semitones over low E, how long it rings (0 = muted)
    A = [(0, 0, 0), (2, 0, 0), (3, 0, 0), (4, 1, 2), (6, 0, 0), (7, 0, 0), (8, 0, 0), (10, 6, 2), (12, 3, 2), (14, 1, 2)]
    A2 = [(0, 0, 0), (2, 0, 0), (3, 0, 0), (4, 1, 2), (6, 0, 0), (7, 0, 0), (8, 0, 0), (10, 7, 3), (13, 6, 3)]
    B = [(0, 0, 6), (6, 0, 0), (7, 0, 0), (8, 1, 4), (12, 0, 0), (13, 0, 0), (14, -2, 2)]
    B2 = [(0, 0, 6), (6, 0, 0), (7, 0, 0), (8, 6, 4), (12, 3, 2), (14, 1, 2)]
    ri = Loop(sec)
    for b in range(bars):
        pat = [A, A, A, A2, A, A, A, A2][b % 8] if b // 8 != 2 else [B, B, B, B2][b % 4]
        for i, (x, n, ring) in enumerate(pat):
            nxt = pat[i + 1][0] if i + 1 < len(pat) else 16
            d = (nxt - x) * six if ring else min((nxt - x) * six, .13)
            ri.add(b * bar + x * six, chug(hz(n), d + .02, ring == 0), 1.0 if ring else .85)
            ri.add(b * bar + x * six, bass(hz(n), d, 2.8, ring == 0), .75)
    ri.verb(.7, .1, 4000, .01, 300)
    out("hell_riff", ri.x, -17.5)

    ra = Loop(sec)
    for b in range(bars):
        at = b * bar
        for x in range(16):                                  # two feet, no rest
            if b // 8 != 2 or x % 4 in (0, 1):
                ra.add(at + x * six, kick(.8, .16), .34)
        ra.add(at, strings(hz(36 + [0, 1, 0, 3][b % 4]), bar * .95, 4200, 6, .02, .1, 132 / 60 * 4), .5)
        ra.add(at, strings(hz(43 + [0, -1, 0, 1][b % 4]), bar * .95, 4200, 6, .02, .1, 132 / 60 * 4), .4)
    for start in (0, 4, 8, 12, 24, 28):
        prev = [None]

        def play(f, d):
            v = lead(f, d * .96, prev[0])
            prev[0] = f
            return v
        tune(ra, start * bar, beat, play, 36, 2.0, .9, .15)
    for start in (16, 20):
        tune(ra, start * bar, beat, lambda f, d: voices(f, d, "ah", 9, .05, .3), 24, 2.0, 1.1)
    ra.verb(1.6, .25, 4500, .02, 300)
    out("hell_rage", ra.x, -18)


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

    rh = Loop(sec)
    k, s, h = kick(1.3, .3), snare(.3, 200), hat(.04)
    for b in range(bars):
        at = b * bar
        fast = b // 8 in (1, 3)
        for x in ([0, 2, 4, 6, 8, 10, 12, 14] if fast else [0, 1, 3, 6, 8, 9, 11, 14]):
            rh.add(at + x * six, k, .85)
        for x in ([2, 6, 10, 14] if fast else [4, 12]):
            rh.add(at + x * six, s, .62 if fast else .8)
        for x in range(0, 16, 2):
            rh.add(at + x * six, h, .24, .3)
        if b % 4 == 0:
            rh.add(at, crash(2.0), .32, .25)
        rh.add(at + 12 * six, clang(250, 1.0), .3, -.6)
        if b % 8 == 7:
            for i in range(8):
                rh.add(at + (8 + i) * six, tom(170 - i * 13), .6, .7 - i * .2)
    rh.verb(.8, .14, 5000, .004, 250)
    out("boss_rhythm", rh.x, -16.5)

    R = [(0, 0, 0), (1, 0, 0), (2, 0, 0), (3, 3, 2), (5, 0, 0), (6, 0, 0), (7, 6, 2), (9, 0, 0), (10, 0, 0), (11, 7, 2), (13, 6, 1), (14, 3, 1), (15, 1, 1)]
    R2 = [(0, 0, 0), (1, 0, 0), (2, 0, 0), (3, 3, 2), (5, 0, 0), (6, 0, 0), (7, 6, 2), (9, 0, 0), (10, 0, 0), (11, 1, 5)]
    F = [(0, 0, 4), (4, 1, 4), (8, 3, 4), (12, 6, 4)]
    ri = Loop(sec)
    for b in range(bars):
        shift = [0, 0, 1, 1, 0, 0, 6, 3][b // 4]
        pat = F if b % 8 == 7 else (R if b % 2 == 0 else R2)
        for i, (x, n, ring) in enumerate(pat):
            nxt = pat[i + 1][0] if i + 1 < len(pat) else 16
            d = (nxt - x) * six if ring else min((nxt - x) * six, .11)
            ri.add(b * bar + x * six, chug(hz(n + shift), d + .02, ring == 0, 11), 1.0 if ring else .85)
            ri.add(b * bar + x * six, bass(hz(n + shift), d, 3.2, ring == 0), .75)
    ri.verb(.6, .09, 4000, .01, 300)
    out("boss_riff", ri.x, -16.5)

    ra = Loop(sec)
    for start, root in ((0, 36), (4, 36), (8, 37), (16, 36), (20, 36), (24, 42)):
        prev = [None]

        def play(f, d):
            v = lead(f, d * .95, prev[0], 7)
            prev[0] = f
            return v
        tune(ra, start * bar, beat, play, root, 2.0, .8, -.2)
        tune(ra, start * bar, beat, lambda f, d: voices(f, d, "ah", 10, .04, .25), root - 12, 2.0, 1.0)
    for b in range(bars):
        for x in range(0, 16):
            ra.add(b * bar + x * six, hat(.03), .16, -.3 if x % 2 else .3)
        ra.add(b * bar, organ(hz(24 + [0, 0, 1, 1, 0, 0, 6, 3][b // 4]), bar * .9), .4)
    ra.verb(1.8, .26, 4500, .02, 300)
    out("boss_rage", ra.x, -17.5)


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

    rh = Loop(sec)
    for b in range(bars):
        at = b * bar
        for x, g in [(0, 1), (.75, .55), (1.5, .7), (2, .9), (3, .6), (3.5, .7), (3.75, .7)]:
            rh.add(at + x * beat, tom(62 if x in (0, 2) else 78, 1.1), g)
        rh.add(at, kick(.5, .5), .9)
        rh.add(at + 2 * beat, kick(.5, .5), .7)
        for x in (1, 3):
            rh.add(at + x * beat, snare(.22, 160), .4)
            rh.add(at + x * beat, clang(760, 1.2, .5), .16, .5)
        for x in range(8):
            rh.add(at + x * beat / 2, hat(.03), .12, -.4)
        if b % 4 == 0:
            rh.add(at, crash(3.5), .4)
            rh.add(at, bell(hz(12), 5, 1.2), .7)
        if b % 4 == 3:
            for i in range(8):
                rh.add(at + (2 + i / 4) * beat, tom(64 + i * 5), .3 + i * .08, -.6 + i * .15)
    rh.verb(2.2, .28, 4200, .015, 200)
    out("heaven_rhythm", rh.x, -18)

    ri = Loop(sec)
    for i, c in enumerate(chords):
        for b in range(4):
            at = (i * 4 + b) * bar
            for x in range(8):                                # an organ that has started to grind its teeth
                n = c[0] + [0, 12, 0, 7, 0, 12, 1, 7][x]
                ri.add(at + x * beat / 2, organ(hz(n + 12), beat * .4, .01, .08), .7, -.3 + .08 * x)
                ri.add(at + x * beat / 2, bass(hz(c[0]), beat * .42, 2.6, True), .9)
            if b % 2 == 0:
                ri.add(at, chug(hz(c[0]), 1.8 * bar, False, 6), .5)
    ri.verb(2.0, .22, 4000, .015, 250)
    out("heaven_riff", ri.x, -18.5)

    ra = Loop(sec)
    for start, root in ((0, 36), (4, 37), (8, 34), (12, 36), (16, 42), (20, 35)):
        tune(ra, start * bar, beat, lambda f, d: strings(f * 2, d, 5200, 7, .03, .2, 6.4), root, 2.0, 1.1, .2)
        tune(ra, start * bar, beat, lambda f, d: voices(f, d, "ah", 12, .06, .4), root, 2.0, 1.2)
        tune(ra, start * bar, beat, lambda f, d: organ(f / 2, d, .02, .2), root, 2.0, .7)
    for b in range(bars):
        for x in range(16):
            ra.add(b * bar + x * beat / 4, kick(.6, .16), .2 if x % 4 else .32)
    ra.verb(3.0, .32, 5000, .02, 250)
    out("heaven_rage", ra.x, -17.5)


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

    rh = Loop(sec)
    for b in range(bars):
        at = b * bar
        rh.add(at, kick(.7, .4), .95)
        for x in (1, 2):
            rh.add(at + x * beat, snare(.2, 210), .45)
            rh.add(at + x * beat, clang(900, .25), .12, .5)
        rh.add(at + 2.5 * beat, kick(.6, .25), .6)
        for x in range(6):
            rh.add(at + x * beat / 2, hat(.03), .16, .4)
        if b % 4 == 3:
            for i in range(4):
                rh.add(at + (2 + i / 4) * beat, tom(140 - i * 16), .6)
        if b % 8 == 0:
            rh.add(at, crash(2), .25)
    rh.verb(1.2, .2, 4500, .008, 250)
    out("guest_rhythm", rh.x, -19)

    ri = Loop(sec)
    for b in range(bars):
        r = roots[b % 16]
        for i, n in enumerate([0, 7, 12, 7, 6, 7]):          # cellos sawing in circles
            ri.add(b * bar + i * beat / 2, strings(hz(12 + r + n), beat * .42, 2600, 5, .012, .08), 1.0, -.25)
        ri.add(b * bar, bass(hz(r), beat * 1.2, 2.5), .9)
        ri.add(b * bar, chug(hz(r + 12), beat * .5, False, 5), .3)
    ri.verb(1.4, .2, 4000, .01, 250)
    out("guest_riff", ri.x, -18.5)

    ra = Loop(sec)
    for b in range(bars):
        r = roots[b % 16]
        for i, n in enumerate(box[b % 16]):
            if n is not None:
                ra.add(b * bar + i * beat, strings(hz(n + 24), beat * .95, 5200, 6, .02, .15, 8), .9, .2)
        if b % 2 == 0:
            ra.add(b * bar, voices(hz(24 + r + 7), 2 * bar * .9, "ah", 9, .1, .4), .7)
            ra.add(b * bar, voices(hz(24 + r + 13), 2 * bar * .9, "ah", 5, .8, .4), .3)
    ra.verb(2.0, .3, 4800, .02, 250)
    out("guest_rage", ra.x, -18)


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
    rh = Loop(sec)
    for b in range(int(sec / beat)):
        for d, g in ((0, 1), (.28, .7)):
            rh.add(b * beat + d, kick(.1, .5), g)
        if b % 4 == 2:
            rh.add(b * beat + .5, tom(55, 1.2), .6)
        for x in range(4):
            rh.add(b * beat + x / 4, hat(.02), .07, -.6 + (b * 4 + x) % 7 * .2)
    rh.verb(1.6, .3, 2400, .01, 60)
    out("blind_rhythm", rh.x, -19)
    ri = Loop(sec)
    for b in range(0, int(sec), 2):
        n = [-5, -5, -4, -5, -5, 1, -4, -5][(b // 2) % 8]
        ri.add(b, bass(hz(n + 12), 1.9, 4), .9)
        ri.add(b, chug(hz(n + 12), 1.9, False, 14), .5)
        ri.add(b + 1.5, chug(hz(n + 12), .12, True, 14), .6)
    ri.verb(1.8, .22, 2600, .01, 120)
    out("blind_riff", ri.x, -18.5)
    ra = Loop(sec)
    for start in (0, 16, 32):
        tune(ra, start, 1.0, lambda f, d: voices(f, d, "ah", 12, .05, .5), 31, 2.0, 1.0)
        tune(ra, start, 1.0, lambda f, d: strings(f * 2, d, 4800, 6, .02, .2, 12), 31, 2.0, .8)
    ra.verb(2.6, .3, 3800, .02, 200)
    out("blind_rage", ra.x, -18)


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
    rh = Loop(sec)
    for b in range(24):                                         # a heart, and one that is not yours half a beat behind
        t = b * 2.0
        for d, g in ((0, 1), (.3, .65), (.92, .4), (1.2, .28)):
            rh.add(t + d, kick(.12, .5), g, 0 if d < .9 else .5)
        if b % 3 == 2:
            rh.add(t + 1.5, clang(96, 2.0, .4), .16, -.6)
        for x in range(6):
            rh.add(t + x / 3, hat(.015), .05, .7 - x * .25)
    rh.verb(2.2, .35, 1900, .01, 50)
    out("dark_rhythm", rh.x, -20)
    ri = Loop(sec)
    for b in range(24):
        n = [-7, -7, -6, -7, -1, -7, -6, -4][b % 8]
        ri.add(b * 2, bass(hz(n + 12), 1.7, 5), .9)
        for d in (0, .66, 1.0, 1.33):
            ri.add(b * 2 + d, chug(hz(n + 12), .2, True, 13), .55, -.3 if d in (0, 1.0) else .3)
    ri.verb(1.6, .22, 2500, .01, 110)
    out("dark_riff", ri.x, -18.5)
    ra = Loop(sec)
    for start in (0, 16, 32):
        tune(ra, start, 1.0, lambda f, d: strings(f, d, 5200, 8, .01, .15, 14), 41, 2.0, .9, -.3)
        tune(ra, start, 1.0, lambda f, d: voices(f, d, "ah", 10, .03, .4), 29, 2.0, 1.0, .3)
        tune(ra, start, 1.0, lambda f, d: musicbox(f, 1.6), 53, 2.0, .35)
    ra.verb(2.4, .3, 3900, .02, 200)
    out("dark_rage", ra.x, -18)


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
    for name in sys.argv[1:] or ["hell", "boss", "heaven", "guest", "blind", "dark", "title", "ending"]:
        rng.bit_generator.state = np.random.default_rng(9).bit_generator.state
        globals()[name]()
