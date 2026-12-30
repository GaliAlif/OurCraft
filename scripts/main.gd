extends Node3D

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Save := preload("res://scripts/core/save_manager.gd")
const _Skills := preload("res://scripts/player/skill_system.gd")
const _MobReg := preload("res://scripts/entities/mob_registry.gd")

const CAMERA_RECOIL_KICK: float = 0.014
const CAMERA_RECOIL_MAX: float = 0.018
const CAMERA_RECOIL_DECAY: float = 0.14

@export var auto_load_on_ready: bool = true

@onready var station_store: Node = $StationStore
@onready var block_meta_store: Node = get_node_or_null("BlockMetaStore")
@onready var crop_manager: Node = get_node_or_null("CropManager")
@onready var effects_manager: Node3D = $EffectsManager
@onready var dropped_item_manager: Node3D = get_node_or_null("DroppedItemManager") as Node3D
@onready var mob_manager: Node3D = get_node_or_null("MobManager") as Node3D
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
var _station_fx_accum: float = 0.0
var _last_break_pos: Vector3i = Vector3i.ZERO
var _has_last_break_pos: bool = false
var _camera_recoil: float = 0.0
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

	var em_cut_mat := StandardMaterial3D.new()
	em_cut_mat.albedo_texture = atlas
	em_cut_mat.vertex_color_use_as_albedo = true
	em_cut_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	em_cut_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	em_cut_mat.alpha_scissor_threshold = 0.5
	em_cut_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	em_cut_mat.emission_enabled = true
	em_cut_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	em_cut_mat.emission = Color(1.0, 0.78, 0.45, 1.0)
	em_cut_mat.emission_texture = atlas
	em_cut_mat.emission_energy_multiplier = 1.65
	em_cut_mat.roughness = 0.65

	chunk_manager.opaque_material = op_mat
	chunk_manager.cutout_material = cut_mat
	chunk_manager.translucent_material = tr_mat
	chunk_manager.emissive_material = em_mat
	chunk_manager.emissive_cutout_material = em_cut_mat

	if station_store != null:
		if chunk_manager != null and chunk_manager.station_store == null:
			chunk_manager.station_store = station_store
		if interactor != null and interactor.station_store == null:
			interactor.station_store = station_store
		if hud != null and hud.station_store == null:
			hud.station_store = station_store
		if station_store.has_signal("furnace_lit_changed"):
			station_store.furnace_lit_changed.connect(_on_furnace_lit_changed)
		if station_store.has_signal("furnace_output_ready"):
			station_store.furnace_output_ready.connect(_on_furnace_output_ready)

	if block_meta_store != null:
		if chunk_manager != null and chunk_manager.block_meta_store == null:
			chunk_manager.block_meta_store = block_meta_store
		if block_physics != null and block_physics.block_meta_store == null:
			block_physics.block_meta_store = block_meta_store
		if crop_manager != null and crop_manager.block_meta_store == null:
			crop_manager.block_meta_store = block_meta_store
		if interactor != null and interactor.block_meta_store == null:
			interactor.block_meta_store = block_meta_store

	if crop_manager != null:
		if chunk_manager != null and crop_manager.chunk_manager == null:
			crop_manager.chunk_manager = chunk_manager
		if interactor != null and interactor.crop_manager == null:
			interactor.crop_manager = crop_manager

	if dropped_item_manager != null:
		if chunk_manager != null and dropped_item_manager.chunk_manager == null:
			dropped_item_manager.chunk_manager = chunk_manager
		if inventory != null and dropped_item_manager.inventory == null:
			dropped_item_manager.inventory = inventory
		if player != null and dropped_item_manager.player_body == null:
			dropped_item_manager.player_body = player
		if interactor != null and interactor.dropped_item_manager == null:
			interactor.dropped_item_manager = dropped_item_manager
		if dropped_item_manager.has_signal("item_picked_up"):
			dropped_item_manager.item_picked_up.connect(_on_drop_picked_up)

	if mob_manager != null:
		if chunk_manager != null and mob_manager.chunk_manager == null:
			mob_manager.chunk_manager = chunk_manager
		if day_night != null and mob_manager.day_night == null:
			mob_manager.day_night = day_night
		if player != null and mob_manager.player_body == null:
			mob_manager.player_body = player
		if survival_stats != null and mob_manager.survival_stats == null:
			mob_manager.survival_stats = survival_stats
		if interactor != null and interactor.mob_manager == null:
			interactor.mob_manager = mob_manager
		if mob_manager.has_signal("mob_attacked_player"):
			mob_manager.mob_attacked_player.connect(_on_mob_attacked_player)
		if mob_manager.has_signal("mob_died"):
			mob_manager.mob_died.connect(_on_mob_died)
	if interactor != null and day_night != null and interactor.day_night == null:
		interactor.day_night = day_night

	if block_physics != null and inventory != null:
		block_physics.blocks_harvested.connect(_on_blocks_harvested)
	if inventory != null and survival_stats != null:
		inventory.creative_toggled.connect(survival_stats.set_creative_mode)
	if interactor != null:
		if hud != null and interactor.has_signal("interaction_feedback") and not interactor.interaction_feedback.is_connected(hud.show_toast_message):
			interactor.interaction_feedback.connect(hud.show_toast_message)
		if interactor.has_signal("block_mined"):
			interactor.block_mined.connect(_on_block_mined)
		if interactor.has_signal("block_placed"):
			interactor.block_placed.connect(_on_block_placed)
		if interactor.has_signal("item_dropped"):
			interactor.item_dropped.connect(_on_player_item_dropped)
		if interactor.has_signal("mining_hit"):
			interactor.mining_hit.connect(_on_mining_hit)
		if interactor.has_signal("water_bottled"):
			interactor.water_bottled.connect(_on_water_bottled)
		if interactor.has_signal("cooking_done"):
			interactor.cooking_done.connect(_on_cooking_done)
		if interactor.has_signal("station_interacted"):
			interactor.station_interacted.connect(_on_station_interacted)
		if interactor.has_signal("water_drunk"):
			interactor.water_drunk.connect(_on_water_drunk)
		if interactor.has_signal("mob_hit"):
			interactor.mob_hit.connect(_on_mob_hit)
		if interactor.has_signal("sleep_requested"):
			interactor.sleep_requested.connect(_on_sleep_requested)
		if interactor.has_signal("door_toggled"):
			interactor.door_toggled.connect(_on_door_toggled)
		if interactor.has_signal("soil_tilled"):
			interactor.soil_tilled.connect(_on_soil_tilled)
		if interactor.has_signal("fluid_bucket_used"):
			interactor.fluid_bucket_used.connect(_on_fluid_bucket_used)
		if audio_manager != null:
			if interactor.has_signal("food_eaten"):
				interactor.food_eaten.connect(audio_manager.play_eat)
		if held_viewmodel != null:
			if interactor.has_signal("swing_triggered"):
				interactor.swing_triggered.connect(held_viewmodel.trigger_swing)
			if interactor.has_signal("food_eaten"):
				interactor.food_eaten.connect(held_viewmodel.trigger_consume)
	if player != null:
		if hud != null and player.has_signal("respawned"):
			player.respawned.connect(hud.show_toast_message)
		if player.has_signal("player_died"):
			player.player_died.connect(_on_player_died)
		if player.has_signal("landed_from_fall"):
			player.landed_from_fall.connect(_on_player_landed_from_fall)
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
		if effects_manager != null:
			if hud.has_signal("chest_panel_toggled"):
				hud.chest_panel_toggled.connect(effects_manager.set_chest_lid_open)
			if hud.has_signal("forge_started"):
				hud.forge_started.connect(effects_manager.trigger_forge_anim)
		if hud.has_signal("forge_completed"):
			hud.forge_completed.connect(_on_forge_completed)
		if hud.has_signal("item_drop_requested"):
			hud.item_drop_requested.connect(_on_player_item_dropped)
		if hud.has_signal("respawn_confirmed"):
			hud.respawn_confirmed.connect(_on_respawn_confirmed)

	if auto_load_on_ready and _Save.has_save():
		if not load_saved_world():
			if hud != null:
				hud.show_toast_message("Save rusak, memulai dunia baru...")
			player.spawn_in_world()
	else:
		player.spawn_in_world()


