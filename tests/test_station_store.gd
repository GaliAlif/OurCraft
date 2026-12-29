extends Node

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")
const _Save := preload("res://scripts/core/save_manager.gd")
const _Inventory := preload("res://scripts/player/inventory.gd")
const _ChunkManager := preload("res://scripts/world/chunk_manager.gd")
const _StationStore := preload("res://scripts/world/station_store.gd")


func test_chest_partial_merge_metadata_and_nonempty() -> String:
	var store := _StationStore.new()
	var inv := _Inventory.new()
	add_child(store)
	add_child(inv)

	var pos := Vector3i(4, 30, 4)
	var changed_count := [0]
	store.chest_changed.connect(func(wp: Vector3i) -> void:
		if wp == pos:
			changed_count[0] = int(changed_count[0]) + 1
	)

	if store.is_chest_nonempty(pos):
		store.queue_free(); inv.queue_free()
		return "New chest must be empty"

	inv.add_item(_Blocks.BATU, 40)
	inv.swap_slots(0, 1)
	inv.add_item(_Blocks.BATU, 40)
	inv.add_item(_Items.BELIUNG_PUSAKA, 1, _Items.RARITY_PUSAKA, _Items.PASSIVE_BELIUNG_BARA)

	if not store.transfer_inv_to_chest(pos, inv, 0):
		store.queue_free(); inv.queue_free()
		return "Failed transfer slot 0 -> chest"
	if not store.transfer_inv_to_chest(pos, inv, 1):
		store.queue_free(); inv.queue_free()
		return "Failed transfer slot 1 -> chest"
	if not store.transfer_inv_to_chest(pos, inv, 2):
		store.queue_free(); inv.queue_free()
		return "Failed transfer gear -> chest"

	var slots: Array[Dictionary] = store.get_chest_slots(pos)
	var merged_ok: bool = (
		slots.size() == 16
		and int(slots[0].id) == _Blocks.BATU and int(slots[0].count) == 64
		and int(slots[1].id) == _Blocks.BATU and int(slots[1].count) == 16
		and int(slots[2].id) == _Items.BELIUNG_PUSAKA
		and int(slots[2].rarity) == _Items.RARITY_PUSAKA
		and int(slots[2].passive) == _Items.PASSIVE_BELIUNG_BARA
		and store.is_chest_nonempty(pos)
	)
	if not merged_ok:
		store.queue_free(); inv.queue_free()
		return "Chest partial merge or gear metadata failed: %s" % [slots.slice(0, 3)]

	# Fill every inventory slot except slot 0 which holds 50 BATU -> partial chest->inv merge (14 moved, 50 left).
	inv.add_item(_Blocks.BATU, 50)
	for i in range(1, 32):
		inv.add_item(_Items.TABUNG_AIR, 1)
	if not store.transfer_chest_to_inv(pos, 0, inv):
		store.queue_free(); inv.queue_free()
		return "Expected partial merge from chest slot 0 to inv"
	var after_partial: Array[Dictionary] = store.get_chest_slots(pos)
	var partial_ok: bool = int(inv.get_slot(0).count) == 64 and int(after_partial[0].count) == 50

	# Clear inventory and pull gear back -> verify rarity & passive preserved.
	inv.clear_all()
	store.transfer_chest_to_inv(pos, 2, inv)
	var got_gear: Dictionary = inv.get_slot(0)
	var gear_ok: bool = (
		int(got_gear.block_id) == _Items.BELIUNG_PUSAKA
		and int(got_gear.rarity) == _Items.RARITY_PUSAKA
		and int(got_gear.passive_id) == _Items.PASSIVE_BELIUNG_BARA
	)

	store.transfer_chest_to_inv(pos, 0, inv)
	store.transfer_chest_to_inv(pos, 1, inv)
	var empty_after: bool = not store.is_chest_nonempty(pos)

	store.queue_free(); inv.queue_free()
	if not partial_ok:
		return "Partial chest->inv merge mismatch"
	if not gear_ok:
		return "Gear rarity/passive lost on chest roundtrip: %s" % [got_gear]
	if not empty_after:
		return "Chest should report empty after all items removed"
	if int(changed_count[0]) < 6:
		return "Expected chest_changed emitted on each transfer, got %d" % int(changed_count[0])
	return "OK"


