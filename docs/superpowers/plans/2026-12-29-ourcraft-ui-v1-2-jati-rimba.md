# OurCraft UI v1.2 (Jati-Rimba & Kuningan Antik) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Overhaul OurCraft's UI skin and layout to the **Jati-Rimba & Kuningan Antik** theme (Tatsu *AFTER* 3-column inventory + Qian Kun unified bottom dock), optimize block-breaking responsiveness, render pooled 3D visible item drops, and add interactive animations for every player process.

**Architecture:** `generate_ui_assets.py` emits 25 deterministic `16×16` RGBA textures plus 1 `32×48` `player_paperdoll.png` loaded via `UiTheme`. `Inventory` gains a pure deterministic `sort_storage_slots()` method covering slots `8..31`. `HudController` adopts the unified bottom dock (`86 px` total height), the `960×480` 3-column Menu `E`, unified `header_bar` styling, and UI micro-animations. `BlockRegistry` + `VoxelInteractor` tune break speed and cooldowns, a pooled `DroppedItemManager` (`MAX_DROPS = 48`, zero `RigidBody3D`, optional `"drops"` save key) renders mergeable world pickups, and `EffectsManager` / `HeldItemViewmodel` / `main.gd` wire interactive visual feedback across every action.

**Tech Stack:** Godot 4.4.1 (GDScript, `gl_compatibility`, `1152×648`), Python 3.13 + Pillow 12.2, headless `SceneTree` runner (`res://tests/run_tests.gd`).

**Spec:** [2026-12-29-ourcraft-ui-v1-2-jati-rimba-design.md](../specs/2026-12-29-ourcraft-ui-v1-2-jati-rimba-design.md)

## Global Constraints

- Engine: Godot `4.4.1` (`C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe`), `gl_compatibility`, `1152×648`, Intel(R) UHD Graphics.
- Bahasa Indonesia copy throughout; crisp `0 px` corner radius and `CanvasItem.TEXTURE_FILTER_NEAREST`.
- Headless PNG loading: ALWAYS `Image.load(ProjectSettings.globalize_path(res_path))` before `ResourceLoader` fallback.
- Preserve existing `UiTheme` color constant names (`COLOR_JATI`, `COLOR_EMAS`, etc.) and `HudController` public signals/methods/test hooks (`get_bag_tab()` indices `0=Tas`, `1=Craft`, `2=Skill`, `_equip_buttons` keys `pickaxe/axe/shovel/head/body`, `_bag_buttons.size() == 32` all `FOCUS_NONE`).
- Hard `1152×648` bounds: unified bottom dock `offset_top = -96`, `offset_bottom = -10` (`y = 552..638`); Menu `E` / `Peti` / `Tungku` `offset_bottom = 200` (`y = 524 < 552`); Menu `E` width `960 px` (`offset_left = -480`, `offset_right = 480`); `_hint_label.offset_top >= 44.0`; `_warning_banner.offset_top >= hint_top + 22.0`.
- Zero per-frame `StyleBoxFlat` allocations in `_process()`.
- Never touch untracked `Cargo.lock`; do not merge to `main` without explicit user approval.
- Shell: Windows PowerShell 5.1 (`;` and `$LASTEXITCODE`, never `&&`/`||`).

## Review Focus

1. **Hotbar untouched & zero item loss on `URUTKAN →`:** sorting storage slots `8..31` must never alter hotbar `0..7`, never drop or duplicate items, must merge identical stackable items up to `_Items.get_max_stack()`, and must preserve gear `rarity`/`passive` metadata. *(Pinned in Task 2)*
2. **Radial Equipment always wired & synced:** equipping from `Tas` or unequipping from the left-column radial ring must immediately update the ring, `PASIF AKTIF` sockets, `STATS`, and tooltips (`is_equipped = true`) across all 3 tabs without stale tooltips or missing `"shovel"` slot. *(Pinned in Task 4)*
3. **Dock & Menu `E` clearance at `1152×648`:** slim `_stats_panel` must sit flush above `_hotbar_dock` with zero overlap, Menu `E` (`960×480`), `Peti`, and `Tungku` must clear dock top (`y = 552`), and compact `496 px` Craft rows must not clip or overflow `Buat`/`Tempa` buttons horizontally. *(Pinned in Task 3 & Task 4)*
4. **Mini menu dock & `dock_medallion` safety:** clicking `Tas`/`Craft`/`Skill`/`Pause` icons or the `dock_medallion` badge must route cleanly through modal rules (never opening Menu `E` behind `Pause` or leaving mouse/tooltip stuck), and `dock_medallion` badge count (`used/32`) must stay live on every inventory edit. *(Pinned in Task 3)*
5. **No broken textures or headless warnings:** `generate_ui_assets.py --self-check` must verify all 25 `16×16` RGBA textures + `32×48` `player_paperdoll.png`, and `main.tscn --headless --quit-after 300` must exit `0` with `LOG_ISSUES=0`. *(Pinned in Task 1 & Task 8)*
6. **Zero drop loss & no `RigidBody3D` stutter:** `DroppedItemManager` pool must stay strictly `<= 48` nodes, merge matching stacks within `1.5 m`, auto-grant overflow drops into `inventory` when the pool is full, skip magnet pull when bag is full, and survive save/load via optional `"drops"` (old saves lacking `"drops"` still load cleanly). *(Pinned in Task 7)*
7. **Snappy break cadence without bypassing Option B gates:** lowering hardness & cooldowns must never let bare hands break Tier-1+ `KAYU_*` / `BATU` / ores or break non-empty `PETI_KAYU`/`TUNGKU`. *(Pinned in Task 6)*

