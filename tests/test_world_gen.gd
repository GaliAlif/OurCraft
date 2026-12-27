extends RefCounted

const BlockRegistryScript := preload("res://scripts/core/block_registry.gd")
const VoxelMathScript := preload("res://scripts/core/voxel_math.gd")
const WorldGenScript := preload("res://scripts/world/world_gen.gd")


func test_same_seed_deterministic() -> String:
	var g1 = WorldGenScript.new(42)
	var g2 = WorldGenScript.new(42)
	for coord in [Vector2i(0, 0), Vector2i(-2, 3)]:
		var c1 = g1.generate_chunk(coord)
		var c2 = g2.generate_chunk(coord)
		if c1.blocks != c2.blocks:
			return "same seed produced different bytes at %s" % [coord]
	return "OK"


func test_different_seed_differs() -> String:
	var g1 = WorldGenScript.new(42)
	var g2 = WorldGenScript.new(99)
	var c1 = g1.generate_chunk(Vector2i(0, 0))
	var c2 = g2.generate_chunk(Vector2i(0, 0))
	if c1.blocks == c2.blocks:
		return "different seeds should not produce identical chunks"
	return "OK"


func test_bedrock_floor_intact() -> String:
	var gen = WorldGenScript.new(1337)
	var c = gen.generate_chunk(Vector2i(0, 0))
	for z in range(VoxelMathScript.CHUNK_D):
		for x in range(VoxelMathScript.CHUNK_W):
			if c.get_block(x, 0, z) != BlockRegistryScript.BATU_DASAR:
				return "bedrock broken at (%d, 0, %d)" % [x, z]
	return "OK"


func test_water_fills_below_sea_level() -> String:
	var gen = WorldGenScript.new(1337)
	var found_water: bool = false
	for cx in range(-4, 5):
		for cz in range(-4, 5):
			var c = gen.generate_chunk(Vector2i(cx, cz))
			for z in range(VoxelMathScript.CHUNK_D):
				for x in range(VoxelMathScript.CHUNK_W):
					var h: int = gen.get_surface_height(cx * 16 + x, cz * 16 + z)
					if h < VoxelMathScript.SEA_LEVEL:
						if c.get_block(x, VoxelMathScript.SEA_LEVEL, z) != BlockRegistryScript.AIR:
							return "expected AIR (water) at sea level above underwater column"
						found_water = true
						break
				if found_water:
					break
			if found_water:
				break
		if found_water:
			break
	if not found_water:
		return "did not find any underwater column within sampled area"
	return "OK"


func test_deltas_override_terrain() -> String:
	var gen = WorldGenScript.new(1337)
	var idx: int = VoxelMathScript.local_to_index(4, 30, 4)
	var c = gen.generate_chunk(Vector2i(0, 0), {idx: BlockRegistryScript.PAPAN_KAYU})
	if c.get_block(4, 30, 4) != BlockRegistryScript.PAPAN_KAYU:
		return "expected PAPAN_KAYU from delta at (4,30,4)"
	return "OK"
