extends RefCounted

const BlockRegistryScript := preload("res://scripts/core/block_registry.gd")
const VoxelMathScript := preload("res://scripts/core/voxel_math.gd")


func test_negative_world_to_chunk_and_local() -> String:
	var chunk: Vector2i = VoxelMathScript.world_to_chunk(-1, -17)
	if chunk != Vector2i(-1, -2):
		return "expected chunk (-1, -2), got %s" % [chunk]
	var local: Vector3i = VoxelMathScript.world_to_local(-1, 5, -17)
	if local != Vector3i(15, 5, 15):
		return "expected local (15, 5, 15), got %s" % [local]
	return "OK"


func test_index_round_trip() -> String:
	if VoxelMathScript.local_to_index(0, 0, 0) != 0:
		return "origin index should be 0"
	if VoxelMathScript.local_to_index(15, 79, 15) != 20479:
		return "max index should be 20479"
	var idx: int = VoxelMathScript.local_to_index(7, 42, 11)
	var back: Vector3i = VoxelMathScript.index_to_local(idx)
	if back != Vector3i(7, 42, 11):
		return "expected (7, 42, 11), got %s" % [back]
	return "OK"


func test_raycast_dda_hits_solid_and_returns_normal() -> String:
	var getter := func(pos: Vector3i) -> int:
		return BlockRegistryScript.BATU if pos == Vector3i(3, 10, 0) else BlockRegistryScript.UDARA
	var hit: Dictionary = VoxelMathScript.raycast_dda(Vector3(0.5, 10.5, 0.5), Vector3(1, 0, 0), 6.0, getter)
	if not hit.get("hit", false):
		return "expected hit"
	if hit.get("block") != Vector3i(3, 10, 0):
		return "expected block (3,10,0), got %s" % [hit.get("block")]
	if hit.get("normal") != Vector3i(-1, 0, 0):
		return "expected normal (-1,0,0), got %s" % [hit.get("normal")]
	return "OK"


func test_raycast_dda_misses_beyond_max_dist() -> String:
	var getter := func(pos: Vector3i) -> int:
		return BlockRegistryScript.BATU if pos == Vector3i(8, 10, 0) else BlockRegistryScript.UDARA
	var hit: Dictionary = VoxelMathScript.raycast_dda(Vector3(0.5, 10.5, 0.5), Vector3(1, 0, 0), 6.0, getter)
	if hit.get("hit", false):
		return "expected miss beyond max_dist"
	return "OK"


func test_raycast_dda_ignores_water_by_default() -> String:
	var getter := func(pos: Vector3i) -> int:
		if pos == Vector3i(2, 10, 0):
			return BlockRegistryScript.AIR
		if pos == Vector3i(4, 10, 0):
			return BlockRegistryScript.BATU
		return BlockRegistryScript.UDARA
	var hit: Dictionary = VoxelMathScript.raycast_dda(Vector3(0.5, 10.5, 0.5), Vector3(1, 0, 0), 6.0, getter)
	if not hit.get("hit", false) or hit.get("block") != Vector3i(4, 10, 0):
		return "expected hit through water at (4,10,0), got %s" % [hit]
	return "OK"


func test_block_registry_udara_vs_air() -> String:
	if BlockRegistryScript.UDARA != 0:
		return "UDARA must be 0"
	if BlockRegistryScript.AIR != 6:
		return "AIR must be 6"
	if BlockRegistryScript.is_solid(BlockRegistryScript.UDARA):
		return "UDARA must not be solid"
	if BlockRegistryScript.is_solid(BlockRegistryScript.AIR):
		return "AIR must not be solid"
	if not BlockRegistryScript.is_translucent(BlockRegistryScript.AIR):
		return "AIR must be translucent"
	if BlockRegistryScript.is_breakable(BlockRegistryScript.BATU_DASAR):
		return "BATU_DASAR must not be breakable"
	return "OK"


func test_tile_uv_rect_inside_padded_slot() -> String:
	var r: Rect2 = BlockRegistryScript.tile_uv_rect(0)
	var eps: float = 0.00001
	var exp_px: float = 1.0 / 144.0
	var exp_py: float = 1.0 / 288.0
	var exp_sw: float = 16.0 / 144.0
	var exp_sh: float = 16.0 / 288.0
	if absf(r.position.x - exp_px) > eps or absf(r.position.y - exp_py) > eps:
		return "expected pos (%f, %f), got %s" % [exp_px, exp_py, r.position]
	if absf(r.size.x - exp_sw) > eps or absf(r.size.y - exp_sh) > eps:
		return "expected size (%f, %f), got %s" % [exp_sw, exp_sh, r.size]
	var r54: Rect2 = BlockRegistryScript.tile_uv_rect(54)
	if r54.position.x < 0.0 or r54.position.y < 0.0 or r54.end.x > 1.0 or r54.end.y > 1.0:
		return "tile 54 UV rect out of [0,1] bounds: %s" % [r54]
	if absf(r54.position.x - (109.0 / 144.0)) > eps or absf(r54.position.y - (109.0 / 288.0)) > eps:
		return "unexpected tile 54 UV pos: %s" % [r54.position]
	if absf(r54.size.x - exp_sw) > eps or absf(r54.size.y - exp_sh) > eps:
		return "unexpected tile 54 UV size: %s" % [r54.size]
	return "OK"