---

## File Structure

- **Modify:** `tools/generate_ui_assets.py`, `assets/textures/ui/*.png` (5 re-themed + 11 new)
- **Modify:** `scripts/core/ui_theme.gd`, `scripts/core/block_registry.gd`, `scripts/core/save_manager.gd`
- **Modify:** `scripts/player/inventory.gd`, `scripts/player/voxel_interactor.gd`, `scripts/player/held_item_viewmodel.gd`, `scripts/player/hud_controller.gd`
- **Create:** `scripts/world/dropped_item_manager.gd`
- **Modify:** `scripts/world/effects_manager.gd`, `scripts/main.gd`, `scenes/main.tscn`
- **Create:** `tests/test_dropped_item_manager.gd`
- **Modify:** `tests/run_tests.gd`, `tests/test_ui_assets.gd`, `tests/test_inventory.gd`, `tests/test_hud_m4.gd`, `tests/test_voxel_interactor.gd`, `tests/test_held_item_viewmodel.gd`, `tests/test_effects_manager.gd`, `tests/test_save_manager.gd`

---

### Task 1: Asset Pixel-Art "Jati-Rimba & Kuningan Antik" (`generate_ui_assets.py` & `UiTheme`)

**Files:**
- Modify: `tools/generate_ui_assets.py`, `assets/textures/ui/*.png`
- Modify: `scripts/core/ui_theme.gd`
- Test: `tests/test_ui_assets.gd`

**Interfaces:**
- Produces in `UiTheme`:
  - Color constants: `COLOR_RIMBA`, `COLOR_RIMBA_HI`, `COLOR_CHARCOAL`, `COLOR_SLOT_SLATE`, `COLOR_SLOT_SLATE_HI`, `COLOR_KUNINGAN`, `COLOR_KUNINGAN_DIM`, `COLOR_OUTLINE` (plus aligned existing aliases `COLOR_JATI`, `COLOR_JATI_MID`, `COLOR_CANDI`, `COLOR_EMAS`, `COLOR_EMAS_DIM`, `COLOR_BAR_BG`, `COLOR_BORDER_DARK`).
  - `UI_ASSETS` (`25` `16×16` keys: 15 existing + `header_bar`, `slot_socket`, `dock_frame`, `dock_divider`, `dock_medallion`, `tab_tas`, `tab_craft`, `tab_equip`, `tab_skill`, `tab_pause`).
  - `static func get_paperdoll_texture() -> Texture2D` (loads `res://assets/textures/ui/player_paperdoll.png`, `32×48` RGBA, headless-first via `_load_png_image()`).

- [ ] **Step 1: Update & extend `tests/test_ui_assets.gd`**
  - Update `test_ui_theme_loads_all_25_textures()` asserting `_UiTheme.UI_ASSETS.size() == 25`, every texture non-null and `16×16`.
  - Add `test_paperdoll_and_jati_rimba_tokens()` asserting `get_paperdoll_texture()` is non-null and `32×48`, and `COLOR_RIMBA.g > COLOR_RIMBA.r`, `COLOR_KUNINGAN.r > COLOR_KUNINGAN.b`, and `make_nine_patch_style("dock_frame", 4, 6)` + `make_nine_patch_style("header_bar", 4, 6)` return `StyleBoxTexture`.
- [ ] **Step 2: Run tests to verify RED**
  - Run: `& "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft --script res://tests/run_tests.gd`
  - Expected: FAIL (`Expected 25 UI_ASSETS entries, got 15` / missing `get_paperdoll_texture`).
