extends Node

const _Audio := preload("res://scripts/core/audio_manager.gd")
const _Blocks := preload("res://scripts/core/block_registry.gd")


func test_audio_manager_loads_all_17_wav_streams() -> String:
	var am = _Audio.new()
	add_child(am)
	var cnt: int = am.get_loaded_sfx_count()
	var streams_ok: bool = am.has_stream("step_grass") and am.has_stream("forge_rare") and am.has_stream("rain_loop") and am.has_stream("campfire_loop")
	am.queue_free()
	if cnt != 17:
		return "Expected 17 loaded WAV streams, got %d" % cnt
	if not streams_ok:
		return "Missing expected named WAV streams"
	return "OK"


func test_volume_mute_and_ambient_controls() -> String:
	var am = _Audio.new()
	add_child(am)
	am.set_volume(1.5)
	if not is_equal_approx(am.master_volume, 1.0):
		am.queue_free()
		return "Expected volume clamped to 1.0"
	am.set_volume(0.5)
	if not is_equal_approx(am.master_volume, 0.5):
		am.queue_free()
		return "Expected volume 0.5"

	am.update_ambient(1.0, false, true)
	var rain_out_db: float = am.get_rain_volume_db_for_test()
	am.update_ambient(1.0, true, true)
	var rain_in_db: float = am.get_rain_volume_db_for_test()
	if not (rain_in_db < rain_out_db - 4.0):
		am.queue_free()
		return "Expected sheltered rain volume noticeably softer (out=%.1f, in=%.1f)" % [rain_out_db, rain_in_db]

	am.set_muted(true)
	am.update_ambient(1.0, false, true)
	var rain_muted_db: float = am.get_rain_volume_db_for_test()
	if rain_muted_db > -70.0:
		am.queue_free()
		return "Expected muted rain <= -70 dB, got %.1f" % rain_muted_db

	am.set_muted(false)
	am.play_step(_Blocks.RUMPUT)
	am.play_step(_Blocks.BATU)
	am.play_step(_Blocks.AIR)
	am.play_mine_hit()
	am.play_break()
	am.play_place()
	am.play_tree_fall()
	am.play_craft(false)
	am.play_craft(true)
	am.play_eat()
	am.play_drink()
	am.queue_free()
	return "OK"
