# Desain OurCraft v1 (Terkoreksi & Teroptimasi)

Game survival-sandbox voxel bertema Nusantara di **Godot 4.4.1 (GDScript)** dengan dunia infinite berbasis chunk, survival realistis mid-core, dan progresi crafting/RPG ringan.

## 1. Lingkungan Terverifikasi & Keputusan Terkunci

| Aspek | Keputusan / Fakta Terverifikasi |
|---|---|
| **Engine & Binary** | Godot `4.4.1.stable.official.49a5bc7b6` (sudah terpasang di `C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64.exe` dan `_console.exe`) |
| **Renderer Target** | `gl_compatibility` (dioptimalkan untuk GPU **Intel(R) UHD Graphics** terdeteksi; start cepat, ringan VRAM) |
| **Tools Pendukung** | Python `3.13.5` + Pillow `12.2.0` (generator atlas & SFX `.wav`), Git `2.55.0` |
| **Identitas** | Classic Survival-Sandbox + Twist Nusantara, Survival Realistis, & RPG Gear |
| **Mode & Kamera** | Single-player (struktur data siap multiplayer), First-Person murni (PC keyboard + mouse) |
| **Bahasa UI** | Bahasa Indonesia (HUD, nama blok, bioma, item, resep) |
| **Model Dunia** | Infinite berbasis chunk (`WorkerThreadPool` async) |
| **Visual** | Pixel art 16×16 klasik (atlas ber-border 1px) + Vertex Ambient Occlusion + cahaya tropis hangat |
| **Bioma v1 (4)** | Hutan Tropis & Pantai, Rawa / Hutan Bambu, Pegunungan / Gunung Berapi, Savana / Dataran Sawah |
| **Musuh / NPC v1** | Tanpa musuh (Pocong/Tuyul/Banaspati ditunda ke v2) |
| **Survival** | Mid-Core: HP, Lapar, Haus, Suhu (bioma, malam, hujan, api unggun, lava), Stamina (lari & ayun) |
| **Fisika Blok** | Pohon tumbang berantai; gravitasi hanya blok lepas (`pasir`, `kerikil`, `abu_vulkanik`) |
| **Crafting & RPG** | Click-to-craft, slot equipment, skill (`Menambang`, `Menebang`; `Bertarung` stub), rarity (`Biasa`, `Langka`, `Pusaka`) + efek pasif |
| **Save / Load** | Manual (`Esc → Simpan`) atomic write (`tmp` → rename): seed, delta chunk, state pemain |
| **Audio** | SFX `.wav` prosedural (langkah, gali, pasang, tebang, hujan, air) |
| **Eksekusi** | Bertahap per milestone (M1 → M4); tiap milestone punya rencana implementasi terpisah |

## 2. Koreksi & Optimisasi Utama vs Draft Awal

1. **Path Godot nyata:** tidak perlu ekstrak `.zip` di `Downloads`; langsung pakai `C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe` untuk tes headless & launch.
2. **Renderer `gl_compatibility`:** menggantikan default Forward+ karena GPU target Intel UHD Graphics.
3. **Ukuran chunk `16 × 80 × 16` + `max_non_air_y`:** mengurangi 17% blok kosong langit vs `96`, sea level tetap `Y = 22`, puncak vulkanik hingga `~62`, gua `Y = 3..19`.
4. **Loading radius melingkar `r = 5`:** ~81 chunk aktif (vs 169 di persegi `r = 6`, hemat ~52% memori & beban mesh); dapat diatur `3–8` di menu Pause.
5. **Layout array Y-major (`x + z*16 + y*256`):** akses tetangga cukup penjumlahan integer (`±1`, `±16`, `±256`).
6. **Meshing thread-safe tanpa mutex berat:** worker thread menerima `ChunkData` + salinan 4 slice tepi tetangga (`16×80` byte × 4 = ~5 KB), lalu mengembalikan packed arrays mentah; upload `ArrayMesh` di main thread dibatasi **2 chunk/frame**.
7. **Collision selektif:** `ConcavePolygonShape3D` hanya dibangun untuk chunk dalam radius `<= 2` chunk dari pemain (~13 chunk), tanpa air/dedaunan.
8. **Raycast analitik DDA:** menggantikan physics raycast agar targeting blok akurat untuk air/bambu/tanaman dan bebas jeda rebuild collision.
9. **Atlas 16×16 ber-border ekstrusi 1px (`18×18` per slot):** mencegah texture bleeding/seam di semua jarak pandang dan mipmap setting.
10. **Pohon lintas chunk deterministik (M2):** iterasi margin `[-2..17]` saat generate chunk berdasarkan hash koordinat dunia — nol pohon terpotong, nol antrian mutasi lintas chunk.
11. **Drop blok langsung ke inventory (M2):** blok galian/tebangan masuk inventory langsung dengan toast `+N` ringan agar pohon besar tidak memicu lag puluhan `RigidBody3D`.
12. **Konvensi ID tanpa tabrakan bahasa:** ruang kosong bernama `UDARA = 0` dan air bernama `AIR = 6` (tidak memakai `AIR` untuk empty space).
13. **Zero-addon test runner:** skrip headless `tests/run_tests.gd` berbasis `SceneTree` (tanpa plugin eksternal GUT).

