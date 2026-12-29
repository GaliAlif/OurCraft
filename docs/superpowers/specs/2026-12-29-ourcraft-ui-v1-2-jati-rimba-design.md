# Desain UI OurCraft v1.2 — Jati-Rimba & Kuningan Antik

Dokumen ini mengunci referensi gaya UI baru yang menggabungkan:
1. **Referensi Menu (*Tatsu AFTER* — Pixel-Art 3-Kolom):** arsitektur panel lebar 3 kolom dengan siluet karakter & soket equipment **radial**, kolom tengah `STATS` + **tab kategori vertikal** (`ikon + kapital`) + tombol `URUTKAN →`, serta grid tas cekung dengan border rarity tajam.
2. **Referensi Bottom Dock (*Qian Kun* — Dock Terpadu):** satu kesatuan horizontal di dasar layar berisi hotbar persegi, **strip survival tipis** menyatu di tepi atas dock, pembatas emblem vertikal, kluster ikon menu mini, dan **medali bulat Tas** di ujung kanan.

Semua ornamen *cloud-scroll / yin-yang / sci-fi* diadaptasi menjadi identitas **Nusantara: Hijau Rimba Gelap + Kayu Jati/Arang + Kuningan Antik**.

## 1. Palet Warna & Token (`UiTheme` + `generate_ui_assets.py`)

| Token | Hex / RGBA | Peran |
|---|---|---|
| `COLOR_RIMBA` | `#1B3120` (alpha `0.97`) | Bingkai luar panel, header bar, dock rim |
| `COLOR_RIMBA_HI` | `#2B4B30` | Bevel atas/kiri frame rimba & tab hover |
| `COLOR_CHARCOAL` | `#0D1110` (alpha `0.96`) | Kanvas dalam panel agar ikon & rarity *pop* |
| `COLOR_SLOT_SLATE` | `#2D3233` | Sumur slot cekung (idle) |
| `COLOR_SLOT_SLATE_HI` | `#444B4D` | Bevel bawah/kanan sumur slot |
| `COLOR_KUNINGAN` | `#D4AF52` | Trim aktif, garis pemisah, judul penting |
| `COLOR_KUNINGAN_DIM` | `#927433` | Trim sekunder, angka hotkey, border tombol idle |
| `COLOR_OUTLINE` | `#050708` | Outline piksel `1 px` & bayangan teks |
| `COLOR_TEXT_WARM` | `#F5EACC` | Teks utama hangat |
| `COLOR_TEXT_MUTED` | `#ABA89D` | Subjudul & label pasif |

- Radius sudut wajib `0 px` (`TEXTURE_FILTER_NEAREST`), tanpa shadow GPU, ringan di Intel UHD (`gl_compatibility`).
- Rarity border slot tajam: Biasa = slate/putih halus, Langka = biru `#56A8FF`, Pusaka = emas/oranye `#F5B43B`.
- Pertahankan alias lama (`COLOR_JATI`, `COLOR_JATI_MID`, `COLOR_CANDI`, `COLOR_EMAS`, `COLOR_EMAS_DIM`, `COLOR_BAR_BG`, `COLOR_BORDER_DARK`) pada `UiTheme` dengan nilai yang diselaraskan agar caller lain tidak rusak.

## 2. Aset UI Piksel Deterministik (`tools/generate_ui_assets.py`)

- **Re-theme 5 frame 9-slice lama (`16×16` RGBA, margin `4 px`):** `panel_frame` (bingkai rimba + trim kuningan + inti arang), `slot_idle` (slate cekung bevel `1 px`), `slot_active` (sumur gelap + bingkai kuningan mengilap), `slot_hover` (trim hijau bambu terang), `pill_dark` (pill arang + border kuningan tipis).
- **Pertahankan 10 ikon HUD lama** (`hp`, `lapar`, `haus`, `suhu`, `stamina`, `pagi`, `siang`, `senja`, `malam`, `hujan`) tanpa perubahan siluet.
- **Tambah 10 tekstur `16×16` RGBA baru (total `UI_ASSETS = 25`):**
  - Frame/dock: `header_bar`, `slot_socket`, `dock_frame`, `dock_divider`, `dock_medallion`
  - Ikon tab/menu: `tab_tas`, `tab_craft`, `tab_equip`, `tab_skill`, `tab_pause`
- **Tambah 1 siluet karakter `32×48` RGBA:** `player_paperdoll.png` (diambil lewat `UiTheme.get_paperdoll_texture()`, tidak dimasukkan ke assert `16×16` `UI_ASSETS`).

## 3. Arsitektur Dock Bawah Terpadu (*Qian Kun* Nusantara, `1152×648`)

Total tinggi dock bawah: **`86 px`** (`y = 552..638`, menghemat ~`58 px` ruang vertikal dibanding HUD lama `y = 498..634`):
- **Band atas (`_stats_panel`, `offset_top = -96`, `offset_bottom = -72`, lebar `690 px` terpusat):**
  - Satu baris horizontal berisi 5 meter survival ramping (`HP`, `Lapar`, `Haus`, `Suhu` + status pendek, `Stamina`) menempel langsung di tepi atas dock tanpa celah.
