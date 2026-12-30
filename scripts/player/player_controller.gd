class_name PlayerController
extends CharacterBody3D

signal lava_contact_changed(in_lava: bool)
signal respawned(msg: String)
signal footstep_triggered(surface_block_id: int)
signal landed_from_fall(fall_distance: float, damage_dealt: float)
signal camera_mode_changed(is_third_person: bool)
signal player_died(cause: String)

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Biomes := preload("res://scripts/world/biome_registry.gd")
const _Weather := preload("res://scripts/survival/weather_system.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")
const _SurvivalStats := preload("res://scripts/survival/survival_stats.gd")

const EYE_HEIGHT_STAND: float = 1.55
const EYE_HEIGHT_SNEAK: float = 1.22
const THIRD_PERSON_DIST: float = 3.4
const THIRD_PERSON_WALL_PAD: float = 0.25
const SNEAK_FOOT_MARGIN: float = 0.26
const SNEAK_SPEED_MULT: float = 0.45
const BLOCK_SPEED_MULT: float = 0.55
const KNOCKBACK_LOCK_SEC: float = 0.18

@export var walk_speed: float = 5.2
@export var sprint_speed: float = 8.2
@export var jump_velocity: float = 7.8
@export var gravity: float = 20.0
@export var mouse_sensitivity: float = 0.0022
@export var chunk_manager: Node3D
@export var survival_stats: Node
@export var inventory: Node
@export var day_night: Node
@export var weather_system: Node
@export var death_screen_enabled: bool = false

var ui_open: bool = false
var is_dead: bool = false
var is_sheltered: bool = false
var pause_handled_externally: bool = false
var is_sneaking: bool = false
var is_blocking: bool = false
var is_climbing: bool = false
var third_person: bool = false

var _pitch: float = 0.0
var _spawn_point: Vector3 = Vector3(8.5, 32.0, 8.5)
var _ready_for_physics: bool = false
var _in_lava_prev: bool = false
var _lava_bounce_cd: float = 0.0
var _env_scan_accum: float = 0.0
var _step_accum: float = 0.0
var _cached_near_campfire: bool = false
var _cached_near_lava: bool = false
var _was_airborne: bool = false
var _fall_peak_y: float = 0.0
var _knockback_timer: float = 0.0
var _eye_height: float = EYE_HEIGHT_STAND
var _avatar_root: Node3D = null
var _avatar_torso: MeshInstance3D = null
var _avatar_head: MeshInstance3D = null
var _avatar_arm_l: MeshInstance3D = null
var _avatar_arm_r: MeshInstance3D = null
var _avatar_leg_l: MeshInstance3D = null
var _avatar_leg_r: MeshInstance3D = null
var _avatar_walk_phase: float = 0.0
var _solid_check_cb: Callable
var _cam_solid_block_cb: Callable
var camera: Camera3D


static func compute_water_jump_velocity(in_water: bool, at_surface: bool, jump_pressed: bool) -> float:
	if not in_water or not jump_pressed:
		return 0.0
	return 6.2 if at_surface else 3.8


static func compute_lava_pushback(in_lava: bool) -> float:
	return 5.5 if in_lava else 0.0


static func compute_ladder_vertical_velocity(climb_up: bool, climb_down: bool, holding_sneak: bool) -> float:
	if holding_sneak:
		return 0.0
	if climb_up:
		return 3.4
	if climb_down:
		return -2.8
	return -1.6


static func _has_foot_support(x: float, y: float, z: float, is_solid_at: Callable) -> bool:
	var fy: int = floori(y - 0.12)
	for sx in [-SNEAK_FOOT_MARGIN, SNEAK_FOOT_MARGIN]:
		for sz in [-SNEAK_FOOT_MARGIN, SNEAK_FOOT_MARGIN]:
			var wpos := Vector3i(floori(x + sx), fy, floori(z + sz))
			if not bool(is_solid_at.call(wpos)):
				return false
	return true


