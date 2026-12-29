extends Node

const InteractorScript := preload("res://scripts/player/voxel_interactor.gd")
const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Inventory := preload("res://scripts/player/inventory.gd")
const _Skills := preload("res://scripts/player/skill_system.gd")
const _Stations := preload("res://scripts/world/station_store.gd")
const _Survival := preload("res://scripts/survival/survival_stats.gd")
const _ChunkMgr := preload("res://scripts/world/chunk_manager.gd")


func test_place_rejects_player_overlap() -> String:
	var feet := Vector3(5.5, 25.0, 5.5)
	if not InteractorScript.overlaps_player(Vector3i(5, 25, 5), feet):
		return "block at feet (5,25,5) must overlap player"
	if not InteractorScript.overlaps_player(Vector3i(5, 26, 5), feet):
		return "block at head (5,26,5) must overlap player"
	if InteractorScript.overlaps_player(Vector3i(5, 27, 5), feet):
		return "block above head (5,27,5) must not overlap player"
	if InteractorScript.overlaps_player(Vector3i(6, 25, 5), feet):
		return "adjacent block (6,25,5) must not overlap centered player"
	# Edge-straddling case: player standing near x=5.8 overlaps (6,25,5) because 5.8 + 0.35 > 6.0
	if not InteractorScript.overlaps_player(Vector3i(6, 25, 5), Vector3(5.8, 25.0, 5.5)):
		return "straddling player capsule must overlap (6,25,5)"
	return "OK"


func test_obsidian_requires_iron_pickaxe_and_tools_speed_up() -> String:
	var inv = _Inventory.new()
	var sk = _Skills.new()
	var inter = InteractorScript.new()
	inter.inventory = inv
	inter.skill_system = sk
	var msgs: Array[String] = []
	inter.interaction_feedback.connect(func(m: String) -> void: msgs.append(m))
	var dummy_cm := Node3D.new()
	inter.chunk_manager = dummy_cm

	# Bare hands: Option B gates logs (T1), stone/coal (T1), copper (T2), iron (T3), obsidian (T4); shovel dirt is T0.
	if inter.compute_break_duration(_Blocks.BATU) >= 0.0:
		inter.free(); inv.free(); sk.free(); dummy_cm.free()
		return "Bare hands must NOT break BATU under Option B"
	if inter.compute_break_duration(_Blocks.BIJIH_TEMBAGA) >= 0.0:
		inter.free(); inv.free(); sk.free(); dummy_cm.free()
		return "Bare hands must NOT break BIJIH_TEMBAGA"
	if inter.compute_break_duration(_Blocks.BIJIH_BESI) >= 0.0:
		inter.free(); inv.free(); sk.free(); dummy_cm.free()
		return "Bare hands must NOT break BIJIH_BESI"
	if inter.compute_break_duration(_Blocks.OBSIDIAN) >= 0.0:
		inter.free(); inv.free(); sk.free(); dummy_cm.free()
		return "Bare hands must NOT break OBSIDIAN"
	if inter.compute_break_duration(_Blocks.KAYU_TROPIS) >= 0.0:
		inter.free(); inv.free(); sk.free(); dummy_cm.free()
		return "Bare hands must NOT break KAYU_TROPIS"
	var bare_tanah: float = inter.compute_break_duration(_Blocks.TANAH)
	if bare_tanah <= 0.0:
		inter.free(); inv.free(); sk.free(); dummy_cm.free()
		return "Bare hands must be able to dig TANAH (T0)"

	# Verify Indonesian tier gate feedback strings via _try_break_start().
	var expected_msgs := [
		[_Blocks.KAYU_TROPIS, "Butuh minimal Kapak Batu Kasar untuk menebang kayu!"],
		[_Blocks.BATU, "Butuh minimal Beliung Batu Kasar untuk menggali Batu!"],
		[_Blocks.BIJIH_TEMBAGA, "Butuh minimal Beliung Batu untuk menggali Bijih Tembaga!"],
		[_Blocks.BIJIH_BESI, "Butuh minimal Beliung Tembaga untuk menggali Bijih Besi!"],
		[_Blocks.OBSIDIAN, "Butuh minimal Beliung Besi untuk menggali Obsidian!"],
	]
	for pair in expected_msgs:
		msgs.clear()
		inter._tier_warn_cd = 0.0
		inter._current_hit = {"hit": true, "block": Vector3i(4, 25, 4), "block_id": int(pair[0])}
		inter._try_break_start()
		if msgs.is_empty() or msgs[0] != str(pair[1]):
			inter.free(); inv.free(); sk.free(); dummy_cm.free()
			return "Tier gate msg for %d expected '%s', got '%s'" % [int(pair[0]), str(pair[1]), str(msgs)]

	# T1 primitive tools break BATU and KAYU_TROPIS, but not T2+ ores.
	inv.clear_all()
	inv.add_item(_Items.BELIUNG_KASAR, 1)
	inv.equip_from_slot(0)
	var kasar_stone: float = inter.compute_break_duration(_Blocks.BATU)
	if kasar_stone <= 0.0:
		inter.free(); inv.free(); sk.free(); dummy_cm.free()
		return "BELIUNG_KASAR must break BATU"
	if inter.compute_break_duration(_Blocks.BIJIH_TEMBAGA) >= 0.0:
		inter.free(); inv.free(); sk.free(); dummy_cm.free()
		return "BELIUNG_KASAR (T1) must NOT break BIJIH_TEMBAGA (T2)"

	inv.clear_all()
	inv.add_item(_Items.KAPAK_KASAR, 1)
	inv.equip_from_slot(0)
	if inter.compute_break_duration(_Blocks.KAYU_TROPIS) <= 0.0:
		inter.free(); inv.free(); sk.free(); dummy_cm.free()
		return "KAPAK_KASAR must break KAYU_TROPIS"

	# T2 BELIUNG_BATU breaks copper, not iron.
	inv.clear_all()
	inv.add_item(_Items.BELIUNG_BATU, 1)
	inv.equip_from_slot(0)
	if inter.compute_break_duration(_Blocks.BIJIH_TEMBAGA) <= 0.0:
		inter.free(); inv.free(); sk.free(); dummy_cm.free()
		return "BELIUNG_BATU (T2) must break BIJIH_TEMBAGA"
	if inter.compute_break_duration(_Blocks.BIJIH_BESI) >= 0.0:
		inter.free(); inv.free(); sk.free(); dummy_cm.free()
		return "BELIUNG_BATU (T2) must NOT break BIJIH_BESI (T3)"

	# T3 BELIUNG_TEMBAGA breaks iron, not obsidian.
	inv.clear_all()
	inv.add_item(_Items.BELIUNG_TEMBAGA, 1)
	inv.equip_from_slot(0)
	if inter.compute_break_duration(_Blocks.BIJIH_BESI) <= 0.0:
		inter.free(); inv.free(); sk.free(); dummy_cm.free()
		return "BELIUNG_TEMBAGA (T3) must break BIJIH_BESI"
	if inter.compute_break_duration(_Blocks.OBSIDIAN) >= 0.0:
		inter.free(); inv.free(); sk.free(); dummy_cm.free()
		return "BELIUNG_TEMBAGA (T3) must NOT break OBSIDIAN (T4)"

	# T4 BELIUNG_BESI breaks obsidian and mines stone much faster than BELIUNG_KASAR.
	inv.clear_all()
	inv.add_item(_Items.BELIUNG_BESI, 1)
	inv.equip_from_slot(0)
	var iron_obs: float = inter.compute_break_duration(_Blocks.OBSIDIAN)
	var iron_stone: float = inter.compute_break_duration(_Blocks.BATU)
	if iron_obs <= 0.0:
		inter.free(); inv.free(); sk.free(); dummy_cm.free()
		return "Beliung Besi must break OBSIDIAN"
	if not (iron_stone < kasar_stone * 0.5):
		inter.free(); inv.free(); sk.free(); dummy_cm.free()
		return "Beliung Besi should mine BATU much faster than Beliung Kasar (%.2f vs %.2f)" % [iron_stone, kasar_stone]

	# Equipped shovel speeds up TOOL_SHOVEL blocks.
	inv.clear_all()
	inv.add_item(_Items.SEKOP_BATU, 1)
	inv.equip_from_slot(0)
	var shovel_tanah: float = inter.compute_break_duration(_Blocks.TANAH)
	if not (shovel_tanah < bare_tanah):
		inter.free(); inv.free(); sk.free(); dummy_cm.free()
		return "SEKOP_BATU must dig TANAH faster than bare hands (%.2f vs %.2f)" % [shovel_tanah, bare_tanah]

	inv.set_creative_mode(true)
	var creative_obs: float = inter.compute_break_duration(_Blocks.OBSIDIAN)
	var creative_log: float = inter.compute_break_duration(_Blocks.KAYU_TROPIS)
	inter.free(); inv.free(); sk.free(); dummy_cm.free()
	if not is_equal_approx(creative_obs, 0.0) or not is_equal_approx(creative_log, 0.0):
		return "Creative mode must break OBSIDIAN and KAYU_TROPIS instantly (0.0s)"
	return "OK"


