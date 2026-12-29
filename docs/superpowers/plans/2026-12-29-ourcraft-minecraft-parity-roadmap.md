# OurCraft — Master Roadmap: Paritas Fitur Minecraft Lengkap (Adaptasi Nusantara)

> **Scope Check (`writing-plans`):** Permintaan *"fitur Minecraft secara lengkap"* mencakup 5+ subsistem independen (Movement/Combat/Mobs, Bangunan/Farming/Fluida, Gua/Struktur/Durability/Enchant/Jamu, Redstone/Otomasi, Dimensi Kedua/Boss). Sesuai aturan dekomposisi, pekerjaan ini dipecah menjadi **5 Sub-Plan independen (`v1.3` → `v1.7`)** agar setiap rilis menghasilkan game yang langsung bisa dimainkan, diuji, dan di-review per milestone tanpa monolith.

**Goal:** Membawa OurCraft dari survival voxel dasar (`v1.2`, 44 blok, 40 resep, 4 bioma, tanpa mob/farming/mekanik) menuju paritas fitur Minecraft single-player lengkap dengan identitas Nusantara dan tetap ringan di Intel UHD (`gl_compatibility`, `1152×648`).

**Architecture:** Setiap subsistem baru ditempatkan di modul terpisah (`scripts/entities/`, `scripts/world/`, `scripts/progression/`) agar `main.gd` dan `hud_controller.gd` hanya menjadi penghubung sinyal, bukan monolith baru. Semua fitur mempertahankan `ChunkMesher` off-thread, instant placement proxy, dan save backward-compatible.

**Tech Stack:** Godot 4.4.1 (GDScript, `gl_compatibility`), Python 3.13 + Pillow (generator atlas/item/UI/SFX), `tests/run_tests.gd` (headless unit + 300-frame stress gate).

---

## Global Constraints (Berlaku di Semua Sub-Plan `v1.3`–`v1.7`)

- **Kompatibilitas Engine & Performa:** Godot 4.4.1 `gl_compatibility`, viewport `1152×648`, target Intel UHD. Zero `RigidBody3D` untuk drop/mob; gunakan pool terbatas (`MAX_DROPS = 48`, `MAX_MOBS = 16`), zero alokasi `StyleBoxFlat`/`Mesh` per-frame di `_process()`, dan antrean BFS terbatas di `BlockPhysics` / `RedstoneManager`.
- **Atlas & Asset Contract:** Atlas `8×16` (`144×288`, `128` slot). Tile `0..54` **beku byte-identical**. Slot bebas `55..127` (`73` tile) dialokasikan per milestone di tabel bawah (jika melebihi `128` di `v1.6+`, ekspansi atlas dilakukan eksplisit ke `8×24` dengan backward-compatible UV).
- **ID Budget Terkunci:**
  - `BlockRegistry`: `1..44` terpakai → alokasi baru `45..80` (tiap milestone punya rentang sendiri, tidak boleh tabrakan).
  - `ItemCatalog`: Gear/Weapon/Tool `100..199` (`100..145` terpakai → `150..199` bebas), Material/Food/Seed/Potion `201..299` (`201..207` terpakai → `208..299` bebas).
- **Save Backward-Compatibility:** Semua state baru (`mobs`, `crops`, `durability`, `advancements`, `redstone`, `dimension`, `bed_spawn`, `xp`) disimpan sebagai key opsional di `SaveManager` sehingga save `v1.2` tetap bisa dimuat tanpa error.
- **Gerbang Kualitas:** Semua 199 tes lama + tes baru setiap milestone wajib lulus `0 failed`, serta `main.tscn --headless --quit-after 300` wajib `STRESS_EXIT=0 LOG_ISSUES=0`.
- **Zero Regresi:** `ChunkMesher` async + instant placement proxy, Option B tool tier gates, `HudController` layout contract (`_bag_buttons == 32`, modal di atas `y = 552`), dan `Cargo.lock` tidak boleh tersentuh.

---

## Alokasi Budget ID & Tile Atlas Antar-Milestone