- [ ] **Step 3: Implement `tools/generate_ui_assets.py` & regenerate PNGs**
  - Re-theme `panel_frame`, `slot_idle`, `slot_active`, `slot_hover`, `pill_dark` to deep forest-green (`#1B3120`), antique brass (`#D4AF52`/`#927433`), charcoal (`#0D1110`), recessed slate (`#2D3233`/`#444B4D`), and `#050708` outline (keeping 10 existing HUD icons byte-identical).
  - Add 10 deterministic `16×16` RGBA builders (`header_bar`, `slot_socket`, `dock_frame`, `dock_divider`, `dock_medallion`, `tab_tas`, `tab_craft`, `tab_equip`, `tab_skill`, `tab_pause`) + 1 `32×48` RGBA Nusantara adventurer silhouette (`player_paperdoll.png`: warm skin, caping/headband accent, woven vest, sarung/trousers, dark outline).
  - Update `--self-check` to verify all `25` `16×16` PNGs AND `player_paperdoll.png` (`32×48` RGBA, non-empty, transparent corners, crisp palette).
  - Run `python tools/generate_ui_assets.py` then `python tools/generate_ui_assets.py --self-check`.
- [ ] **Step 4: Update `scripts/core/ui_theme.gd`**
  - Add new color constants, align existing aliases, add the 10 keys to `UI_ASSETS`, and add `get_paperdoll_texture()`.
- [ ] **Step 5: Run `--self-check` + full `tests/run_tests.gd` to verify GREEN**
  - Expected: `OK: 26 UI pixel-art assets verified (25x 16x16 + 1x 32x48 RGBA)`, `0 failed`.
- [ ] **Step 6: Commit**
  - `git add tools/generate_ui_assets.py assets/textures/ui scripts/core/ui_theme.gd tests/test_ui_assets.gd; git commit -m "feat(ui-v1.2): add Jati-Rimba palette, 10 new 16x16 dock/tab textures, and 32x48 paperdoll"`

---

### Task 2: `Inventory.sort_storage_slots()` (Merge & Sort Slots `8..31`, Preserving Hotbar `0..7`)

**Files:**
- Modify: `scripts/player/inventory.gd`
- Test: `tests/test_inventory.gd`

**Interfaces:**
- Produces in `Inventory`:
  - `func sort_storage_slots() -> bool` (merges identical stackable items in `8..31` up to `_Items.get_max_stack(id)`, preserves gear `rarity`/`passive` metadata, sorts non-empty entries deterministically by `(group_rank: 0=gear, 1=utility/non-block, 2=food, 3=block; then block_id ascending; then rarity descending; then count descending)`, compacts empty slots to the end, leaves hotbar `0..7` untouched, emits `inventory_changed` once if order/counts changed, returns `true` if changed else `false`).

- [ ] **Step 1: Add `test_sort_storage_slots_merges_preserves_hotbar_and_metadata()` to `tests/test_inventory.gd`**
  - Seed hotbar slot `0` (`PASIR x5`) and slot `7` (`BATU x3`), plus fragmented storage slots `8..31` (`BATU x10`, empty, `BELIUNG_BESI` `RARITY_LANGKA`/`PASSIVE_NONE`, `BATU x60`, `NASI_PANGGANG x4`, `BELIUNG_PUSAKA` `RARITY_PUSAKA`/`PASSIVE_BELIUNG_BARA`, `TABUNG_AIR x1`, `TABUNG_AIR x1`).
  - Call `inv.sort_storage_slots()`.
  - Assert hotbar `0` and `7` unchanged, gear appears before non-block/food/blocks, `BELIUNG_PUSAKA` metadata intact, `BATU` merged into `64` + `6` (total `70`), both `TABUNG_AIR` kept separate (max stack `1`), total item counts conserved, and second call returns `false`.
- [ ] **Step 2: Run tests to verify RED**
  - Expected: FAIL (`Nonexistent function 'sort_storage_slots'`).
- [ ] **Step 3: Implement `sort_storage_slots()` in `scripts/player/inventory.gd`**
- [ ] **Step 4: Run full `tests/run_tests.gd` to verify GREEN**
  - Expected: `0 failed`.
- [ ] **Step 5: Commit**
  - `git add scripts/player/inventory.gd tests/test_inventory.gd; git commit -m "feat(inventory): add deterministic sort_storage_slots preserving hotbar 0..7"`

---

### Task 3: Unified Bottom Dock (*Qian Kun* Nusantara) in `HudController`

**Files:**
- Modify: `scripts/player/hud_controller.gd`
- Test: `tests/test_inventory.gd`, `tests/test_hud_m4.gd`