func _get_player_camera() -> Camera3D:
	if player == null:
		return null
	var cam: Variant = player.get("camera")
	if cam is Camera3D:
		return cam as Camera3D
	return player.get_node_or_null("Camera3D") as Camera3D


func _process(delta: float) -> void:
	if _camera_recoil > 0.0:
		_camera_recoil = move_toward(_camera_recoil, 0.0, delta * CAMERA_RECOIL_DECAY)
		var cam: Camera3D = _get_player_camera()
		if cam != null:
			var base_pitch: float = float(player.get("_pitch"))
			cam.rotation.x = clampf(base_pitch + _camera_recoil, deg_to_rad(-89.0), deg_to_rad(89.0))

	_ambient_accum += delta
	if _ambient_accum >= 0.15:
		_ambient_accum = 0.0
		if audio_manager != null and player != null:
			var rain_i: float = float(weather_system.rain_intensity) if weather_system != null else 0.0
			var sheltered: bool = bool(player.get("is_sheltered"))
			var near_camp: bool = chunk_manager.is_near_campfire(player.position, 9.0) if chunk_manager != null else false
			audio_manager.update_ambient(rain_i, sheltered, near_camp)

	_station_fx_accum += delta
	if _station_fx_accum >= 0.25:
		_station_fx_accum = 0.0
		if effects_manager != null and player != null:
			var viewer_pos: Vector3 = player.global_position if player.is_inside_tree() else player.position
			var campfires: Array = chunk_manager.get_nearby_campfire_positions(viewer_pos, 8) if (chunk_manager != null and chunk_manager.has_method("get_nearby_campfire_positions")) else []
			var lit_furnaces: Array = station_store.get_all_lit_furnace_positions() if (station_store != null and station_store.has_method("get_all_lit_furnace_positions")) else []
			var torches: Array = chunk_manager.get_nearby_torch_positions(viewer_pos, 8) if (chunk_manager != null and chunk_manager.has_method("get_nearby_torch_positions")) else []
			effects_manager.update_station_emitters(viewer_pos, campfires, lit_furnaces, torches)


