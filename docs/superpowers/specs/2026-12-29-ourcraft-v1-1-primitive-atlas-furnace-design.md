# Desain OurCraft v1.1 — Primitif Nusantara, Atlas 8×16, Tungku, Peti & Visual Interaktif

Dokumen ini melengkapi [2026-12-27-ourcraft-v1-design.md](file:///c:/Users/LENOVO/Documents/antigravity/OurCraft/docs/superpowers/specs/2026-12-27-ourcraft-v1-design.md) dengan paket konten lengkap (**Paket 2 / Opsi B / Pendekatan B**) serta lapisan **feedback & visual interaktif** saat merakit, menempa, melebur, memasak, dan menambang.

## 1. Tujuan & Mengapa

- **Masalah awal game:** Pemain spawn tanpa alat, tidak ada alat `Kayu`, dan `Meja Tempa` butuh `4 Batu` sementara `Bambu` hanya ada di Rawa — akibatnya pemain di luar Rawa terpaksa memukul `Batu` dengan tangan kosong.
- **Celah konten:** `Tanah Liat` dan `Pasir` belum punya jalur olahan; hanya `Api Unggun` yang bercahaya; tidak ada storage tambahan (`Peti`); belum ada alat gali tanah (`Sekop`); blok bangunan Nusantara masih terbatas.
- **Kebutuhan interaktivitas:** Proses membuat/memproses barang (menempa gear, melebur di `Tungku`, memasak di `Api Unggun`, memecah blok, mengisi air) masih terasa datar (hanya teks toast).
- **Hasil yang dituju:**
  1. Progresi awal realistis **Primitif Nusantara (Opsi B)** yang **0% soft-lock di semua 4 bioma**.
  2. Atlas diperluas ke **`8×16` (128 slot, `144×288 px`)**.
  3. Sistem peleburan **`Tungku`** & penyimpanan **`Peti Kayu`** tersimpan atomic di `slot_1.json`.
  4. Semua blok bangunan Nusantara, **`Obor Bambu`**, dan **`Tabung Air Bambu`** terintegrasi penuh dengan `HeldItemViewmodel`, ikon UI `16×16`, tooltip, dan filter Craft.
  5. **Feedback & visual interaktif** (`CPUParticles3D` kubus piksel ter-pool, animasi tempa/bara/progres/hasil kartu) yang ringan di Intel UHD (`gl_compatibility`).

## 2. Goals, Non-Goals & Anti-Goals

- **Goals:**
  - Rantai awal: Tangan kosong → `Serat Alam`/`Tongkat`/`Kerikil` → `Tali Serat` → `Kapak/Beliung Batu Kasar` → Kayu → `Meja Tempa` → `Batu` → `Tungku` → `Batangan Tembaga/Besi` → `Pusaka`.
  - Tier gate nyata untuk `Kayu`, `Batu`/`Batu Bara`, `Tembaga`, `Besi`, dan `Obsidian`/`Batu Pusaka`.
  - 11 blok baru, 7 item non-blok baru, 10 gear baru (`Sekop` 6 varian + slot `"shovel"`).
  - Peleburan real-time di `Tungku` dan simpan/muat atomic untuk `chests` & `furnaces`.
  - Visual interaktif ter-pool saat menambang, menebang, menempa, melebur, memasak, dan mengisi air.
- **Non-Goals:**
  - Musuh/NPC, senjata tempur (`Keris`/`Tombak`), dan aktivasi skill `Bertarung` (tetap v2).
  - Sistem pertanian/cangkul otomatis atau pipa/hopper antar peti-tungku.
  - Simulasi fluida mengalir, physics item drops (`RigidBody3D`), atau rotasi blok 4-arah.
  - `Tempat Tidur` / skip malam dan auto-save berkala.
- **Anti-Goals:**
  - **Soft-lock bioma:** pemain tidak boleh terjebak tanpa bahan alat primitif di bioma mana pun.
  - **Kehilangan item tak sengaja:** `Peti Kayu` dan `Tungku` tidak boleh hancur saat masih berisi item.
  - **Stutter Intel UHD:** tidak boleh ada `OmniLight3D` atau `CPUParticles3D` tanpa batas pool, dan tidak boleh kembali ke remesh sinkron di main thread.

## 3. Batasan (Constraints)

- Engine Godot `4.4.1`, renderer `gl_compatibility`, viewport `1152×648`, GPU Intel(R) UHD Graphics.
- Bahasa Indonesia di seluruh UI/nama/resep; pertahankan `UDARA = 0` dan `AIR = 6`.
- `WorkerThreadPool` safety: jangan sentuh static cache/mutable array dari worker thread; `lit_furnaces` dikirim sebagai salinan dictionary koordinat lokal per chunk (snapshot) ke `ChunkMesher.build_mesh_data()`.
- Headless-safe PNG loading: **`Image.load(ProjectSettings.globalize_path(res_path))` sebelum `ResourceLoader` fallback** (perbaiki juga `scripts/main.gd:235-243` agar konsisten).
- Semua PNG baru (`atlas_padded.png` & item sprites) wajib dibuat oleh skrip Python Pillow deterministik dengan `--self-check`.
- Backward compatibility save `slot_1.json`: file lama tanpa `"chests"`, `"furnaces"`, atau `"shovel"` tetap termuat tanpa error.
- Jangan sentuh untracked `Cargo.lock`.

## 4. Pendekatan yang Dipertimbangkan

| Pendekatan | Ringkasan | Trade-off | Keputusan |
|---|---|---|---|
| **A — Atlas `8×8` (64 slot), tanpa `Tungku`** | 51/64 slot terpakai; `Kaca`/`Bata`/`Bijih` langsung dirakit di `Meja Tempa`. | Cepat & minim risiko, tanpa peleburan `Batangan` dan atlas cepat penuh. | Tidak dipilih |
| **B — Atlas `8×16` (128 slot) + Sistem `Tungku`** | Perbesar atlas ke `144×288 px`, tambah `Tungku` (fuel + timer), `Batangan`, `Peti Kayu`, `Obor Bambu`, Primitif + Bangunan + Visual Interaktif. | Kompleksitas sedang (`StationStore`, 5 material chunk, migrasi resep ore → batangan), namun gameplay jauh lebih hidup & 73 slot cadangan untuk v2+. | **Dipilih pengguna** |

## 5. Rincian Desain

### 5.1 Atlas `8×16` (`tools/generate_atlas.py` & `BlockRegistry`)
- `GRID_COLS = 8`, `GRID_ROWS = 16`, `SLOT_SIZE = 18`, `ATLAS_W = 144`, `ATLAS_H = 288` (menggantikan `ATLAS_PX`).
- `tile_uv_rect(tile_idx)` memakai `1.0 / ATLAS_W` untuk X dan `1.0 / ATLAS_H` untuk Y.
- `generate_atlas.py` diperbarui agar memeriksa `(ATLAS_W, ATLAS_H)` (bukan persegi).
- Tile `0..39` **tidak diubah**. Tile baru `40..54` (**55/128** terpakai, **73 slot cadangan**):
  - `40`: `obor_bambu` (cutout cross-quad kecil, emissive)
  - `41`: `peti_kayu_depan`, `42`: `peti_kayu_samping_atas`
  - `43`: `tungku_depan_mati`, `44`: `tungku_depan_nyala`, `45`: `tungku_samping`, `46`: `tungku_atas`
  - `47`: `bata_tanah_liat`, `48`: `batu_candi`, `49`: `dinding_bilik`, `50`: `atap_rumbia`
  - `51`: `kaca` (translucent dengan bingkai tipis pixel & kilap diagonal)
  - `52`: `papan_kelapa`, `53`: `papan_akasia`, `54`: `semak_kering`
- *(Default dari builder-check: wajah depan `PETI_KAYU`/`TUNGKU` selalu menghadap `+Z` (`Vector3i.BACK`), dan `ItemAssetRegistry.get_item_icon()` mengambil `Vector3i.BACK` untuk keduanya agar ikon UI menampilkan sisi depan.)*

### 5.2 Blok Baru (`34..44`, `MAX_BLOCK_ID = 44`) & 5 Material Chunk
Untuk mendukung `OBOR_BAMBU` dan wajah depan `TUNGKU` menyala di malam hari *(default builder-check #1)*:
- Tambah surface & material ke-5 di `ChunkMesher` + `main.gd`: **`emissive_cutout`** (`ALPHA_SCISSOR` + `emission_enabled` + `CULL_DISABLED`), khusus `OBOR_BAMBU`!
- Tambah parameter opsional `lit_furnaces: Dictionary = {}` (`local Vector3i -> true`) pada `ChunkMesher.build_mesh_data(chunk, neighbor_slices, lit_furnaces)`. Pada blok `TUNGKU` yang menyala, **hanya face `+Z` (`Vector3i.BACK`, tile `44`)** yang diarahkan ke surface `emissive`; 5 face lainnya tetap `opaque`!
- Perbaiki helper kategori `BlockRegistry.is_translucent_liquid_or_glass()` (atau pastikan `is_translucent` tidak lagi mencampur `is_cutout` pada jalur material) serta dukung `translucent_material` di `ChunkManager._material_for_proxy()` dan `HeldItemViewmodel._material_for_item()` untuk `KACA`.

| ID | Nama | Kategori & Kolisi | Catatan |
|---|---|---|---|
| `34` | `OBOR_BAMBU` | `emissive_cutout` cross-quad, non-solid, targetable | Light pool (`MAX_STATION_LIGHTS = 8`, range `12m`, tanpa shadow); runtuh jika tumpuan hancur |
| `35` | `PETI_KAYU` | `opaque`, solid | `16` slot/peti, buka lewat `F`, blokir hancur jika tidak kosong |
| `36` | `TUNGKU` | `opaque` (+ face `+Z` `emissive` saat menyala), solid | Blokir hancur jika masih berisi item |
| `37` | `BATA_TANAH_LIAT` | `opaque`, solid | Hasil lebur `TANAH_LIAT` ×2 di `Tungku` |
| `38` | `BATU_CANDI` | `opaque`, solid | Craft `4 Batu/Batu Vulkanik` → `4` |
| `39` | `DINDING_BILIK` | `opaque`, solid | Craft `4 Bambu + 1 Tali Serat` → `4` |
| `40` | `ATAP_RUMBIA` | `opaque`, solid | Craft `3 Daun/Padi + 1 Tali Serat` → `4` |
| `41` | `KACA` | `translucent`, **solid + kolisi**, non-opaque | Hasil lebur `1 Pasir` → `1` di `Tungku` |
| `42` | `PAPAN_KELAPA` | `opaque`, solid | Craft `1 Kayu Kelapa` → `4` |
| `43` | `PAPAN_AKASIA` | `opaque`, solid | Craft `1 Kayu Akasia` → `4` |
| `44` | `SEMAK_KERING` | `cutout` cross-quad, non-solid, targetable | Muncul di `GUNUNG_BERAPI` & `SAVANA_SAWAH`; runtuh jika tumpuan hancur |

### 5.3 Item Non-Blok (`201..207`) & Gear Baru (`100, 106, 110, 116, 140..145`)
Perbarui `ItemCatalog`:
- Perbarui komentar ID non-blok (`100..145` gear, `201..207` bahan/utilitas).
- Tambah `ItemCatalog.get_max_stack(item_id: int) -> int` (`1` untuk gear dan `206`/`207`, `64` untuk lainnya) dan `ItemCatalog.is_valid_item_id(item_id: int) -> bool`.
- Pakai `get_max_stack()` di `Inventory.add_item`, `_has_space_for`, `from_dict`, serta `get_item_name()` di `UiTheme`, `RecipeRegistry`, dan `HudController` (jangan langsung memanggil `_Blocks.get_name_id()` agar tidak muncul `"Tidak Dikenal"`).
- **Item non-blok (`201..207`, `is_placeable = false`):**
  - `TONGKAT = 201` (64), `SERAT_ALAM = 202` (64), `TALI_SERAT = 203` (64), `BATANGAN_TEMBAGA = 204` (64), `BATANGAN_BESI = 205` (64), `TABUNG_AIR = 206` (1, kosong), `TABUNG_AIR_ISI = 207` (1, isi — `F`/`RMB` minum `+35 Haus`, balik jadi `206`).
- **Gear baru (slot baru `"shovel"`):**
  - Primitif (Tier 1, `1.15x`): `BELIUNG_KASAR = 100`, `KAPAK_KASAR = 110`
  - Kayu (Tier 1, `1.35x`): `BELIUNG_KAYU = 106`, `KAPAK_KAYU = 116`
  - `SEKOP` (slot `"shovel"`): `SEKOP_KAYU = 140` (T1, `1.35x`), `SEKOP_BAMBU = 141` (T1, `1.45x`), `SEKOP_BATU = 142` (T2, `1.95x`), `SEKOP_TEMBAGA = 143` (T3, `2.55x`), `SEKOP_BESI = 144` (T4, `3.35x`), `SEKOP_PUSAKA = 145` (T5, `4.30x`).
  - Pasif `Sekop` Langka/Pusaka: `PASSIVE_RINGAN_TANGAN` (+15% cepat). *(Default builder-check #4.)*
- `Inventory.EQUIP_KEYS = ["pickaxe", "axe", "shovel", "head", "body"]` + `shovel_tier`/`shovel_speed`/`shovel_stamina_mult` di `get_equipment_modifiers()`.
- `HeldItemViewmodel.resolve_display_item()`: kenali `"shovel"` sebagai `mode = "tool"` dan tarik saat menarget blok `TOOL_SHOVEL`.
- `tools/generate_item_assets.py`: tambah **17 sprite `16×16` RGBA** (total `35` item PNG).

### 5.4 Progresi Primitif Nusantara (Opsi B) & Tier Gate
- **Anti soft-lock `WorldGen`:**
  - Sebar bercak `KERIKIL` permukaan (~6% sel darat di atas air) di **semua 4 bioma**.
  - Tambah `SEMAK_KERING` di `GUNUNG_BERAPI` (~10%) dan `SAVANA_SAWAH` (~6%).
  - *(Default builder-check #2: `GUNUNG_BERAPI` sengaja tidak punya kayu besar — pemain membuat Batu Kasar & Obor dulu, lalu turun gunung untuk mencari kayu untuk `Meja Tempa`/`Api Unggun`.)*
- **Drop tanaman (non-kreatif):** *(default builder-check #4)*
  - `SEMAK_KERING` selalu drop `1 Tongkat + 1 Serat Alam` (tanpa bloknya).
  - `DAUN_TROPIS`, `DAUN_KELAPA`, `DAUN_AKASIA`: drop blok + peluang `45%` `1 Tongkat` dan `65%` `1 Serat Alam`.
  - `PADI_LIAR`: drop blok + peluang `65%` `1 Serat Alam`.
- **API `BlockRegistry.get_min_tool_tier(block_id) -> int` & `VoxelInteractor`:**
  - `TOOL_AXE` T1 (`KAYU_TROPIS`, `KAYU_KELAPA`, `KAYU_AKASIA`) — pesan: `"Butuh minimal Kapak Batu Kasar untuk menebang kayu!"`.
  - `TOOL_PICKAXE` T1 (`BATU`, `BATU_VULKANIK`, `BATU_BARA`) — `"Butuh minimal Beliung Batu Kasar untuk menggali %s!"`.
  - `TOOL_PICKAXE` T2 (`BIJIH_TEMBAGA`) — `"Butuh minimal Beliung Batu untuk menggali %s!"`.
  - `TOOL_PICKAXE` T3 (`BIJIH_BESI`) — `"Butuh minimal Beliung Tembaga untuk menggali %s!"`.
  - `TOOL_PICKAXE` T4 (`OBSIDIAN`, `BATU_PUSAKA`) — `"Butuh minimal Beliung Besi untuk menggali %s!"`.
  - `TOOL_SHOVEL` T0 (tidak di-gate; sekop mempercepat + `2 XP Menambang`): `TANAH`, `RUMPUT`, `RUMPUT_RAWA`, `RUMPUT_KERING`, `TANAH_SUBUR`, `PASIR`, `KERIKIL`, `LUMPUR`, `TANAH_LIAT`, `ABU_VULKANIK`.
  - Semua blok buatan sendiri (`PAPAN_*`, `MEJA_TEMPA`, `PETI_KAYU`, `TUNGKU`, `API_UNGGUN`, `DINDING_BILIK`, `ATAP_RUMBIA`, `BATU_CANDI`, `BATA_TANAH_LIAT`, `KACA`): `min_tier = 0`.
  - `BlockPhysics` meruntuhkan `OBOR_BAMBU` & `SEMAK_KERING` bila blok tumpuannya hancur.

### 5.5 Resep Lengkap (`RecipeRegistry`)
Grup baru: `"plank"` (`PAPAN_KAYU | PAPAN_KELAPA | PAPAN_AKASIA`), `"leaves"` (`DAUN_TROPIS | DAUN_KELAPA | DAUN_AKASIA | PADI_LIAR`), `"stick_or_bamboo"` (`TONGKAT | BAMBU`).

- **Tangan (tidak butuh `Meja Tempa`):**
  - `tali_serat`: `2 Serat Alam` → `1`
  - `tongkat_papan`: `2 Papan` → `4` | `tongkat_bambu`: `1 Bambu` → `2`
  - `beliung_kasar`: `2 Kerikil + 1 Tongkat + 1 Tali Serat` → `1`
  - `kapak_kasar`: `2 Kerikil + 1 Tongkat + 1 Tali Serat` → `1`
  - `papan_kayu`: `1 Kayu Tropis` → `4` | `papan_kelapa`: `1 Kayu Kelapa` → `4` | `papan_akasia`: `1 Kayu Akasia` → `4`
  - `meja_tempa`: `4 Papan + 2 Tali Serat` → `1` *(tanpa batu!)*
  - `api_unggun`: `3 Kayu + 2 Batu` → `1`
  - `obor_bambu`: `1 Tongkat/Bambu + 1 Batu Bara` → `4`
  - `tabung_air`: `2 Papan/Bambu + 1 Tali Serat` → `1` *(dua resep atau grup)*
  - `beliung_kayu`: `3 Papan + 2 Tongkat` | `kapak_kayu`: `3 Papan + 2 Tongkat` | `sekop_kayu`: `1 Papan + 2 Tongkat`
  - `beliung_bambu`: `3 Bambu + 2 Tongkat` | `kapak_bambu`: `3 Bambu + 2 Tongkat` | `sekop_bambu`: `1 Bambu + 2 Tongkat`
  - `caping`: `3 Bambu + 2 Padi Liar`
- **Meja Tempa** *(default builder-check #5; tidak perlu `Batu Bara` lagi pada tool karena ore sudah dilebur di `Tungku`)*:
  - `tungku`: `8 Batu/Batu Vulkanik` → `1`
  - `peti_kayu`: `6 Papan + 2 Tali Serat` → `1`
  - `batu_candi`: `4 Batu/Batu Vulkanik` → `4` | `dinding_bilik`: `4 Bambu + 1 Tali Serat` → `4` | `atap_rumbia`: `3 Daun/Padi + 1 Tali Serat` → `4`
  - `beliung_batu`: `3 Batu + 2 Tongkat` | `kapak_batu`: `3 Batu + 2 Tongkat` | `sekop_batu`: `1 Batu + 2 Tongkat`
  - `beliung_tembaga`: `3 Batangan Tembaga + 2 Tongkat` | `kapak_tembaga`: `3 Batangan Tembaga + 2 Tongkat` | `sekop_tembaga`: `1 Batangan Tembaga + 2 Tongkat`
  - `beliung_besi`: `3 Batangan Besi + 2 Tongkat` | `kapak_besi`: `3 Batangan Besi + 2 Tongkat` | `sekop_besi`: `1 Batangan Besi + 2 Tongkat`
  - `beliung_pusaka`: `2 Batangan Besi + 2 Batu Pusaka + 2 Tongkat` | `kapak_pusaka`: `2 Batangan Besi + 2 Batu Pusaka + 2 Tongkat` | `sekop_pusaka`: `1 Batangan Besi + 2 Batu Pusaka + 2 Tongkat`
  - `baju_tenun`: `4 Padi Liar/Serat Alam + 2 Tali Serat`
  - `topi_vulkanik`: `3 Batangan Besi + 2 Batu Vulkanik`
  - `zirah_vulkanik`: `4 Batangan Besi + 2 Obsidian`

*(Update `HudController._refresh_craft_list()` agar menampilkan jumlah resep dinamis `len(_Recipes.get_all_recipes())`, bukan hardcode `"Semua 17 Resep"`.)*

### 5.6 Sistem Stasiun `StationStore` (`scripts/world/station_store.gd`)
Dipasang di `scenes/main.tscn`, diteruskan lewat `_world_refs()` di `scripts/main.gd`, dan dibersihkan pada `start_new_world()`:
- `chests`: `Vector3i -> Array[Dictionary]` (`16` slot).
- `furnaces`: `Vector3i -> Dictionary` (`input_id`, `input_cnt`, `fuel_id`, `fuel_cnt`, `output_id`, `output_cnt`, `fuel_left`, `fuel_max`, `progress`, `smelt_time`).
- **Resep lebur:** `BIJIH_TEMBAGA → BATANGAN_TEMBAGA (8s)`, `BIJIH_BESI → BATANGAN_BESI (10s)`, `PASIR → KACA (5s)`, `TANAH_LIAT → BATA_TANAH_LIAT ×2 (6s)`, `PADI_LIAR → NASI_PANGGANG (4s)`.
- **Fuel:** `BATU_BARA = 60s`, `KAYU_* = 18s`, `PAPAN_* = 12s`, `BAMBU/TONGKAT = 6s`.
- **Semantik `fuel_left` & `is_lit`:** *(default builder-check #3)* `fuel_left` tetap terbakar sampai habis ala Minecraft; `is_lit` bernilai `true` selama `fuel_left > 0`; lebur berhenti aman bila output tidak cocok atau `output_cnt + out_qty > 64`.
- **Signals:** `furnace_lit_changed(wpos: Vector3i, is_lit: bool)`, `furnace_output_ready(wpos: Vector3i, item_id: int)`, `chest_changed(wpos: Vector3i)`.
- **Proteksi hancur:** `VoxelInteractor._complete_break()` menolak memecah `PETI_KAYU`/`TUNGKU` jika tidak kosong.
- **Save/Load:** kunci `"x,y,z"` di JSON opsional `"chests"` & `"furnaces"` (backward-compatible).

### 5.7 UI Panel `Peti`, `Tungku`, Equipment 5 Slot & Prompt `[F]`
- **Panel `Peti Kayu`:** `4×4` (`16` slot) di atas + `32` slot Tas di bawah; 1 klik memindahkan tumpukan (partial merge diizinkan); `E`/`Esc` menutup tanpa mem-pause `SceneTree`.
- **Panel `Tungku`:** slot `Bahan`, slot `Bahan Bakar`, bar api animasi (`fuel_left/fuel_max`), panah progres lebur (`progress/smelt_time` + % & sisa detik), slot `Hasil` (klik ambil), dan Tas `32` slot di bawah.
- **Tab Equipment (5 slot):** grid 3×2 rapi dengan tinggi ringkas agar tetap lolos `bag_bottom_at_648 < 556.0`.
- **Prompt `[F]` (`VoxelInteractor.get_interact_prompt()` & `_try_interact()`):**
  `PETI_KAYU → "[F] Buka Peti Kayu"` | `TUNGKU → "[F] Buka Tungku"` | `MEJA_TEMPA` | `API_UNGGUN` | `TABUNG_AIR` di `AIR → "[F] Isi Tabung Air"` | `AIR` (minum) | `TABUNG_AIR_ISI → "[F] Minum Tabung Air"` | makanan.

### 5.8 Fitur & Visual Interaktif (`EffectsManager`, `scripts/world/effects_manager.gd`)
Semua efek memakai **`CPUParticles3D` kubus piksel ter-pool** (`0.06m` tanpa shadow, `gl_compatibility`-safe untuk Intel UHD) + animasi UI halus:
1. **Menempa di `Meja Tempa`:**
   - Bar progres tempa singkat **`0.45s`** di UI (klik tombol `Tempa` → bar emas bergerak + 2 bunyi ketukan/anvil di akhir → item masuk Tas; kerajinan tangan biasa tetap instan!).
   - **Semburan percikan bara/emas** di atas `Meja Tempa` saat selesai (lebih besar & berkilau untuk `Langka` biru / `Pusaka` emas).
   - **Kartu popup hasil tempa** singkat (`~2.2s`) dengan ikon `32×32`, nama rarity, dan efek pasif.
2. **Memproses di `Tungku`:**
   - Wajah depan `TUNGKU` menyala emissive (`44`) + pool `OmniLight3D`.
   - **Pool partikel asap & bara kecil** naik dari `TUNGKU` menyala terdekat (maks `8` emitter aktif bersama `Api Unggun` / `Obor`).
   - UI `Tungku` menampilkan **bar api menyala berkedip** & **panah progres lebur real-time** + **flash slot hasil & SFX chime lembut** tiap 1 item selesai dilebur.
3. **Memasak di `Api Unggun`:**
   - Partikel asap/bara kecil naik; saat menekan `F` dengan `Padi Liar`, **semburan percikan masak** + suara desis singkat + toast berikon `+1 Nasi Panggang`.
4. **Menambang, Menebang & Mengisi Air:**
   - **Pool serpihan blok (`6` emitter one-shot)** dengan warna dominan blok (`hit` & `break`) agar memukul kayu/daun/batu/bijih terasa responsif.
   - **Percikan tetes air biru** saat mengisi `Tabung Air` atau minum di sungai/laut.
5. **Visual `Obor Bambu`:**
   - Titik api menyala emissive (`emissive_cutout`) + partikel bara/asap tipis dari obor terdekat.
6. **Feedback slot `Peti` / `Tungku`:**
   - Highlight singkat (`0.18s`) pada slot tujuan saat item berpindah dengan 1 klik.

### 5.9 Animasi Dunia, Tangan & UI (`EffectsManager`, `HeldItemViewmodel`, `HudController`)
Semua animasi bersifat prosedural ringan (tanpa rig tulang, `gl_compatibility`-safe, dan `TWEEN_PAUSE_PROCESS` jika menyentuh `Pause`):
1. **Animasi Stasiun di Dunia 3D:**
   - **`Meja Tempa`:** selama `0.45s` menempa, preview mini item + palu voxel melayang & mengetuk **2× turun-naik** di atas meja (sinkron SFX anvil) lalu menghilang saat percikan emas/biru meledak.
   - **`Peti Kayu`:** node tutup tipis berengsel ter-pool di atas peti aktif berayun terbuka (`0° → -65°`, `0.18s`) saat panel `Peti` dibuka dan menutup kembali saat ditutup.
   - **`Tungku`, `Api Unggun`, `Obor Bambu`:** flicker lembut `OmniLight3D` & denyut api kecil (serta pulse ringan tiap 1 hasil lebur `Tungku` selesai).
2. **Animasi Blok, Tangan & Target:**
   - **Placement proxy pop-in:** kubus proxy baru muncul dengan skala `0.85 → 1.0` selama `0.10s` ease-out agar menaruh blok terasa *snappy*.
   - **TargetHighlight progresif:** wireframe target bergetar tipis dan berubah warna dari gelap → emas/oranye mendekati `100%` progres gali.
   - **Aksi tangan baru (`HeldItemViewmodel`):** animasi `trigger_scoop()` (celup & angkat) saat mengisi `Tabung Air`, serta swing interaksi saat membuka stasiun / memanggang.
3. **Animasi UI (`HudController`):**
   - **Panel Menu `E` / `Peti` / `Tungku` / `Pause`:** fade-in & slide/scale ringan `0.14s`.
   - **Slot & tombol:** pop skala tipis saat item pindah (`Peti` ↔ `Tas` ↔ `Tungku`) atau gear terpasang.
   - **Kartu hasil tempa:** slide-up + pop (`1.0 → 1.08 → 1.0` dengan shimmer rarity untuk `Langka`/`Pusaka`) lalu fade-out halus.
   - **Toast pill:** slide-in dari kanan + fade-out.
   - **UI `Tungku`:** nyala api berkedip/berombak + panah progres lebur bergerak kontinu.

## 6. Yang Diserahkan ke Implementer / Perencana

- Desain piksel `16×16` untuk `15` tile atlas baru & `17` sprite item baru (konsisten dengan palet hangat Nusantara).
- Pembaruan tes lama yang terpengaruh (`test_item_catalog.gd`, `test_voxel_math.gd`, `test_voxel_interactor.gd`, `test_recipes_and_forge.gd` jika assert count/ore).
- Dekomposisi task TDD terukur di tahap `/writing-plans` setelah dokumen ini disetujui pengguna.
