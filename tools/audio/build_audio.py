#!/usr/bin/env python3
"""Generate CC0 1.0 procedural WAV assets for Kedai Mamak.

Every clip is mono 16-bit PCM at 22050 Hz (ideal for Godot AudioStreamPlayer3D
spatialization and compact PCK size). All looping clips are crossfaded at the
seam so they loop cleanly without clicks.

License: CC0 1.0 Universal (Public Domain Dedication).
"""
from __future__ import annotations

import math
import os
import wave
from pathlib import Path

import numpy as np

SR = 22050
RNG = np.random.default_rng(20261212)


def _fft_bandpass(sig: np.ndarray, lo_hz: float, hi_hz: float, sr: int = SR) -> np.ndarray:
    n = len(sig)
    spec = np.fft.rfft(sig)
    freqs = np.fft.rfftfreq(n, 1.0 / sr)
    mask = np.ones_like(freqs)
    if lo_hz > 0.0:
        lo_w = max(lo_hz * 0.25, 10.0)
        mask *= 1.0 / (1.0 + np.exp(-(freqs - lo_hz) / lo_w))
    if hi_hz < sr * 0.5:
        hi_w = max(hi_hz * 0.18, 20.0)
        mask *= 1.0 / (1.0 + np.exp((freqs - hi_hz) / hi_w))
    return np.fft.irfft(spec * mask, n=n)


def _pink_noise(n: int) -> np.ndarray:
    white = RNG.standard_normal(n)
    spec = np.fft.rfft(white)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    freqs[0] = 1.0
    spec /= np.sqrt(freqs)
    spec[0] = 0.0
    out = np.fft.irfft(spec, n=n)
    return out / (np.max(np.abs(out)) + 1e-9)


