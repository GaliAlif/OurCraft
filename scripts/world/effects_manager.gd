class_name EffectsManager
extends Node3D

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Assets := preload("res://scripts/core/item_asset_registry.gd")
const _Builder := preload("res://scripts/core/item_mesh_builder.gd")

const MAX_BURST_EMITTERS: int = 6
const MAX_STATION_EMITTERS: int = 8

const PARTICLE_SIZE: float = 0.06
const STATION_MAX_DIST: float = 24.0
const STATION_MAX_DIST_SQ: float = STATION_MAX_DIST * STATION_MAX_DIST

const FORGE_ANIM_DURATION: float = 0.45
const CHEST_LID_DURATION: float = 0.18
const CHEST_LID_OPEN_DEG: float = -65.0

var _initialized: bool = false
var _particle_mesh: BoxMesh
var _particle_mat: StandardMaterial3D
var _fade_gradient: Gradient

var _burst_pool: Array[CPUParticles3D] = []
var _burst_cursor: int = 0
var _station_pool: Array[CPUParticles3D] = []

var _forge_root: Node3D
var _forge_item_mesh: MeshInstance3D
var _forge_hammer_pivot: Node3D
var _forge_item_mat: StandardMaterial3D
var _forge_block_mat: StandardMaterial3D
var _fallback_item_mesh: BoxMesh
var _mini_item_cache: Dictionary = {} # int -> Dictionary { "mesh": Mesh, "mat": Material }
var _forge_active: bool = false
var _forge_elapsed: float = 0.0
var _forge_wpos: Vector3i = Vector3i.ZERO
var _forge_rarity: int = 0

var _chest_lid_pivot: Node3D
var _chest_lid_wpos: Vector3i = Vector3i.ZERO
var _chest_lid_has_target: bool = false
var _chest_lid_target_open: bool = false
var _chest_lid_angle: float = 0.0


func _ready() -> void:
	_ensure_initialized()


func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true

	_particle_mat = StandardMaterial3D.new()
	_particle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_particle_mat.vertex_color_use_as_albedo = true
	_particle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_particle_mat.cull_mode = BaseMaterial3D.CULL_BACK

	_particle_mesh = BoxMesh.new()
	_particle_mesh.size = Vector3(PARTICLE_SIZE, PARTICLE_SIZE, PARTICLE_SIZE)
	_particle_mesh.material = _particle_mat

	_fade_gradient = Gradient.new()
	_fade_gradient.offsets = PackedFloat32Array([0.0, 0.65, 1.0])
	_fade_gradient.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.88),
		Color(1.0, 1.0, 1.0, 0.0),
	])

	for i in range(MAX_BURST_EMITTERS):
		var e := _create_emitter("BurstEmitter%d" % i, true)
		e.explosiveness = 0.92
		e.lifetime = 0.40
		e.gravity = Vector3(0.0, -11.0, 0.0)
		add_child(e)
		_burst_pool.append(e)

	for i in range(MAX_STATION_EMITTERS):
		var e := _create_emitter("StationEmitter%d" % i, false)
		e.explosiveness = 0.0
		e.amount = 4
		e.lifetime = 0.88
		e.gravity = Vector3(0.0, 0.95, 0.0)
		e.direction = Vector3.UP
		e.spread = 22.0
		e.initial_velocity_min = 0.32
		e.initial_velocity_max = 0.72
		e.visible = false
		add_child(e)
		_station_pool.append(e)

	_init_forge_rig()
	_init_chest_lid_rig()


func _create_emitter(node_name: String, is_one_shot: bool) -> CPUParticles3D:
	var e := CPUParticles3D.new()
	e.name = node_name
	e.mesh = _particle_mesh
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e.one_shot = is_one_shot
	e.local_coords = false
	e.emitting = false
	e.amount = 8
	e.color_ramp = _fade_gradient
	e.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	e.emission_box_extents = Vector3(0.14, 0.14, 0.14)
	return e