static func _has_leading_support(
	nx: float,
	y: float,
	nz: float,
	step_dx: float,
	step_dz: float,
	is_solid_at: Callable
) -> bool:
	var fy: int = floori(y - 0.12)
	var test_x: float = nx
	if not is_zero_approx(step_dx):
		test_x += SNEAK_FOOT_MARGIN if step_dx > 0.0 else -SNEAK_FOOT_MARGIN
	var test_z: float = nz
	if not is_zero_approx(step_dz):
		test_z += SNEAK_FOOT_MARGIN if step_dz > 0.0 else -SNEAK_FOOT_MARGIN
	return bool(is_solid_at.call(Vector3i(floori(test_x), fy, floori(test_z))))


static func compute_sneak_clamped_motion(
	pos: Vector3,
	desired_dx: float,
	desired_dz: float,
	is_solid_at: Callable
) -> Vector2:
	var dx: float = desired_dx
	var dz: float = desired_dz
	var allow_overhang_step: bool = not _has_foot_support(pos.x, pos.y, pos.z, is_solid_at)

	if not is_zero_approx(dx):
		var x_ok: bool = _has_foot_support(pos.x + dx, pos.y, pos.z, is_solid_at) or (
			allow_overhang_step and _has_leading_support(pos.x + dx, pos.y, pos.z, dx, 0.0, is_solid_at)
		)
		if not x_ok:
			dx = 0.0

	if not is_zero_approx(dz):
		var z_ok: bool = _has_foot_support(pos.x, pos.y, pos.z + dz, is_solid_at) or (
			allow_overhang_step and _has_leading_support(pos.x, pos.y, pos.z + dz, 0.0, dz, is_solid_at)
		)
		if not z_ok:
			dz = 0.0

	if not is_zero_approx(dx) and not is_zero_approx(dz):
		var diag_ok: bool = _has_foot_support(pos.x + dx, pos.y, pos.z + dz, is_solid_at) or (
			allow_overhang_step and _has_leading_support(pos.x + dx, pos.y, pos.z + dz, dx, dz, is_solid_at)
		)
		if not diag_ok:
			dx = 0.0
			dz = 0.0

	return Vector2(dx, dz)


func _ready() -> void:
	camera = get_node_or_null("Camera3D") as Camera3D
	_solid_check_cb = Callable(self, "_is_solid_world_block")
	_cam_solid_block_cb = Callable(self, "_get_solid_block_for_camera")
	floor_snap_length = 0.2
	floor_max_angle = deg_to_rad(46.0)
	_fall_peak_y = position.y
	if survival_stats != null and survival_stats.has_signal("player_fainted") and not survival_stats.player_fainted.is_connected(_on_player_fainted):
		survival_stats.player_fainted.connect(_on_player_fainted)
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _get_camera() -> Camera3D:
	if camera == null:
		camera = get_node_or_null("Camera3D") as Camera3D
	return camera


func _get_held_viewmodel() -> Node3D:
	var cam: Camera3D = _get_camera()
	if cam == null:
		return null
	return cam.get_node_or_null("HeldItemViewmodel") as Node3D


func _is_solid_world_block(wpos: Vector3i) -> bool:
	if chunk_manager == null or not chunk_manager.has_method("get_block_world"):
		return false
	return _Blocks.is_solid(int(chunk_manager.get_block_world(wpos)))


func _get_solid_block_for_camera(wpos: Vector3i) -> int:
	if chunk_manager == null or not chunk_manager.has_method("get_block_world"):
		return _Blocks.UDARA
	var bid: int = int(chunk_manager.get_block_world(wpos))
	return bid if _Blocks.is_solid(bid) else _Blocks.UDARA


