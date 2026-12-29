class_name VoxelInteractor
extends Node3D

signal slot_changed(slot_index: int, block_id: int)
signal interaction_feedback(msg: String)
signal block_mined(block_id: int, world_pos: Vector3i)
signal mining_hit(block_id: int)
signal block_placed(block_id: int, world_pos: Vector3i)
signal swing_triggered()
signal forge_opened()
signal food_eaten()
signal water_drunk()

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")
const _Skills := preload("res://scripts/player/skill_system.gd")

const PLAYER_HALF_W: float = 0.35
const PLAYER_HEIGHT: float = 1.75

@export var reach: float = 6.0
@export var chunk_manager: Node3D
@export var player_body: CharacterBody3D
@export var camera: Camera3D
@export var inventory: Node
@export var block_physics: Node
@export var survival_stats: Node
@export var skill_system: Node

var _fallback_hotbar: Array[int] = []
var _selected_slot: int = 0
var _current_hit: Dictionary = {"hit": false}
var _current_liquid_hit: Dictionary = {"hit": false}
var _highlight_mesh: MeshInstance3D
var _break_cooldown: float = 0.0

var _mining_active: bool = false
var _mining_block: Vector3i = Vector3i(-999999, -999999, -999999)
var _mining_elapsed: float = 0.0
var _mining_duration: float = 0.0
var _mining_hit_accum: float = 0.0
var _tier_warn_cd: float = 0.0
var _rng := RandomNumberGenerator.new()


static func overlaps_player(block_pos: Vector3i, player_feet_pos: Vector3) -> bool:
	var bmin := Vector3(float(block_pos.x), float(block_pos.y), float(block_pos.z))
	var bmax := bmin + Vector3.ONE
	var pmin := Vector3(player_feet_pos.x - PLAYER_HALF_W, player_feet_pos.y, player_feet_pos.z - PLAYER_HALF_W)
	var pmax := Vector3(player_feet_pos.x + PLAYER_HALF_W, player_feet_pos.y + PLAYER_HEIGHT, player_feet_pos.z + PLAYER_HALF_W)
	return (
		bmin.x < pmax.x and bmax.x > pmin.x
		and bmin.y < pmax.y and bmax.y > pmin.y
		and bmin.z < pmax.z and bmax.z > pmin.z
	)


func _ready() -> void:
	_rng.randomize()
	_fallback_hotbar = _Blocks.hotbar_blocks()
	_create_highlight_box()
	if inventory != null and inventory.has_signal("inventory_changed"):
		inventory.inventory_changed.connect(_on_inventory_changed)
	slot_changed.emit(_selected_slot, get_selected_block())


func _on_inventory_changed() -> void:
	slot_changed.emit(_selected_slot, get_selected_block())


func _create_highlight_box() -> void:
	_highlight_mesh = MeshInstance3D.new()
	_highlight_mesh.name = "TargetHighlight"
	_highlight_mesh.top_level = true
	_highlight_mesh.visible = false

	var mesh := ArrayMesh.new()
	var s: float = 0.004
	var lo: float = -s
	var hi: float = 1.0 + s
	var c := [
		Vector3(lo, lo, lo), Vector3(hi, lo, lo), Vector3(hi, lo, hi), Vector3(lo, lo, hi),
		Vector3(lo, hi, lo), Vector3(hi, hi, lo), Vector3(hi, hi, hi), Vector3(lo, hi, hi),
	]
	var edges: Array[int] = [
		0, 1, 1, 2, 2, 3, 3, 0,
		4, 5, 5, 6, 6, 7, 7, 4,
		0, 4, 1, 5, 2, 6, 3, 7,
	]
	var verts := PackedVector3Array()
	for idx in edges:
		verts.append(c[idx])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.1, 0.08, 0.05, 0.9)
	mesh.surface_set_material(0, mat)

	_highlight_mesh.mesh = mesh
	add_child(_highlight_mesh)


