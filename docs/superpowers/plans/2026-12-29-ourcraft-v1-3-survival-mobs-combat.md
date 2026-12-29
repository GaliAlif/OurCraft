# OurCraft v1.3 — Core Survival Loop: Movement, Tidur/Death & Mobs/Combat Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` (recommended) or `superpowers:executing-plans` to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Melengkapi fondasi survival Minecraft di OurCraft (`v1.3`): Sneak anti-jatuh, Oksigen bawah air, Fall damage, Kamera 3rd-person (`V`/`F7`), `TIKAR_TIDUR` (skip malam + titik respawn), Death Overlay modal, serta sistem Mob pooled ringan (`Ayam Hutan`, `Babi Hutan`, `Hantu Rimba`, `Bara Api`) dan Combat melee/perisai.

**Architecture:** Subsistem mob diisolasi ke modul baru di `scripts/entities/` (`mob_registry.gd`, `mob_manager.gd`) tanpa `RigidBody3D` (kinematika voxel + raycast AABB analitik + pool visual maks 16 mob) agar tetap 60 FPS di Intel UHD (`gl_compatibility`). Fisika gerak, oksigen, fall damage, tidur, dan combat tetap tipis di `player_controller.gd`, `survival_stats.gd`, dan `voxel_interactor.gd`, dengan `main.gd` sebagai penghubung sinyal dan `SaveManager` menggunakan key opsional backward-compatible.

**Tech Stack:** Godot 4.4.1 (GDScript, `gl_compatibility`, `1152×648`), Python 3.13 + Pillow (`tools/generate_*.py`), `tests/run_tests.gd` (headless unit suite + 300-frame stress gate).

