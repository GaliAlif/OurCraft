#!/usr/bin/env python3
"""Generate procedural 16-bit PCM mono WAV SFX assets for OurCraft v1 M4.

Zero external dependencies (Python stdlib only).
"""
from __future__ import annotations

import argparse
import math
import os
import random
import struct
import wave
from pathlib import Path

SAMPLE_RATE = 22050
MAX_TOTAL_BYTES = 1_200_000


def clamp_i16(x: float) -> int:
    return max(-32767, min(32767, int(round(x * 32767.0))))


def write_wav(path: Path, samples: list[float]) -> None:
    tmp = path.with_suffix(".wav.tmp")
    raw = struct.pack(f"<{len(samples)}h", *(clamp_i16(s) for s in samples))
    with wave.open(str(tmp), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(raw)
    os.replace(tmp, path)


def lowpass(samples: list[float], alpha: float) -> list[float]:
    out = [0.0] * len(samples)
    y = 0.0
    for i, x in enumerate(samples):
        y = y + alpha * (x - y)
        out[i] = y
    return out


def make_step_grass(rng: random.Random) -> list[float]:
    n = int(SAMPLE_RATE * 0.14)
    buf = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.sin(min(1.0, t / 0.015) * math.pi * 0.5) * math.exp(-t * 24.0)
        buf.append((rng.uniform(-1.0, 1.0) * 0.65 + math.sin(2 * math.pi * 110.0 * t) * 0.25) * env)
    return [s * 0.55 for s in lowpass(buf, 0.22)]


def make_step_stone(rng: random.Random) -> list[float]:
    n = int(SAMPLE_RATE * 0.11)
    buf = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 36.0)
        tone = math.sin(2 * math.pi * (380.0 - 160.0 * t) * t) * 0.45
        click = rng.uniform(-1.0, 1.0) * 0.55
        buf.append((tone + click) * env * 0.58)
    return lowpass(buf, 0.48)


def make_step_water(rng: random.Random) -> list[float]:
    n = int(SAMPLE_RATE * 0.22)
    buf = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.sin(min(1.0, t / 0.03) * math.pi * 0.5) * math.exp(-t * 11.0)
        bubble = math.sin(2 * math.pi * (320.0 + 480.0 * t) * t) * 0.30
        splash = rng.uniform(-1.0, 1.0) * 0.70
        buf.append((bubble + splash) * env * 0.52)
    return lowpass(buf, 0.28)


def make_mine_hit(rng: random.Random) -> list[float]:
    n = int(SAMPLE_RATE * 0.12)
    buf = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 32.0)
        knock = math.sin(2 * math.pi * (240.0 + 90.0 * math.exp(-t * 45.0)) * t) * 0.55
        grit = rng.uniform(-1.0, 1.0) * 0.45
        buf.append((knock + grit) * env * 0.65)
    return lowpass(buf, 0.42)


def make_break_block(rng: random.Random) -> list[float]:
    n = int(SAMPLE_RATE * 0.22)
    buf = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 14.0)
        crunch = rng.uniform(-1.0, 1.0) * 0.65
        thud = math.sin(2 * math.pi * (150.0 - 70.0 * t) * t) * 0.50
        buf.append((crunch + thud) * env * 0.68)
    return lowpass(buf, 0.34)


def make_place_block(rng: random.Random) -> list[float]:
    n = int(SAMPLE_RATE * 0.13)
    buf = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 28.0)
        pop = math.sin(2 * math.pi * (190.0 + 180.0 * math.exp(-t * 35.0)) * t) * 0.72
        tap = rng.uniform(-1.0, 1.0) * 0.28
        buf.append((pop + tap) * env * 0.65)
    return lowpass(buf, 0.38)


