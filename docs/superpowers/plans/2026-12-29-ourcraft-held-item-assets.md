# OurCraft v1 — First-Person Held-Item Viewmodel & Item Assets Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Generate crisp 16×16 pixel-art assets for every non-block item in OurCraft, build a Minecraft-style 3D first-person held-item viewmodel with Smart Nusantara Hand tool switching and full animations, and display pixel-art item/block icons across the Hotbar, Bag, Equipment, and Craft UI.

**Architecture:** `tools/generate_item_assets.py` deterministically synthesizes 18 RGBA `16×16` pixel-art PNGs (`assets/textures/items/*.png`, Pillow only). `ItemAssetRegistry` loads all 18 PNGs plus `atlas_padded.png` with `FileAccess`/`Image` headless fallback and exposes `get_item_image()` and `get_item_icon()` for all 47 item/block IDs. `ItemMeshBuilder` converts solid blocks into 6-face textured mini-cubes, non-block sprites into face-culled 3D 1-pixel extruded voxel meshes, and empty hand into a Nusantara voxel right arm. `HeldItemViewmodel` attaches under `Player/Camera3D`, caches meshes, resolves Smart Nusantara Hand priority (auto-displaying equipped `Beliung`/`Kapak` when targeting/mining matching blocks or when hotbar slot is empty), adds `Langka`/`Pusaka` rarity shimmer, and drives idle, walk/sprint sway, equip pop-up, swing, and eat/drink animations.

**Tech Stack:** Godot `4.4.1.stable.official.49a5bc7b6` (GDScript, `gl_compatibility`), Python `3.13.5` + Pillow `12.2.0`, zero-addon headless test runner (`tests/run_tests.gd`).

**Spec:** `docs/superpowers/specs/2026-12-27-ourcraft-v1-design.md` (extension post-M4 requested by user)

## Global Constraints

- **Branch prep before Task 1:** Fast-forward merge `feat/m4-crafting-rpg-save-audio` into `main`, then branch `feat/held-item-assets` from `main`. NEVER delete or commit pre-existing untracked `Cargo.lock`.
- **Headless `--script` safety:** Load all PNG textures via `FileAccess`/`Image` fallback when `ResourceLoader` has no `.import` cache yet so `--headless` tests and first GUI boot produce `0` errors. Always use `const _X := preload("res://...")`.
- **Pixel-art crispness (`gl_compatibility`):** All 3D viewmodel materials use `TEXTURE_FILTER_NEAREST`; all UI icons/buttons use `CanvasItem.TEXTURE_FILTER_NEAREST` so `16×16` sprites never blur.
- **No external dependencies:** Zero Godot plugins; Python script uses stdlib + Pillow (already installed).
- **Performance on Intel UHD:** Cache generated `ArrayMesh` and `Texture2D` instances per `item_id` so switching hotbar slots or mining triggers zero mesh rebuilds per frame. Viewmodel sets `cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF`.
- **Viewport hygiene (`1152×648`):** Adding icons to Hotbar, Bag, Craft, and Equipment MUST preserve all existing layout bounds (`test_hud_layout_no_overlaps_at_1152x648` and `test_bag_panel_clears_hotbar_at_1152x648`).

## Review Focus

