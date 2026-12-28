# OurCraft M2 (Nusantara Biomes, Flora & Block Physics) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Expand OurCraft M1 with 4 smoothly blended Nusantara biomes (Tropical Forest/Coast, Bamboo Swamp, Volcanic Mountains, Savanna/Rice Plains), deterministic cross-chunk trees & X-cross flora, glowing static lava, cascading tree/bamboo felling, falling loose blocks, and a lightweight stacking inventory with `F4` Creative Mode toggle.

**Architecture:** `BiomeRegistry` computes smooth biome weights from 2D climate noise so `WorldGen` blends terrain height without cliff seams and places cross-chunk trees/flora deterministically via a `[-2..17]` spatial-hash margin (100% thread-safe). `ChunkMesher` remains strictly thread-local (flat packed arrays, zero shared `const Array`/`Dictionary`), adding X-cross quads to `cutout` and a 4th `emissive` surface for `LAVA`. `BlockPhysics` drives time-sliced tree felling cascades and loose-block gravity on top of `ChunkManager`, feeding harvested items into `Inventory` and aggregated HUD toasts.

**Tech Stack:** Godot `4.4.1.stable.official.49a5bc7b6` (`C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe`), GDScript, `gl_compatibility`, Python `3.13.5` + Pillow `12.2.0`, headless `tests/run_tests.gd`, Git.

