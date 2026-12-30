class_name MobManager
extends Node3D

signal mob_attacked_player(kind: int, damage: float, knockback: Vector3)
signal mob_died(kind: int, world_pos: Vector3, drops: Array)

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")
const _Biomes := preload("res://scripts/world/biome_registry.gd")
const _MobReg := preload("res://scripts/entities/mob_registry.gd")

const MAX_MOBS: int = 16
const MAX_PASSIVE: int = 8
const MAX_HOSTILE: int = 8
const SPAWN_MIN_DIST: float = 14.0
const SPAWN_MAX_DIST: float = 32.0
const DESPAWN_DIST: float = 48.0
const GRAVITY: float = 20.0
const ATTACK_COOLDOWN: float = 1.15
const DAYLIGHT_BURN_DPS: float = 4.0
const HIT_FLASH_SEC: float = 0.18

const STATE_IDLE: int = 0
const STATE_WANDER: int = 1
const STATE_FLEE: int = 2
const STATE_CHASE: int = 3
const STATE_ATTACK: int = 4

const _MAX_SUBSTEP: float = 0.05
const _MAX_SIM_STEP: float = 2.0
const _AUTO_SPAWN_INTERVAL: float = 3.5
const _FLEE_DURATION: float = 4.5
const _KNOCKBACK_HORIZ: float = 5.2
const _KNOCKBACK_UP: float = 4.2
const _PLAYER_KNOCKBACK_HORIZ: float = 5.5
const _PLAYER_KNOCKBACK_UP: float = 2.8
const _ROOF_SCAN_HEIGHT: int = 24
const _AABB_EPS: float = 0.001

@export var chunk_manager: Node3D
@export var day_night: Node
@export var player_body: CharacterBody3D
@export var survival_stats: Node
@export var auto_spawn_enabled: bool = true

var _initialized: bool = false
var _next_mob_id: int = 1
var _spawn_timer: float = 0.0
var _unit_box: BoxMesh
var _flash_mat: StandardMaterial3D
var _body_mats: Dictionary = {} # kind: int -> StandardMaterial3D
var _accent_mats: Dictionary = {} # kind: int -> StandardMaterial3D
var _spec_cache: Dictionary = {} # kind: int -> Dictionary
var _slots: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

var _cm_checked_id: int = 0
var _cm_has_loaded_fn: bool = false
var _cm_loaded_takes_vec3: bool = false


func _ready() -> void:
	_ensure_initialized()


func _process(delta: float) -> void:
	if player_body == null:
		return
	if bool(player_body.get("is_dead")):
		return
	var ppos: Vector3 = player_body.global_position if player_body.is_inside_tree() else player_body.position
	var night: bool = day_night != null and day_night.has_method("is_night") and bool(day_night.call("is_night"))
	var creative: bool = survival_stats != null and bool(survival_stats.get("creative_mode"))
	step_simulation(delta, ppos, night, creative)


func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_rng.randomize()

	_unit_box = BoxMesh.new()
	_unit_box.size = Vector3.ONE

	_flash_mat = StandardMaterial3D.new()
	_flash_mat.albedo_color = Color(1.0, 0.22, 0.18)
	_flash_mat.emission_enabled = true
	_flash_mat.emission = Color(0.92, 0.16, 0.12)
	_flash_mat.emission_energy_multiplier = 0.7

	for kind in _MobReg.all_kinds():
		var spec: Dictionary = _MobReg.get_spec(kind)
		_spec_cache[kind] = spec

		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = spec.body_color as Color
		bmat.roughness = 0.88
		_body_mats[kind] = bmat

		var amat := StandardMaterial3D.new()
		amat.albedo_color = spec.accent_color as Color
		amat.roughness = 0.62
		if bool(spec.hostile):
			amat.emission_enabled = true
			amat.emission = spec.accent_color as Color
			amat.emission_energy_multiplier = 0.45
		_accent_mats[kind] = amat

	_slots.clear()
	for i in range(MAX_MOBS):
		var rig := Node3D.new()
		rig.name = "MobRig%d" % i
		rig.visible = false

		var body_mi := _create_part_mesh("Body")
		var head_mi := _create_part_mesh("Head")
		var leg_l_mi := _create_part_mesh("LegL")
		var leg_r_mi := _create_part_mesh("LegR")
		rig.add_child(body_mi)
		rig.add_child(head_mi)
		rig.add_child(leg_l_mi)
		rig.add_child(leg_r_mi)
		add_child(rig)

		_slots.append({
			"active": false,
			"id": 0,
			"kind": 0,
			"pos": Vector3.ZERO,
			"vel": Vector3.ZERO,
			"hp": 0.0,
			"max_hp": 0.0,
			"state": STATE_IDLE,
			"yaw": 0.0,
			"flash_t": 0.0,
			"kb_t": 0.0,
			"flashing": false,
			"grounded": false,
			"attack_cd": 0.0,
			"state_timer": 0.0,
			"flee_timer": 0.0,
			"wander_dir": Vector2.ZERO,
			"flee_dir": Vector2.ZERO,
			"walk_phase": 0.0,
			"rig": rig,
			"body_mesh": body_mi,
			"head_mesh": head_mi,
			"leg_l": leg_l_mi,
			"leg_r": leg_r_mi,
		})


