# OurCraft UI/UX Nusantara & Instant Block Placement Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Eliminate block-placement/break visual and collision delay via synchronous fast-path remeshing plus priority async lanes, and upgrade all in-game UI/UX (HUD, Menu `E`, Pause `Esc`, contextual `[F]` prompt, and held-block pose) to the **Voxel Nusantara Hangat** pixel-art style.

**Architecture:** `ChunkManager.set_block_world(wpos, bid, immediate=false)` adds an opt-in 0-frame synchronous remesh path (origin chunk + touched border neighbors) used only by direct player actions in `VoxelInteractor`, keeping bulk callers (`BlockPhysics`, `initialize_spawn`) batched async with dedicated priority slots. A deterministic Python Pillow script (`tools/generate_ui_assets.py`) produces 15 crisp pixel-art UI PNGs loaded headless-safely by a new `UiTheme` helper, consumed by `HudController` alongside `VoxelInteractor.get_interact_prompt()` and a tighter `HeldItemViewmodel` block pose.

**Tech Stack:** Godot 4.4.1 (GDScript, `gl_compatibility`), Python 3.13 + Pillow 12.2, headless unit test runner (`res://tests/run_tests.gd`).

**Spec:** User `/grill-me` decisions (2026-12-29, Voxel Nusantara Hangat UI/UX) + [2026-12-27-ourcraft-v1-design.md](../specs/2026-12-27-ourcraft-v1-design.md).

## Global Constraints

- Engine: Godot `4.4.1` (`C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe`), renderer `gl_compatibility`, target viewport `1152x648` on Intel(R) UHD Graphics.
- No external fonts or new runtime dependencies; use Godot's built-in crisp default font and `TEXTURE_FILTER_NEAREST` on all pixel-art textures.
- Bahasa Indonesia copy throughout (`UDARA = 0`, `AIR = 6`, phase names from `DayNightCycle`: `"Malam"`, `"Fajar"`, `"Pagi"`, `"Siang"`, `"Senja"`, weather `"Hujan Tropis"` / `"Cerah"`).
- `WorkerThreadPool` safety: `UiTheme` static caches are strictly main-thread only; never access static caches from worker threads.
- Headless `--script` safety: use `const _X := preload("res://...")`, load PNGs via `Image.load(ProjectSettings.globalize_path(res_path))` before `ResourceLoader` fallback, and use `Engine.get_main_loop() as SceneTree`.
- Preserve existing test contracts:
  - `test_inventory.gd`: `hud._bag_buttons.size() == 32`, all `focus_mode == Control.FOCUS_NONE`, `hud._stats_panel.offset_bottom <= -90.0`, `hud._hint_label.offset_top >= 44.0`, `hud._warning_banner.offset_top >= hint_top + 22.0`.
  - `test_hud_m4.gd`: `324.0 + hud.get_bag_panel_offset_bottom_for_test() < 556.0`, `labels_clip_overflow_for_test() == true`, `has_hotbar_and_craft_icons_for_test() == true`.
  - `test_held_item_viewmodel.gd`: camera-space viewmodel mesh Z stays strictly inside `(-0.35, -0.052)` during idle and swing.
  - `test_chunk_manager.gd`: default `cm.set_block_world(wpos, bid)` (2 args) still marks chunk + touched border neighbor dirty without forcing immediate remesh.
- Never touch untracked `Cargo.lock`; do not merge to `main` without explicit user approval.
- Shell: Windows PowerShell 5.1 (use `;` and check `$LASTEXITCODE`, never `&&`/`||`).

## Review Focus

1. **Border block placement (`x=0/15`, `z=0/15`)**: `set_block_world(wpos, bid, true)` must synchronously remesh both the origin chunk and any loaded neighbor touching that border so no temporary hole or missing face appears. *(Pinned in Task 1)*
2. **Async streaming saturation & bulk callers**: `BlockPhysics` / `initialize_spawn` calling 2-arg `set_block_world()` must stay async-batched (no 27× sync remesh stutter), and `_priority_dirty` edits must not stall behind `max_inflight_mesh = 4` or `max_uploads_per_frame = 2`. *(Pinned in Task 1)*
3. **Headless UI asset loading without `.import` cache**: all 15 PNGs in `assets/textures/ui/` must load cleanly in headless mode with zero errors and exact `16x16` RGBA dimensions. *(Pinned in Task 2)*
4. **Menu `E` layout fit at `1152x648` with Creative catalog open, Craft filter active, and Equipment summary**: `324.0 + bag_offset_bottom < 556.0`, hotbar/survival/hint/warning offsets satisfy all non-overlap assertions, and tooltips clamp inside viewport bounds and hide on tab switch/close. *(Pinned in Task 5)*
5. **Held-item block retune Z-bounds**: shrinking and shifting the `"block"` pose must keep its camera-space AABB strictly inside `(-0.35, -0.052)` across idle and swing peaks (no wall or near-plane clipping). *(Pinned in Task 3)*

---

## File Structure

