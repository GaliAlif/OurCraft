# OurCraft v1.1 (Primitif Nusantara, Atlas 8×16, Tungku, Peti & Animasi) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Deliver OurCraft v1.1 with an `8×16` (`144×288`) atlas, 11 new blocks, 7 non-block items, 10 new tools (including Primitive Rough Stone & 6-tier Shovels), biome-safe Option B progression, `Tungku` smelting + `Peti Kayu` storage saved atomically, and pooled 3D/UI interactive effects and animations.

**Architecture:** `BlockRegistry` and `ItemCatalog` define the new IDs and tool/stack rules; `generate_atlas.py` (`8×16`) and `generate_item_assets.py` (35 sprites) emit deterministic PNGs. A dedicated `StationStore` node owns chest slots and live furnace ticking (persisted via optional JSON keys in `SaveManager`), `ChunkMesher` adds a 5th `emissive_cutout` surface plus per-chunk `lit_furnaces` snapshot routing face `+Z` (`44`) to `emissive`, and a pooled `EffectsManager` node drives pixel-cube particles, anvil/hammer forge strikes, and hinged chest lid animation without hurting Intel UHD frame times.

**Tech Stack:** Godot 4.4.1 (GDScript, `gl_compatibility`), Python 3.13 + Pillow 12.2, headless `SceneTree` test runner (`res://tests/run_tests.gd`).

**Spec:** [2026-12-29-ourcraft-v1-1-primitive-atlas-furnace-design.md](../specs/2026-12-29-ourcraft-v1-1-primitive-atlas-furnace-design.md)

## Global Constraints

- Engine: Godot `4.4.1` (`C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe`), `gl_compatibility`, `1152x648`, Intel(R) UHD Graphics.
- Bahasa Indonesia copy throughout; keep `UDARA = 0` and `AIR = 6`.
- `WorkerThreadPool` safety: never touch static caches/mutable arrays inside worker threads; pass `lit_furnaces` as a per-chunk local snapshot dictionary into `ChunkMesher.build_mesh_data()`.
- Headless PNG loading: ALWAYS `Image.load(ProjectSettings.globalize_path(res_path))` before `ResourceLoader` fallback (fix `scripts/main.gd:_load_atlas_texture()` too).
- Keep all UI/panel offsets strictly clear of hotbar at `1152x648` (`324.0 + bag_offset_bottom < 556.0`, `stats_bottom <= -90.0`, `hint_top >= 44.0`, `warning_top >= hint_top + 22.0`).
- Backward compatibility: `SaveManager` must still load old `slot_1.json` saves lacking `"chests"`, `"furnaces"`, or equipment `"shovel"`.
- Never use synchronous chunk remesh on player place/break (preserve the instant placement proxy path in `ChunkManager`).
- Never touch untracked `Cargo.lock`; do not merge to `main` without explicit user approval.
- Shell: Windows PowerShell 5.1 (use `;` and `$LASTEXITCODE`, never `&&`/`||`).

## Review Focus

1. **Zero biome soft-lock under Option B (`KAYU_*` gated T1)**: spawning in `HUTAN_TROPIS`, `RAWA_BAMBU`, `SAVANA_SAWAH`, or `GUNUNG_BERAPI` must yield reachable `KERIKIL`, `TONGKAT`, and `SERAT_ALAM` by bare hand to craft `KAPAK_KASAR` / `BELIUNG_KASAR`. *(Pinned in Task 3 & Task 5)*
2. **Non-empty `PETI_KAYU` / `TUNGKU` deletion protection & save compatibility**: players must never destroy stored items inside a chest/furnace, and loading an older save without `"chests"`/`"furnaces"`/`"shovel"` must succeed cleanly with zero errors. *(Pinned in Task 2, Task 4 & Task 5)*
3. **Atlas `8×16` non-square UVs & `KACA` / `OBOR_BAMBU` / lit `TUNGKU` rendering**: `tile_uv_rect()` must divide X by `144.0` and Y by `288.0`; `KACA` must stay solid with collision on `translucent` (including proxy & viewmodel); `OBOR_BAMBU` must render on `emissive_cutout` with alpha scissor; only face `+Z` (`fi == 2`) of lit `TUNGKU` routes to `emissive`. *(Pinned in Task 1, Task 3 & Task 5)*
4. **Furnace `output_cnt` overflow & fuel burning semantics**: smelting `TANAH_LIAT -> BATA_TANAH_LIAT x2` at `output_cnt == 63` must pause smelting without losing clay; `fuel_left` burns down while `is_lit == (fuel_left > 0)`. *(Pinned in Task 4)*
5. **Pooled `EffectsManager` & forge animation safety**: particle/light pools stay strictly capped (`<= 8` station lights, `<= 8` smoke emitters, `<= 6` burst emitters); canceling/closing `Meja Tempa` mid-strike (`0.45s`) must not consume ingredients twice or lose the forged item. *(Pinned in Task 6 & Task 7)*

