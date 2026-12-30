class_name VoxelInteractor
extends Node3D

signal slot_changed(slot_index: int, block_id: int)
signal interaction_feedback(msg: String)
signal block_mined(block_id: int, world_pos: Vector3i)
signal mining_hit(block_id: int)
signal block_placed(block_id: int, world_pos: Vector3i)
signal item_dropped(item_id: int, count: int, rarity: int, passive_id: int)
signal swing_triggered()
signal forge_opened()
signal chest_opened(wpos: Vector3i)
signal furnace_opened(wpos: Vector3i)
signal water_bottled(wpos: Vector3i)
signal cooking_done(wpos: Vector3i)
signal station_interacted(wpos: Vector3i, kind: String)
signal food_eaten()
signal water_drunk()
signal sleep_requested(wpos: Vector3i)
signal mob_hit(kind: int, world_pos: Vector3, killed: bool)
signal door_toggled(wpos: Vector3i, is_open: bool)
signal soil_tilled(wpos: Vector3i)
signal fluid_bucket_used(wpos: Vector3i, is_pour: bool, liquid_id: int)

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")
const _Skills := preload("res://scripts/player/skill_system.gd")
const _Biomes := preload("res://scripts/world/biome_registry.gd")

const PLAYER_HALF_W: float = 0.35
const PLAYER_HEIGHT: float = 1.75
const COMBAT_REACH: float = 3.6
const MELEE_COOLDOWN: float = 0.38
const _HL_BASE_COLOR := Color(0.1, 0.08, 0.05, 0.9)
const _HL_MINE_COLOR := Color(1.0, 0.62, 0.12, 0.95)
const _HL_BREAK_COLOR := Color(0.98, 0.32, 0.08, 0.98)
const _CRACK_START_COLOR := Color(0.78, 0.44, 0.08, 0.16)
const _CRACK_END_COLOR := Color(0.96, 0.24, 0.06, 0.52)

@export var reach: float = 6.0
@export var chunk_manager: Node3D
@export var player_body: CharacterBody3D
@export var camera: Camera3D
@export var inventory: Node
@export var block_physics: Node
@export var survival_stats: Node
@export var skill_system: Node
@export var station_store: Node
@export var block_meta_store: Node
@export var crop_manager: Node
@export var dropped_item_manager: Node3D
@export var mob_manager: Node3D
@export var day_night: Node

var _fallback_hotbar: Array[int] = []
var _selected_slot: int = 0
var _current_hit: Dictionary = {"hit": false}
var _current_liquid_hit: Dictionary = {"hit": false}
var _highlight_mesh: MeshInstance3D
var _highlight_mat: StandardMaterial3D
var _crack_mesh: MeshInstance3D
var _crack_mat: StandardMaterial3D
var _break_cooldown: float = 0.0
var _melee_cd: float = 0.0
var _solid_block_cb: Callable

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
	_solid_block_cb = Callable(self, "_get_solid_block_for_melee")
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
	_highlight_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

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

	_highlight_mat = StandardMaterial3D.new()
	_highlight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_highlight_mat.albedo_color = _HL_BASE_COLOR
	mesh.surface_set_material(0, _highlight_mat)

	_highlight_mesh.mesh = mesh

	_crack_mesh = MeshInstance3D.new()
	_crack_mesh.name = "CrackOverlay"
	_crack_mesh.visible = false
	_crack_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crack_mesh.position = Vector3(0.5, 0.5, 0.5)
	var crack_box := BoxMesh.new()
	crack_box.size = Vector3.ONE
	_crack_mat = StandardMaterial3D.new()
	_crack_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_crack_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_crack_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_crack_mat.albedo_color = _CRACK_START_COLOR
	crack_box.material = _crack_mat
	_crack_mesh.mesh = crack_box
	_highlight_mesh.add_child(_crack_mesh)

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
		if hit_bid == _Blocks.PETI_KAYU:
			return "[F] Buka Peti Kayu"
		if hit_bid == _Blocks.TUNGKU:
			return "[F] Buka Tungku"
		if hit_bid == _Blocks.MEJA_TEMPA:
			return "[F] Buka Meja Tempa"
		if hit_bid == _Blocks.TIKAR_TIDUR:
			return "[F] Tidur / Set Titik Spawn"
		if hit_bid == _Blocks.PINTU_KAYU:
			var hit_pos: Vector3i = _current_hit.get("block", Vector3i.ZERO)
			var is_open: bool = block_meta_store != null and block_meta_store.has_method("is_door_open") and bool(block_meta_store.is_door_open(hit_pos))
			return "[F] Tutup Pintu" if is_open else "[F] Buka Pintu"
		if hit_bid == _Blocks.API_UNGGUN:
			if selected == _Items.DAGING_MENTAH:
				return "[F] Panggang Daging Mentah"
			if selected == _Blocks.PADI_LIAR:
				return "[F] Panggang Padi Liar"
			return "[F] Api Unggun (Pegang Padi/Daging)"
	if _current_liquid_hit.get("hit", false) and int(_current_liquid_hit.get("block_id", _Blocks.UDARA)) == _Blocks.AIR:
		if selected == _Items.TABUNG_AIR:
			return "[F] Isi Tabung Air"
		return "[F] Minum Air"
	if selected == _Items.TABUNG_AIR_ISI:
		return "[F] Minum Tabung Air"
	if _Blocks.is_edible(selected):
		return "[F] Makan %s" % _Blocks.get_name_id(selected)
	if _Items.is_edible_item(selected):
		return "[F] Makan %s" % _Items.get_item_name(selected)
	return ""


static func _tier_gate_message(block_id: int) -> String:
	var min_tier: int = _Blocks.get_min_tool_tier(block_id)
	if min_tier <= 0:
		return ""
	var tool_kind: int = _Blocks.get_preferred_tool_kind(block_id)
	if tool_kind == _Blocks.TOOL_AXE:
		return "Butuh minimal Kapak Batu Kasar untuk menebang kayu!"
	if tool_kind == _Blocks.TOOL_PICKAXE:
		var name_str: String = _Blocks.get_name_id(block_id)
		match min_tier:
			1: return "Butuh minimal Beliung Batu Kasar untuk menggali %s!" % name_str
			2: return "Butuh minimal Beliung Batu untuk menggali %s!" % name_str
			3: return "Butuh minimal Beliung Tembaga untuk menggali %s!" % name_str
			_: return "Butuh minimal Beliung Besi untuk menggali %s!" % name_str
	return ""


