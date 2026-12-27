class_name PlayerController
extends CharacterBody3D

const _Blocks := preload("res://scripts/core/block_registry.gd")

@export var walk_speed: float = 5.2
@export var sprint_speed: float = 8.2
@export var jump_velocity: float = 7.8
@export var gravity: float = 20.0
@export var mouse_sensitivity: float = 0.0022
@export var chunk_manager: Node3D

var _pitch: float = 0.0
var _spawn_point: Vector3 = Vector3(8.5, 32.0, 8.5)
var _ready_for_physics: bool = false

@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	floor_snap_length = 0.2
	floor_max_angle = deg_to_rad(46.0)
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func spawn_in_world() -> void:
	if chunk_manager != null and chunk_manager.has_method("initialize_spawn"):
		_spawn_point = chunk_manager.initialize_spawn()
		global_position = _spawn_point
		chunk_manager.viewer = self
		_ready_for_physics = true


func _unhandled_input(event: InputEvent) -> void:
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


func _is_in_water() -> bool:
	if chunk_manager == null or not chunk_manager.has_method("get_block_world"):
		return false
	var sample_pos := Vector3i(floori(global_position.x), floori(global_position.y + 0.5), floori(global_position.z))
	return int(chunk_manager.get_block_world(sample_pos)) == _Blocks.AIR


func _physics_process(delta: float) -> void:
	if not _ready_for_physics:
		return

	if global_position.y < -15.0:
		global_position = _spawn_point
		velocity = Vector3.ZERO
		return

	var in_water: bool = _is_in_water()
	if in_water:
		velocity.y = clampf(velocity.y - gravity * 0.25 * delta, -3.5, 4.2)
		if Input.is_action_pressed("jump"):
			velocity.y = 3.8
	else:
		if not is_on_floor():
			velocity.y -= gravity * delta
		elif Input.is_action_pressed("jump"):
			velocity.y = jump_velocity

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var move_dir: Vector3 = (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var speed: float = sprint_speed if Input.is_action_pressed("sprint") else walk_speed
	if in_water:
		speed *= 0.65

	if move_dir.length_squared() > 0.001:
		velocity.x = move_dir.x * speed
		velocity.z = move_dir.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed * 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, speed * 12.0 * delta)

	move_and_slide()