---

## File Structure

- **Modify:** `tools/generate_atlas.py`, `tools/generate_item_assets.py`
- **Modify:** `scripts/core/block_registry.gd`, `scripts/core/item_catalog.gd`, `scripts/core/item_asset_registry.gd`, `scripts/core/ui_theme.gd`, `scripts/core/recipe_registry.gd`, `scripts/core/save_manager.gd`
- **Modify:** `scripts/world/world_gen.gd`, `scripts/world/block_physics.gd`, `scripts/world/chunk_mesher.gd`, `scripts/world/chunk_manager.gd`
- **Create:** `scripts/world/station_store.gd`, `scripts/world/effects_manager.gd`
- **Modify:** `scripts/player/inventory.gd`, `scripts/player/voxel_interactor.gd`, `scripts/player/held_item_viewmodel.gd`, `scripts/player/hud_controller.gd`
- **Modify:** `scripts/main.gd`, `scenes/main.tscn`
- **Create:** `tests/test_station_store.gd`, `tests/test_effects_manager.gd`
- **Modify:** `tests/run_tests.gd`, `tests/test_voxel_math.gd`, `tests/test_item_catalog.gd`, `tests/test_item_assets.gd`, `tests/test_recipe_registry.gd`, `tests/test_skills_and_equipment.gd`, `tests/test_biomes_and_flora.gd`, `tests/test_chunk_mesher.gd`, `tests/test_block_physics.gd`, `tests/test_voxel_interactor.gd`, `tests/test_held_item_viewmodel.gd`, `tests/test_hud_m4.gd`

---

### Task 1: Atlas `8×16`, BlockRegistry v1.1, ItemCatalog v1.1, 17 Item Sprites & UiTheme

**Files:**
- Modify: `tools/generate_atlas.py`, `tools/generate_item_assets.py`
- Modify: `scripts/core/block_registry.gd`, `scripts/core/item_catalog.gd`, `scripts/core/item_asset_registry.gd`, `scripts/core/ui_theme.gd`
- Test: `tests/test_item_catalog.gd`, `tests/test_voxel_math.gd`, `tests/test_item_assets.gd`

**Interfaces:**
- Produces in `BlockRegistry`:
  - `OBOR_BAMBU = 34`, `PETI_KAYU = 35`, `TUNGKU = 36`, `BATA_TANAH_LIAT = 37`, `BATU_CANDI = 38`, `DINDING_BILIK = 39`, `ATAP_RUMBIA = 40`, `KACA = 41`, `PAPAN_KELAPA = 42`, `PAPAN_AKASIA = 43`, `SEMAK_KERING = 44`, `MAX_BLOCK_ID = 44`.
  - `GRID_COLS = 8`, `GRID_ROWS = 16`, `ATLAS_W = 144`, `ATLAS_H = 288`.
  - `TOOL_SHOVEL = 3`.
  - `static func is_emissive_cutout(block_id: int) -> bool` (`OBOR_BAMBU`).
  - `static func is_glass(block_id: int) -> bool` (`KACA`).
  - `static func is_translucent_surface(block_id: int) -> bool` (`AIR` or `KACA`).
  - `static func is_natural_plank(block_id: int) -> bool` (`PAPAN_KAYU`, `PAPAN_KELAPA`, `PAPAN_AKASIA`).
  - `static func get_min_tool_tier(block_id: int) -> int` (`KAYU_*`/`BATU`/`BATU_VULKANIK`/`BATU_BARA` → `1`, `BIJIH_TEMBAGA` → `2`, `BIJIH_BESI` → `3`, `OBSIDIAN`/`BATU_PUSAKA` → `4`, else `0`).
  - `static func get_face_tile(block_id: int, face_dir: Vector3i, is_lit: bool = false) -> int`.
- Produces in `ItemCatalog`:
  - Gear: `BELIUNG_KASAR = 100`, `BELIUNG_KAYU = 106`, `KAPAK_KASAR = 110`, `KAPAK_KAYU = 116`, `SEKOP_KAYU = 140`, `SEKOP_BAMBU = 141`, `SEKOP_BATU = 142`, `SEKOP_TEMBAGA = 143`, `SEKOP_BESI = 144`, `SEKOP_PUSAKA = 145`.
  - Non-block items: `TONGKAT = 201`, `SERAT_ALAM = 202`, `TALI_SERAT = 203`, `BATANGAN_TEMBAGA = 204`, `BATANGAN_BESI = 205`, `TABUNG_AIR = 206`, `TABUNG_AIR_ISI = 207`.
  - `static func get_max_stack(item_id: int) -> int` (`1` for gear and `206`/`207`, `64` else).
  - `static func is_valid_item_id(item_id: int) -> bool` (`1..MAX_BLOCK_ID`, gear IDs, or `201..207`).
  - `static func all_non_block_items() -> Array[int]`.

