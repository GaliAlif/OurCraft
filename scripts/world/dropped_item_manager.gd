class_name DroppedItemManager
extends Node3D

signal item_picked_up(item_id: int, count: int)

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Assets := preload("res://scripts/core/item_asset_registry.gd")
const _Builder := preload("res://scripts/core/item_mesh_builder.gd")

const MAX_DROPS: int = 48
const MERGE_RADIUS: float = 1.5
const PICKUP_DELAY: float = 0.22
const MAGNET_RADIUS: float = 2.6
const PICKUP_RADIUS: float = 0.65
const DESPAWN_SEC: float = 120.0

const GRAVITY: float = -12.0
const SPAWN_VY: float = 3.4
const SPAWN_HORIZ_SPEED: float = 1.2
const BOUNCE_DAMP: float = 0.25
const REST_VY_THRESHOLD: float = 0.8
const GROUND_OFFSET_Y: float = 0.16
const GROUND_CHECK_BELOW: float = 0.14
const BOB_SPEED: float = 3.2
const BOB_AMP: float = 0.05
const SPIN_SPEED: float = 1.8
const MAGNET_MIN_SPEED: float = 4.5
const MAGNET_MAX_SPEED: float = 11.5
const MAX_SUBSTEP: float = 0.05
const MAX_PHYS_STEP: float = 2.0

@export var chunk_manager: Node3D
@export var inventory: Node
@export var player_body: Node3D

var _initialized: bool = false
var _sprite_mat: StandardMaterial3D
var _block_mat: StandardMaterial3D
var _block_cutout_mat: StandardMaterial3D
var _block_translucent_mat: StandardMaterial3D
var _fallback_mesh: BoxMesh
var _mesh_cache: Dictionary = {} # int -> Dictionary { "mesh": Mesh, "mat": Material }
var _slots: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_ensure_initialized()


func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_rng.randomize()

	_sprite_mat = StandardMaterial3D.new()
	_sprite_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_sprite_mat.vertex_color_use_as_albedo = true
	_sprite_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var atlas: Texture2D = _Assets.get_atlas_texture()
	_block_mat = StandardMaterial3D.new()
	_block_mat.albedo_texture = atlas
	_block_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_block_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_block_mat.vertex_color_use_as_albedo = true
	_block_mat.cull_mode = BaseMaterial3D.CULL_BACK

	_block_cutout_mat = StandardMaterial3D.new()
	_block_cutout_mat.albedo_texture = atlas
	_block_cutout_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_block_cutout_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_block_cutout_mat.vertex_color_use_as_albedo = true
	_block_cutout_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_block_cutout_mat.alpha_scissor_threshold = 0.5
	_block_cutout_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_block_translucent_mat = StandardMaterial3D.new()
	_block_translucent_mat.albedo_texture = atlas
	_block_translucent_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_block_translucent_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_block_translucent_mat.vertex_color_use_as_albedo = true
	_block_translucent_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_block_translucent_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_fallback_mesh = BoxMesh.new()
	_fallback_mesh.size = Vector3(0.22, 0.22, 0.22)

	_slots.clear()
	for i in range(MAX_DROPS):
		var mi := MeshInstance3D.new()
		mi.name = "DropMesh%d" % i
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_slots.append({
			"active": false,
			"item_id": _Blocks.UDARA,
			"count": 0,
			"rarity": 0,
			"passive_id": 0,
			"pos": Vector3.ZERO,
			"vel": Vector3.ZERO,
			"age": 0.0,
			"resting": false,
			"bounced": false,
			"spin": 0.0,
			"mesh": mi,
		})


func _set_node_world_pos(node: Node3D, world_pos: Vector3) -> void:
	if node.is_inside_tree():
		node.global_position = world_pos
	else:
		node.position = world_pos


func _get_player_target_pos() -> Vector3:
	if player_body == null:
		return Vector3.ZERO
	var base: Vector3 = player_body.global_position if player_body.is_inside_tree() else player_body.position
	return base + Vector3(0.0, 0.9, 0.0)