func test_gear_item_cannot_be_placed_as_block() -> String:
	var inv = _Inventory.new()
	inv.add_item(_Items.BELIUNG_BESI, 1, _Items.RARITY_PUSAKA, _Items.PASSIVE_BELIUNG_BARA)
	var inter = InteractorScript.new()
	inter.inventory = inv
	var placed := {"called": false}
	inter.block_placed.connect(func(_bid: int, _pos: Vector3i) -> void: placed.called = true)
	inter._current_hit = {"hit": true, "block": Vector3i(4, 24, 4), "normal": Vector3i.UP, "block_id": _Blocks.BATU}
	inter._try_place()
	var still_there: int = inv.count_item(_Items.BELIUNG_BESI)
	inter.free(); inv.free()
	if placed.called or still_there != 1:
		return "Gear item must never be placed or consumed by RMB"
	return "OK"


func test_forge_interact_emits_forge_opened() -> String:
	var inter = InteractorScript.new()
	var cam := Camera3D.new()
	var dummy_cm := Node3D.new()
	inter.camera = cam
	inter.chunk_manager = dummy_cm
	var opened := {"hit": false}
	inter.forge_opened.connect(func() -> void: opened.hit = true)
	inter._current_hit = {"hit": true, "block": Vector3i(3, 25, 3), "block_id": _Blocks.MEJA_TEMPA}
	inter._try_interact()
	inter.free(); cam.free(); dummy_cm.free()
	if not opened.hit:
		return "Pressing F on MEJA_TEMPA must emit forge_opened"
	return "OK"


func test_creative_break_awards_no_skill_xp() -> String:
	var inv = _Inventory.new()
	inv.set_creative_mode(true)
	var sk = _Skills.new()
	var cm = preload("res://scripts/world/chunk_manager.gd").new()
	add_child(cm)
	cm.initialize_spawn()
	cm.set_block_world(Vector3i(4, 30, 4), _Blocks.OBSIDIAN)

	var inter = InteractorScript.new()
	inter.chunk_manager = cm
	inter.inventory = inv
	inter.skill_system = sk
	inter._complete_break(Vector3i(4, 30, 4), _Blocks.OBSIDIAN)
	var xp_after: int = sk.get_xp(_Skills.SKILL_MENAMBANG)
	var lv_after: int = sk.get_level(_Skills.SKILL_MENAMBANG)
	inter.free(); inv.free(); sk.free(); cm.queue_free()

	if xp_after != 0 or lv_after != 1:
		return "Creative mode break must NOT grant skill XP (lv=%d, xp=%d)" % [lv_after, xp_after]
	return "OK"


func test_interact_prompt_matches_target_and_held_item() -> String:
	var inv = _Inventory.new()
	var inter = InteractorScript.new()
	inter.inventory = inv

	inter._current_hit = {"hit": true, "block_id": _Blocks.PETI_KAYU}
	var p_chest: String = inter.get_interact_prompt()

	inter._current_hit = {"hit": true, "block_id": _Blocks.TUNGKU}
	var p_furnace: String = inter.get_interact_prompt()

	inter._current_hit = {"hit": true, "block_id": _Blocks.MEJA_TEMPA}
	var p_forge: String = inter.get_interact_prompt()

	inter._current_hit = {"hit": true, "block_id": _Blocks.API_UNGGUN}
	var p_camp_empty: String = inter.get_interact_prompt()

	inv.add_item(_Blocks.PADI_LIAR, 2)
	var p_camp_rice: String = inter.get_interact_prompt()

	inter._current_hit = {"hit": false}
	inter._current_liquid_hit = {"hit": true, "block_id": _Blocks.AIR}
	var p_water: String = inter.get_interact_prompt()

	inv.clear_all()
	inv.add_item(_Items.TABUNG_AIR, 1)
	var p_fill_tube: String = inter.get_interact_prompt()

	inter._current_liquid_hit = {"hit": false}
	inv.clear_all()
	inv.add_item(_Items.TABUNG_AIR_ISI, 1)
	var p_drink_tube: String = inter.get_interact_prompt()

	inv.clear_all()
	inv.add_item(_Blocks.BUAH_KELAPA, 1)
	var p_food: String = inter.get_interact_prompt()

	inv.clear_all()
	inv.add_item(_Blocks.BATU, 4)
	var p_none: String = inter.get_interact_prompt()

	inter.free(); inv.free()
	if p_chest != "[F] Buka Peti Kayu":
		return "Expected '[F] Buka Peti Kayu', got '%s'" % p_chest
	if p_furnace != "[F] Buka Tungku":
		return "Expected '[F] Buka Tungku', got '%s'" % p_furnace
	if p_forge != "[F] Buka Meja Tempa":
		return "Expected '[F] Buka Meja Tempa', got '%s'" % p_forge
	if p_camp_empty != "[F] Api Unggun (Pegang Padi/Daging)":
		return "Expected '[F] Api Unggun (Pegang Padi/Daging)', got '%s'" % p_camp_empty
	if p_camp_rice != "[F] Panggang Padi Liar":
		return "Expected '[F] Panggang Padi Liar', got '%s'" % p_camp_rice
	if p_fill_tube != "[F] Isi Tabung Air":
		return "Expected '[F] Isi Tabung Air', got '%s'" % p_fill_tube
	if p_water != "[F] Minum Air":
		return "Expected '[F] Minum Air', got '%s'" % p_water
	if p_drink_tube != "[F] Minum Tabung Air":
		return "Expected '[F] Minum Tabung Air', got '%s'" % p_drink_tube
	if p_food != "[F] Makan Buah Kelapa":
		return "Expected '[F] Makan Buah Kelapa', got '%s'" % p_food
	if p_none != "":
		return "Expected empty prompt for regular block, got '%s'" % p_none
	return "OK"


