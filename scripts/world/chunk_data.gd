class_name ChunkData
extends RefCounted

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")

var coord: Vector2i = Vector2i.ZERO
var blocks: PackedByteArray = PackedByteArray()
var max_non_air_y: int = -1


func _init(p_coord: Vector2i = Vector2i.ZERO) -> void:
	coord = p_coord
	blocks.resize(_Math.CHUNK_VOLUME)
	blocks.fill(_Blocks.UDARA)
	max_non_air_y = -1


func is_empty() -> bool:
	return max_non_air_y < 0


func get_block(lx: int, ly: int, lz: int) -> int:
	if not _Math.in_local_bounds(lx, ly, lz):
		return _Blocks.UDARA
	return blocks[lx + lz * _Math.CHUNK_W + ly * _Math.CHUNK_AREA]


func set_block(lx: int, ly: int, lz: int, block_id: int) -> void:
	if not _Math.in_local_bounds(lx, ly, lz):
		return
	var idx: int = lx + lz * _Math.CHUNK_W + ly * _Math.CHUNK_AREA
	var prev: int = blocks[idx]
	if prev == block_id:
		return
	blocks[idx] = block_id
	if block_id != _Blocks.UDARA:
		if ly > max_non_air_y:
			max_non_air_y = ly
	elif ly == max_non_air_y:
		_recompute_max_y(ly)


func _recompute_max_y(start_y: int) -> void:
	var y: int = start_y
	while y >= 0:
		var base: int = y * _Math.CHUNK_AREA
		for i in range(_Math.CHUNK_AREA):
			if blocks[base + i] != _Blocks.UDARA:
				max_non_air_y = y
				return
		y -= 1
	max_non_air_y = -1


func apply_deltas(deltas: Dictionary) -> void:
	if deltas.is_empty():
		return
	for raw_key in deltas.keys():
		var idx: int = -1
		if raw_key is int:
			idx = raw_key
		else:
			var key_str: String = str(raw_key)
			if not key_str.is_valid_int():
				continue
			idx = key_str.to_int()
		if idx < 0 or idx >= _Math.CHUNK_VOLUME:
			continue
		var raw_val: Variant = deltas[raw_key]
		if not (raw_val is int or raw_val is float):
			continue
		var bid: int = int(raw_val)
		if bid < _Blocks.UDARA or bid > _Blocks.MAX_BLOCK_ID:
			continue
		var local: Vector3i = _Math.index_to_local(idx)
		set_block(local.x, local.y, local.z, bid)


func extract_edge_slice(dir: Vector2i) -> PackedByteArray:
	var slice := PackedByteArray()
	slice.resize(_Math.CHUNK_W * _Math.CHUNK_H)
	slice.fill(_Blocks.UDARA)
	if max_non_air_y < 0:
		return slice

	if dir.x != 0:
		var fx: int = (_Math.CHUNK_W - 1) if dir.x > 0 else 0
		for ly in range(max_non_air_y + 1):
			var y_base: int = ly * _Math.CHUNK_AREA + fx
			var s_base: int = ly * _Math.CHUNK_W
			for lz in range(_Math.CHUNK_D):
				slice[s_base + lz] = blocks[y_base + lz * _Math.CHUNK_W]
	elif dir.y != 0:
		var fz: int = (_Math.CHUNK_D - 1) if dir.y > 0 else 0
		var z_off: int = fz * _Math.CHUNK_W
		for ly in range(max_non_air_y + 1):
			var y_base: int = ly * _Math.CHUNK_AREA + z_off
			var s_base: int = ly * _Math.CHUNK_W
			for lx in range(_Math.CHUNK_W):
				slice[s_base + lx] = blocks[y_base + lx]
	return slice


func duplicate_data() -> RefCounted:
	var copy = get_script().new(coord)
	copy.blocks = blocks.duplicate()
	copy.max_non_air_y = max_non_air_y
	return copy
