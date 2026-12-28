class_name PlayerController
extends CharacterBody3D

signal lava_contact_changed(in_lava: bool)
signal respawned(msg: String)
signal footstep_triggered(surface_block_id: int)

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Biomes := preload("res://scripts/world/biome_registry.gd")
const _Weather := preload("res://scripts/survival/weather_system.gd")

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

var ui_open: bool = false
var is_sheltered: bool = false
var pause_handled_externally: bool = false
var _pitch: float = 0.0
var _spawn_point: Vector3 = Vector3(8.5, 32.0, 8.5)
var _ready_for_physics: bool = false
var _in_lava_prev: bool = false
var _lava_bounce_cd: float = 0.0
var _env_scan_accum: float = 0.0
var _step_accum: float = 0.0
var _cached_near_campfire: bool = false
var _cached_near_lava: bool = false
var camera: Camera3D


static func compute_water_jump_velocity(in_water: bool, at_surface: bool, jump_pressed: bool) -> float:
	if not in_water or not jump_pressed:
		return 0.0
	return 6.2 if at_surface else 3.8


static func compute_lava_pushback(in_lava: bool) -> float:
	return 5.5 if in_lava else 0.0


func _ready() -> void:
	camera = get_node_or_null("Camera3D") as Camera3D
	floor_snap_length = 0.2
	floor_max_angle = deg_to_rad(46.0)
	if survival_stats != null and survival_stats.has_signal("player_fainted"):
		survival_stats.player_fainted.connect(_on_player_fainted)
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func reset_env_cache() -> void:
	_env_scan_accum = 0.25
	_cached_near_lava = false
	_cached_near_campfire = false
	_in_lava_prev = false
	_lava_bounce_cd = 0.0
	is_sheltered = false
	_step_accum = 0.0


func spawn_in_world() -> void:
	if chunk_manager != null and chunk_manager.has_method("initialize_spawn"):
		_spawn_point = chunk_manager.initialize_spawn()
		position = _spawn_point
		velocity = Vector3.ZERO
		rotation.y = 0.0
		_pitch = 0.0
		if camera != null:
			camera.rotation.x = 0.0
		reset_env_cache()
		chunk_manager.viewer = self
		_ready_for_physics = true


func _on_player_fainted() -> void:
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


func _unhandled_input(event: InputEvent) -> void:
	if ui_open:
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
		if camera != null:
			camera.rotation.x = _pitch


func _is_block_at(y_offset: float, block_id: int) -> bool:
	if chunk_manager == null or not chunk_manager.has_method("get_block_world"):
		return false
	var sample_pos := Vector3i(floori(position.x), floori(position.y + y_offset), floori(position.z))
	return int(chunk_manager.get_block_world(sample_pos)) == block_id


func _physics_process(delta: float) -> void:
	if not _ready_for_physics:
		return

	if position.y < -15.0:
		if chunk_manager != null and chunk_manager.has_method("ensure_chunk_collision_at"):
			chunk_manager.ensure_chunk_collision_at(_spawn_point)
		position = _spawn_point
		velocity = Vector3.ZERO
		return

	var is_creative: bool = survival_stats != null and bool(survival_stats.creative_mode)
	var in_lava: bool = _is_block_at(0.3, _Blocks.LAVA) or _is_block_at(0.85, _Blocks.LAVA)
	if in_lava != _in_lava_prev:
		_in_lava_prev = in_lava
		lava_contact_changed.emit(in_lava)
	if _lava_bounce_cd > 0.0:
		_lava_bounce_cd = maxf(0.0, _lava_bounce_cd - delta)

	var in_water: bool = _is_block_at(0.5, _Blocks.AIR)
	if in_lava and not is_creative:
		velocity.y = clampf(velocity.y - gravity * 0.35 * delta, -2.5, 6.5)
		if _lava_bounce_cd <= 0.0:
			velocity.y = maxf(velocity.y, compute_lava_pushback(true))
			_lava_bounce_cd = 0.35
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

	var input_dir := Vector2.ZERO if ui_open else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var move_dir: Vector3 = (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var can_sprint_now: bool = survival_stats == null or bool(survival_stats.can_sprint())
	var is_sprinting: bool = (not ui_open) and move_dir.length_squared() > 0.001 and Input.is_action_pressed("sprint") and can_sprint_now
	var speed: float = sprint_speed if is_sprinting else walk_speed
	if in_lava and not is_creative:
		speed *= 0.45
	elif in_water:
		speed *= 0.65

	if move_dir.length_squared() > 0.001:
		velocity.x = move_dir.x * speed
		velocity.z = move_dir.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed * 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, speed * 12.0 * delta)

	move_and_slide()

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
		survival_stats.tick(delta, {
			"biome_id": biome_id,
			"day_temp_offset": day_off,
			"weather_temp_offset": weather_off,
			"near_campfire": _cached_near_campfire,
			"near_lava": _cached_near_lava,
			"in_lava": in_lava,
			"is_sprinting": is_sprinting,
			"equip_mods": equip_mods,
		})