1. **Missing `.import` cache on fresh boot / `--headless`:** Loading `assets/textures/items/*.png` via `load()` alone fails before Godot imports them; `ItemAssetRegistry` must load via `Image.load_from_file(ProjectSettings.globalize_path(...))` fallback so all 47 icons and 18 sprites work with 0 errors on first run. *(Pinned in Task 1)*
2. **Invalid face winding or degenerate triangles in 3D extruded sprite meshes:** Godot 4 front faces use right-handed CW winding (`(v1 - v0).cross(v2 - v0).dot(normal) < 0`); `ItemMeshBuilder` must emit consistent CW quads with valid normals and interior-edge culling so sprites are never inside-out or invisible from front/back. *(Pinned in Task 2)*
3. **Smart Nusantara Hand fighting hotbar / missing equipment / mining cancel:** Switching slots, equipping/unequipping gear, or looking away from stone mid-swing must smoothly resolve the displayed item without null crashes or stuck swing/equip animations. *(Pinned in Task 3)*
4. **Hotbar / Bag button overflow when adding icons at `1152×648`:** Adding `Texture2D` icons to 8 hotbar panels and 32 bag buttons must not widen cells or push `_bag_panel` into the hotbar. *(Pinned in Task 4)*
5. **Viewmodel clipping through near plane or leaking resources on reload/quit:** `HeldItemViewmodel` must position meshes safely past `Camera3D.near = 0.05` (`z ~ -0.56`), disable shadow casting, and avoid per-frame allocations during 300-frame live `main.tscn` stress run. *(Pinned in Task 3 & Task 5)*

---

## File Map

- **Create:**
  - `tools/generate_item_assets.py` — Generates 18 crisp `16×16` RGBA pixel-art PNGs in `assets/textures/items/` + `--self-check`.
  - `assets/textures/items/*.png` — 18 generated pixel-art sprites (`beliung_*` x5, `kapak_*` x5, `caping`, `topi_vulkanik`, `baju_tenun`, `zirah_vulkanik`, `nasi_panggang`, `bambu`, `padi_liar`, `buah_kelapa`).
  - `scripts/core/item_asset_registry.gd` — Headless-safe loader & cache for all 47 item/block icons (`Texture2D`) and 18 sprite `Image`s.
  - `scripts/core/item_mesh_builder.gd` — Pure static 3D mesh builders: 6-face textured mini-block cube, face-culled 3D 1-pixel extruded sprite mesh, and Nusantara voxel right arm.
  - `scripts/player/held_item_viewmodel.gd` — First-person camera-attached viewmodel with Smart Nusantara Hand resolver, mesh cache, rarity shimmer, and idle/walk/equip/swing/consume animations.
  - `tests/test_item_assets.gd`, `tests/test_item_mesh_builder.gd`, `tests/test_held_item_viewmodel.gd`.
- **Modify:**
  - `scripts/player/voxel_interactor.gd` — Expose `get_targeted_block_id() -> int`, `is_mining() -> bool`, and `signal swing_triggered()`.
  - `scripts/player/hud_controller.gd` — Render `TEXTURE_FILTER_NEAREST` pixel-art icons across Hotbar, Bag (32 slots), Creative Catalog, Craft & Tempa rows, and Equipment slots.
  - `scenes/main.tscn` & `scripts/main.gd` — Mount `HeldItemViewmodel` under `Player/Camera3D` and wire player/interactor/inventory signals.
  - `tests/run_tests.gd`, `tests/test_hud_m4.gd`.

---

### Task 1: Branch Prep, 18 Item Pixel-Art PNG Generator, & `ItemAssetRegistry`

**Files:**
- Create: `tools/generate_item_assets.py`
- Generate: `assets/textures/items/*.png` (18 files)
- Create: `scripts/core/item_asset_registry.gd`
- Create: `tests/test_item_assets.gd`
- Modify: `tests/run_tests.gd`

**Interfaces:**
- Produces via `tools/generate_item_assets.py`:
  - 18 `16×16` RGBA PNGs under `assets/textures/items/`: `beliung_bambu.png`, `beliung_batu.png`, `beliung_tembaga.png`, `beliung_besi.png`, `beliung_pusaka.png`, `kapak_bambu.png`, `kapak_batu.png`, `kapak_tembaga.png`, `kapak_besi.png`, `kapak_pusaka.png`, `caping.png`, `topi_vulkanik.png`, `baju_tenun.png`, `zirah_vulkanik.png`, `nasi_panggang.png`, `bambu.png`, `padi_liar.png`, `buah_kelapa.png`.
  - `--self-check` asserts all 18 exist, `16×16`, RGBA, opaque pixel count in `[24..220]`, and `>= 3` distinct colors per sprite.
