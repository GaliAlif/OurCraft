extends Node

const BlockRegistryScript := preload("res://scripts/core/block_registry.gd")
const VoxelMathScript := preload("res://scripts/core/voxel_math.gd")
const WorldGenScript := preload("res://scripts/world/world_gen.gd")
const ChunkManagerScript := preload("res://scripts/world/chunk_manager.gd")
const BlockMetaStoreScript := preload("res://scripts/world/block_meta_store.gd")
const CropManagerScript := preload("res://scripts/world/crop_manager.gd")


func _setup_world() -> Dictionary:
	var store = BlockMetaStoreScript.new()
	var cm := ChunkManagerScript.new()
	cm.world_seed = 1337
	cm.render_distance = 3
	cm.collision_radius = 2
	cm.block_meta_store = store
	var crops = CropManagerScript.new()
	crops.chunk_manager = cm
	crops.block_meta_store = store
	add_child(store)
	add_child(cm)
	add_child(crops)
	cm.initialize_spawn()
	return {"store": store, "cm": cm, "crops": crops}


func _teardown_world(ctx: Dictionary) -> void:
	for k in ["crops", "cm", "store"]:
		var n = ctx.get(k, null)
		if n != null and is_instance_valid(n):
			n.queue_free()


func _clear_pad(cm: ChunkManager, x0: int, x1: int, z0: int, z1: int, floor_y: int, top_y: int) -> void:
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			cm.set_block_world(Vector3i(x, floor_y - 1, z), BlockRegistryScript.BATU)
			cm.set_block_world(Vector3i(x, floor_y, z), BlockRegistryScript.TANAH)
			for y in range(floor_y + 1, top_y + 1):
				cm.set_block_world(Vector3i(x, y, z), BlockRegistryScript.UDARA)


func test_farmland_hydration_radius_and_solid_above_revert() -> String:
	var ctx := _setup_world()
	var cm: ChunkManager = ctx.cm
	var crops = ctx.crops
	_clear_pad(cm, 1, 14, 1, 14, 44, 52)

	var water_same := Vector3i(4, 44, 4)
	var water_below := Vector3i(2, 43, 12)
	cm.set_block_world(water_same, BlockRegistryScript.AIR)
	cm.set_block_world(water_below, BlockRegistryScript.AIR)

	var near_farm := Vector3i(8, 44, 4) # dx=4, dz=0, dy=0 -> hydrated
	var diag_farm := Vector3i(8, 44, 8) # dx=4, dz=4, dy=0 -> hydrated
	var below_water_farm := Vector3i(2, 44, 12) # dy=-1 water -> hydrated
	var far_farm := Vector3i(9, 44, 4) # dx=5 -> dry

	for p in [near_farm, diag_farm, below_water_farm, far_farm]:
		cm.set_block_world(p, BlockRegistryScript.TANAH_GARAPAN)
		if not crops.register_farmland(p):
			_teardown_world(ctx)
			return "register_farmland failed for %s" % [p]

	crops.step_tick(1.0)

	if cm.get_block_world(near_farm) != BlockRegistryScript.TANAH_GARAPAN_BASAH:
		_teardown_world(ctx)
		return "expected near_farm at distance 4 to hydrate, got %d" % cm.get_block_world(near_farm)
	if cm.get_block_world(diag_farm) != BlockRegistryScript.TANAH_GARAPAN_BASAH:
		_teardown_world(ctx)
		return "expected diag_farm at (4,0,4) to hydrate, got %d" % cm.get_block_world(diag_farm)
	if cm.get_block_world(below_water_farm) != BlockRegistryScript.TANAH_GARAPAN_BASAH:
		_teardown_world(ctx)
		return "expected below_water_farm (dy=-1) to hydrate, got %d" % cm.get_block_world(below_water_farm)
	if cm.get_block_world(far_farm) != BlockRegistryScript.TANAH_GARAPAN:
		_teardown_world(ctx)
		return "expected far_farm at distance 5 to stay dry, got %d" % cm.get_block_world(far_farm)

	# Drying when water is removed.
	cm.set_block_world(water_same, BlockRegistryScript.TANAH)
	crops.step_tick(1.0)
	if cm.get_block_world(near_farm) != BlockRegistryScript.TANAH_GARAPAN:
		_teardown_world(ctx)
		return "expected near_farm to dry back to TANAH_GARAPAN after water removal"

	# Placing solid block directly above reverts farmland to TANAH and untracks it.
	var count_before: int = crops.get_tracked_count()
	cm.set_block_world(near_farm + Vector3i.UP, BlockRegistryScript.BATU)
	crops.step_tick(1.0)
	if cm.get_block_world(near_farm) != BlockRegistryScript.TANAH:
		_teardown_world(ctx)
		return "expected farmland with BATU above to revert to TANAH, got %d" % cm.get_block_world(near_farm)
	if crops.get_tracked_count() != count_before - 1:
		_teardown_world(ctx)
		return "expected reverted farmland to be untracked (%d -> %d)" % [count_before, crops.get_tracked_count()]

	_teardown_world(ctx)
	return "OK"