**Interfaces:**
- Consumes: `UiTheme` (`dock_frame`, `dock_divider`, `dock_medallion`, `tab_tas`, `tab_craft`, `tab_skill`, `tab_pause`, `_style_slot_langka`, `_style_slot_pusaka`).
- Produces on `HudController`:
  - `_hotbar_dock: PanelContainer` (`offset_left = -345`, `offset_right = 345`, `offset_top = -72`, `offset_bottom = -10`).
  - `_stats_panel: PanelContainer` (`offset_left = -345`, `offset_right = 345`, `offset_top = -96`, `offset_bottom = -72`, single horizontal row of 5 slim survival meters: `hp`, `lapar`, `haus`, `suhu` + short status, `stamina`).
  - `_dock_menu_buttons: Dictionary` (keys `"tas"`, `"craft"`, `"skill"`, `"pause"`, all `FOCUS_NONE`).
  - `_dock_bag_medallion: Button` + `_dock_bag_count_label: Label` (`"%d/32"` updated inside `_refresh_slots()`).
  - Helper `func get_dock_bag_badge_text_for_test() -> String`, `func get_hotbar_dock_offset_top_for_test() -> float`, `func trigger_dock_button_for_test(key: String) -> void`.
  - `_slot_panels` apply cached rarity `StyleBox` (`_style_slot_langka`/`_style_slot_pusaka`) on hotbar items when inactive (and keep `_style_slot_active` gold frame when selected!).

- [ ] **Step 1: Update `tests/test_inventory.gd::test_hud_layout_no_overlaps_at_1152x648` and add dock test in `tests/test_hud_m4.gd`**
  - In `test_inventory.gd`: assert `_stats_panel.offset_bottom <= hud.get_hotbar_dock_offset_top_for_test()`, `_stats_panel.offset_top >= -100.0`, `_hint_label.offset_top >= 44.0`, `_warning_banner.offset_top >= hint_top + 22.0`.
  - In `test_hud_m4.gd`: add `test_qian_kun_unified_dock_menu_badge_and_rarity()` asserting `_dock_menu_buttons` (`tas`, `craft`, `skill`, `pause`) all `FOCUS_NONE`, clicking `"craft"` opens Menu `E` tab `1`, clicking `"pause"` opens Pause (and clicking `"tas"` while Pause open does NOT open Menu `E` behind Pause), `get_dock_bag_badge_text_for_test()` tracks used slot count (`"2/32"`), and inactive `RARITY_PUSAKA` hotbar slot uses `_style_slot_pusaka`.
- [ ] **Step 2: Run tests to verify RED**
  - Expected: FAIL (`get_hotbar_dock_offset_top_for_test` / dock controls missing).
- [ ] **Step 3: Implement unified Qian Kun bottom dock in `scripts/player/hud_controller.gd`**
  - Keep `_slot_panels`, `_slot_icons`, `_slot_labels` arrays (`size == 8`), `clip_text = true`, empty slot clean, and zero per-frame `StyleBoxFlat` allocations.
  - Shift `_active_block_label` to `offset_top = -126, offset_bottom = -102` and `_toast_box` to `offset_bottom = -104`.
- [ ] **Step 4: Run full `tests/run_tests.gd` to verify GREEN**
  - Expected: `0 failed`.
- [ ] **Step 5: Commit**
  - `git add scripts/player/hud_controller.gd tests/test_inventory.gd tests/test_hud_m4.gd; git commit -m "feat(hud): replace floating bars with Qian Kun Nusantara unified bottom dock"`

---

### Task 4: 3-Column Menu `E` (*Tatsu AFTER* Radial Equipment + Vertical Tabs + Tas/Craft/Skill)

**Files:**
- Modify: `scripts/player/hud_controller.gd`
- Test: `tests/test_hud_m4.gd`

**Interfaces:**
- Consumes: `UiTheme.get_paperdoll_texture()`, `header_bar`, `slot_socket`, `tab_tas`, `tab_craft`, `tab_skill`, `Inventory.sort_storage_slots()`.
- Produces in `HudController`:
  - `_bag_panel` bounds: `offset_left = -480`, `offset_right = 480`, `offset_top = -280`, `offset_bottom = 200` (`960×480`, `y = 44..524`, strictly `< 552.0`).
  - `_build_header_bar(parent, icon_key, title_text, subtitle_text, close_cb)` reusable helper.
  - Always-visible left column (`252 px`): 3 passive `slot_socket` badges (`_passive_socket_buttons`), drawn radial ring + `player_paperdoll` (`96×144`, `NEAREST`) + 5 labeled `slot_socket` equip buttons in `_equip_buttons` (`"head"`, `"pickaxe"`, `"axe"`, `"shovel"`, `"body"`), compact `_equip_summary_label`.
  - Middle column (`172 px`): live `STATS` panel (`_menu_stat_labels` dict for `hp/hunger/thirst/temp/stamina` updated in `_refresh_survival_bars()` and `_refresh_all_panels()`), vertical labeled category tabs `_tab_buttons` (`0: TAS`, `1: CRAFT`, `2: SKILL`, gold highlight via `_apply_active_toggle_style`), and bottom `URUTKAN →` button (`_sort_btn`, calling `inventory.sort_storage_slots()` + flashing/toasting `"Tas dirapikan"`).
  - Right column (`expand_fill`, `~496 px`): Tab `0` (`8×3` storage `8..31` + brass divider + `HOTBAR (1–8)` + `8×1` hotbar `0..7` + scrollable Creative Catalog below when active), Tab `1` (`CRAFT & TEMPA` sized cleanly for `496 px` without overflowing `Buat`/`Tempa`), Tab `2` (`SKILL` XP bars & level bonuses).
  - Helper `func get_bag_panel_width_for_test() -> float`, `func trigger_sort_button_for_test() -> void`, `func get_passive_socket_count_for_test() -> int`, `func are_craft_buttons_inside_panel_for_test() -> bool`.