- **Modify:** `scripts/world/chunk_manager.gd` — opt-in `immediate: bool = false` on `set_block_world()` + priority fast-lane in `_schedule_mesh_tasks()` and `drain_completed_mesh_now()`.
- **Modify:** `scripts/player/voxel_interactor.gd` — pass `immediate=true` on player break/place; add `get_interact_prompt() -> String`.
- **Modify:** `scripts/player/held_item_viewmodel.gd` — reduce `"block"` mesh size (`0.28` → `0.22`) and shift base pose (`Vector3(0.36, -0.29, -0.50)`).
- **Create:** `tools/generate_ui_assets.py` — deterministic Pillow generator for 10 `16x16` HUD icons + 5 `16x16` 9-slice Nusantara frame textures + `--self-check`.
- **Create:** `assets/textures/ui/*.png` (15 generated PNGs).
- **Create:** `scripts/core/ui_theme.gd` — Nusantara palette constants, headless-safe PNG loader/cache, 9-slice `StyleBoxTexture` & flat `StyleBoxFlat` builders, phase/weather icon mapper, and item tooltip formatter.
- **Modify:** `scripts/player/hud_controller.gd` — full Voxel Nusantara Hangat HUD (Minecraft-style `52x52` hotbar, 2s fading item title, symmetric `16x16`-icon survival bars above hotbar, clock/weather pill with icon, outlined crosshair + `[F]` prompt pill, framed hint card, icon toast pills) and Menu `E` (`48x48` Tas grid with hotbar separator & rarity borders, hover tooltip clamped to viewport, Craft & Tempa filter buttons + colored ingredient counts, Equipment summary stats & themed skill bars) + themed Pause `Esc`.
- **Modify:** `tests/test_chunk_manager.gd`, `tests/test_voxel_interactor.gd`, `tests/test_held_item_viewmodel.gd`, `tests/test_hud_m4.gd`, `tests/run_tests.gd`.
- **Create:** `tests/test_ui_assets.gd`.

---

### Task 1: Eliminate Block Placement/Break Delay & Add Priority Mesh Fast-Lane

**Files:**
- Modify: `scripts/world/chunk_manager.gd:322-415,589-635`
- Modify: `scripts/player/voxel_interactor.gd:301,375`
- Test: `tests/test_chunk_manager.gd`

**Interfaces:**
- Produces:
  - `ChunkManager.set_block_world(wpos: Vector3i, block_id: int, immediate: bool = false) -> bool`
  - Constant `ChunkManager.PRIORITY_EXTRA_UPLOADS: int = 4`
  - Constant `ChunkManager.PRIORITY_EXTRA_INFLIGHT: int = 1`
- Consumes: Existing `ChunkManager._remesh_chunk_sync(coord: Vector2i, with_collision: bool) -> void`, `ChunkManager._mark_dirty(coord: Vector2i, priority: bool) -> void`, `ChunkManager.collision_radius`.

- [ ] **Step 1: Write failing tests in `tests/test_chunk_manager.gd`**

Add two test functions:
1. `test_immediate_border_place_updates_mesh_and_collision_same_frame() -> String`:
   - Spawn manager (`render_distance = 3`, `collision_radius = 2`), call `initialize_spawn()`, `ensure_chunk_sync(Vector2i(-1, 0))`, `_remesh_chunk_sync(Vector2i(-1, 0), true)`.
   - Place a distinct block at `Vector3i(0, 40, 5)` (border `local.x == 0`) with `cm.set_block_world(Vector3i(0, 40, 5), BlockRegistryScript.PAPAN_KAYU, true)`.
   - Assert without calling `_process()` or `drain_completed_mesh_now()`:
     - `cm.has_dirty_chunk(Vector2i(0, 0)) == false` and `cm.has_dirty_chunk(Vector2i(-1, 0)) == false`.
     - Both `(0, 0)` and `(-1, 0)` chunk nodes have non-null `mesh` with `get_surface_count() > 0` and an active `CollisionShape3D.shape != null`.
     - Recording vertex/face count delta or chunk version bump confirms both `(0, 0)` and `(-1, 0)` were remeshed immediately (`ver_after > ver_before`).
2. `test_priority_completed_mesh_bypasses_normal_upload_budget() -> String`:
   - Spawn manager with `max_uploads_per_frame = 1`, `initialize_spawn()`, `ensure_chunk_sync(Vector2i(1, 0))`.
   - Build valid mesh for `(0, 0)` and `(1, 0)` via `chunk_mesher.gd`.
   - Inject 1 normal completed mesh for `(0, 0)` (`priority = false`) and 2 priority completed meshes for `(1, 0)` (`priority = true`, valid ver) and `(0, 0)` (`priority = true`, valid ver) — use 2 distinct loaded chunks `(0, 0)` and `(1, 0)` plus `(0, 1)` (`priority = false`).
   - Call `cm.drain_completed_mesh_now()` once.
   - Assert both priority chunks uploaded immediately (queue size `<= 1`, only the normal chunk left over).

- [ ] **Step 2: Run test suite to verify new tests fail**

Run: `& "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft --script res://tests/run_tests.gd`
Expected: FAIL on `set_block_world` argument count mismatch / priority queue left over.

- [ ] **Step 3: Implement `immediate` fast-path and priority lanes**