**Spec:** [2026-12-27-ourcraft-v1-design.md](file:///c:/Users/LENOVO/Documents/antigravity/OurCraft/docs/superpowers/specs/2026-12-27-ourcraft-v1-design.md)

## Global Constraints

- M1 baseline verified at 50–60+ FPS on Intel(R) UHD Graphics: keep `gl_compatibility`, `render_distance = 5`, `collision_radius = 2`, `directional_shadow_mode = 1`.
- Merge `feat/m1-voxel-foundation` into `main` first, then develop M2 on branch `feat/m2-nusantara-physics`.
- **Thread-safety rule (from M1 bugfix):** NEVER share `const Array` or `const Dictionary` inside `WorkerThreadPool` functions (`WorldGen`, `BiomeRegistry`, `ChunkMesher`, `BlockRegistry` hot paths). Use scalar `match` or thread-local `Packed*Array` only.
- Empty space remains `UDARA = 0`; water remains `AIR = 6`. All UI names/labels/warnings are in Bahasa Indonesia.
- Atlas stays `144×144` RGBA (`8×8` slots of `18×18` with `1px` extruded border padding, up to 64 tiles).
- All tests return explicit `"OK"` in `tests/run_tests.gd`; zero external Godot addons.

## Review Focus

1. **Cross-chunk tree clipping & load-order independence:** a tree rooted near `x=15` in `(0,0)` must generate identical canopy blocks inside `(1,0)` regardless of generation order -> pinned by `test_cross_chunk_tree_seamless_and_order_independent` in Task 2.
2. **Biome border cliff seams:** switching biomes abruptly creates shear vertical terrain walls -> pinned by `test_biome_height_transition_smooth` in Task 2.
3. **Tree felling destroying player structures or lagging:** breaking `PAPAN_KAYU` or logs touching planks must never fell planks or exceed the 48-log cap -> pinned by `test_tree_felling_ignores_planks_and_respects_cap` in Task 4.
4. **Falling blocks erasing bedrock or looping:** columns of `PASIR` / `KERIKIL` / `ABU_VULKANIK` falling through `UDARA`/`AIR` must settle cleanly on solid blocks without modifying `Y=0` -> pinned by `test_falling_block_settles_through_water_and_stops_on_solid` in Task 4.
5. **Cross-plant raycast vs walk-through collision:** `BAMBU` and `PADI_LIAR` must emit `0` collision faces while still being hit by `VoxelMath.raycast_dda` -> pinned by `test_cross_plant_targetable_without_collision` in Task 3.

---

### Task 0: Merge M1 to `main` & Create `feat/m2-nusantara-physics`

**Files:**
- Git branch operations only (no code edits)

- [ ] **Step 1: Verify clean git state & green M1 tests on `feat/m1-voxel-foundation`**
  - Run: `& "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft --script res://tests/run_tests.gd`
  - Expected: `SUMMARY: 39 passed, 0 failed`, exit code `0`.

- [ ] **Step 2: Fast-forward merge `feat/m1-voxel-foundation` into `main` and cut `feat/m2-nusantara-physics`**
  - Run: `git checkout main; git merge --ff-only feat/m1-voxel-foundation; git checkout -b feat/m2-nusantara-physics`
  - Expected: `main` points to M1 head (`7a23f1f`), active branch is `feat/m2-nusantara-physics`.

---

### Task 1: Extended BlockRegistry (30 Nusantara Blocks) & Expanded Padded Atlas

**Files:**
- Modify: `scripts/core/block_registry.gd`
- Modify: `tools/generate_atlas.py`
- Output: `assets/textures/atlas_padded.png` (regenerated with tiles `0..33`)
- Modify: `tests/test_voxel_math.gd` (add M2 block metadata assertions)

**Interfaces:**
- Produces extended `BlockRegistry` constants:
  - Existing `0..9`: `UDARA`, `BATU_DASAR`, `BATU`, `TANAH`, `RUMPUT`, `PASIR`, `AIR`, `KAYU_TROPIS`, `DAUN_TROPIS`, `PAPAN_KAYU`
  - New `10..29`:
    - `KERIKIL = 10` (falling)
    - `KAYU_KELAPA = 11` (natural log), `DAUN_KELAPA = 12` (cutout leaf), `BUAH_KELAPA = 13` (solid fruit)
    - `RUMPUT_RAWA = 14`, `LUMPUR = 15`, `TANAH_LIAT = 16`, `BAMBU = 17` (cross plant)
    - `BATU_VULKANIK = 18`, `ABU_VULKANIK = 19` (falling), `OBSIDIAN = 20`, `LAVA = 21` (emissive liquid)
    - `BATU_BARA = 22`, `BIJIH_TEMBAGA = 23`, `BIJIH_BESI = 24`, `BATU_PUSAKA = 25`
    - `RUMPUT_KERING = 26`, `TANAH_SUBUR = 27`, `PADI_LIAR = 28` (cross plant), `KAYU_AKASIA = 29` (natural log), `DAUN_AKASIA = 30` (cutout leaf)
- Produces new thread-safe scalar predicates on `BlockRegistry`:
  - `static func is_cross_plant(block_id: int) -> bool` (`BAMBU`, `PADI_LIAR`)
  - `static func is_liquid(block_id: int) -> bool` (`AIR`, `LAVA`)
  - `static func is_emissive(block_id: int) -> bool` (`LAVA`)
  - `static func is_cutout(block_id: int) -> bool` (`DAUN_TROPIS`, `DAUN_KELAPA`, `DAUN_AKASIA`, `BAMBU`, `PADI_LIAR`)
  - `static func is_falling_block(block_id: int) -> bool` (`PASIR`, `KERIKIL`, `ABU_VULKANIK`)
  - `static func is_natural_log(block_id: int) -> bool` (`KAYU_TROPIS`, `KAYU_KELAPA`, `KAYU_AKASIA`)
  - `static func is_tree_foliage(block_id: int) -> bool` (`DAUN_TROPIS`, `DAUN_KELAPA`, `DAUN_AKASIA`, `BUAH_KELAPA`)
  - `static func is_targetable(block_id: int) -> bool` (`is_solid(block_id) or is_cross_plant(block_id)`)
  - `static func all_placeable_blocks() -> Array[int]` (every block `2..30` for F4 creative catalog)
  - Update `is_solid`: false for `UDARA`, `AIR`, `LAVA`, `BAMBU`, `PADI_LIAR`.
  - Update `is_opaque`: false for `UDARA`, `AIR`, `LAVA`, and all `is_cutout`.
  - Update `is_breakable`: false for `UDARA`, `BATU_DASAR`, `AIR`, `LAVA`.

- [ ] **Step 1: Add failing M2 `BlockRegistry` tests to `tests/test_voxel_math.gd`**
  - `test_m2_block_categories`: assert `is_falling_block` true only for `PASIR/KERIKIL/ABU_VULKANIK`; `is_natural_log` true for `KAYU_TROPIS/KAYU_KELAPA/KAYU_AKASIA` and false for `PAPAN_KAYU`; `is_cross_plant` true for `BAMBU/PADI_LIAR` with `not is_solid` and `is_targetable`; `is_emissive(LAVA)` and `not is_breakable(LAVA)`; every ID `0..30` has a non-fallback Indonesian name and tile index `< 64`.

- [ ] **Step 2: Run tests to verify failure**
  - Expected: FAIL (`is_falling_block` / new constants missing).

- [ ] **Step 3: Implement extended `BlockRegistry` in `scripts/core/block_registry.gd`**
  - Keep all thread-hot functions pure `match`/integer comparisons (zero shared `const Array`/`Dictionary` in hot paths).

- [ ] **Step 4: Expand `tools/generate_atlas.py` to generate tiles `0..34` and run `--self-check` + visual inspect**
  - Tiles `11..34` cover gravel, palm bark/top/leaves, coconut, swamp grass top/side, mud, clay, bamboo cross cutout, volcanic stone, volcanic ash, obsidian, glowing lava, coal/copper/iron/pusaka ores, dry savanna grass top/side, fertile soil, wild rice cross cutout, acacia bark/top/leaves.
  - Run: `python tools/generate_atlas.py --self-check`
  - Expected: `OK: atlas_padded.png (144x144, 35 tiles verified)`.
  - Visually inspect `assets/textures/atlas_padded.png` via `read_file`.

- [ ] **Step 5: Run full Godot test suite to verify pass**
  - Expected: all tests PASS, exit code `0`.

- [ ] **Step 6: Commit**
  - `git add scripts/core/block_registry.gd tools/generate_atlas.py assets/textures/atlas_padded.png tests/test_voxel_math.gd`
  - `git commit -m "feat(m2): add Nusantara block registry metadata and expanded 35-tile padded atlas"`

---

### Task 2: BiomeRegistry (4 Blended Biomes) & Deterministic Cross-Chunk Flora/Ores WorldGen

**Files:**
- Create: `scripts/world/biome_registry.gd`
- Modify: `scripts/world/world_gen.gd`
- Create: `tests/test_biomes_and_flora.gd`
- Modify: `tests/run_tests.gd` (register `test_biomes_and_flora.gd`)

**Interfaces:**
- Produces `BiomeRegistry` (`class_name BiomeRegistry`, extends `RefCounted`):
  - Constants: `HUTAN_TROPIS = 0`, `RAWA_BAMBU = 1`, `GUNUNG_BERAPI = 2`, `SAVANA_SAWAH = 3`
  - `static func get_biome_name_id(biome_id: int) -> String` (`"Hutan Tropis & Pantai"`, `"Rawa / Hutan Bambu"`, `"Pegunungan / Gunung Berapi"`, `"Savana / Dataran Sawah"`)
- Produces updated `WorldGen`:
  - `func get_biome_at(wx: int, wz: int) -> int` (deterministic from 2D temperature + humidity + ridge noise at `frequency = 0.0048`, yielding ~90–140 block biome regions)
  - `func get_surface_height(wx: int, wz: int) -> int` (smoothly blends biome height profiles using continuous climate weights — flat low basins in `RAWA_BAMBU`, gentle rolling coast in `HUTAN_TROPIS`, fertile plains in `SAVANA_SAWAH`, tall volcanic peaks up to `Y=62` in `GUNUNG_BERAPI` with caldera bowl at extreme ridge peak filled with `LAVA` around `Y=50..54`)
  - `func generate_chunk(coord: Vector2i, deltas: Dictionary = {}) -> RefCounted`:
    - Biome-specific surface/subsurface blocks, underwater gravel/clay/sand, caves (`Y=3..h-3`), ore pockets (`BATU_BARA`, `BIJIH_TEMBAGA`, `BIJIH_BESI`, rare `BATU_PUSAKA` below `Y=16` or in volcanic rock), deep lava pockets (`Y=1..4`).
    - Deterministic cross-chunk flora pass iterating `tx in -2..17`, `tz in -2..17`: pure integer spatial hash selects spaced tree/bamboo/rice anchors (minimum 4-block spacing via cell grid or hash threshold + biome check), writing only coordinates falling inside `0..15`:
      - `HUTAN_TROPIS`: Tropical trees (`KAYU_TROPIS` + `DAUN_TROPIS`) inland; Coconut palms (`KAYU_KELAPA` + `DAUN_KELAPA` + hanging `BUAH_KELAPA`) on coastal sand/grass (`SEA_LEVEL + 1..SEA_LEVEL + 6`).
      - `RAWA_BAMBU`: Dense `BAMBU` stalks (height `4..9`) + occasional tropical trees on dry mud/swamp grass.
      - `SAVANA_SAWAH`: Patches of `PADI_LIAR` on `TANAH_SUBUR` near water + wide flat-canopy Acacia trees (`KAYU_AKASIA` + `DAUN_AKASIA`).
      - `GUNUNG_BERAPI`: Sparse volcanic ash patches (`ABU_VULKANIK`), `OBSIDIAN` rim near caldera `LAVA`, exposed `BATU_VULKANIK` cliffs.

- [ ] **Step 1: Write failing `tests/test_biomes_and_flora.gd` and register**
  - `test_all_four_biomes_appear_within_medium_radius`: sample grid across `[-320..320]` step `16`; assert all 4 biome IDs (`0, 1, 2, 3`) occur.
  - `test_biome_height_transition_smooth`: walk 256 adjacent columns along X and Z across biome borders; assert `abs(h(x+1) - h(x)) <= 5`.
  - `test_cross_chunk_tree_seamless_and_order_independent`: find a tree trunk anchored at local `x == 15` (or `x == 0`) across sampled chunks; generate chunk A and neighbor B in both orders `(A, B)` and `(B, A)`; assert neighbor chunk contains non-air canopy leaves adjacent to the trunk and bytes are 100% identical regardless of generation order.
  - `test_ores_and_volcanic_lava_generate`: scan a set of volcano & normal chunks; confirm at least one ore (`BATU_BARA`/`BIJIH_TEMBAGA`/`BIJIH_BESI`) and `LAVA` exist while `Y=0` remains `BATU_DASAR`.

- [ ] **Step 2: Run tests to verify failure**
  - Expected: FAIL (`BiomeRegistry` undefined).

- [ ] **Step 3: Implement `scripts/world/biome_registry.gd` and update `scripts/world/world_gen.gd`**
  - Keep all noise objects configured in `_init()` only and all helper tables thread-local/scalar.

- [ ] **Step 4: Run full Godot test suite (including `test_multithread_worker_pool_meshing`)**
  - Expected: ALL tests PASS, exit code `0`, 0 errors.

- [ ] **Step 5: Commit**
  - `git add scripts/world/biome_registry.gd scripts/world/world_gen.gd tests/test_biomes_and_flora.gd tests/run_tests.gd`
  - `git commit -m "feat(m2): add 4 blended Nusantara biomes, ores, volcano caldera, and cross-chunk flora"`

---

### Task 3: ChunkMesher X-Cross Quads, Emissive Lava Surface & Cross-Plant Raycast

**Files:**
- Modify: `scripts/core/voxel_math.gd` (`raycast_dda` targets `is_targetable`)
- Modify: `scripts/world/chunk_mesher.gd` (add X-cross quads to `cutout` + 4th `emissive` surface for `LAVA`)
- Modify: `scripts/world/chunk_manager.gd` (`@export var emissive_material: Material`, upload `emissive`, expose `get_biome_at_world(wpos: Vector3) -> int`)
- Modify: `scripts/main.gd` (create glowing `emissive_material` for `LAVA`)
- Modify: `tests/test_chunk_mesher.gd` & `tests/test_voxel_math.gd`

**Interfaces:**
- Produces `ChunkMesher.build_mesh_data(...) -> Dictionary` with keys `{opaque, cutout, translucent, emissive, collision_faces}`:
  - Cross plants (`BAMBU`, `PADI_LIAR`): emit 2 diagonal vertical quads (`(0.15,0,0.15)-(0.85,1,0.85)` and `(0.15,0,0.85)-(0.85,1,0.15)`) into `cutout` (8 verts, 12 indices, 0 collision faces).
  - Emissive liquids (`LAVA`): emit to `emissive` surface (same culling/top-lowering rules as `AIR`, 0 collision faces).
- Produces `ChunkManager.get_biome_at_world(world_pos: Vector3) -> int`.

- [ ] **Step 1: Add failing tests**
  - In `tests/test_chunk_mesher.gd`:
    - `test_cross_plant_targetable_without_collision`: 1 `BAMBU` block emits `8` verts & `12` indices into `cutout`, `0` into `opaque`/`translucent`/`emissive`, `0` collision faces; `VoxelMath.raycast_dda` hits `BAMBU` and returns its block pos & normal.
    - `test_lava_emits_to_emissive_surface_no_collision`: 1 `LAVA` block emits `24` verts into `emissive`, `0` into `opaque`/`translucent`, `0` collision faces, lowered top `y + 0.875`.

- [ ] **Step 2: Run tests to verify failure**
  - Expected: FAIL (`emissive` missing, `BAMBU` emits cube instead of 8-vert X-cross).

- [ ] **Step 3: Implement changes in `voxel_math.gd`, `chunk_mesher.gd`, `chunk_manager.gd`, and `main.gd`**
  - Keep `chunk_mesher.gd` 100% thread-local (zero shared `const Array`/`Dictionary`).
  - `emissive_material`: `StandardMaterial3D` with `albedo_texture = atlas`, `emission_enabled = true`, `emission = Color(1.0, 0.36, 0.08)`, `emission_energy_multiplier = 1.6`, `cull_mode = CULL_DISABLED`, `texture_filter = NEAREST`.

- [ ] **Step 4: Run full Godot test suite**
  - Expected: ALL tests PASS, exit code `0`.

- [ ] **Step 5: Commit**
  - `git add scripts/core/voxel_math.gd scripts/world/chunk_mesher.gd scripts/world/chunk_manager.gd scripts/main.gd tests/test_chunk_mesher.gd tests/test_voxel_math.gd`
  - `git commit -m "feat(m2): add X-cross plant meshing, emissive lava surface, and cross-plant raycast"`

---

### Task 4: BlockPhysics (Cascading Tree/Bamboo Felling & Falling Loose Blocks)

**Files:**
- Create: `scripts/world/block_physics.gd`
- Create: `tests/test_block_physics.gd`
- Modify: `tests/run_tests.gd` (register `test_block_physics.gd`)

**Interfaces:**
- Consumes: `BlockRegistry`, `VoxelMath`, `ChunkManager`
- Produces `BlockPhysics` (`class_name BlockPhysics`, extends `Node`):
  - Signal: `signal blocks_harvested(block_id: int, count: int)`
  - `@export var chunk_manager: Node3D`
  - `const MAX_TREE_LOGS: int = 48`
  - `const FELL_INTERVAL: float = 0.06`, `const FELL_PER_TICK: int = 5`
  - `const FALL_INTERVAL: float = 0.08`, `const FALL_STEPS_PER_TICK: int = 8`
  - `func on_block_broken(wpos: Vector3i, broken_id: int) -> void`:
    - If `BlockRegistry.is_natural_log(broken_id)`: runs BFS upward (`y >= wpos.y`) over connected logs of the same family (capped at `MAX_TREE_LOGS`), then collects nearby `is_tree_foliage` blocks within Manhattan/Chebyshev radius `2` of felled logs (skipping any leaf adjacent to an unrelated remaining log), sorts bottom-to-top by `y`, and appends to `_felling_queue` (deduplicated via `_felling_set`).
    - If `broken_id == BlockRegistry.BAMBU`: scans upward `(wpos.x, wpos.y + k, wpos.z)` while `== BAMBU` and appends to `_felling_queue`.
    - Enqueues `(wpos.x, wpos.y + 1, wpos.z)` into `_falling_queue` if `is_falling_block`.
  - `func on_block_placed(wpos: Vector3i, placed_id: int) -> void`:
    - If `is_falling_block(placed_id)`, enqueues `wpos` into `_falling_queue`.
  - `func step_felling_tick() -> int` (pops up to `FELL_PER_TICK` queued positions, clears them to `UDARA`, emits aggregated `blocks_harvested`, returns count felled — called by `_process` on timer and directly testable).
  - `func step_falling_tick() -> int` (processes up to `FALL_STEPS_PER_TICK` falling blocks: if block below is `UDARA` or `AIR` and `y > 1`, swaps down 1 voxel, re-enqueues new pos AND checks `(x, y + 1, z)` above so entire sand column cascades; returns moves performed).
  - `func get_pending_count() -> int`

- [ ] **Step 1: Write failing `tests/test_block_physics.gd` and register**
  - `test_tree_felling_cascades_logs_leaves_and_coconuts`: build a small 4-log palm + leaves + coconut on chunk `(0,0)`, break bottom log `(5, 35, 5)`, call `on_block_broken`, pump `step_felling_tick()` until empty; assert all logs, leaves, and coconuts are `UDARA` and `blocks_harvested` summed exact totals.
  - `test_tree_felling_ignores_planks_and_respects_cap`: place `PAPAN_KAYU` touching logs -> planks remain intact; build a 60-log chain -> no more than `MAX_TREE_LOGS` (48) logs felled.
  - `test_bamboo_collapse_upward_only`: stack 5 `BAMBU` vertically (`y=30..34`), break `y=31` -> `y=32..34` collapse while `y=30` stays intact.
  - `test_falling_block_settles_through_water_and_stops_on_solid`: place `PASIR` at `(5, 36, 5)` and `ABU_VULKANIK` at `(5, 37, 5)` above `UDARA` and `AIR` over solid `BATU` at `y=32`; pump `step_falling_tick()` until settled; assert `PASIR` rests at `y=33`, `ABU_VULKANIK` at `y=34`, and `BATU_DASAR` at `y=0` is untouched.

- [ ] **Step 2: Run tests to verify failure**
  - Expected: FAIL (`BlockPhysics` undefined).

- [ ] **Step 3: Implement `scripts/world/block_physics.gd`**

- [ ] **Step 4: Run full Godot test suite**
  - Expected: ALL tests PASS, exit code `0`.

- [ ] **Step 5: Commit**
  - `git add scripts/world/block_physics.gd tests/test_block_physics.gd tests/run_tests.gd`
  - `git commit -m "feat(m2): add BlockPhysics for cascading tree/bamboo felling and loose-block gravity"`

---

### Task 5: Lightweight Stacking Inventory & F4 Creative Mode Toggle

**Files:**
- Create: `scripts/player/inventory.gd`
- Create: `tests/test_inventory.gd`
- Modify: `scripts/player/voxel_interactor.gd` (connect to `Inventory` & `BlockPhysics`)
- Modify: `tests/run_tests.gd` (register `test_inventory.gd`)
- Modify: `project.godot` (add actions: `toggle_inventory` `E` & `Tab`, `toggle_creative` `F4`)

**Interfaces:**
- Produces `Inventory` (`class_name Inventory`, extends `Node`):
  - Signals: `inventory_changed()`, `item_added(block_id: int, count: int)`, `creative_toggled(enabled: bool)`
  - Constants: `HOTBAR_SIZE = 8`, `TOTAL_SLOTS = 32`, `MAX_STACK = 64`
  - `var creative_mode: bool = false`
  - `func get_slot(index: int) -> Dictionary` (`{"block_id": int, "count": int}`, empty is `{"block_id": 0, "count": 0}`)
  - `func add_item(block_id: int, count: int = 1) -> int` (stacks into existing matching slots first, then empty hotbar/bag slots; emits `item_added` and `inventory_changed`; returns leftover count if full)
  - `func consume_slot(index: int, count: int = 1) -> bool` (in `creative_mode`, returns true if slot has non-empty `block_id` without decrementing; in survival, decrements and clears slot at 0)
  - `func swap_slots(a: int, b: int) -> void`
  - `func set_slot_creative(index: int, block_id: int) -> void` (sets slot in `creative_mode` for catalog pick)
  - `func toggle_creative() -> void`
  - Starter survival kit on `_ready()` (or `reset_starter_items()`): small starter hotbar? No — start clean or give 8 `PAPAN_KAYU`? Even better: start with empty survival slots (`0` items) so breaking ground/trees immediately populates hotbar slots `1..8` and shows `+N` toast, while pressing `F4` opens instant Creative access to all 29 blocks!

- [ ] **Step 1: Add input actions to `project.godot` and write failing `tests/test_inventory.gd`**
  - `test_add_stacks_up_to_64_and_spills_to_next_slot`: add `50` `BATU` then `30` `BATU` -> slot 0 has `64`, slot 1 has `16`.
  - `test_consume_decrements_and_clears_slot`: add `2` `PASIR`, consume `1` -> count `1`; consume `1` -> slot empty (`block_id == 0, count == 0`); extra consume returns `false`.
  - `test_creative_mode_does_not_decrement_stock`: set `creative_mode = true`, put `BATU` in slot 0, `consume_slot(0, 1)` returns `true` and count stays unchanged.
  - `test_swap_slots_exchanges_contents`: swap slot 0 and slot 8 -> contents swapped cleanly.

- [ ] **Step 2: Run tests to verify failure**
  - Expected: FAIL (`Inventory` undefined).

- [ ] **Step 3: Implement `scripts/player/inventory.gd` and integrate with `scripts/player/voxel_interactor.gd`**
  - `VoxelInteractor`:
    - Exports `inventory: Node` and `block_physics: Node`.
    - `_try_break()`: removes block, adds `1` to `inventory` (if assigned), calls `block_physics.on_block_broken(pos, bid)`.
    - `_try_place()`: reads `inventory.get_slot(_selected_slot)` (fallback to M1 hotbar if `inventory == null`), verifies non-empty + `inventory.consume_slot(_selected_slot, 1)` only AFTER placement succeeds, calls `block_physics.on_block_placed(place_pos, bid)`.
    - Hotbar slot selection (`1..8` & wheel) emits `slot_changed(slot_idx, current_slot_block_id)`.

- [ ] **Step 4: Run full Godot test suite**
  - Expected: ALL tests PASS, exit code `0`.

- [ ] **Step 5: Commit**
  - `git add project.godot scripts/player/inventory.gd scripts/player/voxel_interactor.gd tests/test_inventory.gd tests/run_tests.gd`
  - `git commit -m "feat(m2): add 32-slot stacking Inventory, F4 creative toggle, and interactor integration"`

---

### Task 6: Lava Pushback/Warning, Aggregated Toasts, Bag UI (`E`/`Tab`) & Biome F3 HUD

**Files:**
- Modify: `scripts/player/player_controller.gd` (lava detection, slow + pushback impulse, `lava_contact` signal, block movement/look while Bag UI open)
- Modify: `scripts/player/hud_controller.gd` (stack counts, `[F4: Mode Kreatif]` badge, aggregated `+N` toast feed, `E`/`Tab` Bag & Creative catalog panel, lava warning banner, F3 active Biome name)
- Modify: `scenes/main.tscn` (add `BlockPhysics` & `Inventory` nodes and wire all `node_paths`)
- Modify: `scripts/main.gd` (wire `BlockPhysics.blocks_harvested` -> `Inventory.add_item`, wire `emissive_material`)
- Modify: `tests/test_player_controller.gd` (add lava pushback helper test)

**Interfaces:**
- Produces on `PlayerController`:
  - `signal lava_contact_changed(in_lava: bool)`
  - `static func compute_lava_pushback(in_lava: bool) -> float` (returns `5.5` when touching lava so player bounces upward out of lava pools cleanly)
  - `var ui_open: bool = false` (set by HUD when Bag opens; pauses mouse look & releases cursor cleanly)

- [ ] **Step 1: Add failing `test_lava_pushback_impulse` to `tests/test_player_controller.gd`**
  - Assert `compute_lava_pushback(true) >= 5.0` and `compute_lava_pushback(false) == 0.0`.

- [ ] **Step 2: Run tests to verify failure**
  - Expected: FAIL (`compute_lava_pushback` missing).

- [ ] **Step 3: Implement lava response in `player_controller.gd`, Bag/Toast/Biome/Lava UI in `hud_controller.gd`, and wire `main.tscn` + `main.gd`**
  - Toast aggregation: if an active toast for `block_id` already exists (within 2.2s window), increment its count and reset its timer (`+14 Kayu Tropis`) instead of flooding the screen!
  - Bag panel (`E` / `Tab`): 32 clickable slot buttons (hotbar row highlighted on bottom, 3×8 bag grid above); click slot A then slot B to swap; when `F4` Creative Mode is active, display a compact grid of `BlockRegistry.all_placeable_blocks()` where clicking any Nusantara block places it into the active hotbar slot!
  - `F3` Debug adds line: `Bioma: <BiomeRegistry.get_biome_name_id(...)>`.

- [ ] **Step 4: Run full verification suite + 300-frame headless `main.tscn` stress test + inspect `godot.log`**
  - Run:
    1. `python tools/generate_atlas.py --self-check`
    2. `& $godot --headless --path . --script res://tests/run_tests.gd`
    3. `& $godot --headless --path . --import`
    4. `& $godot --headless --path . --quit-after 300`
    5. Verify `godot.log` has **0 `SCRIPT ERROR` / 0 `ERROR:`**.

- [ ] **Step 5: Commit**
  - `git add scripts/main.gd scripts/player/player_controller.gd scripts/player/hud_controller.gd scenes/main.tscn tests/test_player_controller.gd assets/textures/atlas_padded.png.import`
  - `git commit -m "feat(m2): add lava pushback/warning, bag & creative catalog UI, aggregated toasts, and biome HUD"`

---

### Task 7: Final Whole-Branch Review & M2 Playtest Gate

- [ ] **Step 1: Dispatch fresh `pro` reviewer on `main..HEAD` with M2 Review Focus & Rulings**
- [ ] **Step 2: Fix any Critical/Important findings via RED→GREEN TDD in ONE pass and re-verify full suite + 300-frame smoke + `godot.log`**
- [ ] **Step 3: Interactive playtest checklist on Intel UHD Graphics**
  - Walk across all 4 Nusantara biomes (`F3` confirms biome names & smooth transitions, stable FPS).
  - Chop a tropical tree, coconut palm, and bamboo stalk -> watch cascading pop + aggregated `+N` toast + items appear in hotbar/bag (`E`).
  - Dig under coastal `PASIR` or volcanic `ABU_VULKANIK` -> watch smooth gravity cascade settling on solid ground.
  - Press `F4` (Creative Mode) + `E` -> test placing `LAVA`, `BAMBU`, `PADI_LIAR`, `BUAH_KELAPA`, `BATU_PUSAKA` and verify glowing lava warning/pushback.