func test_nonempty_stations_refuse_break_and_empty_stations_cleanup() -> String:
	var cm = _ChunkMgr.new()
	add_child(cm)
	cm.initialize_spawn()
	var inv = _Inventory.new()
	var st = _Stations.new()
	var inter = InteractorScript.new()
	inter.chunk_manager = cm
	inter.inventory = inv
	inter.station_store = st

	var chest_pos := Vector3i(4, 30, 4)
	var furn_pos := Vector3i(5, 30, 4)
	var empty_furn_pos := Vector3i(6, 30, 4)
	cm.set_block_world(chest_pos, _Blocks.PETI_KAYU)
	cm.set_block_world(furn_pos, _Blocks.TUNGKU)
	cm.set_block_world(empty_furn_pos, _Blocks.TUNGKU)

	inv.add_item(_Blocks.BATU, 4)
	st.transfer_inv_to_chest(chest_pos, inv, 0)
	inv.add_item(_Blocks.BATU_BARA, 2)
	st.insert_furnace_fuel(furn_pos, inv, 0)
	var _unused_empty: Dictionary = st.get_furnace(empty_furn_pos)

	var msgs: Array[String] = []
	var mined := {"count": 0}
	inter.interaction_feedback.connect(func(m: String) -> void: msgs.append(m))
	inter.block_mined.connect(func(_b: int, _p: Vector3i) -> void: mined.count += 1)

	inter._complete_break(chest_pos, _Blocks.PETI_KAYU)
	var chest_still_there: bool = cm.get_block_world(chest_pos) == _Blocks.PETI_KAYU
	var chest_msg: String = msgs[0] if not msgs.is_empty() else ""

	msgs.clear()
	inter._tier_warn_cd = 0.0
	inter._complete_break(furn_pos, _Blocks.TUNGKU)
	var furn_still_there: bool = cm.get_block_world(furn_pos) == _Blocks.TUNGKU
	var furn_msg: String = msgs[0] if not msgs.is_empty() else ""

	# Creative mode also protects non-empty station contents.
	inv.set_creative_mode(true)
	inter._complete_break(chest_pos, _Blocks.PETI_KAYU)
	var chest_safe_in_creative: bool = cm.get_block_world(chest_pos) == _Blocks.PETI_KAYU
	inv.set_creative_mode(false)
	var blocked_mined_count: int = int(mined.count)

	# Empty chest (explicitly stored empty entry) and active-ember empty furnace break cleanly and prune StationStore records.
	st.transfer_chest_to_inv(chest_pos, 0, inv)
	st._chests[chest_pos] = _Stations._new_chest_slots()
	var chest_seeded_before: bool = st._chests.has(chest_pos) and not st.is_chest_nonempty(chest_pos)

	var ef: Dictionary = st._get_or_create_furnace(empty_furn_pos)
	ef.fuel_left = 10.0
	ef.fuel_max = 60.0
	var furn_seeded_before: bool = st._furnaces.has(empty_furn_pos) and st.is_furnace_lit(empty_furn_pos) and not st.is_furnace_nonempty(empty_furn_pos)
	var lit_events: Array = []
	st.furnace_lit_changed.connect(func(p: Vector3i, lit: bool) -> void: lit_events.append([p, lit]))

	inter._complete_break(chest_pos, _Blocks.PETI_KAYU)
	var chest_removed: bool = cm.get_block_world(chest_pos) == _Blocks.UDARA and not st._chests.has(chest_pos)

	inter._complete_break(empty_furn_pos, _Blocks.TUNGKU)
	var empty_furn_removed: bool = cm.get_block_world(empty_furn_pos) == _Blocks.UDARA and not st._furnaces.has(empty_furn_pos)
	var lit_off_emitted: bool = lit_events.has([empty_furn_pos, false])

	inter.free(); st.free(); inv.free(); cm.queue_free()
	if not chest_still_there or chest_msg != "Kosongkan Peti Kayu terlebih dahulu!":
		return "Non-empty PETI_KAYU must refuse break with warning (present=%s, msg='%s')" % [str(chest_still_there), chest_msg]
	if not furn_still_there or furn_msg != "Kosongkan Tungku terlebih dahulu!":
		return "Non-empty TUNGKU must refuse break with warning (present=%s, msg='%s')" % [str(furn_still_there), furn_msg]
	if not chest_safe_in_creative or blocked_mined_count != 0:
		return "Blocked station breaks must not remove block or emit block_mined (creative_safe=%s, mined=%d)" % [str(chest_safe_in_creative), blocked_mined_count]
	if not chest_seeded_before or not furn_seeded_before:
		return "Test setup must seed real stored empty chest & lit empty furnace (chest=%s, furnace=%s)" % [str(chest_seeded_before), str(furn_seeded_before)]
	if not chest_removed or not empty_furn_removed or not lit_off_emitted:
		return "Empty stations must break and clean up StationStore (chest=%s, furnace=%s, lit_off=%s)" % [str(chest_removed), str(empty_furn_removed), str(lit_off_emitted)]
	return "OK"


func test_plant_drops_semak_leaves_and_padi() -> String:
	var cm = _ChunkMgr.new()
	add_child(cm)
	cm.initialize_spawn()
	var inv = _Inventory.new()
	var inter = InteractorScript.new()
	inter.chunk_manager = cm
	inter.inventory = inv
	inter._rng.seed = 42

	# SEMAK_KERING always drops 1 Tongkat + 1 Serat Alam, never the block itself.
	var bush_pos := Vector3i(3, 30, 3)
	cm.set_block_world(bush_pos, _Blocks.SEMAK_KERING)
	inter._complete_break(bush_pos, _Blocks.SEMAK_KERING)
	var b_stick: int = inv.count_item(_Items.TONGKAT)
	var b_fiber: int = inv.count_item(_Items.SERAT_ALAM)
	var b_bush: int = inv.count_item(_Blocks.SEMAK_KERING)

	# 20 DAUN_TROPIS breaks drop 20 leaves + probabilistic sticks (45%) & fibers (65%).
	inv.clear_all()
	for i in range(20):
		var lp := Vector3i(i % 10, 31, int(i / 10))
		cm.set_block_world(lp, _Blocks.DAUN_TROPIS)
		inter._complete_break(lp, _Blocks.DAUN_TROPIS)
	var l_blocks: int = inv.count_item(_Blocks.DAUN_TROPIS)
	var l_sticks: int = inv.count_item(_Items.TONGKAT)
	var l_fibers: int = inv.count_item(_Items.SERAT_ALAM)

	# 20 PADI_LIAR breaks drop 20 rice + probabilistic fibers (65%), no sticks.
	inv.clear_all()
	for i in range(20):
		var rp := Vector3i(i % 10, 32, int(i / 10))
		cm.set_block_world(rp, _Blocks.PADI_LIAR)
		inter._complete_break(rp, _Blocks.PADI_LIAR)
	var r_blocks: int = inv.count_item(_Blocks.PADI_LIAR)
	var r_sticks: int = inv.count_item(_Items.TONGKAT)
	var r_fibers: int = inv.count_item(_Items.SERAT_ALAM)

	inter.free(); inv.free(); cm.queue_free()
	if b_stick != 1 or b_fiber != 1 or b_bush != 0:
		return "SEMAK_KERING must drop 1 Tongkat + 1 Serat Alam only (stick=%d fiber=%d bush=%d)" % [b_stick, b_fiber, b_bush]
	if l_blocks != 20 or l_sticks <= 0 or l_sticks >= 20 or l_fibers <= 0 or l_fibers >= 20:
		return "DAUN_TROPIS drops unexpected (leaves=%d stick=%d fiber=%d)" % [l_blocks, l_sticks, l_fibers]
	if r_blocks != 20 or r_sticks != 0 or r_fibers <= 0 or r_fibers >= 20:
		return "PADI_LIAR drops unexpected (rice=%d stick=%d fiber=%d)" % [r_blocks, r_sticks, r_fibers]
	return "OK"


