#!/usr/bin/env python3
"""Abyssal Frontier — full composed score, synthesized from scratch.

Everything is numpy; no third-party samples. Produces:
  * the in-game loop set (menu, dive, boss, victory, story cue, ambience)
  * per-part stems (tools/score/stems) for remixing
  * per-part MIDI (tools/score/midi) for editing in REAPER
  * a REAPER project file (tools/score/abyssal_score.rpp) tying it together

The score is built around one leitmotif — THE SIGNAL — a four-note figure
(D, A, D, E) that recurs across every track: a distant bell in the menu,
a shadow in the dive, distorted in the boss fight, resolved in the victory.
"""
import math
import os
import subprocess
import wave

import numpy as np

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "audio")
SCORE = os.path.join(HERE, "score")
STEMS = os.path.join(SCORE, "stems")
MIDIS = os.path.join(SCORE, "midi")
RNG = np.random.default_rng(9112005)  # 91 seconds, the heartbeat interval

# ---------------------------------------------------------------- utilities


def t(dur):
    return np.arange(int(SR * dur), dtype=np.float64) / SR


def sine(freq, dur, phase=0.0):
    return np.sin(2 * np.pi * freq * t(dur) + phase)


def sweep(f0, f1, dur, curve=0.4):
    tt = t(dur)
    f = f1 + (f0 - f1) * np.exp(-tt / max(0.001, dur * curve))
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def noise(dur):
    return RNG.normal(0, 1, int(SR * dur))


def lowpass(x, cutoff, pole2=False):
    """One-pole (optionally two-pole) lowpass — scipy-accelerated when present."""
    a = 1.0 - math.exp(-2.0 * math.pi * cutoff / SR)
    try:
        from scipy.signal import lfilter
        out = lfilter([a], [1.0, -(1.0 - a)], x)
    except Exception:
        out = np.empty_like(x)
        acc = 0.0
        for i, v in enumerate(x):
            acc += a * (v - acc)
            out[i] = acc
    if pole2:  # second pass = 12 dB-ish
        return lowpass(out, cutoff)
    return out


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def bandpass(x, lo, hi):
    return highpass(lowpass(x, hi), lo)


def env_ad(dur, attack=0.005, decay=0.2, power=2.0, sustain_level=0.0):
    tt = t(dur)
    a = np.clip(tt / max(attack, 1e-5), 0, 1)
    d = np.exp(-np.clip(tt - attack, 0, None) * (power / max(decay, 1e-4)))
    return a * d + (1 - a) * sustain_level * 0