func _station_block_reason(pos: Vector3i, bid: int) -> String:
	if station_store == null:
		return ""
	if bid == _Blocks.PETI_KAYU and station_store.has_method("is_chest_nonempty") and bool(station_store.is_chest_nonempty(pos)):
		return "Kosongkan Peti Kayu terlebih dahulu!"
	if bid == _Blocks.TUNGKU and station_store.has_method("is_furnace_nonempty") and bool(station_store.is_furnace_nonempty(pos)):
		return "Kosongkan Tungku terlebih dahulu!"
	return ""


func is_near_forge(radius: int = 4) -> bool:
	if chunk_manager == null or player_body == null:
		return false
	if chunk_manager.has_method("has_block_near"):
		var ppos: Vector3 = player_body.global_position if player_body.is_inside_tree() else player_body.position
		return bool(chunk_manager.has_block_near(ppos, _Blocks.MEJA_TEMPA, radius))
	return false


func find_nearest_forge_pos(radius: int = 4) -> Dictionary:
	if chunk_manager == null or player_body == null:
		return {"found": false, "pos": Vector3i.ZERO}
	if chunk_manager.has_method("find_nearest_block_in_radius"):
		var ppos: Vector3 = player_body.global_position if player_body.is_inside_tree() else player_body.position
		return chunk_manager.find_nearest_block_in_radius(ppos, _Blocks.MEJA_TEMPA, float(radius))
	return {"found": false, "pos": Vector3i.ZERO}


func compute_break_duration(block_id: int) -> float:
	if not _Blocks.is_breakable(block_id):
		return -1.0
	if inventory != null and bool(inventory.creative_mode):
		return 0.0
	var mods: Dictionary = {}
	if inventory != null and inventory.has_method("get_equipment_modifiers"):
		mods = inventory.get_equipment_modifiers()
	var min_tier: int = _Blocks.get_min_tool_tier(block_id)
	var tool_kind: int = _Blocks.get_preferred_tool_kind(block_id)
	if min_tier > 0:
		if tool_kind == _Blocks.TOOL_AXE and int(mods.get("axe_tier", 0)) < min_tier:
			return -1.0
		if tool_kind == _Blocks.TOOL_PICKAXE and int(mods.get("pickaxe_tier", 0)) < min_tier:
			return -1.0

	var hardness: float = _Blocks.get_hardness(block_id)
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
	elif tool_kind == _Blocks.TOOL_SHOVEL:
		tool_speed = maxf(1.0, float(mods.get("shovel_speed", 1.0)))
		if skill_system != null and skill_system.has_method("get_speed_mult"):
			skill_speed = float(skill_system.get_speed_mult(_Skills.SKILL_MENAMBANG))

	var exhausted_extra: float = float(survival_stats.get_break_cooldown()) if survival_stats != null else 0.0
	return maxf(0.05, (hardness / (tool_speed * skill_speed)) + exhausted_extra)


static func compute_hit_cadence(duration: float) -> float:
	return clampf(duration * 0.34, 0.10, 0.22)


func _reset_mining() -> void:
	_mining_active = false
	_mining_elapsed = 0.0
	_mining_duration = 0.0
	_mining_hit_accum = 0.0
	_mining_block = Vector3i(-999999, -999999, -999999)
	if _crack_mesh != null:
		_crack_mesh.visible = false


func _select_slot(idx: int) -> void:
	_selected_slot = posmod(idx, 8)
	slot_changed.emit(_selected_slot, get_selected_block())


func _get_solid_block_for_melee(wpos: Vector3i) -> int:
	if chunk_manager == null or not chunk_manager.has_method("get_block_world"):
		return _Blocks.UDARA
	if chunk_manager.has_method("is_block_solid_for_entity"):
		return _Blocks.BATU if bool(chunk_manager.is_block_solid_for_entity(wpos)) else _Blocks.UDARA
	var bid: int = int(chunk_manager.get_block_world(wpos))
	return _Blocks.BATU if _Blocks.is_solid(bid) else _Blocks.UDARA


func _compute_cardinal_facing() -> int:
	if camera == null:
		return 0
	var basis: Basis = camera.global_transform.basis if camera.is_inside_tree() else camera.transform.basis
	var fwd: Vector3 = -basis.z
	if absf(fwd.z) >= absf(fwd.x):
		return 0 if fwd.z >= 0.0 else 1
	return 2 if fwd.x >= 0.0 else 3


static func _compute_ladder_facing(normal: Vector3i, fallback_facing: int) -> int:
	if normal == Vector3i(0, 0, -1):
		return 0
	if normal == Vector3i(0, 0, 1):
		return 1
	if normal == Vector3i(-1, 0, 0):
		return 2
	if normal == Vector3i(1, 0, 0):
		return 3
	return fallback_facing


static func _ray_block_entry_dist(origin: Vector3, dir: Vector3, bpos: Vector3i) -> float:
	var bmin := Vector3(float(bpos.x), float(bpos.y), float(bpos.z))
	var bmax := bmin + Vector3.ONE
	var t_min: float = 0.0
	var t_max: float = INF
	for axis in range(3):
		var d: float = dir[axis]
		var o: float = origin[axis]
		if absf(d) < 0.000001:
			if o < bmin[axis] or o > bmax[axis]:
				return INF
		else:
			var inv_d: float = 1.0 / d
			var t1: float = (bmin[axis] - o) * inv_d
			var t2: float = (bmax[axis] - o) * inv_d
			if t1 > t2:
				var tmp: float = t1
				t1 = t2
				t2 = tmp
			t_min = maxf(t_min, t1)
			t_max = minf(t_max, t2)
			if t_min > t_max:
				return INF
	return t_min


func _get_ray_origin() -> Vector3:
	if player_body != null and bool(player_body.get("third_person")):
		var eye_h: Variant = player_body.get("_eye_height")
		var h: float = float(eye_h) if (eye_h is float or eye_h is int) and float(eye_h) > 0.0 else 1.55
		var ppos: Vector3 = player_body.global_position if player_body.is_inside_tree() else player_body.position
		return ppos + Vector3(0.0, h, 0.0)
	if camera == null:
		return Vector3.ZERO
	return camera.global_position if camera.is_inside_tree() else camera.position