def make_tree_fall(rng: random.Random) -> list[float]:
    n = int(SAMPLE_RATE * 0.55)
    buf = []
    for i in range(n):
        t = i / SAMPLE_RATE
        crack = math.exp(-t * 16.0) * math.sin(2 * math.pi * (140.0 - 50.0 * t) * t) * 0.55
        rustle_env = math.sin(min(1.0, t / 0.12) * math.pi * 0.5) * math.exp(-max(0.0, t - 0.12) * 5.2)
        rustle = rng.uniform(-1.0, 1.0) * rustle_env * 0.55
        thump = math.exp(-max(0.0, t - 0.26) * 18.0) * (1.0 if t >= 0.26 else 0.0) * math.sin(2 * math.pi * 72.0 * t) * 0.75
        buf.append((crack + rustle + thump) * 0.65)
    return lowpass(buf, 0.26)


def make_craft(rng: random.Random) -> list[float]:
    n = int(SAMPLE_RATE * 0.26)
    buf = []
    for i in range(n):
        t = i / SAMPLE_RATE
        hit1 = math.exp(-t * 26.0) * math.sin(2 * math.pi * 440.0 * t)
        t2 = max(0.0, t - 0.09)
        hit2 = (1.0 if t >= 0.09 else 0.0) * math.exp(-t2 * 18.0) * math.sin(2 * math.pi * 660.0 * t2)
        buf.append((hit1 * 0.45 + hit2 * 0.55 + rng.uniform(-0.08, 0.08) * math.exp(-t * 28.0)) * 0.65)
    return buf


def make_forge_rare(rng: random.Random) -> list[float]:
    # Warm gamelan-inspired pelog/pentatonic bronze shimmer (D5 -> E5 -> A5 -> D6)
    n = int(SAMPLE_RATE * 0.65)
    notes = [(0.0, 587.33), (0.09, 659.25), (0.18, 880.0), (0.28, 1174.66)]
    buf = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        val = 0.0
        for start, freq in notes:
            if t >= start:
                dt = t - start
                env = math.exp(-dt * 6.5)
                val += (math.sin(2 * math.pi * freq * dt) * 0.65 + math.sin(2 * math.pi * freq * 2.01 * dt) * 0.22) * env
        # Subtle anvil ping at start
        val += math.exp(-t * 34.0) * rng.uniform(-0.15, 0.15)
        buf[i] = max(-0.92, min(0.92, val * 0.36))
    return buf


def make_eat(rng: random.Random) -> list[float]:
    n = int(SAMPLE_RATE * 0.30)
    buf = []
    for i in range(n):
        t = i / SAMPLE_RATE
        burst = 0.0
        for s in (0.0, 0.10, 0.20):
            if t >= s:
                dt = t - s
                burst += math.exp(-dt * 42.0) * (rng.uniform(-1.0, 1.0) * 0.8 + math.sin(2 * math.pi * 220.0 * dt) * 0.25)
        buf.append(burst * 0.48)
    return lowpass(buf, 0.35)


def make_drink(rng: random.Random) -> list[float]:
    n = int(SAMPLE_RATE * 0.34)
    buf = []
    for i in range(n):
        t = i / SAMPLE_RATE
        val = 0.0
        for s, f0 in ((0.0, 260.0), (0.14, 310.0)):
            if t >= s:
                dt = t - s
                env = math.sin(min(1.0, dt / 0.025) * math.pi * 0.5) * math.exp(-dt * 15.0)
                val += (math.sin(2 * math.pi * (f0 + 260.0 * dt) * dt) * 0.55 + rng.uniform(-0.2, 0.2)) * env
        buf.append(val * 0.60)
    return lowpass(buf, 0.32)


def make_seamless_loop(samples: list[float], fade_samples: int = 1100) -> list[float]:
    n = len(samples)
    out = list(samples)
    for i in range(fade_samples):
        k = i / float(fade_samples)
        out[i] = out[i] * k + out[n - fade_samples + i] * (1.0 - k)
    return out[: n - fade_samples]


def make_rain_loop(rng: random.Random) -> list[float]:
    fade = 1100
    n = int(SAMPLE_RATE * 2.0) + fade
    raw = [rng.uniform(-1.0, 1.0) * 0.42 for _ in range(n)]
    filtered = lowpass(raw, 0.24)
    # Add subtle droplet pops
    for _ in range(28):
        pos = rng.randint(0, n - 180)
        for k in range(160):
            dt = k / SAMPLE_RATE
            filtered[pos + k] += math.sin(2 * math.pi * (950.0 - 400.0 * dt) * dt) * math.exp(-dt * 48.0) * 0.14
    return make_seamless_loop(filtered, fade)