- [ ] **Step 1: Add 3-column Menu `E` assertions in `tests/test_hud_m4.gd`**
  - Add `test_tatsu_three_column_menu_radial_equip_stats_and_sort()`:
    - Verify width `== 960.0` and `324.0 + get_bag_panel_offset_bottom_for_test() < 552.0`.
    - Verify all 5 `_equip_buttons` (`head`, `pickaxe`, `axe`, `shovel`, `body`) stay visible on tabs `0`, `1`, and `2`, and equipping `BELIUNG_PUSAKA` with `PASSIVE_BELIUNG_BARA` populates a passive socket (`get_passive_socket_count_for_test() >= 1`).
    - Verify vertical tab `1` keeps gold highlight (`font_disabled_color`), `are_craft_buttons_inside_panel_for_test()` holds, and clicking `URUTKAN →` sorts storage `8..31` while leaving hotbar `0..7` intact.
    - Verify `_menu_stat_labels["hp"]` updates when `survival_stats` changes.
  - Keep existing `test_five_slot_equipment_shovel_and_catalog_names()`, `test_forge_queue_double_click_guard_and_close_mid_forge()`, and `test_bag_tabs_and_forge_panel_open()` green.
- [ ] **Step 2: Run tests to verify RED**
  - Expected: FAIL (`get_bag_panel_width_for_test` / 3-column controls missing).
- [ ] **Step 3: Implement 3-column Menu `E` in `scripts/player/hud_controller.gd`**
  - Draw the radial ring using a tiny `Control` subclass or `draw` lambda (`draw_arc` + subtle spoke lines to the 5 sockets).
  - Keep recipe rows inside Tab `1` clean and narrow (`icon 24px`, `name 118px`, `ing_box expand_fill` wrapping/clipping cleanly, `btn 66px`) so buttons never push past the `496 px` right column edge!
  - Ensure Creative Catalog scroll fits inside the remaining right-column height without pushing `_bag_panel` past `offset_bottom = 200`.
- [ ] **Step 4: Run full `tests/run_tests.gd` to verify GREEN**
  - Expected: `0 failed`.
- [ ] **Step 5: Commit**
  - `git add scripts/player/hud_controller.gd tests/test_hud_m4.gd; git commit -m "feat(hud): redesign Menu E into Tatsu-style 3-column layout with radial equip and sort"`

---

### Task 5: Unified `header_bar` Restyle (`Peti`, `Tungku`, `Pause`, Cards & Pills)

**Files:**
- Modify: `scripts/player/hud_controller.gd`
- Test: `tests/test_hud_m4.gd`

- [ ] **Step 1: Extend `tests/test_hud_m4.gd` assertions for unified theme**
  - Assert `Peti Kayu`, `Tungku`, and `Pause` panels stay inside `y = 524 < 552.0` (Pause centered), use `header_bar` styling (`StyleBoxTexture`), and `Hasil Tempa Card`, `Tooltip`, and `_clock_panel` match the Jati-Rimba palette with `0 px` corners.
- [ ] **Step 2: Run tests to verify RED**
  - Expected: FAIL on `header_bar` texture check on `Peti`/`Tungku`/`Pause`.
- [ ] **Step 3: Restyle `Peti Kayu`, `Tungku`, `Pause`, `Hasil Tempa Card`, `Tooltip`, clock pill, hint bar, creative badge, warning banner, toast pills, and recipe rows in `scripts/player/hud_controller.gd`**
  - Route `Peti Kayu`, `Tungku`, and `Pause` titles through `_build_header_bar()` (with crisp `×` close button, matching icons, and subtle muted subtitles).
  - Switch panel/row/bar backgrounds to `_UiTheme.COLOR_CHARCOAL` / `_UiTheme.COLOR_RIMBA` / `_UiTheme.COLOR_KUNINGAN_DIM` with `0 px` radius (keeping cached rarity `StyleBox` reuse in `_update_furnace_live_ui()`!).