1. In `scripts/world/chunk_manager.gd`:
   - Add `const PRIORITY_EXTRA_UPLOADS: int = 4` and `const PRIORITY_EXTRA_INFLIGHT: int = 1`.
   - Update `set_block_world(wpos: Vector3i, block_id: int, immediate: bool = false) -> bool`:
     - Collect touched border neighbor coords into `var neighbors: Array[Vector2i] = []` (`local.x == 0`, `local.x == CHUNK_W - 1`, `local.z == 0`, `local.z == CHUNK_D - 1`).
     - If `immediate`:
       - Compute `var col_sq: int = collision_radius * collision_radius`.
       - Call `_remesh_chunk_sync(coord, coord.distance_squared_to(_viewer_chunk) <= col_sq)`.
       - For each `nb` in `neighbors`: call `_remesh_chunk_sync(nb, nb.distance_squared_to(_viewer_chunk) <= col_sq)`.
     - Else: call `_mark_dirty(coord, true)` and `_mark_dirty(nb, true)` for each neighbor (preserving existing async behavior for `BlockPhysics`, `initialize_spawn`, and existing tests).
   - In `_schedule_mesh_tasks()`:
     - Allow scheduling `_priority_dirty` entries up to `max_inflight_mesh + PRIORITY_EXTRA_INFLIGHT`, while non-priority entries respect `max_inflight_mesh`.
     - Note: skip replacing an active `_inflight_mesh[coord]` for normal tasks, keeping existing stale-version discard on completion.
   - In `drain_completed_mesh_now()`:
     - Track `normal_uploaded` (cap `maxi(1, max_uploads_per_frame)`) and `prio_uploaded` (cap `PRIORITY_EXTRA_UPLOADS`) separately so `priority == true` items bypass normal streaming budget without starving or freezing on huge sandslides.
     - Always drain stale (`int(item.version) < cur_ver`) and unloaded entries without consuming either budget.
2. In `scripts/player/voxel_interactor.gd`:
   - Change line 301 (`_complete_break`): `chunk_manager.set_block_world(pos, _Blocks.UDARA, true)`.
   - Change line 375 (`_try_place`): `chunk_manager.set_block_world(place_pos, bid, true)`.

- [ ] **Step 4: Run test suite to verify pass**

Run: `& "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft --script res://tests/run_tests.gd`
Expected: `SUMMARY: 123 passed, 0 failed` (exit 0).

- [ ] **Step 5: Commit**

```powershell
git add scripts/world/chunk_manager.gd scripts/player/voxel_interactor.gd tests/test_chunk_manager.gd; git commit -m "perf(voxel): sync remesh on player place/break and add priority mesh lane"
```

---

### Task 2: Nusantara Pixel-Art UI Asset Generator & `UiTheme` Registry

**Files:**
- Create: `tools/generate_ui_assets.py`
- Create: `assets/textures/ui/*.png` (15 generated PNGs)
- Create: `scripts/core/ui_theme.gd`
- Create: `tests/test_ui_assets.gd`
- Modify: `tests/run_tests.gd`

**Interfaces:**
- Produces in `scripts/core/ui_theme.gd` (`class_name UiTheme extends RefCounted`):
  - Palette constants: `COLOR_JATI`, `COLOR_CANDI`, `COLOR_EMAS`, `COLOR_BAMBU`, `COLOR_TEXT_WARM`, `COLOR_TEXT_MUTED`, `COLOR_TEXT_OK`, `COLOR_TEXT_MISSING`, `COLOR_BAR_BG`.
  - `const UI_ASSETS: Array[String]` (all 15 bare asset keys without `.png`).
  - `static func get_texture(asset_name: String) -> Texture2D` (main-thread cached, nearest-neighbor ready, `Image.load(ProjectSettings.globalize_path(...))` first).
  - `static func make_nine_patch_style(asset_name: String, tex_margin: int = 4, content_margin: int = 6) -> StyleBoxTexture` (with `StyleBoxFlat` fallback if missing).
  - `static func make_flat_style(bg: Color, border: Color, border_w: int = 2, content_margin: int = 6) -> StyleBoxFlat` (`corner_radius = 0` everywhere for crisp pixel look).
  - `static func get_phase_icon_name(phase_name: String, is_raining: bool) -> String` (`is_raining` → `"hujan"`, `"Malam"` → `"malam"`, `"Fajar"` / `"Senja"` → `"senja"`, `"Siang"` → `"siang"`, else `"pagi"`).
  - `static func build_item_tooltip_text(item_id: int, rarity: int = 0, passive_id: int = 0, count: int = 1, is_creative: bool = false) -> String`.
- Consumes: `BlockRegistry`, `ItemCatalog`.

- [ ] **Step 1: Write failing test `tests/test_ui_assets.gd` and register in `tests/run_tests.gd`**

Assert:
1. `test_ui_theme_loads_all_15_textures()`: every name in `_UiTheme.UI_ASSETS` loads non-null `Texture2D` with `get_width() == 16` and `get_height() == 16`.
2. `test_phase_icon_mapping_matches_day_night_cycle()`:
   - `("Pagi", false) == "pagi"`
   - `("Siang", false) == "siang"`
   - `("Fajar", false) == "senja"`
   - `("Senja", false) == "senja"`
   - `("Malam", false) == "malam"`
   - `("Siang", true) == "hujan"` (rain overrides sun icon).
3. `test_tooltip_formatter_for_block_food_gear_and_armor()`:
   - `BATU` (count 12) includes `"Batu"` and `"x12"`.
   - `NASI_PANGGANG` includes `"Lapar"` or `"Haus"`.
   - `BELIUNG_PUSAKA` (`RARITY_PUSAKA`, `PASSIVE_BELIUNG_BARA`) includes `"Beliung Pusaka"`, `"Pusaka"`, `"Beliung Bara"`, `"Tier 5"`.
   - `ZIRAH_VULKANIK` includes `"Tahan Panas"` and `"Lava"`.
   - Creative mode shows `"∞"` instead of numeric count.
4. `test_nine_patch_and_flat_styles_are_crisp()`: `make_flat_style(...)` has `corner_radius_top_left == 0` and `make_nine_patch_style("panel_frame")` returns `StyleBoxTexture`.