func test_furnace_smelt_fuel_burn_and_lit_transitions() -> String:
	var store := _StationStore.new()
	var inv := _Inventory.new()
	add_child(store)
	add_child(inv)

	var r_ok: bool = (
		int(store.get_smelt_recipe(_Blocks.BIJIH_TEMBAGA).out_id) == _Items.BATANGAN_TEMBAGA
		and is_equal_approx(float(store.get_smelt_recipe(_Blocks.BIJIH_TEMBAGA).time), 8.0)
		and int(store.get_smelt_recipe(_Blocks.BIJIH_BESI).out_id) == _Items.BATANGAN_BESI
		and is_equal_approx(float(store.get_smelt_recipe(_Blocks.BIJIH_BESI).time), 10.0)
		and int(store.get_smelt_recipe(_Blocks.PASIR).out_id) == _Blocks.KACA
		and is_equal_approx(float(store.get_smelt_recipe(_Blocks.PASIR).time), 5.0)
		and int(store.get_smelt_recipe(_Blocks.TANAH_LIAT).out_id) == _Blocks.BATA_TANAH_LIAT
		and int(store.get_smelt_recipe(_Blocks.TANAH_LIAT).out_qty) == 2
		and is_equal_approx(float(store.get_smelt_recipe(_Blocks.TANAH_LIAT).time), 6.0)
		and int(store.get_smelt_recipe(_Blocks.PADI_LIAR).out_id) == _Blocks.NASI_PANGGANG
		and is_equal_approx(float(store.get_smelt_recipe(_Blocks.PADI_LIAR).time), 4.0)
		and is_equal_approx(store.get_fuel_duration(_Blocks.BATU_BARA), 60.0)
		and is_equal_approx(store.get_fuel_duration(_Blocks.KAYU_TROPIS), 18.0)
		and is_equal_approx(store.get_fuel_duration(_Blocks.PAPAN_KELAPA), 12.0)
		and is_equal_approx(store.get_fuel_duration(_Items.TONGKAT), 6.0)
	)
	if not r_ok:
		store.queue_free(); inv.queue_free()
		return "Furnace recipe or fuel duration table mismatch"

	var pos := Vector3i(2, 30, 3)
	var lit_events: Array = []
	var ready_events: Array = []
	store.furnace_lit_changed.connect(func(wp: Vector3i, lit: bool) -> void:
		lit_events.append([wp, lit])
	)
	store.furnace_output_ready.connect(func(wp: Vector3i, item_id: int) -> void:
		ready_events.append([wp, item_id])
	)

	# Fuel alone with empty input must NOT consume fuel or ignite.
	inv.add_item(_Blocks.BATU_BARA, 1)
	if not store.insert_furnace_fuel(pos, inv, 0):
		store.queue_free(); inv.queue_free()
		return "Failed inserting fuel"
	store.tick_furnaces(5.0)
	if store.is_furnace_lit(pos) or int(store.get_furnace(pos).fuel_cnt) != 1:
		store.queue_free(); inv.queue_free()
		return "Fuel must NOT burn when input is empty and furnace is unlit"

	# Add 1 BIJIH_BESI -> tick 10s smelts 1 BATANGAN_BESI, 50s fuel left.
	inv.add_item(_Blocks.BIJIH_BESI, 1)
	if not store.insert_furnace_input(pos, inv, 0):
		store.queue_free(); inv.queue_free()
		return "Failed inserting iron ore"
	store.tick_furnaces(10.0)
	var f1: Dictionary = store.get_furnace(pos)
	if int(f1.input_cnt) != 0 or int(f1.output_id) != _Items.BATANGAN_BESI or int(f1.output_cnt) != 1:
		store.queue_free(); inv.queue_free()
		return "Expected 1 BATANGAN_BESI after 10s tick, got %s" % [f1]
	if not store.is_furnace_lit(pos) or not is_equal_approx(float(f1.fuel_left), 50.0):
		store.queue_free(); inv.queue_free()
		return "Expected fuel_left=50 and lit=true, got %s" % [f1]

	# Fuel burns down even after input empties (ala Minecraft).
	store.tick_furnaces(20.0)
	if not store.is_furnace_lit(pos) or not is_equal_approx(float(store.get_furnace(pos).fuel_left), 30.0):
		store.queue_free(); inv.queue_free()
		return "Fuel must keep burning after input empties"

	store.tick_furnaces(30.0)
	var f_end: Dictionary = store.get_furnace(pos)
	if store.is_furnace_lit(pos) or not is_equal_approx(float(f_end.fuel_left), 0.0):
		store.queue_free(); inv.queue_free()
		return "Furnace must extinguish when fuel reaches 0"

	var taken: int = store.take_furnace_output(pos, inv)
	var inv_ingot: int = inv.count_item(_Items.BATANGAN_BESI)

	# Multi-fuel transition mid-tick: 1 BIJIH_BESI + 2 BAMBU (6s each) over 10s.
	var pos2 := Vector3i(5, 30, 5)
	inv.clear_all()
	inv.add_item(_Blocks.BIJIH_BESI, 1)
	inv.add_item(_Blocks.BAMBU, 2)
	store.insert_furnace_input(pos2, inv, 0)
	store.insert_furnace_fuel(pos2, inv, 1)
	store.tick_furnaces(10.0)
	var f2: Dictionary = store.get_furnace(pos2)

	store.queue_free(); inv.queue_free()
	if taken != 1 or inv_ingot != 1:
		return "Expected take_furnace_output=1, got taken=%d inv=%d" % [taken, inv_ingot]
	if lit_events.size() != 3 or lit_events[0] != [pos, true] or lit_events[1] != [pos, false] or lit_events[2] != [pos2, true]:
		return "Unexpected furnace_lit_changed sequence: %s" % [lit_events]
	if ready_events.size() != 2 or ready_events[0] != [pos, _Items.BATANGAN_BESI] or ready_events[1] != [pos2, _Items.BATANGAN_BESI]:
		return "Unexpected furnace_output_ready sequence: %s" % [ready_events]
	if int(f2.output_cnt) != 1 or not is_equal_approx(float(f2.fuel_left), 2.0):
		return "Multi-fuel tick mismatch: %s" % [f2]
	return "OK"