- **Band utama (`_hotbar_dock`, `offset_top = -72`, `offset_bottom = -10`, lebar `690 px` terpusat, `dock_frame`):**
  - **Kiri–Tengah:** 8 slot hotbar persegi `46×46` (`30×30` ikon, angka `1–8` sudut kiri atas, jumlah sudut kanan bawah, border rarity untuk `Langka`/`Pusaka`).
  - **Pemisah:** `dock_divider` (`10×42`).
  - **Kluster menu mini (4 tombol `30×30`, `FOCUS_NONE`):** `Tas` (`tab_tas`), `Craft` (`tab_craft`), `Skill` (`tab_skill`), `Pause` (`tab_pause`) — klik membuka panel terkait.
  - **Medali ujung kanan:** `dock_medallion` (`46×46`, klik toggle Menu `E`) menampilkan ikon `tab_tas` + lencana `terisi/32`.
- `_active_block_label`: `offset_top = -126`, `offset_bottom = -102`.
- `_toast_box`: `offset_bottom = -104`.

## 4. Arsitektur Menu `E` 3-Kolom (*Tatsu AFTER*, `1152×648`)

Bounds panel: `offset_left = -480`, `offset_right = 480` (**`960 px`**), `offset_top = -280`, `offset_bottom = 200` (**`480 px`**, `y = 44..524`, jarak `28 px` bersih dari dock bawah di `y = 552`).

- **Header bar (`header_bar`, `38 px`):** ikon kiri, judul `"TAS & PERLENGKAPAN"`, subjudul singkat, tombol tutup `×` kanan.
- **Kolom Kiri (`252 px`) — Equipment Radial & Pasif Aktif (selalu tampil di semua tab Menu `E`):**
  - Atas: label `PASIF AKTIF` + 3 `slot_socket` (`34×34`) menampilkan efek pasif gear yang sedang terpasang (tooltip saat hover).
  - Tengah: siluet `player_paperdoll` (`96×144`, `NEAREST`) di tengah cincin melingkar piksel + **5 `slot_socket` berlabel** (`KEPALA` / `"head"`, `BELIUNG` / `"pickaxe"`, `KAPAK` / `"axe"`, `SEKOP` / `"shovel"`, `BADAN` / `"body"`). Klik slot terisi untuk melepas ke Tas; tooltip memakai `is_equipped = true`.
  - Bawah: ringkasan stat ringkas (`Tambang`, `Tebang`, `Gali`, proteksi `Panas/Dingin/Hujan`).
- **Kolom Tengah (`172 px`) — Stats, Tab Vertikal & Aksi:**
  - Atas: kartu `STATS` (5 baris ikon kiri + angka kanan rata kanan: `HP`, `Lapar`, `Haus`, `Suhu`, `Stamina`).
  - Tengah: **tab kategori vertikal** (`ikon + label kapital`, aktif = trim kuningan terang): `0: TAS`, `1: CRAFT`, `2: SKILL`.
  - Bawah: tombol **`URUTKAN →`** (`inventory.sort_storage_slots()`, hanya merapikan slot `8..31` dan membiarkan hotbar `0..7` tetap utuh).
- **Kolom Kanan (`expand_fill`, ~`496 px`) — Konten Aktif:**
  - **Tab `0` (`TAS`):** grid penyimpanan `8×3` (slot `8..31`, `48×48`), garis pemisah kuningan + label `HOTBAR (1–8)`, grid hotbar `8×1` (slot `0..7`, `48×48`), serta `Katalog Kreatif` scrollable di bawah saat Mode Kreatif aktif.
  - **Tab `1` (`CRAFT & TEMPA`):** status resep dinamis, toggle Katalis, filter chip (`Semua`, `Bisa Dibuat`, `Tangan`, `Tempa`), bar progres tempa `0.45s`, daftar resep ringkas pas lebar `~496 px`.
  - **Tab `2` (`SKILL`):** bar XP `Menambang`, `Menebang`, `Bertarung` + rincian bonus level & gear.

## 5. Konsistensi Panel Lain & Non-Goals

- **`Peti Kayu`, `Tungku`, `Pause`:** memakai `header_bar` seragam (ikon + judul + subjudul + `×`) dan bingkai `panel_frame` rimba-kuningan-arang; `Peti` & `Tungku` tetap memakai `offset_bottom = 200` (`y = 524 < 552`).
- **`Hasil Tempa Card`, `Tooltip`, Clock Pill, Banner Peringatan:** diselaraskan ke palet arang-rimba-kuningan (`0 px` radius).
- **Non-Goals:** tidak menambah slot armor kaki (`LEGS`), slot kosmetik (`SOCIAL`), sistem pet (`WISPER`), tombol sampah destruktif (`TRASH`), atau mata uang baru; tidak mengubah logika crafting, peleburan, save, maupun `ChunkMesher`.