func get_selected_block() -> int:
	if inventory != null and inventory.has_method("get_slot"):
		var slot: Dictionary = inventory.get_slot(_selected_slot)
		return int(slot.get("block_id", _Blocks.UDARA))
	if _fallback_hotbar.is_empty():
		return _Blocks.BATU
	return _fallback_hotbar[_selected_slot]


func get_selected_slot() -> int:
	return _selected_slot


func get_mining_progress() -> float:
	if not _mining_active or _mining_duration <= 0.0:
		return 0.0
	return clampf(_mining_elapsed / _mining_duration, 0.0, 1.0)


func is_mining() -> bool:
	return _mining_active


func get_targeted_block_id() -> int:
	if _current_hit.get("hit", false):
		return int(_current_hit.get("block_id", _Blocks.UDARA))
	return _Blocks.UDARA


func get_interact_prompt() -> String:
	var selected: int = get_selected_block()
	if _current_hit.get("hit", false):
		var hit_bid: int = int(_current_hit.get("block_id", _Blocks.UDARA))
		if hit_bid == _Blocks.MEJA_TEMPA:
			return "[F] Buka Meja Tempa"
		if hit_bid == _Blocks.API_UNGGUN:
			if selected == _Blocks.PADI_LIAR:
				return "[F] Panggang Padi Liar"
			return "[F] Api Unggun (Pegang Padi Liar)"
	if _current_liquid_hit.get("hit", false) and int(_current_liquid_hit.get("block_id", _Blocks.UDARA)) == _Blocks.AIR:
		return "[F] Minum Air"
	if _Blocks.is_edible(selected):
		return "[F] Makan %s" % _Blocks.get_name_id(selected)
	return ""


func is_near_forge(radius: int = 4) -> bool:
	if chunk_manager == null or player_body == null:
		return false
	if chunk_manager.has_method("has_block_near"):
		return bool(chunk_manager.has_block_near(player_body.global_position, _Blocks.MEJA_TEMPA, radius))
	return false


func compute_break_duration(block_id: int) -> float:
	if not _Blocks.is_breakable(block_id):
		return -1.0
	if inventory != null and bool(inventory.creative_mode):
		return 0.0
	var mods: Dictionary = {}
	if inventory != null and inventory.has_method("get_equipment_modifiers"):
		mods = inventory.get_equipment_modifiers()
	var min_tier: int = _Blocks.get_min_pickaxe_tier(block_id)
	if min_tier > 0 and int(mods.get("pickaxe_tier", 0)) < min_tier:
		return -1.0

	var hardness: float = _Blocks.get_hardness(block_id)
	var tool_kind: int = _Blocks.get_preferred_tool_kind(block_id)
	var tool_speed: float = 1.0
	var skill_speed: float = 1.0
	if tool_kind == _Blocks.TOOL_PICKAXE:
		tool_speed = maxf(1.0, float(mods.get("pickaxe_speed", 1.0)))
		if skill_system != null and skill_system.has_method("get_speed_mult"):
			skill_speed = float(skill_system.get_speed_mult(_Skills.SKILL_MENAMBANG))
	elif tool_kind == _Blocks.TOOL_AXE:
		tool_speed = maxf(1.0, float(mods.get("axe_speed", 1.0)))
		if skill_system != null and skill_system.has_method("get_speed_mult"):
			skill_speed = float(skill_system.get_speed_mult(_Skills.SKILL_MENEBANG))

	var exhausted_extra: float = float(survival_stats.get_break_cooldown()) if survival_stats != null else 0.0
	return maxf(0.08, (hardness / (tool_speed * skill_speed)) + exhausted_extra)


func _reset_mining() -> void:
	_mining_active = false
	_mining_elapsed = 0.0
	_mining_duration = 0.0
	_mining_hit_accum = 0.0
	_mining_block = Vector3i(-999999, -999999, -999999)


