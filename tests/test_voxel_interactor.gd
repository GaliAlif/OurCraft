extends Node

const InteractorScript := preload("res://scripts/player/voxel_interactor.gd")
const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Inventory := preload("res://scripts/player/inventory.gd")
const _Skills := preload("res://scripts/player/skill_system.gd")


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

	var bare_obs: float = inter.compute_break_duration(_Blocks.OBSIDIAN)
	var bare_stone: float = inter.compute_break_duration(_Blocks.BATU)
	if bare_obs >= 0.0:
		inter.free(); inv.free(); sk.free()
		return "Bare hands must NOT be able to break OBSIDIAN (expected < 0, got %.2f)" % bare_obs

	inv.add_item(_Items.BELIUNG_BESI, 1, _Items.RARITY_BIASA, _Items.PASSIVE_NONE)
	inv.equip_from_slot(0)
	var iron_obs: float = inter.compute_break_duration(_Blocks.OBSIDIAN)
	var iron_stone: float = inter.compute_break_duration(_Blocks.BATU)
	if iron_obs <= 0.0:
		inter.free(); inv.free(); sk.free()
		return "Beliung Besi must be able to break OBSIDIAN"
	if not (iron_stone < bare_stone * 0.5):
		inter.free(); inv.free(); sk.free()
		return "Beliung Besi should mine BATU much faster than bare hands (%.2f vs %.2f)" % [iron_stone, bare_stone]

	inv.set_creative_mode(true)
	var creative_obs: float = inter.compute_break_duration(_Blocks.OBSIDIAN)
	inter.free(); inv.free(); sk.free()
	if not is_equal_approx(creative_obs, 0.0):
		return "Creative mode must break OBSIDIAN instantly (0.0s)"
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

	inter._current_hit = {"hit": true, "block_id": _Blocks.MEJA_TEMPA}
	var p_forge: String = inter.get_interact_prompt()

	inter._current_hit = {"hit": true, "block_id": _Blocks.API_UNGGUN}
	var p_camp_empty: String = inter.get_interact_prompt()

	inv.add_item(_Blocks.PADI_LIAR, 2)
	var p_camp_rice: String = inter.get_interact_prompt()

	inter._current_hit = {"hit": false}
	inter._current_liquid_hit = {"hit": true, "block_id": _Blocks.AIR}
	var p_water: String = inter.get_interact_prompt()

	inter._current_liquid_hit = {"hit": false}
	inv.clear_all()
	inv.add_item(_Blocks.BUAH_KELAPA, 1)
	var p_food: String = inter.get_interact_prompt()

	inv.clear_all()
	inv.add_item(_Blocks.BATU, 4)
	var p_none: String = inter.get_interact_prompt()

	inter.free(); inv.free()
	if p_forge != "[F] Buka Meja Tempa":
		return "Expected '[F] Buka Meja Tempa', got '%s'" % p_forge
	if p_camp_empty != "[F] Api Unggun (Pegang Padi Liar)":
		return "Expected '[F] Api Unggun (Pegang Padi Liar)', got '%s'" % p_camp_empty
	if p_camp_rice != "[F] Panggang Padi Liar":
		return "Expected '[F] Panggang Padi Liar', got '%s'" % p_camp_rice
	if p_water != "[F] Minum Air":
		return "Expected '[F] Minum Air', got '%s'" % p_water
	if p_food != "[F] Makan Buah Kelapa":
		return "Expected '[F] Makan Buah Kelapa', got '%s'" % p_food
	if p_none != "":
		return "Expected empty prompt for regular block, got '%s'" % p_none
	return "OK"