func test_water_tube_fill_drink_and_station_signals() -> String:
	var inv = _Inventory.new()
	var stats = _Survival.new()
	var inter = InteractorScript.new()
	var cam := Camera3D.new()
	var dummy_cm := Node3D.new()
	inter.inventory = inv
	inter.survival_stats = stats
	inter.camera = cam
	inter.chunk_manager = dummy_cm

	var events: Array[String] = []
	inter.chest_opened.connect(func(p: Vector3i) -> void: events.append("chest_opened:%s" % str(p)))
	inter.furnace_opened.connect(func(p: Vector3i) -> void: events.append("furnace_opened:%s" % str(p)))
	inter.forge_opened.connect(func() -> void: events.append("forge_opened"))
	inter.cooking_done.connect(func(p: Vector3i) -> void: events.append("cooking_done:%s" % str(p)))
	inter.water_bottled.connect(func(p: Vector3i) -> void: events.append("water_bottled:%s" % str(p)))
	inter.water_drunk.connect(func() -> void: events.append("water_drunk"))
	inter.station_interacted.connect(func(p: Vector3i, k: String) -> void: events.append("station:%s:%s" % [k, str(p)]))

	# Place TABUNG_AIR in slot 3 while slots 0..2 are empty to verify slot preservation.
	inv.add_item(_Items.TABUNG_AIR, 1)
	inv.swap_slots(0, 3)
	inter._select_slot(3)
	var wpos := Vector3i(2, 20, 2)
	inter._current_hit = {"hit": false}
	inter._current_liquid_hit = {"hit": true, "block": wpos, "block_id": _Blocks.AIR}
	inter._try_interact()
	var filled_id: int = int(inv.get_slot(3).block_id)
	var slot0_empty_after_fill: bool = int(inv.get_slot(0).block_id) == _Blocks.UDARA

	# Drink filled tube (+35 thirst) -> swaps back to empty TABUNG_AIR in slot 3.
	inter._current_liquid_hit = {"hit": false}
	stats.thirst = 40.0
	inter._try_interact()
	var emptied_id: int = int(inv.get_slot(3).block_id)
	var thirst_after: float = stats.thirst

	# RMB fill & drink also work cleanly.
	inter._current_liquid_hit = {"hit": true, "block": wpos, "block_id": _Blocks.AIR}
	inter._try_place()
	var rmb_filled_id: int = int(inv.get_slot(3).block_id)
	inter._current_liquid_hit = {"hit": false}
	inter._try_place()
	var rmb_emptied_id: int = int(inv.get_slot(3).block_id)

	# Without survival_stats, drinking TABUNG_AIR_ISI must be a safe no-op (never consumes tube or emits water_drunk).
	inter._current_liquid_hit = {"hit": true, "block": wpos, "block_id": _Blocks.AIR}
	inter._try_interact()
	inter._current_liquid_hit = {"hit": false}
	inter.survival_stats = null
	events.clear()
	inter._try_interact()
	inter._try_place()
	var null_stats_kept_id: int = int(inv.get_slot(3).block_id)
	var null_stats_drunk_emitted: bool = events.has("water_drunk")
	inter.survival_stats = stats

	# Station interactions emit dedicated + generic station_interacted signals.
	events.clear()
	var cp := Vector3i(1, 25, 1)
	inter._current_hit = {"hit": true, "block": cp, "block_id": _Blocks.PETI_KAYU}
	inter._try_interact()
	var fp := Vector3i(2, 25, 1)
	inter._current_hit = {"hit": true, "block": fp, "block_id": _Blocks.TUNGKU}
	inter._try_interact()
	var mp := Vector3i(3, 25, 1)
	inter._current_hit = {"hit": true, "block": mp, "block_id": _Blocks.MEJA_TEMPA}
	inter._try_interact()
	var ap := Vector3i(4, 25, 1)
	inv.clear_all()
	inv.add_item(_Blocks.PADI_LIAR, 1)
	inter._select_slot(0)
	inter._current_hit = {"hit": true, "block": ap, "block_id": _Blocks.API_UNGGUN}
	inter._try_interact()

	inter.free(); cam.free(); dummy_cm.free(); stats.free(); inv.free()
	if filled_id != _Items.TABUNG_AIR_ISI or not slot0_empty_after_fill:
		return "Fill must replace slot 3 in-place with TABUNG_AIR_ISI (got %d, slot0_empty=%s)" % [filled_id, str(slot0_empty_after_fill)]
	if emptied_id != _Items.TABUNG_AIR or not is_equal_approx(thirst_after, 75.0):
		return "Drink must restore TABUNG_AIR and +35 thirst (id=%d, thirst=%.1f)" % [emptied_id, thirst_after]
	if rmb_filled_id != _Items.TABUNG_AIR_ISI or rmb_emptied_id != _Items.TABUNG_AIR:
		return "RMB fill/drink must cycle TABUNG_AIR <-> TABUNG_AIR_ISI (fill=%d empty=%d)" % [rmb_filled_id, rmb_emptied_id]
	if null_stats_kept_id != _Items.TABUNG_AIR_ISI or null_stats_drunk_emitted:
		return "Drink without survival_stats must be a no-op (id=%d, emitted=%s)" % [null_stats_kept_id, str(null_stats_drunk_emitted)]
	for expected in [
		"chest_opened:%s" % str(cp), "station:chest:%s" % str(cp),
		"furnace_opened:%s" % str(fp), "station:furnace:%s" % str(fp),
		"forge_opened", "station:forge:%s" % str(mp),
		"cooking_done:%s" % str(ap), "station:campfire:%s" % str(ap),
	]:
		if not events.has(expected):
			return "Missing expected event '%s' in %s" % [expected, str(events)]
	return "OK"


