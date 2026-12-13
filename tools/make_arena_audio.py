#!/usr/bin/env python3
"""Generates every sound the halls use (doors, per-hall ambience, random one-shots) as mono WAVs.

    pip install numpy scipy
    python3 tools/make_arena_audio.py

Writes to assets/sounds/arena/. Everything is synthesized (filtered noise, sines,
decaying resonances, a bit of convolution reverb), so there is nothing to license. The seed is fixed:
same script = same sounds. Tweak a recipe, re-run, let Godot re-import.

Ambience files are made to loop seamlessly (equal-power crossfade of the tail into the head).
Loop flags are set from code (scripts/arena_audio.gd), no import settings needed.
"""
import os
import numpy as np
from scipy import signal
from scipy.io import wavfile

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sounds", "arena")
SR = 32000          # one-shots and doors
SR_AMB = 22050      # ambience beds: low-frequency content, and it suits the lo-fi look
rng = np.random.default_rng(7)


# ── building blocks ──────────────────────────────────────────────────────────

def noise(n):
    return rng.standard_normal(n)


def filt(x, kind, fc, sr, order=2):
    sos = signal.butter(order, fc, kind, fs=sr, output="sos")
    return signal.sosfilt(sos, x)


def lp(x, fc, sr, order=2):
    return filt(x, "low", fc, sr, order)


def hp(x, fc, sr, order=2):
    return filt(x, "high", fc, sr, order)


def bp(x, lo, hi, sr, order=2):
    return filt(x, "band", [lo, hi], sr, order)


def t_of(n, sr):
    return np.arange(n) / sr


def decay_env(n, sr, tau):
    return np.exp(-t_of(n, sr) / tau)


def swell(n, sr, attack, release):
    """Smooth 0 -> 1 -> 0 envelope."""
    t = t_of(n, sr)
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    r = np.clip((t[-1] - t) / max(release, 1e-4), 0, 1)
    return (np.sin(a * np.pi / 2) ** 2) * (np.sin(r * np.pi / 2) ** 2)


def lfo(n, sr, rate, phase=0.0):
    return 0.5 + 0.5 * np.sin(2 * np.pi * rate * t_of(n, sr) + phase)


def slow_noise(n, sr, fc):
    """Low-passed noise scaled to roughly 0..1, for organic amplitude modulation."""
    x = lp(noise(n), fc, sr)
    x = x / (np.max(np.abs(x)) + 1e-9)
    return 0.5 + 0.5 * x


def place(dst, src, at, sr, gain=1.0):
    i = int(at * sr)
    if i >= len(dst):
        return
    j = min(len(dst), i + len(src))
    dst[i:j] += src[: j - i] * gain


def reverb(x, sr, rt=1.2, wet=0.3, damp=3500):
    """Convolution with decaying filtered noise. Cheap and good enough for stone rooms."""
    n = int(sr * rt * 1.5)
    ir = noise(n) * np.exp(-3.0 * t_of(n, sr) / rt)
    ir = lp(ir, damp, sr)
    ir[0] = 0
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    w = signal.fftconvolve(x, ir)
    out = np.zeros(len(w))
    out[: len(x)] += x * (1 - wet)
    out += w * wet * 1.6
    return out


def thump(sr, dur=1.0, f=45.0, tau=0.3, drop=0.6):
    n = int(sr * dur)
    t = t_of(n, sr)
    freq = f * (1 + drop * np.exp(-t / 0.06))
    phase = 2 * np.pi * np.cumsum(freq) / sr
    return np.sin(phase) * np.exp(-t / tau)


def ping(sr, f, tau, dur=None, partials=((1.0, 1.0), (2.76, 0.5), (5.4, 0.25))):
    dur = dur or tau * 6
    n = int(sr * dur)
    t = t_of(n, sr)
    x = np.zeros(n)
    for ratio, amp in partials:
        x += amp * np.sin(2 * np.pi * f * ratio * t) * np.exp(-t / (tau / (0.6 + 0.4 * ratio)))
    return x


def crackle(n, sr, rate, tau=0.012, lo=800, hi=6000):
    out = np.zeros(n)
    count = int(rate * n / sr)
    for _ in range(count):
        at = rng.uniform(0, n / sr - 0.05)
        m = int(sr * tau * 6)
        burst = bp(noise(m), lo, hi, sr) * np.exp(-t_of(m, sr) / tau)
        place(out, burst, at, sr, rng.uniform(0.2, 1.0))
    return out