- [ ] **Step 4: Run full `tests/run_tests.gd` to verify GREEN**
  - Expected: `0 failed`.
- [ ] **Step 5: Commit**
  - `git add scripts/player/hud_controller.gd tests/test_hud_m4.gd; git commit -m "feat(hud): unify Chest, Furnace, Pause, cards, and HUD pills under Jati-Rimba theme"`

---

### Task 6: Block-Breaking Speed Optimization & Crack-Box Feedback

**Files:**
- Modify: `scripts/core/block_registry.gd`, `scripts/player/voxel_interactor.gd`
- Test: `tests/test_item_catalog.gd`, `tests/test_voxel_interactor.gd`

**Interfaces:**
- Produces in `BlockRegistry`: tuned `get_hardness()` values from spec §6.1 (`OBOR_BAMBU`/`SEMAK_KERING = 0.05`, soil/flora `0.11`, `KACA = 0.20`, `DINDING_BILIK`/`ATAP_RUMBIA = 0.28`, `KAYU_*`/`PAPAN_*`/wood stations `0.42`, `BATU`/stone stations `0.58`, ores/coal `0.78`, `OBSIDIAN`/`BATU_PUSAKA = 1.45`).
- Produces in `VoxelInteractor`:
  - Hold-mine cooldown `0.06`, tap-break cooldown `0.08`, min duration floor `0.05`.
  - Dynamic `mining_hit` cadence: `clampf(_mining_duration * 0.34, 0.10, 0.22)`.
  - Signal `block_placed(bid: int, pos: Vector3i)` (emitted on successful placement so `Task 8` can fire `spawn_place_puff`).
  - Inner crack-box indicator (`_crack_mesh`) inside `TargetHighlight` that scales/darkens with `get_mining_progress()` and hides cleanly when idle.

- [ ] **Step 1: Add failing tests in `tests/test_item_catalog.gd` & `tests/test_voxel_interactor.gd`**
  - Verify tuned hardness ordering & exact values (`BATU == 0.58`, `KAYU_TROPIS == 0.42`, `TANAH == 0.11`, `OBSIDIAN == 1.45`).
  - Verify `compute_break_duration(BATU)` with `BELIUNG_KASAR` is `< 0.55s` (down from `0.83s`), while bare-hand `BATU` and `KAYU_TROPIS` still return `-1.0` (Option B intact!).
  - Verify `_crack_mesh` becomes visible while mining and hides on reset.
  - Verify `block_placed` emits `(bid, place_pos)` on successful placement.
- [ ] **Step 2: Run tests to verify RED**
- [ ] **Step 3: Implement hardness tuning in `block_registry.gd` and cooldown/cadence/crack-box/`block_placed` in `voxel_interactor.gd`**
- [ ] **Step 4: Run full `tests/run_tests.gd` to verify GREEN**
  - Expected: `0 failed`.
- [ ] **Step 5: Commit**
  - `git add scripts/core/block_registry.gd scripts/player/voxel_interactor.gd tests/test_item_catalog.gd tests/test_voxel_interactor.gd; git commit -m "perf(mining): tune block hardness/cooldowns, dynamic hit cadence, and crack-box feedback"`

---

### Task 7: Pooled 3D Visible Block/Item Drops (`DroppedItemManager`) & Atomic Save

**Files:**
- Create: `scripts/world/dropped_item_manager.gd`
- Modify: `scripts/core/save_manager.gd`, `scripts/player/voxel_interactor.gd`
- Create: `tests/test_dropped_item_manager.gd`
- Modify: `tests/run_tests.gd`, `tests/test_save_manager.gd`

**Interfaces:**
- Produces `DroppedItemManager` (`class_name DroppedItemManager extends Node3D`):
  - `const MAX_DROPS: int = 48`, `MERGE_RADIUS: float = 1.5`, `PICKUP_DELAY: float = 0.22`, `MAGNET_RADIUS: float = 2.6`, `PICKUP_RADIUS: float = 0.65`, `DESPAWN_SEC: float = 120.0`.
  - Signals: `item_picked_up(item_id: int, count: int)`.
  - `@export var chunk_manager: Node3D`, `@export var inventory: Node`, `@export var player_body: Node3D`.
  - Methods:
    - `spawn_drop(wpos: Vector3i, item_id: int, count: int = 1, rarity: int = 0, passive_id: int = 0) -> void`
    - `step_drops(delta: float) -> void` (called by `_process(delta)` AND directly in deterministic tests)
    - `reset_all() -> void`
    - `to_dict() -> Array[Dictionary]` and `from_dict(entries: Array) -> void`
    - `get_active_drop_count_for_test() -> int`, `get_pool_size_for_test() -> int`, `get_total_item_count_for_test(item_id: int) -> int`.
