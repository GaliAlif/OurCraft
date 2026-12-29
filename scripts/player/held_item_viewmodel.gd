class_name HeldItemViewmodel
extends Node3D

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Assets := preload("res://scripts/core/item_asset_registry.gd")
const _Builder := preload("res://scripts/core/item_mesh_builder.gd")

# Perspective-preserving scale keeps all meshes inside player capsule (0.35m) and past Camera3D.near (0.05m).
const VIEWMODEL_SCALE: float = 0.42

@export var player_body: CharacterBody3D
@export var inventory: Node
@export var interactor: Node3D

var _mesh_node: MeshInstance3D
var _mesh_cache: Dictionary = {} # int -> ArrayMesh (0 = bare arm)

var _mat_block_opaque: StandardMaterial3D
var _mat_block_cutout: StandardMaterial3D
var _mat_block_translucent: StandardMaterial3D
var _mat_block_emissive: StandardMaterial3D
var _mat_block_emissive_cutout: StandardMaterial3D
var _mat_voxel_item: StandardMaterial3D

var _initialized: bool = false
var _displayed_id: int = -1
var _displayed_rarity: int = 0
var _displayed_mode: String = "arm"

var _idle_time: float = 0.0
var _walk_phase: float = 0.0
var _walk_blend: float = 0.0
var _equip_t: float = 1.0
var _swing_t: float = 0.0
var _consume_t: float = 0.0
var _scoop_t: float = 0.0
var _guard_blend: float = 0.0


static func resolve_display_item(
	hotbar_slot: Dictionary,
	equipment: Dictionary,
	target_block_id: int,
	is_mining: bool
) -> Dictionary:
	var hb_id: int = int(hotbar_slot.get("block_id", _Blocks.UDARA))
	var hb_cnt: int = int(hotbar_slot.get("count", 0))
	var has_hb: bool = hb_id != _Blocks.UDARA and hb_cnt > 0

	var pick_eq: Dictionary = equipment.get("pickaxe", {})
	var axe_eq: Dictionary = equipment.get("axe", {})
	var shovel_eq: Dictionary = equipment.get("shovel", {})
	var pick_id: int = int(pick_eq.get("block_id", _Blocks.UDARA))
	var axe_id: int = int(axe_eq.get("block_id", _Blocks.UDARA))
	var shovel_id: int = int(shovel_eq.get("block_id", _Blocks.UDARA))

	var pref_kind: int = _Blocks.get_preferred_tool_kind(target_block_id)

	# 1. While actively mining, auto-draw the equipped matching tool (pickaxe/axe/shovel).
	if is_mining:
		if pref_kind == _Blocks.TOOL_PICKAXE and pick_id != _Blocks.UDARA:
			return {"item_id": pick_id, "rarity": int(pick_eq.get("rarity", 0)), "mode": "tool"}
		if pref_kind == _Blocks.TOOL_AXE and axe_id != _Blocks.UDARA:
			return {"item_id": axe_id, "rarity": int(axe_eq.get("rarity", 0)), "mode": "tool"}
		if pref_kind == _Blocks.TOOL_SHOVEL and shovel_id != _Blocks.UDARA:
			return {"item_id": shovel_id, "rarity": int(shovel_eq.get("rarity", 0)), "mode": "tool"}

	# 2. If hotbar slot holds an item, display it.
	if has_hb:
		var hb_rarity: int = int(hotbar_slot.get("rarity", 0))
		var hb_slot_kind: String = _Items.get_equip_slot(hb_id)
		if hb_slot_kind == "pickaxe" or hb_slot_kind == "axe" or hb_slot_kind == "shovel":
			return {"item_id": hb_id, "rarity": hb_rarity, "mode": "tool"}
		if _Assets.is_sprite_item(hb_id):
			return {"item_id": hb_id, "rarity": hb_rarity, "mode": "sprite"}
		return {"item_id": hb_id, "rarity": 0, "mode": "block"}

	# 3. Empty hotbar slot: Smart Nusantara Hand draws matching equipped tool, else pickaxe/axe/shovel, else bare arm.
	if pref_kind == _Blocks.TOOL_AXE and axe_id != _Blocks.UDARA:
		return {"item_id": axe_id, "rarity": int(axe_eq.get("rarity", 0)), "mode": "tool"}
	if pref_kind == _Blocks.TOOL_PICKAXE and pick_id != _Blocks.UDARA:
		return {"item_id": pick_id, "rarity": int(pick_eq.get("rarity", 0)), "mode": "tool"}
	if pref_kind == _Blocks.TOOL_SHOVEL and shovel_id != _Blocks.UDARA:
		return {"item_id": shovel_id, "rarity": int(shovel_eq.get("rarity", 0)), "mode": "tool"}
	if pick_id != _Blocks.UDARA:
		return {"item_id": pick_id, "rarity": int(pick_eq.get("rarity", 0)), "mode": "tool"}
	if axe_id != _Blocks.UDARA:
		return {"item_id": axe_id, "rarity": int(axe_eq.get("rarity", 0)), "mode": "tool"}
	if shovel_id != _Blocks.UDARA:
		return {"item_id": shovel_id, "rarity": int(shovel_eq.get("rarity", 0)), "mode": "tool"}

	return {"item_id": _Blocks.UDARA, "rarity": 0, "mode": "arm"}