**Spec:** [2026-12-29-ourcraft-minecraft-parity-roadmap.md](file:///c:/Users/LENOVO/Documents/antigravity/OurCraft/docs/superpowers/plans/2026-12-29-ourcraft-minecraft-parity-roadmap.md)

## Global Constraints

- **Engine & Viewport:** Godot 4.4.1 `gl_compatibility`, viewport `1152×648`, target Intel UHD. Zero `RigidBody3D` untuk mob/drop; pool mob dibatasi `MAX_MOBS = 16`; zero alokasi `StyleBoxFlat`/`Mesh` per-frame di `_process()`.
- **Atlas & Asset Contracts:** Atlas tetap `8×16` (`144×288`, `128` tile). Tile `0..54` **beku byte-identical**; `v1.3` menambah tile `55..57` (`58/128` terpakai). Sprite item `16×16 RGBA` bertambah dari `35 → 45`. SFX WAV mono 16-bit 22050 Hz bertambah dari `13 → 17` (`MAX_TOTAL_BYTES <= 1_200_000`).
- **ID & Input Contracts:** `BlockRegistry`: `TIKAR_TIDUR = 45`, `BLOK_TULANG = 46`, `MAX_BLOCK_ID = 46`. `ItemCatalog`: `150..154` (senjata/perisai), `208..212` (daging/drop). `Inventory.EQUIP_KEYS` tetap 5 slot (`pickaxe/axe/shovel/head/body`); senjata & perisai dipakai langsung dari hotbar. Input `F5`/`F6` (`debug_time`/`debug_rain`) tidak boleh ditimpa — kamera 3rd-person memakai `toggle_camera` (`V` + `F7`), Sneak memakai `sneak` (`Ctrl` + `C`).
- **HUD Layout Contracts:** `hud._bag_buttons.size() == 32` (`FOCUS_NONE`), semua modal di atas `y = 552.0`, `_stats_panel.offset_bottom <= _hotbar_dock.offset_top`, `_hint_label.offset_top >= 44.0`, `_warning_banner.offset_top >= hint_top + 22.0`.
- **Save Backward-Compatibility:** Key baru (`"oxygen"`, `"bed_spawn"`, `"mobs"`) bersifat opsional di `SaveManager`; save `v1.2` tetap dimuat tanpa error; `mobs` di-restore *setelah* `ensure_chunk_collision_at()`.
- **Verification Gate:** Semua 199 tes lama + seluruh tes baru `v1.3` wajib `0 failed`, seluruh generator `--self-check` wajib `OK`, dan `main.tscn --headless --quit-after 300` wajib `STRESS_EXIT=0 LOG_ISSUES=0`. Jangan sentuh `Cargo.lock`.

## Review Focus

1. **Sneak diagonal cliff-slip:** Berjalan diagonal (`W+D`) saat `is_sneaking` di sudut tebing 1 blok tidak boleh membuat pemain terpeleset keluar blok; clamping harus menguji X, Z, dan kombinasi `(dx, dz)` terhadap pijakan solid. *(Dipin di Task 3)*
2. **Fall damage setelah mendarat di air / Creative:** Jatuh 20 blok ke `AIR (6)` atau saat `creative_mode` wajib mereset `_fall_peak_y` dan memberi `0.0` damage (tidak menunda damage sampai naik ke darat). *(Dipin di Task 3)*
3. **Tikar hancur atau monster dekat saat tidur:** Jika `TIKAR_TIDUR` yang menjadi `bed_spawn` dihancurkan, respawn wajib jatuh kembali ke Api Unggun / Titik Awal secara aman; tidur saat ada mob hostile `<= 8.0 m` wajib ditolak dengan pesan jelas. *(Dipin di Task 4)*
4. **Mob di chunk belum dimuat & burn di bawah atap:** Mob di chunk tak termuat wajib menangguhkan gravitasi/AI agar tidak jatuh ke void; `HANTU_RIMBA` di bawah blok atap padat saat siang tidak boleh terbakar, sedangkan di langit terbuka wajib terkena burn damage. *(Dipin di Task 5)*
5. **Combat menembus dinding:** Klik kiri saat ada blok padat di antara pemain dan mob (`block_dist < mob_dist`) wajib memukul blok, bukan melukai mob menembus tembok. *(Dipin di Task 6)*

---

## File Structure

- **Create:**
  - `scripts/entities/mob_registry.gd` — Tabel data murni 4 mob Nusantara (`AYAM_HUTAN`, `BABI_HUTAN`, `HANTU_RIMBA`, `BARA_API`), stat, bioma, drop, dan spesifikasi mesh kotak prosedural.
  - `scripts/entities/mob_manager.gd` — Simulasi kinematik voxel + AI + spawn/despawn + raycast AABB analitik + pool visual maks `16` mob + serialisasi `to_dict()`/`from_dict()`.
  - `tests/test_v1_3_assets_and_catalog.gd` — Unit test ID blok/item/resep/smelt/SFX baru `v1.3`.
  - `tests/test_mob_manager.gd` — Unit test spawn, AI, daylight burn, unloaded chunk, raycast AABB, damage/drop, dan serialisasi `MobManager`.
- **Modify:**
  - `tools/generate_atlas.py`, `tools/generate_item_assets.py`, `tools/generate_sfx.py` — Aset blok (`55..57`), 10 sprite item (`35→45`), 4 SFX combat (`13→17`).
  - `scripts/core/block_registry.gd`, `scripts/core/item_catalog.gd`, `scripts/core/item_asset_registry.gd`, `scripts/core/recipe_registry.gd`, `scripts/world/station_store.gd`, `scripts/core/audio_manager.gd` — Registrasi blok/item/resep/smelt/SFX `v1.3` + `combat_dmg_mult` armor.
  - `scripts/survival/survival_stats.gd` — `oxygen`, `apply_damage()`, `compute_fall_damage()`, `last_death_cause`, `invuln_timer`, dan dukungan makanan dari `ItemCatalog`.
  - `scripts/player/inventory.gd` — Agregasi `combat_dmg_mult` pada `get_equipment_modifiers()` dan helper `dump_all_items()` untuk opsi drop-on-death.
  - `project.godot`, `scripts/player/player_controller.gd` — Input `sneak`/`toggle_camera`, edge-clamp anti-jatuh, fall tracking, `head_underwater`, 3rd-person camera + avatar blok, shield blocking, `apply_knockback()`, dan `confirm_respawn()`.
  - `scripts/survival/day_night_cycle.gd`, `scripts/world/chunk_manager.gd` — `skip_to_morning()`, `bed_spawn` tracking + validasi headroom.
  - `scripts/player/voxel_interactor.gd`, `scripts/player/held_item_viewmodel.gd` — Interaksi `TIKAR_TIDUR`, masak/makan daging, raycast melee mob (teroklusi blok padat), guard perisai, pose blokir viewmodel.
  - `scripts/player/hud_controller.gd` — Bar oksigen kontekstual, Death Overlay modal (`Simpan Tas` / `Jatuhkan Tas`), serta reset sesi.
  - `scripts/core/save_manager.gd`, `scenes/main.tscn`, `scripts/main.gd` — Wiring `MobManager`, sinyal combat/tidur/mati, dan persistensi `"bed_spawn"` + `"mobs"`.
  - `tests/run_tests.gd`, `tests/test_survival_stats.gd`, `tests/test_player_controller.gd`, `tests/test_hud_m4.gd`, `tests/test_save_manager.gd` — Registrasi & penambahan unit test.

---

### Task 1: v1.3 Assets, Catalog IDs, Recipes, Smelting & Combat SFX

**Files:**
- Modify: `tools/generate_atlas.py`, `tools/generate_item_assets.py`, `tools/generate_sfx.py`
- Modify: `scripts/core/block_registry.gd`, `scripts/core/item_catalog.gd`, `scripts/core/item_asset_registry.gd`, `scripts/core/recipe_registry.gd`, `scripts/world/station_store.gd`, `scripts/core/audio_manager.gd`
- Create: `tests/test_v1_3_assets_and_catalog.gd`
- Modify: `tests/run_tests.gd`

**Interfaces:**
- Consumes: Existing `BlockRegistry` (`0..44`), `ItemCatalog` (`100..145`, `201..207`), `StationStore.get_smelt_recipe()`, `AudioManager.SFX_FILES`.
- Produces:
  - `BlockRegistry.TIKAR_TIDUR = 45`, `BlockRegistry.BLOK_TULANG = 46`, `BlockRegistry.MAX_BLOCK_ID = 46`.
  - `ItemCatalog`: `TOMBAK_KAYU = 150`, `TOMBAK_BATU = 151`, `TOMBAK_BESI = 152`, `KERIS_PUSAKA = 153`, `PERISAI_KAYU = 154`, `DAGING_MENTAH = 208`, `DAGING_PANGGANG = 209`, `KULIT_HEWAN = 210`, `BULU_UNGGAS = 211`, `ESENSI_BARA = 212`.
  - `ItemCatalog.is_weapon(item_id: int) -> bool`, `ItemCatalog.is_shield(item_id: int) -> bool`, `ItemCatalog.get_weapon_damage(item_id: int) -> float`, `ItemCatalog.is_edible_item(item_id: int) -> bool`, `ItemCatalog.get_item_hunger(item_id: int) -> float`, `ItemCatalog.get_item_thirst(item_id: int) -> float`.
  - `AudioManager.play_hit_mob()`, `play_player_hurt()`, `play_shield_block()`, `play_mob_death()`.

- [ ] **Step 1: Write the failing test in `tests/test_v1_3_assets_and_catalog.gd` and register in `tests/run_tests.gd`**

```gdscript
extends RefCounted

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Assets := preload("res://scripts/core/item_asset_registry.gd")
const _Recipes := preload("res://scripts/core/recipe_registry.gd")
const _Stations := preload("res://scripts/world/station_store.gd")
const _Audio := preload("res://scripts/core/audio_manager.gd")

func test_v1_3_blocks_items_weapons_and_food() -> String:
	if _Blocks.TIKAR_TIDUR != 45 or _Blocks.BLOK_TULANG != 46 or _Blocks.MAX_BLOCK_ID != 46:
		return "block ids mismatch"
	if not _Blocks.is_placeable(_Blocks.TIKAR_TIDUR) or _Blocks.get_face_tile(_Blocks.TIKAR_TIDUR, Vector3i.UP) != 55:
		return "tikar tile/placeable mismatch"
	if not _Items.is_weapon(_Items.TOMBAK_KAYU) or _Items.get_weapon_damage(_Items.KERIS_PUSAKA) != 26.0:
		return "weapon catalog mismatch"
	if not _Items.is_shield(_Items.PERISAI_KAYU) or _Items.get_max_stack(_Items.PERISAI_KAYU) != 1:
		return "shield stack mismatch"
	if not _Items.is_edible_item(_Items.DAGING_PANGGANG) or _Items.get_item_hunger(_Items.DAGING_PANGGANG) != 48.0:
		return "meat food stats mismatch"
	var smelt: Dictionary = _Stations.get_smelt_recipe(_Items.DAGING_MENTAH)
	if int(smelt.get("out_id", 0)) != _Items.DAGING_PANGGANG:
		return "meat smelting recipe missing"
	for id in [_Items.TOMBAK_KAYU, _Items.TOMBAK_BATU, _Items.TOMBAK_BESI, _Items.KERIS_PUSAKA, _Items.PERISAI_KAYU, _Items.DAGING_MENTAH, _Items.DAGING_PANGGANG, _Items.KULIT_HEWAN, _Items.BULU_UNGGAS, _Items.ESENSI_BARA]:
		if not _Items.is_valid_item_id(id) or _Assets.get_item_icon(id) == null:
			return "missing asset/icon for %d" % id
	for rid in ["tikar_tidur", "tombak_kayu", "tombak_batu", "tombak_besi", "keris_pusaka", "perisai_kayu"]:
		if _Recipes.get_recipe(rid).is_empty():
			return "missing recipe %s" % rid
	var audio = _Audio.new()
	for k in ["hit_mob", "player_hurt", "shield_block", "mob_death"]:
		if not audio.has_stream(k):
			return "missing sfx %s" % k
	return "OK"
```

- [ ] **Step 2: Run test to verify it fails**

Run: `& 'C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe' --headless --path . --script res://tests/run_tests.gd`
Expected: FAIL in `test_v1_3_assets_and_catalog.gd` (missing constants/methods).

- [ ] **Step 3: Extend Python asset generators and regenerate assets**
  - `tools/generate_atlas.py`: add tiles `55` (`tikar_tidur_top` — anyaman pandan krem-cokelat), `56` (`tikar_tidur_side` — tepi tikar + bilah kayu), `57` (`blok_tulang` — tekstur tulang krem); update `--self-check` expected verified tile count to `58` while asserting tiles `0..54` remain untouched.
  - `tools/generate_item_assets.py`: add 10 `16×16` RGBA pixel-art grids (`tombak_kayu`, `tombak_batu`, `tombak_besi`, `keris_pusaka`, `perisai_kayu`, `daging_mentah`, `daging_panggang`, `kulit_hewan`, `bulu_unggas`, `esensi_bara`) and update `--self-check` count to `45`.
  - `tools/generate_sfx.py`: add 4 procedural WAV generators (`sfx_hit_mob.wav`, `sfx_player_hurt.wav`, `sfx_shield_block.wav`, `sfx_mob_death.wav`) and update `--self-check` count to `17`.
  - Run all 3 generators + `--self-check`.

- [ ] **Step 4: Implement registry, recipe, smelt, and audio updates**
  - `scripts/core/block_registry.gd`: add `TIKAR_TIDUR = 45` (hardness `0.22`, `TOOL_AXE`, tiles `UP=55, DOWN=10, side=56`), `BLOK_TULANG = 46` (hardness `0.55`, `TOOL_PICKAXE`, tile `57`), `MAX_BLOCK_ID = 46`, names, and `all_placeable_blocks()`.
  - `scripts/core/item_catalog.gd`: add constants `150..154` & `208..212`, `is_weapon()`, `is_shield()`, `get_weapon_damage()` (`TOMBAK_KAYU=9.0`, `TOMBAK_BATU=13.0`, `TOMBAK_BESI=19.0`, `KERIS_PUSAKA=26.0`; fallback axe bonus `KAPAK_KASAR..PUSAKA = 6.0..15.0`, other `= 4.0`), `is_edible_item()` (`DAGING_MENTAH`, `DAGING_PANGGANG`), `get_item_hunger()` (`14.0` / `48.0`), `get_item_thirst()` (`0.0` / `4.0`), `get_max_stack()` (`1` for weapons/shield), `is_valid_item_id()`, `get_item_name()`. Keep `is_gear()` returning `get_equip_slot(item_id) != ""` (5 slots untouched).
  - `scripts/core/item_asset_registry.gd`: map the 10 new sprite PNG paths.
  - `scripts/core/recipe_registry.gd`: add 6 recipes:
    - Hand-craft: `tikar_tidur` (`2× TALI_SERAT + 3× group:leaves`), `tombak_kayu` (`2× TONGKAT + 1× group:plank`), `perisai_kayu` (`4× group:plank + 2× TALI_SERAT`).
    - Forge (`requires_forge = true`): `tombak_batu` (`2× TONGKAT + 2× group:stone`), `tombak_besi` (`2× TONGKAT + 2× BATANGAN_BESI`), `keris_pusaka` (`1× TONGKAT + 2× BATANGAN_BESI + 2× BATU_PUSAKA + 1× ESENSI_BARA`).
  - `scripts/world/station_store.gd`: add `_Items.DAGING_MENTAH -> {"out_id": _Items.DAGING_PANGGANG, "out_qty": 1, "time": 4.0}` in `get_smelt_recipe()`.
  - `scripts/core/audio_manager.gd`: register `hit_mob`, `player_hurt`, `shield_block`, `mob_death` in `SFX_FILES` + `play_hit_mob()`, `play_player_hurt()`, `play_shield_block()`, `play_mob_death()`.
  - Update existing count assertions in `tests/test_item_assets.gd` (`35 -> 45`) and `tests/test_audio_manager.gd` (`13 -> 17`) if hardcoded.

- [ ] **Step 5: Run generators self-check and full test suite**

Run: `python tools/generate_atlas.py --self-check; python tools/generate_item_assets.py --self-check; python tools/generate_sfx.py --self-check; & 'C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe' --headless --path . --script res://tests/run_tests.gd`
Expected: All `--self-check` OK (`58` tiles, `45` items, `17` WAVs) and `0 failed`.

- [ ] **Step 6: Commit**

```bash
git add tools/ assets/ scripts/core/ scripts/world/station_store.gd tests/
git commit -m "feat(v1.3): add sleep mat, weapon/shield/meat catalog, recipes and combat SFX"
```

---

### Task 2: Survival Depth — Oxygen/Drowning, Fall Damage, Direct Combat Damage & Armor Mitigation

**Files:**
- Modify: `scripts/survival/survival_stats.gd`
- Modify: `scripts/core/item_catalog.gd` (`get_armor_stats`)
- Modify: `scripts/player/inventory.gd` (`get_equipment_modifiers`, `dump_all_items`)
- Test: `tests/test_survival_stats.gd`

**Interfaces:**
- Consumes: `ItemCatalog.is_edible_item()`, `get_item_hunger()`, `get_item_thirst()`.
- Produces:
  - `SurvivalStats.oxygen: float = 100.0`, `SurvivalStats.last_death_cause: String = ""`, `SurvivalStats.invuln_timer: float = 0.0`.
  - `SurvivalStats.compute_fall_damage(fall_distance: float, armor_dmg_mult: float = 1.0) -> float`
  - `SurvivalStats.apply_damage(amount: float, cause: String, bypass_invuln: bool = false, is_blocking: bool = false) -> float`
  - `SurvivalStats.tick(delta: float, env: Dictionary)` accepting optional `env["head_underwater"]` (`bool`).
  - `Inventory.get_equipment_modifiers()` includes `"combat_dmg_mult"` (`float`, clamped `0.45..1.0`).
  - `Inventory.dump_all_items() -> Array[Dictionary]` (empties 32 bag slots + 5 equip slots and returns all non-empty items for drop-on-death).

- [ ] **Step 1: Write the failing tests in `tests/test_survival_stats.gd`**

Add tests:
- `test_oxygen_drains_underwater_drowns_and_recovers()`: `tick(8.0, {"head_underwater": true})` brings `oxygen` to `0.0`; next `tick(2.0, {"head_underwater": true})` reduces `hp` by `~16.0` and sets warning containing `"Napas"`; `tick(3.0, {"head_underwater": false})` restores `oxygen == 100.0`.
- `test_fall_damage_threshold_and_armor_scaling()`: `compute_fall_damage(3.5, 1.0) == 0.0`, `compute_fall_damage(6.5, 1.0) == 27.0`, `compute_fall_damage(6.5, 0.7) == 18.9`.
- `test_apply_damage_invuln_frames_shield_block_and_death_cause()`: `apply_damage(20.0, "Hantu Rimba")` deals `20.0`; immediate second call within `0.45s` returns `0.0`; with `is_blocking = true` and `bypass_invuln = true`, `20.0` deals `7.0` (`0.35×`); lethal hit sets `last_death_cause` and emits `player_fainted`.
- `test_consume_food_supports_item_catalog_meat_and_oxygen_roundtrip()`: `consume_food(ItemCatalog.DAGING_PANGGANG)` increases `hunger` by `48.0`; `to_dict()`/`from_dict()` preserves `oxygen` and defaults missing `"oxygen"` in legacy dicts to `100.0`.

- [ ] **Step 2: Run test to verify it fails**

Run: `& 'C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe' --headless --path . --script res://tests/run_tests.gd`
Expected: FAIL on the 4 new tests in `test_survival_stats.gd`.

- [ ] **Step 3: Implement survival stats & armor mitigation**
  - `scripts/core/item_catalog.gd`: add `"combat_dmg_mult"` to `get_armor_stats()` (`CAPING: 0.95`, `TOPI_VULKANIK: 0.85`, `BAJU_TENUN: 0.90`, `ZIRAH_VULKANIK: 0.72`, default `1.0`).
  - `scripts/player/inventory.gd`: multiply head + body `combat_dmg_mult` inside `get_equipment_modifiers()` (clamped `0.45..1.0`); add `dump_all_items() -> Array[Dictionary]` returning `{block_id, count, rarity, passive_id}` entries and calling `clear_all()`.
  - `scripts/survival/survival_stats.gd`:
    - Add constants `FALL_SAFE_DIST = 3.5`, `FALL_DMG_PER_M = 9.0`, `OXYGEN_DRAIN_PER_S = 12.5`, `OXYGEN_REGEN_PER_S = 40.0`, `DROWN_DMG_PER_S = 8.0`, `DAMAGE_INVULN_SEC = 0.45`, `SHIELD_DMG_MULT = 0.35`.
    - Implement `compute_fall_damage()`, `apply_damage()`, oxygen drain/regen + drowning + warning priority (right below `in_lava`), `consume_food()` supporting both `_Blocks.is_edible()` and `_Items.is_edible_item()`, `invuln_timer` tick-down, `reset_after_respawn()` & `set_creative_mode()` resetting `oxygen = 100.0`, `invuln_timer = 0.0`, `last_death_cause = ""`, and backward-compatible `to_dict()`/`from_dict()`.
    - Set `last_death_cause` for environmental deaths too (`"Terbakar Lava"`, `"Kelaparan"`, `"Dehidrasi"`, `"Hipotermia / Kepanasan"`, `"Tenggelam"`).

- [ ] **Step 4: Run tests to verify pass**

Run: `& 'C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe' --headless --path . --script res://tests/run_tests.gd`
Expected: PASS (`0 failed`).

- [ ] **Step 5: Commit**

```bash
git add scripts/survival/survival_stats.gd scripts/core/item_catalog.gd scripts/player/inventory.gd tests/test_survival_stats.gd
git commit -m "feat(v1.3): add underwater oxygen, fall damage, shield/armor combat damage and death cause"
```

---

### Task 3: Movement Parity — Sneak Anti-Fall Clamping, Fall Tracking & 3rd-Person Camera

**Files:**
- Modify: `project.godot` (add `sneak` (`Ctrl` + `C`) and `toggle_camera` (`V` + `F7`))
- Modify: `scripts/player/player_controller.gd`
- Test: `tests/test_player_controller.gd`

**Interfaces:**
- Consumes: `SurvivalStats.compute_fall_damage()`, `SurvivalStats.apply_damage()`, `ChunkManager.get_block_world()`, `BlockRegistry.is_solid()`.
- Produces:
  - `PlayerController.is_sneaking: bool`, `PlayerController.is_blocking: bool`, `PlayerController.third_person: bool`.
  - `PlayerController.compute_sneak_clamped_motion(pos: Vector3, desired_dx: float, desired_dz: float, is_solid_at: Callable) -> Vector2`
  - `PlayerController.toggle_third_person() -> void`
  - `PlayerController.apply_knockback(impulse: Vector3) -> void`
  - Signal `PlayerController.landed_from_fall(fall_distance: float, damage_dealt: float)` and `PlayerController.camera_mode_changed(is_third_person: bool)`.

- [ ] **Step 1: Write the failing tests in `tests/test_player_controller.gd`**

Add tests (including Review Focus #1 and #2):
- `test_sneak_ledge_clamp_blocks_cardinal_and_diagonal_cliff_slip()`: single solid block at `(0, 10, 0)`, player at `(0.5, 11.0, 0.5)`; moving `+X` (`0.4`), `+Z` (`0.4`), and diagonal `(0.4, 0.4)` beyond edge is clamped to `0.0` on unsafe axes; moving within supported footprint succeeds. *(Review Focus #1)*
- `test_fall_tracking_deals_damage_on_solid_and_resets_in_water_or_creative()`: simulate falling from `y = 20.0` to solid ground `y = 12.0` (`8.0 m` drop) -> deals `> 0.0` fall damage; falling from `y = 20.0` into `AIR (water)` at `y = 12.0` and then stepping onto solid ground `y = 12.0` -> deals `0.0` damage; falling in `creative_mode` -> `0.0` damage. *(Review Focus #2)*
- `test_third_person_toggle_and_knockback()`: `toggle_third_person()` flips `third_person` and emits `camera_mode_changed`; `apply_knockback(Vector3(6.0, 4.0, 0.0))` updates velocity cleanly.

- [ ] **Step 2: Run test to verify it fails**

Run: `& 'C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe' --headless --path . --script res://tests/run_tests.gd`
Expected: FAIL on the 3 new tests in `test_player_controller.gd`.

- [ ] **Step 3: Add input actions in `project.godot` and implement movement features in `scripts/player/player_controller.gd`**
  - `project.godot`: append `sneak` (`physical_keycode = 4194326` Ctrl, `physical_keycode = 67` C) and `toggle_camera` (`physical_keycode = 86` V, `physical_keycode = 4194338` F7). Do NOT modify `debug_time` (`F5`) or `debug_rain` (`F6`).
  - `scripts/player/player_controller.gd`:
    - Implement `compute_sneak_clamped_motion(pos: Vector3, desired_dx: float, desired_dz: float, is_solid_at: Callable) -> Vector2`: helper `_has_foot_support(x, y, z, is_solid_at)` checks 4 corners `(x ± 0.26, y - 0.12, z ± 0.26)`; test `(pos.x + dx, pos.z)` -> if unsupported zero `dx`; test `(pos.x, pos.z + dz)` -> if unsupported zero `dz`; if both non-zero, test `(pos.x + dx, pos.z + dz)` -> if unsupported zero both!
    - Smoothly lerp `camera.position.y` (`1.55` standing vs `1.22` sneaking) when in 1st-person; apply `0.45×` speed while sneaking and `0.55×` while `is_blocking`.
    - Track `_was_airborne` & `_fall_peak_y`: whenever `in_water` or `in_lava` or `is_creative`, set `_was_airborne = false` and `_fall_peak_y = position.y`; while airborne update `_fall_peak_y = maxf(_fall_peak_y, position.y)`; on `is_on_floor()` transition compute `dist = _fall_peak_y - position.y`, apply `compute_fall_damage(dist, combat_dmg_mult)` via `survival_stats.apply_damage(..., "Terjatuh dari ketinggian", true)`, emit `landed_from_fall`.
    - Pass `"head_underwater": _is_block_at(1.45 if not is_sneaking else 1.15, _Blocks.AIR)` into `survival_stats.tick()`.
    - Add `toggle_third_person()` + lightweight procedural blocky `_avatar_root` (torso + head + limbs, visible only when `third_person == true`) + DDA camera pullback (`3.4 m` along `-camera_forward`, clamped `0.25 m` before any solid hit).

- [ ] **Step 4: Run tests to verify pass**

Run: `& 'C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe' --headless --path . --script res://tests/run_tests.gd`
Expected: PASS (`0 failed`).

- [ ] **Step 5: Commit**

```bash
git add project.godot scripts/player/player_controller.gd tests/test_player_controller.gd
git commit -m "feat(v1.3): add sneak ledge-clamp, fall damage tracking, underwater head check and 3rd-person camera"
```

---

### Task 4: Sleep (`TIKAR_TIDUR`), Custom Respawn Point, Oxygen Bar & Death Overlay Modal

**Files:**
- Modify: `scripts/survival/day_night_cycle.gd` (`skip_to_morning`)
- Modify: `scripts/world/chunk_manager.gd` (`set_bed_spawn`, `clear_bed_spawn_if_at`, `get_respawn_position`, `get_bed_spawn_snapshot`)
- Modify: `scripts/player/player_controller.gd` (`death_screen_enabled`, `confirm_respawn`)
- Modify: `scripts/player/voxel_interactor.gd` (`TIKAR_TIDUR` interact + meat cook/eat + `sleep_requested` signal)
- Modify: `scripts/player/hud_controller.gd` (Death Overlay modal + contextual Oxygen strip)
- Test: `tests/test_day_night_and_weather.gd`, `tests/test_hud_m4.gd`, `tests/test_voxel_interactor.gd`

**Interfaces:**
- Consumes: `BlockRegistry.TIKAR_TIDUR`, `SurvivalStats.oxygen`, `SurvivalStats.last_death_cause`, `Inventory.dump_all_items()`.
- Produces:
  - `DayNightCycle.skip_to_morning() -> void`
  - `ChunkManager.set_bed_spawn(wpos: Vector3i) -> void`, `ChunkManager.clear_bed_spawn_if_at(wpos: Vector3i) -> void`, `ChunkManager.get_bed_spawn_snapshot() -> Array`
  - `PlayerController.confirm_respawn(drop_inventory: bool = false) -> Array[Dictionary]`
  - `VoxelInteractor` signal `sleep_requested(wpos: Vector3i)`
  - `HudController.show_death_screen(cause: String) -> void`, `HudController.hide_death_screen() -> void`, signal `respawn_confirmed(drop_inventory: bool)`.

- [ ] **Step 1: Write the failing tests**
  - `tests/test_day_night_and_weather.gd`: `test_skip_to_morning_advances_night_to_dawn()` (`time_of_day = 0.85, day_count = 1` -> `time_of_day == 0.25, day_count == 2`; `time_of_day = 0.10, day_count = 2` -> `time_of_day == 0.25, day_count == 2`).
  - `tests/test_voxel_interactor.gd`: `test_tikar_tidur_sets_spawn_blocks_if_hostile_near_and_falls_back_when_broken()` — tests `F` on `TIKAR_TIDUR` at night with hostile mob at `5 m` (rejected), with hostile mob at `12 m` (emits `sleep_requested`), and verifies `ChunkManager.get_respawn_position()` falls back to campfire/world spawn after `TIKAR_TIDUR` is broken. *(Review Focus #3)*
  - `tests/test_hud_m4.gd`: `test_death_overlay_modal_and_contextual_oxygen_bar()` — verifies `show_death_screen("Terjatuh")` opens modal above `y = 552.0`, emits `respawn_confirmed`, closes on confirm; verifies oxygen bar hidden at `100.0` and visible at `50.0` without overlapping `_hotbar_dock`.

- [ ] **Step 2: Run tests to verify failure**

Run: `& 'C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe' --headless --path . --script res://tests/run_tests.gd`
Expected: FAIL on the 3 new tests.

- [ ] **Step 3: Implement sleep, bed spawn, death overlay, and oxygen bar**
  - `scripts/survival/day_night_cycle.gd`: implement `skip_to_morning()` (if `time_of_day >= 0.72`: `day_count += 1`; set `time_of_day = 0.25`; call `_apply_atmosphere()`).
  - `scripts/world/chunk_manager.gd`: add `_has_bed_spawn: bool`, `_bed_spawn_pos: Vector3i`; `set_bed_spawn(wpos)` sets it; `clear_bed_spawn_if_at(wpos)` clears it when `set_block_world(wpos, ...)` replaces `TIKAR_TIDUR`; `get_respawn_position(fallback)` verifies `get_block_world(_bed_spawn_pos) == _Blocks.TIKAR_TIDUR` and 2-block headroom before falling back to campfire / `fallback`; reset in `reset_world()`.
  - `scripts/player/voxel_interactor.gd`:
    - Add `@export var mob_manager: Node3D` and `@export var day_night: Node`.
    - `get_interact_prompt()`: `[F] Tidur / Set Titik Spawn` on `TIKAR_TIDUR`; `[F] Panggang Daging` when holding `DAGING_MENTAH` at `API_UNGGUN`; `[F] Makan %s` for `_Items.is_edible_item(selected)`.
    - On `F` at `TIKAR_TIDUR`: call `chunk_manager.set_bed_spawn(hit_pos)`; check `day_night.is_night() or day_night.time_of_day >= 0.72`; check `mob_manager != null and mob_manager.has_hostile_near(player_pos, 8.0)`; emit `sleep_requested(hit_pos)` if clear, else emit `interaction_feedback(...)`.
    - On `F` at `API_UNGGUN` with `DAGING_MENTAH`: consume 1 and add 1 `DAGING_PANGGANG` + emit `cooking_done`.
  - `scripts/player/player_controller.gd`: add `@export var death_screen_enabled: bool = false` (enabled in `main.tscn` so legacy unit tests expecting instant faint-respawn keep passing!); when `death_screen_enabled` is true, `_on_player_fainted()` emits `player_died(cause)` and sets `ui_open = true`, waiting for `confirm_respawn(drop_inventory)` to optionally dump items and teleport + restore stats.
  - `scripts/player/hud_controller.gd`:
    - Build `_death_panel` (`420×230`, centered above dock `y <= 524`, `Jati-Rimba` theme) with cause label, `CheckBox` `"Simpan Tas"` (default checked), and `"Bangun Kembali"` button; hide in `reset_session_ui()`.
    - Build slim `_oxygen_bar` (`180×12`, tucked cleanly just above `_stats_panel` left edge, `visible = false` when `oxygen >= 99.5`) updated in `_on_stats_changed()` without allocating `StyleBoxFlat`.

- [ ] **Step 4: Run tests to verify pass**

Run: `& 'C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe' --headless --path . --script res://tests/run_tests.gd`
Expected: PASS (`0 failed`).

- [ ] **Step 5: Commit**

```bash
git add scripts/survival/day_night_cycle.gd scripts/world/chunk_manager.gd scripts/player/player_controller.gd scripts/player/voxel_interactor.gd scripts/player/hud_controller.gd tests/
git commit -m "feat(v1.3): add Tikar Tidur sleep/spawn, death overlay modal and contextual oxygen bar"
```

---

### Task 5: Mob Catalog (`MobRegistry`) & Lightweight Pooled `MobManager`

**Files:**
- Create: `scripts/entities/mob_registry.gd`
- Create: `scripts/entities/mob_manager.gd`
- Create: `tests/test_mob_manager.gd`
- Modify: `tests/run_tests.gd`

**Interfaces:**
- Consumes: `ChunkManager.get_block_world()`, `ChunkManager.is_chunk_loaded_at()`, `BlockRegistry.is_solid()`, `ItemCatalog` drop IDs, `DayNightCycle.is_night()`.
- Produces:
  - `MobRegistry`: `AYAM_HUTAN = 1`, `BABI_HUTAN = 2`, `HANTU_RIMBA = 3`, `BARA_API = 4`, `get_spec(kind: int) -> Dictionary`, `all_kinds() -> Array[int]`.
  - `MobManager`:
    - `MAX_MOBS = 16`, `MAX_PASSIVE = 8`, `MAX_HOSTILE = 8`.
    - `spawn_mob(kind: int, pos: Vector3) -> int` (returns `mob_id` or `-1` if pool full).
    - `step_simulation(delta: float, player_pos: Vector3, is_night: bool, is_creative: bool) -> void`
    - `raycast_mob(origin: Vector3, dir: Vector3, max_dist: float) -> Dictionary` (`{"hit": bool, "mob_id": int, "kind": int, "dist": float, "pos": Vector3}`)
    - `damage_mob(mob_id: int, amount: float, knockback_dir: Vector3) -> Dictionary` (`{"ok": bool, "killed": bool, "hp_left": float, "pos": Vector3, "drops": Array}`)
    - `has_hostile_near(pos: Vector3, radius: float) -> bool`
    - `get_active_mob_count() -> int`, `get_mob_state(mob_id: int) -> Dictionary`, `reset_all() -> void`
    - `to_dict() -> Array`, `from_dict(data: Variant) -> void`
    - Signals: `mob_attacked_player(kind: int, damage: float, knockback: Vector3)`, `mob_died(kind: int, world_pos: Vector3, drops: Array)`.

- [ ] **Step 1: Write the failing tests in `tests/test_mob_manager.gd` and register in `tests/run_tests.gd`**

Include tests (covering Review Focus #4):
- `test_pool_cap_and_zero_rigidbody_nodes()`: spawning 24 mobs caps active count at `MAX_MOBS (16)` and asserts zero `RigidBody3D` children in the scene subtree.
- `test_raycast_mob_hits_nearest_and_damage_kills_with_drops()`: spawns `AYAM_HUTAN` at `(0, 10, -2.5)` and `BABI_HUTAN` at `(0, 10, -4.5)`, raycasts `(0, 10.5, 0)` along `-Z` -> hits `AYAM_HUTAN` first; dealing lethal damage removes mob, emits `mob_died` with `DAGING_MENTAH` drop.
- `test_hostile_chase_attack_and_passive_flee()`: `HANTU_RIMBA` within `10 m` moves toward player and emits `mob_attacked_player` at `<= 1.8 m`; hitting `BABI_HUTAN` switches its AI state to `FLEE` away from player.
- `test_unloaded_chunk_suspension_and_daylight_burn_roof_check()`: mob in unloaded chunk keeps exact `pos.y` after `step_simulation(1.0, ...)`; `HANTU_RIMBA` under open sky at day loses HP (`daylight burn`), while `HANTU_RIMBA` under a solid ceiling block at `y + 3` takes `0.0` burn damage; `BARA_API` is fire-immune and never burns. *(Review Focus #4)*
- `test_mob_serialization_roundtrip_and_corrupt_filtering()`: `to_dict()` / `from_dict()` preserves kind/pos/hp and ignores invalid kinds or NaN coordinates.

- [ ] **Step 2: Run test to verify it fails**

Run: `& 'C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe' --headless --path . --script res://tests/run_tests.gd`
Expected: FAIL (`mob_manager.gd` / `mob_registry.gd` not found).

- [ ] **Step 3: Implement `scripts/entities/mob_registry.gd`**
  - Define the 4 mobs cleanly:
    - `AYAM_HUTAN (1)`: `hp=12`, `speed=2.4`, `flee_speed=4.2`, `hostile=false`, `half_extents=Vector3(0.32, 0.42, 0.32)`, drops `DAGING_MENTAH (1)` + `BULU_UNGGAS (1..2)`.
    - `BABI_HUTAN (2)`: `hp=24`, `speed=2.2`, `flee_speed=4.0`, `hostile=false`, `half_extents=Vector3(0.45, 0.50, 0.45)`, drops `DAGING_MENTAH (1..2)` + `KULIT_HEWAN (1)`.
    - `HANTU_RIMBA (3)`: `hp=36`, `speed=3.1`, `damage=12.0`, `attack_range=1.8`, `aggro_range=14.0`, `hostile=true`, `burns_in_daylight=true`, `half_extents=Vector3(0.38, 0.90, 0.38)`, drops `BLOK_TULANG (1)` + `SERAT_ALAM (1)`.
    - `BARA_API (4)`: `hp=48`, `speed=3.4`, `damage=16.0`, `attack_range=2.0`, `aggro_range=16.0`, `hostile=true`, `burns_in_daylight=false`, `fire_immune=true`, `half_extents=Vector3(0.42, 0.95, 0.42)`, drops `ESENSI_BARA (1)` + `BATU_BARA (1..2)`.

- [ ] **Step 4: Implement `scripts/entities/mob_manager.gd`**
  - Pool of `MAX_MOBS = 16` pre-built or cached visual rigs (reused by toggling `visible`, zero per-frame mesh allocation; shared `StandardMaterial3D` per mob color + shared flash material for `0.18s` hit-flash).
  - Pure voxel AABB movement + auto-step up 1-block ledges (`step_height = 1.05`) + gravity (`-20.0`), suspended whenever `chunk_manager != null and not chunk_manager.is_chunk_loaded_at(pos)`.
  - Analytic ray-AABB slab intersection in `raycast_mob()`.
  - Periodic spawner (every `2.5s`, respects `MAX_PASSIVE`/`MAX_HOSTILE`, distance `14..32 m`, safe ground + 2-block headroom, biome filter) and despawner (`> 48 m`).
  - Daylight burn check scans `y + 2` up to `min(y + 24, CHUNK_H - 1)` for any solid block overhead; burns `4.0 HP/s` if sky-exposed.

- [ ] **Step 5: Run tests to verify pass**

Run: `& 'C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe' --headless --path . --script res://tests/run_tests.gd`
Expected: PASS (`0 failed`).

- [ ] **Step 6: Commit**

```bash
git add scripts/entities/ tests/test_mob_manager.gd tests/run_tests.gd
git commit -m "feat(v1.3): add MobRegistry and lightweight pooled kinematic MobManager"
```

---

### Task 6: Melee Combat, Shield Guard, Viewmodel & `main.gd`/`main.tscn`/`SaveManager` Wiring

**Files:**
- Modify: `scripts/player/voxel_interactor.gd` (melee raycast occluded by solid blocks, shield blocking input)
- Modify: `scripts/player/held_item_viewmodel.gd` (shield raised guard pose & weapon thrust)
- Modify: `scripts/core/save_manager.gd` (optional `"bed_spawn"` and `"mobs"` persistence)
- Modify: `scripts/main.gd` & `scenes/main.tscn` (`MobManager` node + full signal wiring)
- Test: `tests/test_voxel_interactor.gd`, `tests/test_save_manager.gd`, `tests/test_held_item_viewmodel.gd`

**Interfaces:**
- Consumes: `MobManager.raycast_mob()`, `MobManager.damage_mob()`, `MobManager.to_dict()`/`from_dict()`, `ItemCatalog.get_weapon_damage()`, `ItemCatalog.is_shield()`, `PlayerController.apply_knockback()`, `HudController.show_death_screen()`.
- Produces:
  - `VoxelInteractor.try_attack_mob() -> bool`, signal `mob_hit(kind: int, world_pos: Vector3, killed: bool)`.
  - Full `main.tscn` scene graph (`load_steps=22`) with `MobManager`, `death_screen_enabled = true`, and zero orphan signals.

- [ ] **Step 1: Write the failing tests**
  - `tests/test_voxel_interactor.gd`: `test_melee_attack_hits_exposed_mob_and_is_occluded_by_solid_wall()` — spawns `HANTU_RIMBA` at `3.0 m` in front of camera; with clear air, `try_attack_mob()` deals `TOMBAK_BESI` (`19.0`) damage and returns `true`; placing a solid `BATU` block at `1.5 m` between camera and mob causes `try_attack_mob()` to return `false` (`mob_hp` unchanged). *(Review Focus #5)*
  - `tests/test_save_manager.gd`: `test_save_load_preserves_bed_spawn_mobs_and_oxygen_with_v1_2_compat()` — round-trips `"bed_spawn"`, `"mobs"`, and `"oxygen"` via `build_state_dict()` / `apply_state_dict()`, and confirms loading a dict *without* those 3 keys still succeeds cleanly.
  - `tests/test_held_item_viewmodel.gd`: `test_shield_block_pose_stays_within_camera_z_bounds()` — equips `PERISAI_KAYU` with `player.is_blocking = true` and verifies viewmodel Z stays inside `(-0.35, -0.052)`.

- [ ] **Step 2: Run tests to verify failure**

Run: `& 'C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe' --headless --path . --script res://tests/run_tests.gd`
Expected: FAIL on the 3 new tests.

- [ ] **Step 3: Implement combat, viewmodel guard, save keys, and scene wiring**
  - `scripts/player/voxel_interactor.gd`:
    - Add `COMBAT_REACH = 3.6`, `MELEE_COOLDOWN = 0.38`, `_melee_cd: float = 0.0`, signal `mob_hit(kind: int, world_pos: Vector3, killed: bool)`.
    - Implement `try_attack_mob() -> bool`: check `mob_manager.raycast_mob(origin, dir, COMBAT_REACH)`; if hit, compare `mob_hit.dist` against current block DDA hit distance (`origin.distance_to(block_hit_point)` if `_current_hit.hit`); if `block_dist < mob_hit.dist`, return `false` (occluded by wall!). Otherwise call `mob_manager.damage_mob(mob_id, dmg, dir)`, set `_melee_cd = MELEE_COOLDOWN`, emit `swing_triggered` + `mob_hit`, return `true`.
    - On `break_block` press: attempt `try_attack_mob()` first before starting block mining.
    - When `selected == _Items.PERISAI_KAYU` and `Input.is_action_pressed("place_block")` (and not `ui_open`), set `player_body.is_blocking = true` (reset `false` otherwise).
  - `scripts/player/held_item_viewmodel.gd`: lerp to raised centered guard offset when `player_body.is_blocking` (keeping camera-space Z strictly inside `(-0.35, -0.052)`).
  - `scripts/core/save_manager.gd`: write optional `"bed_spawn"` and `"mobs"` in `build_state_dict()`; restore `"bed_spawn"` on `cm` and `"mobs"` on `mob_manager` *after* `cm.ensure_chunk_collision_at(ppos)`.
  - `scenes/main.tscn` & `scripts/main.gd`:
    - Add `MobManager` node (`load_steps=22`, `ext_resource id="17_mobs"`) wired to `chunk_manager`, `day_night`, `player`, `survival_stats`. Set `death_screen_enabled = true` on `Player`.
    - Wire in `main.gd`:
      - `mob_manager.mob_attacked_player` -> `survival_stats.apply_damage(...)` + `player.apply_knockback(...)` + `audio_manager.play_shield_block()` (if blocking) or `play_player_hurt()`.
      - `mob_manager.mob_died` -> spawn 3D drops via `dropped_item_manager.spawn_drop()` + `effects_manager.spawn_break_burst()` + `audio_manager.play_mob_death()`.
      - `interactor.mob_hit` -> `audio_manager.play_hit_mob()` + `effects_manager.spawn_break_burst()`.
      - `interactor.sleep_requested` -> `day_night.skip_to_morning()` + heal `+30 HP` / full stamina + toast `"Selamat pagi! Hari ke-%d"`.
      - `player.player_died` -> `hud.show_death_screen(cause)`; `hud.respawn_confirmed` -> `player.confirm_respawn(drop_inv)` (if `drop_inv`, spawn thrown/resting drops at death pos via `dropped_item_manager`).
      - `player.landed_from_fall` -> `audio_manager.play_player_hurt()` when `damage_dealt > 0.0`.
      - Call `mob_manager.reset_all()` in `load_saved_world()` & `start_new_world()`.

- [ ] **Step 4: Run tests to verify pass**

Run: `& 'C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe' --headless --path . --script res://tests/run_tests.gd`
Expected: PASS (`0 failed`).

- [ ] **Step 5: Commit**

```bash
git add scripts/player/voxel_interactor.gd scripts/player/held_item_viewmodel.gd scripts/core/save_manager.gd scripts/main.gd scenes/main.tscn tests/
git commit -m "feat(v1.3): wire melee combat, shield guard, sleep/death loop and MobManager into main scene"
```

---

### Task 7: Final Full Verification & 300-Frame Headless Stress Gate

**Files:**
- Verify only (fix any log/warning issues discovered).

- [ ] **Step 1: Run all 4 asset generator self-checks**

Run:
```powershell
python tools/generate_atlas.py --self-check
python tools/generate_item_assets.py --self-check
python tools/generate_ui_assets.py --self-check
python tools/generate_sfx.py --self-check
```
Expected: All 4 exit `0` (`58` atlas tiles, `45` item PNGs, `26` UI PNGs, `17` WAV SFX).

- [ ] **Step 2: Run full unit test suite**

Run:
```powershell
& 'C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe' --headless --path . --script res://tests/run_tests.gd
```
Expected: `SUMMARY: <212+> passed, 0 failed` (exit `0`).

- [ ] **Step 3: Run 300-frame headless `main.tscn` stress test and inspect `godot.log`**

Run:
```powershell
& 'C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe' --headless --path . --quit-after 300
$se = $LASTEXITCODE
$log = "$env:APPDATA\Godot\app_userdata\OurCraft\logs\godot.log"
$issues = (Select-String -Path $log -Pattern 'ERROR|SCRIPT ERROR|WARNING' -CaseSensitive:$false | Measure-Object).Count
Write-Output "STRESS_EXIT=$se LOG_ISSUES=$issues"
```
Expected: `STRESS_EXIT=0 LOG_ISSUES=0`.

- [ ] **Step 4: Verify clean git status (only intentional commits; `Cargo.lock` untouched)**

Run: `git status -sb; git log --oneline main..HEAD`
Expected: Clean working tree (except untouched untracked `Cargo.lock`), 6 clean atomic commits on `feat/v1-3-survival-mobs-combat`.