def make_loop(x, sr, xf=1.5):
    """Make x loop seamlessly by crossfading its tail into its head."""
    f = int(sr * xf)
    body = x[:-f].copy()
    tail = x[-f:]
    w = np.sin(np.linspace(0, np.pi / 2, f)) ** 2
    body[:f] = body[:f] * w + tail * (1 - w)
    return body


def norm(x, peak=0.85):
    x = x - np.mean(x)
    return x / (np.max(np.abs(x)) + 1e-9) * peak


def save(name, x, sr, peak=0.85, loop=False):
    os.makedirs(OUT, exist_ok=True)
    x = norm(x, peak)
    # short fades so one-shots never click
    if not loop:
        f = min(int(sr * 0.004), len(x) // 4)
        x[:f] *= np.linspace(0, 1, f)
        x[-f:] *= np.linspace(1, 0, f)
    wavfile.write(os.path.join(OUT, name + ".wav"), sr, (x * 32767).astype(np.int16))
    print("wrote %-14s %5.1fs  %4d KB" % (name, len(x) / sr, len(x) * 2 / 1024))


# ── doors ────────────────────────────────────────────────────────────────────

def lock_clunk(sr, f=95):
    n = int(sr * 0.5)
    x = np.zeros(n)
    x += thump(sr, 0.5, f, 0.10, 0.3)[:n] * 1.0
    x += bp(noise(n), 700, 3500, sr) * decay_env(n, sr, 0.025) * 0.8
    x += ping(sr, 420, 0.08, 0.5)[:n] * 0.35
    return x


def door_open():
    """~3.4s. Lock clunk, stone grinding with chain rattle (the door drops over ~2.2s), heavy thud."""
    sr = SR
    n = int(sr * 3.6)
    x = np.zeros(n)
    place(x, lock_clunk(sr), 0.0, sr, 1.0)
    place(x, lock_clunk(sr, 80), 0.30, sr, 0.7)

    g0, g1 = 0.45, 2.15
    m = int((g1 - g0) * sr)
    env = swell(m, sr, 0.25, 0.35)
    grind = bp(noise(m), 110, 900, sr) * (0.55 + 0.45 * lfo(m, sr, 7.5)) * 1.0
    scrape = bp(noise(m), 1500, 4200, sr) * slow_noise(m, sr, 12) ** 2 * 0.28
    rumble = lp(noise(m), 75, sr, 3) * 2.2
    place(x, (grind + scrape + rumble) * env, g0, sr)

    for _ in range(45):      # chain links
        at = rng.uniform(0.5, 2.0)
        place(x, ping(sr, rng.uniform(1600, 4200), rng.uniform(0.02, 0.05), 0.2), at, sr, rng.uniform(0.04, 0.16))

    place(x, thump(sr, 1.2, 42, 0.35, 0.7), 2.15, sr, 1.5)
    place(x, lp(noise(int(sr * 0.5)), 600, sr) * decay_env(int(sr * 0.5), sr, 0.12), 2.15, sr, 1.0)
    for _ in range(14):      # dust and grit
        place(x, bp(noise(int(sr * 0.04)), 1000, 5000, sr) * decay_env(int(sr * 0.04), sr, 0.01), rng.uniform(2.2, 3.2), sr, rng.uniform(0.03, 0.1))
    x = reverb(x, sr, rt=1.3, wet=0.28)
    save("door_open", x, sr)


def door_seal():
    """~2.8s. Rising scrape, then a huge slam, metal ring, debris."""
    sr = SR
    n = int(sr * 3.2)
    x = np.zeros(n)
    m = int(0.62 * sr)
    t = t_of(m, sr)
    env = (t / t[-1]) ** 1.6
    scr = bp(noise(m), 200, 2600, sr)
    place(x, (scr * 0.6 + lp(noise(m), 90, sr, 3) * 2.5) * env, 0.0, sr)

    s = 0.62
    place(x, thump(sr, 1.6, 38, 0.55, 0.9), s, sr, 2.0)
    place(x, bp(noise(int(sr * 0.5)), 90, 1400, sr) * decay_env(int(sr * 0.5), sr, 0.09), s, sr, 1.6)
    for f, a in ((176, 0.5), (263, 0.4), (418, 0.3), (587, 0.2)):
        place(x, ping(sr, f, 0.45, 1.8, partials=((1.0, 1.0), (2.3, 0.3))), s, sr, a)
    for _ in range(36):
        d = int(sr * 0.05)
        place(x, bp(noise(d), 800, 5500, sr) * decay_env(d, sr, 0.012), s + rng.uniform(0.1, 1.6), sr, rng.uniform(0.04, 0.2))
    x = reverb(x, sr, rt=1.8, wet=0.35)
    save("door_seal", x, sr)


# ── ambience beds (loops) ────────────────────────────────────────────────────

def amb_nave():
    """Ruined nave: wind through broken stone, embers, a far-off low rumble."""
    sr, n = SR_AMB, int(SR_AMB * 25)
    low = bp(noise(n), 160, 450, sr)
    mid = bp(noise(n), 450, 1100, sr)
    high = bp(noise(n), 1100, 2600, sr)
    g1, g2, g3 = lfo(n, sr, 1 / 7.0), lfo(n, sr, 1 / 11.0, 2.0), lfo(n, sr, 1 / 17.0, 4.0)
    wind = low * (0.4 + 0.6 * g1) + mid * (0.3 + 0.7 * g2) * 0.7 + high * g3 ** 2 * 0.35
    rumble = lp(noise(n), 55, sr, 3) * 3.0 * (0.5 + 0.5 * lfo(n, sr, 1 / 13.0))
    fire = crackle(n, sr, 3.5, 0.010, 1200, 7000) * 0.35
    x = wind * 0.9 + rumble * 0.6 + fire + np.sin(2 * np.pi * 48 * t_of(n, sr)) * 0.05
    save("amb_nave", make_loop(x, sr), sr, 0.8, loop=True)


def amb_hall():
    """Hall of hooks: a dead machine droning somewhere, slow thumps, hiss, metal groaning."""
    sr, n = SR_AMB, int(SR_AMB * 26)
    t = t_of(n, sr)
    drone = np.zeros(n)
    for f, a in ((55.0, 1.0), (55.45, 0.9), (82.4, 0.5), (110.3, 0.35), (164.9, 0.12)):
        drone += a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * (0.75 + 0.25 * np.sin(2 * np.pi * rng.uniform(0.05, 0.15) * t))
    drone = lp(drone, 320, sr) * 0.5
    thumps = lp(noise(n), 200, sr) * (lfo(n, sr, 1 / 3.25, 0.0) ** 6) * 1.6    # one slow throb every 3.25s (26 / 8)
    hiss = hp(noise(n), 3200, sr) * 0.03 * (0.6 + 0.4 * lfo(n, sr, 1 / 9.0))
    creaks = np.zeros(n)
    for at in (3.0, 9.5, 14.0, 20.0):
        d = int(sr * 2.2)
        tt = t_of(d, sr)
        f = 330 + 90 * np.sin(2 * np.pi * 0.35 * tt) + rng.uniform(-30, 30)
        c = signal.sawtooth(2 * np.pi * np.cumsum(f) / sr) * swell(d, sr, 0.7, 1.2)
        place(creaks, bp(c, 250, 1800, sr) * 0.1, at, sr)
    x = drone + thumps * 0.5 + hiss + creaks
    save("amb_hall", make_loop(x, sr), sr, 0.8, loop=True)


def amb_abattoir():
    """Abattoir: something's heartbeat, wet air, flies, a very low drone."""
    sr, n = SR_AMB, int(SR_AMB * 24)
    t = t_of(n, sr)
    beat = np.zeros(n)
    period = 2.4       # 24s / 10 beats, so it loops on the beat
    for k in range(10):
        place(beat, thump(sr, 0.6, 52, 0.12, 0.5), k * period, sr, 1.0)
        place(beat, thump(sr, 0.5, 46, 0.10, 0.5), k * period + 0.34, sr, 0.65)
        place(beat, lp(noise(int(sr * 0.2)), 300, sr) * decay_env(int(sr * 0.2), sr, 0.05), k * period, sr, 0.5)
    wet = bp(noise(n), 250, 900, sr) * slow_noise(n, sr, 0.6) ** 2 * 0.45
    fly_am = slow_noise(n, sr, 9) ** 3
    flies = (np.sin(2 * np.pi * 190 * t) + 0.5 * np.sin(2 * np.pi * 380 * t) + 0.3 * np.sin(2 * np.pi * 570 * t)) * fly_am * 0.05 * (0.5 + 0.5 * lfo(n, sr, 1 / 5.0))
    drone = np.sin(2 * np.pi * 41 * t) * 0.35 + np.sin(2 * np.pi * 61.5 * t) * 0.15
    x = beat * 0.9 + wet + flies + drone
    save("amb_abattoir", make_loop(x, sr), sr, 0.8, loop=True)


def amb_breach():
    """The breach: sub rumble, a roaring fire, a choir that isn't there, whispers."""
    sr, n = SR_AMB, int(SR_AMB * 30)
    t = t_of(n, sr)
    sub = (np.sin(2 * np.pi * 32 * t) + np.sin(2 * np.pi * 33.4 * t)) * 0.5 + lp(noise(n), 45, sr, 3) * 2.5
    roar = bp(noise(n), 180, 1400, sr) * (0.4 + 0.6 * slow_noise(n, sr, 1.2)) * 0.6
    fire = crackle(n, sr, 9, 0.009, 1500, 8000) * 0.4
    choir = np.zeros(n)
    for f in (146.8, 220.0, 293.7, 440.0, 330.0):
        vib = 1 + 0.004 * np.sin(2 * np.pi * rng.uniform(4.5, 5.5) * t + rng.uniform(0, 6))
        env = 0.5 + 0.5 * np.sin(2 * np.pi * rng.uniform(0.06, 0.12) * t + rng.uniform(0, 6))
        choir += np.sin(2 * np.pi * np.cumsum(f * vib) / sr) * env ** 2
    choir = bp(choir, 120, 1300, sr) * 0.2
    whisper = bp(noise(n), 1800, 4500, sr) * slow_noise(n, sr, 3.5) ** 4 * 0.18
    x = sub * 0.8 + roar + fire + choir + whisper
    save("amb_breach", make_loop(x, sr), sr, 0.8, loop=True)


def amb_corridor():
    """Corridor: low stone drone, thin draught."""
    sr, n = SR_AMB, int(SR_AMB * 16)
    t = t_of(n, sr)
    drone = np.sin(2 * np.pi * 46 * t) * 0.5 + np.sin(2 * np.pi * 69.2 * t) * 0.25
    air = lp(noise(n), 700, sr) * (0.5 + 0.5 * lfo(n, sr, 1 / 8.0)) * 0.2
    x = drone * (0.85 + 0.15 * lfo(n, sr, 1 / 5.0)) + air
    save("amb_corridor", make_loop(x, sr, 1.0), sr, 0.7, loop=True)


# ── one-shots ────────────────────────────────────────────────────────────────

def creak():
    sr, n = SR, int(SR * 1.7)
    t = t_of(n, sr)
    f = 190 + 90 * np.sin(np.pi * t / t[-1]) + 20 * np.sin(2 * np.pi * 6 * t)
    s = signal.sawtooth(2 * np.pi * np.cumsum(f) / sr)
    stutter = np.clip(slow_noise(n, sr, 22) * 1.6 - 0.2, 0, 1)
    x = bp(s, 280, 2400, sr) * stutter * swell(n, sr, 0.4, 0.5) + bp(noise(n), 900, 3000, sr) * stutter * 0.12 * swell(n, sr, 0.4, 0.5)
    save("creak", reverb(x, sr, 1.0, 0.25), sr, 0.75)


def thud_far():
    sr, n = SR, int(SR * 2.0)
    x = np.zeros(n)
    place(x, thump(sr, 1.6, 48, 0.3, 0.6), 0.0, sr, 1.0)
    place(x, lp(noise(int(sr * 0.6)), 220, sr) * decay_env(int(sr * 0.6), sr, 0.2), 0.0, sr, 0.8)
    save("thud_far", reverb(x, sr, 1.6, 0.45, 1800), sr, 0.8)


def debris():
    sr, n = SR, int(SR * 1.6)
    x = np.zeros(n)
    place(x, thump(sr, 0.4, 90, 0.06, 0.2), 0.0, sr, 0.6)
    at = 0.0
    for i in range(34):
        at += rng.exponential(0.018 + 0.001 * i * 1.4)
        d = int(sr * 0.04)
        place(x, bp(noise(d), 700, 4500, sr) * decay_env(d, sr, 0.012), at, sr, rng.uniform(0.1, 0.8) * (1 - i / 45))
    save("debris", reverb(x, sr, 0.9, 0.2), sr, 0.7)


def chain():
    sr, n = SR, int(SR * 1.5)
    x = np.zeros(n)
    at = 0.0
    for i in range(16):
        at += rng.exponential(0.045)
        place(x, ping(sr, rng.uniform(1700, 4300), rng.uniform(0.03, 0.07), 0.4), at, sr, rng.uniform(0.2, 0.8) * (1 - i / 22))
    place(x, bp(noise(int(sr * 0.1)), 600, 2500, sr) * decay_env(int(sr * 0.1), sr, 0.02), 0.0, sr, 0.3)
    save("chain", reverb(x, sr, 1.1, 0.25), sr, 0.7)


def drip():
    sr, n = SR, int(SR * 0.9)
    t = t_of(n, sr)
    f = 500 + 1900 * np.exp(-t / 0.012)
    x = np.sin(2 * np.pi * np.cumsum(f) / sr) * decay_env(n, sr, 0.03)
    x += bp(noise(n), 2000, 6000, sr) * decay_env(n, sr, 0.004) * 0.3
    save("drip", reverb(x, sr, 1.4, 0.5), sr, 0.6)


def groan():
    sr, n = SR, int(SR * 3.4)
    t = t_of(n, sr)
    f0 = 92 - 18 * (t / t[-1]) + 2.5 * np.sin(2 * np.pi * 5.0 * t)
    s = signal.sawtooth(2 * np.pi * np.cumsum(f0) / sr)
    voiced = bp(s, 380, 700, sr) * 1.0 + bp(s, 750, 1150, sr) * 0.5 + lp(s, 200, sr) * 0.6
    breath = bp(noise(n), 400, 1500, sr) * 0.25
    x = (voiced + breath) * swell(n, sr, 0.9, 1.6)
    x = np.tanh(x * 1.5)
    save("groan", reverb(x, sr, 1.8, 0.4, 2500), sr, 0.75)


def wet():
    sr, n = SR, int(SR * 0.9)
    x = np.zeros(n)
    for at, g in ((0.0, 1.0), (0.17, 0.5)):
        d = int(sr * 0.35)
        sq = bp(noise(d), 100, 700, sr) * decay_env(d, sr, 0.09)
        place(x, sq, at, sr, g)
        place(x, thump(sr, 0.3, 75, 0.07, 0.3), at, sr, g * 0.7)
    place(x, bp(noise(int(sr * 0.3)), 1800, 5000, sr) * decay_env(int(sr * 0.3), sr, 0.02), 0.01, sr, 0.15)
    save("wet", reverb(x, sr, 0.6, 0.15), sr, 0.8)


def whisper():
    sr, n = SR, int(SR * 2.6)
    x = np.zeros(n)
    at = 0.1
    while at < 2.2:
        d = int(sr * rng.uniform(0.12, 0.3))
        lo = rng.uniform(1200, 2400)
        burst = bp(noise(d), lo, lo + rng.uniform(1500, 2800), sr) * swell(d, sr, d / sr * 0.3, d / sr * 0.5)
        place(x, burst, at, sr, rng.uniform(0.4, 1.0))
        at += d / sr * rng.uniform(0.9, 1.6)
    save("whisper", reverb(x, sr, 1.5, 0.45, 5000), sr, 0.5)


def rumble_far():
    sr, n = SR, int(SR * 4.0)
    t = t_of(n, sr)
    x = (lp(noise(n), 65, sr, 3) * 3.0 + np.sin(2 * np.pi * 38 * t) * 0.7) * swell(n, sr, 1.1, 2.4)
    x += bp(noise(n), 100, 500, sr) * 0.2 * swell(n, sr, 1.4, 2.0)
    save("rumble_far", x, sr, 0.8)


def wail():
    sr, n = SR, int(SR * 4.0)
    t = t_of(n, sr)
    x = np.zeros(n)
    for f in (329.6, 392.0, 493.9, 587.3):
        vib = 1 + 0.01 * np.sin(2 * np.pi * rng.uniform(4.5, 6.0) * t + rng.uniform(0, 6))
        x += np.sin(2 * np.pi * np.cumsum(f * vib * (1 + 0.04 * np.sin(np.pi * t / t[-1]))) / sr) * rng.uniform(0.6, 1.0)
    x = np.tanh(bp(x, 300, 2400, sr) * 1.8) * swell(n, sr, 1.5, 1.8)
    save("wail", reverb(x, sr, 2.0, 0.5, 3000), sr, 0.6)


if __name__ == "__main__":
    for fn in (door_open, door_seal, amb_nave, amb_hall, amb_abattoir, amb_breach, amb_corridor,
               creak, thud_far, debris, chain, drip, groan, wet, whisper, rumble_far, wail):
        fn()
