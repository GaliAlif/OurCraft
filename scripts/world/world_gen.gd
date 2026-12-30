class_name WorldGen
extends RefCounted

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")
const _ChunkData := preload("res://scripts/world/chunk_data.gd")
const _Biomes := preload("res://scripts/world/biome_registry.gd")

var world_seed: int = 1337
var _height_noise: FastNoiseLite
var _detail_noise: FastNoiseLite
var _cave_noise: FastNoiseLite
var _temp_noise: FastNoiseLite
var _humid_noise: FastNoiseLite
var _ridge_noise: FastNoiseLite


func _init(p_seed: int = 1337) -> void:
	world_seed = p_seed

	_height_noise = FastNoiseLite.new()
	_height_noise.seed = p_seed
	_height_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_height_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_height_noise.fractal_octaves = 4
	_height_noise.frequency = 0.0085

	_detail_noise = FastNoiseLite.new()
	_detail_noise.seed = p_seed + 1013
	_detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_detail_noise.fractal_octaves = 2
	_detail_noise.frequency = 0.032

	_cave_noise = FastNoiseLite.new()
	_cave_noise.seed = p_seed + 7919
	_cave_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_cave_noise.fractal_octaves = 2
	_cave_noise.frequency = 0.055

	# Medium biome scale (~90-140 blocks per biome region).
	_temp_noise = FastNoiseLite.new()
	_temp_noise.seed = p_seed + 3571
	_temp_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_temp_noise.fractal_octaves = 2
	_temp_noise.frequency = 0.0048

	_humid_noise = FastNoiseLite.new()
	_humid_noise.seed = p_seed + 6217
	_humid_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_humid_noise.fractal_octaves = 2
	_humid_noise.frequency = 0.0048

	_ridge_noise = FastNoiseLite.new()
	_ridge_noise.seed = p_seed + 9133
	_ridge_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ridge_noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge_noise.fractal_octaves = 3
	_ridge_noise.frequency = 0.011


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	if is_equal_approx(edge0, edge1):
		return 1.0 if x >= edge1 else 0.0
	var t: float = clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _hash2(x: int, z: int, salt: int) -> int:
	var h: int = (x * 374761393 + z * 668265263 + salt * 1442695041) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return (h ^ (h >> 16)) & 0x7fffffff


static func _hash3(x: int, y: int, z: int, salt: int) -> int:
	var h: int = (x * 374761393 + y * 2246822519 + z * 668265263 + salt * 1442695041) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return (h ^ (h >> 16)) & 0x7fffffff


func get_biome_at(wx: int, wz: int) -> int:
	var temp: float = _temp_noise.get_noise_2d(float(wx), float(wz))
	var humid: float = _humid_noise.get_noise_2d(float(wx), float(wz))
	if temp > 0.08 and humid < -0.02:
		return _Biomes.GUNUNG_BERAPI
	if temp <= 0.08 and humid > 0.06:
		return _Biomes.RAWA_BAMBU
	if temp > 0.08 and humid >= -0.02:
		return _Biomes.SAVANA_SAWAH
	return _Biomes.HUTAN_TROPIS


static func apply_caldera_fold(w_volc: float, raw_h: float) -> float:
	var blend: float = _smoothstep(0.45, 0.72, w_volc) * _smoothstep(50.0, 56.0, raw_h)
	if blend <= 0.0:
		return raw_h
	var bowl_h: float = maxf(47.0, 52.0 - (raw_h - 52.0) * 0.45)
	return lerpf(raw_h, bowl_h, blend)


func _sample_height_raw(wx: int, wz: int) -> float:
	var fx: float = float(wx)
	var fz: float = float(wz)
	var temp: float = _temp_noise.get_noise_2d(fx, fz)
	var humid: float = _humid_noise.get_noise_2d(fx, fz)
	var n_main: float = _height_noise.get_noise_2d(fx, fz)
	var n_det: float = _detail_noise.get_noise_2d(fx, fz)
	var n_ridge: float = _ridge_noise.get_noise_2d(fx, fz)

	# Smooth climate weights avoid vertical cliff seams between biomes.
	var w_volc: float = _smoothstep(-0.02, 0.28, temp) * _smoothstep(0.08, -0.22, humid)
	var w_swamp: float = _smoothstep(0.18, -0.10, temp) * _smoothstep(-0.04, 0.26, humid)
	var w_savana: float = _smoothstep(-0.02, 0.26, temp) * _smoothstep(-0.12, 0.18, humid)

	var h: float = 27.0 + n_main * 16.0 + n_det * 4.0
	h = lerpf(h, 23.0 + n_main * 3.5 + n_det * 2.2, w_swamp * 0.72)
	h = lerpf(h, 27.5 + n_main * 5.5 + n_det * 2.0, w_savana * 0.65)
	h += w_volc * (16.0 + maxf(0.0, n_ridge) * 18.0)

	return apply_caldera_fold(w_volc, h)