func _get_item_visual(item_id: int) -> Dictionary:
	if _mesh_cache.has(item_id):
		return _mesh_cache[item_id]

	var entry: Dictionary
	if _Assets.is_sprite_item(item_id):
		var img: Image = _Assets.get_sprite_image(item_id)
		if img != null:
			var smesh: ArrayMesh = _Builder.build_extruded_sprite_mesh(img, 0.28, 0.025)
			entry = {"mesh": smesh, "mat": _sprite_mat}
		else:
			entry = {"mesh": _fallback_mesh, "mat": _sprite_mat}
	elif item_id > _Blocks.UDARA and item_id <= _Blocks.MAX_BLOCK_ID and _block_mat.albedo_texture != null:
		var bmesh: ArrayMesh = _Builder.build_block_mesh(item_id, 0.24)
		var mat: StandardMaterial3D = _block_mat
		if _Blocks.is_cutout(item_id) or _Blocks.is_emissive_cutout(item_id):
			mat = _block_cutout_mat
		elif _Blocks.is_translucent_surface(item_id):
			mat = _block_translucent_mat
		entry = {"mesh": bmesh, "mat": mat}
	else:
		entry = {"mesh": _fallback_mesh, "mat": _sprite_mat}

	_mesh_cache[item_id] = entry
	return entry


func _is_chunk_loaded_at(wpos: Vector3i) -> bool:
	if chunk_manager == null or not chunk_manager.has_method("is_chunk_loaded_at"):
		return true
	return bool(chunk_manager.is_chunk_loaded_at(wpos))


func _is_solid_at(wpos: Vector3i) -> bool:
	if chunk_manager == null:
		return false
	if chunk_manager.has_method("is_block_solid_for_entity"):
		return bool(chunk_manager.is_block_solid_for_entity(wpos))
	if not chunk_manager.has_method("get_block_world"):
		return false
	return _Blocks.is_solid(int(chunk_manager.get_block_world(wpos)))


func _deactivate_slot(s: Dictionary) -> void:
	s.active = false
	s.item_id = _Blocks.UDARA
	s.count = 0
	s.rarity = 0
	s.passive_id = 0
	s.pos = Vector3.ZERO
	s.vel = Vector3.ZERO
	s.age = 0.0
	s.resting = false
	s.bounced = false
	s.spin = 0.0
	var mi: MeshInstance3D = s.mesh as MeshInstance3D
	if mi != null:
		mi.visible = false


func _apply_slot_visual(s: Dictionary) -> void:
	var mi: MeshInstance3D = s.mesh as MeshInstance3D
	if mi == null:
		return
	var vis: Dictionary = _get_item_visual(int(s.item_id))
	mi.mesh = vis.mesh as Mesh
	mi.material_override = vis.mat as Material
	var p: Vector3 = s.pos as Vector3
	var bob_y: float = sin(float(s.age) * BOB_SPEED) * BOB_AMP if bool(s.resting) else 0.0
	_set_node_world_pos(mi, p + Vector3(0.0, bob_y, 0.0))
	mi.rotation = Vector3(0.0, float(s.spin), 0.0)
	mi.visible = true


func _find_free_slot_index() -> int:
	for i in range(_slots.size()):
		if not bool(_slots[i].active):
			return i
	return -1