def make_campfire_loop(rng: random.Random) -> list[float]:
    fade = 1100
    n = int(SAMPLE_RATE * 2.0) + fade
    raw = [rng.uniform(-1.0, 1.0) * 0.32 for _ in range(n)]
    bed = lowpass(raw, 0.09)
    # Add warm fire crackles
    for _ in range(18):
        pos = rng.randint(0, n - 240)
        amp = rng.uniform(0.22, 0.45)
        for k in range(200):
            dt = k / SAMPLE_RATE
            bed[pos + k] += rng.uniform(-1.0, 1.0) * math.exp(-dt * 55.0) * amp
    return make_seamless_loop(bed, fade)


def make_hit_mob(rng: random.Random) -> list[float]:
    n = int(SAMPLE_RATE * 0.14)
    buf = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 28.0)
        thump = math.sin(2 * math.pi * (185.0 - 95.0 * t) * t) * 0.58
        slap = rng.uniform(-1.0, 1.0) * math.exp(-t * 48.0) * 0.62
        buf.append((thump + slap) * env * 0.78)
    return lowpass(buf, 0.44)


def make_player_hurt(rng: random.Random) -> list[float]:
    n = int(SAMPLE_RATE * 0.20)
    buf = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.sin(min(1.0, t / 0.012) * math.pi * 0.5) * math.exp(-t * 16.0)
        low = math.sin(2 * math.pi * (138.0 - 62.0 * t) * t) * 0.62
        grit = rng.uniform(-1.0, 1.0) * math.exp(-t * 26.0) * 0.42
        buf.append((low + grit) * env * 0.80)
    return lowpass(buf, 0.34)


def make_shield_block(rng: random.Random) -> list[float]:
    n = int(SAMPLE_RATE * 0.19)
    buf = []
    for i in range(n):
        t = i / SAMPLE_RATE
        wood = math.exp(-t * 22.0) * math.sin(2 * math.pi * (290.0 + 110.0 * math.exp(-t * 40.0)) * t) * 0.56
        rim = math.exp(-t * 18.0) * (math.sin(2 * math.pi * 780.0 * t) * 0.30 + math.sin(2 * math.pi * 1190.0 * t) * 0.18)
        clack = rng.uniform(-1.0, 1.0) * math.exp(-t * 55.0) * 0.32
        buf.append((wood + rim + clack) * 0.76)
    return lowpass(buf, 0.58)


def make_mob_death(rng: random.Random) -> list[float]:
    n = int(SAMPLE_RATE * 0.32)
    buf = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 9.5)
        freq = max(65.0, 260.0 - 480.0 * t)
        wail = math.sin(2 * math.pi * freq * t) * 0.46 + math.sin(2 * math.pi * (freq * 1.48) * t) * 0.22
        puff = rng.uniform(-1.0, 1.0) * math.exp(-max(0.0, t - 0.06) * 14.0) * 0.36
        buf.append((wail + puff) * env * 0.72)
    return lowpass(buf, 0.36)


def make_door_toggle(rng: random.Random) -> list[float]:
    n = int(SAMPLE_RATE * 0.18)
    buf = []
    for i in range(n):
        t = i / SAMPLE_RATE
        creak = math.exp(-t * 14.0) * math.sin(2 * math.pi * (210.0 + 115.0 * t) * t) * 0.46
        latch = (1.0 if t >= 0.08 else 0.0) * math.exp(-max(0.0, t - 0.08) * 32.0) * math.sin(2 * math.pi * 160.0 * t) * 0.55
        grain = rng.uniform(-1.0, 1.0) * math.exp(-t * 24.0) * 0.28
        buf.append((creak + latch + grain) * 0.72)
    return lowpass(buf, 0.40)