func test_m2_block_categories() -> String:
	var falling := [BlockRegistryScript.PASIR, BlockRegistryScript.KERIKIL, BlockRegistryScript.ABU_VULKANIK]
	for b in falling:
		if not BlockRegistryScript.is_falling_block(b):
			return "expected block %d to be falling" % b
	if BlockRegistryScript.is_falling_block(BlockRegistryScript.BATU):
		return "BATU must not be falling"

	for log_b in [BlockRegistryScript.KAYU_TROPIS, BlockRegistryScript.KAYU_KELAPA, BlockRegistryScript.KAYU_AKASIA]:
		if not BlockRegistryScript.is_natural_log(log_b):
			return "expected block %d to be natural log" % log_b
	if BlockRegistryScript.is_natural_log(BlockRegistryScript.PAPAN_KAYU):
		return "PAPAN_KAYU must not be natural log"

	for plant_b in [BlockRegistryScript.BAMBU, BlockRegistryScript.PADI_LIAR]:
		if not BlockRegistryScript.is_cross_plant(plant_b):
			return "expected block %d to be cross plant" % plant_b
		if BlockRegistryScript.is_solid(plant_b):
			return "cross plant %d must not block movement" % plant_b
		if not BlockRegistryScript.is_targetable(plant_b):
			return "cross plant %d must be targetable by raycast" % plant_b

	if not BlockRegistryScript.is_emissive(BlockRegistryScript.LAVA):
		return "LAVA must be emissive"
	if BlockRegistryScript.is_breakable(BlockRegistryScript.LAVA):
		return "LAVA must not be breakable"
	if not BlockRegistryScript.is_liquid(BlockRegistryScript.LAVA):
		return "LAVA must be liquid"

	for bid in range(31):
		if BlockRegistryScript.get_name_id(bid) == "Tidak Dikenal":
			return "missing Indonesian name for block %d" % bid
		var tile: int = BlockRegistryScript.get_face_tile(bid, Vector3i.UP)
		if tile < 0 or tile >= 64:
			return "tile out of atlas range for block %d: %d" % [bid, tile]
	return "OK"


func test_m3_campfire_and_food_metadata() -> String:
	var ChunkDataScript := preload("res://scripts/world/chunk_data.gd")
	var ChunkMesherScript := preload("res://scripts/world/chunk_mesher.gd")

	if BlockRegistryScript.API_UNGGUN != 31 or BlockRegistryScript.NASI_PANGGANG != 32:
		return "expected API_UNGGUN=31 and NASI_PANGGANG=32"
	if not BlockRegistryScript.is_solid(BlockRegistryScript.API_UNGGUN) or not BlockRegistryScript.is_emissive(BlockRegistryScript.API_UNGGUN):
		return "API_UNGGUN must be solid and emissive"
	if BlockRegistryScript.is_liquid(BlockRegistryScript.API_UNGGUN) or not BlockRegistryScript.is_breakable(BlockRegistryScript.API_UNGGUN):
		return "API_UNGGUN must be breakable non-liquid"
	if not BlockRegistryScript.is_placeable(BlockRegistryScript.API_UNGGUN):
		return "API_UNGGUN must be placeable"

	if BlockRegistryScript.is_placeable(BlockRegistryScript.NASI_PANGGANG):
		return "NASI_PANGGANG must NOT be placeable in world"
	if not BlockRegistryScript.is_edible(BlockRegistryScript.NASI_PANGGANG):
		return "NASI_PANGGANG must be edible"
	if not is_equal_approx(BlockRegistryScript.get_food_hunger(BlockRegistryScript.NASI_PANGGANG), 38.0):
		return "expected NASI_PANGGANG hunger 38.0"
	if not BlockRegistryScript.is_edible(BlockRegistryScript.BUAH_KELAPA) or not BlockRegistryScript.is_placeable(BlockRegistryScript.BUAH_KELAPA):
		return "BUAH_KELAPA must be both edible and placeable"
	if not is_equal_approx(BlockRegistryScript.get_food_thirst(BlockRegistryScript.BUAH_KELAPA), 25.0):
		return "expected BUAH_KELAPA thirst 25.0"

	# Verify API_UNGGUN emits full-height (1.0, not lowered) emissive cube with solid collision
	var c = ChunkDataScript.new(Vector2i.ZERO)
	c.set_block(5, 10, 5, BlockRegistryScript.API_UNGGUN)
	var mesh: Dictionary = ChunkMesherScript.build_mesh_data(c, {})
	if mesh.emissive.verts.size() != 24 or mesh.collision_faces.size() != 36:
		return "API_UNGGUN expected 24 emissive verts + 36 collision verts, got %d / %d" % [mesh.emissive.verts.size(), mesh.collision_faces.size()]
	var max_y: float = -1.0
	for v in mesh.emissive.verts:
		max_y = maxf(max_y, v.y)
	if not is_equal_approx(max_y, 11.0):
		return "API_UNGGUN must be full height 11.0, got %.3f" % max_y
	return "OK"
