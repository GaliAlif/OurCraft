class_name WeatherSystem
extends Node3D

signal weather_changed(is_raining: bool)

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")
const _Biomes := preload("res://scripts/world/biome_registry.gd")

const CERAH: int = 0
const HUJAN: int = 1

@export var player_body: Node3D
@export var chunk_manager: Node3D
@export var day_night: Node

var state: int = CERAH
var rain_intensity: float = 0.0

var _timer: float = 240.0
var _rng := RandomNumberGenerator.new()
var _rain_particles: CPUParticles3D


func _ready() -> void:
	_rng.seed = 202603
	_timer = _rng.randf_range(200.0, 360.0)
	_build_rain_particles()


func _build_rain_particles() -> void:
	_rain_particles = CPUParticles3D.new()
	_rain_particles.name = "TropicalRain"
	_rain_particles.amount = 180
	_rain_particles.lifetime = 0.85
	_rain_particles.emitting = false
	_rain_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain_particles.emission_box_extents = Vector3(11.0, 1.0, 11.0)
	_rain_particles.direction = Vector3(0.0, -1.0, 0.0)
	_rain_particles.spread = 3.0
	_rain_particles.gravity = Vector3(0.0, -14.0, 0.0)
	_rain_particles.initial_velocity_min = 14.0
	_rain_particles.initial_velocity_max = 18.0

	var drop := BoxMesh.new()
	drop.size = Vector3(0.025, 0.55, 0.025)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.76, 0.86, 0.96, 0.45)
	drop.material = mat
	_rain_particles.mesh = drop
	add_child(_rain_particles)


func is_raining() -> bool:
	return state == HUJAN


func get_weather_name_id() -> String:
	return "Hujan Tropis" if state == HUJAN else "Cerah"


func set_raining(raining: bool) -> void:
	var next_state: int = HUJAN if raining else CERAH
	if next_state == state:
		return
	state = next_state
	_timer = _rng.randf_range(75.0, 150.0) if raining else _rng.randf_range(200.0, 380.0)
	weather_changed.emit(raining)


func toggle_rain() -> void:
	set_raining(not is_raining())


func reset_clear() -> void:
	var was_raining: bool = (state == HUJAN)
	state = CERAH
	rain_intensity = 0.0
	_timer = _rng.randf_range(200.0, 380.0)
	if day_night != null:
		day_night.rain_darkness = 0.0
	if _rain_particles != null:
		_rain_particles.emitting = false
	if was_raining:
		weather_changed.emit(false)


static func is_sheltered_at(world_pos: Vector3, get_block: Callable) -> bool:
	var bx: int = floori(world_pos.x)
	var bz: int = floori(world_pos.z)
	var start_y: int = maxi(1, floori(world_pos.y) + 2)
	for y in range(start_y, _Math.CHUNK_H):
		var bid: int = int(get_block.call(Vector3i(bx, y, bz)))
		if _Blocks.is_solid(bid):
			return true
	return false


func get_temperature_offset(biome_id: int, sheltered: bool) -> float:
	if state != HUJAN:
		return 0.0
	if sheltered:
		return 0.0
	if biome_id == _Biomes.GUNUNG_BERAPI:
		return -4.0
	return -12.0


static func should_emit_rain(weather_state: int, biome_id: int, sheltered: bool) -> bool:
	return weather_state == HUJAN and biome_id != _Biomes.GUNUNG_BERAPI and not sheltered


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		set_raining(state == CERAH)

	var target: float = 1.0 if state == HUJAN else 0.0
	rain_intensity = move_toward(rain_intensity, target, delta * 0.45)
	if day_night != null:
		day_night.rain_darkness = rain_intensity

	if _rain_particles != null and player_body != null and is_instance_valid(player_body):
		var ppos: Vector3 = player_body.global_position
		_rain_particles.global_position = Vector3(ppos.x, ppos.y + 11.0, ppos.z)
		var biome_id: int = _Biomes.HUTAN_TROPIS
		if chunk_manager != null and chunk_manager.has_method("get_biome_at_world"):
			biome_id = int(chunk_manager.get_biome_at_world(ppos))
		var sheltered: bool = bool(player_body.get("is_sheltered"))
		_rain_particles.emitting = should_emit_rain(state, biome_id, sheltered)