Add `"res://tests/test_ui_assets.gd"` to `TEST_FILES` in `tests/run_tests.gd`.

- [ ] **Step 2: Run test to verify it fails**

Run: `& "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft --script res://tests/run_tests.gd`
Expected: FAIL (missing `scripts/core/ui_theme.gd` / `assets/textures/ui/*.png`).

- [ ] **Step 3: Create `tools/generate_ui_assets.py` and generate all 15 PNGs**

Palette:
- Jati dark wood `#2B1E16`, highlight bevel `#4A3424`, inner dark `#1B120C`.
- Candi stone `#262320`, highlight bevel `#423C36`, recess `#191614`.
- Emas tenun `#D9B656`, bright gold `#F5DC7C`, bronze edge `#8A6A28`.
- Hijau bambu `#5E9B47`, bright leaf `#84C465`.

15 exact `16x16` RGBA files under `assets/textures/ui/`:
- 9-slice frames (4px symmetrical corners, 8px stretchable center):
  - `panel_frame.png` (jati fill, emas tenun border + corner motif pixels).
  - `slot_idle.png` (candi recessed fill, subtle bevel edges).
  - `slot_active.png` (warm dark olive/jati fill, thick bright emas tenun border + corner ticks).
  - `slot_hover.png` (dark fill, hijau bambu + emas border).
  - `pill_dark.png` (semi-transparent dark jati/candi `alpha ~210` with 1px bronze/emas bevel border).
- HUD icons (`16x16` pixel art with dark 1px outline for legibility):
  - `hp.png` (red heart with warm highlight).
  - `lapar.png` (golden rice bowl / nasi hangat Nusantara).
  - `haus.png` (clear blue water drop).
  - `suhu.png` (simple thermometer bulb).
  - `stamina.png` (yellow-lime lightning bolt).
  - `pagi.png` (soft rising sun over horizon line).
  - `siang.png` (bright golden midday sun with rays).
  - `senja.png` (orange-red dusk sun).
  - `malam.png` (crescent moon + 2 tiny stars).
  - `hujan.png` (slate cloud + angled rain streaks).

Include `--self-check` verifying all 15 files exist, are `16x16` RGBA, non-empty, and deterministic (in-memory compare or regenerate check). Run `python tools/generate_ui_assets.py` then `python tools/generate_ui_assets.py --self-check`.

- [ ] **Step 4: Implement `scripts/core/ui_theme.gd`**

Implement all constants and static functions from the **Interfaces** block. Format `build_item_tooltip_text` concisely in Bahasa Indonesia:
- Line 1: `_Items.get_display_name(item_id, rarity)` (with `" x%d"` or `" (∞)"` when not gear / count > 1).
- For gear: Slot (`Beliung`/`Kapak`/`Kepala`/`Badan`), Tier & speed multiplier (for tools) or armor stats (`Tahan Panas`, `Tahan Dingin`, `Tahan Hujan`, `Lava %`) for head/body, plus passive name & desc if `passive_id != 0`.
- For blocks/food: `"Dapat dimakan: +%d Lapar, +%d Haus"` if edible; `"Meja Tempa: arahkan & tekan F"` for `MEJA_TEMPA`; `"Api Unggun: hangat, masak & respawn"` for `API_UNGGUN`; otherwise `"Blok bangunan"` / `"Bahan kerajinan"` based on `_Blocks.is_placeable(item_id)`.

- [ ] **Step 5: Run self-check and Godot test suite**

Run: `python tools/generate_ui_assets.py --self-check; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }; & "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft --script res://tests/run_tests.gd`
Expected: `OK: 15 UI pixel-art assets verified (16x16 RGBA)` and `SUMMARY: 127 passed, 0 failed`.

- [ ] **Step 6: Commit**

```powershell
git add tools/generate_ui_assets.py assets/textures/ui scripts/core/ui_theme.gd tests/test_ui_assets.gd tests/run_tests.gd; git commit -m "feat(ui): add Nusantara pixel-art UI asset generator and UiTheme registry"
```

---

### Task 3: Contextual `[F]` Interact Prompt & Held-Block Pose Retune

**Files:**
- Modify: `scripts/player/voxel_interactor.gd:129-145,190-210`
- Modify: `scripts/player/held_item_viewmodel.gd:152,240-248`
- Test: `tests/test_voxel_interactor.gd`, `tests/test_held_item_viewmodel.gd`

**Interfaces:**
- Produces on `VoxelInteractor`:
  - `func get_interact_prompt() -> String` (uses cached `_current_hit` and cached `_current_liquid_hit` updated in `_process`, returning `""` when nothing is interactable).
- Consumes: `BlockRegistry`, `VoxelMath.raycast_dda`, `Inventory`, `ChunkManager`.

- [ ] **Step 1: Write failing tests**

1. In `tests/test_voxel_interactor.gd`, add `test_interact_prompt_matches_target_and_held_item() -> String`:
   - Instantiate `ChunkManager`, `Inventory`, `VoxelInteractor`.
   - Set `_current_hit` to `MEJA_TEMPA` → assert `get_interact_prompt() == "[F] Buka Meja Tempa"`.
   - Set `_current_hit` to `API_UNGGUN` with empty hand → assert `get_interact_prompt() == "[F] Api Unggun (Pegang Padi Liar)"`.
   - Add `PADI_LIAR` in slot 0 while `_current_hit` is `API_UNGGUN` → assert `get_interact_prompt() == "[F] Panggang Padi Liar"`.
   - Clear `_current_hit`, set `_current_liquid_hit = {"hit": true, "block_id": _Blocks.AIR}` → assert `get_interact_prompt() == "[F] Minum Air"`.
   - Clear hits, put `BUAH_KELAPA` in slot 0 → assert `get_interact_prompt() == "[F] Makan Buah Kelapa"`.
   - Put `BATU` in slot 0 with no special hit → assert `get_interact_prompt() == ""`.