func test_padi_growth_faster_on_wet_farmland_than_dry() -> String:
	var ctx := _setup_world()
	var cm: ChunkManager = ctx.cm
	var crops = ctx.crops
	_clear_pad(cm, 1, 14, 1, 14, 44, 52)

	var water := Vector3i(3, 44, 4)
	var wet_soil := Vector3i(4, 44, 4)
	var wet_crop := Vector3i(4, 45, 4)
	var dry_soil := Vector3i(11, 44, 11)
	var dry_crop := Vector3i(11, 45, 11)

	cm.set_block_world(water, BlockRegistryScript.AIR)
	cm.set_block_world(wet_soil, BlockRegistryScript.TANAH_GARAPAN_BASAH)
	cm.set_block_world(wet_crop, BlockRegistryScript.PADI_1)
	cm.set_block_world(dry_soil, BlockRegistryScript.TANAH_GARAPAN)
	cm.set_block_world(dry_crop, BlockRegistryScript.PADI_1)

	crops.register_farmland(wet_soil)
	crops.register_farmland(dry_soil)
	crops.register_crop(wet_crop)
	crops.register_crop(dry_crop)

	var grew_events: Array[Dictionary] = []
	crops.crop_grew.connect(func(wpos: Vector3i, new_bid: int) -> void:
		grew_events.append({"pos": wpos, "bid": new_bid})
	)

	crops.step_tick(28.5)
	if cm.get_block_world(wet_crop) != BlockRegistryScript.PADI_2:
		_teardown_world(ctx)
		return "wet PADI_1 should reach PADI_2 after 28.5s, got %d" % cm.get_block_world(wet_crop)
	if cm.get_block_world(dry_crop) != BlockRegistryScript.PADI_1:
		_teardown_world(ctx)
		return "dry PADI_1 should stay PADI_1 after 28.5s, got %d" % cm.get_block_world(dry_crop)

	crops.step_tick(1.5)
	if cm.get_block_world(dry_crop) != BlockRegistryScript.PADI_1:
		_teardown_world(ctx)
		return "dry PADI_1 should stay PADI_1 after 30.0s, got %d" % cm.get_block_world(dry_crop)

	crops.step_tick(28.5)
	if cm.get_block_world(wet_crop) != BlockRegistryScript.PADI_3:
		_teardown_world(ctx)
		return "wet PADI_2 should reach PADI_3 after another 28.5s, got %d" % cm.get_block_world(wet_crop)

	crops.step_tick(36.0)
	if cm.get_block_world(dry_crop) != BlockRegistryScript.PADI_2:
		_teardown_world(ctx)
		return "dry PADI_1 should advance to PADI_2 after 66.0s total, got %d" % cm.get_block_world(dry_crop)

	if grew_events.size() < 3:
		_teardown_world(ctx)
		return "expected at least 3 crop_grew signals, got %s" % [grew_events]
	if grew_events[0].pos != wet_crop or int(grew_events[0].bid) != BlockRegistryScript.PADI_2:
		_teardown_world(ctx)
		return "unexpected first crop_grew event: %s" % [grew_events[0]]

	_teardown_world(ctx)
	return "OK"


func test_sapling_grows_in_open_sky_and_blocks_under_stone_roof() -> String:
	var ctx := _setup_world()
	var cm: ChunkManager = ctx.cm
	var store = ctx.store
	var crops = ctx.crops
	_clear_pad(cm, 2, 14, 2, 14, 44, 58)

	var sap_pos := Vector3i(8, 45, 8)
	var roof_pos := Vector3i(8, 48, 8)
	cm.set_block_world(sap_pos, BlockRegistryScript.BIBIT_POHON)
	cm.set_block_world(roof_pos, BlockRegistryScript.BATU)
	store.set_sapling_species(sap_pos, 0)
	crops.register_sapling(sap_pos, 0)

	var grown_events: Array[Dictionary] = []
	crops.tree_grown.connect(func(wpos: Vector3i, species: int) -> void:
		grown_events.append({"pos": wpos, "species": species})
	)

	crops.step_tick(60.0)
	if cm.get_block_world(sap_pos) != BlockRegistryScript.BIBIT_POHON:
		_teardown_world(ctx)
		return "sapling under BATU roof at y+3 must NOT grow after 60s, got %d" % cm.get_block_world(sap_pos)
	if not grown_events.is_empty():
		_teardown_world(ctx)
		return "tree_grown must not fire while roof blocks headroom"

	cm.set_block_world(roof_pos, BlockRegistryScript.UDARA)
	crops.step_tick(1.0)

	if cm.get_block_world(sap_pos) != BlockRegistryScript.KAYU_TROPIS:
		_teardown_world(ctx)
		return "expected KAYU_TROPIS trunk at sapling base after roof cleared, got %d" % cm.get_block_world(sap_pos)

	var leaf_count: int = 0
	for dy in range(2, 8):
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				if cm.get_block_world(sap_pos + Vector3i(dx, dy, dz)) == BlockRegistryScript.DAUN_TROPIS:
					leaf_count += 1
	if leaf_count == 0:
		_teardown_world(ctx)
		return "expected DAUN_TROPIS canopy leaves after sapling grew"
	if grown_events.size() != 1 or grown_events[0].pos != sap_pos or int(grown_events[0].species) != 0:
		_teardown_world(ctx)
		return "expected 1 tree_grown signal for (8,45,8) species 0, got %s" % [grown_events]
	if store.get_sapling_species(sap_pos, -1) != -1:
		_teardown_world(ctx)
		return "expected sapling metadata cleared after growth"

	# Verify WorldGen.get_tree_offsets supports all 3 species.
	for sp in [0, 1, 2]:
		var offsets: Array[Dictionary] = WorldGenScript.get_tree_offsets(sp, 12345)
		if offsets.is_empty():
			_teardown_world(ctx)
			return "get_tree_offsets returned empty for species %d" % sp

	_teardown_world(ctx)
	return "OK"