func test_shovel_grants_mining_xp_and_target_highlight_animates() -> String:
	var cm = _ChunkMgr.new()
	add_child(cm)
	cm.initialize_spawn()
	var inv = _Inventory.new()
	var sk = _Skills.new()
	var cam := Camera3D.new()
	add_child(cam)
	var inter = InteractorScript.new()
	inter.chunk_manager = cm
	inter.inventory = inv
	inter.skill_system = sk
	inter.camera = cam
	add_child(inter)
	inter._ready()

	inv.add_item(_Items.SEKOP_BATU, 1)
	inv.equip_from_slot(0)
	var dirt_pos := Vector3i(4, 30, 4)
	cm.set_block_world(dirt_pos, _Blocks.TANAH_LIAT)
	inter._complete_break(dirt_pos, _Blocks.TANAH_LIAT)
	var xp_after_clay: int = sk.get_xp(_Skills.SKILL_MENAMBANG)

	# TargetHighlight shifts color dark -> gold/orange during mining and resets when idle.
	var stone_pos := Vector3i(4, 30, 0)
	cm.set_block_world(stone_pos, _Blocks.BATU)
	cam.look_at_from_position(Vector3(4.5, 30.5, 3.0), Vector3(4.5, 30.5, 0.5), Vector3.UP)
	inter._current_hit = {"hit": true, "block": stone_pos, "block_id": _Blocks.BATU}
	inter._update_highlight()
	var base_col: Color = inter._highlight_mesh.mesh.surface_get_material(0).albedo_color
	inter._mining_active = true
	inter._mining_block = stone_pos
	inter._mining_elapsed = 0.8
	inter._mining_duration = 1.0
	inter._rng.seed = 7
	inter._update_highlight()
	var mine_col: Color = inter._highlight_mesh.mesh.surface_get_material(0).albedo_color
	var mine_pos: Vector3 = inter._highlight_mesh.position
	inter._reset_mining()
	inter._update_highlight()
	var reset_col: Color = inter._highlight_mesh.mesh.surface_get_material(0).albedo_color
	var reset_pos: Vector3 = inter._highlight_mesh.position

	inter.queue_free(); cam.queue_free(); sk.free(); inv.free(); cm.queue_free()
	if xp_after_clay != 2:
		return "Shovel break on TANAH_LIAT must grant 2 mining XP (got %d)" % xp_after_clay
	if not (mine_col.r > base_col.r + 0.35 and mine_col.g > base_col.g + 0.25):
		return "TargetHighlight must shift toward gold/orange while mining (base=%s, mine=%s)" % [str(base_col), str(mine_col)]
	var base_pos := Vector3(float(stone_pos.x), float(stone_pos.y), float(stone_pos.z))
	if mine_pos.is_equal_approx(base_pos) or mine_pos.distance_to(base_pos) > 0.02:
		return "TargetHighlight must jitter subtly while mining (base=%s, mine=%s)" % [str(base_pos), str(mine_pos)]
	if not reset_col.is_equal_approx(base_col) or not reset_pos.is_equal_approx(base_pos):
		return "TargetHighlight must reset color & pos when not mining (col=%s, pos=%s)" % [str(reset_col), str(reset_pos)]
	return "OK"