func get_surface_height(wx: int, wz: int) -> int:
	return clampi(int(round(_sample_height_raw(wx, wz))), 8, 62)


func _pick_ore(wx: int, wy: int, wz: int, is_volcanic: bool) -> int:
	var h: int = _hash3(wx, wy, wz, world_seed + 551) % 1000
	if is_volcanic and wy <= 34 and h < 6:
		return _Blocks.BATU_PUSAKA
	if wy <= 14 and h < 5:
		return _Blocks.BATU_PUSAKA
	if wy <= 28 and h < 22:
		return _Blocks.BIJIH_BESI
	if wy <= 38 and h < 38:
		return _Blocks.BIJIH_TEMBAGA
	if wy <= 48 and h < 58:
		return _Blocks.BATU_BARA
	return _Blocks.BATU_VULKANIK if is_volcanic else _Blocks.BATU


func _set_in_chunk(blocks: PackedByteArray, lx: int, ly: int, lz: int, bid: int, overwrite_solid: bool) -> int:
	if lx < 0 or lx >= _Math.CHUNK_W or lz < 0 or lz >= _Math.CHUNK_D or ly <= 0 or ly >= _Math.CHUNK_H:
		return -1
	var idx: int = lx + lz * _Math.CHUNK_W + ly * _Math.CHUNK_AREA
	if not overwrite_solid and blocks[idx] != _Blocks.UDARA:
		return -1
	blocks[idx] = bid
	return ly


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
			var biome: int = get_biome_at(wx, wz)
			var raw_h: float = _sample_height_raw(wx, wz)
			var h: int = clampi(int(round(raw_h)), 8, 62)
			var is_volc: bool = biome == _Biomes.GUNUNG_BERAPI
			var is_caldera: bool = is_volc and h >= 47 and h <= 50 and _ridge_noise.get_noise_2d(float(wx), float(wz)) > 0.52

			var col_max: int = maxi(h, _Math.SEA_LEVEL)
			if is_caldera:
				col_max = maxi(col_max, 50)
			if col_max > top_y:
				top_y = col_max

			var col_xy: int = lx + z_off
			blocks[col_xy] = _Blocks.BATU_DASAR

			var stone_top: int = maxi(1, h - 4)
			for ly in range(1, stone_top + 1):
				var bid: int = _pick_ore(wx, ly, wz, is_volc)
				if ly > 2 and ly < h - 3:
					if _cave_noise.get_noise_3d(float(wx), float(ly) * 1.4, float(wz)) > 0.52:
						bid = _Blocks.LAVA if ly <= 4 else _Blocks.UDARA
				blocks[col_xy + ly * _Math.CHUNK_AREA] = bid

			var sub_block: int = _Blocks.TANAH
			var top_block: int = _Blocks.RUMPUT
			var h_hash: int = _hash2(wx, wz, world_seed + 19) % 100

			if biome == _Biomes.GUNUNG_BERAPI:
				sub_block = _Blocks.BATU_VULKANIK
				if is_caldera:
					top_block = _Blocks.OBSIDIAN
				elif h > 34 and h_hash < 32:
					top_block = _Blocks.ABU_VULKANIK
				else:
					top_block = _Blocks.BATU_VULKANIK
			elif biome == _Biomes.RAWA_BAMBU:
				if h <= _Math.SEA_LEVEL:
					sub_block = _Blocks.TANAH_LIAT if h_hash < 45 else _Blocks.LUMPUR
					top_block = sub_block
				else:
					sub_block = _Blocks.LUMPUR
					top_block = _Blocks.RUMPUT_RAWA if h_hash < 78 else _Blocks.LUMPUR
			elif biome == _Biomes.SAVANA_SAWAH:
				if h <= _Math.SEA_LEVEL + 1:
					sub_block = _Blocks.TANAH
					top_block = _Blocks.PASIR if h < _Math.SEA_LEVEL else _Blocks.TANAH_SUBUR
				elif h <= _Math.SEA_LEVEL + 5 and h_hash < 55:
					sub_block = _Blocks.TANAH
					top_block = _Blocks.TANAH_SUBUR
				else:
					sub_block = _Blocks.TANAH
					top_block = _Blocks.RUMPUT_KERING
			else: # HUTAN_TROPIS
				if h < _Math.SEA_LEVEL - 2 and h_hash < 35:
					sub_block = _Blocks.KERIKIL
					top_block = _Blocks.KERIKIL
				elif h <= _Math.SEA_LEVEL + 2:
					sub_block = _Blocks.PASIR
					top_block = _Blocks.PASIR
				else:
					sub_block = _Blocks.TANAH
					top_block = _Blocks.RUMPUT

			# Anti soft-lock: scatter ~6% surface KERIKIL patches on land above sea level in all biomes.
			if h > _Math.SEA_LEVEL and not is_caldera:
				var gravel_hash: int = _hash2(wx, wz, world_seed + 1777) % 100
				if gravel_hash < 6:
					top_block = _Blocks.KERIKIL

			for ly in range(stone_top + 1, h):
				blocks[col_xy + ly * _Math.CHUNK_AREA] = sub_block
			blocks[col_xy + h * _Math.CHUNK_AREA] = top_block

			if h < _Math.SEA_LEVEL:
				for ly in range(h + 1, _Math.SEA_LEVEL + 1):
					blocks[col_xy + ly * _Math.CHUNK_AREA] = _Blocks.AIR
			elif is_caldera and h < 50:
				for ly in range(h + 1, 50):
					blocks[col_xy + ly * _Math.CHUNK_AREA] = _Blocks.LAVA

	# Deterministic cross-chunk trees & surface flora pass (margin -2..17).
	top_y = _generate_flora_pass(blocks, base_wx, base_wz, top_y)

	chunk.max_non_air_y = top_y
	if not deltas.is_empty():
		chunk.apply_deltas(deltas)
	return chunk