func test_crop_manager_cap_and_serialization_corrupt_filtering() -> String:
	var ctx := _setup_world()
	var crops = ctx.crops

	for i in range(CropManagerScript.MAX_TRACKED_CROPS):
		var p := Vector3i(i % 16, 20 + int(i / 16), 3)
		if not crops.register_farmland(p):
			_teardown_world(ctx)
			return "failed registering farmland #%d before cap" % i

	if crops.get_tracked_count() != CropManagerScript.MAX_TRACKED_CROPS:
		_teardown_world(ctx)
		return "expected tracked count %d, got %d" % [CropManagerScript.MAX_TRACKED_CROPS, crops.get_tracked_count()]

	# Re-registering existing position succeeds; adding 257th fails.
	if not crops.register_farmland(Vector3i(0, 20, 3)):
		_teardown_world(ctx)
		return "re-registering existing farmland should return true"
	if crops.register_farmland(Vector3i(99, 30, 99)):
		_teardown_world(ctx)
		return "257th farmland registration must return false"
	if crops.register_crop(Vector3i(99, 31, 99)):
		_teardown_world(ctx)
		return "257th crop registration must return false"
	if crops.register_sapling(Vector3i(99, 32, 99), 1):
		_teardown_world(ctx)
		return "257th sapling registration must return false"

	# Unloaded chunk safety: step_tick must not mutate or erase unloaded entries.
	crops.reset_all()
	var unloaded_farm := Vector3i(9999, 25, 9999)
	var unloaded_crop := Vector3i(9999, 26, 9999)
	var unloaded_sap := Vector3i(10010, 25, 10010)
	crops.register_farmland(unloaded_farm)
	crops.register_crop(unloaded_crop)
	crops.register_sapling(unloaded_sap, 2)
	if crops.step_tick(100.0) != 0 or crops.get_tracked_count() != 3:
		_teardown_world(ctx)
		return "unloaded chunk entries must be skipped without mutation or erasure"

	# Serialization round-trip + corrupt entry filtering.
	crops.reset_all()
	crops.register_farmland(Vector3i(2, 20, 3))
	crops.register_crop(Vector3i(4, 21, 5))
	crops.register_sapling(Vector3i(6, 22, 7), 2)

	var valid_dict: Dictionary = crops.to_dict()
	var corrupt: Dictionary = valid_dict.duplicate(true)
	(corrupt["farmland"] as Array).append_array([
		"bad",
		[1, 2],
		[1, -1, 1],
		[1, VoxelMathScript.CHUNK_H, 1],
		[NAN, 20, 1],
		["x", 20, 1],
	])
	corrupt["crops"]["bad_key"] = 10.0
	corrupt["crops"]["1,-1,1"] = 10.0
	corrupt["crops"]["1,%d,1" % VoxelMathScript.CHUNK_H] = 10.0
	corrupt["crops"]["2,20,2"] = NAN
	corrupt["crops"]["3,20,3"] = -5.0
	corrupt["crops"]["4,20,4"] = "bad"
	corrupt["saplings"]["bad_key"] = {"species": 1, "timer": 5.0}
	corrupt["saplings"]["1,-2,1"] = {"species": 1, "timer": 5.0}
	corrupt["saplings"]["5,20,5"] = "bad"
	corrupt["saplings"]["6,20,6"] = {"species": 1, "timer": NAN}
	corrupt["saplings"]["7,20,7"] = {"species": 1, "timer": -1.0}

	var crops2 = CropManagerScript.new()
	add_child(crops2)
	crops2.from_dict(corrupt)
	var rt: Dictionary = crops2.to_dict()
	if crops2.get_tracked_count() != 3:
		crops2.queue_free()
		_teardown_world(ctx)
		return "expected 3 valid entries after corrupt filtering, got %d (%s)" % [crops2.get_tracked_count(), rt]
	if (rt["farmland"] as Array).size() != 1 or (rt["crops"] as Dictionary).size() != 1 or (rt["saplings"] as Dictionary).size() != 1:
		crops2.queue_free()
		_teardown_world(ctx)
		return "corrupt entries leaked into round-tripped dict: %s" % [rt]

	crops2.queue_free()
	_teardown_world(ctx)
	return "OK"
