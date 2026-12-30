class_name ChunkMesher
extends RefCounted

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")


class _SurfaceBuf extends RefCounted:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func to_dict() -> Dictionary:
		return {
			"verts": verts,
			"normals": normals,
			"uvs": uvs,
			"colors": colors,
			"indices": indices,
		}


class _ColBuf extends RefCounted:
	var faces := PackedVector3Array()


static func _make_empty_surface() -> Dictionary:
	return {
		"verts": PackedVector3Array(),
		"normals": PackedVector3Array(),
		"uvs": PackedVector2Array(),
		"colors": PackedColorArray(),
		"indices": PackedInt32Array(),
	}


static func _ao_value(ao_level: int) -> float:
	match ao_level:
		0: return 0.42
		1: return 0.64
		2: return 0.82
		_: return 1.0


static func _sample_block(
	blocks: PackedByteArray,
	lx: int,
	ly: int,
	lz: int,
	slice_nx: PackedByteArray,
	slice_px: PackedByteArray,
	slice_nz: PackedByteArray,
	slice_pz: PackedByteArray,
	missing_as_solid: bool
) -> int:
	if ly < 0:
		return _Blocks.BATU_DASAR
	if ly >= _Math.CHUNK_H:
		return _Blocks.UDARA

	var in_x: bool = lx >= 0 and lx < _Math.CHUNK_W
	var in_z: bool = lz >= 0 and lz < _Math.CHUNK_D
	if in_x and in_z:
		return blocks[lx + lz * _Math.CHUNK_W + ly * _Math.CHUNK_AREA]

	if lx == -1 and in_z:
		if slice_nx.size() > 0:
			return slice_nx[lz + ly * _Math.CHUNK_W]
		return _Blocks.BATU if missing_as_solid else _Blocks.UDARA
	if lx == _Math.CHUNK_W and in_z:
		if slice_px.size() > 0:
			return slice_px[lz + ly * _Math.CHUNK_W]
		return _Blocks.BATU if missing_as_solid else _Blocks.UDARA
	if lz == -1 and in_x:
		if slice_nz.size() > 0:
			return slice_nz[lx + ly * _Math.CHUNK_W]
		return _Blocks.BATU if missing_as_solid else _Blocks.UDARA
	if lz == _Math.CHUNK_D and in_x:
		if slice_pz.size() > 0:
			return slice_pz[lx + ly * _Math.CHUNK_W]
		return _Blocks.BATU if missing_as_solid else _Blocks.UDARA

	return _Blocks.UDARA


static func _corner_ao(
	blocks: PackedByteArray,
	opaque_lut: PackedByteArray,
	lx: int,
	ly: int,
	lz: int,
	dir: Vector3i,
	corner: Vector3,
	slice_nx: PackedByteArray,
	slice_px: PackedByteArray,
	slice_nz: PackedByteArray,
	slice_pz: PackedByteArray
) -> int:
	var nx: int = lx + dir.x
	var ny: int = ly + dir.y
	var nz: int = lz + dir.z

	var t1x: int = 0
	var t1y: int = 0
	var t1z: int = 0
	var t2x: int = 0
	var t2y: int = 0
	var t2z: int = 0
	if dir.y != 0:
		t1x = 1 if corner.x > 0.5 else -1
		t2z = 1 if corner.z > 0.5 else -1
	elif dir.x != 0:
		t1y = 1 if corner.y > 0.5 else -1
		t2z = 1 if corner.z > 0.5 else -1
	else:
		t1x = 1 if corner.x > 0.5 else -1
		t2y = 1 if corner.y > 0.5 else -1

	var s1: int = opaque_lut[_sample_block(
		blocks, nx + t1x, ny + t1y, nz + t1z, slice_nx, slice_px, slice_nz, slice_pz, false
	)]
	var s2: int = opaque_lut[_sample_block(
		blocks, nx + t2x, ny + t2y, nz + t2z, slice_nx, slice_px, slice_nz, slice_pz, false
	)]
	if s1 == 1 and s2 == 1:
		return 0
	var c: int = opaque_lut[_sample_block(
		blocks, nx + t1x + t2x, ny + t1y + t2y, nz + t1z + t2z, slice_nx, slice_px, slice_nz, slice_pz, false
	)]
	return 3 - (s1 + s2 + c)