- Produces in `ItemAssetRegistry` (`res://scripts/core/item_asset_registry.gd`):
  - `static func is_sprite_item(item_id: int) -> bool` (`true` for all 14 gear IDs + `NASI_PANGGANG`, `BAMBU`, `PADI_LIAR`, `BUAH_KELAPA`)
  - `static func get_sprite_path(item_id: int) -> String`
  - `static func get_sprite_image(item_id: int) -> Image` (cached `16×16` RGBA `Image`)
  - `static func get_atlas_texture() -> Texture2D` (cached `atlas_padded.png` via `Image.load_from_file` fallback)
  - `static func get_item_icon(item_id: int) -> Texture2D` (returns cached `ImageTexture` for the 18 sprite items, or `AtlasTexture` cropped to exact `16×16` inner tile from `atlas_padded.png` for every block ID `1..33`; returns `null` for `UDARA`)

- [ ] **Step 1: Fast-forward merge M4 into `main` and branch `feat/held-item-assets`**
  Run:
  ```powershell
  git checkout main; git merge --ff-only feat/m4-crafting-rpg-save-audio; git checkout -b feat/held-item-assets; git status --short -b
  ```
  Expected: On branch `feat/held-item-assets` at `de0bc0f`; `Cargo.lock` untouched.

- [ ] **Step 2: Write failing test `tests/test_item_assets.gd` and register in `tests/run_tests.gd`**
  Assert:
  - `test_all_18_sprite_items_have_valid_16x16_images`: every sprite item returns non-null `16×16` `Image` with non-zero opaque pixels.
  - `test_all_blocks_and_gear_return_valid_icons`: every ID in `BlockRegistry.all_creative_items()` + `ItemCatalog.all_gear_ids()` returns non-null `Texture2D` from `ItemAssetRegistry.get_item_icon(id)`, while `UDARA` returns `null`.

- [ ] **Step 3: Run tests to verify RED**
  Expected: FAIL loading `item_asset_registry.gd`.

- [ ] **Step 4: Implement `tools/generate_item_assets.py`, generate assets, and implement `scripts/core/item_asset_registry.gd`**
  Run: `python tools/generate_item_assets.py --self-check`
  Expected: `OK: 18 item pixel-art assets verified (16x16 RGBA)`.

- [ ] **Step 5: Run full test suite to verify GREEN & commit**
  Expected: All suites pass, `0 failed`.
  Commit: `feat(assets): generate 18 item pixel-art sprites and add ItemAssetRegistry`

---

### Task 2: `ItemMeshBuilder` (3D Mini-Block, 3D Extruded 1px Voxel Sprite, & Bare Arm)

**Files:**
- Create: `scripts/core/item_mesh_builder.gd`
- Create: `tests/test_item_mesh_builder.gd`
- Modify: `tests/run_tests.gd`

**Interfaces:**
- Consumes: `BlockRegistry`, `ItemAssetRegistry`.
- Produces in `ItemMeshBuilder` (`res://scripts/core/item_mesh_builder.gd`):
  - `static func build_block_mesh(block_id: int, size: float = 0.34) -> ArrayMesh` — 6-face mini-cube using exact `BlockRegistry.tile_uv_rect(get_face_tile(block_id, dir))` per face, right-handed CW winding matching Godot 4 normals.
  - `static func build_extruded_sprite_mesh(img: Image, size: float = 0.48, thickness: float = 0.032) -> ArrayMesh` — 3D Minecraft-style extruded `16×16` voxel mesh: front (`+Z`) + back (`-Z`) quad per opaque pixel (`alpha >= 0.5`) plus side rim quads (`±X`, `±Y`) ONLY where neighbor pixel is transparent/out-of-bounds, exact pixel-center UVs, CW front winding matching normals.
  - `static func build_bare_arm_mesh() -> ArrayMesh` — Nusantara voxel right forearm + woven sleeve cuff (colored via vertex colors so no extra texture needed).

