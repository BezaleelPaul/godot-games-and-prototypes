#!/usr/bin/env python3
"""Generate Abyssal Frontier's procedural audio: SFX, ambience and music.

Everything is synthesized from scratch with numpy — no third-party samples.
WAV files for one-shots, OGG for looping music/ambience.
"""
import math
import os
import subprocess
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
RNG = np.random.default_rng(20261117)


def t(dur):
    return np.arange(int(SR * dur), dtype=np.float64) / SR


def sine(freq, dur, phase=0.0):
    return np.sin(2 * np.pi * freq * t(dur) + phase)


def sweep(f0, f1, dur, curve=0.35):
    tt = t(dur)
    f = f1 + (f0 - f1) * np.exp(-tt / max(0.001, dur * curve))
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def noise(dur):
    return RNG.normal(0, 1, int(SR * dur))


def lowpass(x, cutoff):
    alpha = 1.0 - math.exp(-2.0 * math.pi * cutoff / SR)
    out = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += alpha * (v - acc)
        out[i] = acc
    return out


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def env_ad(dur, attack=0.005, decay=0.2, power=2.0):
    tt = t(dur)
    a = np.clip(tt / max(attack, 1e-5), 0, 1)
    d = np.exp(-np.clip(tt - attack, 0, None) * (power / max(decay, 1e-4)))
    return a * d


def env_adsr(dur, a=0.01, d=0.1, s=0.7, r=0.3):
    n = int(SR * dur)
    e = np.ones(n) * s
    ai = max(1, int(a * SR))
    di = max(1, int(d * SR))
    ri = max(1, int(r * SR))
    e[:ai] = np.linspace(0, 1, ai)
    e[ai:ai + di] = np.linspace(1, s, di)[:max(0, len(e[ai:ai + di]))]
    e[-ri:] *= np.linspace(1, 0, ri)
    return e


def norm(x, peak=0.85):
    m = np.max(np.abs(x)) if len(x) else 0
    if m < 1e-9:
        return x
    return x / m * peak


def fade(x, seconds=0.01):
    n = min(len(x), int(SR * seconds))
    if n > 0:
        x[:n] *= np.linspace(0, 1, n)
        x[-n:] *= np.linspace(1, 0, n)
    return x