static func _append_box_to_surface(
	surf: _SurfaceBuf,
	col_buf: _ColBuf,
	origin: Vector3,
	bmin: Vector3,
	bmax: Vector3,
	tile_top: int,
	tile_bot: int,
	tile_side: int,
	emit_visual: bool,
	emit_col: bool
) -> void:
	var x0: float = bmin.x
	var y0: float = bmin.y
	var z0: float = bmin.z
	var x1: float = bmax.x
	var y1: float = bmax.y
	var z1: float = bmax.z

	var px0: float = origin.x + x0
	var py0: float = origin.y + y0
	var pz0: float = origin.z + z0
	var px1: float = origin.x + x1
	var py1: float = origin.y + y1
	var pz1: float = origin.z + z1

	var cx0: float = clampf(x0, 0.0, 1.0)
	var cy0: float = clampf(y0, 0.0, 1.0)
	var cz0: float = clampf(z0, 0.0, 1.0)
	var cx1: float = clampf(x1, 0.0, 1.0)
	var cy1: float = clampf(y1, 0.0, 1.0)
	var cz1: float = clampf(z1, 0.0, 1.0)

	var r_top := Rect2()
	var r_bot := Rect2()
	var r_side := Rect2()
	if emit_visual and surf != null:
		r_top = _Blocks.tile_uv_rect(tile_top)
		r_bot = _Blocks.tile_uv_rect(tile_bot)
		r_side = _Blocks.tile_uv_rect(tile_side)

	for fi in range(6):
		var v0: Vector3
		var v1: Vector3
		var v2: Vector3
		var v3: Vector3
		var n: Vector3
		var shade: float
		var rect: Rect2
		var ua: float
		var ub: float
		var va: float
		var vb: float

		match fi:
			0: # +Y
				v0 = Vector3(px0, py1, pz0)
				v1 = Vector3(px1, py1, pz0)
				v2 = Vector3(px1, py1, pz1)
				v3 = Vector3(px0, py1, pz1)
				n = Vector3(0.0, 1.0, 0.0)
				shade = 1.0
				rect = r_top
				ua = cx0; ub = cx1; va = cz0; vb = cz1
			1: # -Y
				v0 = Vector3(px0, py0, pz1)
				v1 = Vector3(px1, py0, pz1)
				v2 = Vector3(px1, py0, pz0)
				v3 = Vector3(px0, py0, pz0)
				n = Vector3(0.0, -1.0, 0.0)
				shade = 0.72
				rect = r_bot
				ua = cx0; ub = cx1; va = 1.0 - cz1; vb = 1.0 - cz0
			2: # +Z
				v0 = Vector3(px0, py1, pz1)
				v1 = Vector3(px1, py1, pz1)
				v2 = Vector3(px1, py0, pz1)
				v3 = Vector3(px0, py0, pz1)
				n = Vector3(0.0, 0.0, 1.0)
				shade = 0.88
				rect = r_side
				ua = cx0; ub = cx1; va = 1.0 - cy1; vb = 1.0 - cy0
			3: # -Z
				v0 = Vector3(px1, py1, pz0)
				v1 = Vector3(px0, py1, pz0)
				v2 = Vector3(px0, py0, pz0)
				v3 = Vector3(px1, py0, pz0)
				n = Vector3(0.0, 0.0, -1.0)
				shade = 0.88
				rect = r_side
				ua = 1.0 - cx1; ub = 1.0 - cx0; va = 1.0 - cy1; vb = 1.0 - cy0
			4: # +X
				v0 = Vector3(px1, py1, pz1)
				v1 = Vector3(px1, py1, pz0)
				v2 = Vector3(px1, py0, pz0)
				v3 = Vector3(px1, py0, pz1)
				n = Vector3(1.0, 0.0, 0.0)
				shade = 0.93
				rect = r_side
				ua = 1.0 - cz1; ub = 1.0 - cz0; va = 1.0 - cy1; vb = 1.0 - cy0
			_: # -X
				v0 = Vector3(px0, py1, pz0)
				v1 = Vector3(px0, py1, pz1)
				v2 = Vector3(px0, py0, pz1)
				v3 = Vector3(px0, py0, pz0)
				n = Vector3(-1.0, 0.0, 0.0)
				shade = 0.93
				rect = r_side
				ua = cz0; ub = cz1; va = 1.0 - cy1; vb = 1.0 - cy0

		if emit_visual and surf != null:
			var u0: float = rect.position.x + ua * rect.size.x
			var u1: float = rect.position.x + ub * rect.size.x
			var v0_uv: float = rect.position.y + va * rect.size.y
			var v1_uv: float = rect.position.y + vb * rect.size.y
			var col := Color(shade, shade, shade, 1.0)
			var base_idx: int = surf.verts.size()
			surf.verts.append(v0); surf.verts.append(v1); surf.verts.append(v2); surf.verts.append(v3)
			surf.normals.append(n); surf.normals.append(n); surf.normals.append(n); surf.normals.append(n)
			surf.uvs.append(Vector2(u0, v0_uv)); surf.uvs.append(Vector2(u1, v0_uv))
			surf.uvs.append(Vector2(u1, v1_uv)); surf.uvs.append(Vector2(u0, v1_uv))
			surf.colors.append(col); surf.colors.append(col); surf.colors.append(col); surf.colors.append(col)
			surf.indices.append(base_idx + 0); surf.indices.append(base_idx + 1); surf.indices.append(base_idx + 2)
			surf.indices.append(base_idx + 0); surf.indices.append(base_idx + 2); surf.indices.append(base_idx + 3)

		if emit_col and col_buf != null:
			col_buf.faces.append(v0); col_buf.faces.append(v1); col_buf.faces.append(v2)
			col_buf.faces.append(v0); col_buf.faces.append(v2); col_buf.faces.append(v3)