2. In `tests/test_held_item_viewmodel.gd`, extend `test_tool_points_forward_stays_inside_capsule_and_clears_consume_on_swap()` (or add `test_held_block_pose_compact_and_within_capsule() -> String`):
   - Hold `_Blocks.KAYU_KELAPA` in slot 0, step `vm._process(0.05)`.
   - Assert `mesh_box.size.x < 0.14` (smaller than old `0.28 * 0.42 ≈ 0.118` rotated box; specifically verifies scaled mesh stayed compact) and `mesh_box.position.z > -0.35` and `mesh_box.end.z < -0.052` during idle and swing peak.

- [ ] **Step 2: Run tests to verify failure**

Run: `& "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft --script res://tests/run_tests.gd`
Expected: FAIL (`get_interact_prompt` missing / block bounds larger than threshold).

- [ ] **Step 3: Implement `get_interact_prompt()` and retune `"block"` pose**

1. In `scripts/player/voxel_interactor.gd`:
   - Add `var _current_liquid_hit: Dictionary = {"hit": false}`.
   - In `_process()`, only cast the liquid ray (`raycast_dda(..., true)`) if `_current_hit` is NOT `MEJA_TEMPA` or `API_UNGGUN` (saves a raycast when staring at stations; keep cheap `reach = 6.0`).
   - Implement `get_interact_prompt() -> String` checking exact priority order matching `_try_interact()`:
     1. `_current_hit` is `MEJA_TEMPA` → `"[F] Buka Meja Tempa"`
     2. `_current_hit` is `API_UNGGUN` → `"[F] Panggang Padi Liar"` if `selected == _Blocks.PADI_LIAR` else `"[F] Api Unggun (Pegang Padi Liar)"`
     3. `_current_liquid_hit` is `AIR` → `"[F] Minum Air"`
     4. `_Blocks.is_edible(selected)` → `"[F] Makan %s" % _Blocks.get_name_id(selected)`
     5. Else `""`
   - Reuse `_current_liquid_hit` inside `_try_interact()` or keep the existing fresh raycast for safety on rapid mouse turn (fresh raycast in `_try_interact()` guarantees no 1-frame stale drink).
2. In `scripts/player/held_item_viewmodel.gd`:
   - Line 152: change `build_block_mesh(item_id, 0.28)` to `build_block_mesh(item_id, 0.22)`.
   - Line 245 (`"block"`): change pose to `[Vector3(0.36, -0.29, -0.50), Vector3(deg_to_rad(10.0), deg_to_rad(38.0), deg_to_rad(-4.0))]`.

- [ ] **Step 4: Run test suite**

Run: `& "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft --script res://tests/run_tests.gd`
Expected: `SUMMARY: 129 passed, 0 failed` (exit 0).

- [ ] **Step 5: Commit**

```powershell
git add scripts/player/voxel_interactor.gd scripts/player/held_item_viewmodel.gd tests/test_voxel_interactor.gd tests/test_held_item_viewmodel.gd; git commit -m "feat(player): add contextual [F] interact prompt and retune held block pose"
```

---

### Task 4: Redesign In-Game HUD (Nusantara Pixel Style, Square Hotbar, Icon Bars, Fade Title, Outlined Crosshair)

**Files:**
- Modify: `scripts/player/hud_controller.gd` (constants, HUD fields, `_make_bar`, `_build_ui`, `_push_toast_entry`, `_on_item_added`, `_on_slot_changed`, `_refresh_survival_bars`, `_refresh_slots`, `_process`)
- Test: `tests/test_hud_m4.gd`, `tests/test_inventory.gd`

**Interfaces:**
- Consumes: `UiTheme`, `ItemAssetRegistry`, `VoxelInteractor.get_interact_prompt()`, `DayNightCycle.get_phase_name_id()`, `WeatherSystem.is_raining()`.
- Preserves existing fields & methods used by tests: `_bag_buttons`, `_stats_panel` (`offset_bottom <= -90.0`), `_hint_label` (`offset_top >= 44.0`), `_warning_banner` (`offset_top >= hint_top + 22.0`), `_slot_labels` (`clip_text == true`), `_slot_icons`.
- Produces for Task 4/5 tests:
  - `func get_active_label_alpha_for_test() -> float`
  - `func get_interact_prompt_text_for_test() -> String`
  - `func is_empty_hotbar_slot_clean_for_test(slot_idx: int) -> bool`

- [ ] **Step 1: Write failing HUD tests in `tests/test_hud_m4.gd`**

Add:
1. `test_hud_hotbar_empty_slot_clean_and_title_fades() -> String`:
   - Instantiate `HudController` with `Inventory` + `VoxelInteractor`. Put `BATU` in slot 0, leave slot 5 empty.
   - Trigger `_on_slot_changed(0, _Blocks.BATU)` → assert `get_active_label_alpha_for_test() >= 0.99`.
   - Step `hud._process(1.0)` → still clearly visible (`> 0.9`).
   - Step `hud._process(1.5)` (total `2.5s > 2.2s`) → assert `get_active_label_alpha_for_test() <= 0.05`.
   - Assert `is_empty_hotbar_slot_clean_for_test(5) == true` (no `"-"` text in empty slot).