- `VoxelInteractor`: adds `@export var dropped_item_manager: Node3D`. When non-null in non-creative `_complete_break()`, spawns drops via `dropped_item_manager.spawn_drop(...)` instead of invisible direct `inventory.add_item(...)`; when `null`, preserves direct `inventory.add_item(...)` for backward compatibility with existing tests.
- `SaveManager`: serializes optional `"drops"` key when `world_refs` has `"dropped_item_manager"`, restores via `from_dict()` (defaulting to `[]` for older saves).

- [ ] **Step 1: Write `tests/test_dropped_item_manager.gd` (register in `tests/run_tests.gd`) and extend `tests/test_save_manager.gd`**
  - Verify pool cap never exceeds `MAX_DROPS = 48`.
  - Verify merging matching stackable drops within `1.5 m` (capped at `get_max_stack()`), keeping gear/utilities separate.
  - Verify overflow safety: spawning drop #49 when all `48` slots hold distinct non-mergeable items auto-grants to `inventory` (zero item loss!).
  - Verify kinematics & pickup: `0.22 s` delay before pickup, voxel ground landing (stops on solid block), magnet pulls when `inventory.has_space_for_item()` is true, stays resting on ground when bag is full, collects on `PICKUP_RADIUS` emitting `item_picked_up`.
  - Verify `to_dict()`/`from_dict()` roundtrip, corrupt entry filtering, and old save without `"drops"` loading cleanly.
  - Verify `VoxelInteractor._complete_break()` spawns 3D drops (`SEMAK_KERING` -> `TONGKAT + SERAT_ALAM`) when `dropped_item_manager` is wired.
- [ ] **Step 2: Run tests to verify RED**
- [ ] **Step 3: Implement `scripts/world/dropped_item_manager.gd`, wire `voxel_interactor.gd` and `save_manager.gd`**
  - Reuse shared `ItemMeshBuilder` mesh cache and unshaded atlas/sprite materials with `SHADOW_CASTING_SETTING_OFF` (zero `RigidBody3D`).
- [ ] **Step 4: Run full `tests/run_tests.gd` to verify GREEN**
  - Expected: `0 failed`.
- [ ] **Step 5: Commit**
  - `git add scripts/world/dropped_item_manager.gd scripts/core/save_manager.gd scripts/player/voxel_interactor.gd tests/test_dropped_item_manager.gd tests/test_save_manager.gd tests/run_tests.gd; git commit -m "feat(drops): add pooled 3D DroppedItemManager with merge, magnet pickup, and save compat"`

---

### Task 8: Interactive Process Animations, Scene Wiring & Full Integrated Verification

**Files:**
- Modify: `scripts/world/effects_manager.gd`, `scripts/player/held_item_viewmodel.gd`, `scripts/player/hud_controller.gd`, `scripts/main.gd`, `scenes/main.tscn`
- Test: `tests/test_effects_manager.gd`, `tests/test_held_item_viewmodel.gd`, `tests/test_hud_m4.gd`, `tests/test_save_manager.gd`

**Interfaces:**
- `EffectsManager`: adds `spawn_place_puff(wpos: Vector3i, color: Color) -> void` and `spawn_smelt_burst(wpos: Vector3i) -> void` (both reuse the existing `MAX_BURST_EMITTERS = 6` pool — zero new emitters!).
- `HeldItemViewmodel`: makes `_consume_t` and `_scoop_t` mutually exclusive and sharpens `trigger_scoop()` dip-and-lift curve so tube filling reads unmistakably.
- `HudController`: adds subtle scale-pop tween helper `_pop_control(ctrl, peak = 1.10, dur = 0.14)` applied to:
  - active hotbar slot on slot switch,
  - `dock_medallion` on `item_added` pickup,
  - mini menu dock buttons on hover/press,
  - radial equip socket + `PASIF AKTIF` socket on equip/unequip,
  - storage slots (cascade pop) on `URUTKAN →`,
  - chest/furnace transfer destination slots,
  - hand-craft button confirmation + furnace output slot pulse on `furnace_output_ready`.
  - Furnace live UI upgrades flame flicker + animated chevron (`›` / `››` / `›››`) while actively smelting (`progress > 0.0`).