func _on_blocks_harvested(block_id: int, count: int) -> void:
	if count > 0:
		var is_creative: bool = inventory != null and bool(inventory.creative_mode)
		if dropped_item_manager != null and dropped_item_manager.has_method("spawn_drop") and not is_creative:
			var anchor: Vector3i = _last_break_pos
			if not _has_last_break_pos and player != null:
				var ppos: Vector3 = player.global_position if player.is_inside_tree() else player.position
				anchor = Vector3i(floori(ppos.x), floori(ppos.y), floori(ppos.z))
			if block_id == _Blocks.SEMAK_KERING:
				dropped_item_manager.spawn_drop(anchor, _Items.TONGKAT, count)
				dropped_item_manager.spawn_drop(anchor, _Items.SERAT_ALAM, count)
			else:
				dropped_item_manager.spawn_drop(anchor, block_id, count)
		elif inventory != null:
			if block_id == _Blocks.SEMAK_KERING and not is_creative:
				inventory.add_item(_Items.TONGKAT, count)
				inventory.add_item(_Items.SERAT_ALAM, count)
			else:
				inventory.add_item(block_id, count)
	if audio_manager != null and count >= 2 and (_Blocks.is_natural_log(block_id) or block_id == _Blocks.BAMBU):
		audio_manager.play_tree_fall()


func _on_drop_picked_up(_item_id: int, _count: int) -> void:
	if audio_manager != null and audio_manager.has_method("play_step"):
		audio_manager.play_step(_Blocks.RUMPUT)
	if hud != null and hud.has_method("pulse_dock_medallion"):
		hud.pulse_dock_medallion()