2. `test_hud_interact_prompt_and_phase_icon() -> String`:
   - Wire a `VoxelInteractor` with `_current_hit` set to `MEJA_TEMPA`, call `hud._process(0.05)`.
   - Assert `get_interact_prompt_text_for_test() == "[F] Buka Meja Tempa"`.
   - Assert `hud._clock_icon != null and hud._clock_icon.texture != null`.

- [ ] **Step 2: Run test suite to verify failure**

Run: `& "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft --script res://tests/run_tests.gd`
Expected: FAIL (missing new test helpers / old HUD shows `"-"` and has no fading title or prompt pill).

- [ ] **Step 3: Implement Voxel Nusantara In-Game HUD in `scripts/player/hud_controller.gd`**

Exact geometry at `1152x648` (satisfies all existing assertions):
- **Crosshair**: 2-layer outlined `+` (dark `Color(0.05, 0.04, 0.03, 0.85)` `16x4` & `4x16` behind white `12x2` & `2x12`).
- **Mining Bar**: `offset_left = -30, offset_right = 30, offset_top = 14, offset_bottom = 20`, crisp `corner_radius = 0`, emas fill + candi bg.
- **Interact Prompt Pill** (`_interact_prompt_panel` + `_interact_prompt_label`): centered at `offset_top = 26, offset_bottom = 52`, `pill_dark` 9-slice, auto-shows when `not prompt.is_empty()` and neither menu is open.
- **Clock & Weather Pill** (`top-left`, `position = Vector2(12, 12)`): `pill_dark` 9-slice, `HBoxContainer` with `_clock_icon` (`TextureRect` `16x16` nearest) + `_clock_label`; updates icon whenever `UiTheme.get_phase_icon_name(phase, is_raining)` changes.
- **Creative Badge** (`top-right`): crisp `make_flat_style` amber-gold with dark border (`corner_radius = 0`).
- **Hint Card** (`_hint_label`, `offset_top = 48`): keep as `Label` with `add_theme_stylebox_override("normal", UiTheme.make_nine_patch_style("pill_dark", 4, 6))` and `PRESET_CENTER_TOP` width ~`640px` (`offset_left = -320, offset_right = 320`), copy: `"Klik: Main  •  E: Tas & Tempa  •  F: Interaksi  •  Esc: Pause"`. Visible only when mouse unlocked & no menu open.
- **Warning Banner** (`_warning_banner`, `offset_top = 80, offset_bottom = 112`): crisp terracotta-red flat style with gold 2px border (`80 >= 48 + 22`).
- **5 Survival Bars** (`_stats_panel`, `PRESET_CENTER_BOTTOM`, `offset_left = -244, offset_top = -134, offset_right = 244, offset_bottom = -92` — strictly `<= -90.0`!):
  - `pill_dark` 9-slice frame (`content_margin = 6`).
  - Single horizontal `HBoxContainer` (`separation = 14`) containing 2 columns (`GridContainer`, 3 rows left: `HP`/`Lapar`/`Haus`; 2 rows right: `Suhu`/`Stamina` + compact status badge text next to `Suhu`).
  - Each bar has a `16x16` nearest-neighbor icon (`UiTheme.get_texture(...)`) + crisp `corner_radius = 0` `ProgressBar` (`110x10` left, `100x10` right, `Color(0.10, 0.08, 0.07)` bg + 1px dark border).
- **Active Item Label** (`_active_block_label`): `PRESET_BOTTOM_WIDE`, `offset_top = -160, offset_bottom = -138`, warm cream text with dark 1px font outline; `ACTIVE_HOLD_SEC = 1.6`, `ACTIVE_FADE_SEC = 0.6`. Reset timer `_active_label_timer = ACTIVE_HOLD_SEC + ACTIVE_FADE_SEC` in `_on_slot_changed()` and when the selected slot's item changes. Modulate alpha smoothly in `_process()`.
- **Minecraft-Style Square Hotbar** (`bottom_box`, `PRESET_BOTTOM_WIDE`, `offset_top = -84, offset_bottom = -12`):
  - 8 `PanelContainer` slots (`custom_minimum_size = Vector2(52, 52)`, `separation = 6`, total width `458px`).
  - Each slot uses `Control` layout inside:
    - `_slot_icons[i]`: `32x32` centered nearest-neighbor `TextureRect`.
    - Hotkey `Label` (`"1".."8"`): top-left (`font_size = 9`, dim gold).
    - `_slot_labels[i]`: bottom-right count badge (`font_size = 11`, `clip_text = true`, outline dark 1px). Empty slot has `text = ""` (no `"-"`!). Gear shows `""` (rarity color border on slot via `StyleBoxFlat`/`slot_active` or subtle bottom dot/bar); stack shows `str(cnt)` when `cnt > 1` (or `"∞"` in creative mode).
  - Active slot uses `slot_active` 9-slice; idle uses `slot_idle`.
- **Toast Pills** (`_toast_box`, bottom-right, `offset_left = -300, offset_top = -250, offset_right = -14, offset_bottom = -94`):
  - Each entry is a `PanelContainer` (`pill_dark`) with optional `16x16` item icon (`ItemAssetRegistry.get_item_icon(block_id)`) + warm cream `Label`.
  - Fade `modulate.a` linearly during the last `0.4s` of `ttl`.

- [ ] **Step 4: Run test suite**

Run: `& "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft --script res://tests/run_tests.gd`
Expected: `SUMMARY: 131 passed, 0 failed` (exit 0).

