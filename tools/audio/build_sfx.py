#!/usr/bin/env python3
"""Synthesise the impact/atmosphere sounds the game was missing.

Everything is generated from oscillators and shaped noise, so there are no
licensing questions and every file can be re-tuned by editing a number here.

    python3 tools/audio/build_sfx.py

Writes 22.05 kHz mono 16-bit WAVs into assets/audio/.
"""
import os
import wave

import numpy as np
from scipy import signal

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..",
                   "abyssal_frontier", "assets", "audio")


def write(name, x, peak=0.9):
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x))
    if m > 0:
        x = x / m * peak
    pcm = (x * 32767).astype(np.int16)
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print(f"  {name:18s} {len(x) / SR:4.2f}s")


def hull_hit():
    """Low thud + metallic ring + a burst of noise. Volume in game scales it."""
    n = int(SR * 0.55)
    t = np.arange(n) / SR
    thud = np.sin(2 * np.pi * 46 * t) * np.exp(-t * 9.0)
    thud += np.sin(2 * np.pi * 92 * t) * np.exp(-t * 13.0) * 0.35
    ring = (np.sin(2 * np.pi * 421 * t) * 0.17
            + np.sin(2 * np.pi * 733 * t) * 0.11
            + np.sin(2 * np.pi * 1187 * t) * 0.06) * np.exp(-t * 6.5)
    noise = np.random.randn(n)
    b, a = signal.butter(4, 1600 / (SR / 2), "low")
    noise = signal.lfilter(b, a, noise) * np.exp(-t * 28.0) * 0.55
    x = thud + ring + noise
    x[-200:] *= np.linspace(1, 0, 200)
    return x


def hull_scrape():
    """Metal sliding along rock: band-passed noise with a scraping tremolo."""
    n = int(SR * 0.5)
    t = np.arange(n) / SR
    noise = np.random.randn(n)
    b, a = signal.butter(3, [420 / (SR / 2), 3600 / (SR / 2)], "band")
    x = signal.lfilter(b, a, noise)
    tremor = 0.55 + 0.45 * np.sin(2 * np.pi * 27 * t + np.sin(2 * np.pi * 7 * t))
    x *= tremor * np.exp(-t * 6.0) * 0.7
    ring = np.sin(2 * np.pi * 640 * t) * np.exp(-t * 9.0) * 0.12
    x += ring
    x[-200:] *= np.linspace(1, 0, 200)
    return x


def creak():
    """Hull groan under pressure: a detuned saw through a resonant band with a
    slow pitch sag, which is roughly what stressed steel sounds like."""
    n = int(SR * 1.7)
    t = np.arange(n) / SR
    f0 = 78.0 * (1.0 - 0.16 * (t / t[-1])) * (1.0 + 0.025 * np.sin(2 * np.pi * 0.8 * t))
    phase = 2 * np.pi * np.cumsum(f0) / SR
    saw = signal.sawtooth(phase)
    b, a = signal.butter(3, [220 / (SR / 2), 1500 / (SR / 2)], "band")
    x = signal.lfilter(b, a, saw)
    env = np.minimum(1.0, t * 6.0) * np.exp(-t * 1.4)
    env *= 0.75 + 0.25 * np.sin(2 * np.pi * 4.3 * t)
    x *= env * 0.6
    x += np.sin(2 * np.pi * 1240 * t) * np.exp(-t * 3.0) * 0.05
    x[-400:] *= np.linspace(1, 0, 400)
    return x


def engine_loop(dur=2.0):
    """Seamless thruster hum. Every partial is an integer number of cycles per
    loop, and the noise bed is generated in the frequency domain, so the loop
    point is inaudible."""
    n = int(SR * dur)
    idx = np.arange(n)

    def tone(freq, amp, phase=0.0):
        k = max(1, round(freq * n / SR))
        return np.sin(2 * np.pi * k * idx / n + phase) * amp

    x = tone(38, 0.55) + tone(76, 0.26) + tone(114, 0.13) + tone(152, 0.075)
    x += tone(19, 0.18)

    spec = np.fft.rfft(np.random.randn(n))
    freqs = np.fft.rfftfreq(n, 1 / SR)
    spec *= 1.0 / (1.0 + (freqs / 240.0) ** 2)
    bed = np.fft.irfft(spec, n)
    bed /= max(1e-9, np.max(np.abs(bed)))
    lfo = 0.82 + 0.18 * np.sin(2 * np.pi * 0.5 * idx / n)
    return x * lfo + bed * 0.28


def sonar_echo():
    """Ping plus two decaying water echoes, so a scan sounds like it travels."""
    n = int(SR * 2.4)
    x = np.zeros(n)

    def ping(at, gain, cutoff):
        m = int(SR * 0.16)
        t = np.arange(m) / SR
        s = np.sin(2 * np.pi * 1150 * t) * np.exp(-t * 17.0)
        s += np.sin(2 * np.pi * 2300 * t) * np.exp(-t * 26.0) * 0.25
        b, a = signal.butter(2, cutoff / (SR / 2), "low")
        s = signal.lfilter(b, a, s)
        start = int(at * SR)
        end = min(n, start + m)
        x[start:end] += s[:end - start] * gain

    ping(0.00, 1.0, 5200)
    ping(0.42, 0.42, 2400)
    ping(0.92, 0.18, 1300)
    ping(1.55, 0.07, 800)
    return x


def main():
    os.makedirs(OUT, exist_ok=True)
    print("synthesising:")
    write("hull_hit.wav", hull_hit())
    write("hull_scrape.wav", hull_scrape())
    write("creak.wav", creak())
    write("engine_loop.wav", engine_loop(), peak=0.8)
    write("sonar_echo.wav", sonar_echo())
    print("done")


if __name__ == "__main__":
    main()