func _create_part_mesh(part_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = _unit_box
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _sync_chunk_manager_signature() -> void:
	if chunk_manager == null:
		_cm_checked_id = 0
		_cm_has_loaded_fn = false
		_cm_loaded_takes_vec3 = false
		return
	var cid: int = chunk_manager.get_instance_id()
	if cid == _cm_checked_id:
		return
	_cm_checked_id = cid
	_cm_has_loaded_fn = chunk_manager.has_method("is_chunk_loaded_at")
	_cm_loaded_takes_vec3 = false
	if _cm_has_loaded_fn:
		for m in chunk_manager.get_method_list():
			if str(m.get("name", "")) == "is_chunk_loaded_at":
				var args: Array = m.get("args", [])
				if args.size() >= 1 and int(args[0].get("type", TYPE_NIL)) == TYPE_VECTOR3:
					_cm_loaded_takes_vec3 = true
				break


func _is_chunk_loaded_at(pos: Vector3) -> bool:
	if chunk_manager == null:
		return true
	_sync_chunk_manager_signature()
	if not _cm_has_loaded_fn:
		return true
	if _cm_loaded_takes_vec3:
		return bool(chunk_manager.call("is_chunk_loaded_at", pos))
	return bool(chunk_manager.call("is_chunk_loaded_at", Vector3i(floori(pos.x), floori(pos.y), floori(pos.z))))


func _get_block_at(wpos: Vector3i) -> int:
	if chunk_manager == null or not chunk_manager.has_method("get_block_world"):
		return _Blocks.UDARA
	return int(chunk_manager.get_block_world(wpos))


func _is_solid_at(wpos: Vector3i) -> bool:
	return _Blocks.is_solid(_get_block_at(wpos))


func _is_solid_for_mob(wpos: Vector3i) -> bool:
	if chunk_manager == null:
		return false
	if chunk_manager.has_method("is_block_solid_for_entity"):
		return bool(chunk_manager.is_block_solid_for_entity(wpos))
	if not chunk_manager.has_method("get_block_world"):
		return false
	return _Blocks.is_solid(int(chunk_manager.get_block_world(wpos)))


func _get_biome_at(pos: Vector3) -> int:
	if chunk_manager == null:
		return _Biomes.HUTAN_TROPIS
	if chunk_manager.has_method("get_biome_at_world"):
		return int(chunk_manager.call("get_biome_at_world", pos))
	if chunk_manager.has_method("get_biome_world"):
		return int(chunk_manager.call("get_biome_world", floori(pos.x), floori(pos.z)))
	return _Biomes.HUTAN_TROPIS


static func _is_finite_num(v: Variant) -> bool:
	if v is int:
		return true
	if v is float:
		return not is_nan(v) and not is_inf(v)
	return false


static func _is_finite_vec3(v: Vector3) -> bool:
	return _is_finite_num(v.x) and _is_finite_num(v.y) and _is_finite_num(v.z)


func _set_rig_world_pos(rig: Node3D, world_pos: Vector3) -> void:
	if rig.is_inside_tree():
		rig.global_position = world_pos
	else:
		rig.position = world_pos


func _configure_rig_for_kind(s: Dictionary, kind: int) -> void:
	var spec: Dictionary = _spec_cache[kind]
	var he: Vector3 = spec.half_extents as Vector3
	var total_h: float = he.y * 2.0
	var body_mi: MeshInstance3D = s.body_mesh as MeshInstance3D
	var head_mi: MeshInstance3D = s.head_mesh as MeshInstance3D
	var leg_l: MeshInstance3D = s.leg_l as MeshInstance3D
	var leg_r: MeshInstance3D = s.leg_r as MeshInstance3D

	if bool(spec.hostile):
		# Upright silhouette for Hantu Rimba & Bara Api.
		var leg_h: float = total_h * 0.38
		var body_h: float = total_h * 0.38
		var head_h: float = total_h * 0.24
		var w: float = he.x * 1.5
		var d: float = he.z * 1.15
		leg_l.scale = Vector3(w * 0.34, leg_h, d * 0.55)
		leg_r.scale = Vector3(w * 0.34, leg_h, d * 0.55)
		leg_l.position = Vector3(-w * 0.24, leg_h * 0.5, 0.0)
		leg_r.position = Vector3(w * 0.24, leg_h * 0.5, 0.0)
		body_mi.scale = Vector3(w, body_h, d)
		body_mi.position = Vector3(0.0, leg_h + body_h * 0.5, 0.0)
		head_mi.scale = Vector3(w * 0.78, head_h, w * 0.78)
		head_mi.position = Vector3(0.0, leg_h + body_h + head_h * 0.5, 0.0)
	else:
		# Compact animal silhouette for Ayam Hutan & Babi Hutan.
		var leg_h: float = total_h * 0.32
		var body_h: float = total_h * 0.44
		var head_s: float = total_h * 0.34
		var w: float = he.x * 1.45
		var d: float = he.z * 1.75
		leg_l.scale = Vector3(w * 0.26, leg_h, w * 0.26)
		leg_r.scale = Vector3(w * 0.26, leg_h, w * 0.26)
		leg_l.position = Vector3(-w * 0.26, leg_h * 0.5, 0.0)
		leg_r.position = Vector3(w * 0.26, leg_h * 0.5, 0.0)
		body_mi.scale = Vector3(w, body_h, d)
		body_mi.position = Vector3(0.0, leg_h + body_h * 0.5, 0.0)
		head_mi.scale = Vector3(head_s, head_s, head_s)
		head_mi.position = Vector3(0.0, leg_h + body_h * 0.75, d * 0.55)

	leg_l.rotation = Vector3.ZERO
	leg_r.rotation = Vector3.ZERO
	s.flashing = false
	_apply_rig_materials(s, false)


func _apply_rig_materials(s: Dictionary, flashing: bool) -> void:
	var kind: int = int(s.kind)
	var body_mi: MeshInstance3D = s.body_mesh as MeshInstance3D
	var head_mi: MeshInstance3D = s.head_mesh as MeshInstance3D
	var leg_l: MeshInstance3D = s.leg_l as MeshInstance3D
	var leg_r: MeshInstance3D = s.leg_r as MeshInstance3D
	if flashing:
		body_mi.material_override = _flash_mat
		head_mi.material_override = _flash_mat
		leg_l.material_override = _flash_mat
		leg_r.material_override = _flash_mat
	else:
		var bmat: Material = _body_mats.get(kind) as Material
		var amat: Material = _accent_mats.get(kind) as Material
		body_mi.material_override = bmat
		head_mi.material_override = amat
		leg_l.material_override = bmat
		leg_r.material_override = bmat


func _sync_slot_visual(s: Dictionary) -> void:
	var rig: Node3D = s.rig as Node3D
	if rig == null:
		return
	_set_rig_world_pos(rig, s.pos as Vector3)
	rig.rotation = Vector3(0.0, float(s.yaw), 0.0)
	rig.visible = true

	var want_flash: bool = float(s.flash_t) > 0.0
	if want_flash != bool(s.flashing):
		s.flashing = want_flash
		_apply_rig_materials(s, want_flash)

	var leg_l: MeshInstance3D = s.leg_l as MeshInstance3D
	var leg_r: MeshInstance3D = s.leg_r as MeshInstance3D
	var swing: float = sin(float(s.walk_phase)) * 0.55 if float(s.walk_phase) > 0.0 else 0.0
	leg_l.rotation.x = swing
	leg_r.rotation.x = -swing


func _deactivate_slot(s: Dictionary) -> void:
	s.active = false
	s.id = 0
	s.kind = 0
	s.pos = Vector3.ZERO
	s.vel = Vector3.ZERO
	s.hp = 0.0
	s.max_hp = 0.0
	s.state = STATE_IDLE
	s.yaw = 0.0
	s.flash_t = 0.0
	s.kb_t = 0.0
	s.flashing = false
	s.grounded = false
	s.attack_cd = 0.0
	s.state_timer = 0.0
	s.flee_timer = 0.0
	s.wander_dir = Vector2.ZERO
	s.flee_dir = Vector2.ZERO
	s.walk_phase = 0.0
	var rig: Node3D = s.rig as Node3D
	if rig != null:
		rig.visible = false


func _find_free_slot() -> int:
	for i in range(_slots.size()):
		if not bool(_slots[i].active):
			return i
	return -1


func _find_slot_by_id(mob_id: int) -> int:
	if mob_id <= 0:
		return -1
	for i in range(_slots.size()):
		if bool(_slots[i].active) and int(_slots[i].id) == mob_id:
			return i
	return -1


func spawn_mob(kind: int, pos: Vector3) -> int:
	_ensure_initialized()
	if not _MobReg.is_valid_kind(kind) or not _is_finite_vec3(pos):
		return -1
	var idx: int = _find_free_slot()
	if idx < 0:
		return -1

	var spec: Dictionary = _spec_cache[kind]
	var mob_id: int = _next_mob_id
	_next_mob_id += 1

	var s: Dictionary = _slots[idx]
	s.active = true
	s.id = mob_id
	s.kind = kind
	s.pos = pos
	s.vel = Vector3.ZERO
	s.hp = float(spec.hp)
	s.max_hp = float(spec.hp)
	s.state = STATE_IDLE
	s.yaw = _rng.randf_range(0.0, TAU)
	s.flash_t = 0.0
	s.kb_t = 0.0
	s.flashing = false
	s.grounded = false
	s.attack_cd = 0.0
	s.state_timer = _rng.randf_range(1.5, 3.2)
	s.flee_timer = 0.0
	s.wander_dir = Vector2.ZERO
	s.flee_dir = Vector2.ZERO
	s.walk_phase = 0.0

	_configure_rig_for_kind(s, kind)
	_sync_slot_visual(s)
	return mob_id


func _generate_drops(spec: Dictionary) -> Array:
	var drops: Array = []
	for entry in spec.drops:
		var cnt: int = _rng.randi_range(int(entry.min), int(entry.max))
		if cnt > 0:
			drops.append({"item_id": int(entry.item_id), "count": cnt})
	return drops


func _kill_slot(s: Dictionary) -> Array:
	var kind: int = int(s.kind)
	var pos: Vector3 = s.pos as Vector3
	var spec: Dictionary = _spec_cache[kind]
	var drops: Array = _generate_drops(spec)
	_deactivate_slot(s)
	mob_died.emit(kind, pos, drops)
	return drops


func damage_mob(mob_id: int, amount: float, knockback_dir: Vector3) -> Dictionary:
	_ensure_initialized()
	var idx: int = _find_slot_by_id(mob_id)
	if idx < 0:
		return {"ok": false, "killed": false, "hp_left": 0.0, "pos": Vector3.ZERO, "drops": []}

	var s: Dictionary = _slots[idx]
	var dmg: float = maxf(0.0, amount) if _is_finite_num(amount) else 0.0
	var kind: int = int(s.kind)
	var spec: Dictionary = _spec_cache[kind]
	var pos: Vector3 = s.pos as Vector3

	var horiz := Vector2(knockback_dir.x, knockback_dir.z)
	if horiz.length_squared() > 0.0001:
		horiz = horiz.normalized()
	else:
		var a: float = _rng.randf_range(0.0, TAU)
		horiz = Vector2(sin(a), cos(a))

	var v: Vector3 = s.vel as Vector3
	v.x += horiz.x * _KNOCKBACK_HORIZ
	v.z += horiz.y * _KNOCKBACK_HORIZ
	v.y = maxf(v.y, _KNOCKBACK_UP)
	s.vel = v
	s.grounded = false
	s.flash_t = HIT_FLASH_SEC
	s.kb_t = HIT_FLASH_SEC

	if not bool(spec.hostile):
		s.state = STATE_FLEE
		s.flee_timer = _FLEE_DURATION
		s.flee_dir = horiz

	var new_hp: float = float(s.hp) - dmg
	if new_hp <= 0.0:
		var drops: Array = _kill_slot(s)
		return {"ok": true, "killed": true, "hp_left": 0.0, "pos": pos, "drops": drops}

	s.hp = new_hp
	_sync_slot_visual(s)
	return {"ok": true, "killed": false, "hp_left": new_hp, "pos": pos, "drops": []}


func raycast_mob(origin: Vector3, dir: Vector3, max_dist: float) -> Dictionary:
	_ensure_initialized()
	if max_dist <= 0.0 or dir.length_squared() < 0.000001:
		return {"hit": false}
	var d: Vector3 = dir.normalized()
	var best_t: float = max_dist
	var best_idx: int = -1

	for i in range(_slots.size()):
		var s: Dictionary = _slots[i]
		if not bool(s.active):
			continue
		var spec: Dictionary = _spec_cache[int(s.kind)]
		var he: Vector3 = spec.half_extents as Vector3
		var p: Vector3 = s.pos as Vector3
		var bmin := Vector3(p.x - he.x, p.y, p.z - he.z)
		var bmax := Vector3(p.x + he.x, p.y + he.y * 2.0, p.z + he.z)

		var t_min: float = 0.0
		var t_max: float = best_t
		var hit_ok: bool = true

		# X slab
		if absf(d.x) < 0.000001:
			if origin.x < bmin.x or origin.x > bmax.x:
				hit_ok = false
		else:
			var inv_x: float = 1.0 / d.x
			var t1: float = (bmin.x - origin.x) * inv_x
			var t2: float = (bmax.x - origin.x) * inv_x
			if t1 > t2:
				var tmp: float = t1
				t1 = t2
				t2 = tmp
			t_min = maxf(t_min, t1)
			t_max = minf(t_max, t2)
			if t_min > t_max:
				hit_ok = false

		# Y slab
		if hit_ok:
			if absf(d.y) < 0.000001:
				if origin.y < bmin.y or origin.y > bmax.y:
					hit_ok = false
			else:
				var inv_y: float = 1.0 / d.y
				var ty1: float = (bmin.y - origin.y) * inv_y
				var ty2: float = (bmax.y - origin.y) * inv_y
				if ty1 > ty2:
					var tmp_y: float = ty1
					ty1 = ty2
					ty2 = tmp_y
				t_min = maxf(t_min, ty1)
				t_max = minf(t_max, ty2)
				if t_min > t_max:
					hit_ok = false

		# Z slab
		if hit_ok:
			if absf(d.z) < 0.000001:
				if origin.z < bmin.z or origin.z > bmax.z:
					hit_ok = false
			else:
				var inv_z: float = 1.0 / d.z
				var tz1: float = (bmin.z - origin.z) * inv_z
				var tz2: float = (bmax.z - origin.z) * inv_z
				if tz1 > tz2:
					var tmp_z: float = tz1
					tz1 = tz2
					tz2 = tmp_z
				t_min = maxf(t_min, tz1)
				t_max = minf(t_max, tz2)
				if t_min > t_max:
					hit_ok = false

		if hit_ok and t_min >= 0.0 and t_min <= best_t:
			best_t = t_min
			best_idx = i

	if best_idx < 0:
		return {"hit": false}

	var hit_slot: Dictionary = _slots[best_idx]
	return {
		"hit": true,
		"mob_id": int(hit_slot.id),
		"kind": int(hit_slot.kind),
		"dist": best_t,
		"pos": origin + d * best_t,
	}


func _has_roof_above(pos: Vector3, he: Vector3) -> bool:
	var wx: int = floori(pos.x)
	var wz: int = floori(pos.z)
	var start_y: int = floori(pos.y + he.y * 2.0)
	var end_y: int = mini(floori(pos.y) + _ROOF_SCAN_HEIGHT, _Math.CHUNK_H - 1)
	if start_y > end_y:
		return false
	for y in range(start_y, end_y + 1):
		if _is_solid_at(Vector3i(wx, y, wz)):
			return true
	return false


func _aabb_collides_solid(pos: Vector3, he: Vector3) -> bool:
	var min_x: int = floori(pos.x - he.x + _AABB_EPS)
	var max_x: int = floori(pos.x + he.x - _AABB_EPS)
	var min_y: int = floori(pos.y + _AABB_EPS)
	var max_y: int = floori(pos.y + he.y * 2.0 - _AABB_EPS)
	var min_z: int = floori(pos.z - he.z + _AABB_EPS)
	var max_z: int = floori(pos.z + he.z - _AABB_EPS)
	for by in range(min_y, max_y + 1):
		for bz in range(min_z, max_z + 1):
			for bx in range(min_x, max_x + 1):
				if _is_solid_for_mob(Vector3i(bx, by, bz)):
					return true
	if pos.y - float(min_y) < 0.5 and chunk_manager != null and chunk_manager.has_method("get_block_world"):
		for bz in range(min_z, max_z + 1):
			for bx in range(min_x, max_x + 1):
				if int(chunk_manager.get_block_world(Vector3i(bx, min_y - 1, bz))) == _Blocks.PAGAR_KAYU:
					return true
	return false


func _find_highest_solid_top_y(pos: Vector3, he: Vector3, y_from: int, y_to: int) -> float:
	var min_x: int = floori(pos.x - he.x + _AABB_EPS)
	var max_x: int = floori(pos.x + he.x - _AABB_EPS)
	var min_z: int = floori(pos.z - he.z + _AABB_EPS)
	var max_z: int = floori(pos.z + he.z - _AABB_EPS)
	var has_gw: bool = chunk_manager != null and chunk_manager.has_method("get_block_world")
	var found: bool = false
	var best_top: float = float(y_from + 1)
	for by in range(y_to, y_from - 1, -1):
		for bz in range(min_z, max_z + 1):
			for bx in range(min_x, max_x + 1):
				var cell := Vector3i(bx, by, bz)
				if _is_solid_for_mob(cell):
					var bid: int = _get_block_at(cell)
					var top_y: float = float(by) + 1.5 if bid == _Blocks.PAGAR_KAYU else float(by + 1)
					best_top = top_y if not found else maxf(best_top, top_y)
					found = true
				if has_gw and int(chunk_manager.get_block_world(Vector3i(bx, by - 1, bz))) == _Blocks.PAGAR_KAYU:
					var fence_top: float = float(by) + 0.5
					best_top = fence_top if not found else maxf(best_top, fence_top)
					found = true
	return best_top


func step_simulation(delta: float, player_pos: Vector3, is_night: bool, is_creative: bool) -> void:
	_ensure_initialized()
	if delta <= 0.0:
		return
	var remaining: float = minf(delta, _MAX_SIM_STEP)
	while remaining > 0.00001:
		var dt: float = minf(remaining, _MAX_SUBSTEP)
		remaining -= dt
		_step_substep(dt, player_pos, is_night, is_creative)

	for s in _slots:
		if bool(s.active):
			_sync_slot_visual(s)


func _step_substep(dt: float, player_pos: Vector3, is_night: bool, is_creative: bool) -> void:
	for s in _slots:
		if not bool(s.active):
			continue
		var p: Vector3 = s.pos as Vector3

		# Always recycle pool slots beyond DESPAWN_DIST even if the mob's chunk is unloaded.
		if p.distance_to(player_pos) > DESPAWN_DIST:
			_deactivate_slot(s)
			continue

		# Suspend gravity and AI while within range in an unloaded chunk so mobs never fall into void.
		if not _is_chunk_loaded_at(p):
			continue

		var kind: int = int(s.kind)
		var spec: Dictionary = _spec_cache[kind]
		var he: Vector3 = spec.half_extents as Vector3

		if float(s.flash_t) > 0.0:
			s.flash_t = maxf(0.0, float(s.flash_t) - dt)
		if float(s.kb_t) > 0.0:
			s.kb_t = maxf(0.0, float(s.kb_t) - dt)
		if float(s.attack_cd) > 0.0:
			s.attack_cd = maxf(0.0, float(s.attack_cd) - dt)

		# Daylight burn with solid-block roof check (leaves & stone both count as solid shade).
		if bool(spec.burns_in_daylight) and not bool(spec.fire_immune) and not is_night:
			if not _has_roof_above(p, he):
				s.hp = float(s.hp) - DAYLIGHT_BURN_DPS * dt
				s.flash_t = maxf(float(s.flash_t), 0.12)
				if float(s.hp) <= 0.0:
					_kill_slot(s)
					continue

		# AI state machine.
		var desired_dir := Vector2.ZERO
		var desired_speed: float = 0.0
		var to_player: Vector3 = player_pos - p
		var horiz_to_player := Vector2(to_player.x, to_player.z)
		var horiz_dist: float = horiz_to_player.length()
		var dist_3d: float = to_player.length()

		if bool(spec.hostile):
			var aggro_r: float = float(spec.aggro_range)
			var atk_r: float = float(spec.attack_range)
			if not is_creative and dist_3d <= aggro_r:
				if dist_3d <= atk_r:
					s.state = STATE_ATTACK
					if horiz_dist > 0.001:
						s.yaw = atan2(horiz_to_player.x, horiz_to_player.y)
					if float(s.attack_cd) <= 0.0:
						s.attack_cd = ATTACK_COOLDOWN
						var kb_dir: Vector2 = horiz_to_player.normalized() if horiz_dist > 0.001 else Vector2(sin(float(s.yaw)), cos(float(s.yaw)))
						var kb := Vector3(kb_dir.x * _PLAYER_KNOCKBACK_HORIZ, _PLAYER_KNOCKBACK_UP, kb_dir.y * _PLAYER_KNOCKBACK_HORIZ)
						mob_attacked_player.emit(kind, float(spec.damage), kb)
				else:
					s.state = STATE_CHASE
					if horiz_dist > 0.001:
						desired_dir = horiz_to_player / horiz_dist
						desired_speed = float(spec.speed)
			else:
				var w_pair: Vector3 = _step_idle_wander(s, dt, float(spec.speed) * 0.65)
				desired_dir = Vector2(w_pair.x, w_pair.y)
				desired_speed = w_pair.z
		else:
			if int(s.state) == STATE_FLEE and float(s.flee_timer) > 0.0:
				s.flee_timer = maxf(0.0, float(s.flee_timer) - dt)
				var fdir: Vector2 = s.flee_dir as Vector2
				if fdir.length_squared() < 0.001:
					fdir = (-horiz_to_player / horiz_dist) if horiz_dist > 0.001 else Vector2(sin(float(s.yaw)), cos(float(s.yaw)))
					s.flee_dir = fdir
				desired_dir = fdir
				desired_speed = float(spec.flee_speed)
				if float(s.flee_timer) <= 0.0:
					s.state = STATE_IDLE
					s.state_timer = _rng.randf_range(1.2, 2.8)
			else:
				var w_pair: Vector3 = _step_idle_wander(s, dt, float(spec.speed) * 0.65)
				desired_dir = Vector2(w_pair.x, w_pair.y)
				desired_speed = w_pair.z

		# Velocity integration.
		var v: Vector3 = s.vel as Vector3
		var target_vx: float = desired_dir.x * desired_speed
		var target_vz: float = desired_dir.y * desired_speed
		if float(s.kb_t) > 0.0:
			var damp: float = maxf(0.0, 1.0 - 3.5 * dt)
			v.x *= damp
			v.z *= damp
		else:
			var accel: float = (28.0 if bool(s.grounded) else 12.0) * dt
			v.x = move_toward(v.x, target_vx, accel)
			v.z = move_toward(v.z, target_vz, accel)

		v.y = maxf(v.y - GRAVITY * dt, -28.0)

		if desired_speed > 0.05 and desired_dir.length_squared() > 0.001:
			s.yaw = atan2(desired_dir.x, desired_dir.y)

		var horiz_speed: float = Vector2(v.x, v.z).length()
		if horiz_speed > 0.25:
			s.walk_phase = fposmod(float(s.walk_phase) + horiz_speed * 2.8 * dt, TAU)
		else:
			s.walk_phase = 0.0

		# Kinematic voxel AABB resolution: Y first, then X and Z with 1-block auto-step.
		var next_y := Vector3(p.x, p.y + v.y * dt, p.z)
		if _aabb_collides_solid(next_y, he):
			if v.y < 0.0:
				p.y = _find_highest_solid_top_y(p, he, floori(next_y.y + _AABB_EPS), floori(p.y + _AABB_EPS))
				s.grounded = true
			elif v.y > 0.0:
				var ceil_y: int = floori(next_y.y + he.y * 2.0 - _AABB_EPS)
				p.y = float(ceil_y) - he.y * 2.0
			v.y = 0.0
		else:
			p.y = next_y.y
			s.grounded = v.y <= 0.0 and _aabb_collides_solid(Vector3(p.x, p.y - 0.03, p.z), he)

		var next_x := Vector3(p.x + v.x * dt, p.y, p.z)
		if not _aabb_collides_solid(next_x, he):
			p.x = next_x.x
		elif bool(s.grounded):
			var step_x := Vector3(next_x.x, float(floori(p.y + 0.01) + 1), p.z)
			if not _aabb_collides_solid(step_x, he) and not _aabb_collides_solid(Vector3(p.x, step_x.y, p.z), he):
				p = step_x
			else:
				v.x = 0.0
				if int(s.state) == STATE_WANDER:
					var wd: Vector2 = s.wander_dir as Vector2
					s.wander_dir = Vector2(-wd.x, wd.y)
		else:
			v.x = 0.0

		var next_z := Vector3(p.x, p.y, p.z + v.z * dt)
		if not _aabb_collides_solid(next_z, he):
			p.z = next_z.z
		elif bool(s.grounded):
			var step_z := Vector3(p.x, float(floori(p.y + 0.01) + 1), next_z.z)
			if not _aabb_collides_solid(step_z, he) and not _aabb_collides_solid(Vector3(p.x, step_z.y, p.z), he):
				p = step_z
			else:
				v.z = 0.0
				if int(s.state) == STATE_WANDER:
					var wd2: Vector2 = s.wander_dir as Vector2
					s.wander_dir = Vector2(wd2.x, -wd2.y)
		else:
			v.z = 0.0

		if p.y < -16.0:
			_deactivate_slot(s)
			continue

		s.pos = p
		s.vel = v

	if auto_spawn_enabled and chunk_manager != null:
		_spawn_timer += dt
		if _spawn_timer >= _AUTO_SPAWN_INTERVAL:
			_spawn_timer = 0.0
			_try_auto_spawn(player_pos, is_night)


func _step_idle_wander(s: Dictionary, dt: float, wander_speed: float) -> Vector3:
	# Returns Vector3(dir_x, dir_z, speed) with zero heap allocation.
	if int(s.state) != STATE_IDLE and int(s.state) != STATE_WANDER:
		s.state = STATE_IDLE
		s.state_timer = _rng.randf_range(1.2, 2.6)
		s.wander_dir = Vector2.ZERO
	s.state_timer = float(s.state_timer) - dt
	if float(s.state_timer) <= 0.0:
		if int(s.state) == STATE_IDLE:
			s.state = STATE_WANDER
			var a: float = _rng.randf_range(0.0, TAU)
			s.wander_dir = Vector2(sin(a), cos(a))
			s.state_timer = _rng.randf_range(1.8, 3.8)
		else:
			s.state = STATE_IDLE
			s.wander_dir = Vector2.ZERO
			s.state_timer = _rng.randf_range(1.5, 3.2)
	if int(s.state) == STATE_WANDER:
		var wd: Vector2 = s.wander_dir as Vector2
		return Vector3(wd.x, wd.y, wander_speed)
	return Vector3.ZERO


func _try_auto_spawn(player_pos: Vector3, is_night: bool) -> void:
	var passive_count: int = 0
	var hostile_count: int = 0
	for s in _slots:
		if not bool(s.active):
			continue
		var spec: Dictionary = _spec_cache[int(s.kind)]
		if bool(spec.hostile):
			hostile_count += 1
		else:
			passive_count += 1

	if passive_count + hostile_count >= MAX_MOBS:
		return

	var want_hostile: bool = false
	if is_night and hostile_count < MAX_HOSTILE:
		want_hostile = (passive_count >= MAX_PASSIVE) or (_rng.randf() < 0.72)
	elif passive_count < MAX_PASSIVE:
		want_hostile = false
	else:
		return

	for _attempt in range(6):
		var angle: float = _rng.randf_range(0.0, TAU)
		var dist: float = _rng.randf_range(SPAWN_MIN_DIST, SPAWN_MAX_DIST)
		var wx: int = floori(player_pos.x + cos(angle) * dist)
		var wz: int = floori(player_pos.z + sin(angle) * dist)
		var probe := Vector3(float(wx) + 0.5, player_pos.y, float(wz) + 0.5)
		if not _is_chunk_loaded_at(probe):
			continue

		var top_y: int = mini(floori(player_pos.y) + 12, _Math.CHUNK_H - 3)
		var bot_y: int = maxi(floori(player_pos.y) - 16, 1)
		var spawn_y: int = -1
		for y in range(top_y, bot_y - 1, -1):
			var ground_bid: int = _get_block_at(Vector3i(wx, y, wz))
			if not _Blocks.is_solid(ground_bid) or _Blocks.is_liquid(ground_bid):
				continue
			var above1: int = _get_block_at(Vector3i(wx, y + 1, wz))
			var above2: int = _get_block_at(Vector3i(wx, y + 2, wz))
			if not _Blocks.is_solid(above1) and not _Blocks.is_liquid(above1) and not _Blocks.is_solid(above2) and not _Blocks.is_liquid(above2):
				spawn_y = y + 1
				break

		if spawn_y < 0:
			continue

		var spawn_pos := Vector3(float(wx) + 0.5, float(spawn_y), float(wz) + 0.5)
		var biome_id: int = _get_biome_at(spawn_pos)
		var kind: int = _pick_kind_for_biome(biome_id, want_hostile)
		if kind > 0:
			spawn_mob(kind, spawn_pos)
			return


func _pick_kind_for_biome(biome_id: int, want_hostile: bool) -> int:
	var matches: Array[int] = []
	var fallback: Array[int] = []
	for kind in _MobReg.all_kinds():
		var spec: Dictionary = _spec_cache[kind]
		if bool(spec.hostile) != want_hostile:
			continue
		fallback.append(kind)
		var biomes: Array = spec.biomes
		if biome_id in biomes:
			matches.append(kind)
	if not matches.is_empty():
		return matches[_rng.randi_range(0, matches.size() - 1)]
	if not fallback.is_empty():
		return fallback[_rng.randi_range(0, fallback.size() - 1)]
	return -1


func has_hostile_near(pos: Vector3, radius: float) -> bool:
	_ensure_initialized()
	if radius < 0.0:
		return false
	var r_sq: float = radius * radius
	for s in _slots:
		if not bool(s.active):
			continue
		var spec: Dictionary = _spec_cache[int(s.kind)]
		if bool(spec.hostile) and (s.pos as Vector3).distance_squared_to(pos) <= r_sq:
			return true
	return false


func get_active_mob_count() -> int:
	_ensure_initialized()
	var total: int = 0
	for s in _slots:
		if bool(s.active):
			total += 1
	return total


func get_mob_state(mob_id: int) -> Dictionary:
	_ensure_initialized()
	var idx: int = _find_slot_by_id(mob_id)
	if idx < 0:
		return {}
	var s: Dictionary = _slots[idx]
	return {
		"id": int(s.id),
		"kind": int(s.kind),
		"pos": s.pos as Vector3,
		"vel": s.vel as Vector3,
		"hp": float(s.hp),
		"state": int(s.state),
		"yaw": float(s.yaw),
		"flash_t": float(s.flash_t),
	}


func reset_all() -> void:
	_ensure_initialized()
	for s in _slots:
		_deactivate_slot(s)
	_spawn_timer = 0.0


func to_dict() -> Array:
	_ensure_initialized()
	var out: Array = []
	for s in _slots:
		if not bool(s.active):
			continue
		var kind: int = int(s.kind)
		var hp: float = float(s.hp)
		if not _MobReg.is_valid_kind(kind) or hp <= 0.0:
			continue
		var p: Vector3 = s.pos as Vector3
		out.append({
			"kind": kind,
			"pos": [p.x, p.y, p.z],
			"hp": hp,
		})
	return out


func from_dict(data: Variant) -> void:
	_ensure_initialized()
	reset_all()
	if not (data is Array):
		return
	var entries: Array = data as Array
	for raw in entries:
		if get_active_mob_count() >= MAX_MOBS:
			break
		if not (raw is Dictionary):
			continue
		var d: Dictionary = raw
		var raw_kind: Variant = d.get("kind", 0)
		var raw_hp: Variant = d.get("hp", 0.0)
		var raw_pos: Variant = d.get("pos", null)
		if not _is_finite_num(raw_kind) or not _is_finite_num(raw_hp):
			continue
		if not (raw_pos is Array) or (raw_pos as Array).size() != 3:
			continue
		var pa: Array = raw_pos
		if not (_is_finite_num(pa[0]) and _is_finite_num(pa[1]) and _is_finite_num(pa[2])):
			continue

		var kind: int = int(raw_kind)
		var hp: float = float(raw_hp)
		if not _MobReg.is_valid_kind(kind) or hp <= 0.0:
			continue

		var pos := Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
		var mob_id: int = spawn_mob(kind, pos)
		if mob_id > 0:
			var idx: int = _find_slot_by_id(mob_id)
			if idx >= 0:
				var spec: Dictionary = _spec_cache[kind]
				_slots[idx].hp = clampf(hp, 0.01, float(spec.hp))