- [ ] **Step 1: Update & extend tests (`test_item_catalog.gd`, `test_voxel_math.gd`, `test_item_assets.gd`)**
  - `test_item_catalog.gd`: update `MAX_BLOCK_ID == 44`, verify new blocks `34..44` categories (`KACA` solid + translucent + non-opaque, `OBOR_BAMBU` emissive_cutout + non-solid + targetable, `SEMAK_KERING` cross_plant + cutout), verify `get_min_tool_tier()` gates (`KAYU_TROPIS=1`, `BATU=1`, `BIJIH_TEMBAGA=2`, `BIJIH_BESI=3`, `OBSIDIAN=4`, `PAPAN_KAYU=0`, `TANAH=0`), verify `get_max_stack()` (`TABUNG_AIR=1`, `TONGKAT=64`, `SEKOP_BESI=1`), verify `is_valid_item_id()`.
  - `test_voxel_math.gd`: update `tile_uv_rect(0)` expected Y (`1.0/288.0`, `16.0/288.0`) and add `tile_uv_rect(54)` inside `[0,1]` bounds.
  - `test_item_assets.gd`: assert all `35` sprite items (18 old + 17 new) have valid `16x16` RGBA images and `PETI_KAYU`/`TUNGKU` return front-face icons (`41`, `43`).
- [ ] **Step 2: Run test suite to verify RED**
  - Run: `& "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft --script res://tests/run_tests.gd`
  - Expected: FAIL on new constants, `ATLAS_H = 288`, `35` sprites.
- [ ] **Step 3: Implement `generate_atlas.py` (`8×16`, tiles `40..54`) & `generate_item_assets.py` (17 new `16×16` sprites)**
  - Keep tiles `0..39` and existing 18 item sprites byte-identical; update `generate_atlas.py` validation to `(ATLAS_W, ATLAS_H)`.
  - Run both scripts without `--self-check` to generate PNGs, then verify `--self-check`.
- [ ] **Step 4: Implement `block_registry.gd`, `item_catalog.gd`, `item_asset_registry.gd`, `ui_theme.gd`**
  - Update `ui_theme.gd` `build_item_tooltip_text(..., is_equipped: bool = false)` to handle `"shovel"`, `201..207`, new blocks `34..44`, and omit `"Klik di Tas untuk langsung pasang"` when `is_equipped == true`.
  - Add `TABUNG_AIR`/`TABUNG_AIR_ISI` and `TONGKAT`/`SERAT_ALAM`/`TALI_SERAT`/`BATANGAN_*` to `all_creative_items()` / creative catalog lookup where appropriate (or keep `all_creative_items()` including `NASI_PANGGANG` + `201..207`).
- [ ] **Step 5: Run asset self-checks + full Godot test suite to verify GREEN**
  - Expected: `generate_atlas.py --self-check` (`144x288, 55 tiles`), `generate_item_assets.py --self-check` (`35 item pixel-art assets`), `run_tests.gd` exits `0`.
- [ ] **Step 6: Commit**
  - `git add tools/generate_atlas.py tools/generate_item_assets.py assets/textures scripts/core/block_registry.gd scripts/core/item_catalog.gd scripts/core/item_asset_registry.gd scripts/core/ui_theme.gd tests/test_item_catalog.gd tests/test_voxel_math.gd tests/test_item_assets.gd; git commit -m "feat(v1.1): expand atlas to 8x16, add 11 blocks, 7 items, 10 tools and assets"`

---

### Task 2: Inventory 5-Slot Equipment (`"shovel"`), Stack Rules & RecipeRegistry v1.1

**Files:**
- Modify: `scripts/player/inventory.gd`, `scripts/core/recipe_registry.gd`
- Test: `tests/test_skills_and_equipment.gd`, `tests/test_recipe_registry.gd`

**Interfaces:**
- Produces in `Inventory`:
  - `EQUIP_KEYS = ["pickaxe", "axe", "shovel", "head", "body"]`.
  - `get_equipment_modifiers()` includes `"shovel_tier"`, `"shovel_speed"`, `"shovel_stamina_mult"`.
  - Uses `_Items.get_max_stack()` and `_Items.is_valid_item_id()` in `add_item()`, `_has_space_for()`, `from_dict()`.