func _ready() -> void:
	_ensure_initialized()


func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_init_materials()
	_mesh_node = MeshInstance3D.new()
	_mesh_node.name = "HeldItemMesh"
	_mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh_node)
	_apply_resolved_item(_Blocks.UDARA, 0, "arm", false)


func _init_materials() -> void:
	var atlas: Texture2D = _Assets.get_atlas_texture()

	_mat_block_opaque = StandardMaterial3D.new()
	_mat_block_opaque.albedo_texture = atlas
	_mat_block_opaque.vertex_color_use_as_albedo = true
	_mat_block_opaque.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_mat_block_opaque.roughness = 0.92
	_mat_block_opaque.metallic = 0.0

	_mat_block_cutout = StandardMaterial3D.new()
	_mat_block_cutout.albedo_texture = atlas
	_mat_block_cutout.vertex_color_use_as_albedo = true
	_mat_block_cutout.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_mat_block_cutout.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_mat_block_cutout.alpha_scissor_threshold = 0.5
	_mat_block_cutout.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_block_cutout.roughness = 0.92

	_mat_block_translucent = StandardMaterial3D.new()
	_mat_block_translucent.albedo_texture = atlas
	_mat_block_translucent.vertex_color_use_as_albedo = true
	_mat_block_translucent.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_mat_block_translucent.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_block_translucent.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_block_translucent.roughness = 0.35

	_mat_block_emissive = StandardMaterial3D.new()
	_mat_block_emissive.albedo_texture = atlas
	_mat_block_emissive.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_mat_block_emissive.emission_enabled = true
	_mat_block_emissive.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_mat_block_emissive.emission = Color(1.0, 0.72, 0.42, 1.0)
	_mat_block_emissive.emission_texture = atlas
	_mat_block_emissive.emission_energy_multiplier = 1.45
	_mat_block_emissive.roughness = 0.6

	_mat_block_emissive_cutout = StandardMaterial3D.new()
	_mat_block_emissive_cutout.albedo_texture = atlas
	_mat_block_emissive_cutout.vertex_color_use_as_albedo = true
	_mat_block_emissive_cutout.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_mat_block_emissive_cutout.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_mat_block_emissive_cutout.alpha_scissor_threshold = 0.5
	_mat_block_emissive_cutout.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_block_emissive_cutout.emission_enabled = true
	_mat_block_emissive_cutout.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_mat_block_emissive_cutout.emission = Color(1.0, 0.78, 0.42, 1.0)
	_mat_block_emissive_cutout.emission_texture = atlas
	_mat_block_emissive_cutout.emission_energy_multiplier = 1.6
	_mat_block_emissive_cutout.roughness = 0.65

	_mat_voxel_item = StandardMaterial3D.new()
	_mat_voxel_item.vertex_color_use_as_albedo = true
	_mat_voxel_item.roughness = 0.82
	_mat_voxel_item.metallic = 0.05