- [ ] **Step 1: Write failing test `tests/test_item_mesh_builder.gd` and register in `tests/run_tests.gd`**
  Assert:
  - `test_block_mesh_has_6_faces_and_valid_cw_winding`: `build_block_mesh(RUMPUT)` produces 1 surface with `36` vertices (`12` triangles) and every triangle satisfies `(v1 - v0).cross(v2 - v0).dot(normal) < 0.0`.
  - `test_extruded_sprite_mesh_culls_interior_sides_and_valid_cw_winding`: a `2×1` opaque test image produces exact `10` quads (`60` vertices: 2 front + 2 back + 6 outer rim, NOT 8 rim because interior edge is culled) and every triangle satisfies Godot 4 CW winding; real `BELIUNG_PUSAKA` sprite builds non-empty valid mesh.
  - `test_bare_arm_mesh_valid`: `build_bare_arm_mesh()` produces non-empty CW mesh with vertex colors.

- [ ] **Step 2: Run tests to verify RED**
  Expected: FAIL loading `item_mesh_builder.gd`.

- [ ] **Step 3: Implement `scripts/core/item_mesh_builder.gd`**

- [ ] **Step 4: Run full test suite to verify GREEN & commit**
  Expected: All suites pass, `0 failed`.
  Commit: `feat(viewmodel): add ItemMeshBuilder for 3D blocks, extruded sprites, and bare arm`

---

### Task 3: `HeldItemViewmodel` (Smart Nusantara Hand, Rarity Glow, & Full Animations)

**Files:**
- Create: `scripts/player/held_item_viewmodel.gd`
- Create: `tests/test_held_item_viewmodel.gd`
- Modify: `tests/run_tests.gd`

**Interfaces:**
- Consumes: `BlockRegistry`, `ItemCatalog`, `ItemAssetRegistry`, `ItemMeshBuilder`, `Inventory`, `VoxelInteractor`, `PlayerController`.
- Produces in `HeldItemViewmodel` (`res://scripts/player/held_item_viewmodel.gd`, `extends Node3D`):
  - Exports: `player_body: CharacterBody3D`, `inventory: Node`, `interactor: Node3D`.
  - `static func resolve_display_item(hotbar_slot: Dictionary, equipment: Dictionary, target_block_id: int, is_mining: bool) -> Dictionary` — returns `{item_id: int, rarity: int, mode: String}` (`"tool"` | `"block"` | `"sprite"` | `"arm"`):
    1. If `target_block_id != UDARA` and preferred tool is `TOOL_PICKAXE` and `equipment.pickaxe.block_id != UDARA` (when `is_mining` or hotbar is empty or hotbar holds non-placeable/non-edible or targeting breakable rock) -> return equipped `pickaxe`! Specifically: when `is_mining` OR (`hotbar_slot.block_id == UDARA`) OR (`target_block_id` matches preferred tool kind and `not BlockRegistry.is_edible(hotbar_id)` while holding empty/non-building? Simpler & super clear: if `is_mining` -> always pull matching equipped tool; if not mining and `hotbar_slot` has a block/food/gear -> show `hotbar_slot`; if `hotbar_slot` is empty -> show matching equipped tool for `target_block_id`, else equipped `pickaxe`, else equipped `axe`, else bare `"arm"`!).
       *Wait — check user's Q3 wording:* "saat slot hotbar kosong ATAU saat sedang mengarah/menggali batu/kayu dengan Beliung/Kapak terpasang di Equipment, tangan otomatis mengeluarkan Beliung/Kapak yang sesuai". Let's honor that accurately:
       - If `is_mining` (holding LMB on a block) OR (`hotbar_id == UDARA`): pick matching equipped `pickaxe`/`axe` for `target_block_id` -> else if `hotbar_id == UDARA` fall back to equipped `pickaxe` -> `axe` -> bare `"arm"`.
       - Also if looking at a stone/ore (`TOOL_PICKAXE`) with `Beliung` equipped OR looking at a log/bamboo (`TOOL_AXE`) with `Kapak` equipped AND `hotbar_id == UDARA` -> auto-pulls the matching tool immediately! (When holding a building block like `Papan Kayu` in hotbar, looking at stone still shows `Papan Kayu` so you know what RMB will place, and the instant you press/hold LMB to mine it, your hand swings out your equipped `Beliung`!).
  - Public triggers: `trigger_swing() -> void`, `trigger_consume() -> void`, `get_displayed_item_id() -> int`, `get_displayed_rarity() -> int`, `get_mesh_cache_size() -> int`.
  - Animations in `_process(delta)`: idle breathing bob, horizontal velocity walk/sprint figure-8 sway, equip pop-up interpolation on item change, swing arc (`0.22s`), consume bob (`0.30s`), subtle pulsing emission glow for `RARITY_LANGKA` (blue) & `RARITY_PUSAKA` (gold).
  - Shadow casting OFF (`GeometryInstance3D.SHADOW_CASTING_SETTING_OFF`), positioned safely past camera near plane (`Vector3(0.36, -0.30, -0.56)`).

