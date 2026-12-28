# OurCraft M3 (Survival Mid-Core & Tropical Atmosphere) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a 20-minute Day/Night cycle, lightweight tropical rain with roof-shelter detection, 5 Mid-Core Survival stats (HP, Hunger, Thirst, Temperature, Stamina) with comfortable campfire respawn, `Api Unggun` (warmth, pooled `OmniLight3D`, cooking `Nasi Panggang`, mini-craft), `F` eat/drink/cook interaction, and Bahasa Indonesia Survival HUD.

**Architecture:** `DayNightCycle` and `WeatherSystem` drive lighting, sky/fog mood, rain particles, and temperature offsets independently of world meshing. `SurvivalStats` is a pure deterministic `Node` ticked from `PlayerController` with an environment dictionary (biome, time, sheltered weather, campfire/lava proximity, sprint), making all balance/death/creative-freeze rules directly unit-testable without GPU rendering. `ChunkManager` tracks placed `API_UNGGUN` coordinates and pools up to 6 nearest `OmniLight3D` nodes (safe for Intel UHD `gl_compatibility`).

**Tech Stack:** Godot `4.4.1.stable.official.49a5bc7b6` (`C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe`), GDScript, `gl_compatibility`, Python `3.13.5` + Pillow `12.2.0`, headless `tests/run_tests.gd`, Git.