- Produces in `RecipeRegistry`:
  - Groups `"log"`, `"stone"`, `"plank"`, `"leaves"`, `"stick_or_bamboo"`.
  - Full v1.1 recipe list (spec §5.5): Hand (`tali_serat`, `tongkat_papan`, `tongkat_bambu`, `beliung_kasar`, `kapak_kasar`, `papan_kayu`, `papan_kelapa`, `papan_akasia`, `meja_tempa`, `api_unggun`, `obor_bambu`, `tabung_air_bambu`, `tabung_air_papan`, `beliung_kayu`, `kapak_kayu`, `sekop_kayu`, `beliung_bambu`, `kapak_bambu`, `sekop_bambu`, `caping`) + Forge (`tungku`, `peti_kayu`, `batu_candi`, `dinding_bilik`, `atap_rumbia`, `beliung_batu`, `kapak_batu`, `sekop_batu`, `beliung_tembaga`, `kapak_tembaga`, `sekop_tembaga`, `beliung_besi`, `kapak_besi`, `sekop_besi`, `beliung_pusaka`, `kapak_pusaka`, `sekop_pusaka`, `baju_tenun`, `topi_vulkanik`, `zirah_vulkanik`).
  - `get_ingredient_label()` calls `_Items.get_item_name()` for non-group ingredients.
  - `roll_passive()` returns `PASSIVE_RINGAN_TANGAN` for rare/pusaka `"shovel"`.

- [ ] **Step 1: Update & extend tests (`test_skills_and_equipment.gd`, `test_recipe_registry.gd`)**
  - Test equipping `SEKOP_BESI` into `"shovel"` slot, modifier keys, loading old dict without `"shovel"`, `TABUNG_AIR` max stack `1`, `TONGKAT` round-tripping through `Inventory.to_dict()`/`from_dict()`.
  - Update `test_recipe_registry.gd` to match v1.1 recipes (`meja_tempa` uses `4 Papan + 2 Tali Serat`, `beliung_besi` uses `BATANGAN_BESI + TONGKAT`, `beliung_kasar` hand-craftable from `KERIKIL + TONGKAT + TALI_SERAT`).
- [ ] **Step 2: Run tests to verify RED**
  - Expected: FAIL on `"shovel"` slot, `TABUNG_AIR` stacking to 64, old recipes.
- [ ] **Step 3: Implement updates in `inventory.gd` and `recipe_registry.gd`**
- [ ] **Step 4: Run full test suite to verify GREEN**
  - Expected: `0 failed`.
- [ ] **Step 5: Commit**
  - `git add scripts/player/inventory.gd scripts/core/recipe_registry.gd tests/test_skills_and_equipment.gd tests/test_recipe_registry.gd; git commit -m "feat(v1.1): add shovel slot, item stack caps, and primitive-to-ingot recipes"`

---

### Task 3: WorldGen Anti Soft-Lock, BlockPhysics Collapse & ChunkMesher 5-Material

**Files:**
- Modify: `scripts/world/world_gen.gd`, `scripts/world/block_physics.gd`, `scripts/world/chunk_mesher.gd`
- Test: `tests/test_biomes_and_flora.gd`, `tests/test_block_physics.gd`, `tests/test_chunk_mesher.gd`

**Interfaces:**
- Produces in `ChunkMesher`:
  - `build_mesh_data(chunk: RefCounted, neighbor_slices: Dictionary = {}, lit_furnaces: Dictionary = {}) -> Dictionary` returning keys `"opaque"`, `"cutout"`, `"translucent"`, `"emissive"`, `"emissive_cutout"`, `"collision_faces"`.
  - When `lit_furnaces` contains `Vector3i(lx, ly, lz)` on `TUNGKU`, only face `+Z` (`fi == 2`, tile `44`) emits to `"emissive"`; the other 5 faces stay in `"opaque"`.
  - `OBOR_BAMBU` emits small cross-quads to `"emissive_cutout"` (no collision).
  - `KACA` emits to `"translucent"` WITH collision faces (`emit_collision = true`).
  - Thread-local LUTs extended to include `emissive_cutout_lut` and `glass_lut` (`is_translucent_surface`).

- [ ] **Step 1: Write failing tests in `test_biomes_and_flora.gd`, `test_block_physics.gd`, `test_chunk_mesher.gd`**
  - `WorldGen`: scanning sample chunks across all 4 biomes finds `KERIKIL` surface patches in every biome and `SEMAK_KERING` in `GUNUNG_BERAPI` and `SAVANA_SAWAH`.
  - `BlockPhysics`: breaking the block directly under `OBOR_BAMBU` or `SEMAK_KERING` collapses it and emits harvest.
  - `ChunkMesher`: `OBOR_BAMBU` emits to `emissive_cutout` (0 collision), `KACA` emits to `translucent` (36 collision verts for single block), lit `TUNGKU` puts 1 face (`+Z`, 4 verts) in `emissive` and 5 faces (20 verts) in `opaque`.
