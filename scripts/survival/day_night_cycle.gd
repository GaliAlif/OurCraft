class_name DayNightCycle
extends Node

const DAY_LENGTH_SEC: float = 1200.0 # 20 real minutes per in-game day

@export var sun_light: DirectionalLight3D
@export var world_env: WorldEnvironment

# 0.0 = 00:00, 0.25 = 06:00, 0.50 = 12:00, 0.75 = 18:00
var time_of_day: float = 0.28
var day_count: int = 1
var rain_darkness: float = 0.0


func _process(delta: float) -> void:
	advance_seconds(delta)
	_apply_atmosphere()


func advance_seconds(sec: float) -> void:
	if sec <= 0.0:
		return
	var next_t: float = time_of_day + sec / DAY_LENGTH_SEC
	while next_t >= 1.0:
		next_t -= 1.0
		day_count += 1
	time_of_day = next_t


func advance_hours(hours: float) -> void:
	advance_seconds((hours / 24.0) * DAY_LENGTH_SEC)
	_apply_atmosphere()


func get_clock_string() -> String:
	var total_mins: int = int(floor(time_of_day * 1440.0)) % 1440
	var hh: int = int(total_mins / 60)
	var mm: int = total_mins % 60
	return "%02d:%02d" % [hh, mm]


func get_phase_name_id() -> String:
	if time_of_day < 0.22 or time_of_day >= 0.80:
		return "Malam"
	if time_of_day < 0.28:
		return "Fajar"
	if time_of_day < 0.42:
		return "Pagi"
	if time_of_day < 0.70:
		return "Siang"
	return "Senja"


func is_night() -> bool:
	return time_of_day < 0.22 or time_of_day >= 0.80


func get_temperature_offset() -> float:
	# Cosine curve peaking at 13:00 (~0.54) and coldest at 01:00 (~0.04).
	var angle: float = (time_of_day - 0.54) * TAU
	var c: float = cos(angle) # +1 midday, -1 deep night
	if c >= 0.0:
		return c * 4.0
	return c * 14.0


func _apply_atmosphere() -> void:
	var sun_elev: float = sin((time_of_day - 0.25) * TAU) # -1 midnight, 0 sunrise/sunset, +1 noon
	var day_factor: float = clampf((sun_elev + 0.15) / 0.55, 0.0, 1.0)
	var twilight: float = clampf(1.0 - absf(sun_elev) * 4.2, 0.0, 1.0)
	var rain_k: float = clampf(rain_darkness, 0.0, 1.0)

	if sun_light != null:
		var pitch_deg: float = lerpf(-15.0, -72.0, clampf(sun_elev, 0.0, 1.0))
		if sun_elev < 0.0:
			pitch_deg = -25.0 # Soft moonlight angle at night
		var yaw_deg: float = -30.0 + (time_of_day - 0.25) * 180.0
		sun_light.rotation_degrees = Vector3(pitch_deg, yaw_deg, 0.0)

		var day_col := Color(1.0, 0.945, 0.84)
		var dusk_col := Color(1.0, 0.62, 0.34)
		var night_col := Color(0.45, 0.56, 0.82)
		var base_col: Color = night_col.lerp(day_col, day_factor).lerp(dusk_col, twilight * 0.65)
		sun_light.light_color = base_col.lerp(Color(0.68, 0.74, 0.82), rain_k * 0.55)
		var base_energy: float = lerpf(0.18, 1.18, day_factor)
		sun_light.light_energy = base_energy * lerpf(1.0, 0.42, rain_k)

	if world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment
		var sky_top_day := Color(0.24, 0.56, 0.88)
		var sky_top_night := Color(0.03, 0.05, 0.12)
		var sky_hor_day := Color(0.76, 0.86, 0.92)
		var sky_hor_dusk := Color(0.92, 0.54, 0.32)
		var sky_hor_night := Color(0.08, 0.11, 0.22)
		var storm_sky := Color(0.26, 0.31, 0.37)

		var top_col: Color = sky_top_night.lerp(sky_top_day, day_factor).lerp(storm_sky, rain_k * 0.72)
		var hor_col: Color = sky_hor_night.lerp(sky_hor_day, day_factor).lerp(sky_hor_dusk, twilight * 0.7).lerp(storm_sky * 1.2, rain_k * 0.72)

		if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
			var sm: ProceduralSkyMaterial = env.sky.sky_material as ProceduralSkyMaterial
			sm.sky_top_color = top_col
			sm.sky_horizon_color = hor_col
			sm.ground_horizon_color = hor_col

		env.fog_light_color = hor_col
		env.ambient_light_energy = lerpf(0.24, 0.56, day_factor) * lerpf(1.0, 0.68, rain_k)
