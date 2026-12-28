extends Node3D

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Save := preload("res://scripts/core/save_manager.gd")
const _Skills := preload("res://scripts/player/skill_system.gd")

@export var auto_load_on_ready: bool = true

@onready var chunk_manager: Node3D = $ChunkManager
@onready var block_physics: Node = $BlockPhysics
@onready var day_night: Node = $DayNightCycle
@onready var weather_system: Node3D = $WeatherSystem
@onready var audio_manager: Node = $AudioManager
@onready var player: CharacterBody3D = $Player
@onready var inventory: Node = $Player/Inventory
@onready var skill_system: Node = $Player/SkillSystem
@onready var interactor: Node3D = $Player/VoxelInteractor
@onready var held_viewmodel: Node3D = $Player/Camera3D/HeldItemViewmodel
@onready var survival_stats: Node = $Player/SurvivalStats
@onready var hud: CanvasLayer = $Hud

var _initialized: bool = false
var _ambient_accum: float = 0.0
var _seed_rng := RandomNumberGenerator.new()


func _ready() -> void:
	if _initialized:
		return
	_initialized = true
	_seed_rng.randomize()

	var atlas: Texture2D = _load_atlas_texture()

	var op_mat := StandardMaterial3D.new()
	op_mat.albedo_texture = atlas
	op_mat.vertex_color_use_as_albedo = true
	op_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	op_mat.roughness = 0.94
	op_mat.metallic = 0.0

	var cut_mat := StandardMaterial3D.new()
	cut_mat.albedo_texture = atlas
	cut_mat.vertex_color_use_as_albedo = true
	cut_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	cut_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	cut_mat.alpha_scissor_threshold = 0.5
	cut_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cut_mat.roughness = 0.92
	cut_mat.metallic = 0.0

	var tr_mat := StandardMaterial3D.new()
	tr_mat.albedo_texture = atlas
	tr_mat.vertex_color_use_as_albedo = true
	tr_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	tr_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tr_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tr_mat.roughness = 0.35
	tr_mat.metallic = 0.0

	var em_mat := StandardMaterial3D.new()
	em_mat.albedo_texture = atlas
	em_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	em_mat.emission_enabled = true
	em_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	em_mat.emission = Color(1.0, 0.72, 0.42, 1.0)
	em_mat.emission_texture = atlas
	em_mat.emission_energy_multiplier = 1.65
	em_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	em_mat.roughness = 0.6

	chunk_manager.opaque_material = op_mat
	chunk_manager.cutout_material = cut_mat
	chunk_manager.translucent_material = tr_mat
	chunk_manager.emissive_material = em_mat

	if block_physics != null and inventory != null:
		block_physics.blocks_harvested.connect(_on_blocks_harvested)
	if inventory != null and survival_stats != null:
		inventory.creative_toggled.connect(survival_stats.set_creative_mode)
	if interactor != null:
		if hud != null and interactor.has_signal("interaction_feedback"):
			interactor.interaction_feedback.connect(hud.show_toast_message)
		if audio_manager != null:
			if interactor.has_signal("block_mined"):
				interactor.block_mined.connect(func(_bid: int, _pos: Vector3i) -> void: audio_manager.play_break())
			if interactor.has_signal("mining_hit"):
				interactor.mining_hit.connect(func(_bid: int) -> void: audio_manager.play_mine_hit())
			if interactor.has_signal("block_placed"):
				interactor.block_placed.connect(func(_bid: int, _pos: Vector3i) -> void: audio_manager.play_place())
			if interactor.has_signal("food_eaten"):
				interactor.food_eaten.connect(audio_manager.play_eat)
			if interactor.has_signal("water_drunk"):
				interactor.water_drunk.connect(audio_manager.play_drink)
		if held_viewmodel != null:
			if interactor.has_signal("swing_triggered"):
				interactor.swing_triggered.connect(held_viewmodel.trigger_swing)
			if interactor.has_signal("mining_hit"):
				interactor.mining_hit.connect(func(_bid: int) -> void: held_viewmodel.trigger_swing())
			if interactor.has_signal("block_mined"):
				interactor.block_mined.connect(func(_bid: int, _pos: Vector3i) -> void: held_viewmodel.trigger_swing())
			if interactor.has_signal("block_placed"):
				interactor.block_placed.connect(func(_bid: int, _pos: Vector3i) -> void: held_viewmodel.trigger_swing())
			if interactor.has_signal("food_eaten"):
				interactor.food_eaten.connect(held_viewmodel.trigger_consume)
			if interactor.has_signal("water_drunk"):
				interactor.water_drunk.connect(held_viewmodel.trigger_consume)
	if player != null:
		if hud != null and player.has_signal("respawned"):
			player.respawned.connect(hud.show_toast_message)
		if audio_manager != null and player.has_signal("footstep_triggered"):
			player.footstep_triggered.connect(audio_manager.play_step)
	if skill_system != null and skill_system.has_signal("skill_leveled_up"):
		skill_system.skill_leveled_up.connect(_on_skill_leveled_up)
	if hud != null:
		if hud.has_signal("save_requested"):
			hud.save_requested.connect(func() -> void: save_current_world())
		if hud.has_signal("load_requested"):
			hud.load_requested.connect(func() -> void: load_saved_world())
		if hud.has_signal("new_world_requested"):
			hud.new_world_requested.connect(func() -> void: start_new_world())
		if hud.has_signal("quit_requested"):
			hud.quit_requested.connect(func() -> void: get_tree().quit())

	if auto_load_on_ready and _Save.has_save():
		if not load_saved_world():
			if hud != null:
				hud.show_toast_message("Save rusak, memulai dunia baru...")
			player.spawn_in_world()
	else:
		player.spawn_in_world()