func try_attack_mob() -> bool:
	if _melee_cd > 0.0 or mob_manager == null or not mob_manager.has_method("raycast_mob") or camera == null:
		return false
	var origin: Vector3 = _get_ray_origin()
	var basis: Basis = camera.global_transform.basis if camera.is_inside_tree() else camera.transform.basis
	var dir: Vector3 = -basis.z.normalized()
	var mhit: Dictionary = mob_manager.raycast_mob(origin, dir, COMBAT_REACH)
	if not bool(mhit.get("hit", false)):
		return false

	# Solid-wall occlusion check: never strike a mob through a closer solid block.
	if chunk_manager != null and chunk_manager.has_method("get_block_world"):
		if not _solid_block_cb.is_valid():
			_solid_block_cb = Callable(self, "_get_solid_block_for_melee")
		var bhit: Dictionary = _Math.raycast_dda(origin, dir, COMBAT_REACH, _solid_block_cb, false)
		if bool(bhit.get("hit", false)):
			var block_dist: float = _ray_block_entry_dist(origin, dir, bhit.block as Vector3i)
			if block_dist < float(mhit.get("dist", INF)):
				return false

	var dmg: float = _Items.get_weapon_damage(get_selected_block())
	var res: Dictionary = mob_manager.damage_mob(int(mhit.mob_id), dmg, dir)
	if bool(res.get("ok", false)):
		_melee_cd = MELEE_COOLDOWN
		swing_triggered.emit()
		mob_hit.emit(int(mhit.kind), mhit.pos as Vector3, bool(res.get("killed", false)))
		return true
	return false


func _process(delta: float) -> void:
	if _break_cooldown > 0.0:
		_break_cooldown = maxf(0.0, _break_cooldown - delta)
	if _melee_cd > 0.0:
		_melee_cd = maxf(0.0, _melee_cd - delta)
	if _tier_warn_cd > 0.0:
		_tier_warn_cd = maxf(0.0, _tier_warn_cd - delta)

	var ui_open: bool = player_body != null and bool(player_body.get("ui_open"))
	if player_body != null and "is_blocking" in player_body:
		var input_ok: bool = (Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED) or (DisplayServer.get_name() == "headless")
		player_body.is_blocking = input_ok and (not ui_open) and _Items.is_shield(get_selected_block()) and Input.is_action_pressed("place_block")

	if camera == null or chunk_manager == null or not chunk_manager.has_method("get_block_world"):
		return
	var origin: Vector3 = _get_ray_origin()
	var dir: Vector3 = -camera.global_transform.basis.z
	_current_hit = _Math.raycast_dda(origin, dir, reach, chunk_manager.get_block_world)
	var hit_bid: int = int(_current_hit.get("block_id", _Blocks.UDARA)) if _current_hit.get("hit", false) else _Blocks.UDARA
	if hit_bid == _Blocks.MEJA_TEMPA or hit_bid == _Blocks.API_UNGGUN or hit_bid == _Blocks.PETI_KAYU or hit_bid == _Blocks.TUNGKU or hit_bid == _Blocks.TIKAR_TIDUR or hit_bid == _Blocks.PINTU_KAYU:
		_current_liquid_hit = {"hit": false}
	else:
		_current_liquid_hit = _Math.raycast_dda(origin, dir, reach, chunk_manager.get_block_world, true)

	if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED and (not ui_open) and Input.is_action_just_pressed("break_block"):
		if try_attack_mob():
			_reset_mining()
			_break_cooldown = maxf(_break_cooldown, MELEE_COOLDOWN)
			_update_highlight()
			return

	# Hold-to-mine loop when captured & pressing break_block.
	var can_hold: bool = (
		Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED
		and (not ui_open)
		and Input.is_action_pressed("break_block")
	)
	if can_hold and _current_hit.get("hit", false) and _break_cooldown <= 0.0:
		var pos: Vector3i = _current_hit.block
		var bid: int = int(_current_hit.get("block_id", _Blocks.UDARA))
		var blocked_msg: String = _station_block_reason(pos, bid)
		if blocked_msg != "":
			_reset_mining()
			if _tier_warn_cd <= 0.0:
				_tier_warn_cd = 1.2
				interaction_feedback.emit(blocked_msg)
		else:
			var dur: float = compute_break_duration(bid)
			if dur < 0.0:
				_reset_mining()
				var warn_msg: String = _tier_gate_message(bid)
				if warn_msg != "" and _tier_warn_cd <= 0.0:
					_tier_warn_cd = 1.2
					interaction_feedback.emit(warn_msg)
			elif dur <= 0.01:
				_reset_mining()
				_complete_break(pos, bid)
				_break_cooldown = 0.08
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
				var hit_cadence: float = compute_hit_cadence(_mining_duration)
				if _mining_hit_accum >= hit_cadence:
					_mining_hit_accum = 0.0
					mining_hit.emit(bid)
				if _mining_elapsed >= _mining_duration:
					_reset_mining()
					_complete_break(pos, bid)
					_break_cooldown = 0.06
	else:
		if _mining_active:
			_reset_mining()

	_update_highlight()