func _init_forge_rig() -> void:
	_forge_item_mat = StandardMaterial3D.new()
	_forge_item_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_forge_item_mat.vertex_color_use_as_albedo = true
	_forge_item_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var atlas: Texture2D = _Assets.get_atlas_texture()
	_forge_block_mat = StandardMaterial3D.new()
	_forge_block_mat.albedo_texture = atlas
	_forge_block_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_forge_block_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_forge_block_mat.vertex_color_use_as_albedo = true
	_forge_block_mat.cull_mode = BaseMaterial3D.CULL_BACK

	_fallback_item_mesh = BoxMesh.new()
	_fallback_item_mesh.size = Vector3(0.20, 0.20, 0.20)

	_forge_root = Node3D.new()
	_forge_root.name = "ForgeAnimRoot"
	_forge_root.visible = false
	add_child(_forge_root)

	_forge_item_mesh = MeshInstance3D.new()
	_forge_item_mesh.name = "ForgeItemPreview"
	_forge_item_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_forge_item_mesh.position = Vector3(0.0, 0.04, 0.0)
	_forge_root.add_child(_forge_item_mesh)

	_forge_hammer_pivot = Node3D.new()
	_forge_hammer_pivot.name = "ForgeHammerPivot"
	_forge_hammer_pivot.position = Vector3(0.22, 0.28, 0.0)
	_forge_root.add_child(_forge_hammer_pivot)

	var handle_mat := StandardMaterial3D.new()
	handle_mat.albedo_color = Color(0.54, 0.36, 0.19, 1.0)
	handle_mat.roughness = 0.9

	var handle_mesh := BoxMesh.new()
	handle_mesh.size = Vector3(0.05, 0.30, 0.05)

	var handle := MeshInstance3D.new()
	handle.mesh = handle_mesh
	handle.material_override = handle_mat
	handle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	handle.position = Vector3(0.0, 0.0, 0.0)
	_forge_hammer_pivot.add_child(handle)

	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.36, 0.38, 0.42, 1.0)
	head_mat.roughness = 0.55
	head_mat.metallic = 0.6

	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.18, 0.09, 0.10)

	var head := MeshInstance3D.new()
	head.mesh = head_mesh
	head.material_override = head_mat
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.position = Vector3(-0.04, 0.13, 0.0)
	_forge_hammer_pivot.add_child(head)


func _init_chest_lid_rig() -> void:
	_chest_lid_pivot = Node3D.new()
	_chest_lid_pivot.name = "ChestLidPivot"
	_chest_lid_pivot.visible = false
	add_child(_chest_lid_pivot)

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.56, 0.37, 0.19, 1.0)
	wood_mat.roughness = 0.9

	var lid_mesh := BoxMesh.new()
	lid_mesh.size = Vector3(0.96, 0.14, 0.98)

	var lid := MeshInstance3D.new()
	lid.name = "ChestLidMesh"
	lid.mesh = lid_mesh
	lid.material_override = wood_mat
	lid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Offset forward (+Z) and up (+Y) from back-top hinge edge.
	lid.position = Vector3(0.0, 0.07, 0.49)
	_chest_lid_pivot.add_child(lid)

	var latch_mat := StandardMaterial3D.new()
	latch_mat.albedo_color = Color(0.32, 0.28, 0.24, 1.0)
	latch_mat.roughness = 0.6

	var latch_mesh := BoxMesh.new()
	latch_mesh.size = Vector3(0.14, 0.10, 0.06)

	var latch := MeshInstance3D.new()
	latch.name = "ChestLatchMesh"
	latch.mesh = latch_mesh
	latch.material_override = latch_mat
	latch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	latch.position = Vector3(0.0, 0.05, 0.99)
	_chest_lid_pivot.add_child(latch)


func _set_node_world_pos(node: Node3D, world_pos: Vector3) -> void:
	if is_inside_tree():
		node.global_position = world_pos
	else:
		node.position = world_pos


func _to_vec3(v: Variant) -> Vector3:
	if v is Vector3i:
		return Vector3(v)
	if v is Vector3:
		return v
	return Vector3.ZERO


func _next_burst_emitter() -> CPUParticles3D:
	var e: CPUParticles3D = _burst_pool[_burst_cursor]
	_burst_cursor = (_burst_cursor + 1) % MAX_BURST_EMITTERS
	return e