- [ ] **Step 2: Run tests to verify RED**
  - Expected: FAIL on missing `emissive_cutout`, `lit_furnaces` param, missing `SEMAK_KERING`/surface `KERIKIL`.
- [ ] **Step 3: Implement `world_gen.gd`, `block_physics.gd`, `chunk_mesher.gd`**
- [ ] **Step 4: Run full test suite to verify GREEN**
  - Expected: `0 failed`.
- [ ] **Step 5: Commit**
  - `git add scripts/world/world_gen.gd scripts/world/block_physics.gd scripts/world/chunk_mesher.gd tests/test_biomes_and_flora.gd tests/test_block_physics.gd tests/test_chunk_mesher.gd; git commit -m "feat(world): add biome gravel/dry-bush anti-softlock, glass collision, and 5-surface mesher"`

---

### Task 4: `StationStore` (`Peti Kayu` & `Tungku`), Atomic Save & Station Light Pool + Proxy Pop-In

**Files:**
- Create: `scripts/world/station_store.gd`
- Modify: `scripts/core/save_manager.gd`, `scripts/world/chunk_manager.gd`
- Create: `tests/test_station_store.gd`
- Modify: `tests/run_tests.gd`

**Interfaces:**
- Produces `StationStore` (`class_name StationStore extends Node`):
  - Signals: `furnace_lit_changed(wpos: Vector3i, is_lit: bool)`, `furnace_output_ready(wpos: Vector3i, item_id: int)`, `chest_changed(wpos: Vector3i)`.
  - Chest API: `get_chest_slots(wpos: Vector3i) -> Array[Dictionary]`, `is_chest_nonempty(wpos: Vector3i) -> bool`, `transfer_inv_to_chest(wpos: Vector3i, inv: Node, inv_slot: int) -> bool`, `transfer_chest_to_inv(wpos: Vector3i, chest_slot: int, inv: Node) -> bool`, `remove_chest(wpos: Vector3i) -> void`.
  - Furnace API: `get_furnace(wpos: Vector3i) -> Dictionary`, `is_furnace_nonempty(wpos: Vector3i) -> bool`, `is_furnace_lit(wpos: Vector3i) -> bool`, `get_lit_furnaces_in_chunk(coord: Vector2i) -> Dictionary`, `get_all_lit_furnace_positions() -> Array[Vector3i]`, `get_smelt_recipe(item_id: int) -> Dictionary`, `get_fuel_duration(item_id: int) -> float`, `insert_furnace_input(wpos: Vector3i, inv: Node, inv_slot: int) -> bool`, `insert_furnace_fuel(wpos: Vector3i, inv: Node, inv_slot: int) -> bool`, `take_furnace_output(wpos: Vector3i, inv: Node) -> int`, `tick_furnaces(delta: float) -> void`, `remove_furnace(wpos: Vector3i) -> void`.
  - Persistence: `clear_all() -> void`, `to_dict() -> Dictionary`, `from_dict(data: Dictionary) -> void`.
- Produces on `ChunkManager`:
  - `@export var emissive_cutout_material: Material`, `@export var station_store: Node`.
  - `MAX_STATION_LIGHTS: int = 8`, tracks `_torches: Dictionary` (`Vector3i -> true`), rebuilds torch positions on `reset_world()`, exposes `get_nearby_torch_positions(pos: Vector3, max_count: int) -> Array[Vector3i]` and `mark_furnace_visual_dirty(wpos: Vector3i) -> void`.
  - `_material_for_proxy()` returns `translucent_material` for `KACA`; `_spawn_placement_proxy()` skips `OBOR_BAMBU`/`SEMAK_KERING` and animates proxy pop-in scale `0.85 → 1.0` (`0.10s` ease-out in `_process()`).

- [ ] **Step 1: Write `tests/test_station_store.gd` and register in `tests/run_tests.gd`**
  - Test chest 16-slot partial merge transfer (Tas ↔ Peti) and `is_chest_nonempty()`.
  - Test furnace smelting `BIJIH_BESI + BATU_BARA -> BATANGAN_BESI`, fuel burning down after input empties (`is_lit == (fuel_left > 0)`), `TANAH_LIAT -> BATA_TANAH_LIAT x2` pausing cleanly when `output_cnt == 63` without consuming clay, `furnace_lit_changed` emitted on transitions.
  - Test `to_dict()`/`from_dict()` roundtrip and `SaveManager` loading an old save dict without `"chests"`/`"furnaces"`.
  - Test `ChunkManager` `mark_furnace_visual_dirty()` and `MAX_STATION_LIGHTS` cap at `8`.
