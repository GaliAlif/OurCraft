extends SceneTree

const TEST_FILES: Array[String] = [
	"res://tests/test_voxel_math.gd",
	"res://tests/test_chunk_data.gd",
	"res://tests/test_world_gen.gd",
	"res://tests/test_biomes_and_flora.gd",
	"res://tests/test_chunk_mesher.gd",
	"res://tests/test_chunk_manager.gd",
	"res://tests/test_block_physics.gd",
	"res://tests/test_inventory.gd",
	"res://tests/test_voxel_interactor.gd",
	"res://tests/test_player_controller.gd",
	"res://tests/test_day_night_and_weather.gd",
	"res://tests/test_survival_stats.gd",
	"res://tests/test_item_catalog.gd",
	"res://tests/test_skills_and_equipment.gd",
	"res://tests/test_recipe_registry.gd",
	"res://tests/test_save_manager.gd",
	"res://tests/test_audio_manager.gd",
	"res://tests/test_hud_m4.gd",
	"res://tests/test_item_assets.gd",
	"res://tests/test_item_mesh_builder.gd",
	"res://tests/test_held_item_viewmodel.gd",
	"res://tests/test_ui_assets.gd",
	"res://tests/test_station_store.gd",
	"res://tests/test_effects_manager.gd",
	"res://tests/test_dropped_item_manager.gd",
	"res://tests/test_v1_3_assets_and_catalog.gd",
	"res://tests/test_v1_4_assets_and_catalog.gd",
	"res://tests/test_mob_manager.gd",
	"res://tests/test_block_meta_store.gd",
	"res://tests/test_crop_manager.gd",
]


func _initialize() -> void:
	var passed: int = 0
	var failed: int = 0

	for path in TEST_FILES:
		var script: GDScript = load(path) as GDScript
		if script == null or not script.can_instantiate():
			printerr("FAIL load: %s" % path)
			failed += 1
			continue

		var suite: Object = script.new()
		if suite is Node:
			root.add_child(suite)

		for m in suite.get_method_list():
			var method_name: String = m.name
			if not method_name.begins_with("test_"):
				continue
			# Require explicit "OK" so runtime script errors (returning null/"") can never false-pass.
			var res: Variant = suite.call(method_name)
			if res is String and res == "OK":
				print("PASS %s::%s" % [path.get_file(), method_name])
				passed += 1
			else:
				printerr("FAIL %s::%s -> %s" % [path.get_file(), method_name, str(res)])
				failed += 1

		if suite is Node:
			suite.queue_free()

	print("SUMMARY: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