def env_adsr(dur, a=0.01, d=0.1, s=0.7, r=0.3, shape=3.0):
    n = int(SR * dur)
    if n <= 4:
        return np.zeros(max(1, n))
    e = np.full(n, s)
    # Clamp every stage so short notes (palm mutes) cannot overrun the buffer.
    ai = max(1, min(n // 3, int(a * SR)))
    ri = max(1, min(n // 3, int(r * SR)))
    di = max(1, min(n - ai - ri, int(d * SR)))
    e[:ai] = np.linspace(0, 1, ai) ** 0.8
    if di > 1:
        e[ai:ai + di] = np.linspace(1, s, di) ** shape
    e[-ri:] *= np.linspace(1, 0, ri)
    return e


def norm(x, peak=0.85):
    m = np.max(np.abs(x)) if len(x) else 0.0
    return x / m * peak if m > 1e-9 else x


def soft_clip(x, drive=1.2):
    return np.tanh(x * drive) / math.tanh(drive)


# ---------------------------------------------------------------- reverb


def make_ir(seconds=2.2, damp=2400, size=1.0):
    """Synthetic 'flooded cavern' impulse response: dark, long, soft."""
    n = int(SR * seconds)
    ir = noise(seconds) * np.exp(-np.linspace(0, 5.2 * size, n))
    ir = lowpass(ir, damp, pole2=True)
    # Early reflections — a few hard slaps like distant rock faces.
    for delay, gain in [(0.019, 0.55), (0.031, 0.45), (0.053, 0.35), (0.083, 0.28), (0.117, 0.22)]:
        i = int(delay * SR)
        ir[i:i + int(0.004 * SR)] += lowpass(noise(0.004), damp) * gain * np.exp(-np.linspace(0, 4, int(0.004 * SR)))
    return ir / max(1e-9, np.max(np.abs(ir))) * 0.8


IR = None  # built once


def fftconvolve(x, h):
    n = len(x) + len(h) - 1
    nfft = 1 << (n - 1).bit_length()
    X = np.fft.rfft(x, nfft)
    H = np.fft.rfft(h, nfft)
    y = np.fft.irfft(X * H, nfft)[:n]
    return y


def reverb(x, wet=0.35, ir=None):
    global IR
    if ir is None:
        ir = IR if IR is not None else make_ir()
    tail = fftconvolve(x, ir)[: len(x) + len(ir) - 1]
    out = x.copy()
    out[: len(x)] += tail[: len(x)] * wet
    return out


# ---------------------------------------------------------------- voices
# Every voice returns (mono_signal, note_events) so stems/MIDI stay in sync.


class Part:
    """A sequenced part of a track: notes + a render function."""

    def __init__(self, name, dur, pan=0.0, gain=1.0, wet=0.3):
        self.name = name
        self.dur = dur
        self.pan = pan
        self.gain = gain
        self.wet = wet
        self.notes = []  # (start_sec, dur_sec, midi, vel)
        self.buf = np.zeros(int(SR * dur))

    def place(self, sig, start, gain=1.0):
        i = int(start * SR)
        j = min(len(self.buf), i + len(sig))
        if i < len(self.buf) and j > i:
            self.buf[i:j] += sig[: j - i] * gain

    def render(self):
        return self.buf


def midi_to_freq(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


def sub(freq, dur, amp=1.0, punch=1.0):
    """Deep sine with a whisper of saturation."""
    tt = t(dur)
    s = np.sin(2 * np.pi * freq * tt) + 0.08 * np.sin(2 * np.pi * freq * 2 * tt)
    s = np.tanh(s * (1.6 * punch)) / math.tanh(1.6)
    return s * amp * env_adsr(dur, 0.02, 0.25, 0.85, 0.25)


def pad_chord(freqs, dur, detune=0.0025, amp=1.0, bright=2200):
    """Detuned saw-ish pad: harmonically additive, lowpassed, slow-attack."""
    n = int(SR * dur)
    out = np.zeros(n)
    tt = t(dur)
    for vi, f in enumerate(freqs):
        for k in range(1, 9):
            g = 1.0 / (k ** 1.35)
            if f * k > bright * 2:
                continue
            for d in (-detune, detune):
                out += np.sin(2 * np.pi * f * k * (1 + d) * tt + vi * 1.7 + k) * g * (amp / len(freqs) / 2)
    out = lowpass(out, bright, pole2=True)
    # Slow breathing and drift.
    out *= 1 + 0.22 * np.sin(2 * np.pi * 0.055 * tt + vi)
    return out * env_adsr(dur, dur * 0.18, dur * 0.2, 0.85, dur * 0.25)


def pluck(freq, dur, amp=1.0, bright=1.0):
    """Bell/piano hybrid: FM strike with an exponential tail."""
    tt = t(dur)
    mod = np.sin(2 * np.pi * freq * 2.01 * tt) * (3.0 * bright) * np.exp(-tt * 9)
    s = np.sin(2 * np.pi * freq * tt + mod)
    s += 0.35 * np.sin(2 * np.pi * freq * 3.01 * tt) * np.exp(-tt * 11)
    s += 0.12 * np.sin(2 * np.pi * freq * 5.4 * tt) * np.exp(-tt * 14)
    return s * amp * env_adsr(dur, 0.004, 0.28, 0.0, 0.25, shape=5.0)


def saw_stab(freqs, dur, amp=1.0, cutoff=1400, decay=0.18):
    n = int(SR * dur)
    out = np.zeros(n)
    tt = t(dur)
    for f in freqs:
        ph = np.cumsum(np.full(n, f)) / SR
        out += (2 * ((ph % 1.0) - 0.5)) * (amp / len(freqs))
    out = lowpass(out, cutoff) * env_ad(dur, 0.003, decay, power=4.5)
    return out


def guitar(freq, dur, amp=1.0, drive=4.8, cutoff=2400, palm=False):
    """Drop-tuned distorted guitar: detuned saw stack, hard clip, dark cab."""
    n = int(SR * dur)
    out = np.zeros(n)
    for mult, gain in ((0.5, 0.55), (1.0, 1.0), (1.5, 0.72), (2.0, 0.48), (3.0, 0.25)):
        ph = np.cumsum(np.full(n, freq * mult)) / SR
        out += (2 * ((ph % 1.0) - 0.5)) * gain
    out = np.tanh(out * drive)
    out = lowpass(out, cutoff, pole2=True)
    if palm:
        out *= env_ad(dur, 0.001, 0.055, power=3.6)
    else:
        out *= env_adsr(dur, 0.005, 0.12, 0.72, 0.22)
    return out * amp


def kick(dur=0.34, amp=1.0, f0=130, f1=38):
    body = sweep(f0, f1, dur, 0.22) * env_ad(dur, 0.002, 0.16, power=4.0)
    click = highpass(noise(0.012), 1200) * env_ad(0.012, 0.0005, 0.01) * 0.5
    body[: len(click)] += click
    return np.tanh(body * 1.8) * amp


def hat(dur=0.07, amp=1.0, open_=False):
    d = dur * (3.2 if open_ else 1.0)
    h = highpass(noise(d), 7000)
    h *= env_ad(d, 0.001, 0.045 if open_ else 0.02, power=3.5)
    return h * amp


def shaker(dur=0.09, amp=1.0):
    s = bandpass(noise(dur), 3200, 9000) * env_ad(dur, 0.01, 0.05, power=3.0)
    return s * amp


def tom(freq, dur=0.3, amp=1.0):
    return sweep(freq, freq * 0.55, dur, 0.4) * env_ad(dur, 0.002, 0.13, power=3.5) * amp


def snare(dur=0.22, amp=1.0, tone=190.0):
    """Tight noise snare with a tonal body."""
    body = sweep(tone, tone * 0.6, dur, 0.5) * env_ad(dur, 0.002, 0.09, power=4.0) * 0.5
    nz = bandpass(noise(dur), 900, 6200) * env_ad(dur, 0.001, 0.11, power=3.2)
    nz += bandpass(noise(dur), 2400, 9000) * env_ad(dur, 0.001, 0.06, power=4.0) * 0.6
    return np.tanh((body + nz * 1.15) * 1.4) * amp


def clap(dur=0.16, amp=1.0):
    """Multi-burst hand clap."""
    out = np.zeros(int(SR * dur))
    for i, delay in enumerate((0.0, 0.011, 0.023, 0.037)):
        seg = bandpass(noise(dur - delay), 1100, 7500) * env_ad(dur - delay, 0.001, 0.05, power=3.8) * (0.9 - i * 0.18)
        s = int(delay * SR)
        n = len(out) - s
        if len(seg) < n:
            seg = np.pad(seg, (0, n - len(seg)))
        out[s:] += seg[:n]
    return np.tanh(out[: int(SR * dur)] * 1.6) * amp


def crash(dur=1.6, amp=1.0):
    """Long cymbal-ish wash."""
    return highpass(noise(dur), 4200) * env_ad(dur, 0.002, 0.55, power=1.6) * amp


def whale(f0, f1, dur, amp=1.0, wob=3.4):
    tt = t(dur)
    vib = 1 + 0.012 * np.sin(2 * np.pi * wob * tt + 0.8)
    f = np.full(int(SR * dur), float(f0))
    f += (f1 - f0) * np.clip(tt / dur, 0, 1) ** 1.4
    s = np.sin(2 * np.pi * np.cumsum(f * vib) / SR)
    s += 0.25 * np.sin(2 * np.pi * np.cumsum(f * vib * 2.0) / SR)
    return s * amp * env_adsr(dur, dur * 0.25, dur * 0.2, 0.7, dur * 0.35)


def lead(freq, dur, amp=1.0, vib_rate=5.0, vib_depth=0.006, bright=0.3):
    """Sustained singing voice: soft harmonics, gentle vibrato, slow swell."""
    tt = t(dur)
    vib = 1 + vib_depth * np.sin(2 * np.pi * vib_rate * tt)
    s = np.sin(2 * np.pi * np.cumsum(freq * vib) / SR)
    s += bright * np.sin(2 * np.pi * np.cumsum(freq * 2.0 * vib) / SR)
    s += bright * 0.4 * np.sin(2 * np.pi * np.cumsum(freq * 3.0 * vib) / SR)
    return s * amp * env_adsr(dur, min(0.45, dur * 0.22), dur * 0.2, 0.82, dur * 0.3)


def growl(dur, amp=1.0, base=52.0):
    tt = t(dur)
    fm = np.sin(2 * np.pi * base * tt + 2.8 * np.sin(2 * np.pi * 6.5 * tt))
    g = np.tanh(fm * 2.6) + lowpass(noise(dur), 260) * 0.7
    return g * amp * env_adsr(dur, dur * 0.2, dur * 0.3, 0.6, dur * 0.4)


def riser(dur, amp=1.0, f0=200, f1=1400):
    tt = t(dur)
    f = f0 + (f1 - f0) * (tt / dur) ** 2
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * 0.6
    s += bandpass(noise(dur), f0 * 0.5, f1 * 2) * 0.5
    return s * amp * env_adsr(dur, dur * 0.7, dur * 0.1, 0.85, dur * 0.12)


def boom(dur=1.4, amp=1.0, f=48.0):
    b = sweep(f * 2.2, f * 0.5, dur, 0.5) * env_ad(dur, 0.004, 0.4, power=2.2)
    b += lowpass(noise(dur), 300) * env_ad(dur, 0.002, 0.2, power=2.6) * 0.5
    return np.tanh(b * 1.6) * amp


def sonar_ping(freq=1180.0, dur=2.4, amp=1.0, echoes=(0.55, 0.30, 0.16, 0.08), gap=0.62):
    total = dur + gap * (len(echoes) + 1)
    out = np.zeros(int(SR * total))
    seg_len = int(SR * dur)
    for i, g in enumerate([1.0] + list(echoes)):
        p = (sine(freq * (1 - i * 0.015), dur) + 0.35 * sine(freq * 1.5 * (1 - i * 0.015), dur))
        p *= env_ad(dur, 0.004, 0.22) * g * 0.8
        s = int(i * gap * SR)
        out[s:s + seg_len] += p
    return out * amp


def bubbles(dur, count=30, amp=1.0):
    out = np.zeros(int(SR * dur))
    for _ in range(count):
        start = RNG.integers(0, max(1, len(out) - int(SR * 0.25)))
        length = RNG.integers(int(SR * 0.03), int(SR * 0.12))
        f0 = RNG.uniform(500, 1500)
        f1 = f0 * RNG.uniform(1.3, 2.2)
        b = sweep(f0, f1, length / SR, 0.5)
        b *= np.exp(-np.linspace(0, 6, len(b)))
        out[start:start + len(b)] += b * (amp / 26.0)
    return out


def current(dur, amp=1.0, cutoff=260):
    c = lowpass(noise(dur), cutoff, pole2=True)
    tt = t(dur)
    return c * (1 + 0.5 * np.sin(2 * np.pi * 0.03 * tt)) * amp


# ---------------------------------------------------------------- mixer


class Track:
    def __init__(self, name, dur):
        self.name = name
        self.dur = dur
        self.parts = []
        self.events = {}  # name -> note list, for MIDI export

    def add(self, part: Part):
        self.parts.append(part)
        if part.notes:
            self.events[part.name] = part.notes
        return part

    def mix(self, wet_master=0.22):
        L = np.zeros(int(SR * self.dur))
        R = np.zeros(int(SR * self.dur))
        for p in self.parts:
            dry = p.buf
            if p.wet > 0:
                wet_sig = reverb(dry, p.wet)
            else:
                wet_sig = None
            th = (p.pan + 1.0) * math.pi / 4.0
            gl, gr = math.cos(th), math.sin(th)
            L += dry * gl * p.gain
            R += dry * gr * p.gain
            if wet_sig is not None:
                L += wet_sig * gl * p.gain * 0.5
                R += wet_sig * gr * p.gain * 0.55
        return np.stack([L, R], axis=1)


def loopify_stereo(x, seconds=2.5):
    n = min(int(SR * seconds), len(x) // 3)
    if n <= 0:
        return x
    head = x[:n].copy()
    tail = x[-n:].copy()
    ramp = np.linspace(0, 1, n)[:, None]
    x = x[:-n].copy()
    x[:n] = head * ramp + tail * (1 - ramp)
    return x


def write_wav(path, data):
    data = np.clip(data, -1, 1)
    pcm = (data * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(2 if data.ndim == 2 else 1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def write_ogg(name, data, quality=5):
    wav_path = os.path.join(OUT, "_tmp_music.wav")
    write_wav(wav_path, data)
    ogg_path = os.path.join(OUT, name)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav_path,
                    "-c:a", "libvorbis", "-q:a", str(quality), ogg_path], check=True)
    os.remove(wav_path)


# ---------------------------------------------------------------- MIDI


def varlen(value):
    out = bytearray([value & 0x7F])
    value >>= 7
    while value:
        out.insert(0, 0x80 | (value & 0x7F))
        value >>= 7
    return bytes(out)


def write_midi(path, notes, bpm=60.0, ppq=480):
    """notes: (start_sec, dur_sec, midi, vel). One track, format 0."""
    micro = ppq / (bpm / 60.0)  # ticks per second
    events = []
    for start, dur, note, vel in notes:
        events.append((int(round(start * micro)), 0x90, note, int(vel)))
        events.append((int(round((start + dur) * micro)), 0x80, note, 64))
    events.sort(key=lambda e: e[0])
    data = bytearray()
    data += b"MThd" + (6).to_bytes(4, "big")
    data += (0).to_bytes(2, "big") + (1).to_bytes(2, "big") + ppq.to_bytes(2, "big")
    data += b"MTrk"
    track = bytearray()
    last = 0
    for tick, status, note, vel in events:
        track += varlen(max(0, tick - last))
        track += bytes([status, note, vel])
        last = tick
    track += varlen(0) + b"\xff\x2f\x00"
    data += len(track).to_bytes(4, "big") + track
    with open(path, "wb") as f:
        f.write(bytes(data))


def save_part_assets(track_name, part_name, buf, notes, bpm):
    os.makedirs(STEMS, exist_ok=True)
    os.makedirs(MIDIS, exist_ok=True)
    mono = buf if buf.ndim == 1 else buf[:, 0]
    stem = norm(mono, 0.9)
    fade(stem, 0.05)
    write_wav(os.path.join(STEMS, f"{track_name}__{part_name}.wav"), np.stack([stem, stem], axis=1))
    if notes:
        write_midi(os.path.join(MIDIS, f"{track_name}__{part_name}.mid"), notes, bpm=bpm)


def fade(x, seconds=0.05):
    n = min(len(x), int(SR * seconds))
    if n:
        ramp = np.linspace(0, 1, n)
        if x.ndim == 2:
            ramp = ramp[:, None]
        x[:n] *= ramp
        x[-n:] *= ramp[::-1]
    return x


# ---------------------------------------------------------------- musical data

NOTE = {
    "C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11,
}


def m(name, octave):
    """Note name like 'D3' -> midi number."""
    return 12 * (octave + 1) + NOTE[name[0]]


def chord_of(midis, oct_shift=0):
    return [midi_to_freq(n + 12 * oct_shift) for n in midis]


# THE SIGNAL — the four-note motif, in seconds.
def signal(starts, pitches, durs, vel=0.9):
    return list(zip(starts, durs, pitches, [vel] * len(pitches)))


# ---------------------------------------------------------------- tracks

def build_menu():
    bpm = 60.0
    dur = 72.0
    tr = Track("menu", dur)
    beat = 60.0 / bpm
    bar = 4 * beat

    # Chords: Dm9 -> Bbmaj7 -> Fmaj7 -> Gm7, one per 4 bars.
    prog = [
        [m("D", 2), m("F", 3), m("A", 3), m("C", 4), m("E", 4)],
        [m("A", 1), m("D", 3), m("F", 3), m("A", 3), m("C", 4)],
        [m("F", 2), m("A", 3), m("C", 4), m("E", 4), m("G", 4)],
        [m("G", 2), m("B", 2), m("D", 3), m("F", 3), m("A", 3)],
    ]
    pad = Part("pad", dur, pan=0.0, gain=0.9, wet=0.45)
    roots = [m("D", 1), m("A", 0), m("F", 1), m("G", 1)]
    for ci, ch in enumerate(prog):
        start = ci * 4 * bar
        pad.place(pad_chord(chord_of(ch), 4 * bar + 0.5, amp=0.20), start, 1.0)
        for i, n in enumerate(ch):
            pad.notes.append((start + i * 0.12, 4 * bar, n, 72))
    tr.add(pad)

    subp = Part("sub", dur, pan=0.0, gain=1.15, wet=0.1)
    for ci, r in enumerate(roots):
        start = ci * 4 * bar
        subp.place(sub(midi_to_freq(r), 4 * bar, amp=0.42, punch=0.8), start)
        subp.notes.append((start, 4 * bar, r, 88))
    tr.add(subp)

    # THE SIGNAL — distant bell, once per loop half.
    bell = Part("bell", dur, pan=-0.35, gain=0.8, wet=0.6)
    motif = [m("D", 4), m("A", 4), m("D", 5), m("E", 5)]
    for loop_start in (0.0, 36.0):
        tt = loop_start + 2.0
        for i, n in enumerate(motif):
            bell.place(pluck(midi_to_freq(n), 5.0, amp=0.16, bright=0.7), tt)
            bell.notes.append((tt, 1.6, n, 70))
            tt += 2.1
    tr.add(bell)

    # Shimmering harp arpeggios drifting over the chords.
    arp = Part("arp", dur, pan=0.35, gain=0.7, wet=0.5)
    for ci, ch in enumerate(prog):
        tones = [n + 12 for n in ch[:4]]
        t0 = ci * 16.0
        for i in range(32):
            st = t0 + i * 0.5
            if st >= dur - 0.5:
                break
            n = tones[(i * 3) % 4] + (12 if i % 8 == 7 else 0)
            amp = 0.075 if i % 4 else 0.10
            arp.place(pluck(midi_to_freq(n), 1.5, amp=amp, bright=1.15), st)
            arp.notes.append((st, 0.5, n, 62))
    tr.add(arp)

    # A slow, wordless voice — the far shore, almost a memory.
    siren = Part("siren", dur, pan=-0.25, gain=0.6, wet=0.65)
    line = [(6.0, "D", 5, 3.5), (14.0, "C", 5, 3.0), (22.0, "A", 4, 4.0), (30.0, "D", 5, 3.0),
            (38.0, "F", 5, 3.5), (46.0, "E", 5, 4.0), (54.0, "C", 5, 3.0), (62.0, "D", 5, 6.0)]
    for st, name, octv, d in line:
        if st >= dur - d:
            break
        siren.place(lead(midi_to_freq(m(name, octv)), d, amp=0.10, bright=0.25), st)
        siren.notes.append((st, d, m(name, octv), 66))
    tr.add(siren)

    calls = Part("whales", dur, pan=0.3, gain=0.9, wet=0.65)
    for start, f0, f1, d in [(9.0, 180, 118, 3.4), (25.0, 138, 92, 4.2), (44.0, 226, 150, 3.0), (60.0, 165, 110, 4.6)]:
        calls.place(whale(f0, f1, d, amp=0.10), start)
        calls.notes.append((start, d, m("A", 3), 40))
    tr.add(calls)

    # Downtempo beat that fades in over the loop — the surface, breathing.
    beat_part = Part("beat", dur, pan=0.0, gain=0.95, wet=0.18)
    nb = int(dur / bar)
    for b in range(nb):
        grow = 0.3 + 0.7 * (b / max(1, nb - 1))
        t0 = b * bar
        if t0 + 0.5 >= dur:
            break
        beat_part.place(kick(0.5, amp=0.5 * grow, f0=105, f1=40), t0 + 0.02)
        beat_part.notes.append((t0 + 0.02, 0.4, 36, 60))
        st = t0 + 2 * beat + 0.02
        beat_part.place(snare(0.28, amp=0.24 * grow, tone=170), st)
        beat_part.notes.append((st, 0.2, 38, 52))
        for i in range(8):
            beat_part.place(shaker(0.08, amp=0.07 * grow * (1.2 if i % 2 else 1.0)), t0 + i * beat * 0.5)
        if b % 2 == 1:
            beat_part.place(hat(0.07, amp=0.10 * grow, open_=True), t0 + 1.5 * beat)
        if b % 8 == 7:
            beat_part.place(crash(1.8, amp=0.10 * grow), t0)
    tr.add(beat_part)

    # Brighter pad an octave up, for width behind the arpeggios.
    padhi = Part("padhi", dur, pan=-0.15, gain=0.5, wet=0.5)
    for ci, ch in enumerate(prog):
        t0 = ci * 16.0
        padhi.place(pad_chord([f * 2 for f in chord_of(ch)], 4 * bar + 0.5, amp=0.085, bright=3400), t0)
        for n in ch[:4]:
            padhi.notes.append((t0, 4 * bar, n + 12, 44))
    tr.add(padhi)

    bed = Part("bed", dur, pan=0.0, gain=1.0, wet=0.25)
    bed.place(current(dur, amp=0.045), 0)
    bed.place(bubbles(dur, 44, 0.5), 0)
    tr.add(bed)

    master = tr.mix(0.2)
    master = loopify_stereo(master, 2.5)
    write_ogg("ambient_menu.ogg", norm(master, 0.82), 5)
    save_part_assets("menu", "pad", pad.buf, pad.notes, bpm)
    save_part_assets("menu", "sub", subp.buf, subp.notes, bpm)
    save_part_assets("menu", "bell", bell.buf, bell.notes, bpm)
    save_part_assets("menu", "whales", calls.buf, calls.notes, bpm)
    save_part_assets("menu", "bed", bed.buf, [], bpm)
    return tr


def build_dive():
    bpm = 66.0  # resting heart rate — the trench is listening to a heartbeat
    dur = 72.0
    tr = Track("dive", dur)
    beat = 60.0 / bpm
    bar = 4 * beat

    prog = [
        [m("E", 2), m("G", 3), m("B", 3), m("D", 4)],
        [m("F", 2), m("A", 3), m("C", 4), m("E", 4)],
        [m("E", 2), m("G", 3), m("B", 3), m("D", 4)],
        [m("C", 2), m("G", 3), m("C", 4), m("D", 4)],
    ]
    pad = Part("pad", dur, pan=0.0, gain=0.8, wet=0.5)
    for ci, ch in enumerate(prog):
        start = ci * 4 * bar
        pad.place(pad_chord(chord_of(ch), 4 * bar + 0.5, amp=0.16, bright=1500), start)
        for i, n in enumerate(ch):
            pad.notes.append((start + i * 0.1, 4 * bar, n, 64))
    tr.add(pad)

    drone_part = Part("drone", dur, pan=0.0, gain=1.0, wet=0.2)
    drone_part.place(sub(41.2, dur, amp=0.4, punch=0.6), 0)
    drone_part.notes.append((0, dur, m("E", 1), 90))
    tr.add(drone_part)

    # Heartbeat: lub-dub every bar, growing slightly more present over time.
    heart = Part("heartbeat", dur, pan=0.0, gain=1.1, wet=0.15)
    nbars = int(dur / bar)
    for i in range(nbars):
        grow = 0.5 + 0.5 * (i / max(1, nbars - 1))
        s0 = i * bar + 0.02
        heart.place(kick(0.4, amp=0.5 * grow, f0=120, f1=40), s0)
        heart.notes.append((s0, 0.4, 36, 70))
        s1 = i * bar + beat * 0.66
        heart.place(kick(0.3, amp=0.32 * grow, f0=100, f1=36), s1)
        heart.notes.append((s1, 0.3, 36, 52))
    tr.add(heart)

    ping = Part("sonar", dur, pan=0.4, gain=0.7, wet=0.7)
    for start, f in [(7.0, 1180.0), (23.0, 980.0), (41.0, 1180.0), (59.0, 880.0)]:
        p = sonar_ping(f, 2.4, amp=0.07)
        ping.place(p, start)
    tr.add(ping)

    # Sparse dark arpeggio, drifting in during the second half of each chord.
    arp = Part("arp", dur, pan=0.3, gain=0.65, wet=0.55)
    for ci, ch in enumerate(prog):
        tones = [n + 12 for n in ch]
        t0 = ci * 4 * bar + 2 * bar
        for i in range(8):
            st = t0 + i * beat * 0.5
            if st >= dur - 0.4:
                break
            n = tones[i % 4] + (12 if i >= 6 else 0)
            arp.place(pluck(midi_to_freq(n), 0.9, amp=0.06, bright=0.9), st)
            arp.notes.append((st, 0.3, n, 56))
    tr.add(arp)

    # The Kestrel theme — a lonely line that never quite resolves.
    kestrel = Part("kestrel", dur, pan=-0.3, gain=0.62, wet=0.6)
    line = [(5.0, "E", 4, 3.5), (10.0, "G", 4, 2.8), (14.5, "B", 4, 4.0), (21.0, "A", 4, 3.2),
            (25.5, "G", 4, 3.0), (30.0, "E", 4, 4.5), (36.5, "C", 4, 3.0), (41.0, "B", 3, 5.0),
            (48.0, "E", 4, 6.5)]
    for st, name, octv, d in line:
        if st >= dur - d:
            break
        kestrel.place(lead(midi_to_freq(m(name, octv)), d, amp=0.095, bright=0.18, vib_rate=4.4), st)
        kestrel.notes.append((st, d, m(name, octv), 62))
    tr.add(kestrel)

    # Halftime pulse: rims and shakers creeping in, leaving the heartbeat alone.
    pulse = Part("pulse", dur, pan=0.0, gain=0.9, wet=0.2)
    nbars = int(dur / bar)
    for b in range(nbars):
        grow = min(1.0, 0.2 + 0.8 * (b / max(1, nbars // 2)))
        t0 = b * bar
        st = t0 + 2 * beat + 0.02
        pulse.place(snare(0.2, amp=0.15 * grow, tone=160), st)
        pulse.notes.append((st, 0.2, 38, 46))
        for i in range(8):
            pulse.place(shaker(0.07, amp=0.05 * grow), t0 + i * beat * 0.5)
        if b % 4 == 3:
            pulse.place(hat(0.06, amp=0.08 * grow, open_=True), t0 + 3 * beat)
    tr.add(pulse)

    # Pulsing filtered pad stabs — quiet motion under the pads.
    pulsepad = Part("pulsepad", dur, pan=0.25, gain=0.55, wet=0.45)
    for ci, ch in enumerate(prog):
        tones = ch[:3]
        for b in range(4):
            t0 = ci * 4 * bar + b * bar
            for k in range(4):
                st = t0 + k * beat
                if st >= dur - 0.3:
                    break
                n = tones[k % len(tones)]
                pulsepad.place(saw_stab(chord_of([n]), 0.28, amp=0.05, cutoff=950, decay=0.2), st)
                pulsepad.notes.append((st, 0.25, n, 50))
    tr.add(pulsepad)

    deep = Part("leviathan", dur, pan=-0.2, gain=1.0, wet=0.6)
    deep.place(growl(6.5, amp=0.10, base=46.0), 33.0)
    deep.place(growl(5.0, amp=0.07, base=58.0), 62.0)
    tr.add(deep)

    bed = Part("bed", dur, pan=0.0, gain=1.0, wet=0.3)
    bed.place(current(dur, amp=0.05, cutoff=210), 0)
    bed.place(bubbles(dur, 60, 0.6), 0)
    tr.add(bed)

    master = tr.mix(0.18)
    master = loopify_stereo(master, 2.5)
    write_ogg("ambient_dive.ogg", norm(master, 0.84), 5)
    for p in tr.parts:
        save_part_assets("dive", p.name, p.buf, p.notes, bpm)
    return tr


def build_boss():
    bpm = 110.0
    bar = 4 * 60.0 / bpm  # 2.1818 s
    nbars = 24
    dur = nbars * bar  # ~52.4 s
    tr = Track("boss", dur)
    eighth = bar / 8.0

    # Riff: E E G F | E E Bb A — E phrygian menace.
    riff_a = [m("E", 1), m("E", 1), m("G", 1), m("F", 1)]
    riff_b = [m("E", 1), m("E", 1), m("A", 1), m("G", 1)]
    bass = Part("bass", dur, pan=0.0, gain=1.05, wet=0.12)
    for b in range(nbars):
        seq = riff_a if (b // 2) % 2 == 0 else riff_b
        for i, n in enumerate(seq):
            start = b * bar + i * 2 * eighth
            bass.place(sub(midi_to_freq(n), eighth * 1.9, amp=0.5, punch=1.25), start)
            bass.notes.append((start, eighth * 1.6, n, 100))
    tr.add(bass)

    drums = Part("drums", dur, pan=0.0, gain=1.05, wet=0.08)
    for b in range(nbars):
        t0 = b * bar
        for k in range(4):
            kt = t0 + k * beat_of(bar)
            if not (b % 8 == 7 and k == 3):
                drums.place(kick(amp=0.78), kt)
                drums.notes.append((kt, 0.3, 36, 112))
        if b % 4 == 3:  # syncopated pickup before the downbeat
            drums.place(kick(amp=0.6), t0 + 3.5 * beat_of(bar))
            drums.notes.append((t0 + 3.5 * beat_of(bar), 0.3, 36, 90))
        for k in (1, 3):  # backbeat
            st = t0 + k * beat_of(bar)
            drums.place(snare(0.24, amp=0.5), st)
            drums.notes.append((st, 0.2, 38, 96))
            if b % 2 == 1:
                drums.place(clap(0.16, amp=0.35), st)
        for k in range(16):  # driving 16th shaker bed
            drums.place(shaker(0.06, amp=0.075 if k % 2 else 0.055), t0 + k * (eighth * 0.5))
        for k in range(8):
            st = t0 + k * eighth
            if k % 2 == 0:
                drums.place(hat(amp=0.14), st)
            elif b % 2 == 1:
                drums.place(hat(amp=0.18, open_=True), st)
            else:
                drums.place(hat(amp=0.15), st)
        if b and b % 4 == 0:
            drums.place(crash(1.7, amp=0.16), t0 + 0.01)
        if b % 8 == 7:
            for k, f in enumerate([110.0, 98.0, 82.4, 73.4]):
                drums.place(tom(f, amp=0.5), t0 + bar * 0.5 + k * eighth)
                drums.notes.append((t0 + bar * 0.5 + k * eighth, 0.3, 50 - k * 2, 88))
    tr.add(drums)

    stabs = Part("stabs", dur, pan=-0.25, gain=0.85, wet=0.4)
    stab_chords = [
        [m("E", 3), m("G", 3), m("B", 3), m("D", 4)],   # Em add b6 shadow
        [m("E", 3), m("B", 3), m("D", 4), m("G", 4)],   # brighter panic
    ]
    for b in range(nbars):
        if b % 2 == 1:
            start = b * bar + 2.5 * beat_of(bar)
            ch = stab_chords[(b // 2) % 2]
            stabs.place(saw_stab(chord_of(ch), 0.5, amp=0.24, cutoff=1600 * (1 + 0.3 * (b % 4 == 0))), start)
            for n in ch:
                stabs.notes.append((start, 0.4, n, 80))
    tr.add(stabs)

    # Fast 16th-note arp shimmer — mechanical, like a heartbeat on a monitor.
    arp = Part("arp", dur, pan=0.35, gain=0.55, wet=0.3)
    arp_tones = [m("E", 4), m("G", 4), m("B", 4), m("D", 5)]
    for b in range(nbars):
        t0 = b * bar
        for i in range(16):
            st = t0 + i * (bar / 16.0)
            n = arp_tones[(i * 5) % 4]
            amp = 0.045 if i % 4 else 0.07
            arp.place(saw_stab([n], bar / 16.0, amp=amp, cutoff=2600, decay=0.09), st)
            arp.notes.append((st, 0.1, n, 54))
    tr.add(arp)

    lead = Part("lead", dur, pan=0.3, gain=0.85, wet=0.5)
    # THE SIGNAL, distorted, announcing itself mid-fight.
    frag = [(16 * bar, 1.2, m("D", 4)), (16 * bar + 2 * beat_of(bar), 1.2, m("A", 4)),
            (17 * bar, 1.2, m("D", 5)), (17 * bar + 2 * beat_of(bar), 1.6, m("E", 5))]
    for start, d, n in frag:
        lead.place(saw_stab([n, n * 2], d, amp=0.16, cutoff=1100, decay=d * 0.4), start)
        lead.notes.append((start, d, n, 92))
    # Then the fight's own melody — a phrygian cry over the final bars.
    phrase = [(18 * bar, m("E", 5), 0.9), (18 * bar + 2 * beat_of(bar), m("G", 5), 0.9),
              (18 * bar + 4 * beat_of(bar), m("F", 5), 1.8), (19 * bar + 2 * beat_of(bar), m("E", 5), 0.9),
              (20 * bar, m("B", 4), 0.9), (20 * bar + 2 * beat_of(bar), m("D", 5), 0.9),
              (20 * bar + 4 * beat_of(bar), m("E", 5), 1.8), (22 * bar, m("G", 5), 1.8),
              (23 * bar, m("A", 5), 0.9), (23 * bar + 2 * beat_of(bar), m("B", 5), 2.2)]
    for start, n, d in phrase:
        lead.place(saw_stab([n, n * 1.004], d, amp=0.11, cutoff=1350, decay=d * 0.5), start)
        lead.notes.append((start, d, n, 90))
    tr.add(lead)

    fx = Part("fx", dur, pan=0.0, gain=1.0, wet=0.35)
    fx.place(riser(bar * 4, amp=0.16, f0=180, f1=1200), bar * 12)
    fx.place(growl(4.0, amp=0.13, base=44.0), bar * 19)
    fx.place(current(dur, amp=0.03, cutoff=700), 0)
    tr.add(fx)

    master = tr.mix(0.16)
    master = loopify_stereo(master, 2.0)
    write_ogg("music_boss.ogg", norm(master, 0.88), 5)
    for p in tr.parts:
        save_part_assets("boss", p.name, p.buf, p.notes, bpm)
    return tr


def beat_of(bar):
    return bar / 4.0


def build_victory():
    bpm = 72.0
    dur = 48.0
    tr = Track("victory", dur)
    beat = 60.0 / bpm
    bar = 4 * beat

    prog = [
        [m("C", 3), m("E", 3), m("G", 3), m("B", 3), m("D", 4)],  # Cmaj9
        [m("A", 2), m("C", 4), m("E", 4), m("G", 4)],             # Am9
        [m("F", 2), m("A", 3), m("C", 4), m("E", 4), m("G", 4)],  # Fmaj9
        [m("G", 2), m("D", 3), m("B", 3), m("D", 4)],             # Gsus-ish
    ]
    pad = Part("pad", dur, pan=0.0, gain=0.85, wet=0.5)
    for ci, ch in enumerate(prog):
        start = ci * 4 * bar
        pad.place(pad_chord(chord_of(ch), 4 * bar + 0.5, amp=0.17, bright=2600), start)
        for i, n in enumerate(ch):
            pad.notes.append((start + i * 0.12, 4 * bar, n, 68))
    tr.add(pad)

    piano = Part("piano", dur, pan=0.2, gain=0.9, wet=0.45)
    arp_pool = [[m("C", 4), m("E", 4), m("G", 4), m("D", 5)],
                [m("A", 3), m("C", 4), m("E", 4), m("G", 4)],
                [m("F", 3), m("C", 4), m("E", 4), m("A", 4)],
                [m("G", 3), m("B", 3), m("D", 4), m("G", 4)]]
    for ci in range(4):
        pool = arp_pool[ci]
        t0 = ci * 4 * bar
        for i in range(16):
            n = pool[i % 4] + (12 if (i % 8) > 5 else 0)
            start = t0 + i * 0.5 * beat
            piano.place(pluck(midi_to_freq(n), 1.6, amp=0.12, bright=1.1), start)
            piano.notes.append((start, 0.8, n, 72))
    tr.add(piano)

    # High glitter arpeggios — light returning to the water.
    glitter = Part("glitter", dur, pan=-0.35, gain=0.55, wet=0.6)
    for ci in range(4):
        pool = arp_pool[ci]
        t0 = ci * 4 * bar
        for i in range(28):
            st = t0 + i * beat * 0.25
            if st >= dur - 0.3:
                break
            n = pool[i % 4] + 12
            glitter.place(pluck(midi_to_freq(n), 0.8, amp=0.05, bright=1.35), st)
            glitter.notes.append((st, 0.25, n, 58))
    tr.add(glitter)

    # The melody at last — open, unafraid, above the chord sea.
    voice = Part("voice", dur, pan=0.25, gain=0.68, wet=0.55)
    line = [(2.0, "E", 5, 3.0), (7.0, "G", 5, 2.5), (12.0, "D", 5, 3.5), (17.0, "C", 5, 3.0),
            (22.0, "A", 4, 3.0), (27.0, "E", 5, 4.0), (34.0, "G", 5, 3.5), (39.0, "A", 5, 2.5),
            (43.0, "G", 5, 5.0)]
    for st, name, octv, d in line:
        if st >= dur - d:
            break
        voice.place(lead(midi_to_freq(m(name, octv)), d, amp=0.10, bright=0.3), st)
        voice.notes.append((st, d, m(name, octv), 68))
    tr.add(voice)

    # THE SIGNAL, resolved and at peace.
    bell = Part("bell", dur, pan=-0.3, gain=0.75, wet=0.65)
    motif = [m("D", 5), m("A", 4), m("D", 5), m("E", 5), m("G", 5)]
    tt = 2.0
    for n in motif:
        bell.place(pluck(midi_to_freq(n), 6.0, amp=0.15, bright=0.8), tt)
        bell.notes.append((tt, 1.8, n, 70))
        tt += 2.6
    tr.add(bell)

    subp = Part("sub", dur, pan=0.0, gain=0.9, wet=0.1)
    for ci, r in enumerate([m("C", 2), m("A", 1), m("F", 1), m("G", 1)]):
        start = ci * 4 * bar
        subp.place(sub(midi_to_freq(r), 4 * bar, amp=0.3, punch=0.7), start)
        subp.notes.append((start, 4 * bar, r, 80))
    tr.add(subp)

    # A light forward-moving groove — swimming toward the light.
    beat_part = Part("beat", dur, pan=0.0, gain=0.85, wet=0.2)
    for b in range(int(dur / bar) + 1):
        t0 = b * bar
        if t0 + 0.1 >= dur:
            break
        grow = 0.3 + 0.7 * min(1.0, t0 / 16.0)
        beat_part.place(kick(0.4, amp=0.42 * grow, f0=100, f1=42), t0 + 0.02)
        beat_part.notes.append((t0 + 0.02, 0.35, 36, 62))
        beat_part.place(kick(0.3, amp=0.3 * grow, f0=90, f1=40), t0 + 2 * beat + 0.02)
        beat_part.place(snare(0.22, amp=0.2 * grow, tone=200), t0 + beat + 0.02)
        for i in range(8):
            beat_part.place(shaker(0.07, amp=0.06 * grow), t0 + i * beat * 0.5)
        if b % 2 == 1:
            beat_part.place(hat(0.06, amp=0.09 * grow, open_=True), t0 + 1.5 * beat)
        if b % 4 == 0 and b:
            beat_part.place(crash(1.5, amp=0.08), t0 + 0.01)
    tr.add(beat_part)

    bed = Part("bed", dur, pan=0.0, gain=0.9, wet=0.3)
    bed.place(current(dur, amp=0.02, cutoff=420), 0)
    bed.place(bubbles(dur, 24, 0.35), 0)
    tr.add(bed)

    master = tr.mix(0.2)
    master = loopify_stereo(master, 2.5)
    write_ogg("music_victory.ogg", norm(master, 0.8), 5)
    for p in tr.parts:
        save_part_assets("victory", p.name, p.buf, p.notes, bpm)
    return tr


def build_story():
    """Cinematic cue: heartbeat, pressure swells, sparse piano. 64 s."""
    bpm = 60.0
    dur = 64.0
    tr = Track("story", dur)
    bar = 4.0

    prog = [
        [m("D", 2), m("F", 3), m("A", 3), m("E", 4)],
        [m("A", 1), m("F", 3), m("A", 3), m("D", 4)],
        [m("G", 2), m("B", 2), m("D", 3), m("F", 3)],
        [m("A", 1), m("D", 3), m("F", 3), m("E", 4)],
    ]
    pad = Part("pad", dur, pan=0.0, gain=0.85, wet=0.55)
    for ci, ch in enumerate(prog):
        start = ci * 4 * bar
        pad.place(pad_chord(chord_of(ch), 4 * bar + 0.6, amp=0.18, bright=1700), start)
        for i, n in enumerate(ch):
            pad.notes.append((start + i * 0.14, 4 * bar, n, 66))
    tr.add(pad)

    heart = Part("heartbeat", dur, pan=0.0, gain=1.05, wet=0.2)
    for i in range(int(dur / 2.0)):
        s0 = i * 2.0 + 0.02
        heart.place(kick(0.4, amp=0.42, f0=115, f1=40), s0)
        heart.notes.append((s0, 0.4, 36, 66))
        heart.place(kick(0.3, amp=0.26, f0=98, f1=36), s0 + 0.62)
        heart.notes.append((s0 + 0.62, 0.3, 36, 48))
    tr.add(heart)

    piano = Part("piano", dur, pan=0.25, gain=0.85, wet=0.6)
    sparse = [(3.0, m("D", 4)), (11.0, m("A", 4)), (19.5, m("F", 4)), (27.0, m("D", 4)),
              (35.0, m("E", 4)), (43.5, m("A", 3)), (51.0, m("D", 4)), (58.0, m("D", 5))]
    for start, n in sparse:
        piano.place(pluck(midi_to_freq(n), 4.5, amp=0.15, bright=0.75), start)
        piano.notes.append((start, 1.8, n, 68))
    tr.add(piano)

    # The lullaby: THE SIGNAL slowed to a mother's voice, half-remembered.
    lull = Part("lullaby", dur, pan=0.3, gain=0.68, wet=0.65)
    motif = [(4.0, "D", 5), (10.0, "A", 4), (16.5, "D", 5), (23.0, "E", 5),
             (34.0, "D", 5), (40.0, "A", 4), (46.5, "D", 5), (53.0, "F", 5)]
    for st, name, octv in motif:
        d = 4.5
        if st >= dur - d:
            break
        lull.place(lead(midi_to_freq(m(name, octv)), d, amp=0.085, bright=0.15, vib_rate=3.6), st)
        lull.notes.append((st, d, m(name, octv), 60))
    tr.add(lull)

    fx = Part("fx", dur, pan=-0.25, gain=1.0, wet=0.5)
    for start, amp in [(0.0, 0.5), (16.0, 0.42), (32.0, 0.5), (48.0, 0.55)]:
        fx.place(boom(2.2, amp=amp * 0.28, f=44.0), start)
    fx.place(riser(6.0, amp=0.10, f0=140, f1=900), 56.0)
    tr.add(fx)

    # A breath of high pad for width, like light filtering through water.
    padhi = Part("padhi", dur, pan=-0.2, gain=0.45, wet=0.55)
    for ci, ch in enumerate(prog):
        t0 = ci * 4 * bar
        padhi.place(pad_chord([f * 2 for f in chord_of(ch)], 4 * bar + 0.6, amp=0.07, bright=3000), t0)
        for n in ch[:3]:
            padhi.notes.append((t0, 4 * bar, n + 12, 40))
    tr.add(padhi)

    bed = Part("bed", dur, pan=0.0, gain=0.9, wet=0.35)
    bed.place(current(dur, amp=0.03, cutoff=240), 0)
    bed.place(bubbles(dur, 30, 0.4), 0)
    tr.add(bed)

    master = tr.mix(0.2)
    write_ogg("music_story.ogg", fade(norm(master, 0.82), 1.5), 5)
    for p in tr.parts:
        save_part_assets("story", p.name, p.buf, p.notes, bpm)
    return tr


def build_domain():
    """Domain boss: Genshin-style orchestra and choir crossed with Doom guitars."""
    bpm = 116.0
    bar = 4.0 * 60.0 / bpm
    nbars = 32
    dur = nbars * bar
    beat = 60.0 / bpm
    eighth = beat / 2.0
    sixteenth = beat / 4.0
    tr = Track("domain", dur)

    # D minor -> Bb -> F -> C, eight bars each.
    prog = [
        [m("D", 3), m("F", 3), m("A", 3), m("D", 4)],
        [34, 38, 41, 46],   # Bb
        [29, 33, 36, 41],   # F
        [36, 40, 43, 48],   # C
    ]
    roots = [38, 34, 29, 36]  # D2 Bb1 F1 C2

    # Strings: slow, wide, epic.
    strings = Part("strings", dur, pan=-0.2, gain=0.85, wet=0.55)
    for ci, ch in enumerate(prog):
        t0 = ci * 8 * bar
        strings.place(pad_chord(chord_of(ch), 8 * bar + 0.4, amp=0.14, bright=2400), t0)
        for n in ch:
            strings.notes.append((t0, 8 * bar, n, 60))
    tr.add(strings)

    # Choir an octave up.
    choir = Part("choir", dur, pan=0.2, gain=0.6, wet=0.6)
    for ci, ch in enumerate(prog):
        t0 = ci * 8 * bar
        choir.place(pad_chord([f * 2 for f in chord_of(ch)], 8 * bar + 0.4, amp=0.07, bright=3200), t0)
        for n in ch:
            choir.notes.append((t0, 8 * bar, n + 12, 45))
    tr.add(choir)

    # Piano arpeggios: the Genshin half.
    piano = Part("piano", dur, pan=0.3, gain=0.72, wet=0.5)
    for ci, ch in enumerate(prog):
        t0 = ci * 8 * bar
        tones = [n + 12 for n in ch]
        for i in range(64):
            st = t0 + i * (bar / 8.0)
            if st >= dur - 0.2:
                break
            n = tones[i % 4] + (12 if i % 16 == 15 else 0)
            piano.place(pluck(midi_to_freq(n), 1.3, amp=0.085, bright=1.15), st)
            piano.notes.append((st, 0.5, n, 58))
    tr.add(piano)

    # Taiko + kick build into double kick.
    drums = Part("drums", dur, pan=0.0, gain=1.0, wet=0.2)
    for b in range(nbars):
        t0 = b * bar
        if b >= 8:
            for k in (0, 2):
                drums.place(kick(0.5, amp=0.7, f0=110, f1=36), t0 + k * beat)
                drums.notes.append((t0 + k * beat, 0.4, 36, 110))
        if b >= 16:
            for k in range(8):
                drums.place(kick(0.3, amp=0.5, f0=120, f1=40), t0 + k * eighth)
            for k in (1, 3):
                drums.place(snare(0.24, amp=0.55), t0 + k * beat)
                drums.notes.append((t0 + k * beat, 0.2, 38, 96))
            for k in range(16):
                drums.place(shaker(0.05, amp=0.05), t0 + k * sixteenth)
        if b >= 8 and b % 2 == 0:
            for k in (0.0, 0.75):
                drums.place(tom(74.0, amp=0.45), t0 + k * bar)
        if b % 8 == 0:
            drums.place(crash(1.5, amp=0.16), t0 + 0.01)
    tr.add(drums)

    # Electric guitars from the midpoint: the Doom half.
    gtr = Part("guitar", dur, pan=-0.3, gain=0.8, wet=0.15)
    for b in range(16, nbars):
        t0 = b * bar
        root = roots[min(3, b // 8)]
        for i in range(8):
            st = t0 + i * eighth
            gtr.place(guitar(midi_to_freq(root), eighth * 0.95, amp=0.24, drive=5.6, cutoff=1900, palm=True), st)
            gtr.notes.append((st, eighth, root, 100))
        gtr.place(guitar(midi_to_freq(root + 7), bar * 0.55, amp=0.16, drive=5.0, cutoff=2100), t0)
    tr.add(gtr)

    # Lead: a broad orchestral melody, doubled by guitar in the climax.
    lead = Part("lead", dur, pan=0.25, gain=0.78, wet=0.45)
    melody = [74, 77, 81, 79, 77, 76, 74, 72]
    for b in range(8, nbars, 2):
        t0 = b * bar
        n = melody[(b // 2) % len(melody)]
        lead.place(pluck(midi_to_freq(n), bar * 1.5, amp=0.10, bright=1.25), t0)
        lead.notes.append((t0, bar, n, 88))
        if b >= 24:
            lead.place(guitar(midi_to_freq(n - 12), bar * 1.2, amp=0.12, drive=5.5, cutoff=2400), t0)
    tr.add(lead)

    # Impacts and risers.
    fx = Part("fx", dur, pan=0.0, gain=1.0, wet=0.3)
    for b in (0, 8, 16, 24):
        fx.place(boom(1.8, amp=0.28, f=40.0), b * bar)
    for b in (7, 15, 23, 31):
        fx.place(riser(bar, amp=0.13, f0=140, f1=1500), b * bar)
    tr.add(fx)

    master = tr.mix(0.16)
    master = loopify_stereo(master, 2.0)
    write_ogg("music_domain.ogg", norm(master, 0.90), 5)
    for p in tr.parts:
        save_part_assets("domain", p.name, p.buf, p.notes, bpm)
    return tr


def build_kaiju():
    """Doom Eternal-style kaiju theme: 152 BPM, drop B, double kick, blast beats."""
    bpm = 152.0
    bar = 4.0 * 60.0 / bpm
    nbars = 40
    dur = nbars * bar
    sixteenth = bar / 16.0
    eighth = bar / 8.0
    beat = bar / 4.0
    tr = Track("kaiju", dur)

    roots = [m("B", 1), m("B", 1), m("D", 2), m("E", 2)]
    riff_a = [0, 0, 0, 3, 0, 0, 5, 3, 0, 0, 0, 3, 7, 5, 3, 0]
    riff_b = [0, 0, 3, 0, 5, 0, 3, 0, 7, 5, 3, 0, 0, 3, 5, 7]
    chord_roots = [m("B", 1), m("D", 2), m("E", 2), m("B", 1)]

    # --- rhythm guitar: palm-muted 16ths, half-time breakdown.
    gtr = Part("guitar", dur, pan=-0.22, gain=0.95, wet=0.14)
    for b in range(nbars):
        t0 = b * bar
        if 24 <= b < 32:
            # Breakdown: slow, wide power chords.
            root = chord_roots[(b // 2) % 4]
            f = midi_to_freq(root)
            gtr.place(guitar(f, bar * 1.6, amp=0.5, drive=5.5, cutoff=1500), t0)
            gtr.notes.append((t0, bar, root, 108))
            gtr.notes.append((t0, bar, root + 7, 96))
        else:
            pattern = riff_a if (b // 4) % 2 == 0 else riff_b
            for i, step in enumerate(pattern):
                st = t0 + i * sixteenth
                n = roots[(b // 2) % 4] + step
                palm = step == 0
                gtr.place(guitar(midi_to_freq(n), sixteenth * 1.7, amp=0.30 if palm else 0.22,
                                 drive=5.2, cutoff=2000, palm=palm), st)
                if i % 2 == 0:
                    gtr.notes.append((st, sixteenth, n, 100 if palm else 82))
    tr.add(gtr)

    # --- bass: sub-octave push.
    bass = Part("bass", dur, pan=0.0, gain=1.0, wet=0.1)
    for b in range(nbars):
        t0 = b * bar
        root = roots[(b // 2) % 4]
        if 24 <= b < 32:
            bass.place(sub(midi_to_freq(root), bar * 1.5, amp=0.5, punch=1.0), t0)
            bass.notes.append((t0, bar, root, 100))
        else:
            for i in range(8):
                st = t0 + i * eighth
                bass.place(sub(midi_to_freq(root), eighth * 0.9, amp=0.46, punch=1.2), st)
                bass.notes.append((st, eighth * 0.8, root, 96))
    tr.add(bass)

    # --- drums: double kick, backbeat snare, blast fills, crashes.
    drums = Part("drums", dur, pan=0.0, gain=1.05, wet=0.08)
    for b in range(nbars):
        t0 = b * bar
        blast = b % 8 == 7
        if 24 <= b < 32:
            # Half-time breakdown.
            for k in (0, 2):
                drums.place(kick(0.4, amp=0.9, f0=120, f1=34), t0 + k * beat)
                drums.notes.append((t0 + k * beat, 0.3, 36, 120))
            drums.place(snare(0.3, amp=0.75), t0 + 2 * beat)
            drums.notes.append((t0 + 2 * beat, 0.2, 38, 112))
        else:
            # Double-kick 8ths.
            for k in range(8):
                st = t0 + k * eighth
                drums.place(kick(0.34, amp=0.7, f0=118, f1=36), st)
                drums.notes.append((st, 0.25, 36, 110))
            for k in (1, 3):
                st = t0 + k * beat
                drums.place(snare(0.22, amp=0.6), st)
                drums.notes.append((st, 0.2, 38, 102))
        # 16th shaker/ride bed.
        for k in range(16):
            drums.place(shaker(0.05, amp=0.06 if k % 2 else 0.045), t0 + k * sixteenth)
        for k in range(8):
            drums.place(hat(amp=0.10 if k % 2 else 0.13), t0 + k * eighth)
        if blast:
            for k in range(8):
                st = t0 + 2 * beat + k * (beat / 8.0)
                drums.place(snare(0.14, amp=0.45), st)
            for k, f in enumerate([120.0, 100.0, 84.0, 70.0]):
                drums.place(tom(f, amp=0.55), t0 + 3 * beat + k * (beat / 4.0))
                drums.notes.append((t0 + 3 * beat + k * (beat / 4.0), 0.2, 50 - k * 2, 100))
        if b % 4 == 0:
            drums.place(crash(1.5, amp=0.18), t0 + 0.01)
    tr.add(drums)

    # --- lead: THE SIGNAL, weaponised.
    lead = Part("lead", dur, pan=0.28, gain=0.8, wet=0.3)
    phrase = [(m("D", 5), 0.9), (m("A", 4), 0.7), (m("D", 5), 1.4), (m("E", 5), 2.0),
              (m("F", 5), 0.9), (m("E", 5), 0.9), (m("D", 5), 2.4)]
    for start_bar in (16, 32):
        t0 = start_bar * bar
        tt = t0
        for n, d in phrase:
            if tt >= dur - 0.4:
                break
            lead.place(guitar(midi_to_freq(n), d, amp=0.22, drive=6.0, cutoff=2600), tt)
            lead.notes.append((tt, d, n, 112))
            tt += d * 1.15
    # Dive-bomb riser into the breakdown and finale.
    for start_bar in (23, 31):
        t0 = start_bar * bar
        if t0 + bar < dur:
            dive = sweep(midi_to_freq(m("D", 5)), midi_to_freq(m("B", 2)), bar, 0.8)
            lead.place(np.tanh(dive * 3.0) * env_adsr(bar, 0.2, 0.3, 0.7, 0.4) * 0.16, t0)
    tr.add(lead)

    # --- dark choir pad under everything.
    pad = Part("choir", dur, pan=0.0, gain=0.6, wet=0.45)
    for ci, ch in enumerate([[m("B", 2), m("D", 3), m("F", 3), m("B", 3)],
                             [m("B", 2), m("D", 3), m("F", 3), m("A", 3)],
                             [m("G", 2), m("B", 2), m("D", 3), m("F", 3)],
                             [m("B", 2), m("D", 3), m("F", 3), m("B", 3)]]):
        start = ci * 10 * bar
        if start >= dur:
            break
        pad.place(pad_chord(chord_of(ch), min(10 * bar, dur - start), amp=0.10, bright=900), start)
        for n in ch:
            pad.notes.append((start, min(10 * bar, dur - start), n, 50))
    tr.add(pad)

    # --- impacts, risers, growls.
    fx = Part("fx", dur, pan=0.0, gain=1.0, wet=0.25)
    for bar_i in (0, 8, 16, 24, 32):
        t0 = bar_i * bar
        fx.place(boom(1.6, amp=0.30, f=38.0), t0)
    for bar_i in (15, 23, 31, 39):
        t0 = bar_i * bar
        if t0 + bar < dur:
            fx.place(riser(bar, amp=0.14, f0=120, f1=1600), t0)
    fx.place(growl(4.0, amp=0.20, base=38.0), 24 * bar)
    fx.place(growl(3.0, amp=0.18, base=44.0), 33 * bar)
    tr.add(fx)

    master = tr.mix(0.14)
    master = loopify_stereo(master, 2.0)
    write_ogg("music_kaiju.ogg", norm(master, 0.92), 5)
    for p in tr.parts:
        save_part_assets("kaiju", p.name, p.buf, p.notes, bpm)
    return tr


def build_ambience():
    dur = 30.0
    tr = Track("ambience", dur)
    bed = Part("bed", dur, pan=0.0, gain=1.0, wet=0.3)
    bed.place(sub(49.0, dur, amp=0.18, punch=0.5), 0)
    bed.place(current(dur, amp=0.05, cutoff=460), 0)
    bed.place(bubbles(dur, 34, 0.5), 0)
    tr.add(bed)
    master = tr.mix(0.25)
    master = loopify_stereo(master, 2.0)
    write_ogg("underwater_loop.ogg", norm(master, 0.6), 4)
    save_part_assets("ambience", "bed", bed.buf, [], 60.0)
    return tr


# ---------------------------------------------------------------- REAPER

def write_reaper_project(tracks_meta):
    """Minimal .rpp session: one track per stem, tempo from the busiest cue."""
    lines = ['<REAPER_PROJECT 0.1 "7.0/win64" 1730000000', '  RIPPLE 0', '  SAMPLERATE 44100 0 0',
             '  TEMPO 110 4 4']
    ti = 0
    for meta in tracks_meta:
        for stem in meta["stems"]:
            ti += 1
            dur = stem["dur"]
            lines.append('  <TRACK')
            lines.append(f'    NAME "{meta["name"]} :: {stem["part"]}"')
            lines.append('    <ITEM')
            lines.append(f'      POSITION {stem["pos"]}')
            lines.append(f'      LENGTH {dur:.3f}')
            lines.append(f'      NAME "{stem["part"]}"')
            lines.append('      SOFFS 0')
            lines.append('      PLAYRATE 1 1 0 -1 0 0.0025')
            lines.append('      <SOURCE WAVE')
            lines.append(f'        FILE "stems/{meta["name"]}__{stem["part"]}.wav"')
            lines.append('      >')
            lines.append('    >')
            lines.append('  >')
    lines.append('>')
    path = os.path.join(SCORE, "abyssal_score.rpp")
    os.makedirs(SCORE, exist_ok=True)
    with open(path, "w") as f:
        f.write("\n".join(lines) + "\n")
    print("reaper project:", path)


def main():
    os.makedirs(OUT, exist_ok=True)
    global IR
    print("building impulse response...")
    IR = make_ir()
    meta = []
    for fn, bpm in [(build_menu, 60.0), (build_dive, 66.0), (build_boss, 110.0),
                    (build_victory, 72.0), (build_story, 60.0), (build_kaiju, 152.0), (build_domain, 116.0),
                    (build_ambience, 60.0)]:
        tr = fn()
        stems = []
        for p in tr.parts:
            stems.append({"part": p.name, "pos": 0.0, "dur": len(p.buf) / SR})
        meta.append({"name": tr.name, "bpm": bpm, "stems": stems})
        print("built", tr.name)
    write_reaper_project(meta)
    print("score assets in", SCORE)


if __name__ == "__main__":
    main()