func _select_slot(idx: int) -> void:
	_selected_slot = posmod(idx, 8)
	slot_changed.emit(_selected_slot, get_selected_block())


func _process(delta: float) -> void:
	if _break_cooldown > 0.0:
		_break_cooldown = maxf(0.0, _break_cooldown - delta)
	if _tier_warn_cd > 0.0:
		_tier_warn_cd = maxf(0.0, _tier_warn_cd - delta)

	if camera == null or chunk_manager == null or not chunk_manager.has_method("get_block_world"):
		return
	var origin: Vector3 = camera.global_position
	var dir: Vector3 = -camera.global_transform.basis.z
	_current_hit = _Math.raycast_dda(origin, dir, reach, chunk_manager.get_block_world)
	var hit_bid: int = int(_current_hit.get("block_id", _Blocks.UDARA)) if _current_hit.get("hit", false) else _Blocks.UDARA
	if hit_bid == _Blocks.MEJA_TEMPA or hit_bid == _Blocks.API_UNGGUN:
		_current_liquid_hit = {"hit": false}
	else:
		_current_liquid_hit = _Math.raycast_dda(origin, dir, reach, chunk_manager.get_block_world, true)

	if _highlight_mesh != null:
		if _current_hit.get("hit", false):
			var b: Vector3i = _current_hit.block
			_highlight_mesh.global_position = Vector3(float(b.x), float(b.y), float(b.z))
			_highlight_mesh.visible = true
		else:
			_highlight_mesh.visible = false

	# Hold-to-mine loop when captured & pressing break_block.
	var can_hold: bool = (
		Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED
		and (player_body == null or not bool(player_body.get("ui_open")))
		and Input.is_action_pressed("break_block")
	)
	if can_hold and _current_hit.get("hit", false) and _break_cooldown <= 0.0:
		var pos: Vector3i = _current_hit.block
		var bid: int = int(_current_hit.get("block_id", _Blocks.UDARA))
		var dur: float = compute_break_duration(bid)
		if dur < 0.0:
			_reset_mining()
			if _Blocks.get_min_pickaxe_tier(bid) >= 4 and _tier_warn_cd <= 0.0:
				_tier_warn_cd = 1.2
				interaction_feedback.emit("Butuh minimal Beliung Besi untuk menggali %s!" % _Blocks.get_name_id(bid))
		elif dur <= 0.01:
			_reset_mining()
			_complete_break(pos, bid)
			_break_cooldown = 0.14
		else:
			if not _mining_active or _mining_block != pos:
				_mining_active = true
				_mining_block = pos
				_mining_elapsed = 0.0
				_mining_duration = dur
				_mining_hit_accum = 0.0
				mining_hit.emit(bid)
			else:
				_mining_duration = dur
			_mining_elapsed += delta
			_mining_hit_accum += delta
			if _mining_hit_accum >= 0.22:
				_mining_hit_accum = 0.0
				mining_hit.emit(bid)
			if _mining_elapsed >= _mining_duration:
				_reset_mining()
				_complete_break(pos, bid)
				_break_cooldown = 0.12
	else:
		if _mining_active:
			_reset_mining()


func _unhandled_input(event: InputEvent) -> void:
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		return

	for i in range(1, 9):
		if event.is_action_pressed("slot_%d" % i):
			_select_slot(i - 1)
			return

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_select_slot(_selected_slot - 1)
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_select_slot(_selected_slot + 1)
			return

	if event.is_action_pressed("break_block"):
		_try_break_start()
	elif event.is_action_pressed("place_block"):
		_try_place()
	elif event.is_action_pressed("interact"):
		_try_interact()


