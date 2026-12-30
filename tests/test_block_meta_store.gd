extends Node

const BlockRegistryScript := preload("res://scripts/core/block_registry.gd")
const VoxelMathScript := preload("res://scripts/core/voxel_math.gd")
const ChunkManagerScript := preload("res://scripts/world/chunk_manager.gd")
const BlockMetaStoreScript := preload("res://scripts/world/block_meta_store.gd")


func test_door_pair_toggle_and_chunk_render_meta_isolation() -> String:
	var store = BlockMetaStoreScript.new()
	add_child(store)

	var bot := Vector3i(5, 20, 5)
	var top := Vector3i(5, 21, 5)
	var other_chunk_door := Vector3i(18, 22, 5) # chunk (1, 0), local (2, 22, 5)

	store.set_door(bot, false, 2, false)
	store.set_door(top, false, 2, true)
	store.set_door(other_chunk_door, true, 1, false)
	store.set_facing(Vector3i(3, 25, 4), 3)
	store.set_facing(Vector3i(19, 25, 4), 2)
	store.set_fluid_level(Vector3i(6, 20, 6), 4)
	store.set_fluid_level(Vector3i(20, 20, 6), 2)

	var res1: Dictionary = store.toggle_door(bot)
	if not bool(res1.get("ok", false)) or not bool(res1.get("open", false)):
		store.queue_free()
		return "toggle bottom door failed: %s" % [res1]
	if not store.is_door_open(bot) or not store.is_door_open(top):
		store.queue_free()
		return "expected both door halves open after toggling bottom"
	var pos_list: Array = res1.get("positions", [])
	if not pos_list.has(bot) or not pos_list.has(top):
		store.queue_free()
		return "expected toggle positions to contain both halves, got %s" % [pos_list]

	var res2: Dictionary = store.toggle_door(top)
	if not bool(res2.get("ok", false)) or bool(res2.get("open", true)):
		store.queue_free()
		return "toggle top door failed: %s" % [res2]
	if store.is_door_open(bot) or store.is_door_open(top):
		store.queue_free()
		return "expected both door halves closed after toggling top"

	var missing_res: Dictionary = store.toggle_door(Vector3i(99, 10, 99))
	if bool(missing_res.get("ok", true)):
		store.queue_free()
		return "toggling missing door must return ok=false"

	var meta: Dictionary = store.get_chunk_render_meta(Vector2i(0, 0))
	var doors: Dictionary = meta.get("doors", {})
	var facings: Dictionary = meta.get("facings", {})
	var fluids: Dictionary = meta.get("fluids", {})

	if not doors.has(bot) or not doors.has(top) or doors.size() != 2:
		store.queue_free()
		return "chunk (0,0) render meta doors mismatch: %s" % [doors]
	if doors.has(Vector3i(2, 22, 5)):
		store.queue_free()
		return "chunk (0,0) render meta leaked door from chunk (1,0)"
	if int(facings.get(Vector3i(3, 25, 4), -1)) != 3 or facings.size() != 1:
		store.queue_free()
		return "chunk (0,0) render meta facings mismatch: %s" % [facings]
	if int(fluids.get(Vector3i(6, 20, 6), -1)) != 4 or fluids.size() != 1:
		store.queue_free()
		return "chunk (0,0) render meta fluids mismatch: %s" % [fluids]

	# Mutating snapshot must not mutate live store.
	doors[bot]["open"] = true
	doors[bot]["facing"] = 0
	doors.erase(top)
	if store.is_door_open(bot) or int(store.get_door(bot).get("facing", -1)) != 2 or not store.has_door(top):
		store.queue_free()
		return "mutating get_chunk_render_meta snapshot mutated live store!"

	store.queue_free()
	return "OK"


