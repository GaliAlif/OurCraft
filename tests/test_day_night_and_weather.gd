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