- [ ] **Step 2: Run tests to verify RED**
  - Expected: FAIL (`station_store.gd` missing).
- [ ] **Step 3: Implement `station_store.gd`, wire `save_manager.gd` and `chunk_manager.gd`**
  - Ensure `ChunkManager._schedule_mesh_tasks()` and `_remesh_chunk_sync()` pass a local copy `var lit_map: Dictionary = station_store.get_lit_furnaces_in_chunk(coord)` (thread-safe snapshot!).
  - Ensure `_append_surface()` uploads `"emissive_cutout"` surface with `emissive_cutout_material`.
- [ ] **Step 4: Run full test suite to verify GREEN**
  - Expected: `0 failed`.
- [ ] **Step 5: Commit**
  - `git add scripts/world/station_store.gd scripts/core/save_manager.gd scripts/world/chunk_manager.gd tests/test_station_store.gd tests/run_tests.gd; git commit -m "feat(stations): add StationStore chests/furnaces, atomic save, torch light pool, and proxy pop-in"`

---

### Task 5: `VoxelInteractor` Option B Tier Gate, Drops, `[F]` Prompts & `HeldItemViewmodel`

**Files:**
- Modify: `scripts/player/voxel_interactor.gd`, `scripts/player/held_item_viewmodel.gd`
- Test: `tests/test_voxel_interactor.gd`, `tests/test_held_item_viewmodel.gd`

**Interfaces:**
- Produces on `VoxelInteractor`:
  - `@export var station_store: Node`.
  - Signals: `chest_opened(wpos: Vector3i)`, `furnace_opened(wpos: Vector3i)`, `water_bottled(wpos: Vector3i)`, `cooking_done(wpos: Vector3i)`, `station_interacted(wpos: Vector3i, kind: String)`.
  - `get_interact_prompt()` covers `PETI_KAYU`, `TUNGKU`, `MEJA_TEMPA`, `API_UNGGUN`, `TABUNG_AIR` on `AIR`, `AIR` drink, `TABUNG_AIR_ISI` drink, edible food.
  - `TargetHighlight` wireframe jitters slightly and lerps color dark → gold/orange as `get_mining_progress()` approaches `1.0`.
- Produces on `HeldItemViewmodel`:
  - `resolve_display_item()` treats `"shovel"` as `mode = "tool"` and auto-draws equipped shovel when mining `TOOL_SHOVEL`.
  - Materials for `KACA` (`translucent`) and `OBOR_BAMBU` (`emissive_cutout`).
  - `func trigger_scoop() -> void` (brief dip-and-lift animation when filling `TABUNG_AIR`).

- [ ] **Step 1: Update & extend `test_voxel_interactor.gd` and `test_held_item_viewmodel.gd`**
  - Update `test_obsidian_requires_iron_pickaxe_and_tools_speed_up` to match Option B (`BATU` bare-handed `< 0.0`, `BELIUNG_KASAR` breaks `BATU`, `BIJIH_TEMBAGA` requires `>= T2`, `BIJIH_BESI` requires `>= T3`, `KAYU_TROPIS` bare-handed `< 0.0` & `KAPAK_KASAR` breaks it).
  - Add tests: non-empty `PETI_KAYU`/`TUNGKU` refuses break; `SEMAK_KERING` always drops `1 Tongkat + 1 Serat Alam`; `TABUNG_AIR` fills to `TABUNG_AIR_ISI` on `AIR` and drinking returns `TABUNG_AIR` (+35 thirst); `get_interact_prompt()` strings; `HeldItemViewmodel` auto-draws `SEKOP_BATU` on `TANAH` and `trigger_scoop()` sets scoop timer.
- [ ] **Step 2: Run tests to verify RED**
- [ ] **Step 3: Implement `voxel_interactor.gd` and `held_item_viewmodel.gd`**
  - Clear `consume_t` and `scoop_t` on item swap; keep camera-space viewmodel Z inside `(-0.35, -0.052)`.
- [ ] **Step 4: Run full test suite to verify GREEN**
  - Expected: `0 failed`.
- [ ] **Step 5: Commit**
  - `git add scripts/player/voxel_interactor.gd scripts/player/held_item_viewmodel.gd tests/test_voxel_interactor.gd tests/test_held_item_viewmodel.gd; git commit -m "feat(player): enforce Option B tier gates, leaf drops, water tube, shovel hand, and scoop anim"`