func _ensure_avatar_built() -> void:
	if _avatar_root != null:
		return
	_avatar_root = Node3D.new()
	_avatar_root.name = "ThirdPersonAvatar"
	_avatar_root.visible = third_person

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.76, 0.56, 0.40)
	skin_mat.roughness = 0.88

	var tunic_mat := StandardMaterial3D.new()
	tunic_mat.albedo_color = Color(0.56, 0.34, 0.18)
	tunic_mat.roughness = 0.90

	var trouser_mat := StandardMaterial3D.new()
	trouser_mat.albedo_color = Color(0.24, 0.22, 0.20)
	trouser_mat.roughness = 0.92

	_avatar_head = _make_avatar_part("Head", Vector3(0.42, 0.42, 0.42), Vector3(0.0, 1.48, 0.0), skin_mat)
	_avatar_torso = _make_avatar_part("Torso", Vector3(0.48, 0.62, 0.26), Vector3(0.0, 0.96, 0.0), tunic_mat)
	_avatar_arm_l = _make_avatar_part("ArmL", Vector3(0.18, 0.56, 0.18), Vector3(-0.34, 0.96, 0.0), skin_mat)
	_avatar_arm_r = _make_avatar_part("ArmR", Vector3(0.18, 0.56, 0.18), Vector3(0.34, 0.96, 0.0), skin_mat)
	_avatar_leg_l = _make_avatar_part("LegL", Vector3(0.20, 0.64, 0.20), Vector3(-0.12, 0.32, 0.0), trouser_mat)
	_avatar_leg_r = _make_avatar_part("LegR", Vector3(0.20, 0.64, 0.20), Vector3(0.12, 0.32, 0.0), trouser_mat)

	_avatar_root.add_child(_avatar_head)
	_avatar_root.add_child(_avatar_torso)
	_avatar_root.add_child(_avatar_arm_l)
	_avatar_root.add_child(_avatar_arm_r)
	_avatar_root.add_child(_avatar_leg_l)
	_avatar_root.add_child(_avatar_leg_r)
	add_child(_avatar_root)