func _fire_burst(
	world_pos: Vector3,
	color: Color,
	amount: int,
	speed_min: float,
	speed_max: float,
	lifetime: float,
	gravity_y: float,
	spread: float,
	scale_mult: float = 1.0
) -> void:
	_ensure_initialized()
	var e: CPUParticles3D = _next_burst_emitter()
	e.emitting = false
	_set_node_world_pos(e, world_pos)
	e.amount = clampi(amount, 1, 24)
	e.color = color
	e.lifetime = lifetime
	e.direction = Vector3.UP
	e.spread = spread
	e.gravity = Vector3(0.0, gravity_y, 0.0)
	e.initial_velocity_min = speed_min
	e.initial_velocity_max = speed_max
	e.scale_amount_min = scale_mult * 0.8
	e.scale_amount_max = scale_mult * 1.15
	e.visible = true
	# Off-tree (e.g. SceneTree._initialize tests) CPUParticles3D reads global_transform if local_coords is false.
	var in_tree: bool = e.is_inside_tree()
	e.local_coords = not in_tree
	if in_tree:
		e.restart()
	else:
		e.emitting = true


func spawn_block_burst(wpos: Vector3i, color: Color, amount: int = 8) -> void:
	_fire_burst(
		Vector3(wpos) + Vector3(0.5, 0.5, 0.5),
		color,
		amount,
		1.4,
		3.2,
		0.38,
		-11.0,
		68.0,
		1.0
	)


func spawn_place_puff(wpos: Vector3i, color: Color) -> void:
	var soft_col := color.lerp(Color(0.92, 0.88, 0.78, 0.85), 0.35)
	soft_col.a = 0.82
	_fire_burst(
		Vector3(wpos) + Vector3(0.5, 0.5, 0.5),
		soft_col,
		6,
		0.7,
		1.6,
		0.32,
		-2.4,
		85.0,
		0.75
	)


func spawn_water_splash(wpos: Vector3i) -> void:
	_fire_burst(
		Vector3(wpos) + Vector3(0.5, 0.85, 0.5),
		Color(0.32, 0.72, 1.0, 0.95),
		10,
		1.6,
		3.0,
		0.42,
		-9.8,
		55.0,
		0.95
	)


func spawn_cook_burst(wpos: Vector3i) -> void:
	_fire_burst(
		Vector3(wpos) + Vector3(0.5, 0.78, 0.5),
		Color(1.0, 0.72, 0.28, 1.0),
		10,
		1.0,
		2.2,
		0.55,
		-1.2,
		42.0,
		0.9
	)


func spawn_smelt_burst(wpos: Vector3i) -> void:
	_fire_burst(
		Vector3(wpos) + Vector3(0.5, 0.65, 1.05),
		Color(1.0, 0.76, 0.24, 1.0),
		12,
		1.1,
		2.4,
		0.52,
		-2.2,
		48.0,
		0.92
	)


func spawn_forge_burst(wpos: Vector3i, rarity: int) -> void:
	var pos := Vector3(wpos) + Vector3(0.5, 1.08, 0.5)
	if rarity == _Items.RARITY_PUSAKA:
		_fire_burst(pos, Color(1.0, 0.82, 0.24, 1.0), 18, 2.2, 4.2, 0.62, -6.5, 72.0, 1.25)
	elif rarity == _Items.RARITY_LANGKA:
		_fire_burst(pos, Color(0.36, 0.80, 1.0, 1.0), 14, 1.8, 3.6, 0.54, -7.0, 65.0, 1.1)
	else:
		_fire_burst(pos, Color(1.0, 0.62, 0.22, 1.0), 10, 1.5, 3.0, 0.45, -7.5, 60.0, 0.95)