func spawn_drop(wpos: Vector3i, item_id: int, count: int = 1, rarity: int = 0, passive_id: int = 0) -> void:
	_ensure_initialized()
	if not _Items.is_valid_item_id(item_id) or count <= 0:
		return

	var is_g: bool = _Items.is_gear(item_id)
	var r_val: int = clampi(rarity, 0, 2) if is_g else 0
	var p_val: int = clampi(passive_id, 0, 4) if is_g else 0
	var max_stack: int = _Items.get_max_stack(item_id)
	var origin := Vector3(float(wpos.x) + 0.5, float(wpos.y) + 0.5, float(wpos.z) + 0.5)
	var rem: int = count

	# 1. Merge stackable items into nearby active drops of identical item_id.
	if max_stack > 1:
		var merge_r_sq: float = MERGE_RADIUS * MERGE_RADIUS
		for s in _slots:
			if rem <= 0:
				break
			if not bool(s.active):
				continue
			if int(s.item_id) != item_id or int(s.count) >= max_stack:
				continue
			if (s.pos as Vector3).distance_squared_to(origin) <= merge_r_sq:
				var put: int = mini(max_stack - int(s.count), rem)
				s.count = int(s.count) + put
				rem -= put
				s.age = minf(float(s.age), PICKUP_DELAY)
				if bool(s.resting):
					s.vel = Vector3(0.0, 1.35, 0.0)
					s.resting = false
					s.bounced = true

	# 2. Allocate remaining items into free pool slots; overflow auto-grants to inventory (zero item loss).
	while rem > 0:
		var free_idx: int = _find_free_slot_index()
		if free_idx < 0:
			if inventory != null and inventory.has_method("add_item"):
				inventory.add_item(item_id, rem, r_val, p_val)
			rem = 0
			break

		var put: int = mini(max_stack, rem)
		rem -= put
		var s: Dictionary = _slots[free_idx]
		s.active = true
		s.item_id = item_id
		s.count = put
		s.rarity = r_val
		s.passive_id = p_val
		s.pos = origin
		s.vel = Vector3(
			_rng.randf_range(-SPAWN_HORIZ_SPEED, SPAWN_HORIZ_SPEED),
			SPAWN_VY,
			_rng.randf_range(-SPAWN_HORIZ_SPEED, SPAWN_HORIZ_SPEED)
		)
		s.age = 0.0
		s.resting = false
		s.bounced = false
		s.spin = _rng.randf_range(0.0, TAU)
		_apply_slot_visual(s)


func spawn_thrown_drop(
	world_pos: Vector3,
	throw_dir: Vector3,
	item_id: int,
	count: int = 1,
	rarity: int = 0,
	passive_id: int = 0
) -> void:
	_ensure_initialized()
	if not _Items.is_valid_item_id(item_id) or count <= 0:
		return
	var is_g: bool = _Items.is_gear(item_id)
	var r_val: int = clampi(rarity, 0, 2) if is_g else 0
	var p_val: int = clampi(passive_id, 0, 4) if is_g else 0
	var max_stack: int = _Items.get_max_stack(item_id)
	var dir: Vector3 = throw_dir.normalized() if throw_dir.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)
	var rem: int = count
	while rem > 0:
		var free_idx: int = _find_free_slot_index()
		if free_idx < 0:
			if inventory != null and inventory.has_method("add_item"):
				inventory.add_item(item_id, rem, r_val, p_val)
			break
		var put: int = mini(max_stack, rem)
		rem -= put
		var s: Dictionary = _slots[free_idx]
		s.active = true
		s.item_id = item_id
		s.count = put
		s.rarity = r_val
		s.passive_id = p_val
		s.pos = world_pos
		s.vel = Vector3(dir.x * 4.2, clampf(dir.y * 2.4 + 2.1, 1.0, 3.8), dir.z * 4.2)
		# Grace period (~1.07s total with PICKUP_DELAY) prevents magnet from sucking thrown drop back immediately.
		s.age = -0.85
		s.resting = false
		s.bounced = false
		s.spin = _rng.randf_range(0.0, TAU)
		_apply_slot_visual(s)


func _process(delta: float) -> void:
	step_drops(delta)