| Milestone | Rentang `BlockRegistry` | Rentang `ItemCatalog` | Estimasi Tile Atlas Baru | File Plan Detail |
| :--- | :--- | :--- | :--- | :--- |
| **v1.3** Movement, Tidur, Death & Mobs/Combat | `45..46` (`TIKAR_TIDUR`, `BLOK_TULANG`) | `150..162` (Tombak, Keris, Perisai), `208..213` (Daging Mentah/Panggang, Kulit, Esensi Bara) | `~4` tile (`55..58`) | `docs/superpowers/plans/2026-12-29-ourcraft-v1-3-survival-mobs-combat.md` *(belum dibuat)* |
| **v1.4** Bangunan Fungsional, Pertanian & Fluida | `47..58` (Pintu, Tangga Bambu, Pagar, Lempeng, Tangga Blok, Tanah Garapan, Padi 1–3, Bibit Pohon) | `165..170` (Cangkul 4 tier), `214..220` (Benih Padi, Bibit Pohon, Ember Kosong/Air/Lava) | `~18` tile (`59..76`) | `docs/superpowers/plans/2026-12-29-ourcraft-v1-4-building-farming-fluids.md` *(belum dibuat)* |
| **v1.5** Gua Dalam, Struktur, Durability, Pesona & Jamu | `59..64` (Batu Dalam, Bijih Giok, Meja Pesona, Kuali Jamu, Peti Harta, Lentera Candi) | `221..232` (Giok, Jamu Stamina/Tahan Api/Cepat/Pulih, Ramuan Dasar, Kit Perbaikan) | `~12` tile (`77..88`) | `docs/superpowers/plans/2026-12-29-ourcraft-v1-5-caves-structures-progression.md` *(belum dibuat)* |
| **v1.6** Mekanik Sinyal (Redstone Nusantara) & Otomasi | `65..73` (Serbuk Bara, Obor Bara, Tuas, Tombol, Pelat Tekan, Lampu Bara, Pintu Besi, Piston, Corong Bambu) | `233..235` (Debu Bara, Roda Gigi Tembaga) | `~16` tile (`89..104`) | `docs/superpowers/plans/2026-12-29-ourcraft-v1-6-redstone-automation.md` *(belum dibuat)* |
| **v1.7** Dimensi Kedua (Kawah Gaib) & Boss Endgame | `74..80` (Bingkai Portal, Portal Gaib, Batu Gaib, Pasir Jiwa, Kayu Arang, Bijih Nirmala, Altar Boss) | `175..180` (Senjata/Armor Nirmala), `236..240` (Pemantik Api, Inti Bara, Batu Jiwa) | `~14` tile (`105..118`) | `docs/superpowers/plans/2026-12-29-ourcraft-v1-7-nether-boss-endgame.md` *(belum dibuat)* |

Total terpakai setelah `v1.7`: `~119 / 128` tile — masih muat penuh di atlas `8×16` (`144×288`) tanpa perlu merombak UV atlas!

---

## Rincian 5 Sub-Plan Milestone

### Milestone 1 (`v1.3`): Core Survival Loop — Movement, Tidur/Death & Mobs/Combat *(P0 — Prioritas Pertama)*
**Kenapa duluan:** Menghidupkan dunia & memberi alasan bertahan hidup di malam hari.
- **Movement & Fisika Pemain (`player_controller.gd`, `survival_stats.gd`, `project.godot`):**
  - **Sneak / Crouch (`Ctrl` / `C`):** Kecepatan `0.45×`, tinggi kamera turun `1.62 → 1.28`, **edge-clamp anti jatuh dari tepi blok**.
  - **Oxygen / Napas Bawah Air:** Meter `oxygen` (`0..100`) berkurang saat mata di dalam `AIR (6)`, pulih instan di udara, damage tenggelam saat `0`, bar oksigen kontekstual di HUD (muncul hanya saat `< 100`).
  - **Fall Damage:** Jatuh `> 3.5` blok ke blok padat non-air mengurangi HP secara proporsional (`(dist - 3.5) * 9.0`), diredam armor/pasif.
  - **Kamera 3rd-Person (`V` / `F7`):** Toggle 1st-person ↔ 3rd-person belakang (menghindari bentrok dengan `F5` `debug_time`, dengan raycast anti-tembus dinding + mesh avatar blok sederhana).
- **Tidur & Death/Respawn Loop (`voxel_interactor.gd`, `hud_controller.gd`, `day_night_cycle.gd`):**
  - Blok `TIKAR_TIDUR (45)` (craft dari `TALI_SERAT` + `DAUN_*`/`PAPAN_KAYU`): tekan `F` untuk set respawn point (`bed_spawn`), dan jika malam (`time_of_day >= 0.72` atau `< 0.22`) tanpa monster dekat (`<= 8 m`), lewati malam ke pagi (`0.25`) + pulihkan stamina/HP sebagian.
  - **Death Screen Overlay:** Saat HP = `0`, tampilkan modal *"Kamu Tumbang"* (penyebab kematian, tombol `Bangun di Tikar / Titik Awal` + opsi mode *Simpan Tas* vs *Jatuhkan Tas* di lokasi mati).
