class_name AudioManager
extends Node

const _Blocks := preload("res://scripts/core/block_registry.gd")

const SFX_POOL_SIZE: int = 6
const SILENT_DB: float = -80.0

const SFX_FILES: Dictionary = {
	"step_grass": "res://assets/audio/sfx_step_grass.wav",
	"step_stone": "res://assets/audio/sfx_step_stone.wav",
	"step_water": "res://assets/audio/sfx_step_water.wav",
	"mine_hit": "res://assets/audio/sfx_mine_hit.wav",
	"break_block": "res://assets/audio/sfx_break_block.wav",
	"place_block": "res://assets/audio/sfx_place_block.wav",
	"tree_fall": "res://assets/audio/sfx_tree_fall.wav",
	"craft": "res://assets/audio/sfx_craft.wav",
	"forge_rare": "res://assets/audio/sfx_forge_rare.wav",
	"eat": "res://assets/audio/sfx_eat.wav",
	"drink": "res://assets/audio/sfx_drink.wav",
	"rain_loop": "res://assets/audio/sfx_rain_loop.wav",
	"campfire_loop": "res://assets/audio/sfx_campfire_loop.wav",
	"hit_mob": "res://assets/audio/sfx_hit_mob.wav",
	"player_hurt": "res://assets/audio/sfx_player_hurt.wav",
	"shield_block": "res://assets/audio/sfx_shield_block.wav",
	"mob_death": "res://assets/audio/sfx_mob_death.wav",
	"door_toggle": "res://assets/audio/sfx_door_toggle.wav",
	"till_soil": "res://assets/audio/sfx_till_soil.wav",
	"bucket_fluid": "res://assets/audio/sfx_bucket_fluid.wav",
}

var master_volume: float = 0.8
var muted: bool = false

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_cursor: int = 0
var _rain_player: AudioStreamPlayer
var _campfire_player: AudioStreamPlayer
var _rain_db: float = SILENT_DB
var _campfire_db: float = SILENT_DB


static func load_wav_file(res_path: String, loop: bool = false) -> AudioStreamWAV:
	var open_path: String = res_path
	if not FileAccess.file_exists(open_path):
		open_path = ProjectSettings.globalize_path(res_path)
		if not FileAccess.file_exists(open_path):
			return null
	var f := FileAccess.open(open_path, FileAccess.READ)
	if f == null:
		return null
	var bytes: PackedByteArray = f.get_buffer(f.get_length())
	f.close()
	if bytes.size() < 44:
		return null
	if bytes.slice(0, 4).get_string_from_ascii() != "RIFF" or bytes.slice(8, 12).get_string_from_ascii() != "WAVE":
		return null

	var channels: int = 1
	var sample_rate: int = 22050
	var bits_per_sample: int = 16
	var pcm_data := PackedByteArray()

	var offset: int = 12
	while offset + 8 <= bytes.size():
		var chunk_id: String = bytes.slice(offset, offset + 4).get_string_from_ascii()
		var chunk_size: int = bytes.decode_u32(offset + 4)
		var body_start: int = offset + 8
		if body_start + chunk_size > bytes.size():
			break
		if chunk_id == "fmt " and chunk_size >= 16:
			channels = bytes.decode_u16(body_start + 2)
			sample_rate = bytes.decode_u32(body_start + 4)
			bits_per_sample = bytes.decode_u16(body_start + 14)
		elif chunk_id == "data":
			pcm_data = bytes.slice(body_start, body_start + chunk_size)
		offset = body_start + chunk_size + (chunk_size & 1)

	if pcm_data.is_empty():
		return null
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS if bits_per_sample == 16 else AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = sample_rate
	stream.stereo = (channels >= 2)
	stream.data = pcm_data
	if loop:
		var bytes_per_frame: int = maxi(1, (bits_per_sample / 8) * channels)
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = int(pcm_data.size() / bytes_per_frame)
	return stream


func _init() -> void:
	_ensure_streams_loaded()


func _ensure_streams_loaded() -> void:
	if not _streams.is_empty():
		return
	for key in SFX_FILES.keys():
		var is_loop: bool = (key == "rain_loop" or key == "campfire_loop")
		var s: AudioStreamWAV = load_wav_file(str(SFX_FILES[key]), is_loop)
		if s != null:
			_streams[key] = s


func _ready() -> void:
	_ensure_streams_loaded()

	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		add_child(p)
		_pool.append(p)

	_rain_player = AudioStreamPlayer.new()
	_rain_player.name = "RainLoopPlayer"
	_rain_player.volume_db = SILENT_DB
	if _streams.has("rain_loop"):
		_rain_player.stream = _streams["rain_loop"]
	add_child(_rain_player)

	_campfire_player = AudioStreamPlayer.new()
	_campfire_player.name = "CampfireLoopPlayer"
	_campfire_player.volume_db = SILENT_DB
	if _streams.has("campfire_loop"):
		_campfire_player.stream = _streams["campfire_loop"]
	add_child(_campfire_player)