**Spec:** [2026-12-27-ourcraft-v1-design.md](file:///c:/Users/LENOVO/Documents/antigravity/OurCraft/docs/superpowers/specs/2026-12-27-ourcraft-v1-design.md)

## Global Constraints

- M2 verified 0 errors & stable FPS on Intel(R) UHD Graphics: keep `gl_compatibility`, `render_distance = 5`, `directional_shadow_mode = 1`.
- Merge `feat/m2-nusantara-physics` into `main` first, then develop M3 on branch `feat/m3-survival-atmosphere`.
- **Thread-safety rule:** NEVER share `const Array` or `const Dictionary` inside `WorkerThreadPool` functions (`BlockRegistry` hot paths, `WorldGen`, `ChunkMesher`).
- Day length: **1200 seconds** (20 minutes real time, Minecraft-like pacing), plus debug shortcuts `F5` (+3 hours) and `F6` (toggle tropical rain).
- All UI labels, bars, warnings, and toasts in Bahasa Indonesia.
- `F4` Mode Kreatif freezes all 5 survival stats (immune to hunger/thirst/temperature/lava; unlimited stamina).
- Respawn on HP = 0: wake at last active `Api Unggun` (or initial spawn fallback), restore all 5 stats, keep 100% of inventory intact.
- OpenGL light safety: cap live campfire `OmniLight3D` nodes at **6** nearest campfires within 24m.
- All tests return explicit `"OK"` in `tests/run_tests.gd`; zero external Godot addons.

## Review Focus

1. **Campfire warmth ceiling & broken-campfire respawn fallback:** standing beside `Api Unggun` must warm the player toward comfortable range (`~58–64`) without overheating (`> 78`), and breaking the last `Api Unggun` must fall back cleanly to initial spawn on respawn -> pinned by `test_campfire_warms_without_overheating` (Task 4) and `test_respawn_falls_back_if_campfire_broken` (Task 5).
2. **Consumable vs placeable separation:** `NASI_PANGGANG` must never be placed as a world voxel, while `BUAH_KELAPA` and `PADI_LIAR` remain both placeable (`RMB`) and edible (`F`) -> pinned by `test_m3_campfire_and_food_metadata` (Task 1).
3. **`F4` Creative Mode immunity & clean Survival resume:** toggling `F4` on freezes all drain and lava damage; toggling off resumes normal survival ticking -> pinned by `test_creative_mode_freezes_survival_stats` (Task 4).
4. **Rain roof-shelter detection & 6-light GPU pool cap:** standing under a solid block roof removes rain chill, and placing 10 campfires spawns at most 6 `OmniLight3D` nodes -> pinned by `test_rain_shelter_blocks_rain_chill` (Task 3) and `test_campfire_light_pool_caps_at_six` (Task 5).
5. **Zero-stamina non-softlock:** exhausting stamina blocks sprinting and applies a `0.35s` mining cooldown without blocking normal walking or permanently disabling mining -> pinned by `test_zero_stamina_blocks_sprint_but_allows_walk_and_cooldown_break` (Task 4).

---

### Task 0: Merge M2 to `main` & Create `feat/m3-survival-atmosphere`

**Files:**
- Git branch operations only

- [ ] **Step 1: Verify green M2 suite (`61/61`) on `feat/m2-nusantara-physics`**
  - Run: `& "C:\Users\LENOVO\Documents\Godot\Godot_v4.4.1-stable_win64_console.exe" --headless --path c:\Users\LENOVO\Documents\antigravity\OurCraft --script res://tests/run_tests.gd`
  - Expected: `SUMMARY: 61 passed, 0 failed`, exit code `0`.

- [ ] **Step 2: Fast-forward merge `feat/m2-nusantara-physics` into `main` and cut `feat/m3-survival-atmosphere`**
  - Run: `git checkout main; git merge --ff-only feat/m2-nusantara-physics; git checkout -b feat/m3-survival-atmosphere`
  - Expected: `main` at `8e37dda`, active branch `feat/m3-survival-atmosphere`.

---

### Task 1: `API_UNGGUN`, `NASI_PANGGANG`, Food Metadata & 38-Tile Atlas

**Files:**
- Modify: `scripts/core/block_registry.gd`
- Modify: `tools/generate_atlas.py`
- Output: `assets/textures/atlas_padded.png` (38 tiles: `0..37`)
- Modify: `scripts/main.gd` (set `em_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY` so both `LAVA` and `API_UNGGUN` keep crisp pixel colors while glowing!)
- Modify: `tests/test_voxel_math.gd`

**Interfaces:**
- Produces new `BlockRegistry` constants & predicates:
  - `API_UNGGUN = 31` (`"Api Unggun"`, solid, breakable, emissive, placeable, tiles: top `36`, side `37`, bottom `1`)
  - `NASI_PANGGANG = 32` (`"Nasi Panggang"`, NOT placeable, edible)
  - `static func is_placeable(block_id: int) -> bool` (false for `UDARA`, `BATU_DASAR`, `NASI_PANGGANG`)
  - `static func is_edible(block_id: int) -> bool` (`BUAH_KELAPA`, `PADI_LIAR`, `NASI_PANGGANG`)
  - `static func get_food_hunger(block_id: int) -> float` (`BUAH_KELAPA: 18.0`, `PADI_LIAR: 8.0`, `NASI_PANGGANG: 38.0`)
  - `static func get_food_thirst(block_id: int) -> float` (`BUAH_KELAPA: 25.0`, `NASI_PANGGANG: 4.0`, else `0.0`)
  - Add `API_UNGGUN` to `all_placeable_blocks()` and keep `NASI_PANGGANG` available in creative catalog via `all_creative_items()`.
  - Note on `ChunkMesher`: `API_UNGGUN` is BOTH `is_solid` (has collision) AND `is_emissive` (emits to `emissive` surface without lowered liquid top — check `is_liquid` vs `is_emissive` cleanly!).

- [ ] **Step 1: Add failing `test_m3_campfire_and_food_metadata` to `tests/test_voxel_math.gd`**
  - Assert `API_UNGGUN == 31`, `is_solid(API_UNGGUN)`, `is_emissive(API_UNGGUN)`, `is_breakable(API_UNGGUN)`, `is_placeable(API_UNGGUN)`, `not is_liquid(API_UNGGUN)`.
  - Assert `NASI_PANGGANG == 32`, `not is_placeable(NASI_PANGGANG)`, `is_edible(NASI_PANGGANG)`, `get_food_hunger(NASI_PANGGANG) == 38.0`.
  - Assert `is_edible(BUAH_KELAPA)` and `is_placeable(BUAH_KELAPA)` and `get_food_thirst(BUAH_KELAPA) == 25.0`.
  - Assert `API_UNGGUN` emits full-height (`1.0`, NOT lowered `0.875`) emissive cube + collision faces in `ChunkMesher`.

- [ ] **Step 2: Run tests to verify failure**
  - Expected: FAIL (`API_UNGGUN` / `NASI_PANGGANG` undefined).

- [ ] **Step 3: Update `block_registry.gd`, `chunk_mesher.gd` (`API_UNGGUN` full-height solid emissive), `main.gd` (`EMISSION_OP_MULTIPLY`), and `tools/generate_atlas.py` (tiles `36..37`)**
  - Run `python tools/generate_atlas.py --self-check` -> `OK: atlas_padded.png (144x144, 38 tiles verified)`.

- [ ] **Step 4: Run full Godot test suite**
  - Expected: ALL tests PASS, exit code `0`.

- [ ] **Step 5: Commit**
  - `git add scripts/core/block_registry.gd scripts/world/chunk_mesher.gd scripts/main.gd tools/generate_atlas.py assets/textures/atlas_padded.png tests/test_voxel_math.gd`
  - `git commit -m "feat(m3): add Api Unggun and Nasi Panggang metadata, glowing hearth meshing, and 38-tile atlas"`

---

### Task 2: DayNightCycle (20-Minute Cycle, Tropical Lighting & `F5` Fast-Forward)

**Files:**
- Create: `scripts/survival/day_night_cycle.gd`
- Create: `tests/test_day_night_and_weather.gd`
- Modify: `tests/run_tests.gd` (register `test_day_night_and_weather.gd`)

**Interfaces:**
- Produces `DayNightCycle` (`class_name DayNightCycle`, extends `Node`):
  - `const DAY_LENGTH_SEC: float = 1200.0` (20 minutes real time)
  - `@export var sun_light: DirectionalLight3D`, `@export var world_env: WorldEnvironment`
  - `var time_of_day: float = 0.28` (`[0.0, 1.0)`, 0.0 = midnight, 0.25 = 06:00, 0.50 = 12:00, 0.75 = 18:00)
  - `var day_count: int = 1`
  - `var rain_darkness: float = 0.0` (`0.0..1.0` set smoothly by `WeatherSystem`)
  - `func advance_seconds(sec: float) -> void` (wraps `time_of_day` and increments `day_count`)
  - `func advance_hours(hours: float) -> void` (for `F5` +3 hours testing)
  - `func get_clock_string() -> String` (`"HH:MM"`)
  - `func get_phase_name_id() -> String` (`"Malam"`, `"Fajar"`, `"Pagi"`, `"Siang"`, `"Senja"`)
  - `func is_night() -> bool` (`time_of_day < 0.22 or time_of_day >= 0.80`)
  - `func get_temperature_offset() -> float` (smooth curve: `-14.0` deep night, `+4.0` midday, `0.0` morning/dusk)
  - `_process(delta)` advances `time_of_day`, updates `sun_light` pitch/color/energy and `world_env.environment` sky/horizon/fog/ambient colors cleanly (with gentle rain dimming factor).

- [ ] **Step 1: Write failing `tests/test_day_night_and_weather.gd` (DayNight tests) and register**
  - `test_day_night_20_minute_cycle_and_day_rollover`: `advance_seconds(1200.0)` wraps `time_of_day` back to `0.28` and sets `day_count == 2`.
  - `test_day_night_phases_and_temperature_offset`: `0.50` -> `"Siang"` & offset `> 0.0`; `0.05` -> `"Malam"`, `is_night() == true`, offset `<= -10.0`; `advance_hours(3.0)` shifts clock by 3 hours.

- [ ] **Step 2: Run tests to verify failure**
  - Expected: FAIL (`day_night_cycle.gd` missing).

- [ ] **Step 3: Implement `scripts/survival/day_night_cycle.gd`**

- [ ] **Step 4: Run full Godot test suite**
  - Expected: PASS, exit code `0`.

- [ ] **Step 5: Commit**
  - `git add scripts/survival/day_night_cycle.gd tests/test_day_night_and_weather.gd tests/run_tests.gd`
  - `git commit -m "feat(m3): add 20-minute DayNightCycle with tropical lighting and F5 time advance"`

---

### Task 3: WeatherSystem (Tropical Rain, Roof Shelter Detection & `F6` Toggle)

**Files:**
- Create: `scripts/survival/weather_system.gd`
- Modify: `tests/test_day_night_and_weather.gd` (add weather & roof-shelter tests)

**Interfaces:**
- Consumes: `BiomeRegistry`, `BlockRegistry`, `ChunkManager`, `DayNightCycle`
- Produces `WeatherSystem` (`class_name WeatherSystem`, extends `Node3D`):
  - Signals: `weather_changed(is_raining: bool)`
  - Constants: `CERAH = 0`, `HUJAN = 1`
  - `@export var player_body: Node3D`, `@export var chunk_manager: Node3D`, `@export var day_night: Node`
  - `var state: int = CERAH`, `var rain_intensity: float = 0.0` (`0.0..1.0` smoothly lerped)
  - `func is_raining() -> bool`
  - `func toggle_rain() -> void` (for `F6` debug)
  - `func set_raining(raining: bool) -> void`
  - `func get_weather_name_id() -> String` (`"Cerah"` / `"Hujan Tropis"`)
  - `static func is_sheltered_at(world_pos: Vector3, get_block: Callable) -> bool` (scans upward from `floori(y) + 2` up to `CHUNK_H - 1`; returns `true` if any `BlockRegistry.is_solid(bid)` roof block is directly above)
  - `func get_temperature_offset(biome_id: int, sheltered: bool) -> float` (`-12.0` if raining and not sheltered and `biome_id != GUNUNG_BERAPI`; `-4.0` overcast in volcano; `0.0` if sheltered or clear)
  - Visuals: single lightweight `CPUParticles3D` (180 vertical raindrop streaks in `16×10×16` box positioned above `player_body`, `emitting = is_raining() and biome != GUNUNG_BERAPI`, zero heavy shaders for Intel UHD!).

- [ ] **Step 1: Add failing weather tests to `tests/test_day_night_and_weather.gd`**
  - `test_rain_shelter_blocks_rain_chill`: `is_sheltered_at` returns `false` under open sky and `true` with `PAPAN_KAYU` roof 3 blocks above; `get_temperature_offset(HUTAN_TROPIS, false)` is `-12.0` during rain while `get_temperature_offset(HUTAN_TROPIS, true)` is `0.0`.
  - `test_toggle_rain_switches_state_and_name`: `toggle_rain()` flips `CERAH <-> HUJAN` and `"Cerah" <-> "Hujan Tropis"`.

- [ ] **Step 2: Run tests to verify failure**
  - Expected: FAIL (`weather_system.gd` missing).

- [ ] **Step 3: Implement `scripts/survival/weather_system.gd`**

- [ ] **Step 4: Run full Godot test suite**
  - Expected: PASS, exit code `0`.

- [ ] **Step 5: Commit**
  - `git add scripts/survival/weather_system.gd tests/test_day_night_and_weather.gd`
  - `git commit -m "feat(m3): add WeatherSystem with lightweight tropical rain, roof shelter, and F6 toggle"`

---

### Task 4: SurvivalStats (HP, Hunger, Thirst, Temperature, Stamina & Creative Immunity)

**Files:**
- Create: `scripts/survival/survival_stats.gd`
- Create: `tests/test_survival_stats.gd`
- Modify: `tests/run_tests.gd` (register `test_survival_stats.gd`)

**Interfaces:**
- Consumes: `BlockRegistry`, `BiomeRegistry`
- Produces `SurvivalStats` (`class_name SurvivalStats`, extends `Node`):
  - Signals: `stats_changed()`, `player_fainted()`, `status_warning_changed(warning_text: String)`
  - Properties (`0.0..100.0`): `hp = 100.0`, `hunger = 100.0`, `thirst = 100.0`, `temperature = 52.0`, `stamina = 100.0`, `creative_mode = false`
  - `func tick(delta: float, env: Dictionary) -> void` (`env`: `{biome_id, day_temp_offset, weather_temp_offset, near_campfire, near_lava, in_lava, is_sprinting}`)
    - **Campfire target clamp:** when `near_campfire` is true (and not `in_lava`/`near_lava`), raise cold temperature toward a cozy ceiling `maxf(target, 60.0)` and cap campfire contribution at `<= 64.0` so a campfire NEVER overheats the player (`> 78`)!
    - **Creative immunity:** if `creative_mode == true`, lock `hp=100, hunger=100, thirst=100, stamina=100, temperature=52`, clear warnings, return.
  - `func consume_stamina(amount: float) -> void`
  - `func can_sprint() -> bool` (`creative_mode or stamina > 5.0`)
  - `func get_break_cooldown() -> float` (`0.0` if `creative_mode or stamina >= 8.0`, else `0.35`)
  - `func consume_food(block_id: int) -> bool` (restores hunger & thirst via `BlockRegistry`, returns false if not edible)
  - `func drink_water() -> void` (`thirst = minf(100.0, thirst + 35.0)`)
  - `func get_temp_status_id() -> String` (`"Beku!"` `<25`, `"Dingin"` `<35`, `"Nyaman"` `35..70`, `"Hangat"` `70..78`, `"Panas!"` `>78`)
  - `func reset_after_respawn() -> void` (restores `hp=100, hunger=100, thirst=100, temperature=52, stamina=100`)

- [ ] **Step 1: Write failing `tests/test_survival_stats.gd` and register**
  - `test_campfire_warms_without_overheating`: start at `temperature = 18.0` in rainy cold night with `near_campfire = true`; tick 30 seconds -> assert `temperature >= 55.0` and `temperature <= 68.0` (never enters `> 78` heat damage!).
  - `test_creative_mode_freezes_survival_stats`: enable `creative_mode = true`, tick 10s with `in_lava = true`, `is_sprinting = true`, `hunger = 0` -> assert all stats restored/frozen at `100` (`temp = 52`) and `player_fainted` never fires; toggle off -> lava drains HP normally.
  - `test_zero_stamina_blocks_sprint_but_allows_walk_and_cooldown_break`: drain stamina to `0` -> `can_sprint() == false`, `get_break_cooldown() == 0.35`; tick 2s idle -> stamina recovers and `can_sprint() == true`, `get_break_cooldown() == 0.0`.
  - `test_food_drink_and_faint_respawn`: `BUAH_KELAPA` restores both hunger & thirst; `NASI_PANGGANG` restores +38 hunger; `drink_water()` restores +35 thirst; draining HP to 0 in lava emits `player_fainted` once, and `reset_after_respawn()` restores full stats.

- [ ] **Step 2: Run tests to verify failure**
  - Expected: FAIL (`survival_stats.gd` missing).

- [ ] **Step 3: Implement `scripts/survival/survival_stats.gd`**

- [ ] **Step 4: Run full Godot test suite**
  - Expected: PASS, exit code `0`.

- [ ] **Step 5: Commit**
  - `git add scripts/survival/survival_stats.gd tests/test_survival_stats.gd tests/run_tests.gd`
  - `git commit -m "feat(m3): add SurvivalStats for HP, hunger, thirst, temperature, stamina, and creative immunity"`

---

### Task 5: Campfire Light Pool (Cap 6), Campfire Respawn, Mini-Craft & `F` Interact

**Files:**
- Modify: `scripts/world/chunk_manager.gd` (track `API_UNGGUN` positions, 6-light `OmniLight3D` pool, `is_near_campfire`, `is_near_lava`, `get_respawn_position(default_spawn)`)
- Modify: `scripts/player/inventory.gd` (add `count_natural_logs`, `count_stones`, `craft_campfire`, `cook_rice_in_slot`)
- Modify: `scripts/player/voxel_interactor.gd` (add `F` interact: cook at campfire / drink from water / eat food; stamina cost & `0.35s` cooldown on break; `RMB` eats `NASI_PANGGANG` & rejects non-placeables)
- Modify: `project.godot` (add actions: `interact` `F`=70, `debug_time` `F5`=4194336, `debug_rain` `F6`=4194337)
- Modify: `tests/test_chunk_manager.gd` & `tests/test_inventory.gd`

**Interfaces:**
- Produces on `ChunkManager`:
  - `const MAX_CAMPFIRE_LIGHTS: int = 6`
  - `func get_active_campfire_light_count() -> int`
  - `func is_near_campfire(world_pos: Vector3, radius: float = 7.0) -> bool`
  - `func is_near_lava(world_pos: Vector3, radius: float = 5.0) -> bool`
  - `func get_respawn_position(default_spawn: Vector3) -> Vector3` (returns safe spot beside last placed `API_UNGGUN` ONLY if that block is still `API_UNGGUN`; otherwise returns `default_spawn`)
- Produces on `Inventory`:
  - `func can_craft_campfire() -> bool` (`creative_mode` or >= 3 natural logs + >= 2 stone/volcanic stone)
  - `func craft_campfire() -> bool` (consumes 3 logs + 2 stones -> adds 1 `API_UNGGUN`)
  - `func cook_rice_in_slot(slot_idx: int) -> bool` (consumes 1 `PADI_LIAR` in `slot_idx` -> adds 1 `NASI_PANGGANG`)
- Produces on `VoxelInteractor`:
  - Signal: `interaction_feedback(msg: String)`

- [ ] **Step 1: Add input actions to `project.godot` and write failing tests**
  - In `tests/test_chunk_manager.gd`:
    - `test_campfire_light_pool_caps_at_six`: place 10 `API_UNGGUN` blocks near `(8, 35, 8)` -> `get_active_campfire_light_count() <= 6`, `is_near_campfire(...) == true`.
    - `test_respawn_falls_back_if_campfire_broken`: place `API_UNGGUN` at `(10, 35, 10)` -> `get_respawn_position(default)` is near `(10, 35, 10)`; break `(10, 35, 10)` -> `get_respawn_position(default) == default`.
  - In `tests/test_inventory.gd`:
    - `test_craft_campfire_and_cook_rice`: add 2 `KAYU_TROPIS` + 1 `KAYU_KELAPA` + 2 `BATU_VULKANIK` -> `craft_campfire() == true`, inventory now contains 1 `API_UNGGUN` and 0 logs/stones; add 2 `PADI_LIAR` in slot 0 -> `cook_rice_in_slot(0) == true` leaves 1 `PADI_LIAR` and adds 1 `NASI_PANGGANG`.

- [ ] **Step 2: Run tests to verify failure**
  - Expected: FAIL (new methods missing).

- [ ] **Step 3: Implement updates in `chunk_manager.gd`, `inventory.gd`, and `voxel_interactor.gd`**

- [ ] **Step 4: Run full Godot test suite**
  - Expected: ALL tests PASS, exit code `0`.

- [ ] **Step 5: Commit**
  - `git add project.godot scripts/world/chunk_manager.gd scripts/player/inventory.gd scripts/player/voxel_interactor.gd tests/test_chunk_manager.gd tests/test_inventory.gd`
  - `git commit -m "feat(m3): add pooled campfire lights, respawn fallback, mini-craft, and F eat/drink/cook"`

---

### Task 6: Survival HUD, Player Survival Integration & Scene Wiring

**Files:**
- Modify: `scripts/player/player_controller.gd` (tick `SurvivalStats` with real environment, enforce `can_sprint()`, respawn at `chunk_manager.get_respawn_position(_spawn_point)` on `player_fainted`)
- Modify: `scripts/player/hud_controller.gd` (5 survival bars, top-left clock/weather pill, status warning banner, mini-craft `Api Unggun` button inside Bag, `F5`/`F6` debug shortcuts, `F3` adds Waktu/Cuaca/Suhu/Berteduh, `NASI_PANGGANG` in Creative catalog)
- Modify: `scripts/main.gd` (wire `SurvivalStats`, `DayNightCycle`, `WeatherSystem`, `Inventory.creative_toggled` -> `SurvivalStats.creative_mode`, `VoxelInteractor.interaction_feedback` -> HUD toast)
- Modify: `scenes/main.tscn` (add `DayNightCycle`, `WeatherSystem`, `SurvivalStats` nodes and wire all `node_paths`)

**Interfaces:**
- Connects end-to-end: `Inventory.creative_toggled` <-> `SurvivalStats.creative_mode`; `SurvivalStats.player_fainted` -> `PlayerController._on_player_fainted()` (ensures respawn chunk collision before teleport + toast `"Kamu pingsan! Bangun di Api Unggun / Titik Awal"`); `VoxelInteractor.interaction_feedback` -> HUD toast.

- [ ] **Step 1: Implement integration in `player_controller.gd`, `hud_controller.gd`, `main.gd`, and `scenes/main.tscn`**
- [ ] **Step 2: Run full verification suite + `--import` + 300-frame headless `main.tscn` stress test + `godot.log` check**
  - Expected: ALL tests PASS (`>= 70`), `atlas_padded.png` 38 tiles verified, 300-frame live `main.tscn` exits `0` with **0 errors** in `godot.log`.
- [ ] **Step 3: Commit**
  - `git add scripts/player/player_controller.gd scripts/player/hud_controller.gd scripts/main.gd scenes/main.tscn assets/textures/atlas_padded.png.import scripts/ tests/`
  - `git commit -m "feat(m3): integrate Survival HUD, 5-stat bars, clock/weather pill, mini-craft UI, and respawn"`

---

### Task 7: Whole-Branch Review (`pro`) & M3 Playtest Gate

- [ ] **Step 1: Dispatch fresh `pro` reviewer on `main..HEAD` with M3 Review Focus & Rulings**
- [ ] **Step 2: Fix any Critical/Important findings via RED→GREEN TDD in ONE pass and re-verify full suite + 300-frame smoke + `godot.log`**
- [ ] **Step 3: Interactive playtest checklist on Intel UHD Graphics**
  - Press `F5` to watch morning → midday → sunset → starry night & verify temperature drop.
  - Press `F6` to toggle tropical rain -> watch particles + sky dimming + temperature drop -> build a quick roof and confirm `F3` shows `Berteduh: Ya` and rain chill stops.
  - Gather 3 logs + 2 stones -> open `E` -> click **Bikin Api Unggun** -> place at night -> verify warm amber glow + temperature climbs to comfortable range without overheating.
  - Look at water & press `F` (drink); hold `Padi Liar` looking at `Api Unggun` & press `F` (cook `Nasi Panggang`); eat `Buah Kelapa` / `Nasi Panggang` with `F`/`RMB`.
  - Test stamina drain while sprinting/digging, test fainting in lava -> respawn beside `Api Unggun` with inventory intact, test `F4` Creative Mode immunity.