func test_v12_mining_speed_cadence_crack_box_and_place_signal() -> String:
	var cm = _ChunkMgr.new()
	add_child(cm)
	cm.initialize_spawn()
	var inv = _Inventory.new()
	var sk = _Skills.new()
	var st = _Stations.new()
	var inter = InteractorScript.new()
	inter.chunk_manager = cm
	inter.inventory = inv
	inter.skill_system = sk
	inter.station_store = st
	add_child(inter)
	inter._ready()

	# Option B bare-hand gates remain strictly enforced.
	if inter.compute_break_duration(_Blocks.BATU) >= 0.0:
		inter.queue_free(); st.free(); sk.free(); inv.free(); cm.queue_free()
		return "Bare hands must still return -1.0 on BATU"
	if inter.compute_break_duration(_Blocks.KAYU_TROPIS) >= 0.0:
		inter.queue_free(); st.free(); sk.free(); inv.free(); cm.queue_free()
		return "Bare hands must still return -1.0 on KAYU_TROPIS"

	# Tuned speed: BELIUNG_KASAR breaks BATU in < 0.55s; min floor is 0.05s.
	inv.add_item(_Items.BELIUNG_KASAR, 1)
	inv.equip_from_slot(0)
	var kasar_stone: float = inter.compute_break_duration(_Blocks.BATU)
	var bush_dur: float = inter.compute_break_duration(_Blocks.SEMAK_KERING)
	inv.clear_all()
	inv.add_item(_Items.SEKOP_PUSAKA, 1)
	inv.equip_from_slot(0)
	var pusaka_dirt: float = inter.compute_break_duration(_Blocks.TANAH)

	# Tap-break on TANAH (0.11 <= 0.12) snaps immediately with 0.08s cooldown.
	inv.clear_all()
	var dirt_pos := Vector3i(4, 30, 4)
	cm.set_block_world(dirt_pos, _Blocks.TANAH)
	inter._break_cooldown = 0.0
	inter._current_hit = {"hit": true, "block": dirt_pos, "block_id": _Blocks.TANAH}
	inter._try_break_start()
	var dirt_snapped: bool = cm.get_block_world(dirt_pos) == _Blocks.UDARA
	var tap_cd: float = inter._break_cooldown

	# Non-empty PETI_KAYU still refuses break on _try_break_start().
	var chest_pos := Vector3i(5, 30, 4)
	cm.set_block_world(chest_pos, _Blocks.PETI_KAYU)
	inv.clear_all()
	inv.add_item(_Blocks.BATU, 2)
	st.transfer_inv_to_chest(chest_pos, inv, 0)
	inter._break_cooldown = 0.0
	inter._current_hit = {"hit": true, "block": chest_pos, "block_id": _Blocks.PETI_KAYU}
	inter._try_break_start()
	var chest_still_protected: bool = cm.get_block_world(chest_pos) == _Blocks.PETI_KAYU

	# Dynamic mining_hit cadence: clampf(dur * 0.34, 0.10, 0.22).
	var cad_fast: float = InteractorScript.compute_hit_cadence(0.20)
	var cad_mid: float = InteractorScript.compute_hit_cadence(0.50)
	var cad_slow: float = InteractorScript.compute_hit_cadence(1.45)

	# Inner crack-box feedback lifecycle: hidden when idle -> visible while mining -> hidden on reset & no-hit.
	var crack_mesh: MeshInstance3D = inter.get("_crack_mesh") as MeshInstance3D
	var crack_ok_init: bool = (
		crack_mesh != null
		and not crack_mesh.visible
		and crack_mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		and crack_mesh.position.is_equal_approx(Vector3(0.5, 0.5, 0.5))
	)
	var stone_pos := Vector3i(6, 30, 4)
	cm.set_block_world(stone_pos, _Blocks.BATU)
	inter._current_hit = {"hit": true, "block": stone_pos, "block_id": _Blocks.BATU}
	inter._update_highlight()
	var crack_hidden_idle: bool = crack_mesh != null and not crack_mesh.visible
	inter._mining_active = true
	inter._mining_block = stone_pos
	inter._mining_elapsed = 0.4
	inter._mining_duration = 0.5
	inter._update_highlight()
	var crack_vis_mining: bool = crack_mesh != null and crack_mesh.visible
	var crack_alpha_mining: float = 0.0
	if crack_mesh != null and crack_mesh.material_override is StandardMaterial3D:
		crack_alpha_mining = (crack_mesh.material_override as StandardMaterial3D).albedo_color.a
	elif crack_mesh != null and crack_mesh.mesh != null and crack_mesh.mesh.surface_get_material(0) is StandardMaterial3D:
		crack_alpha_mining = (crack_mesh.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color.a
	inter._reset_mining()
	var crack_hidden_after_reset: bool = crack_mesh != null and not crack_mesh.visible
	inter._update_highlight()
	var crack_hidden_after_update: bool = crack_mesh != null and not crack_mesh.visible

	# block_placed emits (bid, place_pos) on valid placement.
	var placed_events: Array = []
	inter.block_placed.connect(func(b: int, p: Vector3i) -> void: placed_events.append([b, p]))
	inv.clear_all()
	inv.add_item(_Blocks.BATU, 3)
	inter._select_slot(0)
	var base_pos := Vector3i(7, 30, 4)
	var place_pos := Vector3i(7, 31, 4)
	cm.set_block_world(base_pos, _Blocks.BATU)
	cm.set_block_world(place_pos, _Blocks.UDARA)
	inter._current_hit = {"hit": true, "block": base_pos, "normal": Vector3i.UP, "block_id": _Blocks.BATU}
	inter._try_place()
	var placed_in_world: bool = cm.get_block_world(place_pos) == _Blocks.BATU

	inter.queue_free(); st.free(); sk.free(); inv.free(); cm.queue_free()
	if kasar_stone <= 0.0 or kasar_stone >= 0.55:
		return "Expected BELIUNG_KASAR on BATU in (0, 0.55), got %.3f" % kasar_stone
	if not is_equal_approx(bush_dur, 0.05) or not is_equal_approx(pusaka_dirt, 0.05):
		return "Expected min break duration floor 0.05 (bush=%.3f, pusaka_dirt=%.3f)" % [bush_dur, pusaka_dirt]
	if not dirt_snapped or not is_equal_approx(tap_cd, 0.08):
		return "Expected TANAH instant tap break with 0.08s cooldown (snapped=%s, cd=%.3f)" % [str(dirt_snapped), tap_cd]
	if not chest_still_protected:
		return "Non-empty PETI_KAYU must stay protected on _try_break_start()"
	if not is_equal_approx(cad_fast, 0.10) or not is_equal_approx(cad_mid, 0.17) or not is_equal_approx(cad_slow, 0.22):
		return "Unexpected dynamic hit cadences: fast=%.3f mid=%.3f slow=%.3f" % [cad_fast, cad_mid, cad_slow]
	if not crack_ok_init or not crack_hidden_idle or not crack_vis_mining or crack_alpha_mining < 0.30 or not crack_hidden_after_reset or not crack_hidden_after_update:
		return "Crack-box lifecycle failed (init=%s idle=%s mining=%s alpha=%.2f reset=%s upd=%s)" % [
			str(crack_ok_init), str(crack_hidden_idle), str(crack_vis_mining), crack_alpha_mining,
			str(crack_hidden_after_reset), str(crack_hidden_after_update),
		]
	if not placed_in_world or placed_events.size() != 1 or placed_events[0] != [_Blocks.BATU, place_pos]:
		return "Expected block_placed(%d, %s) on valid placement (in_world=%s, events=%s)" % [
			_Blocks.BATU, str(place_pos), str(placed_in_world), str(placed_events),
		]
	return "OK"


func test_try_drop_selected_single_and_stack_emits_item_dropped() -> String:
	var inv := _Inventory.new()
	var inter := InteractorScript.new()
	inter.inventory = inv
	add_child(inv); add_child(inter)

	var dropped: Array = []
	var swings := {"n": 0}
	inter.item_dropped.connect(func(id: int, cnt: int, rar: int, pas: int) -> void:
		dropped.append([id, cnt, rar, pas])
	)
	inter.swing_triggered.connect(func() -> void: swings.n += 1)

	inv.add_item(_Blocks.BATU, 6)
	inter._select_slot(0)
	var ok1: bool = inter.try_drop_selected(false)
	var left1: int = int(inv.get_slot(0).count)
	var ok_all: bool = inter.try_drop_selected(true)
	var left_all: int = int(inv.get_slot(0).count)
	var ok_empty: bool = inter.try_drop_selected(false)

	inter.queue_free(); inv.free()
	if not ok1 or left1 != 5 or not ok_all or left_all != 0 or ok_empty:
		return "try_drop_selected state failed (ok1=%s left1=%d ok_all=%s left_all=%d ok_empty=%s)" % [
			str(ok1), left1, str(ok_all), left_all, str(ok_empty),
		]
	if dropped.size() != 2 or dropped[0] != [_Blocks.BATU, 1, 0, 0] or dropped[1] != [_Blocks.BATU, 5, 0, 0] or swings.n != 2:
		return "Unexpected drop events or swings: dropped=%s swings=%d" % [str(dropped), swings.n]
	return "OK"


class _MockMobManager extends Node3D:
	var hostile_pos: Vector3 = Vector3(100.0, 20.0, 100.0)

	func has_hostile_near(world_pos: Vector3, radius: float = 8.0) -> bool:
		return hostile_pos.distance_to(world_pos) <= radius


func test_tikar_tidur_sets_spawn_blocks_if_hostile_near_and_falls_back_when_broken() -> String:
	var _DayNight := preload("res://scripts/survival/day_night_cycle.gd")
	var cm := _ChunkMgr.new()
	cm.world_seed = 1337
	cm.render_distance = 3
	var inv := _Inventory.new()
	var stats := _Survival.new()
	var dn: Node = _DayNight.new()
	var mobs := _MockMobManager.new()
	var body := CharacterBody3D.new()
	body.position = Vector3(8.5, 21.0, 8.5)
	var inter := InteractorScript.new()
	inter.chunk_manager = cm
	inter.inventory = inv
	inter.survival_stats = stats
	inter.day_night = dn
	inter.mob_manager = mobs
	inter.player_body = body
	add_child(cm); add_child(inv); add_child(stats); add_child(dn); add_child(mobs); add_child(body); add_child(inter)

	cm.ensure_chunk_sync(Vector2i(0, 0))
	var bed_pos := Vector3i(8, 20, 8)
	cm.set_block_world(Vector3i(8, 19, 8), _Blocks.BATU)
	cm.set_block_world(bed_pos, _Blocks.TIKAR_TIDUR)
	cm.set_block_world(Vector3i(8, 21, 8), _Blocks.UDARA)
	cm.set_block_world(Vector3i(8, 22, 8), _Blocks.UDARA)

	var sleep_events: Array[Vector3i] = []
	var feedbacks: Array[String] = []
	var cook_events: Array[Vector3i] = []
	var ate := {"n": 0}
	inter.sleep_requested.connect(func(p: Vector3i) -> void: sleep_events.append(p))
	inter.interaction_feedback.connect(func(m: String) -> void: feedbacks.append(m))
	inter.cooking_done.connect(func(p: Vector3i) -> void: cook_events.append(p))
	inter.food_eaten.connect(func() -> void: ate.n += 1)

	inter._current_hit = {"hit": true, "block": bed_pos, "block_id": _Blocks.TIKAR_TIDUR}
	var p_bed: String = inter.get_interact_prompt()

	# 1. Daytime interact: sets bed spawn, does NOT emit sleep_requested.
	dn.time_of_day = 0.50
	inter._try_interact()
	var snap_after_day: Array = cm.get_bed_spawn_snapshot()
	var sleep_count_day: int = sleep_events.size()

	# 2. Night with hostile at 5m: rejects sleep with "monster" feedback.
	dn.time_of_day = 0.85
	mobs.hostile_pos = Vector3(13.5, 21.0, 8.5)
	feedbacks.clear()
	inter._try_interact()
	var sleep_count_hostile: int = sleep_events.size()
	var hostile_msg: String = feedbacks[feedbacks.size() - 1] if not feedbacks.is_empty() else ""

	# 3. Night with hostile at 12m: emits sleep_requested(Vector3i(8, 20, 8)).
	mobs.hostile_pos = Vector3(20.5, 21.0, 8.5)
	inter._try_interact()
	var sleep_count_clear: int = sleep_events.size()
	var sleep_target: Vector3i = sleep_events[0] if not sleep_events.is_empty() else Vector3i.ZERO

	# 4. ChunkManager.get_respawn_position returns bed while intact, falls back when broken.
	var fallback := Vector3(2.5, 30.0, 2.5)
	var respawn_with_bed: Vector3 = cm.get_respawn_position(fallback)
	cm.set_block_world(bed_pos, _Blocks.UDARA)
	var snap_after_break: Array = cm.get_bed_spawn_snapshot()
	var respawn_after_break: Vector3 = cm.get_respawn_position(fallback)

	# 5. Cook DAGING_MENTAH -> DAGING_PANGGANG on API_UNGGUN and eat DAGING_PANGGANG.
	var camp_pos := Vector3i(10, 20, 8)
	cm.set_block_world(camp_pos, _Blocks.API_UNGGUN)
	inv.clear_all()
	inv.add_item(_Items.DAGING_MENTAH, 2)
	inter._select_slot(0)
	inter._current_hit = {"hit": true, "block": camp_pos, "block_id": _Blocks.API_UNGGUN}
	var p_cook_meat: String = inter.get_interact_prompt()
	feedbacks.clear()
	inter._try_interact()
	var raw_left: int = inv.count_item(_Items.DAGING_MENTAH)
	var cooked_cnt: int = inv.count_item(_Items.DAGING_PANGGANG)
	var cook_msg: String = feedbacks[feedbacks.size() - 1] if not feedbacks.is_empty() else ""

	# Switch to DAGING_PANGGANG slot and eat it.
	inv.clear_all()
	inv.add_item(_Items.DAGING_PANGGANG, 1)
	inter._select_slot(0)
	inter._current_hit = {"hit": false}
	inter._current_liquid_hit = {"hit": false}
	var p_eat_meat: String = inter.get_interact_prompt()
	stats.hunger = 30.0
	inter._try_interact()
	var hunger_after_eat: float = stats.hunger
	var cooked_after_eat: int = inv.count_item(_Items.DAGING_PANGGANG)

	inter.queue_free(); body.queue_free(); mobs.queue_free(); dn.queue_free(); stats.free(); inv.free(); cm.queue_free()

	if p_bed != "[F] Tidur / Set Titik Spawn":
		return "Expected '[F] Tidur / Set Titik Spawn', got '%s'" % p_bed
	if snap_after_day != [8, 20, 8] or sleep_count_day != 0:
		return "Daytime TIKAR_TIDUR interact failed (snap=%s, sleeps=%d)" % [str(snap_after_day), sleep_count_day]
	if sleep_count_hostile != 0 or not hostile_msg.to_lower().contains("monster"):
		return "Hostile near bed must reject sleep with monster feedback (sleeps=%d, msg='%s')" % [sleep_count_hostile, hostile_msg]
	if sleep_count_clear != 1 or sleep_target != bed_pos:
		return "Clear night must emit sleep_requested(%s) (count=%d, target=%s)" % [str(bed_pos), sleep_count_clear, str(sleep_target)]
	if not respawn_with_bed.is_equal_approx(Vector3(8.5, 21.05, 8.5)):
		return "Expected bed respawn (8.5, 21.05, 8.5), got %s" % str(respawn_with_bed)
	if not snap_after_break.is_empty() or not respawn_after_break.is_equal_approx(fallback):
		return "Breaking TIKAR_TIDUR must clear bed spawn and fall back (snap=%s, pos=%s)" % [str(snap_after_break), str(respawn_after_break)]
	if p_cook_meat != "[F] Panggang Daging Mentah":
		return "Expected '[F] Panggang Daging Mentah', got '%s'" % p_cook_meat
	if raw_left != 1 or cooked_cnt != 1 or cook_events.size() != 1 or cook_msg != "Daging Panggang matang!":
		return "Cooking meat on campfire failed (raw=%d cooked=%d events=%d msg='%s')" % [raw_left, cooked_cnt, cook_events.size(), cook_msg]
	if p_eat_meat != "[F] Makan Daging Panggang":
		return "Expected '[F] Makan Daging Panggang', got '%s'" % p_eat_meat
	if ate.n != 1 or cooked_after_eat != 0 or hunger_after_eat <= 30.0:
		return "Eating DAGING_PANGGANG failed (ate=%d left=%d hunger=%.1f)" % [ate.n, cooked_after_eat, hunger_after_eat]
	return "OK"


func test_melee_attack_hits_exposed_mob_and_is_occluded_by_solid_wall() -> String:
	var _MobMgr := preload("res://scripts/entities/mob_manager.gd")
	var _MobReg := preload("res://scripts/entities/mob_registry.gd")

	var cm := _ChunkMgr.new()
	cm.world_seed = 1337
	cm.render_distance = 3
	var inv := _Inventory.new()
	var mobs: Node3D = _MobMgr.new()
	mobs.chunk_manager = cm
	mobs.auto_spawn_enabled = false
	var cam := Camera3D.new()
	var inter := InteractorScript.new()
	inter.chunk_manager = cm
	inter.inventory = inv
	inter.mob_manager = mobs
	inter.camera = cam

	add_child(cm); add_child(inv); add_child(mobs); add_child(cam); add_child(inter)
	cm.ensure_chunk_sync(Vector2i(0, 0))
	cm.ensure_chunk_sync(Vector2i(0, -1))

	# Carve clear air corridor from camera (0, 11.5, 0) to mob (0, 10.0, -3.0) with solid floor at y=9.
	for x in range(-1, 2):
		for z in range(-4, 2):
			cm.set_block_world(Vector3i(x, 9, z), _Blocks.BATU)
			for y in range(10, 14):
				cm.set_block_world(Vector3i(x, y, z), _Blocks.UDARA)

	cam.position = Vector3(0.0, 11.5, 0.0)
	cam.rotation = Vector3.ZERO
	inv.add_item(_Items.TOMBAK_BESI, 1)
	inter._select_slot(0)

	var mob_id: int = mobs.spawn_mob(_MobReg.HANTU_RIMBA, Vector3(0.0, 10.0, -3.0))
	if mob_id <= 0:
		inter.queue_free(); cam.queue_free(); mobs.queue_free(); inv.queue_free(); cm.queue_free()
		return "Failed to spawn HANTU_RIMBA for melee test"

	var hits: Array = []
	var swings := {"n": 0}
	if inter.has_signal("mob_hit"):
		inter.mob_hit.connect(func(k: int, p: Vector3, killed: bool) -> void:
			hits.append({"kind": k, "pos": p, "killed": killed})
		)
	inter.swing_triggered.connect(func() -> void: swings.n += 1)

	if not inter.has_method("try_attack_mob"):
		inter.queue_free(); cam.queue_free(); mobs.queue_free(); inv.queue_free(); cm.queue_free()
		return "VoxelInteractor missing try_attack_mob()"

	# 1. Clear air between camera and mob: hits for 19.0 dmg (36.0 -> 17.0) and emits mob_hit.
	var hit1: bool = bool(inter.call("try_attack_mob"))
	var hp_after_1: float = float(mobs.get_mob_state(mob_id).get("hp", -1.0))

	# 2. Immediate second call during MELEE_COOLDOWN is rejected.
	var hit_cd: bool = bool(inter.call("try_attack_mob"))

	# 3. Place solid BATU wall at (0, 11, -2) between camera and mob, reset cooldown -> blocked!
	cm.set_block_world(Vector3i(0, 11, -2), _Blocks.BATU)
	inter.set("_melee_cd", 0.0)
	var hit_walled: bool = bool(inter.call("try_attack_mob"))
	var hp_after_wall: float = float(mobs.get_mob_state(mob_id).get("hp", -1.0))

	# 4. Non-solid cross-plant (PADI_LIAR) at (0, 11, -2) does NOT occlude melee -> kills mob.
	cm.set_block_world(Vector3i(0, 11, -2), _Blocks.PADI_LIAR)
	inter.set("_melee_cd", 0.0)
	var hit_grass: bool = bool(inter.call("try_attack_mob"))
	var alive_after_kill: int = mobs.get_active_mob_count()

	inter.queue_free(); cam.queue_free(); mobs.queue_free(); inv.queue_free(); cm.queue_free()

	if not hit1 or not is_equal_approx(hp_after_1, 17.0):
		return "Exposed melee hit failed (hit1=%s, hp=%.2f expected 17.0)" % [str(hit1), hp_after_1]
	if hits.size() < 1 or int(hits[0].kind) != _MobReg.HANTU_RIMBA or bool(hits[0].killed):
		return "First mob_hit signal mismatch: %s" % str(hits)
	if swings.n < 1:
		return "Melee hit must emit swing_triggered"
	if hit_cd:
		return "Melee attack must respect MELEE_COOLDOWN"
	if hit_walled or not is_equal_approx(hp_after_wall, 17.0):
		return "Solid wall at (0,11,-2) must occlude melee attack (hit_walled=%s, hp=%.2f)" % [str(hit_walled), hp_after_wall]
	if not hit_grass or alive_after_kill != 0 or hits.size() != 2 or not bool(hits[1].killed):
		return "Non-solid PADI_LIAR must not occlude melee kill (hit_grass=%s, alive=%d, hits=%s)" % [str(hit_grass), alive_after_kill, str(hits)]
	return "OK"


class _MockThirdPersonPlayer extends CharacterBody3D:
	var third_person: bool = false
	var _eye_height: float = 1.55


func test_third_person_melee_hits_ahead_and_occludes_behind_wall() -> String:
	var _MobMgr := preload("res://scripts/entities/mob_manager.gd")
	var _MobReg := preload("res://scripts/entities/mob_registry.gd")

	var cm := _ChunkMgr.new()
	cm.world_seed = 1337
	cm.render_distance = 3
	var inv := _Inventory.new()
	var mobs: Node3D = _MobMgr.new()
	mobs.chunk_manager = cm
	mobs.auto_spawn_enabled = false
	var player := _MockThirdPersonPlayer.new()
	var cam := Camera3D.new()
	player.add_child(cam)
	var inter := InteractorScript.new()
	inter.chunk_manager = cm
	inter.inventory = inv
	inter.mob_manager = mobs
	inter.player_body = player
	inter.camera = cam

	add_child(cm); add_child(inv); add_child(mobs); add_child(player); add_child(inter)
	cm.ensure_chunk_sync(Vector2i(0, 0))
	cm.ensure_chunk_sync(Vector2i(0, -1))

	for x in range(-1, 2):
		for z in range(-4, 5):
			cm.set_block_world(Vector3i(x, 9, z), _Blocks.BATU)
			for y in range(10, 14):
				cm.set_block_world(Vector3i(x, y, z), _Blocks.UDARA)

	player.position = Vector3(0.0, 10.0, 0.0)
	player.third_person = true
	player._eye_height = 1.55
	cam.position = Vector3(0.0, 1.55, 3.4)
	cam.rotation = Vector3.ZERO
	inv.add_item(_Items.TOMBAK_BESI, 1)
	inter._select_slot(0)

	var mob_id: int = mobs.spawn_mob(_MobReg.HANTU_RIMBA, Vector3(0.0, 10.0, -2.5))
	if mob_id <= 0:
		inter.queue_free(); player.queue_free(); mobs.queue_free(); inv.queue_free(); cm.queue_free()
		return "Failed to spawn HANTU_RIMBA for 3rd-person melee test"

	# 1. Mob is 2.5m ahead of player_body (5.9m from pulled-back camera): must hit via eye pivot.
	var hit_open: bool = bool(inter.call("try_attack_mob"))
	var hp_after_open: float = float(mobs.get_mob_state(mob_id).get("hp", -1.0))

	# 2. Solid wall between player eye (z=0) and mob (z=-2.5) must still occlude melee.
	cm.set_block_world(Vector3i(0, 11, -1), _Blocks.BATU)
	inter.set("_melee_cd", 0.0)
	var hit_walled: bool = bool(inter.call("try_attack_mob"))
	var hp_after_wall: float = float(mobs.get_mob_state(mob_id).get("hp", -1.0))

	inter.queue_free(); player.queue_free(); mobs.queue_free(); inv.queue_free(); cm.queue_free()

	if not hit_open or not is_equal_approx(hp_after_open, 17.0):
		return "3rd-person melee must hit mob 2.5m ahead of player (hit=%s, hp=%.2f expected 17.0)" % [str(hit_open), hp_after_open]
	if hit_walled or not is_equal_approx(hp_after_wall, 17.0):
		return "3rd-person melee must still occlude behind solid wall (hit=%s, hp=%.2f)" % [str(hit_walled), hp_after_wall]
	return "OK"


func test_rmb_try_place_eats_daging_panggang_and_restores_hunger() -> String:
	var inv := _Inventory.new()
	var stats := _Survival.new()
	var inter := InteractorScript.new()
	inter.inventory = inv
	inter.survival_stats = stats
	add_child(inter)

	var ate := {"n": 0}
	inter.food_eaten.connect(func() -> void: ate.n += 1)

	inv.add_item(_Items.DAGING_PANGGANG, 1)
	inter._select_slot(0)
	stats.hunger = 30.0
	inter._try_place()
	var hunger_after: float = stats.hunger
	var left_cooked: int = inv.count_item(_Items.DAGING_PANGGANG)

	inv.clear_all()
	inv.add_item(_Items.DAGING_MENTAH, 1)
	inter._select_slot(0)
	var hunger_before_raw: float = 25.0
	stats.hunger = hunger_before_raw
	inter._try_place()
	var hunger_after_raw: float = stats.hunger
	var left_raw: int = inv.count_item(_Items.DAGING_MENTAH)

	inter.queue_free(); stats.free(); inv.free()

	if ate.n != 2:
		return "Expected RMB _try_place() to emit food_eaten twice for cooked+raw meat, got %d" % ate.n
	if left_cooked != 0 or hunger_after <= 30.0:
		return "RMB _try_place() failed to eat DAGING_PANGGANG (left=%d, hunger=%.1f)" % [left_cooked, hunger_after]
	if left_raw != 0 or hunger_after_raw <= hunger_before_raw:
		return "RMB _try_place() failed to eat DAGING_MENTAH (left=%d, hunger=%.1f)" % [left_raw, hunger_after_raw]
	return "OK"