---

### Task 6: `EffectsManager` (Pooled Pixel Particles, Forge Hammer Strike & Hinged Chest Lid)

**Files:**
- Create: `scripts/world/effects_manager.gd`
- Create: `tests/test_effects_manager.gd`
- Modify: `tests/run_tests.gd`

**Interfaces:**
- Produces `EffectsManager` (`class_name EffectsManager extends Node3D`):
  - `const MAX_BURST_EMITTERS: int = 6`, `const MAX_STATION_EMITTERS: int = 8`.
  - `spawn_block_burst(wpos: Vector3i, color: Color, amount: int = 8) -> void`
  - `spawn_water_splash(wpos: Vector3i) -> void`
  - `spawn_cook_burst(wpos: Vector3i) -> void`
  - `spawn_forge_burst(wpos: Vector3i, rarity: int) -> void`
  - `trigger_forge_anim(wpos: Vector3i, item_id: int, rarity: int) -> void` (floating mini item + voxel hammer tapping 2× over `0.45s`, then bursts).
  - `set_chest_lid_open(wpos: Vector3i, open: bool) -> void` (1 pooled hinged lid node pivoting `0° ↔ -65°` over `0.18s`).
  - `update_station_emitters(viewer_pos: Vector3, campfire_positions: Array, lit_furnaces: Array, torch_positions: Array) -> void`.
  - `get_burst_pool_size_for_test() -> int`, `get_station_pool_size_for_test() -> int`, `is_forge_anim_active_for_test() -> bool`, `get_chest_lid_angle_for_test() -> float`.

- [ ] **Step 1: Write `tests/test_effects_manager.gd` and register in `tests/run_tests.gd`**
  - Verify pool caps (`burst == 6`, `station == 8`) never grow on 20 consecutive bursts.
  - Verify `trigger_forge_anim()` activates for `0.45s`, completes cleanly, and returns inactive.
  - Verify `set_chest_lid_open(pos, true)` interpolates angle toward `-65°` (`< -1.0 rad`) and back to `0.0` when closed.
- [ ] **Step 2: Run tests to verify RED**
- [ ] **Step 3: Implement `scripts/world/effects_manager.gd`**
  - Use unshaded `BoxMesh` (`0.06m`) with `vertex_color_use_as_albedo = true` on `CPUParticles3D` (zero shadows, `gl_compatibility`-safe).
- [ ] **Step 4: Run full test suite to verify GREEN**
- [ ] **Step 5: Commit**
  - `git add scripts/world/effects_manager.gd tests/test_effects_manager.gd tests/run_tests.gd; git commit -m "feat(fx): add pooled EffectsManager particles, forge hammer anim, and hinged chest lid"`

---

### Task 7: `HudController` v1.1 (Chest/Furnace Panels, 5-Slot Equip, `0.45s` Forge Card & UI Animations)

**Files:**
- Modify: `scripts/player/hud_controller.gd`
- Test: `tests/test_hud_m4.gd`

**Interfaces:**
- Consumes: `StationStore`, `UiTheme`, `ItemCatalog`, `RecipeRegistry`, `ItemAssetRegistry`.
- Adds exports: `@export var station_store: Node`.
- Adds signals: `forge_started(world_pos: Vector3i, output_id: int, rarity: int)`, `forge_completed(world_pos: Vector3i, output_id: int, rarity: int, passive_id: int)`, `chest_panel_toggled(wpos: Vector3i, open: bool)`.
- Adds public methods: `open_chest_panel(wpos: Vector3i)`, `open_furnace_panel(wpos: Vector3i)`, `is_chest_open() -> bool`, `is_furnace_open() -> bool`, `get_active_forge_progress_for_test() -> float`.
- Behavior:
  - Hand recipes remain instant; `requires_forge` recipes run a `0.45s` gold progress bar (consumes materials & commits output atomically on finish OR immediately guards against duplicate clicks/closing mid-forge so **zero items are ever lost or double-consumed!**).
  - Completion shows a `~2.2s` slide-up/pop **Hasil Tempa Card** with `32×32` icon, rarity shimmer, and passive name.
  - Furnace UI shows flickering flame bar (`fuel_left/fuel_max`), animated progress arrow (`%` + seconds left), and brief highlight flash on output slot when ready.
  - Equipment tab uses a compact 3×2 grid for 5 slots (`pickaxe`, `axe`, `shovel`, `head`, `body`), keeping `324.0 + bag_offset_bottom < 556.0`.
  - Craft status text dynamically shows `len(_Recipes.get_all_recipes())`.
  - All item/recipe/toast labels use `_Items.get_item_name(id)` instead of `_Blocks.get_name_id(id)`.
  - `Esc`/`E` closes `Peti`/`Tungku` before `Pause`; panels use subtle `0.14s` fade+scale transitions (`TWEEN_PAUSE_PROCESS` for `Pause`).