- [ ] **Step 5: Commit**

```powershell
git add scripts/player/hud_controller.gd tests/test_hud_m4.gd; git commit -m "feat(hud): redesign in-game HUD with Voxel Nusantara pixel style and square hotbar"
```

---

### Task 5: Redesign Menu `E` (48×48 Tas Grid, Hover Tooltip, Craft Filters, Equipment Stats) & Pause `Esc`

**Files:**
- Modify: `scripts/player/hud_controller.gd` (`_build_unified_bag_panel`, `_build_pause_panel`, `_refresh_slots`, `_refresh_craft_list`, `_refresh_equipment_and_skills`, `_set_bag_open`, `set_bag_tab`, tooltip & filter helpers)
- Test: `tests/test_hud_m4.gd`

**Interfaces:**
- Consumes: `UiTheme` (9-slice frames, colors, `build_item_tooltip_text`), `ItemAssetRegistry`, `ItemCatalog`, `RecipeRegistry`.
- Produces for tests:
  - `func set_craft_filter(mode: String) -> void` (`"all"`, `"craftable"`, `"hand"`, `"forge"`)
  - `func get_visible_recipe_count_for_test() -> int`
  - `func get_tooltip_text_for_test() -> String`
  - `func show_item_tooltip_for_test(item_id: int, rarity: int = 0, passive_id: int = 0, count: int = 1, anchor_pos: Vector2 = Vector2(1100, 620)) -> void`
  - `func is_tooltip_clamped_inside_viewport_for_test() -> bool`

- [ ] **Step 1: Write failing tests in `tests/test_hud_m4.gd`**

Add:
1. `test_craft_filter_modes() -> String`:
   - Open Menu `E` on tab 1 with empty `Inventory` (far from forge).
   - `set_craft_filter("all")` → `get_visible_recipe_count_for_test() == _Recipes.get_all_recipes().size()` (`17`).
   - `set_craft_filter("hand")` → equals count of recipes where `not requires_forge` (`6`).
   - `set_craft_filter("forge")` → equals count of recipes where `requires_forge` (`11`).
   - `set_craft_filter("craftable")` → `0` when inventory empty; after adding logs (`KAYU_TROPIS`, `4`), becomes `>= 1`.
2. `test_tooltip_clamps_inside_viewport_and_hides_on_close_or_tab_switch() -> String`:
   - Open bag on tab 0. Call `show_item_tooltip_for_test(_Items.BELIUNG_PUSAKA, _Items.RARITY_PUSAKA, _Items.PASSIVE_BELIUNG_BARA, 1, Vector2(1140, 635))`.
   - Assert `get_tooltip_text_for_test()` contains `"Beliung Pusaka"` and `"Beliung Bara"`.
   - Assert `is_tooltip_clamped_inside_viewport_for_test() == true`.
   - Switch to tab 1 (`set_bag_tab(1)`) → assert `get_tooltip_text_for_test() == ""` (tooltip hidden).
   - Show again and close bag (`_set_bag_open(false)`) → assert `get_tooltip_text_for_test() == ""`.

- [ ] **Step 2: Run test suite to verify failure**

Run: `& "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft --script res://tests/run_tests.gd`
Expected: FAIL (`set_craft_filter` / tooltip helpers missing).

- [ ] **Step 3: Implement Nusantara Menu `E`, Tooltip, Craft Filters & Pause `Esc`**

1. **Menu `E` Container (`_bag_panel`)**:
   - `offset_left = -415, offset_top = -260, offset_right = 415, offset_bottom = 200` (`324 + 200 = 524 < 556`).
   - Stylebox: `UiTheme.make_nine_patch_style("panel_frame", 4, 10)`.
   - Styled tab buttons (`1. Tas`, `2. Craft & Tempa`, `3. Equipment & Skill`) with `focus_mode = FOCUS_NONE`, crisp flat/9-slice styles highlighting the active tab in gold.
2. **Tab 0 — Tas**:
   - Main storage grid (`slots 8..31`, 3×8) separated from hotbar row (`slots 0..7`, 1×8) by a gold-tinted `ColorRect` 2px divider (`HSeparator`).
   - All 32 `_bag_buttons`: `custom_minimum_size = Vector2(48, 48)`, `focus_mode = Control.FOCUS_NONE`, `clip_text = true`, `expand_icon = true`, `icon_max_width = 32`, `icon_alignment = HORIZONTAL_ALIGNMENT_CENTER`, `vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER`, `text = ""` (so `button.icon` remains non-null for `test_hud_m4.gd` while visually rendering a crisp centered `32x32` sprite!).
   - Attach child `Label` overlays inside each `_bag_buttons[i]` (`MOUSE_FILTER_IGNORE`): bottom-right count badge (`_bag_count_labels[i]`, `"∞"` in creative, `str(cnt)` if `cnt > 1`) + top-left hotkey (`"1".."8"` on slots `0..7`).
   - Per-slot stylebox border: rarity tint (`Biasa`/`Langka`/`Pusaka`) when gear, bright hijau bambu/emas when `i == _swap_source`, `slot_idle` otherwise.
   - Connect `mouse_entered` → show tooltip for slot `i` if non-empty; `mouse_exited` → hide tooltip.
   - Creative Catalog (`_creative_section`, height `112px` scroll so total tab height `<= 404px`): themed icons + hover tooltip.