func _update_highlight() -> void:
	if _highlight_mesh == null:
		return
	if _current_hit.get("hit", false):
		var b: Vector3i = _current_hit.block
		var base_pos := Vector3(float(b.x), float(b.y), float(b.z))
		var prog: float = get_mining_progress() if (_mining_active and _mining_block == b) else 0.0
		var next_pos: Vector3 = base_pos
		if prog > 0.0:
			var amp: float = 0.008 * prog
			next_pos += Vector3(_rng.randf_range(-amp, amp), _rng.randf_range(-amp, amp), _rng.randf_range(-amp, amp))
			if _highlight_mat != null:
				if prog <= 0.55:
					_highlight_mat.albedo_color = _HL_BASE_COLOR.lerp(_HL_MINE_COLOR, prog / 0.55)
				else:
					_highlight_mat.albedo_color = _HL_MINE_COLOR.lerp(_HL_BREAK_COLOR, (prog - 0.55) / 0.45)
			if _crack_mesh != null:
				var sc: float = maxf(1.002, lerpf(1.015, 1.003, prog) + sin(_mining_elapsed * 22.0) * 0.002)
				_crack_mesh.scale = Vector3.ONE * sc
				if _crack_mat != null:
					_crack_mat.albedo_color = _CRACK_START_COLOR.lerp(_CRACK_END_COLOR, prog)
				_crack_mesh.visible = true
		else:
			if _highlight_mat != null:
				_highlight_mat.albedo_color = _HL_BASE_COLOR
			if _crack_mesh != null:
				_crack_mesh.visible = false
		if _highlight_mesh.is_inside_tree():
			_highlight_mesh.global_position = next_pos
		else:
			_highlight_mesh.position = next_pos
		_highlight_mesh.visible = true
	else:
		_highlight_mesh.visible = false
		if _crack_mesh != null:
			_crack_mesh.visible = false
		if _highlight_mat != null:
			_highlight_mat.albedo_color = _HL_BASE_COLOR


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
	elif event.is_action_pressed("drop_item"):
		var drop_all: bool = (event is InputEventWithModifiers) and ((event as InputEventWithModifiers).ctrl_pressed or (event as InputEventWithModifiers).shift_pressed)
		try_drop_selected(drop_all)


func try_drop_selected(drop_all: bool = false) -> bool:
	if inventory == null or not inventory.has_method("take_from_slot"):
		return false
	var taken: Dictionary = inventory.take_from_slot(_selected_slot, -1 if drop_all else 1)
	if taken.is_empty():
		return false
	swing_triggered.emit()
	item_dropped.emit(
		int(taken.block_id),
		int(taken.count),
		int(taken.get("rarity", 0)),
		int(taken.get("passive_id", 0))
	)
	return true


func _try_break_start() -> void:
	if try_attack_mob():
		_reset_mining()
		_break_cooldown = maxf(_break_cooldown, MELEE_COOLDOWN)
		return
	swing_triggered.emit()
	if _break_cooldown > 0.0 or not _current_hit.get("hit", false) or chunk_manager == null:
		return
	var bid: int = int(_current_hit.get("block_id", _Blocks.UDARA))
	var pos: Vector3i = _current_hit.block
	var blocked_msg: String = _station_block_reason(pos, bid)
	if blocked_msg != "":
		if _tier_warn_cd <= 0.0:
			_tier_warn_cd = 1.2
			interaction_feedback.emit(blocked_msg)
		return
	var dur: float = compute_break_duration(bid)
	if dur < 0.0:
		var warn_msg: String = _tier_gate_message(bid)
		if warn_msg != "" and _tier_warn_cd <= 0.0:
			_tier_warn_cd = 1.2
			interaction_feedback.emit(warn_msg)
		return
	if dur <= 0.12:
		_reset_mining()
		_complete_break(pos, bid)
		_break_cooldown = 0.08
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
	var blocked_msg: String = _station_block_reason(pos, bid)
	if blocked_msg != "":
		if _tier_warn_cd <= 0.0:
			_tier_warn_cd = 1.2
			interaction_feedback.emit(blocked_msg)
		return
	var has_door_pair: bool = false
	var door_pair_pos := Vector3i.ZERO
	if bid == _Blocks.PINTU_KAYU:
		if block_meta_store != null and block_meta_store.has_method("has_door") and bool(block_meta_store.has_door(pos)):
			door_pair_pos = block_meta_store.get_door_pair_pos(pos)
			has_door_pair = true
		elif pos.y + 1 < _Math.CHUNK_H and int(chunk_manager.get_block_world(pos + Vector3i.UP)) == _Blocks.PINTU_KAYU:
			door_pair_pos = pos + Vector3i.UP
			has_door_pair = true
		elif pos.y > 0 and int(chunk_manager.get_block_world(pos + Vector3i.DOWN)) == _Blocks.PINTU_KAYU:
			door_pair_pos = pos + Vector3i.DOWN
			has_door_pair = true

	if not chunk_manager.set_block_world(pos, _Blocks.UDARA, true):
		return
	if bid == _Blocks.PINTU_KAYU and has_door_pair and door_pair_pos.y >= 0 and door_pair_pos.y < _Math.CHUNK_H:
		if int(chunk_manager.get_block_world(door_pair_pos)) == _Blocks.PINTU_KAYU:
			chunk_manager.set_block_world(door_pair_pos, _Blocks.UDARA, true)
			if block_physics != null and block_physics.has_method("on_block_broken"):
				block_physics.on_block_broken(door_pair_pos, _Blocks.PINTU_KAYU)
	if crop_manager != null and crop_manager.has_method("remove_at") and (_Blocks.is_crop(bid) or _Blocks.is_farmland(bid)):
		crop_manager.remove_at(pos)
	if station_store != null:
		if bid == _Blocks.PETI_KAYU and station_store.has_method("remove_chest"):
			station_store.remove_chest(pos)
		elif bid == _Blocks.TUNGKU and station_store.has_method("remove_furnace"):
			station_store.remove_furnace(pos)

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
		elif tool_kind == _Blocks.TOOL_SHOVEL:
			stamina_cost *= float(mods.get("shovel_stamina_mult", 1.0))
			if skill_system != null:
				stamina_cost *= float(skill_system.get_stamina_mult(_Skills.SKILL_MENAMBANG))
				skill_system.add_xp(_Skills.SKILL_MENAMBANG, 2)
		else:
			if skill_system != null and (bid == _Blocks.TANAH or bid == _Blocks.PASIR or bid == _Blocks.KERIKIL):
				skill_system.add_xp(_Skills.SKILL_MENAMBANG, 2)

		if survival_stats != null:
			survival_stats.consume_stamina(stamina_cost)
			_break_cooldown = maxf(_break_cooldown, float(survival_stats.get_break_cooldown()))

		if bonus_chance > 0.0 and _rng.randf() < minf(0.65, bonus_chance):
			drop_count = 2

	if not is_creative:
		_emit_survival_drops_for_block(pos, bid, drop_count)
	if block_physics != null and block_physics.has_method("on_block_broken"):
		block_physics.on_block_broken(pos, bid)
	block_mined.emit(bid, pos)