func _on_player_item_dropped(item_id: int, count: int, rarity: int, passive_id: int) -> void:
	if dropped_item_manager == null or not dropped_item_manager.has_method("spawn_thrown_drop"):
		return
	var forward := Vector3(0.0, 0.0, -1.0)
	var origin := Vector3.ZERO
	if player != null:
		var cam: Camera3D = player.get_node_or_null("Camera3D") as Camera3D
		var ppos: Vector3 = player.global_position if player.is_inside_tree() else player.position
		if cam != null and cam.is_inside_tree():
			forward = -cam.global_transform.basis.z
			var eye_origin: Vector3 = cam.global_position
			if bool(player.get("third_person")):
				var eye_h: Variant = player.get("_eye_height")
				var h: float = float(eye_h) if (eye_h is float or eye_h is int) and float(eye_h) > 0.0 else 1.55
				eye_origin = ppos + Vector3(0.0, h, 0.0)
			origin = eye_origin + forward * 0.72 + Vector3(0.0, -0.15, 0.0)
		else:
			origin = ppos + Vector3(0.0, 1.35, 0.0) + forward * 0.72
	dropped_item_manager.spawn_thrown_drop(origin, forward, item_id, count, rarity, passive_id)
	if audio_manager != null and audio_manager.has_method("play_place"):
		audio_manager.play_place()


func _on_furnace_lit_changed(wpos: Vector3i, _is_lit: bool) -> void:
	if chunk_manager != null and chunk_manager.has_method("mark_furnace_visual_dirty"):
		chunk_manager.mark_furnace_visual_dirty(wpos)
	if chunk_manager != null and player != null and chunk_manager.has_method("refresh_station_lights"):
		var ppos: Vector3 = player.global_position if player.is_inside_tree() else player.position
		chunk_manager.refresh_station_lights(ppos)


func _on_furnace_output_ready(wpos: Vector3i, _item_id: int) -> void:
	if effects_manager != null:
		if effects_manager.has_method("spawn_smelt_burst"):
			effects_manager.spawn_smelt_burst(wpos)
		else:
			effects_manager.spawn_cook_burst(wpos)
	# Avoid double chime when HUD already plays SFX for the currently open furnace.
	var hud_handles_sfx: bool = hud != null and bool(hud.get("_furnace_open")) and hud.get("_furnace_pos") == wpos
	if not hud_handles_sfx and audio_manager != null and player != null:
		var ppos: Vector3 = player.global_position if player.is_inside_tree() else player.position
		if ppos.distance_squared_to(Vector3(wpos) + Vector3(0.5, 0.5, 0.5)) <= 256.0:
			audio_manager.play_craft(false)


func _on_forge_completed(_wpos: Vector3i, _out_id: int, rarity: int, _passive_id: int) -> void:
	# HudController plays craft SFX when hud.audio_manager is wired; only fall back here if unset.
	if audio_manager != null and (hud == null or hud.get("audio_manager") == null):
		audio_manager.play_craft(rarity >= _Items.RARITY_LANGKA)


func _on_mining_hit(bid: int) -> void:
	if audio_manager != null:
		audio_manager.play_mine_hit()
	if held_viewmodel != null:
		held_viewmodel.trigger_swing()
	if effects_manager != null and interactor != null:
		var mb: Variant = interactor.get("_mining_block")
		if mb is Vector3i:
			effects_manager.spawn_block_burst(mb, _block_particle_color(bid), 4)


func _on_block_placed(bid: int, pos: Vector3i) -> void:
	if audio_manager != null:
		audio_manager.play_place()
	if held_viewmodel != null:
		held_viewmodel.trigger_swing()
	if effects_manager != null and effects_manager.has_method("spawn_place_puff"):
		effects_manager.spawn_place_puff(pos, _block_particle_color(bid))


func _on_block_mined(bid: int, pos: Vector3i) -> void:
	_last_break_pos = pos
	_has_last_break_pos = true
	_camera_recoil = minf(CAMERA_RECOIL_MAX, _camera_recoil + CAMERA_RECOIL_KICK)
	if audio_manager != null:
		audio_manager.play_break()
	if held_viewmodel != null:
		held_viewmodel.trigger_swing()
	if effects_manager != null:
		effects_manager.spawn_block_burst(pos, _block_particle_color(bid), 10)


func _on_water_bottled(wpos: Vector3i) -> void:
	if held_viewmodel != null and held_viewmodel.has_method("trigger_scoop"):
		held_viewmodel.trigger_scoop()
	if effects_manager != null:
		effects_manager.spawn_water_splash(wpos)
	if audio_manager != null:
		audio_manager.play_drink()