func _try_break_start() -> void:
	swing_triggered.emit()
	if _break_cooldown > 0.0 or not _current_hit.get("hit", false) or chunk_manager == null:
		return
	var bid: int = int(_current_hit.get("block_id", _Blocks.UDARA))
	var pos: Vector3i = _current_hit.block
	var dur: float = compute_break_duration(bid)
	if dur < 0.0:
		if _Blocks.get_min_pickaxe_tier(bid) >= 4 and _tier_warn_cd <= 0.0:
			_tier_warn_cd = 1.2
			interaction_feedback.emit("Butuh minimal Beliung Besi untuk menggali %s!" % _Blocks.get_name_id(bid))
		return
	if dur <= 0.16:
		_reset_mining()
		_complete_break(pos, bid)
		_break_cooldown = 0.14
	else:
		_mining_active = true
		_mining_block = pos
		_mining_elapsed = 0.0
		_mining_duration = dur
		_mining_hit_accum = 0.0
		mining_hit.emit(bid)


func _complete_break(pos: Vector3i, bid: int) -> void:
	if chunk_manager == null or not _Blocks.is_breakable(bid):
		return
	if not chunk_manager.set_block_world(pos, _Blocks.UDARA, true):
		return

	var is_creative: bool = inventory != null and bool(inventory.creative_mode)
	var drop_count: int = 1

	if not is_creative:
		var mods: Dictionary = inventory.get_equipment_modifiers() if (inventory != null and inventory.has_method("get_equipment_modifiers")) else {}
		var tool_kind: int = _Blocks.get_preferred_tool_kind(bid)
		var stamina_cost: float = 7.0
		var bonus_chance: float = 0.0

		if tool_kind == _Blocks.TOOL_PICKAXE:
			stamina_cost *= float(mods.get("pickaxe_stamina_mult", 1.0))
			if skill_system != null:
				stamina_cost *= float(skill_system.get_stamina_mult(_Skills.SKILL_MENAMBANG))
				bonus_chance += float(skill_system.get_bonus_drop_chance(_Skills.SKILL_MENAMBANG))
				var xp_amt: int = 6
				if bid == _Blocks.BATU_BARA or bid == _Blocks.BIJIH_TEMBAGA or bid == _Blocks.BIJIH_BESI:
					xp_amt = 14
					bonus_chance += float(mods.get("bonus_ore_chance", 0.0))
				elif bid == _Blocks.OBSIDIAN or bid == _Blocks.BATU_PUSAKA:
					xp_amt = 25
					bonus_chance += float(mods.get("bonus_ore_chance", 0.0))
				skill_system.add_xp(_Skills.SKILL_MENAMBANG, xp_amt)
		elif tool_kind == _Blocks.TOOL_AXE:
			stamina_cost *= float(mods.get("axe_stamina_mult", 1.0))
			if skill_system != null:
				stamina_cost *= float(skill_system.get_stamina_mult(_Skills.SKILL_MENEBANG))
				bonus_chance += float(skill_system.get_bonus_drop_chance(_Skills.SKILL_MENEBANG))
				if _Blocks.is_natural_log(bid) or bid == _Blocks.BAMBU:
					bonus_chance += float(mods.get("bonus_wood_chance", 0.0))
					skill_system.add_xp(_Skills.SKILL_MENEBANG, 8)
		else:
			if skill_system != null and (bid == _Blocks.TANAH or bid == _Blocks.PASIR or bid == _Blocks.KERIKIL):
				skill_system.add_xp(_Skills.SKILL_MENAMBANG, 2)

		if survival_stats != null:
			survival_stats.consume_stamina(stamina_cost)
			_break_cooldown = maxf(_break_cooldown, float(survival_stats.get_break_cooldown()))

		if bonus_chance > 0.0 and _rng.randf() < minf(0.65, bonus_chance):
			drop_count = 2

	if (not is_creative) and inventory != null and inventory.has_method("add_item"):
		inventory.add_item(bid, drop_count)
	if block_physics != null and block_physics.has_method("on_block_broken"):
		block_physics.on_block_broken(pos, bid)
	block_mined.emit(bid, pos)