func _emit_survival_drops_for_block(pos: Vector3i, bid: int, drop_count: int) -> void:
	if bid == _Blocks.SEMAK_KERING:
		_emit_break_drop(pos, _Items.TONGKAT, 1)
		_emit_break_drop(pos, _Items.SERAT_ALAM, 1)
	elif bid == _Blocks.PADI_3:
		_emit_break_drop(pos, _Blocks.PADI_LIAR, _rng.randi_range(2, 3))
		_emit_break_drop(pos, _Items.BIBIT_PADI, _rng.randi_range(1, 2))
	elif bid == _Blocks.PADI_1 or bid == _Blocks.PADI_2:
		_emit_break_drop(pos, _Items.BIBIT_PADI, 1)
	elif bid == _Blocks.TANAH_GARAPAN or bid == _Blocks.TANAH_GARAPAN_BASAH:
		_emit_break_drop(pos, _Blocks.TANAH, 1)
	elif bid == _Blocks.PINTU_KAYU:
		_emit_break_drop(pos, _Blocks.PINTU_KAYU, 1)
	else:
		_emit_break_drop(pos, bid, drop_count)
		if bid == _Blocks.DAUN_TROPIS or bid == _Blocks.DAUN_KELAPA or bid == _Blocks.DAUN_AKASIA:
			if _rng.randf() < 0.45:
				_emit_break_drop(pos, _Items.TONGKAT, 1)
			if _rng.randf() < 0.65:
				_emit_break_drop(pos, _Items.SERAT_ALAM, 1)
			if _rng.randf() < 0.12:
				_emit_break_drop(pos, _Blocks.BIBIT_POHON, 1)
		elif bid == _Blocks.PADI_LIAR:
			if _rng.randf() < 0.65:
				_emit_break_drop(pos, _Items.SERAT_ALAM, 1)


func _emit_break_drop(pos: Vector3i, item_id: int, qty: int) -> void:
	if dropped_item_manager != null and dropped_item_manager.has_method("spawn_drop"):
		dropped_item_manager.spawn_drop(pos, item_id, qty)
	elif inventory != null and inventory.has_method("add_item"):
		inventory.add_item(item_id, qty)


func _try_place() -> void:
	var bid: int = get_selected_block()
	if bid == _Blocks.UDARA or _Items.is_shield(bid):
		return
	# Non-placeable items: water tubes, hoes, seeds, buckets, food; gear (>=100) is never placed as a block.
	if not _Blocks.is_placeable(bid):
		if bid == _Items.TABUNG_AIR:
			_try_fill_water_tube(_resolve_liquid_hit())
		elif bid == _Items.TABUNG_AIR_ISI:
			_try_drink_water_tube()
		elif _Items.is_hoe(bid):
			_try_till_soil()
		elif bid == _Items.BIBIT_PADI:
			_try_plant_rice_seed()
		elif bid == _Items.EMBER_BESI:
			_try_scoop_bucket()
		elif bid == _Items.EMBER_AIR or bid == _Items.EMBER_LAVA:
			_try_pour_bucket(bid)
		elif _Blocks.is_edible(bid) or _Items.is_edible_item(bid):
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
	if bid == _Blocks.PINTU_KAYU:
		_try_place_door(place_pos)
		return
	if bid == _Blocks.BIBIT_POHON:
		var below_bid: int = int(chunk_manager.get_block_world(place_pos + Vector3i.DOWN))
		if not _is_valid_sapling_soil(below_bid):
			interaction_feedback.emit("Bibit Pohon hanya bisa ditanam di tanah atau rumput!")
			return
		if crop_manager != null and crop_manager.has_method("get_tracked_count") and int(crop_manager.get_tracked_count()) >= int(crop_manager.MAX_TRACKED_CROPS):
			var already_tracked: bool = ("_saplings" in crop_manager) and (crop_manager._saplings is Dictionary) and (crop_manager._saplings as Dictionary).has(place_pos)
			if not already_tracked:
				interaction_feedback.emit("Batas lahan/tanaman aktif tercapai (256)!")
				return
	if _Blocks.is_solid(bid) and player_body != null:
		var pfeet: Vector3 = player_body.global_position if player_body.is_inside_tree() else player_body.position
		if overlaps_player(place_pos, pfeet):
			return
	if chunk_manager.set_block_world(place_pos, bid, true):
		_apply_placed_block_meta(place_pos, bid, normal)
		if inventory != null and inventory.has_method("consume_slot"):
			inventory.consume_slot(_selected_slot, 1)
		if block_physics != null and block_physics.has_method("on_block_placed"):
			block_physics.on_block_placed(place_pos, bid)
		block_placed.emit(bid, place_pos)
		if bid == _Blocks.API_UNGGUN:
			interaction_feedback.emit("Api Unggun dipasang! Titik respawn diperbarui")
		elif bid == _Blocks.MEJA_TEMPA:
			interaction_feedback.emit("Meja Tempa dipasang! Arahkan & tekan F untuk menempa")


static func _is_tillable_soil(bid: int) -> bool:
	return (
		bid == _Blocks.TANAH
		or bid == _Blocks.RUMPUT
		or bid == _Blocks.TANAH_SUBUR
		or bid == _Blocks.RUMPUT_RAWA
		or bid == _Blocks.RUMPUT_KERING
	)


static func _is_valid_sapling_soil(bid: int) -> bool:
	return _is_tillable_soil(bid) or bid == _Blocks.LUMPUR