func _generate_flora_pass(blocks: PackedByteArray, base_wx: int, base_wz: int, top_y: int) -> int:
	# 1. Surface cross plants inside this chunk (BAMBU, PADI_LIAR & SEMAK_KERING).
	for lz in range(_Math.CHUNK_D):
		var wz: int = base_wz + lz
		for lx in range(_Math.CHUNK_W):
			var wx: int = base_wx + lx
			var biome: int = get_biome_at(wx, wz)
			var h: int = get_surface_height(wx, wz)
			if h <= _Math.SEA_LEVEL or h >= _Math.CHUNK_H - 12:
				continue
			var r: int = _hash2(wx, wz, world_seed + 313) % 100
			if biome == _Biomes.RAWA_BAMBU and r < 14:
				var stalk_h: int = 4 + (_hash2(wx, wz, world_seed + 419) % 5)
				for dy in range(1, stalk_h + 1):
					var y_set: int = _set_in_chunk(blocks, lx, h + dy, lz, _Blocks.BAMBU, false)
					if y_set > top_y:
						top_y = y_set
			elif biome == _Biomes.SAVANA_SAWAH and h <= _Math.SEA_LEVEL + 6 and r < 22:
				var y_set: int = _set_in_chunk(blocks, lx, h + 1, lz, _Blocks.PADI_LIAR, false)
				if y_set > top_y:
					top_y = y_set
			elif biome == _Biomes.GUNUNG_BERAPI and r < 10:
				var y_set: int = _set_in_chunk(blocks, lx, h + 1, lz, _Blocks.SEMAK_KERING, false)
				if y_set > top_y:
					top_y = y_set
			elif biome == _Biomes.SAVANA_SAWAH and r >= 22 and r < 28:
				var y_set: int = _set_in_chunk(blocks, lx, h + 1, lz, _Blocks.SEMAK_KERING, false)
				if y_set > top_y:
					top_y = y_set

	# 2. Spaced cross-chunk trees (iterating margin -2..17 around this chunk).
	var min_wx: int = base_wx - 2
	var max_wx: int = base_wx + _Math.CHUNK_W + 1
	var min_wz: int = base_wz - 2
	var max_wz: int = base_wz + _Math.CHUNK_D + 1

	var cell_size: int = 5
	var cmin_x: int = floori(float(min_wx) / float(cell_size))
	var cmax_x: int = floori(float(max_wx) / float(cell_size))
	var cmin_z: int = floori(float(min_wz) / float(cell_size))
	var cmax_z: int = floori(float(max_wz) / float(cell_size))

	for cz in range(cmin_z, cmax_z + 1):
		for cx in range(cmin_x, cmax_x + 1):
			var ch: int = _hash2(cx, cz, world_seed + 887)
			var wx: int = cx * cell_size + (ch % cell_size)
			var wz: int = cz * cell_size + ((ch >> 4) % cell_size)
			if wx < min_wx or wx > max_wx or wz < min_wz or wz > max_wz:
				continue

			var biome: int = get_biome_at(wx, wz)
			if biome == _Biomes.GUNUNG_BERAPI:
				continue
			var h: int = get_surface_height(wx, wz)
			if h <= _Math.SEA_LEVEL or h >= _Math.CHUNK_H - 12:
				continue

			var chance: int = (ch >> 8) % 100
			var lx: int = wx - base_wx
			var lz: int = wz - base_wz

			if biome == _Biomes.HUTAN_TROPIS:
				if h <= _Math.SEA_LEVEL + 4 and chance < 42:
					top_y = _place_coconut_palm(blocks, lx, h, lz, ch, top_y)
				elif h > _Math.SEA_LEVEL + 4 and chance < 62:
					top_y = _place_tropical_tree(blocks, lx, h, lz, ch, top_y)
			elif biome == _Biomes.RAWA_BAMBU and chance < 26:
				top_y = _place_tropical_tree(blocks, lx, h, lz, ch, top_y)
			elif biome == _Biomes.SAVANA_SAWAH and h > _Math.SEA_LEVEL + 3 and chance < 28:
				top_y = _place_acacia_tree(blocks, lx, h, lz, ch, top_y)

	return top_y