func _on_water_drunk() -> void:
	if audio_manager != null:
		audio_manager.play_drink()
	if held_viewmodel != null:
		held_viewmodel.trigger_consume()
	if effects_manager != null and interactor != null:
		var liq_hit: Variant = interactor.get("_current_liquid_hit")
		if liq_hit is Dictionary and bool(liq_hit.get("hit", false)) and int(liq_hit.get("block_id", _Blocks.UDARA)) == _Blocks.AIR:
			var wpos: Variant = liq_hit.get("block", Vector3i.ZERO)
			if wpos is Vector3i:
				effects_manager.spawn_water_splash(wpos)


func _on_cooking_done(wpos: Vector3i) -> void:
	if effects_manager != null:
		effects_manager.spawn_cook_burst(wpos)
	if audio_manager != null:
		audio_manager.play_craft(false)


func _on_station_interacted(_wpos: Vector3i, kind: String) -> void:
	if kind == "water":
		return
	if held_viewmodel != null:
		held_viewmodel.trigger_swing()


func _on_door_toggled(_wpos: Vector3i, _is_open: bool) -> void:
	if audio_manager != null and audio_manager.has_method("play_door_toggle"):
		audio_manager.play_door_toggle()


func _on_soil_tilled(wpos: Vector3i) -> void:
	if audio_manager != null and audio_manager.has_method("play_till_soil"):
		audio_manager.play_till_soil()
	if effects_manager != null and effects_manager.has_method("spawn_block_burst"):
		effects_manager.spawn_block_burst(wpos, _block_particle_color(_Blocks.TANAH), 6)


func _on_fluid_bucket_used(wpos: Vector3i, _is_pour: bool, liquid_id: int) -> void:
	if audio_manager != null and audio_manager.has_method("play_bucket_fluid"):
		audio_manager.play_bucket_fluid()
	if effects_manager != null and effects_manager.has_method("spawn_block_burst"):
		effects_manager.spawn_block_burst(wpos, _block_particle_color(liquid_id), 6)


func _on_mob_attacked_player(kind: int, damage: float, knockback: Vector3) -> void:
	if survival_stats == null or player == null:
		return
	var armor_mult: float = 1.0
	if inventory != null and inventory.has_method("get_equipment_modifiers"):
		var mods: Dictionary = inventory.get_equipment_modifiers()
		armor_mult = float(mods.get("combat_dmg_mult", 1.0))
	var blk: bool = bool(player.get("is_blocking"))
	var spec: Dictionary = _MobReg.get_spec(kind)
	var cause: String = str(spec.get("name", "Monster"))
	var dealt: float = float(survival_stats.apply_damage(damage * armor_mult, cause, false, blk))
	if dealt > 0.0:
		if not bool(player.get("is_dead")) and player.has_method("apply_knockback"):
			player.apply_knockback(knockback * (0.35 if blk else 1.0))
		if audio_manager != null:
			if blk and audio_manager.has_method("play_shield_block"):
				audio_manager.play_shield_block()
			elif audio_manager.has_method("play_player_hurt"):
				audio_manager.play_player_hurt()


func _on_mob_died(kind: int, world_pos: Vector3, drops: Array) -> void:
	var drop_cell := Vector3i(floori(world_pos.x), floori(world_pos.y + 0.4), floori(world_pos.z))
	if dropped_item_manager != null and dropped_item_manager.has_method("spawn_drop"):
		for entry in drops:
			if entry is Dictionary:
				var item_id: int = int(entry.get("item_id", 0))
				var cnt: int = int(entry.get("count", 0))
				if item_id > 0 and cnt > 0:
					dropped_item_manager.spawn_drop(drop_cell, item_id, cnt, 0, 0)
	if effects_manager != null and effects_manager.has_method("spawn_block_burst"):
		var burst_bid: int = _Blocks.BATU_BARA if kind == _MobReg.BARA_API else _Blocks.BLOK_TULANG
		effects_manager.spawn_block_burst(drop_cell, _block_particle_color(burst_bid), 10)
	if audio_manager != null and audio_manager.has_method("play_mob_death"):
		audio_manager.play_mob_death()