func _try_place_door(place_pos: Vector3i) -> void:
	var top_pos: Vector3i = place_pos + Vector3i.UP
	var top_blocked: bool = top_pos.y >= _Math.CHUNK_H
	if not top_blocked:
		var top_existing: int = int(chunk_manager.get_block_world(top_pos))
		top_blocked = (top_existing != _Blocks.UDARA and not _Blocks.is_liquid(top_existing))
	if not top_blocked and player_body != null:
		var pfeet: Vector3 = player_body.global_position if player_body.is_inside_tree() else player_body.position
		top_blocked = overlaps_player(place_pos, pfeet) or overlaps_player(top_pos, pfeet)
	if top_blocked:
		interaction_feedback.emit("Ruang tidak cukup untuk Pintu Kayu (butuh tinggi 2 blok)!")
		return
	var facing: int = _compute_cardinal_facing()
	if not chunk_manager.set_block_world(place_pos, _Blocks.PINTU_KAYU, true):
		return
	chunk_manager.set_block_world(top_pos, _Blocks.PINTU_KAYU, true)
	if block_meta_store != null and block_meta_store.has_method("set_door"):
		block_meta_store.set_door(place_pos, false, facing, false)
		block_meta_store.set_door(top_pos, false, facing, true)
	if chunk_manager.has_method("mark_block_visual_dirty"):
		chunk_manager.mark_block_visual_dirty(place_pos, true)
		chunk_manager.mark_block_visual_dirty(top_pos, true)
	if inventory != null and inventory.has_method("consume_slot"):
		inventory.consume_slot(_selected_slot, 1)
	if block_physics != null and block_physics.has_method("on_block_placed"):
		block_physics.on_block_placed(place_pos, _Blocks.PINTU_KAYU)
		block_physics.on_block_placed(top_pos, _Blocks.PINTU_KAYU)
	block_placed.emit(_Blocks.PINTU_KAYU, place_pos)


func _apply_placed_block_meta(place_pos: Vector3i, bid: int, normal: Vector3i) -> void:
	if bid == _Blocks.TANGGA_BLOK:
		if block_meta_store != null and block_meta_store.has_method("set_facing"):
			block_meta_store.set_facing(place_pos, _compute_cardinal_facing())
		if chunk_manager.has_method("mark_block_visual_dirty"):
			chunk_manager.mark_block_visual_dirty(place_pos, true)
	elif bid == _Blocks.TANGGA_BAMBU:
		var ladder_facing: int = _compute_ladder_facing(normal, _compute_cardinal_facing())
		if block_meta_store != null and block_meta_store.has_method("set_facing"):
			block_meta_store.set_facing(place_pos, ladder_facing)
		if chunk_manager.has_method("mark_block_visual_dirty"):
			chunk_manager.mark_block_visual_dirty(place_pos, true)
	elif bid == _Blocks.BIBIT_POHON:
		var species: int = 0
		if chunk_manager.has_method("get_biome_at_world"):
			var biome: int = int(chunk_manager.get_biome_at_world(Vector3(float(place_pos.x), float(place_pos.y), float(place_pos.z))))
			if biome == _Biomes.SAVANA_SAWAH:
				species = 2
			elif biome == _Biomes.HUTAN_TROPIS and place_pos.y <= _Math.SEA_LEVEL + 5:
				species = 1
		if block_meta_store != null and block_meta_store.has_method("set_sapling_species"):
			block_meta_store.set_sapling_species(place_pos, species)
		if crop_manager != null and crop_manager.has_method("register_sapling"):
			crop_manager.register_sapling(place_pos, species)


func _try_till_soil() -> void:
	if not _current_hit.get("hit", false) or chunk_manager == null:
		return
	var hit_pos: Vector3i = _current_hit.block
	var hit_bid: int = int(_current_hit.get("block_id", _Blocks.UDARA))
	if not _is_tillable_soil(hit_bid):
		return
	var above_pos: Vector3i = hit_pos + Vector3i.UP
	if above_pos.y >= _Math.CHUNK_H or int(chunk_manager.get_block_world(above_pos)) != _Blocks.UDARA:
		interaction_feedback.emit("Kosongkan blok di atas tanah sebelum mencangkul!")
		return
	if crop_manager != null and crop_manager.has_method("register_farmland"):
		if not bool(crop_manager.register_farmland(hit_pos)):
			interaction_feedback.emit("Batas lahan/tanaman aktif tercapai (256)!")
			return
	var wet: bool = crop_manager != null and crop_manager.has_method("is_hydrated") and bool(crop_manager.is_hydrated(hit_pos))
	var farm_bid: int = _Blocks.TANAH_GARAPAN_BASAH if wet else _Blocks.TANAH_GARAPAN
	if not chunk_manager.set_block_world(hit_pos, farm_bid, true):
		if crop_manager != null and crop_manager.has_method("remove_at"):
			crop_manager.remove_at(hit_pos)
		return
	swing_triggered.emit()
	soil_tilled.emit(hit_pos)
	interaction_feedback.emit("Tanah dicangkul siap tanam!")


func _try_plant_rice_seed() -> void:
	if not _current_hit.get("hit", false) or chunk_manager == null:
		return
	var hit_bid: int = int(_current_hit.get("block_id", _Blocks.UDARA))
	if not _Blocks.is_farmland(hit_bid) or _current_hit.get("normal", Vector3i.ZERO) != Vector3i.UP:
		return
	var plant_pos: Vector3i = _current_hit.block + Vector3i.UP
	if plant_pos.y <= 0 or plant_pos.y >= _Math.CHUNK_H:
		return
	if int(chunk_manager.get_block_world(plant_pos)) != _Blocks.UDARA:
		return
	if crop_manager != null and crop_manager.has_method("register_crop"):
		if not bool(crop_manager.register_crop(plant_pos)):
			interaction_feedback.emit("Batas lahan/tanaman aktif tercapai (256)!")
			return
	if chunk_manager.set_block_world(plant_pos, _Blocks.PADI_1, true):
		if inventory != null and inventory.has_method("consume_slot"):
			inventory.consume_slot(_selected_slot, 1)
		swing_triggered.emit()
		block_placed.emit(_Blocks.PADI_1, plant_pos)
	elif crop_manager != null and crop_manager.has_method("remove_at"):
		crop_manager.remove_at(plant_pos)


func _try_scoop_bucket() -> void:
	if chunk_manager == null:
		return
	var liq_hit: Dictionary = _resolve_liquid_hit()
	if not liq_hit.get("hit", false):
		return
	var liq_bid: int = int(liq_hit.get("block_id", _Blocks.UDARA))
	if liq_bid != _Blocks.AIR and liq_bid != _Blocks.LAVA:
		return
	var liq_pos: Vector3i = liq_hit.block
	if block_meta_store != null and block_meta_store.has_method("get_fluid_level") and int(block_meta_store.get_fluid_level(liq_pos)) > 0:
		interaction_feedback.emit("Hanya bisa mengambil sumber cairan (bukan aliran)!")
		return
	var filled_id: int = _Items.EMBER_AIR if liq_bid == _Blocks.AIR else _Items.EMBER_LAVA
	if not _replace_selected_single_item(_Items.EMBER_BESI, filled_id):
		return
	chunk_manager.set_block_world(liq_pos, _Blocks.UDARA, true)
	if block_physics != null and block_physics.has_method("on_block_broken"):
		block_physics.on_block_broken(liq_pos, liq_bid)
	swing_triggered.emit()
	fluid_bucket_used.emit(liq_pos, false, liq_bid)