func step_drops(delta: float) -> void:
	_ensure_initialized()
	if delta <= 0.0:
		return

	var has_player_inv: bool = (
		player_body != null
		and inventory != null
		and inventory.has_method("add_item")
		and inventory.has_method("has_space_for_item")
	)
	var target_pos: Vector3 = _get_player_target_pos() if has_player_inv else Vector3.ZERO
	var magnet_r_sq: float = MAGNET_RADIUS * MAGNET_RADIUS
	var pickup_r_sq: float = PICKUP_RADIUS * PICKUP_RADIUS
	var phys_total: float = minf(delta, MAX_PHYS_STEP)
	var steps: int = maxi(1, int(ceil(phys_total / MAX_SUBSTEP)))
	var sub_dt: float = phys_total / float(steps)

	for s in _slots:
		if not bool(s.active):
			continue

		s.age = float(s.age) + delta
		if float(s.age) >= DESPAWN_SEC:
			_deactivate_slot(s)
			continue

		var p: Vector3 = s.pos as Vector3
		var v: Vector3 = s.vel as Vector3
		var can_pickup: bool = (
			has_player_inv
			and float(s.age) >= PICKUP_DELAY
			and bool(inventory.has_space_for_item(int(s.item_id), 1))
		)

		for _step_i in range(steps):
			var magnetizing: bool = false
			if can_pickup:
				var dist_sq: float = p.distance_squared_to(target_pos)
				if dist_sq <= pickup_r_sq:
					if _collect_slot(s):
						break
					v = Vector3.ZERO
					s.resting = false
					can_pickup = false
				elif dist_sq <= magnet_r_sq:
					magnetizing = true
					s.resting = false
					var dist: float = sqrt(dist_sq)
					var dir: Vector3 = (target_pos - p) / maxf(dist, 0.0001)
					var t: float = 1.0 - clampf(dist / MAGNET_RADIUS, 0.0, 1.0)
					var speed: float = lerpf(MAGNET_MIN_SPEED, MAGNET_MAX_SPEED, t)
					p += dir * minf(dist, speed * sub_dt)
					v = dir * speed
					if p.distance_squared_to(target_pos) <= pickup_r_sq:
						if _collect_slot(s):
							break
						v = Vector3.ZERO
						s.resting = false
						can_pickup = false

			if not bool(s.active):
				break

			if not magnetizing:
				var cur_cell := Vector3i(floori(p.x), floori(p.y), floori(p.z))
				if not _is_chunk_loaded_at(cur_cell):
					v = Vector3.ZERO
				else:
					if bool(s.resting):
						if chunk_manager != null:
							var support_y: int = floori(p.y - GROUND_OFFSET_Y - 0.05)
							if not _is_solid_at(Vector3i(floori(p.x), support_y, floori(p.z))):
								s.resting = false
					if not bool(s.resting):
						v.y += GRAVITY * sub_dt
						var next_x: float = p.x + v.x * sub_dt
						var probe_x: float = next_x + (0.12 if v.x > 0.0 else (-0.12 if v.x < 0.0 else 0.0))
						if _is_solid_at(Vector3i(floori(probe_x), floori(p.y), floori(p.z))):
							v.x = 0.0
						else:
							p.x = next_x
						var next_z: float = p.z + v.z * sub_dt
						var probe_z: float = next_z + (0.12 if v.z > 0.0 else (-0.12 if v.z < 0.0 else 0.0))
						if _is_solid_at(Vector3i(floori(p.x), floori(p.y), floori(probe_z))):
							v.z = 0.0
						else:
							p.z = next_z

						p.y += v.y * sub_dt
						if v.y > 0.0:
							if _is_solid_at(Vector3i(floori(p.x), floori(p.y + GROUND_CHECK_BELOW), floori(p.z))):
								v.y = 0.0
						else:
							var below_y: int = floori(p.y - GROUND_CHECK_BELOW)
							if _is_solid_at(Vector3i(floori(p.x), below_y, floori(p.z))):
								p.y = float(below_y + 1) + GROUND_OFFSET_Y
								v.x *= 0.45
								v.z *= 0.45
								if not bool(s.bounced) and absf(v.y) >= REST_VY_THRESHOLD:
									v.y = absf(v.y) * BOUNCE_DAMP
									s.bounced = true
								else:
									v = Vector3.ZERO
									s.resting = true

		if not bool(s.active):
			continue

		s.pos = p
		s.vel = v
		s.spin = fposmod(float(s.spin) + SPIN_SPEED * delta, TAU)
		var mi: MeshInstance3D = s.mesh as MeshInstance3D
		if mi != null:
			var bob_y: float = sin(float(s.age) * BOB_SPEED) * BOB_AMP if bool(s.resting) else 0.0
			_set_node_world_pos(mi, p + Vector3(0.0, bob_y, 0.0))
			mi.rotation = Vector3(0.0, float(s.spin), 0.0)


func _collect_slot(s: Dictionary) -> bool:
	var prev_count: int = int(s.count)
	var item_id: int = int(s.item_id)
	var leftover: int = int(inventory.add_item(item_id, prev_count, int(s.rarity), int(s.passive_id)))
	var collected: int = prev_count - leftover
	if collected > 0:
		item_picked_up.emit(item_id, collected)
	if leftover <= 0:
		_deactivate_slot(s)
		return true
	s.count = leftover
	return false


