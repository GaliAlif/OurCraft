# OurCraft M1 (Voxel Foundation) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a playable, infinite-chunk voxel foundation in Godot 4.4.1 (GDScript) with padded 16×16 procedural textures, vertex AO, async chunk streaming, analytic DDA block break/place, first-person movement, and warm tropical lighting.

**Architecture:** Pure data/math scripts (`VoxelMath`, `ChunkData`, `WorldGen`, `ChunkMesher`) stay free of scene-tree mutations so generation and meshing run safely on `WorkerThreadPool`. `ChunkManager` coordinates circular chunk streaming, neighbor edge slices, a 2-chunk/frame `ArrayMesh` upload budget, radius-limited collision meshes (`<= 2` chunks), and sparse delta edits. `PlayerController` and `VoxelInteractor` drive first-person movement and DDA raycast editing against `ChunkManager`.

**Tech Stack:** Godot `4.4.1.stable.official.49a5bc7b6` (`C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe`), GDScript, `gl_compatibility` renderer, Python `3.13.5` + Pillow `12.2.0` (atlas generation), headless `SceneTree` test runner (`tests/run_tests.gd`), Git.

**Spec:** [2026-12-27-ourcraft-v1-design.md](file:///c:/Users/LENOVO/Documents/antigravity/OurCraft/docs/superpowers/specs/2026-12-27-ourcraft-v1-design.md) (M2–M4 will each get a focused follow-up plan after M1 playtest measures real FPS on Intel UHD Graphics.)

## Global Constraints

- Engine binary: `C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe` (headless checks) and `Godot_v4.4.1-stable_win64.exe` (interactive playtest).
- Renderer: `gl_compatibility` (GPU target: Intel(R) UHD Graphics).
- Chunk dimensions: `16 × 80 × 16` (`CHUNK_W = 16`, `CHUNK_H = 80`, `CHUNK_D = 16`), `SEA_LEVEL = 22`, packed array index `x + z * 16 + y * 256` (20,480 bytes/chunk).
- Render distance default: circular `render_distance = 5` (configurable `3..8`), physics collision only for chunks with `dx*dx + dz*dz <= 4`, main-thread mesh upload cap `2` chunks/frame.
- Empty space block ID is `UDARA = 0`; water is `AIR = 6`. Never name empty space `AIR`.
- UI copy and block names are in Bahasa Indonesia.
- Atlas format: `assets/textures/atlas_padded.png` with `8×8` tile grid, `18×18` slot size (`16×16` inner art + `1px` extruded border padding -> `144×144` px total).
- Zero external Godot addons (no GUT plugin); tests run via `tests/run_tests.gd`.

## Review Focus

1. **Negative world coordinates (`-1..-16`):** naive integer division rounds toward zero (`-1 / 16 == 0`), mirroring chunks around origin -> pinned by `test_negative_world_to_chunk_and_local` in Task 1.
2. **Cross-chunk boundary edits (`x=0`, `x=15`, `z=0`, `z=15`):** breaking/placing a block at a chunk edge leaves an X-ray hole unless the neighbor chunk remeshes -> pinned by `test_border_edit_marks_neighbor_dirty` in Task 6.
3. **Atlas bleeding & anisotropic AO shading:** UV edge sampling pulls neighboring tile pixels, or unflipped quad diagonals crease shadows -> pinned by `tools/generate_atlas.py --self-check` in Task 2 and `test_ao_diagonal_flip` in Task 5.
4. **Spawning before ground collision exists:** player drops into void on frame 1 while chunk `(0,0)` loads async -> pinned by `test_spawn_chunk_solid_before_play` in Task 6.
5. **Self-trapping block placement:** placing a solid block overlapping the player capsule traps the player inside terrain -> pinned by `test_place_rejects_player_overlap` in Task 7.

---

### Task 1: Project Scaffold, BlockRegistry, VoxelMath & Headless Test Runner

**Files:**
- Create: `.gitignore`
- Create: `project.godot`
- Create: `scripts/core/block_registry.gd`
- Create: `scripts/core/voxel_math.gd`
- Create: `tests/run_tests.gd`
- Create: `tests/test_voxel_math.gd`

**Interfaces:**
- Produces `BlockRegistry` (`class_name BlockRegistry`):
  - Constants: `UDARA = 0`, `BATU_DASAR = 1`, `BATU = 2`, `TANAH = 3`, `RUMPUT = 4`, `PASIR = 5`, `AIR = 6`, `KAYU_TROPIS = 7`, `DAUN_TROPIS = 8`, `PAPAN_KAYU = 9`
  - Atlas constants: `GRID_COLS = 8`, `TILE_INNER = 16`, `TILE_PAD = 1`, `SLOT_SIZE = 18`, `ATLAS_PX = 144`
  - `static func get_name_id(block_id: int) -> String`
  - `static func is_solid(block_id: int) -> bool` (false for `UDARA`, `AIR`)
  - `static func is_opaque(block_id: int) -> bool` (false for `UDARA`, `AIR`, `DAUN_TROPIS`)
  - `static func is_translucent(block_id: int) -> bool` (true for `AIR`, `DAUN_TROPIS`)
  - `static func is_breakable(block_id: int) -> bool` (false for `UDARA`, `BATU_DASAR`, `AIR`)
  - `static func get_face_tile(block_id: int, face_dir: Vector3i) -> int` (`face_dir` in `UP/DOWN/LEFT/RIGHT/FORWARD/BACK`)
  - `static func tile_uv_rect(tile_idx: int) -> Rect2` (returns UV rect pointing strictly to inner `16×16` pixels inside the `18×18` padded slot)
  - `static func hotbar_blocks() -> Array[int]` (`[BATU, TANAH, RUMPUT, PASIR, KAYU_TROPIS, DAUN_TROPIS, PAPAN_KAYU, AIR]`)
- Produces `VoxelMath` (`class_name VoxelMath`):
  - Constants: `CHUNK_W = 16`, `CHUNK_H = 80`, `CHUNK_D = 16`, `CHUNK_AREA = 256`, `CHUNK_VOLUME = 20480`, `SEA_LEVEL = 22`
  - `static func world_to_chunk(wx: int, wz: int) -> Vector2i` (`floori(float(wx) / 16.0)`)
  - `static func world_to_local(wx: int, wy: int, wz: int) -> Vector3i` (`posmod(wx, 16), wy, posmod(wz, 16)`)
  - `static func local_to_index(lx: int, ly: int, lz: int) -> int` (`lx + lz * 16 + ly * 256`)
  - `static func index_to_local(idx: int) -> Vector3i`
  - `static func in_local_bounds(lx: int, ly: int, lz: int) -> bool`
  - `static func raycast_dda(origin: Vector3, direction: Vector3, max_dist: float, get_block: Callable) -> Dictionary` (returns `{hit: bool, block: Vector3i, normal: Vector3i, block_id: int}`; treats any `block_id != UDARA` as hit candidate except caller filter; stops at `AIR` only if specified — default hits any `is_solid` block so player targets ground under water? Wait: make `hit_liquid: bool = false` optional parameter!)

- [ ] **Step 1: Initialize git repo and create `.gitignore` + `project.godot`**
  - `.gitignore` ignores `.godot/`, `*.tmp`, `*.import` cache? (Keep `*.import` ignored only if generated; ignoring `.godot/` and `user_test/` is safe in Godot 4.)
  - `project.godot`: `config_version=5`, `application/config/name="OurCraft"`, `run/main_scene="res://scenes/main.tscn"`, `rendering/renderer/rendering_method="gl_compatibility"`, `rendering/textures/canvas_textures/default_texture_filter=0`, input actions (`move_forward` W, `move_back` S, `move_left` A, `move_right` D, `jump` Space, `sprint` Shift, `pause` Escape, `toggle_debug` F3, `break_block` LMB, `place_block` RMB, `slot_1..slot_8` keys 1–8).

- [ ] **Step 2: Write `tests/run_tests.gd` and failing `tests/test_voxel_math.gd`**
  - `tests/run_tests.gd` extends `SceneTree`, discovers and invokes every `test_*` method on registered test scripts, prints `PASS <name>` / `FAIL <name>: <msg>`, exits `0` when all pass or `1` if any fail.
  - `tests/test_voxel_math.gd` tests:
    - `test_negative_world_to_chunk_and_local`: `(-1, 5, -17)` -> chunk `(-1, -2)`, local `(15, 5, 15)`.
    - `test_index_round_trip`: `(0,0,0) -> 0`, `(15,79,15) -> 20479`, and `index_to_local(local_to_index(7, 42, 11)) == Vector3i(7, 42, 11)`.
    - `test_raycast_dda_hits_solid_and_returns_normal`: ray from `(0.5, 10.5, 0.5)` dir `(1,0,0)` hits solid block at `(3,10,0)` with normal `(-1,0,0)`.
    - `test_raycast_dda_misses_beyond_max_dist`: target at distance `8` with `max_dist = 6.0` returns `hit == false`.
    - `test_raycast_dda_ignores_water_by_default`: water block at `(2,10,0)` is skipped, solid block behind at `(4,10,0)` is hit.
    - `test_block_registry_udara_vs_air`: `UDARA == 0`, `AIR == 6`, `not is_solid(UDARA)`, `not is_solid(AIR)`, `is_translucent(AIR)`, `not is_breakable(BATU_DASAR)`.
    - `test_tile_uv_rect_inside_padded_slot`: tile `0` UV starts at `1.0/144.0` and ends at `17.0/144.0`.

- [ ] **Step 3: Run tests to verify failure**
  - Run: `& "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft --script res://tests/run_tests.gd`
  - Expected: FAIL (missing `BlockRegistry` / `VoxelMath` classes).

- [ ] **Step 4: Implement `scripts/core/block_registry.gd` and `scripts/core/voxel_math.gd`**
  - Implement exact constants and static signatures from Interfaces above.
  - Floor division for negative coords uses `floori(float(wx) / float(CHUNK_W))` and `posmod(wx, CHUNK_W)`.
  - DDA raycast uses classic Amanatides & Woo stepping (`tMaxX/Y/Z`, `tDeltaX/Y/Z`, step sign, tracking last entered face normal).

- [ ] **Step 5: Run tests to verify pass**
  - Run the exact Step 3 command.
  - Expected: all 7 tests `PASS`, exit code `0`.

- [ ] **Step 6: Commit**
  - `git add .gitignore project.godot scripts/core/block_registry.gd scripts/core/voxel_math.gd tests/run_tests.gd tests/test_voxel_math.gd`
  - `git commit -m "feat(m1): scaffold Godot project, BlockRegistry, VoxelMath, and test runner"`

---

### Task 2: Padded 16×16 Procedural Texture Atlas

**Files:**
- Create: `tools/generate_atlas.py`
- Output: `assets/textures/atlas_padded.png` (generated)

**Interfaces:**
- Produces tile indices consumed verbatim by `BlockRegistry.get_face_tile()`:
  - `0`: `batu_dasar` (dark mottled charcoal)
  - `1`: `batu` (warm grey stone)
  - `2`: `tanah` (rich tropical brown soil)
  - `3`: `rumput_atas` (vibrant tropical green grass top)
  - `4`: `rumput_samping` (dirt with grass overhang fringe)
  - `5`: `pasir` (warm coastal sand)
  - `6`: `air` (translucent turquoise-blue water, alpha `175`)
  - `7`: `kayu_tropis_samping` (bark vertical grain)
  - `8`: `kayu_tropis_atas` (wood rings)
  - `9`: `daun_tropis` (pixel leaf cluster with cutout alpha holes)
  - `10`: `papan_kayu` (horizontal planks with seam lines)

- [ ] **Step 1: Write `tools/generate_atlas.py` with deterministic seeded pixel art + 1px border extrusion + `--self-check`**
  - Output image size: `144×144` RGBA PNG (`8×8` slots of `18×18`, inner `16×16`).
  - Extrude top/bottom/left/right edges and 4 corners into the 1px padding ring of every slot.
  - `--self-check` asserts: image is `(144, 144)` RGBA, slots `0..10` non-empty, opaque tiles (`0..5, 7..8, 10`) have `alpha == 255` across inner 16×16, border pixel at `(slot_x, slot_y+1+i)` equals inner pixel `(slot_x+1, slot_y+1+i)` for all 4 sides & 4 corners on slots `0..10`.

- [ ] **Step 2: Run generator & self-check**
  - Run: `python c:\Users\LENOVO\Documents\antigravity\OurCraft\tools\generate_atlas.py --self-check`
  - Expected: prints `OK: atlas_padded.png (144x144, 11 tiles verified)` and exit code `0`.

- [ ] **Step 3: Visually inspect generated atlas**
  - Call `read_file` on `assets/textures/atlas_padded.png` to verify colors, contrast, and zero broken tiles.

- [ ] **Step 4: Commit**
  - `git add tools/generate_atlas.py assets/textures/atlas_padded.png`
  - `git commit -m "feat(m1): add padded 16x16 procedural atlas generator"`

---

### Task 3: ChunkData Storage & Edge Slice Snapshot

**Files:**
- Create: `scripts/world/chunk_data.gd`
- Create: `tests/test_chunk_data.gd`
- Modify: `tests/run_tests.gd` (register `test_chunk_data.gd`)

**Interfaces:**
- Consumes: `VoxelMath`, `BlockRegistry`
- Produces `ChunkData` (`class_name ChunkData`, extends `RefCounted`):
  - Properties: `var coord: Vector2i`, `var blocks: PackedByteArray` (length `20480`), `var max_non_air_y: int` (`-1` when empty)
  - `func _init(p_coord: Vector2i = Vector2i.ZERO)`
  - `func get_block(lx: int, ly: int, lz: int) -> int` (returns `BlockRegistry.UDARA` if out of bounds)
  - `func set_block(lx: int, ly: int, lz: int, block_id: int) -> void` (ignores out of bounds; updates `max_non_air_y`, recomputing downward only if clearing current top row)
  - `func apply_deltas(deltas: Dictionary) -> void` (`deltas` maps `int` packed index or numeric string -> `int` block_id)
  - `func extract_edge_slice(dir: Vector2i) -> PackedByteArray` (`dir` in `(-1,0), (1,0), (0,-1), (0,1)`; length `16 * 80 = 1280`, indexed `along + ly * 16` where `along` is `lz` for X faces and `lx` for Z faces)
  - `func is_empty() -> bool` (`max_non_air_y < 0`)

- [ ] **Step 1: Write failing `tests/test_chunk_data.gd` and register in `tests/run_tests.gd`**
  - Assertions:
    - `test_empty_chunk_bounds`: new chunk `is_empty() == true`, `get_block(-1,0,0) == UDARA`, `get_block(0,80,0) == UDARA`.
    - `test_set_and_clear_updates_max_y`: setting `(3, 50, 4)` sets `max_non_air_y == 50`; setting `(3, 12, 4)` keeps `50`; clearing `(3, 50, 4)` drops `max_non_air_y == 12`; clearing `(3, 12, 4)` returns `-1`.
    - `test_edge_slice_indexing`: setting `(15, 10, 7)` to `BATU` appears at `extract_edge_slice(Vector2i(1, 0))[7 + 10 * 16] == BATU`.
    - `test_apply_deltas_accepts_int_and_string_keys`: applies both `{idx: PASIR}` and `{str(idx2): BATU}`.

- [ ] **Step 2: Run tests to verify failure**
  - Expected: FAIL (`ChunkData` undefined).

- [ ] **Step 3: Implement `scripts/world/chunk_data.gd`**
  - Resize `blocks` to `VoxelMath.CHUNK_VOLUME`, zero-filled.

- [ ] **Step 4: Run tests to verify pass**
  - Expected: all tests in `test_voxel_math.gd` and `test_chunk_data.gd` PASS, exit code `0`.

- [ ] **Step 5: Commit**
  - `git add scripts/world/chunk_data.gd tests/test_chunk_data.gd tests/run_tests.gd`
  - `git commit -m "feat(m1): add ChunkData packed storage and edge slice snapshots"`

---

### Task 4: Deterministic WorldGen (M1 Baseline Terrain)

**Files:**
- Create: `scripts/world/world_gen.gd`
- Create: `tests/test_world_gen.gd`
- Modify: `tests/run_tests.gd` (register `test_world_gen.gd`)

**Interfaces:**
- Consumes: `VoxelMath`, `BlockRegistry`, `ChunkData`
- Produces `WorldGen` (`class_name WorldGen`, extends `RefCounted`):
  - `func _init(p_seed: int = 1337)` (creates thread-safe `FastNoiseLite` instances for height + detail + caves)
  - `func get_surface_height(wx: int, wz: int) -> int` (returns integer height clamped to `8..58`, deterministic across chunks)
  - `func generate_chunk(coord: Vector2i, deltas: Dictionary = {}) -> ChunkData`
    - Computes `16×16` heightmap (256 samples, NOT 20,480).
    - Layering: `y == 0` is `BATU_DASAR`; `y <= h - 4` is `BATU`; `h - 3..h - 1` is `TANAH` (or `PASIR` when `h <= SEA_LEVEL + 2`); `y == h` is `RUMPUT` if `h > SEA_LEVEL + 2` else `PASIR`; `h < y <= SEA_LEVEL` is `AIR` (water).
    - 3D cave noise sampled ONLY for `y > 2 and y < h - 3` (replaces `BATU` with `UDARA` when threshold crossed).
    - Calls `chunk.apply_deltas(deltas)` if non-empty.

- [ ] **Step 1: Write failing `tests/test_world_gen.gd` and register**
  - Assertions:
    - `test_same_seed_deterministic`: two `WorldGen.new(42)` produce identical `blocks` bytes for chunk `(0,0)` and `(-2,3)`.
    - `test_different_seed_differs`: seed `42` vs `99` produce non-equal `blocks`.
    - `test_bedrock_floor_intact`: every `(x, 0, z)` in `(0,0)` is `BATU_DASAR` even with cave carving.
    - `test_water_fills_below_sea_level`: find a low column in sampled chunks; confirm `y == SEA_LEVEL` above solid ground is `AIR`.
    - `test_deltas_override_terrain`: passing delta `{local_to_index(4, 30, 4): PAPAN_KAYU}` yields `PAPAN_KAYU` at `(4,30,4)`.

- [ ] **Step 2: Run tests to verify failure**
  - Expected: FAIL (`WorldGen` undefined).

- [ ] **Step 3: Implement `scripts/world/world_gen.gd`**
  - Keep `WorldGen` stateless during `generate_chunk` after `_init` so multiple `WorkerThreadPool` jobs can share one read-only instance safely.

- [ ] **Step 4: Run tests to verify pass**
  - Expected: PASS, exit code `0`.

- [ ] **Step 5: Commit**
  - `git add scripts/world/world_gen.gd tests/test_world_gen.gd tests/run_tests.gd`
  - `git commit -m "feat(m1): add deterministic heightmap and cave WorldGen"`

---

### Task 5: Thread-Safe ChunkMesher (Face Culling, Vertex AO & Quad Flip)

**Files:**
- Create: `scripts/world/chunk_mesher.gd`
- Create: `tests/test_chunk_mesher.gd`
- Modify: `tests/run_tests.gd` (register `test_chunk_mesher.gd`)

**Interfaces:**
- Consumes: `VoxelMath`, `BlockRegistry`, `ChunkData`
- Produces `ChunkMesher` (`class_name ChunkMesher`, extends `RefCounted`):
  - `const AO_CURVE := [0.42, 0.64, 0.82, 1.0]`
  - `static func build_mesh_data(chunk: ChunkData, neighbor_slices: Dictionary = {}) -> Dictionary`
    - `neighbor_slices` keys: `Vector2i(-1, 0)`, `Vector2i(1, 0)`, `Vector2i(0, -1)`, `Vector2i(0, 1)` mapping to `PackedByteArray` length `1280`.
    - Missing neighbor slice: treat out-of-chunk lookups as opaque (`BATU`) so horizon chunk edges do not emit hidden walls (remeshed automatically once neighbor loads).
    - Loops `y` only from `0` to `chunk.max_non_air_y`!
    - Returns `{opaque: Dictionary, translucent: Dictionary, collision_faces: PackedVector3Array}` where each surface dict has `verts: PackedVector3Array`, `normals: PackedVector3Array`, `uvs: PackedVector2Array`, `colors: PackedColorArray`, `indices: PackedInt32Array`.
    - Water (`AIR`) top face lowered to `y + 0.875` when block above is `UDARA`; water & leaves excluded from `collision_faces`.
    - Face emission rules: opaque block emits face toward non-opaque neighbor; translucent block (`AIR`, `DAUN_TROPIS`) emits face only if neighbor differs (or leaves vs leaves if desired — keep simple: `neighbor_id != block_id and not BlockRegistry.is_opaque(neighbor_id)`).
    - Vertex AO per corner counts `side1`, `side2`, `corner` opaque neighbors (`if side1 and side2: ao = 0 else: ao = 3 - (side1 + side2 + corner)`).
    - **Diagonal quad flip:** if `ao0 + ao2 > ao1 + ao3`, emit triangles `[0,1,2, 0,2,3]` else `[1,2,3, 1,3,0]` (respecting outward CCW/CW winding in Godot `FrontFace` — verify normals point outward with `cull_back`!).

- [ ] **Step 1: Write failing `tests/test_chunk_mesher.gd` and register**
  - Assertions:
    - `test_empty_chunk_no_geometry`: empty chunk returns `opaque.verts.size() == 0`, `translucent.verts.size() == 0`, `collision_faces.size() == 0`.
    - `test_single_block_emits_6_faces`: 1 `BATU` at `(5, 10, 5)` -> `24` verts, `36` indices, `collision_faces.size() == 36` (12 tris × 3 verts).
    - `test_adjacent_blocks_cull_shared_face`: 2 adjacent `BATU` -> `40` verts (`10` faces), `60` indices.
    - `test_border_block_uses_neighbor_slice`: `BATU` at `(15, 10, 5)` with empty `+X` neighbor slice emits `+X` face; with solid `+X` neighbor slice culls `+X` face (`20` verts vs `24` verts).
    - `test_missing_neighbor_slice_skips_horizon_wall`: `BATU` at `(15, 10, 5)` with `{}` neighbor dict culls `+X` face (`20` verts).
    - `test_vertex_ao_darkens_occluded_corner`: `BATU` floor at `(5,10,5)` + occluding `BATU` wall at `(6,11,5)` makes the `+Y` face corner nearest `(6,11,5)` darker (`color.r < 1.0`) than opposite corner.
    - `test_ao_diagonal_flip`: verify triangle indices flip between `[0,1,2,0,2,3]` and `[1,2,3,1,3,0]` (normalized to vertex winding) when `ao0 + ao2 <= ao1 + ao3` vs `>`.
    - `test_water_goes_to_translucent_no_collision`: 1 `AIR` block at `(5,10,5)` -> `opaque.verts.size() == 0`, `translucent.verts.size() == 24`, `collision_faces.size() == 0`, top face max Y is `10.875`.
    - `test_face_winding_matches_normal`: for all 6 faces of a single solid block, `(v1 - v0).cross(v2 - v0)` points in the same direction as the vertex normal (Wait: Godot `ArrayMesh` uses CW front-face winding! Assert the exact Godot CW convention so `cull_back` shows outer faces, never inside-out chunks!).

- [ ] **Step 2: Run tests to verify failure**
  - Expected: FAIL (`ChunkMesher` undefined).

- [ ] **Step 3: Implement `scripts/world/chunk_mesher.gd`**
  - Verify winding explicitly against Godot 4's CW front-face culling (`(v1 - v0).cross(v2 - v0).dot(normal) < 0` in right-handed Y-up Godot!).

- [ ] **Step 4: Run tests to verify pass**
  - Expected: all tests PASS, exit code `0`.

- [ ] **Step 5: Commit**
  - `git add scripts/world/chunk_mesher.gd tests/test_chunk_mesher.gd tests/run_tests.gd`
  - `git commit -m "feat(m1): add thread-safe ChunkMesher with culling, vertex AO, and quad flip"`

---

### Task 6: ChunkManager (Async Streaming, Upload Cap & Collision Radius)

**Files:**
- Create: `scripts/world/chunk_manager.gd`
- Create: `tests/test_chunk_manager.gd`
- Modify: `tests/run_tests.gd` (register `test_chunk_manager.gd`)

**Interfaces:**
- Consumes: `VoxelMath`, `BlockRegistry`, `ChunkData`, `WorldGen`, `ChunkMesher`
- Produces `ChunkManager` (`class_name ChunkManager`, extends `Node3D`):
  - Exports: `@export var world_seed: int = 1337`, `@export var render_distance: int = 5` (clamped `3..8`), `@export var collision_radius: int = 2`, `@export var max_uploads_per_frame: int = 2`, `@export var opaque_material: Material`, `@export var translucent_material: Material`
  - `func initialize_spawn() -> Vector3` (synchronously generates & uploads chunk `(0,0)` with collision so spawn ground is solid immediately; returns player spawn point at `(8.5, surface_y + 1.0, 8.5)`, clamped `>= SEA_LEVEL + 1.5`)
  - `func get_block_world(wpos: Vector3i) -> int`
  - `func set_block_world(wpos: Vector3i, block_id: int) -> bool` (records delta in `_deltas`, updates `ChunkData`, marks chunk dirty, and marks affected neighbor chunk dirty when `lx==0`, `lx==15`, `lz==0`, or `lz==15`; returns false if chunk unloaded or `y` out of bounds)
  - `func get_dirty_queue_size() -> int`
  - `func get_loaded_chunk_count() -> int`
  - `func pop_dirty_chunks_for_test() -> Array[Vector2i]` (or expose read-only `has_dirty_chunk(coord: Vector2i) -> bool` for clean test inspection)
  - `func get_delta_snapshot() -> Dictionary` (returns `"cx,cz": {idx_str: block_id}` ready for M4 manual save)
  - Async pipeline: `WorkerThreadPool.add_task(...)` runs `WorldGen.generate_chunk` and `ChunkMesher.build_mesh_data` on cloned neighbor edge slices; pushes results into `_mutex`-guarded `_completed_gen` / `_completed_mesh` arrays; `_process()` uploads at most `max_uploads_per_frame` meshes and frees chunks beyond `dx*dx + dz*dz > (render_distance + 1)^2`.

- [ ] **Step 1: Write failing `tests/test_chunk_manager.gd` and register**
  - Assertions:
    - `test_spawn_chunk_solid_before_play`: `initialize_spawn()` returns position above `SEA_LEVEL`, chunk `(0,0)` is loaded, has a non-null collision shape child, and block directly below spawn feet is solid (unless water spawn adjusted — ensure `initialize_spawn` picks highest dry spot inside chunk `(0,0)` or places safe platform fallback if entire `(0,0)` is ocean? Checking dry spot inside `(0,0)` keeps it clean!).
    - `test_border_edit_marks_neighbor_dirty`: after loading `(0,0)` and `(-1,0)`, `set_block_world(Vector3i(0, 30, 5), PAPAN_KAYU)` marks both `(0,0)` and `(-1,0)` dirty.
    - `test_delta_snapshot_tracks_edits`: editing `(4, 32, 4)` to `PASIR` records `"0,0"` -> `{str(local_to_index(4,32,4)): PASIR}` in `get_delta_snapshot()`.

- [ ] **Step 2: Run tests to verify failure**
  - Expected: FAIL (`ChunkManager` undefined).

- [ ] **Step 3: Implement `scripts/world/chunk_manager.gd`**
  - Track in-flight gen/mesh coords in sets so duplicate worker jobs are never spawned.
  - On `_exit_tree()`, wait/cancel gracefully (track `_shutting_down = true` so completed tasks discard safely).
  - Never mutate `Node3D`, `ArrayMesh`, or `CollisionShape3D` inside worker callbacks.

- [ ] **Step 4: Run tests to verify pass**
  - Expected: all tests PASS, exit code `0`.

- [ ] **Step 5: Commit**
  - `git add scripts/world/chunk_manager.gd tests/test_chunk_manager.gd tests/run_tests.gd`
  - `git commit -m "feat(m1): add async ChunkManager with upload budget and edge remeshing"`

---

### Task 7: PlayerController, DDA VoxelInteractor, Tropical Scene & HUD

**Files:**
- Create: `scripts/player/player_controller.gd`
- Create: `scripts/player/voxel_interactor.gd`
- Create: `scripts/player/hud_controller.gd`
- Create: `scenes/main.tscn`
- Create: `tests/test_voxel_interactor.gd`
- Modify: `tests/run_tests.gd` (register `test_voxel_interactor.gd`)

**Interfaces:**
- Consumes: `VoxelMath`, `BlockRegistry`, `ChunkManager`, `assets/textures/atlas_padded.png`
- Produces:
  - `PlayerController` (`class_name PlayerController`, extends `CharacterBody3D`):
    - Capsule collider `radius = 0.35`, `height = 1.75` (base at `y = 0`, eye `Camera3D` at `y = 1.55`).
    - Speeds: walk `5.2`, sprint `8.2`, jump velocity `7.8`, gravity `20.0`, mouse sensitivity `0.0022`.
    - `Esc` toggles `MOUSE_MODE_CAPTURED` / `MOUSE_MODE_VISIBLE`; void rescue teleports back to spawn if `global_position.y < -15`.
    - Enables physics only after `ChunkManager.initialize_spawn()` completes.
  - `VoxelInteractor` (`class_name VoxelInteractor`, extends `Node3D`):
    - `static func overlaps_player(block_pos: Vector3i, player_feet_pos: Vector3) -> bool` (checks unit cube `[block_pos, block_pos+1]` against player box `±0.35` XZ, `[0.0, 1.75]` Y).
    - `reach = 6.0`, wireframe highlight mesh (`ImmediateMesh` or thin `BoxMesh` outline scaled `1.004`), LMB calls `set_block_world(hit.block, UDARA)` if `is_breakable`, RMB calls `set_block_world(hit.block + hit.normal, selected_block)` if not `overlaps_player`.
    - Hotbar slots `1..8` and mouse wheel select from `BlockRegistry.hotbar_blocks()`.
  - `HudController` (`class_name HudController`, extends `CanvasLayer`):
    - Crosshair centered on screen.
    - Bottom hotbar showing slots `1..8` with Indonesian names from `BlockRegistry.get_name_id()` and active highlight border.
    - Debug overlay (hidden by default, toggled with `F3`): FPS, world XYZ, chunk XZ, loaded chunks, dirty queue.
  - `scenes/main.tscn`:
    - `WorldEnvironment` with procedural tropical sky (`Sky` + `ProceduralSkyMaterial`), warm horizon fog (`fog_mode = depth`, soft sky-tint starting near render distance edge `~60..80m` to hide chunk pop-in).
    - `DirectionalLight3D` warm sunlight (`#fff1d6`, shadow enabled for crisp local depth).
    - `ChunkManager` configured with `opaque_material` (`vertex_color_use_as_albedo = true`, `texture_filter = nearest`, `albedo_texture = atlas_padded.png`) and `translucent_material` (same + `transparency = ALPHA`, `cull_mode = BACK`).
    - `Player` (`PlayerController` + `Camera3D` + `VoxelInteractor`) + `Hud` (`HudController`).

- [ ] **Step 1: Write failing `tests/test_voxel_interactor.gd` and register**
  - Assertions:
    - `test_place_rejects_player_overlap`: player feet at `(5.5, 25.0, 5.5)` -> `overlaps_player((5,25,5), p) == true`, `overlaps_player((5,26,5), p) == true`, `overlaps_player((5,27,5), p) == false`, `overlaps_player((6,25,5), p) == false`.

- [ ] **Step 2: Run tests to verify failure**
  - Expected: FAIL (`VoxelInteractor` undefined).

- [ ] **Step 3: Implement `player_controller.gd`, `voxel_interactor.gd`, `hud_controller.gd`, and `scenes/main.tscn`**

- [ ] **Step 4: Run full headless test suite + scene smoke boot**
  - Run tests: `& "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft --script res://tests/run_tests.gd`
  - Expected: ALL tests `PASS`, exit code `0`.
  - Run import + main scene smoke test: `& "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft --quit-after 30`
  - Expected: exit code `0`, zero `SCRIPT ERROR` / `ERROR:` lines.

- [ ] **Step 5: Commit**
  - `git add scripts/player/ scenes/main.tscn tests/test_voxel_interactor.gd tests/run_tests.gd`
  - `git commit -m "feat(m1): add FPS player, DDA voxel interactor, tropical scene, and HUD"`

- [ ] **Step 6: Interactive playtest gate (before planning M2)**
  - Launch `& "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64.exe" --path c:\Users\LENOVO\Documents\antigravity\OurCraft`
  - Confirm: no void fall on spawn, smooth WASD/Sprint/Space across negative & positive chunk borders, LMB/RMB edit cleanly at chunk seams, no atlas bleeding/flicker, press `F3` and note Intel UHD FPS + frame feel to guide M2 optimization budget.

---

## Self-Review Check (Completed)
- **Spec coverage (M1):** Godot `gl_compatibility` (T1), `atlas_padded.png` 16×16 + 1px border (T2), `ChunkData` `16×80×16` + `max_non_air_y` + slices (T3), deterministic heightmap/caves `WorldGen` (T4), thread-safe culling + AO + quad flip + water surface (T5), async circular streaming + 2/frame upload cap + radius `<=2` collision + delta tracking (T6), FPS player + DDA interactor + warm tropical scene + Indonesian HUD (T7).
- **Review Focus coverage:** all 5 items mapped to explicit automated tests (`T1`, `T2`, `T5`, `T6`, `T7`).
- **M2–M4 staging:** follow-up plans (`m2-nusantara-physics`, `m3-survival-atmosphere`, `m4-crafting-rpg-save-audio`) are intentionally created right after M1 Intel UHD playtest data comes in.