def _make_seamless_loop(sig: np.ndarray, fade_s: float = 0.25) -> np.ndarray:
    fade = min(int(fade_s * SR), len(sig) // 4)
    if fade < 8:
        return sig
    body = sig[:-fade].copy()
    tail = sig[-fade:]
    t = np.linspace(0.0, 1.0, fade, endpoint=False)
    # Equal-power crossfade keeps ambient loudness constant across seam.
    body[:fade] = body[:fade] * np.sin(0.5 * np.pi * t) + tail * np.cos(0.5 * np.pi * t)
    return body


def _env_ad(n: int, attack_s: float, decay_s: float) -> np.ndarray:
    t = np.arange(n) / SR
    att = np.clip(t / max(attack_s, 1e-4), 0.0, 1.0)
    dec = np.exp(-np.maximum(0.0, t - attack_s) / max(decay_s, 1e-4))
    return att * dec


def _soft_clip(sig: np.ndarray, peak: float = 0.88) -> np.ndarray:
    sig = sig - np.mean(sig)
    m = np.max(np.abs(sig))
    if m > 1e-9:
        sig = sig / m * peak
    return np.tanh(sig * 1.12) / math.tanh(1.12) * peak


def _write_wav(path: Path, sig: np.ndarray, peak: float = 0.85) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    sig = _soft_clip(sig, peak)
    # Tiny edge fade on non-loop clips is handled by callers; clamp to int16.
    pcm = np.clip(sig * 32767.0, -32767, 32767).astype(np.int16)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def _end_fade(sig: np.ndarray, fade_in_s: float = 0.004, fade_out_s: float = 0.015) -> np.ndarray:
    out = sig.copy()
    fi = min(int(fade_in_s * SR), len(out) // 3)
    fo = min(int(fade_out_s * SR), len(out) // 3)
    if fi > 1:
        out[:fi] *= np.linspace(0.0, 1.0, fi)
    if fo > 1:
        out[-fo:] *= np.linspace(1.0, 0.0, fo)
    return out


# ---------------- SFX ----------------

def gen_sizzle_loop() -> np.ndarray:
    dur = 3.5
    n = int(dur * SR)
    white = RNG.standard_normal(n)
    hiss_mid = _fft_bandpass(white, 1600, 4800) * 0.55
    hiss_hi = _fft_bandpass(RNG.standard_normal(n), 4500, 9500) * 0.45
    t = np.arange(n) / SR
    # Slow organic oil-heat shimmer + random fat crackle pops.
    shimmer = 0.78 + 0.22 * np.sin(2 * np.pi * 1.3 * t) * np.cos(2 * np.pi * 0.7 * t)
    pops = np.zeros(n)
    for _ in range(95):
        idx = int(RNG.integers(0, n - 400))
        plen = int(RNG.integers(50, 220))
        pop_env = np.exp(-np.arange(plen) / (plen * 0.22))
        pops[idx : idx + plen] += RNG.standard_normal(plen) * pop_env * RNG.uniform(0.35, 1.0)
    pops = _fft_bandpass(pops, 2200, 9000) * 0.65
    burner = _fft_bandpass(_pink_noise(n), 90, 260) * 0.16
    sig = (hiss_mid + hiss_hi) * shimmer + pops + burner
    return _make_seamless_loop(sig, 0.30)


def gen_sizzle_drop() -> np.ndarray:
    n = int(0.65 * SR)
    t = np.arange(n) / SR
    slap = _fft_bandpass(RNG.standard_normal(n), 120, 700) * _env_ad(n, 0.004, 0.045) * 0.9
    burst = _fft_bandpass(RNG.standard_normal(n), 1800, 8800) * _env_ad(n, 0.015, 0.24)
    crackle = _fft_bandpass(RNG.standard_normal(n), 4200, 9600) * np.exp(-t / 0.16) * (0.6 + 0.4 * np.sin(2 * np.pi * 24 * t))
    return _end_fade(slap + burst * 0.95 + crackle * 0.55, 0.003, 0.04)


def gen_dough_knead() -> np.ndarray:
    n = int(0.34 * SR)
    t = np.arange(n) / SR
    # Soft damped low thud + wet dough fold noise.
    freq = 145.0 * np.exp(-t * 9.5) + 58.0
    phase = 2 * np.pi * np.cumsum(freq) / SR
    thud = np.sin(phase) * _env_ad(n, 0.008, 0.075) * 0.85
    fold = _fft_bandpass(RNG.standard_normal(n), 320, 1400) * _env_ad(n, 0.018, 0.085) * 0.65
    # Slight second pat as dough folds back.
    shift = int(0.11 * SR)
    pat = np.zeros(n)
    pat[shift:] = _fft_bandpass(RNG.standard_normal(n - shift), 240, 1100) * _env_ad(n - shift, 0.010, 0.055) * 0.42
    return _end_fade(thud + fold + pat, 0.003, 0.03)


def gen_dough_slap() -> np.ndarray:
    n = int(0.38 * SR)
    t = np.arange(n) / SR
    # Air toss whoosh leading into crisp counter slap at 0.09s.
    whoosh_env = np.exp(-((t - 0.06) / 0.045) ** 2)
    whoosh = _fft_bandpass(RNG.standard_normal(n), 280, 1100) * whoosh_env * 0.45
    slap_t = np.maximum(0.0, t - 0.095)
    mask = (t >= 0.095).astype(float)
    slap_body = np.sin(2 * np.pi * (190.0 * np.exp(-slap_t * 14.0) + 75.0) * slap_t) * np.exp(-slap_t / 0.045) * mask
    slap_snap = _fft_bandpass(RNG.standard_normal(n), 600, 3200) * np.exp(-slap_t / 0.025) * mask * 0.95
    return _end_fade(whoosh + slap_body * 0.85 + slap_snap, 0.005, 0.035)


def gen_spatula_flip() -> np.ndarray:
    n = int(0.48 * SR)
    t = np.arange(n) / SR
    # Metallic scrape (0.00..0.18s) + soft flip whoosh + batter land (0.29s).
    scrape_env = np.exp(-((t - 0.07) / 0.055) ** 2)
    metal = (
        np.sin(2 * np.pi * 2140 * t) * 0.35
        + np.sin(2 * np.pi * 3420 * t) * 0.25
        + np.sin(2 * np.pi * 5180 * t) * 0.18
    ) * scrape_env
    friction = _fft_bandpass(RNG.standard_normal(n), 1800, 6200) * scrape_env * 0.65
    land_t = np.maximum(0.0, t - 0.27)
    land_mask = (t >= 0.27).astype(float)
    land = (
        np.sin(2 * np.pi * 135 * land_t) * np.exp(-land_t / 0.04) * 0.55
        + _fft_bandpass(RNG.standard_normal(n), 1500, 6500) * np.exp(-land_t / 0.08) * 0.45
    ) * land_mask
    return _end_fade(metal + friction + land, 0.003, 0.03)


def gen_plate_clink() -> np.ndarray:
    n = int(0.32 * SR)
    t = np.arange(n) / SR
    # Enamelware plate resonant modes + crisp contact transient.
    modes = [(1180.0, 0.55, 0.085), (2390.0, 0.42, 0.065), (3810.0, 0.30, 0.045), (5240.0, 0.18, 0.030)]
    sig = np.zeros(n)
    for f, amp, dec in modes:
        sig += np.sin(2 * np.pi * f * t + RNG.uniform(0, 2 * np.pi)) * amp * np.exp(-t / dec)
    click = _fft_bandpass(RNG.standard_normal(n), 2000, 8500) * _env_ad(n, 0.001, 0.012) * 0.65
    return _end_fade(sig + click, 0.001, 0.025)


def gen_sink_water_loop() -> np.ndarray:
    dur = 3.0
    n = int(dur * SR)
    t = np.arange(n) / SR
    stream = _fft_bandpass(RNG.standard_normal(n), 450, 2900)
    mod = 0.72 + 0.18 * np.sin(2 * np.pi * 0.85 * t) + 0.10 * np.sin(2 * np.pi * 2.1 * t)
    low_slosh = _fft_bandpass(_pink_noise(n), 180, 620) * (0.6 + 0.4 * np.cos(2 * np.pi * 1.4 * t))
    # Subtle water droplets.
    drops = np.zeros(n)
    for _ in range(18):
        idx = int(RNG.integers(0, n - 800))
        dl = 600
        dt = np.arange(dl) / SR
        f0 = RNG.uniform(750, 1450)
        freq = f0 * (1.0 + 3.2 * dt)
        drops[idx : idx + dl] += np.sin(2 * np.pi * np.cumsum(freq) / SR) * np.exp(-dt / 0.012) * 0.18
    return _make_seamless_loop(stream * mod * 0.75 + low_slosh * 0.35 + drops, 0.30)


def gen_sink_scrub() -> np.ndarray:
    n = int(0.36 * SR)
    t = np.arange(n) / SR
    # Two brisk sponge sweeps back-and-forth.
    env = np.exp(-((t - 0.09) / 0.055) ** 2) + 0.9 * np.exp(-((t - 0.24) / 0.06) ** 2)
    scrub = _fft_bandpass(RNG.standard_normal(n), 1100, 4200) * env
    splash = _fft_bandpass(RNG.standard_normal(n), 500, 1800) * env * 0.45
    return _end_fade(scrub + splash, 0.005, 0.03)


def gen_pos_beep() -> np.ndarray:
    n = int(0.13 * SR)
    t = np.arange(n) / SR
    env = np.clip(t / 0.005, 0.0, 1.0) * np.clip((0.12 - t) / 0.018, 0.0, 1.0)
    sig = (np.sin(2 * np.pi * 1860 * t) + 0.12 * np.sin(2 * np.pi * 3720 * t)) * env
    return _end_fade(sig, 0.002, 0.01)


def gen_pos_qr_beep() -> np.ndarray:
    n = int(0.28 * SR)
    t = np.arange(n) / SR
    sig = np.zeros(n)
    # Crisp two-tone DuitNow QR payment chime (G6 -> C7).
    for start, dur, freq in [(0.0, 0.10, 1568.0), (0.105, 0.155, 2093.0)]:
        local = t - start
        m = (local >= 0.0) & (local <= dur)
        env = np.clip(local / 0.005, 0.0, 1.0) * np.exp(-np.maximum(0.0, local - 0.01) / (dur * 0.45)) * m
        sig += (np.sin(2 * np.pi * freq * np.maximum(0.0, local)) + 0.14 * np.sin(2 * np.pi * freq * 2.0 * np.maximum(0.0, local))) * env
    return _end_fade(sig, 0.002, 0.015)


def gen_cash_drawer() -> np.ndarray:
    n = int(0.58 * SR)
    t = np.arange(n) / SR
    # Mechanical slide + latch click + bright register bell.
    slide = _fft_bandpass(RNG.standard_normal(n), 350, 2600) * _env_ad(n, 0.01, 0.09) * 0.55
    bell_t = np.maximum(0.0, t - 0.065)
    bell_m = (t >= 0.065).astype(float)
    bell = np.zeros(n)
    for f, amp, dec in [(2480.0, 0.65, 0.24), (3740.0, 0.38, 0.18), (5010.0, 0.24, 0.12), (6250.0, 0.14, 0.08)]:
        bell += np.sin(2 * np.pi * f * bell_t) * amp * np.exp(-bell_t / dec) * bell_m
    return _end_fade(slide + bell, 0.002, 0.03)


def gen_receipt_printer() -> np.ndarray:
    n = int(0.64 * SR)
    t = np.arange(n) / SR
    # Thermal stepper pulse train (0..0.44s) + crisp paper tear (0.48..0.60s).
    feed_mask = (t < 0.44).astype(float)
    pulses = 0.55 + 0.45 * np.sign(np.sin(2 * np.pi * 16.0 * t))
    motor = (np.sin(2 * np.pi * 260 * t) * 0.35 + np.sin(2 * np.pi * 520 * t) * 0.25) * pulses * feed_mask
    paper = _fft_bandpass(RNG.standard_normal(n), 1500, 6200) * (0.4 + 0.6 * pulses) * feed_mask * 0.45
    tear_env = np.exp(-((t - 0.52) / 0.032) ** 2)
    tear = _fft_bandpass(RNG.standard_normal(n), 2200, 8200) * tear_env * 0.95
    return _end_fade(motor + paper + tear, 0.004, 0.025)


def gen_coin_change() -> np.ndarray:
    n = int(0.30 * SR)
    t = np.arange(n) / SR
    sig = np.zeros(n)
    for onset, base_f, amp in [(0.005, 4250.0, 0.85), (0.055, 5120.0, 0.70), (0.115, 4680.0, 0.50)]:
        lt = np.maximum(0.0, t - onset)
        m = (t >= onset).astype(float)
        coin = (
            np.sin(2 * np.pi * base_f * lt) * 0.6
            + np.sin(2 * np.pi * base_f * 1.48 * lt) * 0.4
            + np.sin(2 * np.pi * base_f * 2.09 * lt) * 0.22
        ) * np.exp(-lt / 0.045) * m * amp
        sig += coin
    return _end_fade(sig, 0.001, 0.02)


def gen_sign_flip() -> np.ndarray:
    n = int(0.44 * SR)
    t = np.arange(n) / SR
    # Wood/metal sign clack + subtle welcoming brass shop chime.
    clack = _fft_bandpass(RNG.standard_normal(n), 320, 2400) * _env_ad(n, 0.003, 0.038) * 0.85
    thump = np.sin(2 * np.pi * 165 * t) * _env_ad(n, 0.002, 0.045) * 0.65
    ct = np.maximum(0.0, t - 0.05)
    cm = (t >= 0.05).astype(float)
    chime = (
        np.sin(2 * np.pi * 1318.5 * ct) * np.exp(-ct / 0.19) * 0.42
        + np.sin(2 * np.pi * 1975.5 * ct) * np.exp(-ct / 0.14) * 0.24
    ) * cm
    return _end_fade(clack + thump + chime, 0.002, 0.03)


def gen_ticket_clip() -> np.ndarray:
    n = int(0.22 * SR)
    t = np.arange(n) / SR
    paper = _fft_bandpass(RNG.standard_normal(n), 1800, 6800) * _env_ad(n, 0.004, 0.045) * 0.75
    ct = np.maximum(0.0, t - 0.055)
    cm = (t >= 0.055).astype(float)
    clip = (np.sin(2 * np.pi * 2950 * ct) * 0.5 + np.sin(2 * np.pi * 4480 * ct) * 0.35) * np.exp(-ct / 0.022) * cm
    return _end_fade(paper + clip, 0.002, 0.02)


def gen_lorry_engine_loop() -> np.ndarray:
    dur = 2.8
    n = int(dur * SR)
    t = np.arange(n) / SR
    # Diesel light-truck idle/drive rumble.
    chug = 0.72 + 0.28 * np.sin(2 * np.pi * 11.5 * t)
    sig = (
        np.sin(2 * np.pi * 42.0 * t) * 0.55
        + np.sin(2 * np.pi * 84.0 * t + 0.4) * 0.42
        + np.sin(2 * np.pi * 126.0 * t + 0.9) * 0.25
        + np.sin(2 * np.pi * 168.0 * t) * 0.14
    ) * chug
    rattle = _fft_bandpass(RNG.standard_normal(n), 90, 420) * (0.65 + 0.35 * np.sin(2 * np.pi * 23.0 * t)) * 0.52
    return _make_seamless_loop(sig + rattle, 0.30)


def gen_lorry_reverse_beep() -> np.ndarray:
    dur = 1.0
    n = int(dur * SR)
    t = np.arange(n) / SR
    on = (t < 0.42).astype(float)
    # Smooth 8ms edges on the pulse.
    ramp = np.clip(t / 0.008, 0.0, 1.0) * np.clip((0.42 - t) / 0.008, 0.0, 1.0) * on
    sig = (np.sin(2 * np.pi * 1180 * t) + 0.16 * np.sin(2 * np.pi * 2360 * t)) * ramp
    return sig


def gen_crate_thud() -> np.ndarray:
    n = int(0.34 * SR)
    t = np.arange(n) / SR
    freq = 115.0 * np.exp(-t * 14.0) + 46.0
    thud = np.sin(2 * np.pi * np.cumsum(freq) / SR) * _env_ad(n, 0.004, 0.085) * 0.95
    cardboard = _fft_bandpass(RNG.standard_normal(n), 180, 950) * _env_ad(n, 0.003, 0.055) * 0.65
    return _end_fade(thud + cardboard, 0.002, 0.03)


def _synth_vowel(dur: float, f0_start: float, f0_end: float, formants: list[tuple[float, float, float]]) -> np.ndarray:
    n = int(dur * SR)
    t = np.arange(n) / SR
    f0 = np.linspace(f0_start, f0_end, n)
    phase = 2 * np.pi * np.cumsum(f0) / SR
    # Warm glottal pulse approximation (bandlimited saw-like harmonic series).
    glottal = np.zeros(n)
    for h in range(1, 16):
        glottal += np.sin(h * phase) / (h ** 1.15)
    # Resonant formant shaping in frequency domain.
    spec = np.fft.rfft(glottal)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    resp = np.zeros_like(freqs)
    for fc, bw, gain in formants:
        resp += gain / (1.0 + ((freqs - fc) / (bw * 0.5)) ** 2)
    voiced = np.fft.irfft(spec * resp, n=n)
    env = np.clip(t / 0.022, 0.0, 1.0) * np.clip((dur - t) / 0.035, 0.0, 1.0)
    return voiced * env


def gen_terima_kasih() -> np.ndarray:
    """Warm stylized 5-syllable 'Te-ri-ma ka-sih' voice cue (CC0 procedural)."""
    # Syllables: Te (ə), ri (i), ma (a), [tiny gap], ka (a), sih (i + soft s/h)
    parts: list[np.ndarray] = []
    # Te
    t_burst = _fft_bandpass(RNG.standard_normal(int(0.025 * SR)), 1800, 5000) * _env_ad(int(0.025 * SR), 0.002, 0.008) * 0.25
    parts.append(t_burst)
    parts.append(_synth_vowel(0.11, 185, 195, [(500, 90, 1.0), (1450, 130, 0.65), (2550, 180, 0.3)]))
    # ri
    parts.append(_synth_vowel(0.13, 198, 222, [(320, 80, 1.0), (2200, 160, 0.72), (2950, 200, 0.35)]))
    # ma
    parts.append(_synth_vowel(0.16, 218, 195, [(720, 110, 1.0), (1220, 140, 0.78), (2500, 190, 0.3)]))
    # tiny word pause
    parts.append(np.zeros(int(0.055 * SR)))
    # ka
    k_burst = _fft_bandpass(RNG.standard_normal(int(0.028 * SR)), 1200, 3600) * _env_ad(int(0.028 * SR), 0.002, 0.010) * 0.28
    parts.append(k_burst)
    parts.append(_synth_vowel(0.16, 215, 232, [(740, 110, 1.0), (1240, 140, 0.8), (2520, 190, 0.32)]))
    # sih (soft /s/ + /i/ + breathy /h/)
    s_len = int(0.065 * SR)
    s_env = np.sin(np.linspace(0.0, np.pi, s_len))
    parts.append(_fft_bandpass(RNG.standard_normal(s_len), 3600, 7400) * s_env * 0.22)
    parts.append(_synth_vowel(0.18, 224, 178, [(340, 85, 1.0), (2180, 160, 0.7), (2900, 200, 0.3)]))
    h_len = int(0.075 * SR)
    parts.append(_fft_bandpass(RNG.standard_normal(h_len), 900, 3200) * _env_ad(h_len, 0.01, 0.035) * 0.16)
    sig = np.concatenate(parts)
    # Gentle warmth filter so it blends naturally into the shop soundscape.
    sig = _fft_bandpass(sig, 140, 4600)
    return _end_fade(sig, 0.008, 0.04)


# ---------------- AMBIENCE ----------------

def gen_customer_chatter_loop() -> np.ndarray:
    dur = 6.4
    n = int(dur * SR)
    out = np.zeros(n)
    # 6 overlapping muffled conversational voices with varied pitches and syllable bursts.
    for v in range(6):
        f0_base = RNG.uniform(115.0, 235.0)
        cursor = int(RNG.uniform(0.0, 0.35) * SR)
        while cursor < n - int(0.3 * SR):
            syl_dur = RNG.uniform(0.09, 0.20)
            f0_a = f0_base * RNG.uniform(0.92, 1.08)
            f0_b = f0_base * RNG.uniform(0.90, 1.10)
            f1 = RNG.uniform(380, 760)
            f2 = RNG.uniform(1050, 2100)
            syl = _synth_vowel(syl_dur, f0_a, f0_b, [(f1, 120, 1.0), (f2, 180, 0.55)])
            m = np.max(np.abs(syl)) + 1e-9
            syl = syl / m * RNG.uniform(0.25, 0.55)
            end = min(n, cursor + len(syl))
            out[cursor:end] += syl[: end - cursor]
            gap = RNG.uniform(0.03, 0.14) if RNG.random() > 0.22 else RNG.uniform(0.35, 0.90)
            cursor += len(syl) + int(gap * SR)
    # Muffle to warm background dining hall chatter (no distracting sharp consonants).
    out = _fft_bandpass(out, 180, 1350)
    return _make_seamless_loop(out, 0.45)


def gen_ceiling_fan_loop() -> np.ndarray:
    dur = 3.4
    n = int(dur * SR)
    t = np.arange(n) / SR
    # 78 RPM * 3 blades = 3.9 Hz air whoosh + faint 100 Hz AC motor hum.
    whoosh_mod = 0.62 + 0.38 * np.sin(2 * np.pi * 3.9 * t)
    air = _fft_bandpass(_pink_noise(n), 110, 560) * whoosh_mod * 0.85
    hum = (np.sin(2 * np.pi * 100.0 * t) * 0.24 + np.sin(2 * np.pi * 200.0 * t) * 0.08)
    return _make_seamless_loop(air + hum, 0.35)


def gen_street_traffic_loop() -> np.ndarray:
    dur = 6.4
    n = int(dur * SR)
    t = np.arange(n) / SR
    road = _fft_bandpass(_pink_noise(n), 55, 360) * (0.78 + 0.22 * np.sin(2 * np.pi * 0.31 * t)) * 0.80
    # Two gentle distant pass-by swells (car + Malaysian kapcai moped).
    swells = np.zeros(n)
    for center, width, f_hi, f_lo, amp in [(1.8, 0.85, 135.0, 98.0, 0.32), (4.6, 0.70, 210.0, 150.0, 0.22)]:
        env = np.exp(-((t - center) / width) ** 2)
        freq = f_hi + (f_lo - f_hi) * (1.0 / (1.0 + np.exp(-(t - center) * 2.5)))
        phase = 2 * np.pi * np.cumsum(freq) / SR
        eng = (np.sin(phase) * 0.6 + np.sin(2 * phase) * 0.3) * env * amp
        tire = _fft_bandpass(RNG.standard_normal(n), 180, 900) * env * amp * 0.9
        swells += eng + tire
    return _make_seamless_loop(road + swells, 0.50)


def gen_tv_football_loop() -> np.ndarray:
    dur = 6.6
    n = int(dur * SR)
    t = np.arange(n) / SR
    # Distant stadium crowd bed with an exciting swell.
    crowd_mod = 0.65 + 0.35 * np.exp(-((t - 3.6) / 1.1) ** 2) + 0.12 * np.sin(2 * np.pi * 0.45 * t)
    crowd = _fft_bandpass(_pink_noise(n), 280, 1600) * crowd_mod * 0.58
    # Rhythmic muffled commentator cadence (purely synthetic formants, zero real broadcast).
    comm = np.zeros(n)
    cursor = int(0.2 * SR)
    while cursor < n - int(0.4 * SR):
        # Burst of 4-7 fast commentator syllables.
        for _ in range(int(RNG.integers(4, 8))):
            if cursor >= n - int(0.25 * SR):
                break
            sdur = RNG.uniform(0.08, 0.14)
            excited = 1.18 if 2.8 < (cursor / SR) < 4.5 else 1.0
            f0 = RNG.uniform(145, 185) * excited
            syl = _synth_vowel(sdur, f0, f0 * RNG.uniform(0.94, 1.08), [(RNG.uniform(420, 720), 110, 1.0), (RNG.uniform(1200, 1950), 160, 0.6)])
            syl = syl / (np.max(np.abs(syl)) + 1e-9) * 0.38 * excited
            end = min(n, cursor + len(syl))
            comm[cursor:end] += syl[: end - cursor]
            cursor += len(syl) + int(RNG.uniform(0.02, 0.06) * SR)
        cursor += int(RNG.uniform(0.45, 0.95) * SR)
    # One faint distant referee whistle pip around 1.4s.
    wt = t - 1.4
    wm = (wt >= 0.0) & (wt <= 0.18)
    w_env = np.clip(wt / 0.015, 0.0, 1.0) * np.clip((0.18 - wt) / 0.025, 0.0, 1.0) * wm
    whistle = np.sin(2 * np.pi * (2880 + 45 * np.sin(2 * np.pi * 28 * np.maximum(0.0, wt))) * np.maximum(0.0, wt)) * w_env * 0.16
    # Small TV speaker band-limiting (320 Hz .. 3200 Hz).
    tv = _fft_bandpass(crowd + comm * 0.72 + whistle, 320, 3200)
    return _make_seamless_loop(tv, 0.50)


def gen_night_insects_loop() -> np.ndarray:
    dur = 5.4
    n = int(dur * SR)
    t = np.arange(n) / SR
    # Warm tropical cicada shimmer bed.
    cicada_mod = 0.55 + 0.45 * np.sin(2 * np.pi * 0.37 * t)
    cicada = _fft_bandpass(RNG.standard_normal(n), 5400, 7600) * cicada_mod * 0.25
    # Rhythmic cricket chirps (3-pulse trills at ~4.3 kHz and ~5.0 kHz).
    crickets = np.zeros(n)
    for base_f, rate, phase_off, amp in [(4320.0, 0.75, 0.2, 0.65), (5080.0, 0.56, 1.1, 0.42)]:
        for k in range(8):
            onset = phase_off + k / rate
            if onset > dur - 0.5:
                break
            for p in range(3):
                pt = t - (onset + p * 0.065)
                pm = (pt >= 0.0) & (pt <= 0.042)
                penv = np.sin(np.pi * np.clip(pt / 0.042, 0.0, 1.0)) * pm
                crickets += np.sin(2 * np.pi * base_f * np.maximum(0.0, pt)) * penv * amp
    return _make_seamless_loop(cicada + crickets * 0.65, 0.45)


def main() -> None:
    root = Path(__file__).resolve().parents[2]
    sfx_dir = root / "game" / "audio" / "sfx"
    amb_dir = root / "game" / "audio" / "ambience"

    jobs = [
        (sfx_dir / "sizzle_loop.wav", gen_sizzle_loop, 0.75),
        (sfx_dir / "sizzle_drop.wav", gen_sizzle_drop, 0.84),
        (sfx_dir / "dough_knead.wav", gen_dough_knead, 0.84),
        (sfx_dir / "dough_slap.wav", gen_dough_slap, 0.85),
        (sfx_dir / "spatula_flip.wav", gen_spatula_flip, 0.82),
        (sfx_dir / "plate_clink.wav", gen_plate_clink, 0.80),
        (sfx_dir / "sink_water_loop.wav", gen_sink_water_loop, 0.65),
        (sfx_dir / "sink_scrub.wav", gen_sink_scrub, 0.80),
        (sfx_dir / "pos_beep.wav", gen_pos_beep, 0.72),
        (sfx_dir / "pos_qr_beep.wav", gen_pos_qr_beep, 0.78),
        (sfx_dir / "cash_drawer.wav", gen_cash_drawer, 0.82),
        (sfx_dir / "receipt_printer.wav", gen_receipt_printer, 0.78),
        (sfx_dir / "coin_change.wav", gen_coin_change, 0.78),
        (sfx_dir / "sign_flip.wav", gen_sign_flip, 0.80),
        (sfx_dir / "ticket_clip.wav", gen_ticket_clip, 0.78),
        (sfx_dir / "lorry_engine_loop.wav", gen_lorry_engine_loop, 0.76),
        (sfx_dir / "lorry_reverse_beep.wav", gen_lorry_reverse_beep, 0.68),
        (sfx_dir / "crate_thud.wav", gen_crate_thud, 0.86),
        (sfx_dir / "terima_kasih.wav", gen_terima_kasih, 0.82),
        (amb_dir / "customer_chatter_loop.wav", gen_customer_chatter_loop, 0.68),
        (amb_dir / "ceiling_fan_loop.wav", gen_ceiling_fan_loop, 0.62),
        (amb_dir / "street_traffic_loop.wav", gen_street_traffic_loop, 0.68),
        (amb_dir / "tv_football_loop.wav", gen_tv_football_loop, 0.62),
        (amb_dir / "night_insects_loop.wav", gen_night_insects_loop, 0.60),
    ]
    total_bytes = 0
    for out_path, fn, peak in jobs:
        sig = fn()
        _write_wav(out_path, sig, peak)
        size = os.path.getsize(out_path)
        total_bytes += size
        print(f"wrote {out_path.relative_to(root)} ({len(sig)/SR:.2f}s, {size/1024:.1f} KB)")
    print(f"Total: {len(jobs)} files, {total_bytes/1024:.1f} KB")


if __name__ == "__main__":
    main()