- [ ] **Step 1: Write failing test `tests/test_held_item_viewmodel.gd` and register in `tests/run_tests.gd`**
  Assert:
  - `test_smart_hand_resolves_hotbar_mining_tool_and_bare_arm`:
    - Empty hotbar + no equipment -> `item_id == UDARA`, `mode == "arm"`.
    - Empty hotbar + `BELIUNG_BESI` equipped -> shows `BELIUNG_BESI`.
    - Empty hotbar + both `BELIUNG_BESI` & `KAPAK_BATU` equipped + targeting `KAYU_TROPIS` -> switches to `KAPAK_BATU`.
    - Holding `PAPAN_KAYU` in hotbar (not mining) -> shows `PAPAN_KAYU` (`mode == "block"`).
    - Holding `PAPAN_KAYU` in hotbar + `is_mining == true` on `BATU` with `BELIUNG_BESI` equipped -> auto-switches to `BELIUNG_BESI` (`mode == "tool"`).
    - Holding `NASI_PANGGANG` in hotbar -> shows `NASI_PANGGANG` (`mode == "sprite"`).
  - `test_viewmodel_caches_meshes_and_animates_cleanly`: instancing `HeldItemViewmodel`, updating across block/sprite/tool/arm switches, triggering `trigger_swing()` & `trigger_consume()`, stepping `_process(0.05)` 10 times produces finite transforms, `cast_shadow == SHADOW_CASTING_SETTING_OFF`, and caches meshes without unbounded growth.

- [ ] **Step 2: Run tests to verify RED**
  Expected: FAIL loading `held_item_viewmodel.gd`.

- [ ] **Step 3: Implement `scripts/player/held_item_viewmodel.gd`**

- [ ] **Step 4: Run full test suite to verify GREEN & commit**
  Expected: All suites pass, `0 failed`.
  Commit: `feat(viewmodel): add HeldItemViewmodel with Smart Nusantara Hand and animations`

---

### Task 4: Pixel-Art Icons in `HudController` (Hotbar, Bag, Creative Catalog, Craft & Equipment)

**Files:**
- Modify: `scripts/player/hud_controller.gd`
- Modify: `tests/test_hud_m4.gd`

**Interfaces:**
- Consumes: `ItemAssetRegistry.get_item_icon(item_id: int)`.
- Produces in `HudController`:
  - Hotbar 8 slots: each slot holds a `24×24` `TextureRect` (`TEXTURE_FILTER_NEAREST`, `STRETCH_KEEP_ASPECT_CENTERED`) alongside compact clipped label (`clip_text = true`), keeping exact `96×46` panel bounds (no overflow!).
  - Bag 32 slot buttons, Creative Catalog buttons, and Equipment 4 slot buttons: set `btn.icon = ItemAssetRegistry.get_item_icon(bid)`, `btn.expand_icon = true`, `btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST`.
  - Craft & Tempa 17 recipe rows: add a `24×24` `TextureRect` icon (`TEXTURE_FILTER_NEAREST`) at the start of each row showing the crafted output item/block.
  - Test helper: `has_hotbar_and_craft_icons_for_test() -> bool`.