def loopify(x, seconds=2.0):
    """Crossfade the tail into the head for a seamless loop."""
    n = min(int(SR * seconds), len(x) // 3)
    if n <= 0:
        return x
    head = x[:n].copy()
    tail = x[-n:].copy()
    ramp = np.linspace(0, 1, n)
    x = x[:-n].copy()
    if x.ndim == 2:
        ramp = ramp[:, None]
    x[:n] = head * ramp + tail * (1 - ramp)
    return x


def write_wav(path, data, stereo=False):
    data = np.asarray(data)
    if data.ndim == 2:
        stereo = True
    if stereo and data.ndim == 1:
        data = np.stack([data, data], axis=1)
    data = np.clip(data, -1, 1)
    pcm = (data * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(2 if stereo else 1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def write_ogg(name, data, quality=4):
    wav_path = os.path.join(OUT, "_tmp.wav")
    write_wav(wav_path, data, stereo=True)
    ogg_path = os.path.join(OUT, name)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav_path, "-c:a", "libvorbis", "-q:a", str(quality), ogg_path], check=True)
    os.remove(wav_path)


def pad(dur, freqs, detune=0.0, wobble=0.15, amp=0.18):
    out = np.zeros(int(SR * dur))
    tt = t(dur)
    for i, f in enumerate(freqs):
        for k in (-1, 1):
            out += np.sin(2 * np.pi * f * (1 + k * detune) * tt + i * 1.3) * (amp / (1 + i * 0.4))
    out *= 1 + 0.25 * np.sin(2 * np.pi * wobble * tt)
    return out


def drone(dur, freq, amp=0.2):
    tt = t(dur)
    return (np.sin(2 * np.pi * freq * tt) * 0.7 + np.sin(2 * np.pi * freq * 2.003 * tt) * 0.2 + np.sin(2 * np.pi * freq * 0.5 * tt) * 0.25) * amp


def bubbles(dur, count=26, amp=0.05):
    out = np.zeros(int(SR * dur))
    for _ in range(count):
        start = RNG.integers(0, max(1, len(out) - int(SR * 0.25)))
        length = RNG.integers(int(SR * 0.03), int(SR * 0.12))
        f0 = RNG.uniform(500, 1500)
        f1 = f0 * RNG.uniform(1.3, 2.2)
        b = sweep(f0, f1, length / SR, 0.5)
        b *= np.exp(-np.linspace(0, 6, len(b))) * amp
        out[start:start + len(b)] += b
    return out


def build_sfx():
    os.makedirs(OUT, exist_ok=True)

    def save(name, data, peak=0.8):
        write_wav(os.path.join(OUT, name), fade(norm(data, peak), 0.005))

    save("ui_hover.wav", sine(1250, 0.05) * env_ad(0.05, 0.002, 0.02), 0.28)
    save("ui_click.wav", (sine(740, 0.09) + 0.5 * sine(1100, 0.09)) * env_ad(0.09, 0.002, 0.035), 0.5)
    save("ui_deny.wav", (sine(150, 0.26) + 0.4 * sine(97, 0.26)) * env_adsr(0.26, 0.005, 0.05, 0.6, 0.12), 0.55)
    save("upgrade.wav", sum(sine(f, 0.85) * np.roll(env_ad(0.85, 0.005, 0.25), int(SR * i * 0.08)) for i, f in enumerate([523.25, 659.25, 783.99, 1046.5])) * 0.25, 0.7)
    whoosh = sweep(1300, 180, 0.38) * env_ad(0.38, 0.003, 0.1) + lowpass(noise(0.38), 1800) * env_ad(0.38, 0.002, 0.06) * 0.4
    save("torpedo.wav", whoosh, 0.65)
    boom = sweep(95, 32, 0.9) * env_ad(0.9, 0.004, 0.35) + lowpass(noise(0.9), 500) * env_ad(0.9, 0.001, 0.18) * 0.9
    save("explosion.wav", boom, 0.85)
    clang = (sine(880, 0.18) + sine(1318, 0.18) * 0.6 + lowpass(noise(0.18), 4000) * 0.35) * env_ad(0.18, 0.001, 0.05)
    save("hit.wav", clang, 0.6)
    thud = (sine(78, 0.45) + sine(52, 0.45) * 0.7 + lowpass(noise(0.45), 300) * 0.6) * env_ad(0.45, 0.002, 0.14)
    save("damage.wav", thud, 0.8)
    ping = (sine(1046, 0.18) + 0.5 * sine(1568, 0.18)) * env_ad(0.18, 0.002, 0.05)
    save("pickup.wav", ping, 0.55)
    crunch = lowpass(noise(0.45), 2200) * env_ad(0.45, 0.002, 0.12) + sweep(220, 60, 0.45) * env_ad(0.45, 0.002, 0.15) * 0.7
    save("ore_break.wav", crunch, 0.7)
    shard = np.zeros(int(SR * 1.8))
    for i, f in enumerate([523.25, 783.99, 1046.5, 1318.5]):
        b = (sine(f, 1.8) + 0.4 * sine(f * 2.01, 1.8)) * np.roll(env_ad(1.8, 0.02, 0.5), int(SR * i * 0.15))
        shard += b
    save("shard.wav", shard * 0.3, 0.7)
    sonar = np.zeros(int(SR * 1.8))
    for i, gain in enumerate([1.0, 0.55, 0.3, 0.16, 0.08]):
        length = 1.8
        p = (sine(1180 * (1 - i * 0.02), length) + 0.3 * sine(1770 * (1 - i * 0.02), length)) * env_ad(length, 0.004, 0.25) * gain * 0.6
        start = int(SR * i * 0.28)
        sonar[start:] += p[:len(sonar) - start]
    save("sonar.wav", sonar * 0.5, 0.65)
    boost_snd = lowpass(noise(0.7), 900) * env_adsr(0.7, 0.03, 0.1, 0.8, 0.25) + sweep(300, 90, 0.7) * 0.25
    save("boost.wav", boost_snd, 0.55)
    save("interact.wav", (sine(660, 0.2) * np.roll(env_ad(0.2, 0.003, 0.06), int(SR * 0.08)) + sine(990, 0.2) * env_ad(0.2, 0.003, 0.06)) * 0.5, 0.45)
    alarm = np.zeros(int(SR * 0.75))
    for i, f in enumerate([880, 660, 880]):
        p = sine(f, 0.22) * env_adsr(0.22, 0.005, 0.03, 0.7, 0.06)
        alarm[int(SR * i * 0.24):int(SR * i * 0.24) + len(p)] += p * 0.7
    save("alarm.wav", alarm, 0.5)
    growl = np.zeros(int(SR * 1.9))
    tt = t(1.9)
    fm = np.sin(2 * np.pi * 62 * tt + 2.6 * np.sin(2 * np.pi * 7.5 * tt))
    growl += np.tanh(fm * 2.4) * env_adsr(1.9, 0.15, 0.4, 0.6, 0.6)
    growl += lowpass(noise(1.9), 220) * env_adsr(1.9, 0.2, 0.5, 0.4, 0.5) * 0.7
    save("boss_roar.wav", growl, 0.85)
    boss_hit = (sine(70, 0.5) + lowpass(noise(0.5), 800) * 0.8 + sine(180, 0.5) * 0.3) * env_ad(0.5, 0.002, 0.16)
    save("boss_hit.wav", boss_hit, 0.8)
    dive_snd = sweep(420, 48, 2.4, 0.6) * env_adsr(2.4, 0.08, 0.3, 0.6, 0.9) + bubbles(2.4, 18, 0.03)
    save("dive.wav", dive_snd, 0.7)
    death_snd = sweep(190, 32, 2.8, 0.7) * env_adsr(2.8, 0.01, 0.5, 0.6, 1.1) + lowpass(noise(2.8), 500) * env_ad(2.8, 0.02, 0.8) * 0.6
    save("death.wav", death_snd, 0.85)
    vic = np.zeros(int(SR * 4.2))
    tt = t(4.2)
    for i, f in enumerate([261.63, 329.63, 392.0, 523.25, 659.25]):
        e = np.roll(env_adsr(4.2, 0.02, 0.4, 0.55, 1.2), int(SR * i * 0.18))
        vic += (np.sin(2 * np.pi * f * tt) + 0.35 * np.sin(2 * np.pi * f * 2.001 * tt)) * e * 0.16
    vic += shuffle_shimmer(4.2) * 0.15
    save("victory.wav", vic, 0.75)


def shuffle_shimmer(dur):
    out = np.zeros(int(SR * dur))
    for i in range(14):
        f = RNG.uniform(1800, 5200)
        start = int(RNG.uniform(0, dur - 0.4) * SR)
        length = int(SR * RNG.uniform(0.08, 0.35))
        b = sine(f, length / SR)
        b = b[:length] * np.exp(-np.linspace(0, 7, len(b[:length]))) * 0.25
        out[start:start + len(b)] += b
    return out


def build_music():
    dur = 36.0
    tt = t(dur)

    # Menu: vast, cold, slow.
    menu = drone(dur, 55, 0.16) + drone(dur, 82.41, 0.09)
    menu += pad(dur, [110.0, 164.81, 220.0], 0.0009, 0.055, 0.10)
    menu += lowpass(noise(dur), 180) * 0.035 * (0.6 + 0.4 * np.sin(2 * np.pi * 0.02 * tt))
    menu += bubbles(dur, 40, 0.012)
    # Distant whale-like calls.
    for start, f0, f1 in [(4.0, 180, 120), (15.0, 140, 92), (27.0, 210, 150)]:
        length = 2.6
        seg = sweep(f0, f1, length, 0.7) * env_adsr(length, 0.4, 0.5, 0.5, 0.9) * 0.05
        s = int(start * SR)
        menu[s:s + len(seg)] += seg[:len(menu) - s]
    write_ogg("ambient_menu.ogg", loopify(stereoize(menu, 0.35), 2.5), 4)

    # Dive: deeper, more pressure and sonar pings.
    dive = drone(dur, 43.65, 0.20) + drone(dur, 65.41, 0.10) + drone(dur, 87.31, 0.05)
    dive += pad(dur, [87.31, 130.81, 174.61], 0.0012, 0.04, 0.08)
    current = lowpass(noise(dur), 260)
    dive += current * (0.04 + 0.02 * np.sin(2 * np.pi * 0.035 * tt))
    dive += bubbles(dur, 55, 0.02)
    for start in [5.0, 17.0, 29.0]:
        length = 1.8
        seg = (sine(1180, length) + 0.4 * sine(1770, length)) * env_ad(length, 0.01, 0.3) * 0.035
        s = int(start * SR)
        dive[s:s + len(seg)] += seg[:len(dive) - s]
    write_ogg("ambient_dive.ogg", loopify(stereoize(dive, 0.28), 2.5), 4)

    # Boss: pulsing, dissonant, relentless.
    bdur = 28.0
    btt = t(bdur)
    b = drone(bdur, 36.71, 0.24) + drone(bdur, 55.0, 0.12)
    b += pad(bdur, [73.42, 77.78, 110.0], 0.0015, 0.25, 0.06)
    # Heartbeat pulse.
    for i in range(int(bdur / 1.6)):
        start = int(i * 1.6 * SR)
        seg = (sine(54, 0.3) + sine(38, 0.3) * 0.8) * env_ad(0.3, 0.003, 0.1) * 0.35
        b[start:start + len(seg)] += seg[:len(b) - start]
        start2 = int((i * 1.6 + 0.32) * SR)
        seg2 = (sine(48, 0.24) + sine(33, 0.24) * 0.6) * env_ad(0.24, 0.003, 0.08) * 0.22
        b[start2:start2 + len(seg2)] += seg2[:len(b) - start2]
    # Noise hits and tension rises.
    for i in range(int(bdur / 2.8)):
        start = int((i * 2.8 + 0.8) * SR)
        seg = highpass(noise(0.3), 2500) * env_ad(0.3, 0.001, 0.08) * 0.06
        b[start:start + len(seg)] += seg[:len(b) - start]
    b += lowpass(noise(bdur), 900) * 0.02 * (0.3 + 0.7 * np.sin(2 * np.pi * 0.06 * btt))
    write_ogg("music_boss.ogg", loopify(stereoize(b, 0.4), 2.0), 4)

    # Victory: warm resolution.
    vdur = 24.0
    vtt = t(vdur)
    v = pad(vdur, [130.81, 164.81, 196.0, 261.63, 329.63], 0.0008, 0.08, 0.09)
    v += drone(vdur, 65.41, 0.06)
    v += shuffle_shimmer(vdur) * 0.05
    v += lowpass(noise(vdur), 400) * 0.012
    write_ogg("music_victory.ogg", loopify(stereoize(v, 0.45), 2.5), 4)

    # Underwater ambience bed.
    adur = 30.0
    a = drone(adur, 49.0, 0.10) + drone(adur, 73.42, 0.05)
    a += lowpass(noise(adur), 500) * 0.04
    a += bubbles(adur, 32, 0.018)
    write_ogg("underwater_loop.ogg", loopify(stereoize(a, 0.4), 2.0), 3)


def stereoize(x, width=0.3):
    left = x * (1.0 + width * 0.2)
    right = np.roll(x, 211) * (1.0 - width * 0.1)
    # Decorrelate with filtered noise for width.
    lfo = np.sin(2 * np.pi * 0.05 * t(len(x) / SR))
    left = x * (1 + width * lfo)
    right = x * (1 - width * lfo)
    return np.stack([left, right], axis=1)


if __name__ == "__main__":
    build_sfx()
    build_music()
    print("audio written to", os.path.abspath(OUT))
    for f in sorted(os.listdir(OUT)):
        print("  ", f, os.path.getsize(os.path.join(OUT, f)) // 1024, "KB")