func test_furnace_clay_pauses_cleanly_at_output_63() -> String:
	var store := _StationStore.new()
	add_child(store)

	var pos := Vector3i(7, 30, 7)
	var pos_unlit := Vector3i(8, 30, 7)
	var ready_events: Array = []
	store.furnace_output_ready.connect(func(wp: Vector3i, item_id: int) -> void:
		ready_events.append([wp, item_id])
	)

	store.from_dict({
		"chests": {},
		"furnaces": {
			"7,30,7": {
				"input_id": _Blocks.TANAH_LIAT,
				"input_cnt": 2,
				"fuel_id": 0,
				"fuel_cnt": 0,
				"output_id": _Blocks.BATA_TANAH_LIAT,
				"output_cnt": 63,
				"fuel_left": 20.0,
				"fuel_max": 60.0,
				"progress": 3.0,
				"smelt_time": 6.0,
			},
			"8,30,7": {
				"input_id": _Blocks.TANAH_LIAT,
				"input_cnt": 1,
				"fuel_id": _Blocks.BATU_BARA,
				"fuel_cnt": 1,
				"output_id": _Blocks.BATA_TANAH_LIAT,
				"output_cnt": 63,
				"fuel_left": 0.0,
				"fuel_max": 0.0,
				"progress": 0.0,
				"smelt_time": 6.0,
			},
		},
	})

	store.tick_furnaces(12.0)
	var f_lit: Dictionary = store.get_furnace(pos)
	var f_unlit: Dictionary = store.get_furnace(pos_unlit)
	store.queue_free()

	if int(f_lit.output_cnt) != 63 or int(f_lit.input_cnt) != 2 or not is_equal_approx(float(f_lit.progress), 0.0):
		return "Clay smelt must pause safely at output=63 without consuming clay: %s" % [f_lit]
	if not is_equal_approx(float(f_lit.fuel_left), 8.0):
		return "Active fuel must still burn down while output is blocked: %s" % [f_lit]
	if int(f_unlit.fuel_cnt) != 1 or not is_equal_approx(float(f_unlit.fuel_left), 0.0):
		return "Unlit furnace must NOT consume fuel when output cannot accept x2 bricks: %s" % [f_unlit]
	if not ready_events.is_empty():
		return "No output_ready signal should emit when blocked at 63"
	return "OK"