func _place_tropical_tree(blocks: PackedByteArray, lx: int, ground_y: int, lz: int, hsh: int, top_y: int) -> int:
	var trunk_h: int = 4 + ((hsh >> 15) % 3)
	for dy in range(1, trunk_h + 1):
		var ys: int = _set_in_chunk(blocks, lx, ground_y + dy, lz, _Blocks.KAYU_TROPIS, true)
		if ys > top_y: top_y = ys

	var crown_y: int = ground_y + trunk_h
	for dy in range(-1, 2):
		var rad: int = 2 if dy < 1 else 1
		for dz in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				if rad == 2 and absi(dx) == 2 and absi(dz) == 2:
					continue
				if dx == 0 and dz == 0 and dy <= 0:
					continue
				var ys: int = _set_in_chunk(blocks, lx + dx, crown_y + dy, lz + dz, _Blocks.DAUN_TROPIS, false)
				if ys > top_y: top_y = ys
	return top_y


func _place_coconut_palm(blocks: PackedByteArray, lx: int, ground_y: int, lz: int, hsh: int, top_y: int) -> int:
	var trunk_h: int = 5 + ((hsh >> 15) % 3)
	for dy in range(1, trunk_h + 1):
		var ys: int = _set_in_chunk(blocks, lx, ground_y + dy, lz, _Blocks.KAYU_KELAPA, true)
		if ys > top_y: top_y = ys

	var crown_y: int = ground_y + trunk_h
	var ys_top: int = _set_in_chunk(blocks, lx, crown_y + 1, lz, _Blocks.DAUN_KELAPA, false)
	if ys_top > top_y: top_y = ys_top

	# 4 arching palm fronds + hanging coconuts underneath.
	for arm in range(4):
		var dx: int = 1 if arm == 0 else (-1 if arm == 1 else 0)
		var dz: int = 1 if arm == 2 else (-1 if arm == 3 else 0)
		var y1: int = _set_in_chunk(blocks, lx + dx, crown_y + 1, lz + dz, _Blocks.DAUN_KELAPA, false)
		var y2: int = _set_in_chunk(blocks, lx + dx * 2, crown_y, lz + dz * 2, _Blocks.DAUN_KELAPA, false)
		if y1 > top_y: top_y = y1
		if y2 > top_y: top_y = y2
		if ((hsh >> (18 + arm)) & 1) == 1 or arm == 0:
			var yc: int = _set_in_chunk(blocks, lx + dx, crown_y, lz + dz, _Blocks.BUAH_KELAPA, false)
			if yc > top_y: top_y = yc
	return top_y