func _process(delta: float) -> void:
	_ambient_accum += delta
	if _ambient_accum < 0.15:
		return
	_ambient_accum = 0.0
	if audio_manager == null or player == null:
		return
	var rain_i: float = float(weather_system.rain_intensity) if weather_system != null else 0.0
	var sheltered: bool = bool(player.get("is_sheltered"))
	var near_camp: bool = chunk_manager.is_near_campfire(player.position, 9.0) if chunk_manager != null else false
	audio_manager.update_ambient(rain_i, sheltered, near_camp)


func _on_blocks_harvested(block_id: int, count: int) -> void:
	if inventory != null:
		inventory.add_item(block_id, count)
	if audio_manager != null and count >= 2 and (_Blocks.is_natural_log(block_id) or block_id == _Blocks.BAMBU):
		audio_manager.play_tree_fall()


func _on_skill_leveled_up(skill_id: int, new_level: int) -> void:
	if hud != null:
		hud.show_toast_message("Skill %s naik ke Lv %d!" % [_Skills.get_skill_name(skill_id), new_level])
	if audio_manager != null:
		audio_manager.play_craft(true)


func _world_refs() -> Dictionary:
	return {
		"chunk_manager": chunk_manager,
		"block_physics": block_physics,
		"inventory": inventory,
		"skill_system": skill_system,
		"survival_stats": survival_stats,
		"day_night": day_night,
		"weather_system": weather_system,
		"player_body": player,
		"audio_manager": audio_manager,
	}


func save_current_world(path: String = "") -> bool:
	var target: String = path if path != "" else _Save.DEFAULT_SAVE_PATH
	var state: Dictionary = _Save.build_state_dict(_world_refs())
	var res: Dictionary = _Save.save_world(state, target)
	if hud != null:
		if bool(res.ok):
			hud.show_toast_message("Dunia berhasil disimpan!")
		else:
			hud.show_toast_message("Gagal menyimpan: %s" % str(res.error))
	return bool(res.ok)


func load_saved_world(path: String = "") -> bool:
	var target: String = path if path != "" else _Save.DEFAULT_SAVE_PATH
	var loaded: Dictionary = _Save.load_world(target)
	if not bool(loaded.ok):
		if hud != null:
			hud.show_toast_message("Gagal memuat: %s" % str(loaded.error))
		return false
	var applied: bool = _Save.apply_state_dict(loaded.data, _world_refs())
	if applied and held_viewmodel != null and held_viewmodel.has_method("reset_state"):
		held_viewmodel.reset_state()
	if applied and hud != null:
		hud.show_toast_message("Dunia tersimpan dimuat!")
	return applied


func start_new_world(custom_seed: int = -1) -> void:
	var next_seed: int = custom_seed if custom_seed >= 0 else _seed_rng.randi_range(100, 999999)
	if block_physics != null and block_physics.has_method("clear_queues"):
		block_physics.clear_queues()
	if chunk_manager != null and chunk_manager.has_method("reset_world"):
		chunk_manager.reset_world(next_seed)
	if inventory != null:
		inventory.clear_all()
		inventory.set_creative_mode(false)
	if skill_system != null:
		skill_system.reset_all()
	if survival_stats != null:
		survival_stats.set_creative_mode(false)
		survival_stats.reset_after_respawn()
	if day_night != null:
		day_night.time_of_day = 0.28
		day_night.day_count = 1
		if day_night.has_method("_apply_atmosphere"):
			day_night._apply_atmosphere()
	if weather_system != null:
		if weather_system.has_method("reset_clear"):
			weather_system.reset_clear()
		else:
			weather_system.set_raining(false)
			weather_system.rain_intensity = 0.0
	if player != null:
		player.spawn_in_world()
	if held_viewmodel != null and held_viewmodel.has_method("reset_state"):
		held_viewmodel.reset_state()
	if hud != null:
		hud.show_toast_message("Dunia baru dibuat! (Seed: %d)" % next_seed)


func _load_atlas_texture() -> Texture2D:
	if ResourceLoader.exists("res://assets/textures/atlas_padded.png"):
		var res := load("res://assets/textures/atlas_padded.png")
		if res is Texture2D:
			return res
	var img := Image.new()
	var err := img.load(ProjectSettings.globalize_path("res://assets/textures/atlas_padded.png"))
	if err == OK:
		return ImageTexture.create_from_image(img)
	return null