- **Sistem Mob & Combat (`scripts/entities/mob_registry.gd`, `scripts/entities/mob_manager.gd`, `scripts/entities/mob_actor.gd`):**
  - **Arsitektur ringan:** Maks `16` mob aktif dalam radius `36 m`, despawn otomatis `> 48 m`, mesh blok prosedural low-poly (BoxMesh per anggota tubuh + animasi jalan/serang/hit-flash merah), AI state machine sederhana (`IDLE`, `WANDER`, `FLEE`, `CHASE`, `ATTACK`).
  - **2 Mob Pasif (siang):** `Ayam Hutan` (drop `Daging Mentah` + `Bulu`), `Babi Hutan` (drop `Daging Mentah` + `Kulit`). Bisa di-cook di `API_UNGGUN` / `TUNGKU` menjadi `Daging Panggang`.
  - **2 Mob Hostile (malam / ruang gelap):** `Hantu Rimba` (melee kejar pemain, terbakar saat fajar), `Bara Api` (spawn di `GUNUNG_BERAPI` / gua dalam, tahan api, drop `Esensi Bara`).
  - **Combat & Senjata:** `TOMBAK_KAYU/BATU/BESI`, `KERIS_PUSAKA` (slot equip baru `"weapon"` atau dipakai langsung dari hotbar), `PERISAI_KAYU` (tahan klik kanan mengurangi damage `65%`), melee hit raycast + knockback + invulnerability frame `0.4s` + SFX pukul/kena hit.
- **Estimasi:** 7–8 tasks TDD.

### Milestone 2 (`v1.4`): Bangunan Fungsional, Pertanian & Fluida Terbatas *(P1)*
**Kenapa kedua:** Membuat rumah benar-benar fungsional dan membuka loop pangan berkelanjutan.
- **Blok Non-Kubus & Interaktif (`chunk_mesher.gd`, `block_registry.gd`, `voxel_interactor.gd`, `station_store.gd`):**
  - `PINTU_KAYU` (buka/tutup `F`, solid saat tutup, pass-through saat buka, collision ikut berubah).
  - `TANGGA_BAMBU` (climbable di `PlayerController`: tekan `W`/`Jump` naik vertikal, anti-fall damage).
  - `PAGAR_KAYU` (tinggi collision `1.5` blok sehingga mob/pemain tidak bisa melompati).
  - `LEMPENG_KAYU` & `LEMPENG_BATU` (half-slab `0.5` tinggi) + `TANGGA_BLOK` (stair mesh 2-step di `ChunkMesher`).
- **Pertanian & Pertumbuhan (`scripts/world/crop_manager.gd`, `item_catalog.gd`, `recipe_registry.gd`):**
  - `CANGKUL_KAYU/BATU/TEMBAGA/BESI`: klik kanan pada `TANAH`/`RUMPUT`/`TANAH_SUBUR` mengubah jadi `TANAH_GARAPAN` (lembap jika `<= 4` blok dari `AIR`).
  - `BIBIT_PADI` (3 tahap tumbuh: `PADI_1 → PADI_2 → PADI_3`, panen dapat `2–3` Padi + `1–2` Bibit) & `BIBIT_POHON` (tumbuh jadi pohon tropis/kelapa/akasia setelah tick periodik).
- **Ember & Aliran Fluida Terbatas (`block_physics.gd`, `voxel_interactor.gd`):**
  - `EMBER_BESI` (ambil/tuang `AIR` atau `LAVA`).
  - Aliran air/lava sederhana terbatas (`max_spread = 7` untuk air, `3` untuk lava, batas kerja `<= 24` sel/tick di `BlockPhysics` agar FPS tetap stabil; pertemuan `AIR + LAVA` membentuk `OBSIDIAN` / `BATU`).
- **Estimasi:** 7 tasks TDD.

### Milestone 3 (`v1.5`): Gua 3D Dalam, Struktur Nusantara, Durability, Pesona & Jamu *(P1/P2)*
**Kenapa ketiga:** Memberi alasan eksplorasi jauh dan progresi mid-to-endgame seperti Minecraft.
- **Gua & Struktur Prosedural (`world_gen.gd`, `scripts/world/structure_gen.gd`):**
  - Pintu masuk gua dari permukaan (tunnel noise 3D terhubung ke gua bawah) + lapisan `BATU_DALAM` (`y <= 14`) + `BIJIH_GIOK` (padanan Diamond/Emerald).
  - 2 Struktur deterministik cross-chunk: `Pondok Rimba` (di `HUTAN_TROPIS`/`SAVANA_SAWAH`) dan `Reruntuhan Candi` (di `RAWA_BAMBU`/`GUNUNG_BERAPI`), masing-masing berisi `Peti Kayu` dengan loot deterministik per seed+koordinat.
- **Durability & Perbaikan (`inventory.gd`, `item_catalog.gd`, `hud_controller.gd`):**
  - Slot metadata `durability` per alat/senjata/armor, bar tipis warna hijau→kuning→merah di slot hotbar/tas, perbaikan di `MEJA_TEMPA` menggunakan bahan dasar.