func reset_all() -> void:
	_ensure_initialized()
	for s in _slots:
		_deactivate_slot(s)


static func _is_finite_num(v: Variant) -> bool:
	if v is int:
		return true
	if v is float:
		return not is_nan(v) and not is_inf(v)
	return false


func to_dict() -> Array[Dictionary]:
	_ensure_initialized()
	var out: Array[Dictionary] = []
	for s in _slots:
		if not bool(s.active):
			continue
		var item_id: int = int(s.item_id)
		var count: int = int(s.count)
		if not _Items.is_valid_item_id(item_id) or count <= 0:
			continue
		var p: Vector3 = s.pos as Vector3
		out.append({
			"item_id": item_id,
			"count": count,
			"rarity": int(s.rarity),
			"passive_id": int(s.passive_id),
			"pos": [p.x, p.y, p.z],
			"age": maxf(0.0, float(s.age)),
		})
	return out


func from_dict(entries: Array) -> void:
	_ensure_initialized()
	reset_all()
	var next_slot: int = 0
	for raw in entries:
		if next_slot >= MAX_DROPS:
			break
		if not (raw is Dictionary):
			continue
		var d: Dictionary = raw
		var raw_id: Variant = d.get("item_id", _Blocks.UDARA)
		var raw_cnt: Variant = d.get("count", 0)
		var raw_pos: Variant = d.get("pos", null)
		var raw_age: Variant = d.get("age", PICKUP_DELAY)
		if not _is_finite_num(raw_id) or not _is_finite_num(raw_cnt) or not _is_finite_num(raw_age):
			continue
		if not (raw_pos is Array) or (raw_pos as Array).size() != 3:
			continue
		var pa: Array = raw_pos
		if not (_is_finite_num(pa[0]) and _is_finite_num(pa[1]) and _is_finite_num(pa[2])):
			continue

		var item_id: int = int(raw_id)
		var cnt: int = int(raw_cnt)
		var age_val: float = float(raw_age)
		if not _Items.is_valid_item_id(item_id) or cnt <= 0 or age_val >= DESPAWN_SEC:
			continue

		var is_g: bool = _Items.is_gear(item_id)
		var raw_r: Variant = d.get("rarity", 0)
		var raw_p: Variant = d.get("passive_id", 0)
		var r_val: int = clampi(int(raw_r), 0, 2) if (is_g and _is_finite_num(raw_r)) else 0
		var p_val: int = clampi(int(raw_p), 0, 4) if (is_g and _is_finite_num(raw_p)) else 0
		var max_stack: int = _Items.get_max_stack(item_id)
		var pos := Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
		var cell := Vector3i(floori(pos.x), floori(pos.y), floori(pos.z))
		var support_y: int = floori(pos.y - GROUND_OFFSET_Y - 0.05)

		var s: Dictionary = _slots[next_slot]
		next_slot += 1
		s.active = true
		s.item_id = item_id
		s.count = mini(cnt, max_stack)
		s.rarity = r_val
		s.passive_id = p_val
		s.pos = pos
		s.vel = Vector3.ZERO
		s.age = clampf(age_val, PICKUP_DELAY, DESPAWN_SEC - 0.1)
		s.bounced = true
		s.resting = _is_chunk_loaded_at(cell) and _is_solid_at(Vector3i(floori(pos.x), support_y, floori(pos.z)))
		s.spin = _rng.randf_range(0.0, TAU)
		_apply_slot_visual(s)


func get_active_drop_count_for_test() -> int:
	_ensure_initialized()
	var total: int = 0
	for s in _slots:
		if bool(s.active):
			total += 1
	return total


func get_pool_size_for_test() -> int:
	_ensure_initialized()
	return _slots.size()


func get_total_item_count_for_test(item_id: int) -> int:
	_ensure_initialized()
	var total: int = 0
	for s in _slots:
		if bool(s.active) and int(s.item_id) == item_id:
			total += int(s.count)
	return total