3. **Floating Tooltip (`_tooltip_panel` + `_tooltip_label`)**:
   - `PanelContainer` with `UiTheme.make_nine_patch_style("panel_frame", 4, 8)`, `mouse_filter = MOUSE_FILTER_IGNORE`, `top_level = true`, `z_index = 100`, `visible = false`.
   - Clamp position inside `vp_size = get_viewport().get_visible_rect().size` (fallback `Vector2(1152, 648)` in headless) minus `panel_size + Vector2(12, 12)`.
   - Hide immediately on `set_bag_tab()`, `_set_bag_open(false)`, `set_pause_open(true)`.
4. **Tab 1 — Craft & Tempa**:
   - Status bar with color-coded Meja Tempa badge (`COLOR_TEXT_OK` when active, `COLOR_TEXT_MUTED` otherwise) + catalyst `CheckBox`.
   - Filter bar (`HBoxContainer` with 4 buttons: `Semua` / `"all"`, `Bisa Dibuat` / `"craftable"`, `Tangan` / `"hand"`, `Tempa` / `"forge"`), `focus_mode = FOCUS_NONE`.
   - Scroll height `304px` (`offset_bottom = 200` kept clear!).
   - Each recipe row styled in a slim `PanelContainer` (`slot_idle` subtle), `28x28` icon, recipe name + tag, `HBoxContainer` of ingredient `Label`s colored `COLOR_TEXT_OK` (have >= need) vs `COLOR_TEXT_MISSING` (have < need), and crisp `Buat`/`Tempa` button.
   - Filter visibility evaluated inside `_refresh_craft_list()`.
5. **Tab 2 — Equipment & Skill**:
   - 4 equipment slot buttons (`pickaxe`, `axe`, `head`, `body`) with `slot_idle` / rarity border, centered `icon_max_width = 28`, passive description label, and `mouse_entered`/`mouse_exited` tooltip hook.
   - New `_equip_summary_label`: compact 1-line summary of total active modifiers (`Tambang`, `Tebang`, `Tahan Panas`, `Tahan Dingin`, `Tahan Hujan`, `Lava`).
   - 3 skill rows with crisp `corner_radius = 0` `ProgressBar` (gold fill at max Lv 10, bamboo green below).
6. **Pause `Esc` (`_pause_panel`)**:
   - Apply `UiTheme.make_nine_patch_style("panel_frame", 4, 14)`, crisp Nusantara button styles (normal/hover/pressed/disabled), warm gold title (`"Menu Pause — OurCraft v1"`), keeping all signals and `SceneTree.paused` logic untouched.

- [ ] **Step 4: Run test suite**

Run: `& "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft --script res://tests/run_tests.gd`
Expected: `SUMMARY: 133 passed, 0 failed` (exit 0).

- [ ] **Step 5: Commit**

```powershell
git add scripts/player/hud_controller.gd tests/test_hud_m4.gd; git commit -m "feat(ui): redesign Menu E (48x48 grid, tooltip, craft filters, stats) and Pause menu"
```

---

### Task 6: Full Integrated Verification & Placement Latency Check

**Files:**
- Modify: none (verification only; fix defects via RED→GREEN if any arise).

- [ ] **Step 1: Run all 4 asset self-checks**

Run:
```powershell
python tools/generate_atlas.py --self-check; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
python tools/generate_item_assets.py --self-check; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
python tools/generate_sfx.py --self-check; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
python tools/generate_ui_assets.py --self-check; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
```
Expected: All 4 print `OK:` with exit code `0`.

- [ ] **Step 2: Run full Godot headless unit test suite**

Run: `& "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft --script res://tests/run_tests.gd`
Expected: `SUMMARY: 133 passed, 0 failed` (exit 0).

- [ ] **Step 3: Run 300-frame `main.tscn` stress test and check `godot.log`**

Run:
```powershell
& "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft --quit-after 300
Write-Host "STRESS_EXIT=$LASTEXITCODE"
Select-String -Path "$env:APPDATA\Godot\app_userdata\OurCraft\logs\godot.log" -Pattern 'ERROR|SCRIPT ERROR|WARNING' -ErrorAction SilentlyContinue
```
Expected: `STRESS_EXIT=0`, `0` errors in `godot.log`.

- [ ] **Step 4: Quick git status sanity check & GUI launch command for user playtest**

Run: `git status --short; git log --oneline -6`
Expected: Clean working tree (only pre-existing untracked `Cargo.lock` allowed), 5 clean feature commits on top of `f1047b4`. Hand user the GUI launch command: `& "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64.exe" --path c:\Users\LENOVO\Documents\antigravity\OurCraft`.

---

## Self-Review Check

- **Spec coverage:** Nusantara theme & generated 16×16 assets (Task 2), instant block placement/break + priority lane (Task 1), contextual `[F]` prompt & smaller held block (Task 3), square `52×52` hotbar + 2s fade title + symmetric survival bars + clock/weather icon pill + outlined crosshair + framed hint + icon toasts (Task 4), `48×48` Tas grid + hover tooltip + Craft filters & colored ingredients + Equipment summary + Pause restyle (Task 5), full verification (Task 6).
- **Type & contract consistency:** `UiTheme.UI_ASSETS`, `UiTheme.get_phase_icon_name(phase_name, is_raining)`, `ChunkManager.set_block_world(wpos, block_id, immediate = false)`, `VoxelInteractor.get_interact_prompt()`, and all preserved `HudController` test hooks match across tasks.
- **No silent placeholders:** Every test name, assertion, geometry offset, and asset filename is pinned explicitly; zero code transcripts bloating the plan.