## 3. Arsitektur & Struktur File (v1)

```text
OurCraft/
├── project.godot
├── tools/
│   ├── generate_atlas.py          # M1: atlas_padded.png (8×8 slot, 18×18/slot -> 144×144 px)
│   └── generate_sfx.py            # M4: SFX .wav prosedural
├── assets/
│   ├── textures/atlas_padded.png
│   └── audio/sfx_*.wav
├── scenes/
│   └── main.tscn
├── scripts/
│   ├── core/                      # block_registry.gd, voxel_math.gd, (M4: item/recipe/save/audio)
│   ├── world/                     # chunk_data.gd, world_gen.gd, chunk_mesher.gd, chunk_manager.gd, (M2: block_physics.gd)
│   ├── player/                    # player_controller.gd, voxel_interactor.gd, hud_controller.gd, (M3/M4: inventory, skill)
│   └── survival/                  # (M3: survival_stats.gd, weather_system.gd, day_night_cycle.gd)
├── tests/
│   ├── run_tests.gd
│   └── test_*.gd
└── docs/superpowers/
    ├── specs/2026-12-27-ourcraft-v1-design.md
    └── plans/                     # 1 rencana per milestone (M1 → M4)
```

### Kontrak Delta Save (M4)
- File `user://worlds/slot_1.json` (tulis ke `.tmp` lalu rename atomic).
- Kunci JSON chunk memakai string `"cx,cz": { "idx_str": block_id }`, dengan `version: 1`, `world_seed`, `time_of_day`, `weather`, dan `player`.

## 4. Roadmap Milestone (M1 → M4)

| Milestone | Scope Utama | Kriteria Selesai / Playtest |
|---|---|---|
| **M1 — Fondasi Voxel** | Setup Godot `gl_compatibility`, `atlas_padded.png` 16×16 (1px border), chunk infinite `16×80×16` async (radius lingkaran `5`), face culling + vertex AO + quad flip, collision radius `<=2`, kamera FPS, DDA raycast gali/pasang, hotbar 8 slot, pencahayaan hangat tropis | Jalan lintas chunk tanpa jatuh void, gali/pasang mulus di batas chunk, negatif coords benar, 0 error headless, FPS stabil di Intel UHD |
| **M2 — Nusantara & Fisika** | 4 bioma Nusantara + laut/sungai/gua/lava statis + pohon lintas chunk deterministik (`margin -2..17`) + bambu/kelapa/padi, pohon tumbang berantai (BFS maks 48 blok, langsung masuk inventory), gravitasi blok lepas (`pasir`, `kerikil`, `abu_vulkanik`) bertahap | Menjelajahi 4 bioma, menebang pohon utuh tanpa lag physics drop, menggali bawah pasir membuat tumpukan jatuh |
| **M3 — Survival & Atmosfer** | Siklus siang-malam, cuaca cerah/hujan tropis, HP/Lapar/Haus/Suhu/Stamina + HUD Bahasa Indonesia, konsumsi kelapa/padi/air bambu, `api_unggun` (`OmniLight3D` + panas + masak) | Hujan & malam menurunkan suhu, `api_unggun` menghangatkan, stamina terkuras saat sprint/gali, kelapa memulihkan haus & lapar |
| **M4 — Crafting, RPG, Save & Audio** | Menu Click-to-Craft, `meja_tempa`, slot equipment, rarity (`Biasa`/`Langka`/`Pusaka`) + efek pasif, skill `Menambang` & `Menebang` (`Bertarung` stub), save/load manual atomic `Esc → Simpan`, SFX `.wav` prosedural | Craft & tempa alat `Pusaka`, naik level skill, tutup-buka game semua delta & item utuh, SFX terdengar |

## 5. Di Luar Cakupan v1
- Makhluk mitologi / musuh & combat aktif (v2).
- Simulasi fluida mengalir (air & lava v1 bersifat blok statis; ambil air/damage lava tetap jalan).
- Multiplayer / LAN (v2+).
- Kamera third-person & kontrol mobile/touch.
- Structural integrity penuh (selain blok lepas) & auto-save berkala.
- Physics item drops (`RigidBody3D`); v1 langsung ke inventory.