- [ ] **Step 1: Extend `tests/test_hud_m4.gd`**
  - Test `open_chest_panel()` & 1-click transfer, `Esc` closes chest without opening Pause.
  - Test `open_furnace_panel()` displays fuel/progress bars and `Esc` closes cleanly.
  - Test 5-slot Equipment (`"shovel"` present) & `bag_bottom_at_648 < 556.0`.
  - Test `0.45s` forge queue ignores double-click while forging and completes safely without losing/duplicating materials if panel closes mid-forge.
- [ ] **Step 2: Run tests to verify RED**
- [ ] **Step 3: Implement `hud_controller.gd` v1.1**
- [ ] **Step 4: Run full test suite to verify GREEN**
  - Expected: `0 failed`.
- [ ] **Step 5: Commit**
  - `git add scripts/player/hud_controller.gd tests/test_hud_m4.gd; git commit -m "feat(ui): add Chest/Furnace panels, 5-slot Equipment, 0.45s forge animation, and UI polish"`

---

### Task 8: Wire `main.tscn` & `main.gd` + Full Integrated Verification

**Files:**
- Modify: `scenes/main.tscn`, `scripts/main.gd`
- Test: `tests/test_save_manager.gd`, full suite + 4 asset self-checks + 300-frame stress test

- [ ] **Step 1: Add `StationStore`, `EffectsManager`, and `emissive_cutout_material` wiring**
  - Mount `StationStore` and `EffectsManager` in `scenes/main.tscn` (update `load_steps` accurately!).
  - Wire `station_store` into `ChunkManager`, `VoxelInteractor`, `Hud`, and `main.gd:_world_refs()`.
  - Fix `_load_atlas_texture()` in `scripts/main.gd` to use `Image.load(ProjectSettings.globalize_path(...))` before `ResourceLoader`.
  - Connect `furnace_lit_changed` → `chunk_manager.mark_furnace_visual_dirty`, `furnace_output_ready` → subtle audio/burst, `chest_panel_toggled` → `effects_manager.set_chest_lid_open`, `forge_started` → `effects_manager.trigger_forge_anim`, `forge_completed` → `audio_manager.play_craft`, `water_bottled` → `held_viewmodel.trigger_scoop()` + `effects_manager.spawn_water_splash`, `cooking_done` → `effects_manager.spawn_cook_burst`, `mining_hit`/`block_mined` → `effects_manager.spawn_block_burst`, `station_interacted` → `held_viewmodel.trigger_swing()`.
  - Clear `station_store.clear_all()` in `start_new_world()`.
- [ ] **Step 2: Run full verification**
  - Run all 4 asset self-checks: `generate_atlas.py`, `generate_item_assets.py`, `generate_sfx.py`, `generate_ui_assets.py`.
  - Run `tests/run_tests.gd` → verify `0 failed`.
  - Run 300-frame `main.tscn` stress test and verify `STRESS_EXIT=0` and `LOG_ISSUES=0` in `godot.log`.
- [ ] **Step 3: Commit & hand off playtest command**
  - `git add scenes/main.tscn scripts/main.gd; git commit -m "feat(main): wire StationStore, EffectsManager, emissive_cutout, and headless atlas loader"`
  - Hand user the GUI launch command for playtest.

---

## Self-Review Check

- **Spec coverage:** Atlas `8×16` & 15 tiles (Task 1), 11 blocks & 7 non-block items & 10 tools + 17 sprites (Task 1), `"shovel"` 5-slot & recipes (Task 2), anti soft-lock `WorldGen` & `BlockPhysics` & 5-material `ChunkMesher` (Task 3), `StationStore` + atomic save + torch lights + proxy pop-in (Task 4), Option B tier gates + drops + `[F]` prompts + scoop anim + jitter highlight (Task 5), pooled `EffectsManager` particles/hammer/chest lid (Task 6), Chest/Furnace UI + `0.45s` forge card + UI animations (Task 7), scene wiring & full verification (Task 8).
- **Type & contract consistency:** `BlockRegistry.ATLAS_W/H`, `TOOL_SHOVEL`, `get_min_tool_tier()`, `ItemCatalog.get_max_stack()`/`is_valid_item_id()`, `StationStore` signals/API, `ChunkMesher.build_mesh_data(chunk, slices, lit_furnaces)`, and `EffectsManager` pool methods match across tasks.
- **No placeholders:** Every ID, recipe, material, pool limit, animation duration, and test assertion is pinned verbatim.
