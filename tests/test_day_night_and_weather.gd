extends Node

const DayNightScript := preload("res://scripts/survival/day_night_cycle.gd")


func test_day_night_20_minute_cycle_and_day_rollover() -> String:
	var dn: Node = DayNightScript.new()
	add_child(dn)
	if not is_equal_approx(DayNightScript.DAY_LENGTH_SEC, 1200.0):
		dn.queue_free()
		return "expected DAY_LENGTH_SEC == 1200.0"
	var start_t: float = dn.time_of_day
	dn.advance_seconds(1200.0)
	var ok_roll: bool = is_equal_approx(dn.time_of_day, start_t) and dn.day_count == 2
	dn.queue_free()
	if not ok_roll:
		return "expected full 1200s cycle to wrap to %.2f and day_count=2, got %.2f / %d" % [start_t, dn.time_of_day, dn.day_count]
	return "OK"


func test_day_night_phases_and_temperature_offset() -> String:
	var dn: Node = DayNightScript.new()
	add_child(dn)
	dn.time_of_day = 0.50
	var noon_phase: String = dn.get_phase_name_id()
	var noon_temp: float = dn.get_temperature_offset()
	var noon_clock: String = dn.get_clock_string()

	dn.advance_hours(3.0)
	var afternoon_clock: String = dn.get_clock_string()

	dn.time_of_day = 0.05
	var night_phase: String = dn.get_phase_name_id()
	var night_flag: bool = dn.is_night()
	var night_temp: float = dn.get_temperature_offset()
	dn.queue_free()

	if noon_phase != "Siang" or noon_clock != "12:00" or noon_temp <= 0.0:
		return "bad noon state: %s %s temp=%.2f" % [noon_phase, noon_clock, noon_temp]
	if afternoon_clock != "15:00":
		return "advance_hours(3) from 12:00 expected 15:00, got %s" % afternoon_clock
	if night_phase != "Malam" or not night_flag or night_temp > -10.0:
		return "bad night state: %s night=%s temp=%.2f" % [night_phase, str(night_flag), night_temp]
	return "OK"


func test_rain_shelter_blocks_rain_chill() -> String:
	var WeatherScript := preload("res://scripts/survival/weather_system.gd")
	var BlockRegistryScript := preload("res://scripts/core/block_registry.gd")
	var BiomeRegistryScript := preload("res://scripts/world/biome_registry.gd")

	var open_getter := func(_p: Vector3i) -> int:
		return BlockRegistryScript.UDARA
	var roof_getter := func(p: Vector3i) -> int:
		return BlockRegistryScript.PAPAN_KAYU if p == Vector3i(5, 29, 5) else BlockRegistryScript.UDARA

	if WeatherScript.is_sheltered_at(Vector3(5.5, 25.0, 5.5), open_getter):
		return "open sky must not be sheltered"
	if not WeatherScript.is_sheltered_at(Vector3(5.5, 25.0, 5.5), roof_getter):
		return "solid roof 4 blocks above must shelter player"

	var ws: Node3D = WeatherScript.new()
	add_child(ws)
	ws.set_raining(true)
	var wet_off: float = ws.get_temperature_offset(BiomeRegistryScript.HUTAN_TROPIS, false)
	var dry_off: float = ws.get_temperature_offset(BiomeRegistryScript.HUTAN_TROPIS, true)
	ws.queue_free()

	if not is_equal_approx(wet_off, -12.0):
		return "expected -12.0 rain chill outdoors, got %.2f" % wet_off
	if not is_equal_approx(dry_off, 0.0):
		return "expected 0.0 rain chill under roof, got %.2f" % dry_off
	return "OK"


func test_toggle_rain_switches_state_and_name() -> String:
	var WeatherScript := preload("res://scripts/survival/weather_system.gd")
	var ws: Node3D = WeatherScript.new()
	add_child(ws)
	var n0: String = ws.get_weather_name_id()
	ws.toggle_rain()
	var n1: String = ws.get_weather_name_id()
	var r1: bool = ws.is_raining()
	ws.toggle_rain()
	var r2: bool = ws.is_raining()
	ws.queue_free()
	if n0 != "Cerah" or n1 != "Hujan Tropis" or not r1 or r2:
		return "toggle_rain failed: %s -> %s (r1=%s, r2=%s)" % [n0, n1, str(r1), str(r2)]
	return "OK"


func test_day_night_continuous_at_midnight_and_rain_not_brighter_at_night() -> String:
	var rot_before: Vector3 = DayNightScript.compute_light_rotation(0.999)
	var rot_after: Vector3 = DayNightScript.compute_light_rotation(0.001)
	if rot_before.distance_to(rot_after) > 3.0:
		return "midnight light rotation snapped: %s -> %s" % [rot_before, rot_after]

	var rot_dawn_a: Vector3 = DayNightScript.compute_light_rotation(0.249)
	var rot_dawn_b: Vector3 = DayNightScript.compute_light_rotation(0.251)
	if absf(rot_dawn_a.x - rot_dawn_b.x) > 3.0:
		return "dawn light pitch snapped: %.2f -> %.2f" % [rot_dawn_a.x, rot_dawn_b.x]

	var night_storm_top: Color = DayNightScript.compute_sky_top_color(0.0, 1.0)
	if night_storm_top.r > 0.12 or night_storm_top.g > 0.12 or night_storm_top.b > 0.18:
		return "midnight rain sky too bright (inversion): %s" % [night_storm_top]
	if not is_equal_approx(night_storm_top.a, 1.0):
		return "sky color alpha must be 1.0, got %.2f" % night_storm_top.a
	return "OK"


func test_skip_to_morning_advances_night_to_dawn() -> String:
	var dn: Node = DayNightScript.new()
	add_child(dn)
	dn.time_of_day = 0.85
	dn.day_count = 1
	dn.skip_to_morning()
	var t1: float = dn.time_of_day
	var d1: int = dn.day_count

	dn.time_of_day = 0.10
	dn.skip_to_morning()
	var t2: float = dn.time_of_day
	var d2: int = dn.day_count
	dn.queue_free()

	if not is_equal_approx(t1, 0.25) or d1 != 2:
		return "expected night 0.85 day 1 -> 0.25 day 2, got %.2f day %d" % [t1, d1]
	if not is_equal_approx(t2, 0.25) or d2 != 2:
		return "expected pre-dawn 0.10 day 2 -> 0.25 day 2, got %.2f day %d" % [t2, d2]
	return "OK"