func _get_mini_item_entry(item_id: int) -> Dictionary:
	if _mini_item_cache.has(item_id):
		return _mini_item_cache[item_id]

	if not _Items.is_valid_item_id(item_id):
		return {"mesh": _fallback_item_mesh, "mat": _forge_item_mat}

	var entry: Dictionary
	if _Assets.is_sprite_item(item_id):
		var img: Image = _Assets.get_sprite_image(item_id)
		if img != null:
			var mesh: ArrayMesh = _Builder.build_extruded_sprite_mesh(img, 0.28, 0.024)
			entry = {"mesh": mesh, "mat": _forge_item_mat}
		else:
			entry = {"mesh": _fallback_item_mesh, "mat": _forge_item_mat}
	elif item_id > _Blocks.UDARA and item_id <= _Blocks.MAX_BLOCK_ID and _forge_block_mat.albedo_texture != null:
		var bmesh: ArrayMesh = _Builder.build_block_mesh(item_id, 0.24)
		entry = {"mesh": bmesh, "mat": _forge_block_mat}
	else:
		entry = {"mesh": _fallback_item_mesh, "mat": _forge_item_mat}

	_mini_item_cache[item_id] = entry
	return entry


func trigger_forge_anim(wpos: Vector3i, item_id: int, rarity: int) -> void:
	_ensure_initialized()
	_forge_wpos = wpos
	_forge_rarity = rarity
	_forge_elapsed = 0.0
	_forge_active = true

	_set_node_world_pos(_forge_root, Vector3(wpos) + Vector3(0.5, 1.05, 0.5))
	var entry: Dictionary = _get_mini_item_entry(item_id)
	_forge_item_mesh.mesh = entry.mesh as Mesh
	_forge_item_mesh.material_override = entry.mat as Material
	_forge_item_mesh.rotation = Vector3.ZERO
	_forge_item_mesh.scale = Vector3.ONE

	_forge_hammer_pivot.position = Vector3(0.22, 0.34, 0.0)
	_forge_hammer_pivot.rotation = Vector3(0.0, 0.0, -0.58)
	_forge_root.visible = true


func set_chest_lid_open(wpos: Vector3i, open: bool) -> void:
	_ensure_initialized()
	if open:
		if not _chest_lid_has_target or _chest_lid_wpos != wpos:
			_chest_lid_wpos = wpos
			_chest_lid_has_target = true
			_chest_lid_angle = 0.0
			_chest_lid_pivot.rotation.x = 0.0
			_set_node_world_pos(_chest_lid_pivot, Vector3(wpos) + Vector3(0.5, 1.0, 0.0))
		_chest_lid_target_open = true
		_chest_lid_pivot.visible = true
	else:
		# Ignore stale close calls for a different chest.
		if _chest_lid_has_target and _chest_lid_wpos != wpos:
			return
		_chest_lid_target_open = false
		if is_zero_approx(_chest_lid_angle):
			_chest_lid_angle = 0.0
			_chest_lid_pivot.rotation.x = 0.0
			_chest_lid_pivot.visible = false
			_chest_lid_has_target = false


func reset_all() -> void:
	_ensure_initialized()
	_forge_active = false
	_forge_elapsed = 0.0
	_forge_wpos = Vector3i.ZERO
	_forge_rarity = 0
	if _forge_root != null:
		_forge_root.visible = false

	_chest_lid_target_open = false
	_chest_lid_has_target = false
	_chest_lid_wpos = Vector3i.ZERO
	_chest_lid_angle = 0.0
	if _chest_lid_pivot != null:
		_chest_lid_pivot.rotation.x = 0.0
		_chest_lid_pivot.visible = false

	for e in _burst_pool:
		if is_instance_valid(e):
			e.emitting = false
			e.visible = false
	for e in _station_pool:
		if is_instance_valid(e):
			e.emitting = false
			e.visible = false
	_burst_cursor = 0


func _append_station_candidates(
	candidates: Array[Dictionary],
	positions: Array,
	viewer_pos: Vector3,
	offset: Vector3,
	color: Color,
	amount: int,
	lifetime: float
) -> void:
	for raw_pos in positions:
		var world_pos: Vector3 = _to_vec3(raw_pos) + offset
		var d2: float = viewer_pos.distance_squared_to(world_pos)
		if d2 <= STATION_MAX_DIST_SQ:
			candidates.append({
				"pos": world_pos,
				"dist_sq": d2,
				"color": color,
				"amount": amount,
				"lifetime": lifetime,
			})


