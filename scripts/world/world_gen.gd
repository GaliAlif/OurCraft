class_name WorldGen
extends RefCounted

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")
const _ChunkData := preload("res://scripts/world/chunk_data.gd")

var world_seed: int = 1337
var _height_noise: FastNoiseLite
var _detail_noise: FastNoiseLite
var _cave_noise: FastNoiseLite


func _init(p_seed: int = 1337) -> void:
	world_seed = p_seed

	_height_noise = FastNoiseLite.new()
	_height_noise.seed = p_seed
	_height_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_height_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_height_noise.fractal_octaves = 4
	_height_noise.frequency = 0.009

	_detail_noise = FastNoiseLite.new()
	_detail_noise.seed = p_seed + 1013
	_detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_detail_noise.fractal_octaves = 2
	_detail_noise.frequency = 0.035

	_cave_noise = FastNoiseLite.new()
	_cave_noise.seed = p_seed + 7919
	_cave_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_cave_noise.fractal_octaves = 2
	_cave_noise.frequency = 0.055


func get_surface_height(wx: int, wz: int) -> int:
	var n_main: float = _height_noise.get_noise_2d(float(wx), float(wz))
	var n_det: float = _detail_noise.get_noise_2d(float(wx), float(wz))
	# Shape rolling tropical hills, coastal beaches, and shallow ocean basins around SEA_LEVEL=22.
	var raw: float = 28.0 + n_main * 22.0 + n_det * 5.0
	if n_main > 0.35:
		raw += (n_main - 0.35) * 26.0
	return clampi(int(round(raw)), 8, 58)


func generate_chunk(coord: Vector2i, deltas: Dictionary = {}) -> RefCounted:
	var chunk = _ChunkData.new(coord)
	var blocks: PackedByteArray = chunk.blocks
	var base_wx: int = coord.x * _Math.CHUNK_W
	var base_wz: int = coord.y * _Math.CHUNK_D
	var top_y: int = -1

	for lz in range(_Math.CHUNK_D):
		var wz: int = base_wz + lz
		var z_off: int = lz * _Math.CHUNK_W
		for lx in range(_Math.CHUNK_W):
			var wx: int = base_wx + lx
			var h: int = get_surface_height(wx, wz)
			var col_max: int = maxi(h, _Math.SEA_LEVEL)
			if col_max > top_y:
				top_y = col_max

			var col_xy: int = lx + z_off
			blocks[col_xy] = _Blocks.BATU_DASAR

			var is_coastal: bool = h <= _Math.SEA_LEVEL + 2
			var sub_block: int = _Blocks.PASIR if is_coastal else _Blocks.TANAH
			var top_block: int = _Blocks.PASIR if is_coastal else _Blocks.RUMPUT
			var stone_top: int = maxi(1, h - 4)

			for ly in range(1, stone_top + 1):
				var bid: int = _Blocks.BATU
				if ly > 2 and ly < h - 3:
					if _cave_noise.get_noise_3d(float(wx), float(ly) * 1.4, float(wz)) > 0.52:
						bid = _Blocks.UDARA
				blocks[col_xy + ly * _Math.CHUNK_AREA] = bid

			for ly in range(stone_top + 1, h):
				blocks[col_xy + ly * _Math.CHUNK_AREA] = sub_block

			blocks[col_xy + h * _Math.CHUNK_AREA] = top_block

			if h < _Math.SEA_LEVEL:
				for ly in range(h + 1, _Math.SEA_LEVEL + 1):
					blocks[col_xy + ly * _Math.CHUNK_AREA] = _Blocks.AIR

	chunk.max_non_air_y = top_y
	if not deltas.is_empty():
		chunk.apply_deltas(deltas)
	return chunk