func _try_pour_bucket(bucket_id: int) -> void:
	if not _current_hit.get("hit", false) or chunk_manager == null:
		return
	var normal: Vector3i = _current_hit.get("normal", Vector3i.ZERO)
	if normal == Vector3i.ZERO:
		return
	var place_pos: Vector3i = _current_hit.block + normal
	if place_pos.y <= 0 or place_pos.y >= _Math.CHUNK_H:
		return
	var existing: int = int(chunk_manager.get_block_world(place_pos))
	if existing != _Blocks.UDARA and not _Blocks.is_liquid(existing) and not _Blocks.is_washable_plant(existing):
		return
	if not _replace_selected_single_item(bucket_id, _Items.EMBER_BESI):
		return
	var liq_id: int = _Blocks.AIR if bucket_id == _Items.EMBER_AIR else _Blocks.LAVA
	if (liq_id == _Blocks.AIR and existing == _Blocks.LAVA) or (liq_id == _Blocks.LAVA and existing == _Blocks.AIR):
		var ex_lvl: int = int(block_meta_store.get_fluid_level(place_pos)) if (block_meta_store != null and block_meta_store.has_method("get_fluid_level")) else 0
		var solid_out: int = _Blocks.OBSIDIAN if (liq_id == _Blocks.AIR and ex_lvl == 0) else _Blocks.BATU
		if block_meta_store != null and block_meta_store.has_method("remove_fluid"):
			block_meta_store.remove_fluid(place_pos)
		chunk_manager.set_block_world(place_pos, solid_out, true)
		if chunk_manager.has_method("mark_block_visual_dirty"):
			chunk_manager.mark_block_visual_dirty(place_pos, true)
		if block_physics != null and block_physics.has_method("on_block_placed"):
			block_physics.on_block_placed(place_pos, solid_out)
		swing_triggered.emit()
		fluid_bucket_used.emit(place_pos, true, liq_id)
		return
	var is_creative: bool = inventory != null and bool(inventory.creative_mode)
	if _Blocks.is_washable_plant(existing):
		if crop_manager != null and crop_manager.has_method("remove_at") and (_Blocks.is_crop(existing) or _Blocks.is_farmland(existing)):
			crop_manager.remove_at(place_pos)
		if not is_creative:
			_emit_survival_drops_for_block(place_pos, existing, 1)
		if block_physics != null and block_physics.has_method("on_block_broken"):
			block_physics.on_block_broken(place_pos, existing)
	if block_meta_store != null and block_meta_store.has_method("remove_fluid"):
		block_meta_store.remove_fluid(place_pos)
	chunk_manager.set_block_world(place_pos, liq_id, true)
	if chunk_manager.has_method("mark_block_visual_dirty"):
		chunk_manager.mark_block_visual_dirty(place_pos, true)
	if block_physics != null and block_physics.has_method("on_block_placed"):
		block_physics.on_block_placed(place_pos, liq_id)
	swing_triggered.emit()
	fluid_bucket_used.emit(place_pos, true, liq_id)


func _try_eat_selected() -> bool:
	if survival_stats == null or inventory == null:
		return false
	var bid: int = get_selected_block()
	var is_block_food: bool = _Blocks.is_edible(bid)
	var is_item_food: bool = _Items.is_edible_item(bid)
	if not is_block_food and not is_item_food:
		return false
	if not inventory.consume_slot(_selected_slot, 1):
		return false
	survival_stats.consume_food(bid)
	food_eaten.emit()
	var fname: String = _Blocks.get_name_id(bid) if is_block_food else _Items.get_item_name(bid)
	var h_add: float = _Blocks.get_food_hunger(bid) if is_block_food else _Items.get_item_hunger(bid)
	var t_add: float = _Blocks.get_food_thirst(bid) if is_block_food else _Items.get_item_thirst(bid)
	interaction_feedback.emit("Makan %s (+%d Lapar%s)" % [
		fname,
		int(h_add),
		(", +%d Haus" % int(t_add)) if t_add > 0.0 else "",
	])
	return true


func _resolve_liquid_hit() -> Dictionary:
	if camera != null and chunk_manager != null and chunk_manager.has_method("get_block_world"):
		var basis: Basis = camera.global_transform.basis if camera.is_inside_tree() else camera.transform.basis
		return _Math.raycast_dda(
			_get_ray_origin(), -basis.z, reach, chunk_manager.get_block_world, true
		)
	return _current_liquid_hit


func _replace_selected_single_item(expected_id: int, new_id: int) -> bool:
	if inventory == null or not inventory.has_method("get_slot"):
		return false
	var s: Dictionary = inventory.get_slot(_selected_slot)
	if int(s.get("block_id", _Blocks.UDARA)) != expected_id or int(s.get("count", 0)) <= 0:
		return false
	if bool(inventory.creative_mode):
		if inventory.has_method("set_slot_creative"):
			inventory.set_slot_creative(_selected_slot, new_id)
		return true
	if not inventory.consume_slot(_selected_slot, 1):
		return false
	var total: int = int(inventory.TOTAL_SLOTS)
	var first_empty: int = _selected_slot
	for i in range(total):
		var sl: Dictionary = inventory.get_slot(i)
		if int(sl.get("block_id", _Blocks.UDARA)) == _Blocks.UDARA or int(sl.get("count", 0)) <= 0:
			first_empty = i
			break
	inventory.add_item(new_id, 1)
	if first_empty != _selected_slot:
		inventory.swap_slots(first_empty, _selected_slot)
	return true


func _try_fill_water_tube(liq_hit: Dictionary) -> bool:
	if inventory == null or not liq_hit.get("hit", false):
		return false
	if int(liq_hit.get("block_id", _Blocks.UDARA)) != _Blocks.AIR:
		return false
	if not _replace_selected_single_item(_Items.TABUNG_AIR, _Items.TABUNG_AIR_ISI):
		return false
	var liq_pos: Vector3i = liq_hit.get("block", Vector3i.ZERO)
	water_bottled.emit(liq_pos)
	station_interacted.emit(liq_pos, "water")
	interaction_feedback.emit("Tabung Air terisi!")
	return true