func get_loaded_sfx_count() -> int:
	return _streams.size()


func has_stream(key: String) -> bool:
	return _streams.has(key)


func set_volume(v: float) -> void:
	master_volume = clampf(v, 0.0, 1.0)


func set_muted(m: bool) -> void:
	muted = m
	if muted:
		_rain_db = SILENT_DB
		_campfire_db = SILENT_DB
		if _rain_player != null:
			_rain_player.volume_db = SILENT_DB
		if _campfire_player != null:
			_campfire_player.volume_db = SILENT_DB


func _effective_gain(linear_scale: float) -> float:
	if muted or master_volume <= 0.001 or linear_scale <= 0.001:
		return 0.0
	return clampf(master_volume * linear_scale, 0.0, 1.0)


func _play_one_shot(key: String, linear_scale: float = 0.85, pitch_jitter: float = 0.06) -> void:
	if not _streams.has(key) or _pool.is_empty():
		return
	var gain: float = _effective_gain(linear_scale)
	if gain <= 0.0:
		return
	var p: AudioStreamPlayer = _pool[_pool_cursor]
	_pool_cursor = (_pool_cursor + 1) % _pool.size()
	p.stream = _streams[key]
	p.volume_db = linear_to_db(gain)
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()


func play_step(surface_block_id: int) -> void:
	if surface_block_id == _Blocks.AIR:
		_play_one_shot("step_water", 0.55, 0.08)
	elif surface_block_id == _Blocks.BATU or surface_block_id == _Blocks.BATU_VULKANIK or surface_block_id == _Blocks.OBSIDIAN or surface_block_id == _Blocks.KERIKIL:
		_play_one_shot("step_stone", 0.50, 0.07)
	else:
		_play_one_shot("step_grass", 0.45, 0.08)


func play_mine_hit() -> void:
	_play_one_shot("mine_hit", 0.55, 0.08)


func play_break() -> void:
	_play_one_shot("break_block", 0.75, 0.07)


func play_place() -> void:
	_play_one_shot("place_block", 0.72, 0.06)


func play_tree_fall() -> void:
	_play_one_shot("tree_fall", 0.80, 0.05)


func play_craft(is_rare: bool = false) -> void:
	_play_one_shot("forge_rare" if is_rare else "craft", 0.85, 0.03)


func play_eat() -> void:
	_play_one_shot("eat", 0.65, 0.05)


func play_drink() -> void:
	_play_one_shot("drink", 0.65, 0.05)


func play_hit_mob() -> void:
	_play_one_shot("hit_mob", 0.78, 0.08)


func play_player_hurt() -> void:
	_play_one_shot("player_hurt", 0.82, 0.06)


func play_shield_block() -> void:
	_play_one_shot("shield_block", 0.80, 0.05)


func play_mob_death() -> void:
	_play_one_shot("mob_death", 0.76, 0.07)


func play_door_toggle() -> void:
	_play_one_shot("door_toggle", 0.72, 0.05)


func play_till_soil() -> void:
	_play_one_shot("till_soil", 0.68, 0.07)


func play_bucket_fluid() -> void:
	_play_one_shot("bucket_fluid", 0.74, 0.06)


func update_ambient(rain_intensity: float, sheltered: bool, near_campfire: bool) -> void:
	var rain_lin: float = clampf(rain_intensity, 0.0, 1.0) * (0.25 if sheltered else 1.0) * 0.38
	var eff_rain: float = _effective_gain(rain_lin)
	_rain_db = linear_to_db(eff_rain) if eff_rain > 0.001 else SILENT_DB
	if _rain_player != null and _rain_player.stream != null:
		_rain_player.volume_db = _rain_db
		if eff_rain > 0.001 and not _rain_player.playing:
			_rain_player.play()
		elif eff_rain <= 0.001 and _rain_player.playing:
			_rain_player.stop()

	var camp_lin: float = 0.34 if near_campfire else 0.0
	var eff_camp: float = _effective_gain(camp_lin)
	_campfire_db = linear_to_db(eff_camp) if eff_camp > 0.001 else SILENT_DB
	if _campfire_player != null and _campfire_player.stream != null:
		_campfire_player.volume_db = _campfire_db
		if eff_camp > 0.001 and not _campfire_player.playing:
			_campfire_player.play()
		elif eff_camp <= 0.001 and _campfire_player.playing:
			_campfire_player.stop()


func get_rain_volume_db_for_test() -> float:
	return _rain_db
