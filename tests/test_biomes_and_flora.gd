extends RefCounted

const BlockRegistryScript := preload("res://scripts/core/block_registry.gd")
const VoxelMathScript := preload("res://scripts/core/voxel_math.gd")
const BiomeRegistryScript := preload("res://scripts/world/biome_registry.gd")
const WorldGenScript := preload("res://scripts/world/world_gen.gd")


func test_all_four_biomes_appear_within_medium_radius() -> String:
	var gen = WorldGenScript.new(1337)
	var seen: Dictionary = {}
	for wz in range(-320, 321, 16):
		for wx in range(-320, 321, 16):
			var b: int = gen.get_biome_at(wx, wz)
			seen[b] = true
			if BiomeRegistryScript.get_biome_name_id(b) == "Tidak Dikenal":
				return "unknown biome id %d" % b
	for expected_b in [
		BiomeRegistryScript.HUTAN_TROPIS,
		BiomeRegistryScript.RAWA_BAMBU,
		BiomeRegistryScript.GUNUNG_BERAPI,
		BiomeRegistryScript.SAVANA_SAWAH,
	]:
		if not seen.has(expected_b):
			return "biome %d (%s) not found within [-320..320]" % [expected_b, BiomeRegistryScript.get_biome_name_id(expected_b)]
	return "OK"


func test_biome_height_transition_smooth() -> String:
	var gen = WorldGenScript.new(1337)
	var max_step: int = 0
	# Sample 2D grid covering all 4 biomes including volcanic slopes & calderas.
	for wz in range(-256, 257, 8):
		for wx in range(-256, 257, 4):
			var h0: int = gen.get_surface_height(wx, wz)
			var dx: int = absi(gen.get_surface_height(wx + 1, wz) - h0)
			var dz: int = absi(gen.get_surface_height(wx, wz + 1) - h0)
			max_step = maxi(max_step, maxi(dx, dz))
	if max_step > 5:
		return "abrupt biome/caldera cliff detected: max adjacent step = %d (> 5)" % max_step
	return "OK"


func test_volcano_caldera_never_dry_sinkhole() -> String:
	# Verify smooth continuity across w_volc=0.55 (no cliff jump) and floor clamp >= 47.0 on extreme peaks.
	var h_before: float = WorldGenScript.apply_caldera_fold(0.54, 58.0)
	var h_after: float = WorldGenScript.apply_caldera_fold(0.56, 58.0)
	if absf(h_after - h_before) > 1.5:
		return "caldera fold has discontinuous cliff jump at w_volc=0.55: %.2f -> %.2f" % [h_before, h_after]
	var h_extreme: float = WorldGenScript.apply_caldera_fold(0.95, 72.0)
	if h_extreme < 46.5:
		return "extreme volcano peak folded into dry sinkhole: %.2f (< 46.5)" % h_extreme
	return "OK"


func test_cross_chunk_tree_seamless_and_order_independent() -> String:
	var gen1 = WorldGenScript.new(1337)
	var gen2 = WorldGenScript.new(1337)
	# Search for a chunk with a tree trunk right on its eastern edge (lx == 15)
	var found_coord := Vector2i(9999, 9999)
	var found_z: int = -1
	for cz in range(-4, 5):
		for cx in range(-4, 5):
			var c = gen1.generate_chunk(Vector2i(cx, cz))
			for lz in range(2, 14):
				for ly in range(VoxelMathScript.SEA_LEVEL + 1, 60):
					if BlockRegistryScript.is_natural_log(c.get_block(15, ly, lz)):
						found_coord = Vector2i(cx, cz)
						found_z = lz
						break
				if found_z >= 0:
					break
			if found_z >= 0:
				break
		if found_z >= 0:
			break

	if found_z < 0:
		return "no edge-adjacent tree trunk found across 81 sampled chunks"

	var neighbor_coord := found_coord + Vector2i(1, 0)
	var a_first = gen1.generate_chunk(found_coord)
	var b_second = gen1.generate_chunk(neighbor_coord)
	var b_first = gen2.generate_chunk(neighbor_coord)
	var a_second = gen2.generate_chunk(found_coord)

	if a_first.blocks != a_second.blocks or b_second.blocks != b_first.blocks:
		return "cross-chunk generation depended on chunk load order"

	var has_canopy_in_neighbor: bool = false
	for ly in range(VoxelMathScript.SEA_LEVEL + 2, 75):
		for dz in range(-1, 2):
			var bid: int = b_first.get_block(0, ly, clampi(found_z + dz, 0, 15))
			if BlockRegistryScript.is_tree_foliage(bid):
				has_canopy_in_neighbor = true
				break
		if has_canopy_in_neighbor:
			break
	if not has_canopy_in_neighbor:
		return "tree trunk at lx=15 did not extend canopy foliage into neighbor chunk lx=0"
	return "OK"