- `scenes/main.tscn` + `scripts/main.gd`:
  - Mount `DroppedItemManager` (`load_steps` updated accurately!), wire `chunk_manager`, `inventory`, `player_body`, and `interactor.dropped_item_manager`.
  - Add `"dropped_item_manager": dropped_item_manager` to `_world_refs()`; call `dropped_item_manager.reset_all()` in `load_saved_world()` & `start_new_world()`.
  - Route non-creative `block_physics.blocks_harvested` through `dropped_item_manager.spawn_drop(...)` near the last broken/collapsed anchor (with `SEMAK_KERING` -> `TONGKAT + SERAT_ALAM` mapping).
  - Connect `interactor.block_placed` -> `effects_manager.spawn_place_puff`, `station_store.furnace_output_ready` -> `effects_manager.spawn_smelt_burst`, `dropped_item_manager.item_picked_up` -> subtle pickup SFX + `hud.pulse_dock_medallion()`.
  - Subtle micro camera-recoil nudge on `block_mined` (clamped tiny, resets smoothly, never breaks look pitch).

- [ ] **Step 1: Add failing tests in `test_effects_manager.gd`, `test_held_item_viewmodel.gd`, `test_hud_m4.gd`, `test_save_manager.gd`**
  - `EffectsManager`: `spawn_place_puff()` and `spawn_smelt_burst()` reuse burst pool (`pool == 6`).
  - `HeldItemViewmodel`: `trigger_scoop()` cancels `_consume_t`, `trigger_consume()` cancels `_scoop_t`, camera-space Z stays inside `(-0.35, -0.052)`.
  - `HudController`: `pulse_dock_medallion()`, active hotbar pop, sort cascade triggers cleanly without changing layout bounds or throwing off-tree errors.
  - `test_save_manager.gd`: `main.tscn` mounts & wires `DroppedItemManager`, `_world_refs().has("dropped_item_manager")`, `drops` save/load roundtrip, and `start_new_world()` clears drops cleanly.
- [ ] **Step 2: Run tests to verify RED**
- [ ] **Step 3: Implement `effects_manager.gd`, `held_item_viewmodel.gd`, `hud_controller.gd`, `scenes/main.tscn`, `scripts/main.gd`**
- [ ] **Step 4: Run full verification**
  - `python tools/generate_atlas.py --self-check`
  - `python tools/generate_item_assets.py --self-check`
  - `python tools/generate_sfx.py --self-check`
  - `python tools/generate_ui_assets.py --self-check`
  - `& "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft --script res://tests/run_tests.gd` -> exit `0`, `0 failed`, zero warnings/errors.
  - `& "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft res://scenes/main.tscn --quit-after 300` -> `STRESS_EXIT=0`, `LOG_ISSUES=0` in `%APPDATA%\Godot\app_userdata\OurCraft\logs\godot.log`.
- [ ] **Step 5: Commit**
  - `git add scripts/world/effects_manager.gd scripts/player/held_item_viewmodel.gd scripts/player/hud_controller.gd scripts/main.gd scenes/main.tscn tests/test_effects_manager.gd tests/test_held_item_viewmodel.gd tests/test_hud_m4.gd tests/test_save_manager.gd; git commit -m "feat(v1.2): wire DroppedItemManager, interactive process animations, and verify full build"`

---

## Self-Review Check

- **Spec coverage:** Palette & tokens (Task 1), 5 re-themed + 10 new `16×16` textures + `32×48` `player_paperdoll` (Task 1), `URUTKAN →` storage sorting keeping hotbar `0..7` safe (Task 2), Qian Kun unified bottom dock (Task 3), Tatsu *AFTER* 3-column Menu `E` (Task 4), unified `header_bar` & charcoal/brass styling (Task 5), faster block-breaking hardness/cooldowns/dynamic hit cadence/crack-box (Task 6), pooled 3D `DroppedItemManager` with stack merge, overflow auto-grant, magnet pickup, and optional `"drops"` save compat (Task 7), interactive animations across every process + `main.tscn`/`main.gd` wiring + full verification (Task 8).
- **Type & contract consistency:** `UiTheme.UI_ASSETS` (`25` entries) & `get_paperdoll_texture()`, `Inventory.sort_storage_slots() -> bool`, `_hotbar_dock` / `_stats_panel` / `_dock_menu_buttons` / `_dock_bag_medallion`, `_build_header_bar()`, `_equip_buttons` keys (`head/pickaxe/axe/shovel/body`), `_tab_buttons` indices (`0/1/2`), `VoxelInteractor.block_placed`, `DroppedItemManager` (`MAX_DROPS = 48`, `item_picked_up`, `spawn_drop`, `step_drops`, `reset_all`, `to_dict`, `from_dict`), `EffectsManager.spawn_place_puff()`/`spawn_smelt_burst()`, and all `*_for_test()` hooks match across tasks.
- **No placeholders:** Every hex color, asset name, pixel bound (`1152×648`), hardness value, cooldown, pool cap, radius, timer, and test assertion is pinned verbatim.