func _on_mob_hit(_kind: int, world_pos: Vector3, _killed: bool) -> void:
	if audio_manager != null and audio_manager.has_method("play_hit_mob"):
		audio_manager.play_hit_mob()
	if effects_manager != null and effects_manager.has_method("spawn_block_burst"):
		var cell := Vector3i(floori(world_pos.x), floori(world_pos.y), floori(world_pos.z))
		effects_manager.spawn_block_burst(cell, _block_particle_color(_Blocks.BATU), 5)


func _on_sleep_requested(_wpos: Vector3i) -> void:
	if day_night != null and day_night.has_method("skip_to_morning"):
		day_night.skip_to_morning()
	if survival_stats != null:
		survival_stats.hp = minf(100.0, survival_stats.hp + 30.0)
		survival_stats.stamina = 100.0
		survival_stats.stats_changed.emit()
	if hud != null and day_night != null:
		hud.show_toast_message("Selamat pagi! Hari ke-%d" % int(day_night.day_count))


func _on_player_died(cause: String) -> void:
	if hud != null and hud.has_method("show_death_screen"):
		hud.show_death_screen(cause)


func _on_respawn_confirmed(drop_inv: bool) -> void:
	if player == null:
		return
	var death_pos: Vector3 = player.position
	var dropped: Array[Dictionary] = player.confirm_respawn(drop_inv)
	if drop_inv and dropped_item_manager != null and dropped_item_manager.has_method("spawn_drop"):
		var drop_cell := Vector3i(floori(death_pos.x), floori(death_pos.y + 0.5), floori(death_pos.z))
		for item in dropped:
			var bid: int = int(item.get("block_id", 0))
			var cnt: int = int(item.get("count", 0))
			if bid > 0 and cnt > 0:
				dropped_item_manager.spawn_drop(
					drop_cell,
					bid,
					cnt,
					int(item.get("rarity", 0)),
					int(item.get("passive_id", 0))
				)


func _on_player_landed_from_fall(_fall_distance: float, damage_dealt: float) -> void:
	if damage_dealt > 0.0 and audio_manager != null and audio_manager.has_method("play_player_hurt"):
		audio_manager.play_player_hurt()


static func _block_particle_color(block_id: int) -> Color:
	match block_id:
		_Blocks.KAYU_TROPIS, _Blocks.KAYU_KELAPA, _Blocks.KAYU_AKASIA, _Blocks.PAPAN_KAYU, _Blocks.PAPAN_KELAPA, _Blocks.PAPAN_AKASIA, _Blocks.PETI_KAYU, _Blocks.MEJA_TEMPA, _Blocks.DINDING_BILIK, _Blocks.OBOR_BAMBU, _Blocks.PINTU_KAYU, _Blocks.PAGAR_KAYU, _Blocks.LEMPENG_KAYU:
			return Color(0.56, 0.36, 0.20, 1.0)
		_Blocks.DAUN_TROPIS, _Blocks.DAUN_KELAPA, _Blocks.DAUN_AKASIA, _Blocks.BAMBU, _Blocks.RUMPUT, _Blocks.RUMPUT_RAWA, _Blocks.PADI_LIAR, _Blocks.TANGGA_BAMBU, _Blocks.PADI_1, _Blocks.PADI_2, _Blocks.BIBIT_POHON:
			return Color(0.28, 0.58, 0.24, 1.0)
		_Blocks.RUMPUT_KERING, _Blocks.SEMAK_KERING, _Blocks.ATAP_RUMBIA, _Blocks.PASIR, _Blocks.PADI_3:
			return Color(0.76, 0.64, 0.36, 1.0)
		_Blocks.BATA_TANAH_LIAT:
			return Color(0.72, 0.38, 0.24, 1.0)
		_Blocks.TANAH, _Blocks.TANAH_SUBUR, _Blocks.LUMPUR, _Blocks.TANAH_LIAT, _Blocks.BUAH_KELAPA, _Blocks.TANAH_GARAPAN, _Blocks.TANAH_GARAPAN_BASAH:
			return Color(0.50, 0.34, 0.22, 1.0)
		_Blocks.BATU, _Blocks.KERIKIL, _Blocks.BATU_VULKANIK, _Blocks.ABU_VULKANIK, _Blocks.TUNGKU, _Blocks.BATU_CANDI, _Blocks.LEMPENG_BATU, _Blocks.TANGGA_BLOK:
			return Color(0.52, 0.52, 0.54, 1.0)
		_Blocks.BATU_BARA, _Blocks.OBSIDIAN:
			return Color(0.18, 0.16, 0.22, 1.0)
		_Blocks.BIJIH_TEMBAGA:
			return Color(0.80, 0.46, 0.24, 1.0)
		_Blocks.BIJIH_BESI:
			return Color(0.74, 0.64, 0.52, 1.0)
		_Blocks.BATU_PUSAKA:
			return Color(0.95, 0.78, 0.24, 1.0)
		_Blocks.AIR:
			return Color(0.24, 0.60, 0.92, 0.9)
		_Blocks.KACA:
			return Color(0.72, 0.90, 0.96, 0.85)
		_Blocks.API_UNGGUN, _Blocks.LAVA:
			return Color(0.96, 0.52, 0.18, 1.0)
		_Blocks.BLOK_TULANG:
			return Color(0.86, 0.82, 0.72, 1.0)
		_:
			return Color(0.58, 0.55, 0.50, 1.0)