func _place_acacia_tree(blocks: PackedByteArray, lx: int, ground_y: int, lz: int, hsh: int, top_y: int) -> int:
	var trunk_h: int = 4 + ((hsh >> 15) % 2)
	for dy in range(1, trunk_h + 1):
		var ys: int = _set_in_chunk(blocks, lx, ground_y + dy, lz, _Blocks.KAYU_AKASIA, true)
		if ys > top_y: top_y = ys

	var crown_y: int = ground_y + trunk_h
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			if absi(dx) == 2 and absi(dz) == 2:
				continue
			var ys: int = _set_in_chunk(blocks, lx + dx, crown_y + 1, lz + dz, _Blocks.DAUN_AKASIA, false)
			if ys > top_y: top_y = ys
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dz == 0:
				continue
			var ys: int = _set_in_chunk(blocks, lx + dx, crown_y, lz + dz, _Blocks.DAUN_AKASIA, false)
			if ys > top_y: top_y = ys
	return top_y


static func get_tree_offsets(species: int, hsh: int = 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var h: int = absi(hsh)
	var sp: int = clampi(species, 0, 2)

	if sp == 1:
		var trunk_h: int = 5 + ((h >> 15) % 3)
		for dy in range(0, trunk_h):
			out.append({"offset": Vector3i(0, dy, 0), "bid": _Blocks.KAYU_KELAPA, "overwrite": true})
		var crown_dy: int = trunk_h - 1
		out.append({"offset": Vector3i(0, crown_dy + 1, 0), "bid": _Blocks.DAUN_KELAPA, "overwrite": false})
		for arm in range(4):
			var dx: int = 1 if arm == 0 else (-1 if arm == 1 else 0)
			var dz: int = 1 if arm == 2 else (-1 if arm == 3 else 0)
			out.append({"offset": Vector3i(dx, crown_dy + 1, dz), "bid": _Blocks.DAUN_KELAPA, "overwrite": false})
			out.append({"offset": Vector3i(dx * 2, crown_dy, dz * 2), "bid": _Blocks.DAUN_KELAPA, "overwrite": false})
			if ((h >> (18 + arm)) & 1) == 1 or arm == 0:
				out.append({"offset": Vector3i(dx, crown_dy, dz), "bid": _Blocks.BUAH_KELAPA, "overwrite": false})
		return out

	if sp == 2:
		var trunk_h: int = 4 + ((h >> 15) % 2)
		for dy in range(0, trunk_h):
			out.append({"offset": Vector3i(0, dy, 0), "bid": _Blocks.KAYU_AKASIA, "overwrite": true})
		var crown_dy: int = trunk_h - 1
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				if absi(dx) == 2 and absi(dz) == 2:
					continue
				out.append({"offset": Vector3i(dx, crown_dy + 1, dz), "bid": _Blocks.DAUN_AKASIA, "overwrite": false})
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				out.append({"offset": Vector3i(dx, crown_dy, dz), "bid": _Blocks.DAUN_AKASIA, "overwrite": false})
		return out

	# Species 0: Tropis
	var trunk_h: int = 4 + ((h >> 15) % 3)
	for dy in range(0, trunk_h):
		out.append({"offset": Vector3i(0, dy, 0), "bid": _Blocks.KAYU_TROPIS, "overwrite": true})
	var crown_dy: int = trunk_h - 1
	for dy in range(-1, 2):
		var rad: int = 2 if dy < 1 else 1
		for dz in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				if rad == 2 and absi(dx) == 2 and absi(dz) == 2:
					continue
				if dx == 0 and dz == 0 and dy <= 0:
					continue
				out.append({"offset": Vector3i(dx, crown_dy + dy, dz), "bid": _Blocks.DAUN_TROPIS, "overwrite": false})
	return out
