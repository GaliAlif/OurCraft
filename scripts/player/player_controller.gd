class_name PlayerController
extends CharacterBody3D

signal lava_contact_changed(in_lava: bool)

const _Blocks := preload("res://scripts/core/block_registry.gd")

@export var walk_speed: float = 5.2
@export var sprint_speed: float = 8.2
@export var jump_velocity: float = 7.8
@export var gravity: float = 20.0
@export var mouse_sensitivity: float = 0.0022
@export var chunk_manager: Node3D

var ui_open: bool = false
var _pitch: float = 0.0
var _spawn_point: Vector3 = Vector3(8.5, 32.0, 8.5)
var _ready_for_physics: bool = false
var _in_lava_prev: bool = false
var _lava_bounce_cd: float = 0.0
var camera: Camera3D


static func compute_water_jump_velocity(in_water: bool, at_surface: bool, jump_pressed: bool) -> float:
	if not in_water or not jump_pressed:
		return 0.0
	# Surface exit hop (6.2 m/s) clears a 1-block shoreline/raft lip (y=23.0) from water surface (y=22.5).
	return 6.2 if at_surface else 3.8


static func compute_lava_pushback(in_lava: bool) -> float:
	return 5.5 if in_lava else 0.0


func _ready() -> void:
	camera = get_node_or_null("Camera3D") as Camera3D
	floor_snap_length = 0.2
	floor_max_angle = deg_to_rad(46.0)
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func spawn_in_world() -> void:
	if chunk_manager != null and chunk_manager.has_method("initialize_spawn"):
		_spawn_point = chunk_manager.initialize_spawn()
		position = _spawn_point
		chunk_manager.viewer = self
		_ready_for_physics = true


func _unhandled_input(event: InputEvent) -> void:
	if ui_open:
		return

	if event.is_action_pressed("pause"):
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

	var in_lava: bool = _is_block_at(0.3, _Blocks.LAVA) or _is_block_at(0.85, _Blocks.LAVA)
	if in_lava != _in_lava_prev:
		_in_lava_prev = in_lava
		lava_contact_changed.emit(in_lava)
	if _lava_bounce_cd > 0.0:
		_lava_bounce_cd = maxf(0.0, _lava_bounce_cd - delta)

	var in_water: bool = _is_block_at(0.5, _Blocks.AIR)
	if in_lava:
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
	var speed: float = sprint_speed if (not ui_open and Input.is_action_pressed("sprint")) else walk_speed
	if in_lava:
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