## 6. Tambahan Performa & Interaktivitas v1.2

### 6.1 Optimisasi Kecepatan Penghancuran Blok
- Penyesuaian kekerasan (`BlockRegistry.get_hardness()`) agar terasa responsif namun tetap menjaga progresi tier alat:
  - `OBOR_BAMBU`, `SEMAK_KERING`: `0.08 → 0.05`
  - Tanah/pasir/kerikil/daun/padi/bambu: `0.16 → 0.11`
  - `KACA`: `0.35 → 0.20`
  - `DINDING_BILIK`, `ATAP_RUMBIA`: `0.45 → 0.28`
  - `KAYU_*`, `PAPAN_*`, `API_UNGGUN`, `MEJA_TEMPA`, `PETI_KAYU`: `0.65 → 0.42`
  - `BATU`, `BATU_VULKANIK`, `TUNGKU`, `BATA_TANAH_LIAT`, `BATU_CANDI`: `0.95 → 0.58`
  - `BATU_BARA`, `BIJIH_TEMBAGA`, `BIJIH_BESI`: `1.25 → 0.78`
  - `OBSIDIAN`, `BATU_PUSAKA`: `2.20 → 1.45`
- `VoxelInteractor`: `_break_cooldown` diturunkan (`0.12 → 0.06` saat tahan LMB, `0.14 → 0.08` saat tap instan), batas bawah durasi `0.08 → 0.05`, dan interval `mining_hit` diskalakan proporsional terhadap `_mining_duration` (`clampf(dur * 0.34, 0.10, 0.22)`).

### 6.2 Drop Blok/Item 3D Terlihat & Ter-pool (`DroppedItemManager`)
- File baru: `scripts/world/dropped_item_manager.gd` (`class_name DroppedItemManager extends Node3D`), dipasang di `scenes/main.tscn`, tanpa `RigidBody3D` agar tetap ringan di Intel UHD (`gl_compatibility`).
- **Batas pool ketat:** `MAX_DROPS = 48` node `MeshInstance3D` pakai-ulang (`SHADOW_CASTING_SETTING_OFF`, shared atlas/item material, reuse cache `ItemMeshBuilder`).
- **Merge tumpukan:** drop baru dengan `item_id` sama (`max_stack > 1`) dalam radius `1.5 m` digabung ke slot drop yang ada (hingga batas `get_max_stack()`).
- **Zero item loss:** bila seluruh `48` slot penuh, drop meluap/tertua langsung dimasukkan ke `inventory.add_item(...)`.
- **Kinematika ringan:** lemparan awal pop-arc (`vy = 3.4`, `vx/vz ∈ [-1.2, 1.2]`), gravitasi `-12.0`, deteksi lantai voxel via `chunk_manager.get_block_world()` (pantul kecil `0.25x` sekali), lalu *bobbing* (`sin(age * 3.2) * 0.05`) + putar Y (`1.8 rad/s`).
- **Pickup:** tunda **`0.22 s`** agar drop sempat terlihat, tarik magnetis radius **`2.6 m`** saat `inventory.has_space_for_item(id)`, ambil pada jarak **`0.65 m`**, despawn **`120.0 s`**.
- **Kompatibilitas tes & save:** bila `dropped_item_manager == null`, `VoxelInteractor` tetap langsung memanggil `inventory.add_item(...)`. `SaveManager` menyimpan/memuat kunci opsional `"drops"` (backward-compatible untuk save lama); `reset_all()` dipanggil pada `load_saved_world()` dan `start_new_world()`.

### 6.3 Animasi Interaktif untuk Setiap Proses
- **Menambang:** `TargetHighlight` bergetar halus + bergeser warna gelap → emas → merah-oranye, *crack-box* dalam yang menyusut/menguat mengikuti progres `0..1`, serta recoil kamera mikro saat blok pecah.
- **Menaruh blok:** proxy pop-in `0.85 → 1.0` + `EffectsManager.spawn_place_puff(wpos, color)`.
- **Merakit / Tempa / Sortir / Equip:** pop skala slot & tombol pada hand-craft, `URUTKAN →` cascade pop berurutan, flash + pop pada soket Equipment radial & `PASIF AKTIF`, serta kartu hasil tempa `0.45s` + palu 3D.
- **Tungku & Api Unggun:** bar api berkedip + chevron progres bergerak + pulse slot `Hasil` + `EffectsManager.spawn_smelt_burst(wpos)` & flare bara masak di `Api Unggun`.
- **Peti & Air:** tutup peti berengsel `0° ↔ -65°` + pop skala slot saat transfer `Peti ↔ Tas`; kurva `trigger_scoop()` celup-dan-angkat tegas di `HeldItemViewmodel` (saling eksklusif dengan `_consume_t`).
- **Dock & Pickup:** pop slot hotbar aktif saat ganti slot, hover scale pada ikon menu mini dock, dan pulse `dock_medallion` setiap item berhasil diambil.