func _get_or_build_mesh(item_id: int) -> ArrayMesh:
	if _mesh_cache.has(item_id):
		return _mesh_cache[item_id]
	var mesh: ArrayMesh
	if item_id == _Blocks.UDARA:
		mesh = _Builder.build_bare_arm_mesh()
	elif _Assets.is_sprite_item(item_id):
		var img: Image = _Assets.get_sprite_image(item_id)
		mesh = _Builder.build_extruded_sprite_mesh(img, 0.42, 0.028)
	else:
		mesh = _Builder.build_block_mesh(item_id, 0.22)
	_mesh_cache[item_id] = mesh
	return mesh


func _material_for_item(item_id: int, mode: String) -> StandardMaterial3D:
	if mode != "block":
		return _mat_voxel_item
	if _Blocks.is_emissive_cutout(item_id):
		return _mat_block_emissive_cutout
	if _Blocks.is_emissive(item_id):
		return _mat_block_emissive
	if _Blocks.is_translucent_surface(item_id):
		return _mat_block_translucent
	if _Blocks.is_cutout(item_id):
		return _mat_block_cutout
	return _mat_block_opaque


func _apply_resolved_item(
	item_id: int,
	rarity: int,
	mode: String,
	animate_equip: bool,
	is_auto_mining_draw: bool = false
) -> void:
	var is_tube_fill: bool = (_displayed_id == _Items.TABUNG_AIR and item_id == _Items.TABUNG_AIR_ISI)
	_displayed_id = item_id
	_displayed_rarity = rarity
	_displayed_mode = mode
	_consume_t = 0.0
	if not is_tube_fill:
		_scoop_t = 0.0
	if not _Items.is_shield(item_id):
		_guard_blend = 0.0
	if animate_equip:
		if is_auto_mining_draw or is_tube_fill:
			_equip_t = 1.0
		else:
			_equip_t = 0.0
			_swing_t = 0.0
	if _mesh_node == null:
		return
	_mesh_node.mesh = _get_or_build_mesh(item_id)
	_mesh_node.material_override = _material_for_item(item_id, mode)
	_update_rarity_shimmer()


func reset_state() -> void:
	_swing_t = 0.0
	_consume_t = 0.0
	_scoop_t = 0.0
	_guard_blend = 0.0
	_equip_t = 1.0
	_walk_blend = 0.0
	_walk_phase = 0.0


func _update_rarity_shimmer() -> void:
	if _mat_voxel_item == null:
		return
	if _displayed_mode != "block" and _displayed_id != _Blocks.UDARA and _displayed_rarity >= _Items.RARITY_LANGKA:
		_mat_voxel_item.emission_enabled = true
		var pulse: float = 0.30 + 0.16 * (0.5 + 0.5 * sin(_idle_time * 4.2))
		if _displayed_rarity == _Items.RARITY_PUSAKA:
			_mat_voxel_item.emission = Color(1.0, 0.78, 0.22, 1.0)
			_mat_voxel_item.emission_energy_multiplier = pulse * 1.25
		else:
			_mat_voxel_item.emission = Color(0.28, 0.74, 1.0, 1.0)
			_mat_voxel_item.emission_energy_multiplier = pulse
	else:
		_mat_voxel_item.emission_enabled = false


func trigger_swing() -> void:
	_swing_t = 1.0


func trigger_consume() -> void:
	_scoop_t = 0.0
	_consume_t = 1.0


func trigger_scoop() -> void:
	_consume_t = 0.0
	_scoop_t = 1.0