- [ ] **Step 1: Add failing test in `tests/test_hud_m4.gd`**
  Assert:
  - `test_hud_renders_pixel_art_icons_in_hotbar_bag_craft_and_equip`: adds `BATU`, `NASI_PANGGANG`, and `BELIUNG_PUSAKA` (equipped) to `Inventory`, opens Bag/Craft/Equipment tabs, and verifies hotbar slot `TextureRect` has non-null texture, Bag button has non-null `icon`, Craft rows have non-null output icon textures, Equipment button has non-null `icon`, AND `_bag_panel` still clears hotbar at `1152×648`.

- [ ] **Step 2: Run tests to verify RED**
  Expected: FAIL on missing `has_hotbar_and_craft_icons_for_test()`.

- [ ] **Step 3: Implement pixel-art icons across Hotbar, Bag, Creative Catalog, Craft & Tempa, and Equipment in `scripts/player/hud_controller.gd`**

- [ ] **Step 4: Run full test suite to verify GREEN & commit**
  Expected: All suites pass (including `test_hud_layout_no_overlaps_at_1152x648` and `test_bag_panel_clears_hotbar_at_1152x648`), `0 failed`.
  Commit: `feat(ui): display 16x16 pixel-art item icons in hotbar, bag, craft, and equipment`

---

### Task 5: Wire `HeldItemViewmodel` into `main.tscn`/`main.gd`, Full Verification, & `pro` Review

**Files:**
- Modify: `scripts/player/voxel_interactor.gd` (`get_targeted_block_id() -> int`, `is_mining() -> bool`, `signal swing_triggered()`)
- Modify: `scenes/main.tscn` (add `HeldItemViewmodel` under `Player/Camera3D`, set `Camera3D.near = 0.05`)
- Modify: `scripts/main.gd` (connect `mining_hit`, `block_mined`, `block_placed`, `swing_triggered`, `food_eaten`, `water_drunk` to `held_item_viewmodel`)
- Modify: `tests/test_held_item_viewmodel.gd` (add live `main.tscn` integration test verifying `Player/Camera3D/HeldItemViewmodel` mounts and responds to inventory & swing events)

- [ ] **Step 1: Add failing integration test in `tests/test_held_item_viewmodel.gd`**
  Assert:
  - `test_main_scene_mounts_and_wires_held_item_viewmodel`: instantiates `scenes/main.tscn`, verifies `Player/Camera3D/HeldItemViewmodel` exists, adds `MEJA_TEMPA` to slot 0, steps viewmodel `_process(0.05)`, verifies `get_displayed_item_id() == MEJA_TEMPA`, emits `food_eaten` / `block_placed` without errors.

- [ ] **Step 2: Run tests to verify RED**
  Expected: FAIL on missing `Player/Camera3D/HeldItemViewmodel` in `main.tscn`.

- [ ] **Step 3: Wire `voxel_interactor.gd`, `scenes/main.tscn`, and `scripts/main.gd`**

- [ ] **Step 4: Run complete verification battery**
  ```powershell
  python tools/generate_atlas.py --self-check
  python tools/generate_item_assets.py --self-check
  python tools/generate_sfx.py --self-check
  & "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft --script res://tests/run_tests.gd
  & "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft --quit-after 300
  ```
  Verify `0 failed`, `STRESS_EXIT=0`, and `0` errors in `%APPDATA%\Godot\app_userdata\OurCraft\logs\godot.log`.

- [ ] **Step 5: Commit & Fresh `pro` Whole-Branch Review**
  Commit: `feat(viewmodel): mount HeldItemViewmodel in main scene and wire animations`
  Run 1 fresh `pro` whole-branch review (`main..HEAD`) + single TDD fix pass if needed.