func test_fluid_level_sparse_and_serialization_corrupt_filtering() -> String:
	var store = BlockMetaStoreScript.new()
	add_child(store)

	var p_source := Vector3i(2, 24, 2)
	var p_flow := Vector3i(3, 24, 2)
	store.set_fluid_level(p_source, 0)
	if store.get_fluid_level(p_source) != 0:
		store.queue_free()
		return "expected fluid level 0 for unset/source position"
	var d0: Dictionary = store.to_dict()
	if not (d0.get("fluids", {}) as Dictionary).is_empty():
		store.queue_free()
		return "set_fluid_level(p, 0) must keep sparse fluids map empty"

	store.set_fluid_level(p_flow, 3)
	if store.get_fluid_level(p_flow) != 3:
		store.queue_free()
		return "expected fluid level 3"

	store.set_door(Vector3i(-3, 18, 7), true, 9, false) # facing clamped to 3
	store.set_facing(Vector3i(8, 30, -2), 1)
	store.set_sapling_species(Vector3i(4, 25, 4), 2)

	var serialized: Dictionary = store.to_dict()
	var store2 = BlockMetaStoreScript.new()
	add_child(store2)

	# Inject corrupt entries before from_dict
	var corrupt: Dictionary = serialized.duplicate(true)
	corrupt["doors"]["bad_key"] = {"open": true, "facing": 1, "is_top": false}
	corrupt["doors"]["1,-1,1"] = {"open": true, "facing": 1, "is_top": false}
	corrupt["doors"]["1,%d,1" % VoxelMathScript.CHUNK_H] = {"open": true, "facing": 1, "is_top": false}
	corrupt["facings"]["1,2"] = 2
	corrupt["facings"]["5,10,5"] = NAN
	corrupt["saplings"]["7,80,7"] = 1
	corrupt["fluids"]["9,15,9"] = 0
	corrupt["fluids"]["10,15,10"] = -2
	corrupt["fluids"]["11,-5,11"] = 4

	store2.from_dict(corrupt)

	var door_rt: Dictionary = store2.get_door(Vector3i(-3, 18, 7))
	if not bool(door_rt.get("open", false)) or int(door_rt.get("facing", -1)) != 3 or bool(door_rt.get("is_top", true)):
		store.queue_free(); store2.queue_free()
		return "door round-trip mismatch: %s" % [door_rt]
	if store2.get_facing(Vector3i(8, 30, -2), -1) != 1:
		store.queue_free(); store2.queue_free()
		return "facing round-trip mismatch"
	if store2.get_sapling_species(Vector3i(4, 25, 4), -1) != 2:
		store.queue_free(); store2.queue_free()
		return "sapling round-trip mismatch"
	if store2.get_fluid_level(p_flow) != 3:
		store.queue_free(); store2.queue_free()
		return "fluid round-trip mismatch"

	if store2.has_door(Vector3i(1, -1, 1)) or store2.get_facing(Vector3i(5, 10, 5), -1) != -1:
		store.queue_free(); store2.queue_free()
		return "corrupt entries were not filtered on from_dict"
	if store2.get_fluid_level(Vector3i(9, 15, 9)) != 0 or store2.get_fluid_level(Vector3i(10, 15, 10)) != 0:
		store.queue_free(); store2.queue_free()
		return "fluid <= 0 must be skipped on from_dict"
	var rt_dict: Dictionary = store2.to_dict()
	if (rt_dict["doors"] as Dictionary).size() != 1 or (rt_dict["facings"] as Dictionary).size() != 1 or (rt_dict["saplings"] as Dictionary).size() != 1 or (rt_dict["fluids"] as Dictionary).size() != 1:
		store.queue_free(); store2.queue_free()
		return "corrupt entry count leaked into round-tripped dict: %s" % [rt_dict]

	store.queue_free()
	store2.queue_free()
	return "OK"


func test_chunk_manager_entity_solid_visual_dirty_and_no_non_cube_proxy() -> String:
	var store = BlockMetaStoreScript.new()
	var cm := ChunkManagerScript.new()
	cm.world_seed = 1337
	cm.render_distance = 3
	cm.collision_radius = 2
	cm.block_meta_store = store
	add_child(store)
	add_child(cm)
	cm.initialize_spawn()

	var non_cube_ids: Array[int] = [
		BlockRegistryScript.PINTU_KAYU,
		BlockRegistryScript.PAGAR_KAYU,
		BlockRegistryScript.LEMPENG_KAYU,
		BlockRegistryScript.TANGGA_BAMBU,
		BlockRegistryScript.TANGGA_BLOK,
		BlockRegistryScript.BIBIT_POHON,
	]
	for i in range(non_cube_ids.size()):
		var p := Vector3i(2 + i, 45, 4)
		cm.set_block_world(p, non_cube_ids[i], true)
		if cm.has_placement_proxy_for_test(p):
			cm.queue_free(); store.queue_free()
			return "non-cube/climbable/crop block id=%d must NOT spawn placement proxy" % non_cube_ids[i]

	var stone_pos := Vector3i(2, 46, 6)
	cm.set_block_world(stone_pos, BlockRegistryScript.BATU, true)
	if not cm.has_placement_proxy_for_test(stone_pos):
		cm.queue_free(); store.queue_free()
		return "BATU must still spawn placement proxy when immediate=true"

	var door_pos := Vector3i(2, 45, 4)
	store.set_door(door_pos, false, 0, false)
	if not cm.is_block_solid_for_entity(door_pos):
		cm.queue_free(); store.queue_free()
		return "closed PINTU_KAYU must be solid for entity"
	store.toggle_door(door_pos)
	if cm.is_block_solid_for_entity(door_pos):
		cm.queue_free(); store.queue_free()
		return "open PINTU_KAYU must NOT be solid for entity"

	cm.clear_dirty_for_test()
	var coord := Vector2i(0, 0)
	var ver_before: int = cm.get_chunk_version_for_test(coord)
	cm.mark_block_visual_dirty(door_pos, false)
	if cm.get_chunk_version_for_test(coord) <= ver_before:
		cm.queue_free(); store.queue_free()
		return "mark_block_visual_dirty must increment chunk version"
	if not cm.has_dirty_chunk(coord):
		cm.queue_free(); store.queue_free()
		return "mark_block_visual_dirty(pos, false) must mark chunk dirty"

	cm.set_block_world(door_pos, BlockRegistryScript.UDARA)
	if store.has_door(door_pos):
		cm.queue_free(); store.queue_free()
		return "breaking PINTU_KAYU must clear door metadata"

	cm.queue_free()
	store.queue_free()
	return "OK"