- **XP, Pesona Pusaka & Jamu (`scripts/progression/xp_enchant_system.gd`, `scripts/progression/advancement_manager.gd`):**
  - XP dari mining ore, smelting, dan mengalahkan mob.
  - `MEJA_PESONA`: pakai XP + `Giok` untuk memberi 1 pesona (`Tajam`, `Cepat Gali`, `Awet`, `Hemat Bakar`) ke alat/senjata.
  - `KUALI_JAMU`: seduh `TABUNG_AIR_ISI` + bahan bioma menjadi 4 Jamu berdurasi (`Jamu Bugar`, `Jamu Tahan Bara`, `Jamu Langkah Cepat`, `Jamu Pulih`).
  - **Pencapaian (Advancements):** 16 milestone progresi (dari *"Kapak Pertama"* sampai *"Penakluk Bara"*) dengan toast notifikasi + tab ringkas di Menu `E`.
- **Estimasi:** 8 tasks TDD.

### Milestone 4 (`v1.6`): Mekanik Sinyal (Redstone Nusantara) & Otomasi *(P2)*
**Kenapa keempat:** Membuka kreativitas teknik & otomasi berbasis blok.
- **Engine Sinyal (`scripts/world/redstone_manager.gd`):**
  - Propagasi sinyal diskret `0..15` berbasis BFS terbatas (`MAX_UPDATES_PER_TICK = 128`), deterministik, tanpa infinite loop.
  - Komponen: `SERBUK_BARA` (kabel), `OBOR_BARA` (sumber + inverter), `TUAS_KAYU` (toggle), `TOMBOL_BATU` (pulsa `1.0s`), `PELAT_TEKAN` (aktif saat diinjak pemain/mob), `LAMPU_BARA` (menyala jika berdaya), `PINTU_BESI` (hanya terbuka lewat sinyal).
  - Otomasi ringan: `PISTON_KAYU` (dorong 1–4 blok padat non-station) & `CORONG_BAMBU` (hopper: tarik item jatuh di atasnya dan dorong ke `PETI_KAYU`/`TUNGKU` di bawah/samping setiap `0.8s`).
- **Estimasi:** 6–7 tasks TDD.

### Milestone 5 (`v1.7`): Dimensi Kedua (*Kawah Gaib*), Boss & Endgame *(P3)*
**Kenapa terakhir:** Puncak progresi survival setelah seluruh fondasi siap.
- **Dimensi & Portal (`scripts/world/dimension_manager.gd`, `chunk_manager.gd`, `world_gen.gd`):**
  - Bingkai `OBSIDIAN` minimal `4×5` dinyalakan dengan `PEMANTIK_API` → memunculkan blok `PORTAL_GAIB`.
  - Memasuki portal mengganti `active_dimension` (`OVERWORLD ↔ KAWAH_GAIB`) dengan delta & seed terpisah, langit gelap kemerahan, gua langit-langit tertutup, 2 bioma dimensi bawah (`Lembah Arang`, `Danau Magma`), bijih endgame `BIJIH_NIRMALA` (setara Netherite).
- **Boss Endgame (`scripts/entities/boss_raja_bara.gd`, `hud_controller.gd`):**
  - Dipanggil di `ALTAR_BOSS` dengan `3× Inti Bara` → muncul Bossbar atas layar, 2 fase serangan (lempar bola api + hentakan area), drop `Mahkota/Batu Nirmala` + pencapaian akhir.
- **Di Luar Scope Single-Player (`v2.0` opsional terpisah):** Multiplayer LAN/Dedicated Server, Chat/Commands, dan Resource Pack eksternal — sengaja dipisah karena membutuhkan arsitektur `MultiplayerAPI` authoritative server.
- **Estimasi:** 6–7 tasks TDD.

---

## Urutan Eksekusi yang Disarankan

1. **Tulis & eksekusi Plan Detail `v1.3`** (Movement, Tidur/Death, Mobs & Combat) — dampak gameplay paling besar.
2. **Tulis & eksekusi Plan Detail `v1.4`** (Bangunan Fungsional, Pertanian, Ember & Fluida).
3. **Tulis & eksekusi Plan Detail `v1.5`** (Gua Dalam, Struktur, Durability, Pesona, Jamu & Advancements).
4. **Tulis & eksekusi Plan Detail `v1.6`** (Redstone Nusantara & Otomasi).
5. **Tulis & eksekusi Plan Detail `v1.7`** (Dimensi Kawah Gaib & Boss Endgame).

> Catatan sebelum mulai coding `v1.3`: branch saat ini (`feat/held-item-assets`) memiliki seluruh fitur v1.0–v1.2 (`d49d63d`) yang belum di-merge ke `main`. Disarankan rapikan/merge `feat/held-item-assets` atau buat branch baru per milestone (`feat/v1-3-mobs-combat`, dst.).