static func _make_avatar_part(part_name: String, size: Vector3, offset: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = offset
	return mi


func _update_camera_transform(delta: float = 0.0) -> void:
	var cam: Camera3D = _get_camera()
	if cam == null:
		return
	var target_eye: float = EYE_HEIGHT_SNEAK if is_sneaking else EYE_HEIGHT_STAND
	if delta > 0.0:
		_eye_height = lerpf(_eye_height, target_eye, clampf(delta * 14.0, 0.0, 1.0))
	else:
		_eye_height = target_eye

	if not third_person:
		cam.position = Vector3(0.0, _eye_height, 0.0)
		return

	var pivot_local := Vector3(0.0, _eye_height, 0.0)
	var local_back := Vector3(0.0, -sin(_pitch), cos(_pitch)).normalized()
	var pull_dist: float = THIRD_PERSON_DIST

	if chunk_manager != null and chunk_manager.has_method("get_block_world"):
		if not _cam_solid_block_cb.is_valid():
			_cam_solid_block_cb = Callable(self, "_get_solid_block_for_camera")
		var xform: Transform3D = global_transform if is_inside_tree() else transform
		var pivot_world: Vector3 = xform * pivot_local
		var world_back: Vector3 = (xform.basis * local_back).normalized()
		var hit: Dictionary = _Math.raycast_dda(
			pivot_world,
			world_back,
			THIRD_PERSON_DIST + THIRD_PERSON_WALL_PAD,
			_cam_solid_block_cb,
			false
		)
		if bool(hit.get("hit", false)):
			var bpos: Vector3i = hit.get("block", Vector3i.ZERO)
			var bmin := Vector3(bpos)
			var bmax := bmin + Vector3.ONE
			var t_enter: float = 0.0
			if absf(world_back.x) > 0.00001:
				t_enter = maxf(t_enter, ((bmin.x if world_back.x > 0.0 else bmax.x) - pivot_world.x) / world_back.x)
			if absf(world_back.y) > 0.00001:
				t_enter = maxf(t_enter, ((bmin.y if world_back.y > 0.0 else bmax.y) - pivot_world.y) / world_back.y)
			if absf(world_back.z) > 0.00001:
				t_enter = maxf(t_enter, ((bmin.z if world_back.z > 0.0 else bmax.z) - pivot_world.z) / world_back.z)
			pull_dist = clampf(t_enter - THIRD_PERSON_WALL_PAD, 0.0, THIRD_PERSON_DIST)

	cam.position = pivot_local + local_back * pull_dist


func _update_avatar_pose(delta: float, horiz_speed: float) -> void:
	if _avatar_root == null or not _avatar_root.visible:
		return
	_avatar_root.position.y = -0.18 if is_sneaking else 0.0
	if _avatar_torso != null:
		_avatar_torso.rotation.x = -0.22 if is_sneaking else 0.0
	if _avatar_head != null:
		_avatar_head.rotation.x = clampf(_pitch * 0.7, -0.75, 0.75)
	if horiz_speed > 0.2:
		_avatar_walk_phase += delta * clampf(horiz_speed * 2.2, 4.0, 14.0)
	else:
		_avatar_walk_phase = move_toward(_avatar_walk_phase, 0.0, delta * 8.0)
	var swing: float = sin(_avatar_walk_phase) * (0.55 if horiz_speed > 0.2 else 0.0)
	if _avatar_leg_l != null:
		_avatar_leg_l.rotation.x = swing
	if _avatar_leg_r != null:
		_avatar_leg_r.rotation.x = -swing
	if _avatar_arm_l != null:
		_avatar_arm_l.rotation.x = -swing * 0.8
	if _avatar_arm_r != null:
		_avatar_arm_r.rotation.x = swing * 0.8


func toggle_third_person() -> void:
	third_person = not third_person
	_ensure_avatar_built()
	if _avatar_root != null:
		_avatar_root.visible = third_person
	var vm: Node3D = _get_held_viewmodel()
	if vm != null:
		vm.visible = not third_person
	var cam: Camera3D = _get_camera()
	if cam != null:
		cam.rotation.x = _pitch
	_update_camera_transform(0.0)
	camera_mode_changed.emit(third_person)


func apply_knockback(impulse: Vector3) -> void:
	velocity.x += impulse.x
	velocity.z += impulse.z
	velocity.y = maxf(velocity.y, impulse.y)
	_knockback_timer = maxf(_knockback_timer, KNOCKBACK_LOCK_SEC)


func update_fall_tracking(
	pos_y: float,
	on_floor: bool,
	in_water: bool,
	in_lava: bool,
	is_creative: bool,
	on_ladder: bool = false
) -> Dictionary:
	if in_water or in_lava or is_creative or on_ladder:
		_was_airborne = false
		_fall_peak_y = pos_y
		return {"landed": false, "distance": 0.0, "damage": 0.0}

	if not on_floor:
		if not _was_airborne:
			_was_airborne = true
			_fall_peak_y = pos_y
		else:
			_fall_peak_y = maxf(_fall_peak_y, pos_y)
		return {"landed": false, "distance": 0.0, "damage": 0.0}

	if _was_airborne:
		var dist: float = maxf(0.0, _fall_peak_y - pos_y)
		_was_airborne = false
		_fall_peak_y = pos_y
		var armor_mult: float = 1.0
		if inventory != null and inventory.has_method("get_equipment_modifiers"):
			var mods: Dictionary = inventory.get_equipment_modifiers()
			armor_mult = float(mods.get("combat_dmg_mult", 1.0))
		var raw_dmg: float = _SurvivalStats.compute_fall_damage(dist, armor_mult)
		var dealt: float = 0.0
		if raw_dmg > 0.0 and survival_stats != null and survival_stats.has_method("apply_damage"):
			dealt = float(survival_stats.apply_damage(raw_dmg, "Terjatuh dari ketinggian", true, false))
		landed_from_fall.emit(dist, dealt)
		return {"landed": true, "distance": dist, "damage": dealt}

	_fall_peak_y = pos_y
	return {"landed": false, "distance": 0.0, "damage": 0.0}


func reset_env_cache() -> void:
	_env_scan_accum = 0.25
	_cached_near_lava = false
	_cached_near_campfire = false
	_in_lava_prev = false
	_lava_bounce_cd = 0.0
	is_sheltered = false
	_step_accum = 0.0
	_was_airborne = false
	_fall_peak_y = position.y
	_knockback_timer = 0.0
	is_sneaking = false
	is_blocking = false
	is_climbing = false
	_eye_height = EYE_HEIGHT_STAND


func spawn_in_world() -> void:
	if chunk_manager != null and chunk_manager.has_method("initialize_spawn"):
		_spawn_point = chunk_manager.initialize_spawn()
		position = _spawn_point
		velocity = Vector3.ZERO
		is_dead = false
		rotation.y = 0.0
		_pitch = 0.0
		reset_env_cache()
		var cam: Camera3D = _get_camera()
		if cam != null:
			cam.rotation.x = 0.0
		_update_camera_transform(0.0)
		chunk_manager.viewer = self
		_ready_for_physics = true


func _on_player_fainted() -> void:
	if death_screen_enabled:
		is_dead = true
		ui_open = true
		velocity = Vector3.ZERO
		if DisplayServer.get_name() != "headless":
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		var cause: String = "Kamu tumbang!"
		if survival_stats != null and "last_death_cause" in survival_stats:
			var raw_cause: String = str(survival_stats.last_death_cause)
			if not raw_cause.is_empty():
				cause = raw_cause
		player_died.emit(cause)
		return
	var target: Vector3 = _spawn_point
	if chunk_manager != null and chunk_manager.has_method("get_respawn_position"):
		target = chunk_manager.get_respawn_position(_spawn_point)
	if chunk_manager != null and chunk_manager.has_method("ensure_chunk_collision_at"):
		chunk_manager.ensure_chunk_collision_at(target)
	position = target
	velocity = Vector3.ZERO
	reset_env_cache()
	if survival_stats != null and survival_stats.has_method("reset_after_respawn"):
		survival_stats.reset_after_respawn()
	var at_camp: bool = target.distance_to(_spawn_point) > 1.5
	respawned.emit("Kamu pingsan! Bangun di %s (tas aman)" % ("Api Unggun" if at_camp else "Titik Awal"))


func confirm_respawn(drop_inventory: bool = false) -> Array[Dictionary]:
	var dropped: Array[Dictionary] = []
	if drop_inventory and inventory != null and inventory.has_method("dump_all_items"):
		dropped = inventory.dump_all_items()
	var target: Vector3 = _spawn_point
	if chunk_manager != null and chunk_manager.has_method("get_respawn_position"):
		target = chunk_manager.get_respawn_position(_spawn_point)
	if chunk_manager != null and chunk_manager.has_method("ensure_chunk_collision_at"):
		chunk_manager.ensure_chunk_collision_at(target)
	position = target
	velocity = Vector3.ZERO
	is_dead = false
	ui_open = false
	reset_env_cache()
	if survival_stats != null and survival_stats.has_method("reset_after_respawn"):
		survival_stats.reset_after_respawn()
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	var at_custom: bool = target.distance_to(_spawn_point) > 1.5
	respawned.emit("Bangun kembali di %s%s" % [
		"Titik Spawn" if at_custom else "Titik Awal",
		" (tas dijatuhkan)" if drop_inventory else " (tas aman)",
	])
	return dropped


func _unhandled_input(event: InputEvent) -> void:
	if ui_open:
		return

	if InputMap.has_action("toggle_camera") and event.is_action_pressed("toggle_camera"):
		toggle_third_person()
		return

	if event.is_action_pressed("pause"):
		if pause_handled_externally:
			return
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			get_viewport().set_input_as_handled()
			return

	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		_pitch = clampf(_pitch - event.relative.y * mouse_sensitivity, deg_to_rad(-88.0), deg_to_rad(88.0))
		var cam: Camera3D = _get_camera()
		if cam != null:
			cam.rotation.x = _pitch
		if third_person:
			_update_camera_transform(0.0)


func _is_block_at(y_offset: float, block_id: int) -> bool:
	if chunk_manager == null or not chunk_manager.has_method("get_block_world"):
		return false
	var sample_pos := Vector3i(floori(position.x), floori(position.y + y_offset), floori(position.z))
	return int(chunk_manager.get_block_world(sample_pos)) == block_id


func is_on_ladder() -> bool:
	return _is_block_at(0.25, _Blocks.TANGGA_BAMBU) or _is_block_at(1.0, _Blocks.TANGGA_BAMBU)


func _physics_process(delta: float) -> void:
	if not _ready_for_physics or is_dead:
		return

	if position.y < -15.0:
		if chunk_manager != null and chunk_manager.has_method("ensure_chunk_collision_at"):
			chunk_manager.ensure_chunk_collision_at(_spawn_point)
		position = _spawn_point
		velocity = Vector3.ZERO
		reset_env_cache()
		return

	var is_creative: bool = survival_stats != null and bool(survival_stats.creative_mode)
	var in_lava: bool = _is_block_at(0.3, _Blocks.LAVA) or _is_block_at(0.85, _Blocks.LAVA)
	if in_lava != _in_lava_prev:
		_in_lava_prev = in_lava
		lava_contact_changed.emit(in_lava)
	if _lava_bounce_cd > 0.0:
		_lava_bounce_cd = maxf(0.0, _lava_bounce_cd - delta)

	var in_water: bool = _is_block_at(0.5, _Blocks.AIR)
	is_sneaking = (not ui_open) and InputMap.has_action("sneak") and Input.is_action_pressed("sneak") and (not in_water) and (not in_lava)
	var on_ladder: bool = is_on_ladder() and (not in_lava)
	is_climbing = on_ladder
	var input_dir := Vector2.ZERO if ui_open else Input.get_vector("move_left", "move_right", "move_forward", "move_back")

	if in_lava and not is_creative:
		velocity.y = clampf(velocity.y - gravity * 0.35 * delta, -2.5, 6.5)
		if _lava_bounce_cd <= 0.0:
			velocity.y = maxf(velocity.y, compute_lava_pushback(true))
			_lava_bounce_cd = 0.35
	elif on_ladder:
		var climb_up: bool = (not ui_open) and (Input.is_action_pressed("jump") or input_dir.y < -0.1)
		var climb_down: bool = (not ui_open) and input_dir.y > 0.1
		velocity.y = compute_ladder_vertical_velocity(climb_up, climb_down, is_sneaking)
	elif in_water:
		var at_surface: bool = (not _is_block_at(1.0, _Blocks.AIR)) or is_on_wall()
		velocity.y = clampf(velocity.y - gravity * 0.25 * delta, -3.5, 6.5)
		if not ui_open:
			var swim_vy: float = compute_water_jump_velocity(true, at_surface, Input.is_action_pressed("jump"))
			if swim_vy > 0.0:
				velocity.y = swim_vy
	else:
		if not is_on_floor():
			velocity.y -= gravity * delta
		elif not ui_open and Input.is_action_pressed("jump"):
			velocity.y = jump_velocity

	var move_dir: Vector3 = (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var can_sprint_now: bool = survival_stats == null or bool(survival_stats.can_sprint())
	var is_sprinting: bool = (not ui_open) and (not is_sneaking) and (not is_blocking) and move_dir.length_squared() > 0.001 and Input.is_action_pressed("sprint") and can_sprint_now
	var speed: float = sprint_speed if is_sprinting else walk_speed
	if is_sneaking:
		speed = walk_speed * SNEAK_SPEED_MULT
	if is_blocking:
		speed = minf(speed, walk_speed * BLOCK_SPEED_MULT)
	if in_lava and not is_creative:
		speed *= 0.45
	elif in_water:
		speed *= 0.65

	if _knockback_timer > 0.0:
		_knockback_timer = maxf(0.0, _knockback_timer - delta)
		if move_dir.length_squared() > 0.001:
			velocity.x = move_toward(velocity.x, move_dir.x * speed, speed * 2.5 * delta)
			velocity.z = move_toward(velocity.z, move_dir.z * speed, speed * 2.5 * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, speed * 3.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, speed * 3.0 * delta)
	elif move_dir.length_squared() > 0.001:
		velocity.x = move_dir.x * speed
		velocity.z = move_dir.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed * 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, speed * 12.0 * delta)

	if is_sneaking and (not on_ladder) and is_on_floor() and chunk_manager != null and chunk_manager.has_method("get_block_world"):
		var desired_dx: float = velocity.x * delta
		var desired_dz: float = velocity.z * delta
		if absf(desired_dx) > 0.00001 or absf(desired_dz) > 0.00001:
			if not _solid_check_cb.is_valid():
				_solid_check_cb = Callable(self, "_is_solid_world_block")
			var clamped: Vector2 = compute_sneak_clamped_motion(position, desired_dx, desired_dz, _solid_check_cb)
			if is_zero_approx(clamped.x):
				velocity.x = 0.0
			if is_zero_approx(clamped.y):
				velocity.z = 0.0

	if is_inside_tree():
		move_and_slide()
	else:
		position += velocity * delta
	var landed_in_water: bool = in_water or _is_block_at(0.5, _Blocks.AIR) or _is_block_at(0.15, _Blocks.AIR)
	var landed_in_lava: bool = in_lava or _is_block_at(0.3, _Blocks.LAVA) or _is_block_at(0.15, _Blocks.LAVA)
	var landed_on_ladder: bool = on_ladder or is_on_ladder()
	update_fall_tracking(position.y, is_on_floor(), landed_in_water, landed_in_lava, is_creative, landed_on_ladder)
	_update_camera_transform(delta)
	_update_avatar_pose(delta, Vector2(velocity.x, velocity.z).length())

	if (is_on_floor() or in_water) and move_dir.length_squared() > 0.01:
		_step_accum += delta
		var step_interval: float = 0.29 if is_sprinting else 0.42
		if _step_accum >= step_interval:
			_step_accum = 0.0
			var surf_bid: int = _Blocks.AIR if in_water else _Blocks.RUMPUT
			if not in_water and chunk_manager != null and chunk_manager.has_method("get_block_world"):
				surf_bid = int(chunk_manager.get_block_world(Vector3i(floori(position.x), floori(position.y - 0.2), floori(position.z))))
			footstep_triggered.emit(surf_bid)
	else:
		_step_accum = 0.25

	if survival_stats != null:
		_env_scan_accum += delta
		if _env_scan_accum >= 0.25:
			_env_scan_accum = 0.0
			if chunk_manager != null:
				_cached_near_campfire = chunk_manager.is_near_campfire(position)
				_cached_near_lava = chunk_manager.is_near_lava(position)
				is_sheltered = _Weather.is_sheltered_at(position, chunk_manager.get_block_world)

		var biome_id: int = chunk_manager.get_biome_at_world(position) if chunk_manager != null else _Biomes.HUTAN_TROPIS
		var day_off: float = day_night.get_temperature_offset() if day_night != null else 0.0
		var weather_off: float = weather_system.get_temperature_offset(biome_id, is_sheltered) if weather_system != null else 0.0
		var equip_mods: Dictionary = inventory.get_equipment_modifiers() if (inventory != null and inventory.has_method("get_equipment_modifiers")) else {}
		var head_underwater: bool = _is_block_at(1.15 if is_sneaking else 1.45, _Blocks.AIR)
		survival_stats.tick(delta, {
			"biome_id": biome_id,
			"day_temp_offset": day_off,
			"weather_temp_offset": weather_off,
			"near_campfire": _cached_near_campfire,
			"near_lava": _cached_near_lava,
			"in_lava": in_lava,
			"head_underwater": head_underwater,
			"is_sprinting": is_sprinting,
			"equip_mods": equip_mods,
		})