func test_persistence_roundtrip_corrupt_and_old_save_compat() -> String:
	var path: String = "user://worlds/test_v11_stations.json"
	var cm := _ChunkManager.new()
	var store := _StationStore.new()
	var inv := _Inventory.new()
	add_child(cm)
	add_child(store)
	add_child(inv)
	cm.world_seed = 2026
	cm.render_distance = 3
	cm.initialize_spawn()

	var cpos := Vector3i(4, 31, 4)
	var fpos := Vector3i(5, 31, 4)
	inv.add_item(_Blocks.PAPAN_KAYU, 12)
	inv.add_item(_Items.SEKOP_PUSAKA, 1, _Items.RARITY_LANGKA, _Items.PASSIVE_RINGAN_TANGAN)
	store.transfer_inv_to_chest(cpos, inv, 0)
	store.transfer_inv_to_chest(cpos, inv, 1)

	inv.clear_all()
	inv.add_item(_Blocks.PASIR, 3)
	inv.add_item(_Blocks.KAYU_TROPIS, 1)
	store.insert_furnace_input(fpos, inv, 0)
	store.insert_furnace_fuel(fpos, inv, 1)
	store.tick_furnaces(2.5)

	var state: Dictionary = _Save.build_state_dict({"chunk_manager": cm, "station_store": store})
	var res: Dictionary = _Save.save_world(state, path)
	if not bool(res.ok):
		cm.queue_free(); store.queue_free(); inv.queue_free()
		return "save_world failed: %s" % [res]

	var loaded: Dictionary = _Save.load_world(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not bool(loaded.ok):
		cm.queue_free(); store.queue_free(); inv.queue_free()
		return "load_world failed: %s" % [loaded]

	var store2 := _StationStore.new()
	add_child(store2)
	var applied: bool = _Save.apply_state_dict(loaded.data, {"chunk_manager": cm, "station_store": store2})
	var cs2: Array[Dictionary] = store2.get_chest_slots(cpos)
	var fs2: Dictionary = store2.get_furnace(fpos)

	var rt_ok: bool = (
		applied
		and int(cs2[0].id) == _Blocks.PAPAN_KAYU and int(cs2[0].count) == 12
		and int(cs2[1].id) == _Items.SEKOP_PUSAKA and int(cs2[1].rarity) == _Items.RARITY_LANGKA
		and int(cs2[1].passive) == _Items.PASSIVE_RINGAN_TANGAN
		and int(fs2.input_id) == _Blocks.PASIR and int(fs2.input_cnt) == 3
		and is_equal_approx(float(fs2.fuel_left), 15.5)
		and is_equal_approx(float(fs2.progress), 2.5)
		and store2.is_furnace_lit(fpos)
	)

	# Old save lacking "chests" and "furnaces" keys must load cleanly and clear prior stations.
	var old_save: Dictionary = loaded.data.duplicate(true)
	old_save.erase("chests")
	old_save.erase("furnaces")
	var old_ok: bool = _Save.apply_state_dict(old_save, {"chunk_manager": cm, "station_store": store2})
	var cleared_ok: bool = not store2.is_chest_nonempty(cpos) and not store2.is_furnace_lit(fpos)

	# Corrupt dict entries must be ignored safely without crash or invalid stacks.
	store2.from_dict({
		"chests": {
			"bad_key": [],
			"1,999,1": [{"id": _Blocks.BATU, "count": 4, "rarity": 0, "passive": 0}],
			"2,30,2": [
				{"id": 999, "count": 10, "rarity": 0, "passive": 0},
				{"id": _Items.TABUNG_AIR, "count": 99, "rarity": 2, "passive": 4},
			],
		},
		"furnaces": {
			"bad": {},
			"3,30,3": {"input_id": _Blocks.BATU, "input_cnt": 5, "fuel_id": _Blocks.PASIR, "fuel_cnt": 2, "output_id": _Blocks.BATU, "output_cnt": 999, "fuel_left": -3.0},
		},
	})
	var corrupt_chest: Array[Dictionary] = store2.get_chest_slots(Vector3i(2, 30, 2))
	var corrupt_furn: Dictionary = store2.get_furnace(Vector3i(3, 30, 3))

	cm.queue_free(); store.queue_free(); store2.queue_free(); inv.queue_free()
	if not rt_ok:
		return "Station save/load roundtrip mismatch: chest=%s furnace=%s" % [cs2.slice(0, 2), fs2]
	if not old_ok or not cleared_ok:
		return "Old save without chests/furnaces failed to load/clear cleanly"
	if int(corrupt_chest[0].id) != 0 or int(corrupt_chest[1].count) != 1 or int(corrupt_chest[1].rarity) != 0:
		return "Corrupt chest entry not sanitized: %s" % [corrupt_chest.slice(0, 2)]
	if int(corrupt_furn.input_id) != 0 or int(corrupt_furn.fuel_id) != 0 or int(corrupt_furn.output_cnt) != 64:
		return "Corrupt furnace entry not sanitized: %s" % [corrupt_furn]
	return "OK"


func test_chunk_manager_station_lights_torches_dirty_and_proxy_popin() -> String:
	var cm := _ChunkManager.new()
	var store := _StationStore.new()
	var inv := _Inventory.new()
	var trans_mat := StandardMaterial3D.new()
	var ec_mat := StandardMaterial3D.new()
	cm.world_seed = 1337
	cm.render_distance = 3
	cm.translucent_material = trans_mat
	cm.emissive_cutout_material = ec_mat
	cm.station_store = store
	add_child(cm)
	add_child(store)
	add_child(inv)
	cm.initialize_spawn()

	# Place 10 torches, 2 campfires, and 2 lit furnaces -> unified light pool capped at 8.
	for i in range(10):
		cm.set_block_world(Vector3i(2 + i, 40, 8), _Blocks.OBOR_BAMBU)
	cm.set_block_world(Vector3i(8, 40, 6), _Blocks.API_UNGGUN)
	cm.set_block_world(Vector3i(9, 40, 6), _Blocks.API_UNGGUN)
	var fp1 := Vector3i(8, 40, 10)
	var fp2 := Vector3i(9, 40, 10)
	cm.set_block_world(fp1, _Blocks.TUNGKU)
	cm.set_block_world(fp2, _Blocks.TUNGKU)
	inv.add_item(_Blocks.PASIR, 2)
	inv.add_item(_Blocks.BATU_BARA, 2)
	store.insert_furnace_input(fp1, inv, 0)
	store.insert_furnace_fuel(fp1, inv, 1)
	inv.clear_all()
	inv.add_item(_Blocks.PASIR, 2)
	inv.add_item(_Blocks.BATU_BARA, 2)
	store.insert_furnace_input(fp2, inv, 0)
	store.insert_furnace_fuel(fp2, inv, 1)
	store.tick_furnaces(0.5)

	cm.refresh_station_lights(Vector3(8.5, 40.5, 8.5))
	var active_lights: int = cm.get_active_station_light_count()
	var nearby_torches: Array[Vector3i] = cm.get_nearby_torch_positions(Vector3(8.5, 40.5, 8.5), 4)

	# lit_furnaces snapshot uses local coordinates in chunk (0,0).
	var lit_local: Dictionary = store.get_lit_furnaces_in_chunk(Vector2i.ZERO)
	var lit_ok: bool = lit_local.has(Vector3i(8, 40, 10)) and lit_local.has(Vector3i(9, 40, 10))

	# mark_furnace_visual_dirty marks owning chunk dirty.
	cm.clear_dirty_for_test()
	cm.mark_furnace_visual_dirty(fp1)
	var marked_dirty: bool = cm.has_dirty_chunk(Vector2i.ZERO)

	# emissive_cutout material uploaded onto chunk mesh when OBOR_BAMBU is present.
	cm.remesh_chunk_sync_for_test(Vector2i.ZERO, true)
	var mi0: MeshInstance3D = cm.get_chunk_node_for_test(Vector2i.ZERO)
	var has_ec_mat: bool = false
	if mi0 != null and mi0.mesh != null:
		for s in range(mi0.mesh.get_surface_count()):
			if mi0.mesh.surface_get_material(s) == ec_mat:
				has_ec_mat = true

	# Proxy material for KACA, skip for OBOR_BAMBU/SEMAK_KERING, and pop-in scale 0.85 -> 1.0.
	var kaca_mat_ok: bool = cm._material_for_proxy(_Blocks.KACA) == trans_mat
	var torch_pos := Vector3i(3, 42, 3)
	var bush_pos := Vector3i(4, 42, 3)
	var plank_pos := Vector3i(5, 42, 3)
	cm.set_block_world(torch_pos, _Blocks.OBOR_BAMBU, true)
	cm.set_block_world(bush_pos, _Blocks.SEMAK_KERING, true)
	var skip_ok: bool = not cm.has_placement_proxy_for_test(torch_pos) and not cm.has_placement_proxy_for_test(bush_pos)

	cm.set_block_world(plank_pos, _Blocks.PAPAN_KAYU, true)
	var proxy_node: Node3D = cm.get_node_or_null("Proxy_5_42_3") as Node3D
	var start_scale: float = proxy_node.scale.x if proxy_node != null else -1.0
	cm._process(0.12)
	var end_scale: float = proxy_node.scale.x if proxy_node != null else -1.0

	# reset_world rebuilds _torches from delta_snapshot.
	var torch_idx: int = _Math.local_to_index(6, 35, 6)
	cm.reset_world(1337, {"0,0": {str(torch_idx): _Blocks.OBOR_BAMBU}}, [])
	var rebuilt_torches: Array[Vector3i] = cm.get_nearby_torch_positions(Vector3(6.5, 35.5, 6.5), 4)

	cm.queue_free(); store.queue_free(); inv.queue_free()
	if active_lights != 8:
		return "Expected MAX_STATION_LIGHTS == 8 active lights, got %d" % active_lights
	if nearby_torches.size() != 4:
		return "Expected 4 nearby torches, got %d" % nearby_torches.size()
	if not lit_ok:
		return "Expected local lit furnace snapshot for chunk (0,0), got %s" % [lit_local]
	if not marked_dirty:
		return "mark_furnace_visual_dirty must mark chunk (0,0) dirty"
	if not has_ec_mat:
		return "Expected emissive_cutout_material bound to chunk surface for OBOR_BAMBU"
	if not kaca_mat_ok:
		return "KACA proxy must use translucent_material"
	if not skip_ok:
		return "Placement proxy must skip OBOR_BAMBU and SEMAK_KERING"
	if start_scale < 0.84 or start_scale > 0.86 or end_scale < 0.99:
		return "Proxy pop-in scale mismatch: start=%.3f end=%.3f" % [start_scale, end_scale]
	if rebuilt_torches.size() != 1 or rebuilt_torches[0] != Vector3i(6, 35, 6):
		return "reset_world must rebuild _torches from delta_snapshot, got %s" % [rebuilt_torches]
	return "OK"


func test_furnace_withdraw_input_and_fuel_full_partial_and_empty() -> String:
	var store := _StationStore.new()
	var inv := _Inventory.new()
	add_child(store)
	add_child(inv)

	var pos := Vector3i(10, 30, 10)
	inv.add_item(_Blocks.BIJIH_TEMBAGA, 10)
	inv.add_item(_Blocks.BATU_BARA, 4)
	if not store.insert_furnace_input(pos, inv, 0):
		store.queue_free(); inv.queue_free()
		return "Failed inserting furnace input"
	if not store.insert_furnace_fuel(pos, inv, 1):
		store.queue_free(); inv.queue_free()
		return "Failed inserting furnace fuel"
	store.tick_furnaces(3.0) # ignites 1 coal -> 3 left, progress=3.0

	# Partial withdrawal: fill all 32 slots except slot 0 has 60 BIJIH_TEMBAGA (space for 4).
	inv.add_item(_Blocks.BIJIH_TEMBAGA, 60)
	for i in range(1, 32):
		inv.add_item(_Items.TABUNG_AIR, 1)
	var partial_in: int = store.take_furnace_input(pos, inv)
	var f_mid: Dictionary = store.get_furnace(pos)
	var full_in: int = store.take_furnace_input(pos, inv)
	var full_fuel: int = store.take_furnace_fuel(pos, inv)

	# Clear bag -> withdraw remaining input (6) and fuel (3).
	inv.clear_all()
	var rest_in: int = store.take_furnace_input(pos, inv)
	var rest_fuel: int = store.take_furnace_fuel(pos, inv)
	var f_after: Dictionary = store.get_furnace(pos)
	var nonempty_after: bool = store.is_furnace_nonempty(pos)
	var got_ore: int = inv.count_item(_Blocks.BIJIH_TEMBAGA)
	var got_coal: int = inv.count_item(_Blocks.BATU_BARA)

	# Unlit furnace should prune completely once input & fuel are withdrawn.
	var pos2 := Vector3i(11, 30, 11)
	inv.clear_all()
	inv.add_item(_Blocks.PASIR, 2)
	inv.add_item(_Blocks.BAMBU, 1)
	store.insert_furnace_input(pos2, inv, 0)
	store.insert_furnace_fuel(pos2, inv, 1)
	var taken_sand: int = store.take_furnace_input(pos2, inv)
	var taken_bamboo: int = store.take_furnace_fuel(pos2, inv)
	var pruned_ok: bool = (not store.is_furnace_nonempty(pos2)) and (not store._furnaces.has(pos2))

	store.queue_free(); inv.queue_free()
	if partial_in != 4 or int(f_mid.input_cnt) != 6 or int(f_mid.input_id) != _Blocks.BIJIH_TEMBAGA or not is_equal_approx(float(f_mid.progress), 3.0):
		return "Partial input withdrawal mismatch: partial=%d f_mid=%s" % [partial_in, f_mid]
	if full_in != 0 or full_fuel != 0:
		return "Full inventory must return 0 on input/fuel withdraw, got in=%d fuel=%d" % [full_in, full_fuel]
	if rest_in != 6 or rest_fuel != 3 or got_ore != 6 or got_coal != 3:
		return "Remaining withdrawal mismatch: in=%d fuel=%d ore=%d coal=%d" % [rest_in, rest_fuel, got_ore, got_coal]
	if int(f_after.input_id) != 0 or int(f_after.input_cnt) != 0 or float(f_after.progress) != 0.0 or float(f_after.smelt_time) != 0.0:
		return "Emptying input must reset input_id/progress/smelt_time: %s" % [f_after]
	if int(f_after.fuel_id) != 0 or int(f_after.fuel_cnt) != 0 or nonempty_after:
		return "Emptying fuel must clear fuel_id and allow breaking Tungku: %s nonempty=%s" % [f_after, str(nonempty_after)]
	if taken_sand != 2 or taken_bamboo != 1 or not pruned_ok:
		return "Unlit furnace withdrawal/pruning failed (sand=%d, bamboo=%d, pruned=%s)" % [taken_sand, taken_bamboo, str(pruned_ok)]
	return "OK"