static func build_mesh_data(chunk: RefCounted, neighbor_slices: Dictionary = {}, lit_furnaces: Dictionary = {}, block_meta: Dictionary = {}) -> Dictionary:
	if chunk == null or chunk.max_non_air_y < 0:
		return {
			"opaque": _make_empty_surface(),
			"cutout": _make_empty_surface(),
			"translucent": _make_empty_surface(),
			"emissive": _make_empty_surface(),
			"emissive_cutout": _make_empty_surface(),
			"collision_faces": PackedVector3Array(),
		}

	var meta_doors: Dictionary = block_meta.get("doors", {})
	var meta_facings: Dictionary = block_meta.get("facings", {})
	var meta_fluids: Dictionary = block_meta.get("fluids", {})

	var blocks: PackedByteArray = chunk.blocks
	var max_y: int = chunk.max_non_air_y

	var slice_nx: PackedByteArray = neighbor_slices.get(Vector2i(-1, 0), PackedByteArray())
	var slice_px: PackedByteArray = neighbor_slices.get(Vector2i(1, 0), PackedByteArray())
	var slice_nz: PackedByteArray = neighbor_slices.get(Vector2i(0, -1), PackedByteArray())
	var slice_pz: PackedByteArray = neighbor_slices.get(Vector2i(0, 1), PackedByteArray())

	# Thread-local face tables (never share const Array/Dictionary across WorkerThreadPool threads).
	var face_dirs: Array[Vector3i] = [
		Vector3i(0, 1, 0),
		Vector3i(0, -1, 0),
		Vector3i(0, 0, 1),
		Vector3i(0, 0, -1),
		Vector3i(1, 0, 0),
		Vector3i(-1, 0, 0),
	]
	var face_normals := PackedVector3Array([
		Vector3(0, 1, 0),
		Vector3(0, -1, 0),
		Vector3(0, 0, 1),
		Vector3(0, 0, -1),
		Vector3(1, 0, 0),
		Vector3(-1, 0, 0),
	])
	var face_shades := PackedFloat32Array([1.0, 0.72, 0.88, 0.88, 0.93, 0.93])
	var face_verts := PackedVector3Array([
		Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 1, 1), Vector3(0, 1, 1), # +Y
		Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, 0), # -Y
		Vector3(0, 1, 1), Vector3(1, 1, 1), Vector3(1, 0, 1), Vector3(0, 0, 1), # +Z
		Vector3(1, 1, 0), Vector3(0, 1, 0), Vector3(0, 0, 0), Vector3(1, 0, 0), # -Z
		Vector3(1, 1, 1), Vector3(1, 1, 0), Vector3(1, 0, 0), Vector3(1, 0, 1), # +X
		Vector3(0, 1, 0), Vector3(0, 1, 1), Vector3(0, 0, 1), Vector3(0, 0, 0), # -X
	])

	var op_sb := _SurfaceBuf.new()
	var cu_sb := _SurfaceBuf.new()
	var tr_sb := _SurfaceBuf.new()
	var em_sb := _SurfaceBuf.new()
	var ec_sb := _SurfaceBuf.new()
	var col_buf := _ColBuf.new()

	var cardinal_dirs: Array[Vector3i] = [
		Vector3i(1, 0, 0),
		Vector3i(-1, 0, 0),
		Vector3i(0, 0, 1),
		Vector3i(0, 0, -1),
	]

	# Thread-local block-property LUTs (avoid ~18 GDScript calls per buried voxel).
	var lut_size: int = _Blocks.MAX_BLOCK_ID + 1
	var opaque_lut := PackedByteArray()
	var cross_lut := PackedByteArray()
	var cutout_lut := PackedByteArray()
	var emissive_lut := PackedByteArray()
	var emissive_cutout_lut := PackedByteArray()
	var glass_lut := PackedByteArray()
	var liquid_lut := PackedByteArray()
	var solid_lut := PackedByteArray()
	opaque_lut.resize(lut_size)
	cross_lut.resize(lut_size)
	cutout_lut.resize(lut_size)
	emissive_lut.resize(lut_size)
	emissive_cutout_lut.resize(lut_size)
	glass_lut.resize(lut_size)
	liquid_lut.resize(lut_size)
	solid_lut.resize(lut_size)
	for id in range(lut_size):
		opaque_lut[id] = 1 if _Blocks.is_opaque(id) else 0
		cross_lut[id] = 1 if _Blocks.is_cross_plant(id) else 0
		cutout_lut[id] = 1 if _Blocks.is_cutout(id) else 0
		emissive_lut[id] = 1 if _Blocks.is_emissive(id) else 0
		emissive_cutout_lut[id] = 1 if _Blocks.is_emissive_cutout(id) else 0
		glass_lut[id] = 1 if _Blocks.is_translucent_surface(id) else 0
		liquid_lut[id] = 1 if _Blocks.is_liquid(id) else 0
		solid_lut[id] = 1 if _Blocks.is_solid(id) else 0

	var has_lit_furnaces: bool = not lit_furnaces.is_empty()

	var last_y: int = _Math.CHUNK_H - 1
	var last_x: int = _Math.CHUNK_W - 1
	var last_z: int = _Math.CHUNK_D - 1

	for ly in range(max_y + 1):
		var y_base: int = ly * _Math.CHUNK_AREA
		var interior_y: bool = ly > 0 and ly < last_y
		for lz in range(_Math.CHUNK_D):
			var z_base: int = y_base + lz * _Math.CHUNK_W
			var interior_yz: bool = interior_y and lz > 0 and lz < last_z
			for lx in range(_Math.CHUNK_W):
				var idx: int = z_base + lx
				var bid: int = blocks[idx]
				if bid == _Blocks.UDARA:
					continue

				var is_op: bool = opaque_lut[bid] == 1
				# Fast-skip completely buried interior opaque voxels with zero function calls.
				if is_op and interior_yz and lx > 0 and lx < last_x:
					if (
						opaque_lut[blocks[idx + _Math.CHUNK_AREA]] == 1
						and opaque_lut[blocks[idx - _Math.CHUNK_AREA]] == 1
						and opaque_lut[blocks[idx + _Math.CHUNK_W]] == 1
						and opaque_lut[blocks[idx - _Math.CHUNK_W]] == 1
						and opaque_lut[blocks[idx + 1]] == 1
						and opaque_lut[blocks[idx - 1]] == 1
					):
						continue

				var origin := Vector3(float(lx), float(ly), float(lz))
				var local_pos := Vector3i(lx, ly, lz)

				# Custom v1.4 non-cube block shapes (handled before standard 6-face cube loop).
				if bid == _Blocks.LEMPENG_KAYU or bid == _Blocks.LEMPENG_BATU:
					_append_box_to_surface(
						op_sb, col_buf, origin,
						Vector3(0.0, 0.0, 0.0), Vector3(1.0, 0.5, 1.0),
						_Blocks.get_face_tile(bid, Vector3i.UP),
						_Blocks.get_face_tile(bid, Vector3i.DOWN),
						_Blocks.get_face_tile(bid, Vector3i.RIGHT),
						true, true
					)
					continue
				elif bid == _Blocks.TANGGA_BLOK:
					var st_tile: int = _Blocks.get_face_tile(bid, Vector3i.UP)
					_append_box_to_surface(op_sb, col_buf, origin, Vector3(0.0, 0.0, 0.0), Vector3(1.0, 0.5, 1.0), st_tile, st_tile, st_tile, true, true)
					var st_facing: int = int(meta_facings.get(local_pos, 0))
					var up_min := Vector3(0.0, 0.5, 0.5)
					var up_max := Vector3(1.0, 1.0, 1.0)
					match st_facing:
						1:
							up_min = Vector3(0.0, 0.5, 0.0)
							up_max = Vector3(1.0, 1.0, 0.5)
						2:
							up_min = Vector3(0.5, 0.5, 0.0)
							up_max = Vector3(1.0, 1.0, 1.0)
						3:
							up_min = Vector3(0.0, 0.5, 0.0)
							up_max = Vector3(0.5, 1.0, 1.0)
					_append_box_to_surface(op_sb, col_buf, origin, up_min, up_max, st_tile, st_tile, st_tile, true, true)
					continue
				elif bid == _Blocks.PAGAR_KAYU:
					var f_tile: int = _Blocks.get_face_tile(bid, Vector3i.UP)
					_append_box_to_surface(op_sb, col_buf, origin, Vector3(0.375, 0.0, 0.375), Vector3(0.625, 1.0, 0.625), f_tile, f_tile, f_tile, true, false)
					_append_box_to_surface(null, col_buf, origin, Vector3(0.35, 0.0, 0.35), Vector3(0.65, 1.5, 0.65), f_tile, f_tile, f_tile, false, true)
					for cdir in cardinal_dirs:
						var nb_f: int = _sample_block(
							blocks, lx + cdir.x, ly, lz + cdir.z, slice_nx, slice_px, slice_nz, slice_pz, false
						)
						if nb_f == _Blocks.PAGAR_KAYU or opaque_lut[nb_f] == 1:
							var rx0: float = 0.5 if cdir.x > 0 else (0.0 if cdir.x < 0 else 0.45)
							var rx1: float = 1.0 if cdir.x > 0 else (0.5 if cdir.x < 0 else 0.55)
							var rz0: float = 0.5 if cdir.z > 0 else (0.0 if cdir.z < 0 else 0.45)
							var rz1: float = 1.0 if cdir.z > 0 else (0.5 if cdir.z < 0 else 0.55)
							var cx0_c: float = 0.5 if cdir.x > 0 else (0.0 if cdir.x < 0 else 0.35)
							var cx1_c: float = 1.0 if cdir.x > 0 else (0.5 if cdir.x < 0 else 0.65)
							var cz0_c: float = 0.5 if cdir.z > 0 else (0.0 if cdir.z < 0 else 0.35)
							var cz1_c: float = 1.0 if cdir.z > 0 else (0.5 if cdir.z < 0 else 0.65)
							_append_box_to_surface(op_sb, col_buf, origin, Vector3(rx0, 0.70, rz0), Vector3(rx1, 0.86, rz1), f_tile, f_tile, f_tile, true, false)
							_append_box_to_surface(op_sb, col_buf, origin, Vector3(rx0, 0.30, rz0), Vector3(rx1, 0.46, rz1), f_tile, f_tile, f_tile, true, false)
							_append_box_to_surface(null, col_buf, origin, Vector3(cx0_c, 0.0, cz0_c), Vector3(cx1_c, 1.5, cz1_c), f_tile, f_tile, f_tile, false, true)
					continue
				elif bid == _Blocks.PINTU_KAYU:
					var door: Dictionary = meta_doors.get(local_pos, {})
					var is_open: bool = bool(door.get("open", false))
					var d_facing: int = int(door.get("facing", 0))
					var is_top: bool = bool(door.get("is_top", false))
					var side_tile: int = _Blocks.get_face_tile(_Blocks.PINTU_KAYU, Vector3i.RIGHT, is_top)
					var cap_tile: int = 10
					var eff: int = d_facing
					if is_open:
						match d_facing:
							0: eff = 2
							1: eff = 3
							2: eff = 1
							_: eff = 0
					var dmin := Vector3(0.0, 0.0, 0.82)
					var dmax := Vector3(1.0, 1.0, 1.0)
					match eff:
						1:
							dmin = Vector3(0.0, 0.0, 0.0)
							dmax = Vector3(1.0, 1.0, 0.18)
						2:
							dmin = Vector3(0.82, 0.0, 0.0)
							dmax = Vector3(1.0, 1.0, 1.0)
						3:
							dmin = Vector3(0.0, 0.0, 0.0)
							dmax = Vector3(0.18, 1.0, 1.0)
					_append_box_to_surface(cu_sb, col_buf, origin, dmin, dmax, cap_tile, cap_tile, side_tile, true, not is_open)
					continue
				elif bid == _Blocks.TANGGA_BAMBU:
					var lad_facing: int = int(meta_facings.get(local_pos, 0))
					var l_rect: Rect2 = _Blocks.tile_uv_rect(_Blocks.get_face_tile(_Blocks.TANGGA_BAMBU, Vector3i.UP))
					var lu0: float = l_rect.position.x
					var lv0: float = l_rect.position.y
					var lu1: float = lu0 + l_rect.size.x
					var lv1: float = lv0 + l_rect.size.y
					var lv_0: Vector3
					var lv_1: Vector3
					var lv_2: Vector3
					var lv_3: Vector3
					var ln: Vector3
					match lad_facing:
						1:
							lv_0 = Vector3(0.0, 1.0, 0.06); lv_1 = Vector3(1.0, 1.0, 0.06)
							lv_2 = Vector3(1.0, 0.0, 0.06); lv_3 = Vector3(0.0, 0.0, 0.06)
							ln = Vector3(0.0, 0.0, 1.0)
						2:
							lv_0 = Vector3(0.94, 1.0, 0.0); lv_1 = Vector3(0.94, 1.0, 1.0)
							lv_2 = Vector3(0.94, 0.0, 1.0); lv_3 = Vector3(0.94, 0.0, 0.0)
							ln = Vector3(-1.0, 0.0, 0.0)
						3:
							lv_0 = Vector3(0.06, 1.0, 1.0); lv_1 = Vector3(0.06, 1.0, 0.0)
							lv_2 = Vector3(0.06, 0.0, 0.0); lv_3 = Vector3(0.06, 0.0, 1.0)
							ln = Vector3(1.0, 0.0, 0.0)
						_:
							lv_0 = Vector3(1.0, 1.0, 0.94); lv_1 = Vector3(0.0, 1.0, 0.94)
							lv_2 = Vector3(0.0, 0.0, 0.94); lv_3 = Vector3(1.0, 0.0, 0.94)
							ln = Vector3(0.0, 0.0, -1.0)
					var l_col := Color(0.95, 0.95, 0.95, 1.0)
					var l_base: int = cu_sb.verts.size()
					cu_sb.verts.append(origin + lv_0); cu_sb.verts.append(origin + lv_1); cu_sb.verts.append(origin + lv_2); cu_sb.verts.append(origin + lv_3)
					cu_sb.normals.append(ln); cu_sb.normals.append(ln); cu_sb.normals.append(ln); cu_sb.normals.append(ln)
					cu_sb.uvs.append(Vector2(lu0, lv0)); cu_sb.uvs.append(Vector2(lu1, lv0))
					cu_sb.uvs.append(Vector2(lu1, lv1)); cu_sb.uvs.append(Vector2(lu0, lv1))
					cu_sb.colors.append(l_col); cu_sb.colors.append(l_col); cu_sb.colors.append(l_col); cu_sb.colors.append(l_col)
					cu_sb.indices.append(l_base + 0); cu_sb.indices.append(l_base + 1); cu_sb.indices.append(l_base + 2)
					cu_sb.indices.append(l_base + 0); cu_sb.indices.append(l_base + 2); cu_sb.indices.append(l_base + 3)
					continue
				elif bid == _Blocks.TANAH_GARAPAN or bid == _Blocks.TANAH_GARAPAN_BASAH:
					_append_box_to_surface(
						op_sb, col_buf, origin,
						Vector3(0.0, 0.0, 0.0), Vector3(1.0, 0.9375, 1.0),
						_Blocks.get_face_tile(bid, Vector3i.UP),
						_Blocks.get_face_tile(bid, Vector3i.DOWN),
						_Blocks.get_face_tile(bid, Vector3i.RIGHT),
						true, true
					)
					continue

				# Cross-quad plants (BAMBU, PADI_LIAR, SEMAK_KERING, PADI_1..3, BIBIT_POHON) -> cutout;
				# OBOR_BAMBU -> compact emissive_cutout cross-quads; no collision.
				if cross_lut[bid] == 1:
					var p_tile: int = _Blocks.get_face_tile(bid, Vector3i.UP)
					var p_uv: Rect2 = _Blocks.tile_uv_rect(p_tile)
					var pu0: float = p_uv.position.x
					var pv0: float = p_uv.position.y
					var pu1: float = pu0 + p_uv.size.x
					var pv1: float = pv0 + p_uv.size.y
					var n_a := Vector3(0.7071, 0.0, -0.7071)
					var n_b := Vector3(0.7071, 0.0, 0.7071)
					if emissive_cutout_lut[bid] == 1:
						var ec_base: int = ec_sb.verts.size()
						var ec_col := Color(1.0, 1.0, 1.0, 1.0)
						var lo: float = 0.26
						var hi: float = 0.74
						var h_top: float = 0.72
						ec_sb.verts.append(origin + Vector3(lo, h_top, lo))
						ec_sb.verts.append(origin + Vector3(hi, h_top, hi))
						ec_sb.verts.append(origin + Vector3(hi, 0.0, hi))
						ec_sb.verts.append(origin + Vector3(lo, 0.0, lo))
						ec_sb.normals.append(n_a); ec_sb.normals.append(n_a); ec_sb.normals.append(n_a); ec_sb.normals.append(n_a)
						ec_sb.uvs.append(Vector2(pu0, pv0)); ec_sb.uvs.append(Vector2(pu1, pv0))
						ec_sb.uvs.append(Vector2(pu1, pv1)); ec_sb.uvs.append(Vector2(pu0, pv1))
						ec_sb.colors.append(ec_col); ec_sb.colors.append(ec_col); ec_sb.colors.append(ec_col); ec_sb.colors.append(ec_col)
						ec_sb.indices.append(ec_base + 0); ec_sb.indices.append(ec_base + 1); ec_sb.indices.append(ec_base + 2)
						ec_sb.indices.append(ec_base + 0); ec_sb.indices.append(ec_base + 2); ec_sb.indices.append(ec_base + 3)
						ec_sb.verts.append(origin + Vector3(lo, h_top, hi))
						ec_sb.verts.append(origin + Vector3(hi, h_top, lo))
						ec_sb.verts.append(origin + Vector3(hi, 0.0, lo))
						ec_sb.verts.append(origin + Vector3(lo, 0.0, hi))
						ec_sb.normals.append(n_b); ec_sb.normals.append(n_b); ec_sb.normals.append(n_b); ec_sb.normals.append(n_b)
						ec_sb.uvs.append(Vector2(pu0, pv0)); ec_sb.uvs.append(Vector2(pu1, pv0))
						ec_sb.uvs.append(Vector2(pu1, pv1)); ec_sb.uvs.append(Vector2(pu0, pv1))
						ec_sb.colors.append(ec_col); ec_sb.colors.append(ec_col); ec_sb.colors.append(ec_col); ec_sb.colors.append(ec_col)
						ec_sb.indices.append(ec_base + 4); ec_sb.indices.append(ec_base + 5); ec_sb.indices.append(ec_base + 6)
						ec_sb.indices.append(ec_base + 4); ec_sb.indices.append(ec_base + 6); ec_sb.indices.append(ec_base + 7)
					else:
						var b_idx: int = cu_sb.verts.size()
						var p_col := Color(0.95, 0.95, 0.95, 1.0)
						var c_top: float = 1.0
						if bid == _Blocks.PADI_1:
							c_top = 0.48
						elif bid == _Blocks.PADI_2:
							c_top = 0.74
						# Quad A: (0.15, y+c_top, 0.15) -> (0.85, y+c_top, 0.85)
						cu_sb.verts.append(origin + Vector3(0.15, c_top, 0.15))
						cu_sb.verts.append(origin + Vector3(0.85, c_top, 0.85))
						cu_sb.verts.append(origin + Vector3(0.85, 0.0, 0.85))
						cu_sb.verts.append(origin + Vector3(0.15, 0.0, 0.15))
						cu_sb.normals.append(n_a); cu_sb.normals.append(n_a); cu_sb.normals.append(n_a); cu_sb.normals.append(n_a)
						cu_sb.uvs.append(Vector2(pu0, pv0)); cu_sb.uvs.append(Vector2(pu1, pv0))
						cu_sb.uvs.append(Vector2(pu1, pv1)); cu_sb.uvs.append(Vector2(pu0, pv1))
						cu_sb.colors.append(p_col); cu_sb.colors.append(p_col); cu_sb.colors.append(p_col); cu_sb.colors.append(p_col)
						cu_sb.indices.append(b_idx + 0); cu_sb.indices.append(b_idx + 1); cu_sb.indices.append(b_idx + 2)
						cu_sb.indices.append(b_idx + 0); cu_sb.indices.append(b_idx + 2); cu_sb.indices.append(b_idx + 3)
						# Quad B: (0.15, y+c_top, 0.85) -> (0.85, y+c_top, 0.15)
						cu_sb.verts.append(origin + Vector3(0.15, c_top, 0.85))
						cu_sb.verts.append(origin + Vector3(0.85, c_top, 0.15))
						cu_sb.verts.append(origin + Vector3(0.85, 0.0, 0.15))
						cu_sb.verts.append(origin + Vector3(0.15, 0.0, 0.85))
						cu_sb.normals.append(n_b); cu_sb.normals.append(n_b); cu_sb.normals.append(n_b); cu_sb.normals.append(n_b)
						cu_sb.uvs.append(Vector2(pu0, pv0)); cu_sb.uvs.append(Vector2(pu1, pv0))
						cu_sb.uvs.append(Vector2(pu1, pv1)); cu_sb.uvs.append(Vector2(pu0, pv1))
						cu_sb.colors.append(p_col); cu_sb.colors.append(p_col); cu_sb.colors.append(p_col); cu_sb.colors.append(p_col)
						cu_sb.indices.append(b_idx + 4); cu_sb.indices.append(b_idx + 5); cu_sb.indices.append(b_idx + 6)
						cu_sb.indices.append(b_idx + 4); cu_sb.indices.append(b_idx + 6); cu_sb.indices.append(b_idx + 7)
					continue

				var is_cutout: bool = cutout_lut[bid] == 1
				var is_emissive: bool = emissive_lut[bid] == 1
				var is_liquid: bool = liquid_lut[bid] == 1
				var is_translucent: bool = glass_lut[bid] == 1
				var emit_collision: bool = solid_lut[bid] == 1 and not is_cutout
				var lower_top: bool = is_liquid and (ly == last_y or blocks[idx + _Math.CHUNK_AREA] == _Blocks.UDARA)
				var fluid_top_y: float = 0.875
				if lower_top:
					var flvl: int = int(meta_fluids.get(local_pos, 0))
					if flvl > 0:
						fluid_top_y = clampf(0.875 - float(flvl) * 0.10, 0.14, 0.875)
				var is_interior: bool = interior_yz and lx > 0 and lx < last_x
				var is_lit_furnace: bool = has_lit_furnaces and bid == _Blocks.TUNGKU and lit_furnaces.has(local_pos)

				for fi in range(6):
					var dir: Vector3i = face_dirs[fi]
					var nb: int
					if is_interior:
						match fi:
							0: nb = blocks[idx + _Math.CHUNK_AREA]
							1: nb = blocks[idx - _Math.CHUNK_AREA]
							2: nb = blocks[idx + _Math.CHUNK_W]
							3: nb = blocks[idx - _Math.CHUNK_W]
							4: nb = blocks[idx + 1]
							_: nb = blocks[idx - 1]
					else:
						nb = _sample_block(
							blocks, lx + dir.x, ly + dir.y, lz + dir.z, slice_nx, slice_px, slice_nz, slice_pz, true
						)
					if is_op:
						if opaque_lut[nb] == 1:
							continue
					else:
						if nb == bid or opaque_lut[nb] == 1:
							continue

					# Only +Z (fi == 2, Vector3i.BACK) glows on a lit TUNGKU.
					var emit_face_emissive: bool = is_lit_furnace and fi == 2
					var tile_id: int = _Blocks.get_face_tile(bid, dir, emit_face_emissive)
					var uv_rect: Rect2 = _Blocks.tile_uv_rect(tile_id)
					var u0: float = uv_rect.position.x
					var v0_uv: float = uv_rect.position.y
					var u1: float = u0 + uv_rect.size.x
					var v1_uv: float = v0_uv + uv_rect.size.y

					var v_off: int = fi * 4
					var fv0: Vector3 = face_verts[v_off]
					var fv1: Vector3 = face_verts[v_off + 1]
					var fv2: Vector3 = face_verts[v_off + 2]
					var fv3: Vector3 = face_verts[v_off + 3]
					var f_normal: Vector3 = face_normals[fi]
					var shade: float = face_shades[fi]

					var qv0: Vector3 = origin + fv0
					var qv1: Vector3 = origin + fv1
					var qv2: Vector3 = origin + fv2
					var qv3: Vector3 = origin + fv3
					if lower_top:
						if fv0.y > 0.5: qv0.y = origin.y + fluid_top_y
						if fv1.y > 0.5: qv1.y = origin.y + fluid_top_y
						if fv2.y > 0.5: qv2.y = origin.y + fluid_top_y
						if fv3.y > 0.5: qv3.y = origin.y + fluid_top_y

					var ao0: int = 3
					var ao1: int = 3
					var ao2: int = 3
					var ao3: int = 3
					if (is_op and not emit_face_emissive) or is_cutout:
						ao0 = _corner_ao(blocks, opaque_lut, lx, ly, lz, dir, fv0, slice_nx, slice_px, slice_nz, slice_pz)
						ao1 = _corner_ao(blocks, opaque_lut, lx, ly, lz, dir, fv1, slice_nx, slice_px, slice_nz, slice_pz)
						ao2 = _corner_ao(blocks, opaque_lut, lx, ly, lz, dir, fv2, slice_nx, slice_px, slice_nz, slice_pz)
						ao3 = _corner_ao(blocks, opaque_lut, lx, ly, lz, dir, fv3, slice_nx, slice_px, slice_nz, slice_pz)

					var c0: float = _ao_value(ao0) * shade
					var c1: float = _ao_value(ao1) * shade
					var c2: float = _ao_value(ao2) * shade
					var c3: float = _ao_value(ao3) * shade
					var flip_diag: bool = (ao0 + ao2) <= (ao1 + ao3)

					if is_emissive or emit_face_emissive:
						var base_idx: int = em_sb.verts.size()
						em_sb.verts.append(qv0); em_sb.verts.append(qv1); em_sb.verts.append(qv2); em_sb.verts.append(qv3)
						em_sb.normals.append(f_normal); em_sb.normals.append(f_normal); em_sb.normals.append(f_normal); em_sb.normals.append(f_normal)
						em_sb.uvs.append(Vector2(u0, v0_uv)); em_sb.uvs.append(Vector2(u1, v0_uv))
						em_sb.uvs.append(Vector2(u1, v1_uv)); em_sb.uvs.append(Vector2(u0, v1_uv))
						em_sb.colors.append(Color(1.0, 1.0, 1.0, 1.0)); em_sb.colors.append(Color(1.0, 1.0, 1.0, 1.0))
						em_sb.colors.append(Color(1.0, 1.0, 1.0, 1.0)); em_sb.colors.append(Color(1.0, 1.0, 1.0, 1.0))
						em_sb.indices.append(base_idx + 0); em_sb.indices.append(base_idx + 1); em_sb.indices.append(base_idx + 2)
						em_sb.indices.append(base_idx + 0); em_sb.indices.append(base_idx + 2); em_sb.indices.append(base_idx + 3)
					elif is_op:
						var base_idx: int = op_sb.verts.size()
						op_sb.verts.append(qv0); op_sb.verts.append(qv1); op_sb.verts.append(qv2); op_sb.verts.append(qv3)
						op_sb.normals.append(f_normal); op_sb.normals.append(f_normal); op_sb.normals.append(f_normal); op_sb.normals.append(f_normal)
						op_sb.uvs.append(Vector2(u0, v0_uv)); op_sb.uvs.append(Vector2(u1, v0_uv))
						op_sb.uvs.append(Vector2(u1, v1_uv)); op_sb.uvs.append(Vector2(u0, v1_uv))
						op_sb.colors.append(Color(c0, c0, c0, 1.0)); op_sb.colors.append(Color(c1, c1, c1, 1.0))
						op_sb.colors.append(Color(c2, c2, c2, 1.0)); op_sb.colors.append(Color(c3, c3, c3, 1.0))
						if flip_diag:
							op_sb.indices.append(base_idx + 1); op_sb.indices.append(base_idx + 2); op_sb.indices.append(base_idx + 3)
							op_sb.indices.append(base_idx + 1); op_sb.indices.append(base_idx + 3); op_sb.indices.append(base_idx + 0)
						else:
							op_sb.indices.append(base_idx + 0); op_sb.indices.append(base_idx + 1); op_sb.indices.append(base_idx + 2)
							op_sb.indices.append(base_idx + 0); op_sb.indices.append(base_idx + 2); op_sb.indices.append(base_idx + 3)
					elif is_cutout:
						var base_idx: int = cu_sb.verts.size()
						cu_sb.verts.append(qv0); cu_sb.verts.append(qv1); cu_sb.verts.append(qv2); cu_sb.verts.append(qv3)
						cu_sb.normals.append(f_normal); cu_sb.normals.append(f_normal); cu_sb.normals.append(f_normal); cu_sb.normals.append(f_normal)
						cu_sb.uvs.append(Vector2(u0, v0_uv)); cu_sb.uvs.append(Vector2(u1, v0_uv))
						cu_sb.uvs.append(Vector2(u1, v1_uv)); cu_sb.uvs.append(Vector2(u0, v1_uv))
						cu_sb.colors.append(Color(c0, c0, c0, 1.0)); cu_sb.colors.append(Color(c1, c1, c1, 1.0))
						cu_sb.colors.append(Color(c2, c2, c2, 1.0)); cu_sb.colors.append(Color(c3, c3, c3, 1.0))
						if flip_diag:
							cu_sb.indices.append(base_idx + 1); cu_sb.indices.append(base_idx + 2); cu_sb.indices.append(base_idx + 3)
							cu_sb.indices.append(base_idx + 1); cu_sb.indices.append(base_idx + 3); cu_sb.indices.append(base_idx + 0)
						else:
							cu_sb.indices.append(base_idx + 0); cu_sb.indices.append(base_idx + 1); cu_sb.indices.append(base_idx + 2)
							cu_sb.indices.append(base_idx + 0); cu_sb.indices.append(base_idx + 2); cu_sb.indices.append(base_idx + 3)
					elif is_translucent:
						var base_idx: int = tr_sb.verts.size()
						tr_sb.verts.append(qv0); tr_sb.verts.append(qv1); tr_sb.verts.append(qv2); tr_sb.verts.append(qv3)
						tr_sb.normals.append(f_normal); tr_sb.normals.append(f_normal); tr_sb.normals.append(f_normal); tr_sb.normals.append(f_normal)
						tr_sb.uvs.append(Vector2(u0, v0_uv)); tr_sb.uvs.append(Vector2(u1, v0_uv))
						tr_sb.uvs.append(Vector2(u1, v1_uv)); tr_sb.uvs.append(Vector2(u0, v1_uv))
						tr_sb.colors.append(Color(c0, c0, c0, 1.0)); tr_sb.colors.append(Color(c1, c1, c1, 1.0))
						tr_sb.colors.append(Color(c2, c2, c2, 1.0)); tr_sb.colors.append(Color(c3, c3, c3, 1.0))
						tr_sb.indices.append(base_idx + 0); tr_sb.indices.append(base_idx + 1); tr_sb.indices.append(base_idx + 2)
						tr_sb.indices.append(base_idx + 0); tr_sb.indices.append(base_idx + 2); tr_sb.indices.append(base_idx + 3)

					if emit_collision:
						col_buf.faces.append(qv0); col_buf.faces.append(qv1); col_buf.faces.append(qv2)
						col_buf.faces.append(qv0); col_buf.faces.append(qv2); col_buf.faces.append(qv3)

	return {
		"opaque": op_sb.to_dict(),
		"cutout": cu_sb.to_dict(),
		"translucent": tr_sb.to_dict(),
		"emissive": em_sb.to_dict(),
		"emissive_cutout": ec_sb.to_dict(),
		"collision_faces": col_buf.faces,
	}