func _on_skill_leveled_up(skill_id: int, new_level: int) -> void:
	if hud != null:
		hud.show_toast_message("Skill %s naik ke Lv %d!" % [_Skills.get_skill_name(skill_id), new_level])
	if audio_manager != null:
		audio_manager.play_craft(true)


func _world_refs() -> Dictionary:
	return {
		"chunk_manager": chunk_manager,
		"block_physics": block_physics,
		"station_store": station_store,
		"block_meta_store": block_meta_store,
		"crop_manager": crop_manager,
		"dropped_item_manager": dropped_item_manager,
		"mob_manager": mob_manager,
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
	if int(loaded.data.get("version", -1)) == _Save.SAVE_VERSION:
		if hud != null and hud.has_method("reset_session_ui"):
			# Reset UI & pending forge deliveries before inventory.from_dict() emits inventory_changed.
			hud.reset_session_ui()
		if mob_manager != null and mob_manager.has_method("reset_all"):
			mob_manager.reset_all()
		if block_meta_store != null and block_meta_store.has_method("clear_all"):
			block_meta_store.clear_all()
		if crop_manager != null and crop_manager.has_method("reset_all"):
			crop_manager.reset_all()
	var applied: bool = _Save.apply_state_dict(loaded.data, _world_refs())
	if applied:
		_camera_recoil = 0.0
		_has_last_break_pos = false
	if applied and effects_manager != null and effects_manager.has_method("reset_all"):
		effects_manager.reset_all()
	if applied and held_viewmodel != null and held_viewmodel.has_method("reset_state"):
		held_viewmodel.reset_state()
	if applied and hud != null:
		hud.show_toast_message("Dunia tersimpan dimuat!")
	return applied


func start_new_world(custom_seed: int = -1) -> void:
	var next_seed: int = custom_seed if custom_seed >= 0 else _seed_rng.randi_range(100, 999999)
	_camera_recoil = 0.0
	_has_last_break_pos = false
	if hud != null and hud.has_method("reset_session_ui"):
		hud.reset_session_ui()
	if effects_manager != null and effects_manager.has_method("reset_all"):
		effects_manager.reset_all()
	if dropped_item_manager != null and dropped_item_manager.has_method("reset_all"):
		dropped_item_manager.reset_all()
	if mob_manager != null and mob_manager.has_method("reset_all"):
		mob_manager.reset_all()
	if block_physics != null and block_physics.has_method("clear_queues"):
		block_physics.clear_queues()
	if station_store != null and station_store.has_method("clear_all"):
		station_store.clear_all()
	if block_meta_store != null and block_meta_store.has_method("clear_all"):
		block_meta_store.clear_all()
	if crop_manager != null and crop_manager.has_method("reset_all"):
		crop_manager.reset_all()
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
	var abs_path: String = ProjectSettings.globalize_path("res://assets/textures/atlas_padded.png")
	if FileAccess.file_exists(abs_path):
		var img := Image.new()
		if img.load(abs_path) == OK:
			return ImageTexture.create_from_image(img)
	if ResourceLoader.exists("res://assets/textures/atlas_padded.png"):
		var res := load("res://assets/textures/atlas_padded.png")
		if res is Texture2D:
			return res
	return null