func _try_place() -> void:
	var bid: int = get_selected_block()
	if bid == _Blocks.UDARA:
		return
	# Non-placeable items: food can be eaten with RMB; gear (>=100) is never placed as a block.
	if not _Blocks.is_placeable(bid):
		if _Blocks.is_edible(bid):
			_try_eat_selected()
		return
	if not _current_hit.get("hit", false) or chunk_manager == null:
		return
	var normal: Vector3i = _current_hit.get("normal", Vector3i.ZERO)
	if normal == Vector3i.ZERO:
		return
	var place_pos: Vector3i = _current_hit.block + normal
	if place_pos.y <= 0 or place_pos.y >= _Math.CHUNK_H:
		return
	var existing: int = int(chunk_manager.get_block_world(place_pos))
	if existing != _Blocks.UDARA and not _Blocks.is_liquid(existing):
		return
	if _Blocks.is_solid(bid) and player_body != null:
		if overlaps_player(place_pos, player_body.global_position):
			return
	if chunk_manager.set_block_world(place_pos, bid, true):
		if inventory != null and inventory.has_method("consume_slot"):
			inventory.consume_slot(_selected_slot, 1)
		if block_physics != null and block_physics.has_method("on_block_placed"):
			block_physics.on_block_placed(place_pos, bid)
		block_placed.emit(bid, place_pos)
		if bid == _Blocks.API_UNGGUN:
			interaction_feedback.emit("Api Unggun dipasang! Titik respawn diperbarui")
		elif bid == _Blocks.MEJA_TEMPA:
			interaction_feedback.emit("Meja Tempa dipasang! Arahkan & tekan F untuk menempa")


func _try_eat_selected() -> bool:
	if survival_stats == null or inventory == null:
		return false
	var bid: int = get_selected_block()
	if not _Blocks.is_edible(bid):
		return false
	if not inventory.consume_slot(_selected_slot, 1):
		return false
	survival_stats.consume_food(bid)
	food_eaten.emit()
	interaction_feedback.emit("Makan %s (+%d Lapar%s)" % [
		_Blocks.get_name_id(bid),
		int(_Blocks.get_food_hunger(bid)),
		(", +%d Haus" % int(_Blocks.get_food_thirst(bid))) if _Blocks.get_food_thirst(bid) > 0.0 else "",
	])
	return true


func _try_interact() -> void:
	if chunk_manager == null or camera == null:
		return
	var selected: int = get_selected_block()

	# 0. Looking at Meja Tempa: open unified Craft & Tempa tab in Forge mode.
	if _current_hit.get("hit", false) and int(_current_hit.get("block_id", _Blocks.UDARA)) == _Blocks.MEJA_TEMPA:
		forge_opened.emit()
		return

	# 1. Looking at Api Unggun: cook Padi Liar into Nasi Panggang.
	if _current_hit.get("hit", false) and int(_current_hit.get("block_id", _Blocks.UDARA)) == _Blocks.API_UNGGUN:
		if selected == _Blocks.PADI_LIAR and inventory != null:
			if inventory.cook_rice_in_slot(_selected_slot):
				interaction_feedback.emit("Memanggang: +1 Nasi Panggang")
			return
		interaction_feedback.emit("Pegang Padi Liar lalu tekan F untuk memanggang")
		return

	# 2. Looking at Air (water): drink directly.
	var liq_hit: Dictionary = _Math.raycast_dda(
		camera.global_position, -camera.global_transform.basis.z, reach, chunk_manager.get_block_world, true
	)
	if liq_hit.get("hit", false) and int(liq_hit.get("block_id", _Blocks.UDARA)) == _Blocks.AIR:
		if survival_stats != null:
			survival_stats.drink_water()
			water_drunk.emit()
			interaction_feedback.emit("Minum air segar (+35 Haus)")
		return

	# 3. Holding edible food: eat it.
	if _Blocks.is_edible(selected):
		_try_eat_selected()