func get_displayed_item_id() -> int:
	return _displayed_id


func get_displayed_rarity() -> int:
	return _displayed_rarity


func get_mesh_cache_size() -> int:
	return _mesh_cache.size()


func is_shadow_casting_disabled_for_test() -> bool:
	return _mesh_node != null and _mesh_node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _base_pose_for_mode(mode: String) -> Array:
	match mode:
		"block":
			return [Vector3(0.36, -0.29, -0.50), Vector3(deg_to_rad(10.0), deg_to_rad(38.0), deg_to_rad(-4.0))]
		"tool":
			# Handle bottom-left -> head top-right: Z=+75deg with Y=-72deg puts handle in hand and head forward (-Z).
			return [Vector3(0.34, -0.23, -0.46), Vector3(deg_to_rad(8.0), deg_to_rad(-72.0), deg_to_rad(75.0))]
		"sprite":
			return [Vector3(0.32, -0.25, -0.46), Vector3(deg_to_rad(6.0), deg_to_rad(-24.0), deg_to_rad(4.0))]
		_:
			return [Vector3(0.31, -0.30, -0.42), Vector3(deg_to_rad(-16.0), deg_to_rad(-18.0), deg_to_rad(-10.0))]


func _process(delta: float) -> void:
	_ensure_initialized()
	_idle_time += delta

	# 1. Resolve current Smart Nusantara Hand item.
	var slot_idx: int = interactor.get_selected_slot() if (interactor != null and interactor.has_method("get_selected_slot")) else 0
	var hb_slot: Dictionary = inventory.get_slot(slot_idx) if (inventory != null and inventory.has_method("get_slot")) else {}
	var eq: Dictionary = inventory.get_all_equipment() if (inventory != null and inventory.has_method("get_all_equipment")) else {}
	var target_bid: int = interactor.get_targeted_block_id() if (interactor != null and interactor.has_method("get_targeted_block_id")) else _Blocks.UDARA
	var mining_now: bool = interactor.is_mining() if (interactor != null and interactor.has_method("is_mining")) else false

	var resolved: Dictionary = resolve_display_item(hb_slot, eq, target_bid, mining_now)
	var next_id: int = int(resolved.item_id)
	var next_r: int = int(resolved.rarity)
	var next_m: String = str(resolved.mode)
	if next_id != _displayed_id or next_r != _displayed_rarity or next_m != _displayed_mode:
		var auto_draw: bool = mining_now and next_m == "tool"
		_apply_resolved_item(next_id, next_r, next_m, true, auto_draw)

	_update_rarity_shimmer()

	# 2. Update animation timers.
	_equip_t = minf(1.0, _equip_t + delta * 6.5)
	if _swing_t > 0.0:
		_swing_t = maxf(0.0, _swing_t - delta * 4.6)
	if _consume_t > 0.0:
		_consume_t = maxf(0.0, _consume_t - delta * 3.4)
	if _scoop_t > 0.0:
		_scoop_t = maxf(0.0, _scoop_t - delta * 3.8)
	var blocking: bool = player_body != null and bool(player_body.get("is_blocking")) and _Items.is_shield(_displayed_id)
	_guard_blend = move_toward(_guard_blend, 1.0 if blocking else 0.0, delta * 10.0)

	var horiz_speed: float = 0.0
	if player_body != null:
		var vel: Vector3 = player_body.velocity
		horiz_speed = Vector2(vel.x, vel.z).length()
		if not player_body.is_on_floor():
			horiz_speed *= 0.25
	var target_blend: float = clampf(horiz_speed / 6.5, 0.0, 1.2)
	_walk_blend = move_toward(_walk_blend, target_blend, delta * 7.0)
	_walk_phase += delta * (7.5 + horiz_speed * 0.75)

	# 3. Compose pose: base + idle bob + walk sway + equip pop-up + swing arc + consume bob.
	var pose: Array = _base_pose_for_mode(_displayed_mode)
	var pos: Vector3 = pose[0]
	var rot: Vector3 = pose[1]

	# Idle breathing
	pos.y += sin(_idle_time * 2.2) * 0.006
	pos.x += cos(_idle_time * 1.1) * 0.003

	# Walk/sprint figure-8 sway
	pos.x += cos(_walk_phase) * 0.018 * _walk_blend
	pos.y += absf(sin(_walk_phase)) * 0.016 * _walk_blend
	rot.z += cos(_walk_phase) * 0.04 * _walk_blend

	# Equip pop-up ease-out
	var eq_drop: float = (1.0 - _equip_t) * (1.0 - _equip_t)
	pos.y -= eq_drop * 0.22
	rot.x -= eq_drop * 0.45

	# Swing arc (mine / place / weapon thrust)
	if _swing_t > 0.0:
		var s: float = sin(_swing_t * PI)
		if _Items.is_weapon(_displayed_id):
			pos.x -= s * 0.10
			pos.y += s * 0.03
			pos.z -= s * 0.18
			rot.x -= s * 0.42
			rot.y += s * 0.14
		elif _displayed_mode == "tool":
			# Arc tool tip inward and downward toward the crosshair while wrist stays right.
			pos.x -= s * 0.10
			pos.y -= s * 0.06
			pos.z -= s * 0.06
			rot.z += s * 0.92
			rot.y += s * 0.34
		else:
			pos.x -= s * 0.12
			pos.y -= s * 0.05
			pos.z -= s * 0.08
			rot.x -= s * 0.85
			rot.y += s * 0.28
			rot.z += s * 0.20

	# Consume (eat / drink)
	if _consume_t > 0.0:
		var c: float = sin(_consume_t * PI)
		var chew: float = sin(_consume_t * PI * 4.0) * 0.025
		pos.x -= c * 0.18
		pos.y += c * 0.07 + chew
		pos.z += c * 0.06
		rot.x += c * 0.35

	# Scoop (fill Tabung Air): crisp dip down (-y, pitch down) then lift up (+y, subtle tilt back)
	if _scoop_t > 0.0:
		var p: float = 1.0 - _scoop_t
		var env: float = sin(p * PI)
		var wave: float = -sin(p * TAU)
		pos.x -= env * 0.09
		pos.y += wave * 0.13 - env * 0.02
		pos.z -= env * 0.07
		rot.x += wave * 0.55 - env * 0.12
		rot.z += env * 0.18

	# Shield raised guard pose (inward & upward while staying strictly inside camera Z bounds)
	if _guard_blend > 0.0:
		pos.x -= _guard_blend * 0.24
		pos.y += _guard_blend * 0.09
		pos.z += _guard_blend * 0.04
		rot.y += _guard_blend * deg_to_rad(18.0)
		rot.z += _guard_blend * deg_to_rad(6.0)

	var scaled_pos: Vector3 = pos * VIEWMODEL_SCALE
	scaled_pos.z = clampf(scaled_pos.z, -0.30, -0.10)
	position = scaled_pos
	rotation = rot
	scale = Vector3(VIEWMODEL_SCALE, VIEWMODEL_SCALE, VIEWMODEL_SCALE)


func get_consume_timer_for_test() -> float:
	return _consume_t


func get_scoop_timer_for_test() -> float:
	return _scoop_t


func get_world_mesh_aabb_in_camera_for_test() -> AABB:
	if _mesh_node == null or _mesh_node.mesh == null:
		return AABB()
	var local_aabb: AABB = _mesh_node.mesh.get_aabb()
	var xf: Transform3D = transform
	var min_v := Vector3(INF, INF, INF)
	var max_v := Vector3(-INF, -INF, -INF)
	for i in range(8):
		var c: Vector3 = xf * local_aabb.get_endpoint(i)
		min_v = min_v.min(c)
		max_v = max_v.max(c)
	return AABB(min_v, max_v - min_v)