func update_station_emitters(
	viewer_pos: Vector3,
	campfire_positions: Array,
	lit_furnaces: Array,
	torch_positions: Array
) -> void:
	_ensure_initialized()
	var candidates: Array[Dictionary] = []
	_append_station_candidates(candidates, campfire_positions, viewer_pos, Vector3(0.5, 0.62, 0.5), Color(0.95, 0.56, 0.22, 0.88), 5, 0.95)
	# Lit TUNGKU glowing mouth faces +Z (Vector3i.BACK).
	_append_station_candidates(candidates, lit_furnaces, viewer_pos, Vector3(0.5, 0.82, 0.82), Color(0.98, 0.50, 0.16, 0.90), 4, 0.85)
	_append_station_candidates(candidates, torch_positions, viewer_pos, Vector3(0.5, 0.76, 0.5), Color(1.0, 0.70, 0.26, 0.85), 3, 0.70)

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.dist_sq) < float(b.dist_sq)
	)

	var active_limit: int = mini(candidates.size(), MAX_STATION_EMITTERS)
	for i in range(MAX_STATION_EMITTERS):
		var e: CPUParticles3D = _station_pool[i]
		if i < active_limit:
			var c: Dictionary = candidates[i]
			_set_node_world_pos(e, c.pos as Vector3)
			var target_amt: int = int(c.amount)
			if e.amount != target_amt:
				e.emitting = false
				e.amount = target_amt
			e.color = c.color as Color
			e.lifetime = float(c.lifetime)
			e.visible = true
			e.local_coords = not e.is_inside_tree()
			if not e.emitting:
				e.emitting = true
		else:
			e.emitting = false
			e.visible = false


func _process(delta: float) -> void:
	_ensure_initialized()
	var dt: float = maxf(0.0, delta)

	if _forge_active:
		_forge_elapsed += dt
		var t: float = clampf(_forge_elapsed / FORGE_ANIM_DURATION, 0.0, 1.0)
		# absf(cos(2*pi*t)) yields 2 crisp strikes down at t=0.25 and t=0.75 over 0.45s.
		var lift: float = absf(cos(t * PI * 2.0))
		_forge_hammer_pivot.rotation.z = lerpf(0.62, -0.58, lift)
		_forge_hammer_pivot.position.y = lerpf(0.08, 0.34, lift)
		_forge_item_mesh.rotation.y = t * PI
		var impact_squash: float = 0.86 if lift < 0.15 else 1.0
		_forge_item_mesh.scale = Vector3(1.0 + (1.0 - impact_squash) * 0.6, impact_squash, 1.0 + (1.0 - impact_squash) * 0.6)

		if _forge_elapsed >= FORGE_ANIM_DURATION:
			_forge_active = false
			_forge_root.visible = false
			spawn_forge_burst(_forge_wpos, _forge_rarity)

	var open_rad: float = deg_to_rad(CHEST_LID_OPEN_DEG)
	var target_angle: float = open_rad if _chest_lid_target_open else 0.0
	if not is_equal_approx(_chest_lid_angle, target_angle):
		var speed: float = absf(open_rad) / CHEST_LID_DURATION
		_chest_lid_angle = move_toward(_chest_lid_angle, target_angle, speed * dt)
		_chest_lid_pivot.rotation.x = _chest_lid_angle
		if not _chest_lid_target_open and is_zero_approx(_chest_lid_angle):
			_chest_lid_angle = 0.0
			_chest_lid_pivot.rotation.x = 0.0
			_chest_lid_pivot.visible = false
			_chest_lid_has_target = false


func get_burst_pool_size_for_test() -> int:
	_ensure_initialized()
	return _burst_pool.size()


func get_station_pool_size_for_test() -> int:
	_ensure_initialized()
	return _station_pool.size()


func is_forge_anim_active_for_test() -> bool:
	_ensure_initialized()
	return _forge_active


func get_chest_lid_angle_for_test() -> float:
	_ensure_initialized()
	return _chest_lid_angle
