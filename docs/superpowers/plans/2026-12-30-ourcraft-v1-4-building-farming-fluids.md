# OurCraft v1.4 — Bangunan Fungsional, Pertanian & Fluida Terbatas Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` (recommended) or `superpowers:executing-plans` to implement this plan task-by-task.

**Goal:** Menambahkan bangunan fungsional (`PINTU_KAYU`, `TANGGA_BAMBU`, `PAGAR_KAYU`, `LEMPENG_KAYU`/`BATU`, `TANGGA_BLOK`), pertanian (`CANGKUL_*`, `TANAH_GARAPAN`/`BASAH`, `PADI_1..3`, `BIBIT_POHON`, `CropManager`), dan ember + fluida terbatas (`EMBER_BESI`/`AIR`/`LAVA`, aliran terbatas + reaksi `OBSIDIAN`/`BATU`) sambil menjaga 60 FPS Intel UHD (`gl_compatibility`) dan backward-compatibility save `v1.2`/`v1.3`.

**Architecture:** Metadata blok stateful disimpan di `BlockMetaStore` sparse (`doors`, `facings`, `saplings`, `fluids`) dengan per-chunk immutable snapshot yang diteruskan ke `ChunkMesher.build_mesh_data()` off-thread (seperti `lit_furnaces`). `CropManager` melacak lahan/tanaman milik pemain (maks `256`) tanpa memindai chunk liar. `BlockPhysics` menjalankan BFS fluida terbatas (`FLUID_STEPS_PER_TICK = 24`) hanya saat dipicu interaksi pemain.

**Tech Stack:** Godot 4.4.1 (GDScript, `gl_compatibility`, `1152×648`), Python 3.13 + Pillow (`tools/generate_*.py`), `tests/run_tests.gd` (headless unit suite + 300-frame stress gate).