def make_till_soil(rng: random.Random) -> list[float]:
    n = int(SAMPLE_RATE * 0.16)
    buf = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.sin(min(1.0, t / 0.02) * math.pi * 0.5) * math.exp(-t * 18.0)
        scrape = rng.uniform(-1.0, 1.0) * 0.65
        thud = math.sin(2 * math.pi * (145.0 - 55.0 * t) * t) * 0.42
        buf.append((scrape + thud) * env * 0.66)
    return lowpass(buf, 0.30)


def make_bucket_fluid(rng: random.Random) -> list[float]:
    n = int(SAMPLE_RATE * 0.24)
    buf = []
    for i in range(n):
        t = i / SAMPLE_RATE
        clink = math.exp(-t * 30.0) * (math.sin(2 * math.pi * 680.0 * t) * 0.32 + math.sin(2 * math.pi * 1020.0 * t) * 0.18)
        slosh_env = math.sin(min(1.0, t / 0.03) * math.pi * 0.5) * math.exp(-t * 11.0)
        slosh = (math.sin(2 * math.pi * (310.0 + 360.0 * t) * t) * 0.35 + rng.uniform(-1.0, 1.0) * 0.55) * slosh_env
        buf.append((clink + slosh) * 0.65)
    return lowpass(buf, 0.36)


GENERATORS = {
    "sfx_step_grass.wav": make_step_grass,
    "sfx_step_stone.wav": make_step_stone,
    "sfx_step_water.wav": make_step_water,
    "sfx_mine_hit.wav": make_mine_hit,
    "sfx_break_block.wav": make_break_block,
    "sfx_place_block.wav": make_place_block,
    "sfx_tree_fall.wav": make_tree_fall,
    "sfx_craft.wav": make_craft,
    "sfx_forge_rare.wav": make_forge_rare,
    "sfx_eat.wav": make_eat,
    "sfx_drink.wav": make_drink,
    "sfx_rain_loop.wav": make_rain_loop,
    "sfx_campfire_loop.wav": make_campfire_loop,
    "sfx_hit_mob.wav": make_hit_mob,
    "sfx_player_hurt.wav": make_player_hurt,
    "sfx_shield_block.wav": make_shield_block,
    "sfx_mob_death.wav": make_mob_death,
    "sfx_door_toggle.wav": make_door_toggle,
    "sfx_till_soil.wav": make_till_soil,
    "sfx_bucket_fluid.wav": make_bucket_fluid,
}


def verify_all(audio_dir: Path) -> int:
    assert len(GENERATORS) == 20, f"Expected 20 SFX files, got {len(GENERATORS)}"
    total_bytes = 0
    for name in GENERATORS:
        p = audio_dir / name
        assert p.exists(), f"Missing SFX file: {p}"
        total_bytes += p.stat().st_size
        with wave.open(str(p), "rb") as wf:
            assert wf.getnchannels() == 1, f"{name} must be mono"
            assert wf.getsampwidth() == 2, f"{name} must be 16-bit PCM"
            assert wf.getframerate() == SAMPLE_RATE, f"{name} sample rate mismatch"
            frames = wf.readframes(wf.getnframes())
            assert len(frames) >= 200, f"{name} too short"
            vals = struct.unpack(f"<{len(frames)//2}h", frames)
            peak = max(abs(v) for v in vals)
            assert peak >= 1200, f"{name} appears silent (peak={peak})"
    assert total_bytes < MAX_TOTAL_BYTES, f"Total WAV size {total_bytes} exceeds {MAX_TOTAL_BYTES}"
    return total_bytes


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--self-check", action="store_true")
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parent.parent
    audio_dir = repo_root / "assets" / "audio"
    audio_dir.mkdir(parents=True, exist_ok=True)

    for idx, (name, fn) in enumerate(GENERATORS.items()):
        rng = random.Random(202604 + idx * 131)
        write_wav(audio_dir / name, fn(rng))

    if args.self_check:
        total = verify_all(audio_dir)
        print(f"OK: {len(GENERATORS)} procedural WAV assets verified ({total // 1024} KB total)")
    else:
        print(f"Generated {len(GENERATORS)} WAV files in {audio_dir}")


if __name__ == "__main__":
    main()