func test_ores_and_volcanic_lava_generate() -> String:
	var gen = WorldGenScript.new(1337)
	var has_ore: bool = false
	var has_lava: bool = false
	for cz in range(-6, 7):
		for cx in range(-6, 7):
			var c = gen.generate_chunk(Vector2i(cx, cz))
			for idx in range(c.blocks.size()):
				var b: int = c.blocks[idx]
				if b == BlockRegistryScript.BATU_BARA or b == BlockRegistryScript.BIJIH_TEMBAGA or b == BlockRegistryScript.BIJIH_BESI:
					has_ore = true
				elif b == BlockRegistryScript.LAVA:
					has_lava = true
			if has_ore and has_lava:
				break
		if has_ore and has_lava:
			break
	if not has_ore:
		return "no ores generated across sampled chunks"
	if not has_lava:
		return "no lava generated across sampled chunks"
	return "OK"


func test_anti_softlock_gravel_and_dry_bush_generate() -> String:
	var gen = WorldGenScript.new(1337)
	var all_biomes: Array[int] = [
		BiomeRegistryScript.HUTAN_TROPIS,
		BiomeRegistryScript.RAWA_BAMBU,
		BiomeRegistryScript.SAVANA_SAWAH,
		BiomeRegistryScript.GUNUNG_BERAPI,
	]
	var gravel_by_biome: Dictionary = {}
	var dry_bush_by_biome: Dictionary = {}
	var land_by_biome: Dictionary = {}
	var chunks_per_biome: Dictionary = {}
	for b in all_biomes:
		gravel_by_biome[b] = 0
		dry_bush_by_biome[b] = 0
		land_by_biome[b] = 0
		chunks_per_biome[b] = 0

	var target_chunks_per_biome: int = 4
	for cz in range(-20, 21):
		var done: bool = true
		for b in all_biomes:
			if int(chunks_per_biome[b]) < target_chunks_per_biome:
				done = false
				break
		if done:
			break
		for cx in range(-20, 21):
			var center_wx: int = cx * VoxelMathScript.CHUNK_W + 8
			var center_wz: int = cz * VoxelMathScript.CHUNK_D + 8
			var cb: int = gen.get_biome_at(center_wx, center_wz)
			if int(chunks_per_biome[cb]) >= target_chunks_per_biome:
				continue
			if gen.get_surface_height(center_wx, center_wz) <= VoxelMathScript.SEA_LEVEL:
				continue
			chunks_per_biome[cb] = int(chunks_per_biome[cb]) + 1
			var c = gen.generate_chunk(Vector2i(cx, cz))
			for lz in range(VoxelMathScript.CHUNK_D):
				var wz: int = cz * VoxelMathScript.CHUNK_D + lz
				for lx in range(VoxelMathScript.CHUNK_W):
					var wx: int = cx * VoxelMathScript.CHUNK_W + lx
					var h: int = gen.get_surface_height(wx, wz)
					if h <= VoxelMathScript.SEA_LEVEL:
						continue
					var b: int = gen.get_biome_at(wx, wz)
					land_by_biome[b] = int(land_by_biome[b]) + 1
					if c.get_block(lx, h, lz) == BlockRegistryScript.KERIKIL:
						gravel_by_biome[b] = int(gravel_by_biome[b]) + 1
					if h + 1 < VoxelMathScript.CHUNK_H and c.get_block(lx, h + 1, lz) == BlockRegistryScript.SEMAK_KERING:
						dry_bush_by_biome[b] = int(dry_bush_by_biome[b]) + 1

	for b in all_biomes:
		var bname: String = BiomeRegistryScript.get_biome_name_id(b)
		if int(land_by_biome[b]) == 0:
			return "no land columns sampled for biome %s" % bname
		if int(gravel_by_biome[b]) == 0:
			return "no surface KERIKIL found in biome %s (%d land cells)" % [bname, int(land_by_biome[b])]
	for b in [BiomeRegistryScript.GUNUNG_BERAPI, BiomeRegistryScript.SAVANA_SAWAH]:
		var bname: String = BiomeRegistryScript.get_biome_name_id(b)
		if int(dry_bush_by_biome[b]) == 0:
			return "no SEMAK_KERING found in biome %s (%d land cells)" % [bname, int(land_by_biome[b])]
	for b in [BiomeRegistryScript.HUTAN_TROPIS, BiomeRegistryScript.RAWA_BAMBU]:
		var bname: String = BiomeRegistryScript.get_biome_name_id(b)
		if int(dry_bush_by_biome[b]) != 0:
			return "unexpected SEMAK_KERING in biome %s (%d)" % [bname, int(dry_bush_by_biome[b])]
	return "OK"
