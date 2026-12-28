extends RefCounted

const BlockRegistryScript := preload("res://scripts/core/block_registry.gd")
const VoxelMathScript := preload("res://scripts/core/voxel_math.gd")
const ChunkDataScript := preload("res://scripts/world/chunk_data.gd")


func test_empty_chunk_bounds() -> String:
	var c = ChunkDataScript.new(Vector2i(0, 0))
	if not c.is_empty():
		return "new chunk must be empty"
	if c.get_block(-1, 0, 0) != BlockRegistryScript.UDARA:
		return "out of bounds X must return UDARA"
	if c.get_block(0, 80, 0) != BlockRegistryScript.UDARA:
		return "out of bounds Y must return UDARA"
	if c.get_block(0, 0, 16) != BlockRegistryScript.UDARA:
		return "out of bounds Z must return UDARA"
	return "OK"


func test_set_and_clear_updates_max_y() -> String:
	var c = ChunkDataScript.new(Vector2i(1, -1))
	c.set_block(3, 50, 4, BlockRegistryScript.BATU)
	if c.max_non_air_y != 50:
		return "expected max_non_air_y 50, got %d" % c.max_non_air_y
	c.set_block(3, 12, 4, BlockRegistryScript.TANAH)
	if c.max_non_air_y != 50:
		return "expected max_non_air_y still 50, got %d" % c.max_non_air_y
	c.set_block(3, 50, 4, BlockRegistryScript.UDARA)
	if c.max_non_air_y != 12:
		return "expected max_non_air_y dropped to 12, got %d" % c.max_non_air_y
	c.set_block(3, 12, 4, BlockRegistryScript.UDARA)
	if c.max_non_air_y != -1 or not c.is_empty():
		return "expected empty (-1), got %d" % c.max_non_air_y
	return "OK"


func test_edge_slice_indexing() -> String:
	var c = ChunkDataScript.new(Vector2i(0, 0))
	c.set_block(15, 10, 7, BlockRegistryScript.BATU)
	var slice: PackedByteArray = c.extract_edge_slice(Vector2i(1, 0))
	if slice.size() != 16 * 80:
		return "expected slice size 1280, got %d" % slice.size()
	if slice[7 + 10 * 16] != BlockRegistryScript.BATU:
		return "expected BATU at slice[7 + 10*16], got %d" % slice[7 + 10 * 16]

	c.set_block(4, 25, 0, BlockRegistryScript.PASIR)
	var z_slice: PackedByteArray = c.extract_edge_slice(Vector2i(0, -1))
	if z_slice[4 + 25 * 16] != BlockRegistryScript.PASIR:
		return "expected PASIR at z_slice[4 + 25*16]"
	return "OK"


func test_apply_deltas_accepts_int_and_string_keys() -> String:
	var c = ChunkDataScript.new(Vector2i(0, 0))
	var idx1: int = VoxelMathScript.local_to_index(2, 15, 3)
	var idx2: int = VoxelMathScript.local_to_index(9, 44, 1)
	c.apply_deltas({idx1: BlockRegistryScript.PASIR, str(idx2): BlockRegistryScript.BATU})
	if c.get_block(2, 15, 3) != BlockRegistryScript.PASIR:
		return "expected PASIR at (2,15,3)"
	if c.get_block(9, 44, 1) != BlockRegistryScript.BATU:
		return "expected BATU at (9,44,1)"
	if c.max_non_air_y != 44:
		return "expected max_non_air_y 44 after deltas, got %d" % c.max_non_air_y
	return "OK"


func test_apply_deltas_rejects_malformed_keys_and_invalid_ids() -> String:
	var c = ChunkDataScript.new(Vector2i(0, 0))
	c.apply_deltas({
		"not_an_int": BlockRegistryScript.BATU,
		"999999": BlockRegistryScript.BATU,
		"10": 250,
		"256": BlockRegistryScript.PAPAN_KAYU,
	})
	if c.get_block(0, 0, 0) != BlockRegistryScript.UDARA:
		return "malformed key 'not_an_int' must NOT write index 0!"
	if c.get_block(10, 0, 0) != BlockRegistryScript.UDARA:
		return "out-of-range block id 250 must be rejected"
	if c.get_block(0, 1, 0) != BlockRegistryScript.PAPAN_KAYU:
		return "valid key '256' must apply PAPAN_KAYU at (0,1,0)"
	return "OK"