**Spec:** [2026-12-29-ourcraft-minecraft-parity-roadmap.md](file:///c:/Users/LENOVO/Documents/antigravity/OurCraft/docs/superpowers/plans/2026-12-29-ourcraft-minecraft-parity-roadmap.md)

## Global Constraints (Approved Defaults Locked)

- **Engine & Perf:** Godot 4.4.1 `gl_compatibility`, viewport `1152×648`, Intel UHD target. Zero `RigidBody3D`, zero alokasi `Mesh`/`StyleBoxFlat` per-frame di `_process()`, `FLUID_STEPS_PER_TICK = 24`, `MAX_TRACKED_CROPS = 256`.
- **Approved Scope Defaults:**
  1. `CANGKUL_*` adalah alat **hotbar-only** (`Inventory.EQUIP_KEYS` tetap 5 slot; `is_gear()` tetap `get_equip_slot(id) != ""`).
  2. Sumber air bersifat **finite** (tidak ada duplikasi sumber air 2×2 otomatis; `EMBER_BESI` hanya mengambil sel sumber `level == 0`).
  3. 1 varian `TANGGA_BLOK (52)` sesuai budget roadmap `47..58`.
- **Atlas & Assets:** Atlas tetap `8×16` (`144×288`, `128` tile). Tile `0..57` **beku byte-identical**. `v1.4` menambah `14` tile (`58..71`, total `72/128`). Sprite item `16×16 RGBA` bertambah `45 → 53` (`8` baru). SFX WAV 16-bit mono 22050 Hz bertambah `17 → 20` (`3` baru, total `< 1_200_000` bytes).
- **ID Contracts:**
  - `BlockRegistry`: `PINTU_KAYU = 47`, `TANGGA_BAMBU = 48`, `PAGAR_KAYU = 49`, `LEMPENG_KAYU = 50`, `LEMPENG_BATU = 51`, `TANGGA_BLOK = 52`, `TANAH_GARAPAN = 53`, `TANAH_GARAPAN_BASAH = 54`, `PADI_1 = 55`, `PADI_2 = 56`, `PADI_3 = 57`, `BIBIT_POHON = 58`, `MAX_BLOCK_ID = 58`.
  - `ItemCatalog`: `CANGKUL_KAYU = 165`, `CANGKUL_BATU = 166`, `CANGKUL_TEMBAGA = 167`, `CANGKUL_BESI = 168`, `BIBIT_PADI = 214`, `EMBER_BESI = 215`, `EMBER_AIR = 216`, `EMBER_LAVA = 217`.
- **Save Compatibility:** Key baru `"block_meta"` dan `"crops"` bersifat opsional di `SaveManager`; save `v1.2`/`v1.3` tanpa key tersebut termuat bersih.
- **Verification Gate:** Semua 229 tes lama + seluruh tes baru `v1.4` wajib `0 failed`, seluruh 4 generator `--self-check` wajib `OK`, `main.tscn --headless --quit-after 300` wajib `STRESS_EXIT=0 LOG_ISSUES=0`. Jangan sentuh `Cargo.lock`.

## Review Focus

1. **Pintu 2-blok setengah hancur / headroom 1 blok:** Menghancurkan setengah atas/bawah `PINTU_KAYU` wajib membersihkan pasangannya dan drop tepat `1× PINTU_KAYU`; menaruh pintu di ruang headroom 1 blok wajib ditolak. *(Task 6)*
2. **Pagar `1.5 m` & Pintu Terbuka (Player + Mob + Melee):** Mob tidak boleh auto-step melompati `PAGAR_KAYU`; pemain, mob, dan raycast melee harus menembus `PINTU_KAYU` terbuka dan tertahan saat tertutup. *(Task 3 & Task 6)*
3. **Aliran fluida unloaded-chunk & pengeringan sumber:** Mengambil sumber air/lava dengan `EMBER_BESI` wajib mengeringkan sel aliran `level > 0` yang kehilangan pasokan tanpa menembus chunk unloaded; `AIR + LAVA` membentuk `OBSIDIAN` (source) atau `BATU` (flowing). *(Task 5)*
4. **Cangkul, hidrasi & atap bibit pohon:** Mencangkul di bawah blok padat wajib ditolak; `PADI_1→3` tumbuh jauh lebih cepat di `TANAH_GARAPAN_BASAH`; `BIBIT_POHON` batal tumbuh jika terhalang atap batu padat. *(Task 4 & Task 6)*
5. **Ladder fall-damage reset & non-cube proxy safety:** Jatuh ke `TANGGA_BAMBU` wajib mereset `_fall_peak_y` (`0.0` damage); menaruh blok non-kubus (`PINTU_KAYU`, `PAGAR_KAYU`, `LEMPENG_*`, `TANGGA_*`, `PADI_*`, `BIBIT_POHON`) tidak boleh memunculkan full-cube `1×1×1` solid collision proxy. *(Task 2 & Task 3)*

## Tasks Overview

1. **Task 1:** v1.4 Assets (`72` tiles, `53` sprites, `20` WAVs), `BlockRegistry` (`47..58`), `ItemCatalog` (`165..168`, `214..217`), 12 Recipes & 3 SFX.
2. **Task 2:** `BlockMetaStore` sparse (`doors`/`facings`/`saplings`/`fluids`) + `ChunkManager` snapshot/dirty/proxy/solid-entity integration.
3. **Task 3:** Custom non-cube meshes & collision (`ChunkMesher`) + Ladder climbing (`PlayerController`) + Mob fence/door collision (`MobManager`).
4. **Task 4:** `CropManager` (hydration, `PADI_1..3` growth, `BIBIT_POHON` tree growth w/ headroom check) + DRY tree offset helper in `WorldGen`.
5. **Task 5:** Limited fluid flow (`AIR` max 7, `LAVA` max 3, bounded `24`/tick, decay, wash plants, `OBSIDIAN`/`BATU` reactions) in `BlockPhysics`.
6. **Task 6:** `VoxelInteractor` 2-block door placement/toggle/break, open-door melee pass-through, hoe tilling, seed/sapling planting, bucket scoop/pour, and harvest/sapling drops.
7. **Task 7:** `SaveManager` optional `"block_meta"` & `"crops"`, `main.tscn` (`load_steps=24`) & `main.gd` wiring, full verification & 300-frame headless stress gate.
