extends Node3D

@onready var chunk_manager: Node3D = $ChunkManager
@onready var block_physics: Node = $BlockPhysics
@onready var player: CharacterBody3D = $Player
@onready var inventory: Node = $Player/Inventory
@onready var interactor: Node3D = $Player/VoxelInteractor
@onready var survival_stats: Node = $Player/SurvivalStats
@onready var hud: CanvasLayer = $Hud


func _ready() -> void:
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
		block_physics.blocks_harvested.connect(inventory.add_item)
	if inventory != null and survival_stats != null:
		inventory.creative_toggled.connect(survival_stats.set_creative_mode)
	if interactor != null and hud != null and interactor.has_signal("interaction_feedback"):
		interactor.interaction_feedback.connect(hud.show_toast_message)
	if player != null and hud != null and player.has_signal("respawned"):
		player.respawned.connect(hud.show_toast_message)

	player.spawn_in_world()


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