func _try_drink_water_tube() -> bool:
	if survival_stats == null or inventory == null:
		return false
	if not _replace_selected_single_item(_Items.TABUNG_AIR_ISI, _Items.TABUNG_AIR):
		return false
	survival_stats.drink_water()
	water_drunk.emit()
	interaction_feedback.emit("Minum Tabung Air (+35 Haus)")
	return true


func _try_interact() -> void:
	var selected: int = get_selected_block()

	# 0. Station targets: Peti Kayu, Tungku, Meja Tempa, Api Unggun.
	if _current_hit.get("hit", false):
		var hit_bid: int = int(_current_hit.get("block_id", _Blocks.UDARA))
		var hit_pos: Vector3i = _current_hit.get("block", Vector3i.ZERO)
		if hit_bid == _Blocks.PETI_KAYU:
			swing_triggered.emit()
			chest_opened.emit(hit_pos)
			station_interacted.emit(hit_pos, "chest")
			return
		if hit_bid == _Blocks.TUNGKU:
			swing_triggered.emit()
			furnace_opened.emit(hit_pos)
			station_interacted.emit(hit_pos, "furnace")
			return
		if hit_bid == _Blocks.MEJA_TEMPA:
			swing_triggered.emit()
			forge_opened.emit()
			station_interacted.emit(hit_pos, "forge")
			return
		if hit_bid == _Blocks.TIKAR_TIDUR:
			swing_triggered.emit()
			if chunk_manager != null and chunk_manager.has_method("set_bed_spawn"):
				chunk_manager.set_bed_spawn(hit_pos)
			var is_night_now: bool = day_night != null and (
				(day_night.has_method("is_night") and bool(day_night.is_night()))
				or ("time_of_day" in day_night and float(day_night.time_of_day) >= 0.72)
			)
			if not is_night_now:
				interaction_feedback.emit("Titik tidur disimpan (tidur hanya saat malam).")
				return
			if mob_manager != null and mob_manager.has_method("has_hostile_near") and player_body != null and bool(mob_manager.has_hostile_near(player_body.position, 8.0)):
				interaction_feedback.emit("Tidak bisa tidur, ada monster di dekatmu!")
				return
			sleep_requested.emit(hit_pos)
			return
		if hit_bid == _Blocks.PINTU_KAYU:
			swing_triggered.emit()
			if block_meta_store != null and block_meta_store.has_method("toggle_door"):
				if not block_meta_store.has_door(hit_pos):
					var facing: int = _compute_cardinal_facing()
					var above_pos: Vector3i = hit_pos + Vector3i.UP
					var below_pos: Vector3i = hit_pos + Vector3i.DOWN
					if chunk_manager != null and above_pos.y < _Math.CHUNK_H and int(chunk_manager.get_block_world(above_pos)) == _Blocks.PINTU_KAYU:
						block_meta_store.set_door(hit_pos, false, facing, false)
						block_meta_store.set_door(above_pos, false, facing, true)
					elif chunk_manager != null and below_pos.y >= 0 and int(chunk_manager.get_block_world(below_pos)) == _Blocks.PINTU_KAYU:
						block_meta_store.set_door(below_pos, false, facing, false)
						block_meta_store.set_door(hit_pos, false, facing, true)
					else:
						block_meta_store.set_door(hit_pos, false, facing, false)
				var res: Dictionary = block_meta_store.toggle_door(hit_pos)
				if chunk_manager != null and chunk_manager.has_method("mark_block_visual_dirty"):
					for p in res.get("positions", [hit_pos]):
						chunk_manager.mark_block_visual_dirty(p as Vector3i, true)
				door_toggled.emit(hit_pos, bool(res.get("open", false)))
			station_interacted.emit(hit_pos, "door")
			return
		if hit_bid == _Blocks.API_UNGGUN:
			swing_triggered.emit()
			if selected == _Items.DAGING_MENTAH and inventory != null:
				var sl: Dictionary = inventory.get_slot(_selected_slot)
				var frees_slot: bool = (not bool(inventory.creative_mode)) and int(sl.get("count", 0)) == 1
				if not frees_slot and inventory.has_method("_has_space_for") and not bool(inventory._has_space_for(_Items.DAGING_PANGGANG, 1)):
					interaction_feedback.emit("Tas penuh untuk Daging Panggang!")
					return
				if inventory.consume_slot(_selected_slot, 1):
					inventory.add_item(_Items.DAGING_PANGGANG, 1)
					cooking_done.emit(hit_pos)
					station_interacted.emit(hit_pos, "campfire")
					interaction_feedback.emit("Daging Panggang matang!")
				return
			if selected == _Blocks.PADI_LIAR and inventory != null:
				if inventory.cook_rice_in_slot(_selected_slot):
					cooking_done.emit(hit_pos)
					station_interacted.emit(hit_pos, "campfire")
					interaction_feedback.emit("Memanggang: +1 Nasi Panggang")
				return
			station_interacted.emit(hit_pos, "campfire")
			interaction_feedback.emit("Pegang Padi Liar atau Daging Mentah lalu tekan F untuk memanggang")
			return

	# 1. Looking at Air (water): fill Tabung Air if held, else drink directly.
	var liq_hit: Dictionary = _resolve_liquid_hit()
	if liq_hit.get("hit", false) and int(liq_hit.get("block_id", _Blocks.UDARA)) == _Blocks.AIR:
		if selected == _Items.TABUNG_AIR:
			_try_fill_water_tube(liq_hit)
			return
		if survival_stats != null:
			survival_stats.drink_water()
			water_drunk.emit()
			interaction_feedback.emit("Minum air segar (+35 Haus)")
		return

	# 2. Holding filled Tabung Air: drink it (+35 thirst) and swap back to empty tube.
	if selected == _Items.TABUNG_AIR_ISI:
		_try_drink_water_tube()
		return

	# 3. Holding edible food: eat it.
	if _Blocks.is_edible(selected) or _Items.is_edible_item(selected):
		_try_eat_selected()
