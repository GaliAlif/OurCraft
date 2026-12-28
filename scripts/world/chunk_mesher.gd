class_name ChunkMesher
extends RefCounted

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")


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

	var t1 := Vector3i.ZERO
	var t2 := Vector3i.ZERO
	if dir.y != 0:
		t1 = Vector3i(1 if corner.x > 0.5 else -1, 0, 0)
		t2 = Vector3i(0, 0, 1 if corner.z > 0.5 else -1)
	elif dir.x != 0:
		t1 = Vector3i(0, 1 if corner.y > 0.5 else -1, 0)
		t2 = Vector3i(0, 0, 1 if corner.z > 0.5 else -1)
	else:
		t1 = Vector3i(1 if corner.x > 0.5 else -1, 0, 0)
		t2 = Vector3i(0, 1 if corner.y > 0.5 else -1, 0)

	var s1: int = 1 if _Blocks.is_opaque(_sample_block(
		blocks, nx + t1.x, ny + t1.y, nz + t1.z, slice_nx, slice_px, slice_nz, slice_pz, false
	)) else 0
	var s2: int = 1 if _Blocks.is_opaque(_sample_block(
		blocks, nx + t2.x, ny + t2.y, nz + t2.z, slice_nx, slice_px, slice_nz, slice_pz, false
	)) else 0
	if s1 == 1 and s2 == 1:
		return 0
	var c: int = 1 if _Blocks.is_opaque(_sample_block(
		blocks, nx + t1.x + t2.x, ny + t1.y + t2.y, nz + t1.z + t2.z, slice_nx, slice_px, slice_nz, slice_pz, false
	)) else 0
	return 3 - (s1 + s2 + c)


static func build_mesh_data(chunk: RefCounted, neighbor_slices: Dictionary = {}) -> Dictionary:
	var opaque := _make_empty_surface()
	var cutout := _make_empty_surface()
	var translucent := _make_empty_surface()
	var collision_faces := PackedVector3Array()

	if chunk == null or chunk.max_non_air_y < 0:
		return {
			"opaque": opaque,
			"cutout": cutout,
			"translucent": translucent,
			"collision_faces": collision_faces,
		}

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
	# 6 faces * 4 CW corners viewed from outside (TL, TR, BR, BL)
	var face_verts := PackedVector3Array([
		Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 1, 1), Vector3(0, 1, 1), # +Y
		Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, 0), # -Y
		Vector3(0, 1, 1), Vector3(1, 1, 1), Vector3(1, 0, 1), Vector3(0, 0, 1), # +Z
		Vector3(1, 1, 0), Vector3(0, 1, 0), Vector3(0, 0, 0), Vector3(1, 0, 0), # -Z
		Vector3(1, 1, 1), Vector3(1, 1, 0), Vector3(1, 0, 0), Vector3(1, 0, 1), # +X
		Vector3(0, 1, 0), Vector3(0, 1, 1), Vector3(0, 0, 1), Vector3(0, 0, 0), # -X
	])

	var op_verts: PackedVector3Array = opaque.verts
	var op_normals: PackedVector3Array = opaque.normals
	var op_uvs: PackedVector2Array = opaque.uvs
	var op_colors: PackedColorArray = opaque.colors
	var op_indices: PackedInt32Array = opaque.indices

	var cu_verts: PackedVector3Array = cutout.verts
	var cu_normals: PackedVector3Array = cutout.normals
	var cu_uvs: PackedVector2Array = cutout.uvs
	var cu_colors: PackedColorArray = cutout.colors
	var cu_indices: PackedInt32Array = cutout.indices

	var tr_verts: PackedVector3Array = translucent.verts
	var tr_normals: PackedVector3Array = translucent.normals
	var tr_uvs: PackedVector2Array = translucent.uvs
	var tr_colors: PackedColorArray = translucent.colors
	var tr_indices: PackedInt32Array = translucent.indices

	for ly in range(max_y + 1):
		var y_base: int = ly * _Math.CHUNK_AREA
		for lz in range(_Math.CHUNK_D):
			var z_base: int = y_base + lz * _Math.CHUNK_W
			for lx in range(_Math.CHUNK_W):
				var bid: int = blocks[z_base + lx]
				if bid == _Blocks.UDARA:
					continue

				var is_op: bool = _Blocks.is_opaque(bid)
				var is_cutout: bool = bid == _Blocks.DAUN_TROPIS
				var is_water: bool = bid == _Blocks.AIR
				var emit_collision: bool = _Blocks.is_solid(bid) and not is_cutout
				var lower_top: bool = is_water and _sample_block(
					blocks, lx, ly + 1, lz, slice_nx, slice_px, slice_nz, slice_pz, false
				) == _Blocks.UDARA

				var origin := Vector3(float(lx), float(ly), float(lz))

				for fi in range(6):
					var dir: Vector3i = face_dirs[fi]
					var nb: int = _sample_block(
						blocks, lx + dir.x, ly + dir.y, lz + dir.z, slice_nx, slice_px, slice_nz, slice_pz, true
					)
					if is_op:
						if _Blocks.is_opaque(nb):
							continue
					else:
						if nb == bid or _Blocks.is_opaque(nb):
							continue

					var tile_id: int = _Blocks.get_face_tile(bid, dir)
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
						if fv0.y > 0.5: qv0.y -= 0.125
						if fv1.y > 0.5: qv1.y -= 0.125
						if fv2.y > 0.5: qv2.y -= 0.125
						if fv3.y > 0.5: qv3.y -= 0.125

					var ao0: int = 3
					var ao1: int = 3
					var ao2: int = 3
					var ao3: int = 3
					if is_op or is_cutout:
						ao0 = _corner_ao(blocks, lx, ly, lz, dir, fv0, slice_nx, slice_px, slice_nz, slice_pz)
						ao1 = _corner_ao(blocks, lx, ly, lz, dir, fv1, slice_nx, slice_px, slice_nz, slice_pz)
						ao2 = _corner_ao(blocks, lx, ly, lz, dir, fv2, slice_nx, slice_px, slice_nz, slice_pz)
						ao3 = _corner_ao(blocks, lx, ly, lz, dir, fv3, slice_nx, slice_px, slice_nz, slice_pz)

					var c0: float = _ao_value(ao0) * shade
					var c1: float = _ao_value(ao1) * shade
					var c2: float = _ao_value(ao2) * shade
					var c3: float = _ao_value(ao3) * shade

					var flip_diag: bool = (ao0 + ao2) <= (ao1 + ao3)

					if is_op:
						var base_idx: int = op_verts.size()
						op_verts.append(qv0)
						op_verts.append(qv1)
						op_verts.append(qv2)
						op_verts.append(qv3)
						op_normals.append(f_normal)
						op_normals.append(f_normal)
						op_normals.append(f_normal)
						op_normals.append(f_normal)
						op_uvs.append(Vector2(u0, v0_uv))
						op_uvs.append(Vector2(u1, v0_uv))
						op_uvs.append(Vector2(u1, v1_uv))
						op_uvs.append(Vector2(u0, v1_uv))
						op_colors.append(Color(c0, c0, c0, 1.0))
						op_colors.append(Color(c1, c1, c1, 1.0))
						op_colors.append(Color(c2, c2, c2, 1.0))
						op_colors.append(Color(c3, c3, c3, 1.0))
						if flip_diag:
							op_indices.append(base_idx + 1)
							op_indices.append(base_idx + 2)
							op_indices.append(base_idx + 3)
							op_indices.append(base_idx + 1)
							op_indices.append(base_idx + 3)
							op_indices.append(base_idx + 0)
						else:
							op_indices.append(base_idx + 0)
							op_indices.append(base_idx + 1)
							op_indices.append(base_idx + 2)
							op_indices.append(base_idx + 0)
							op_indices.append(base_idx + 2)
							op_indices.append(base_idx + 3)
					elif is_cutout:
						var base_idx: int = cu_verts.size()
						cu_verts.append(qv0)
						cu_verts.append(qv1)
						cu_verts.append(qv2)
						cu_verts.append(qv3)
						cu_normals.append(f_normal)
						cu_normals.append(f_normal)
						cu_normals.append(f_normal)
						cu_normals.append(f_normal)
						cu_uvs.append(Vector2(u0, v0_uv))
						cu_uvs.append(Vector2(u1, v0_uv))
						cu_uvs.append(Vector2(u1, v1_uv))
						cu_uvs.append(Vector2(u0, v1_uv))
						cu_colors.append(Color(c0, c0, c0, 1.0))
						cu_colors.append(Color(c1, c1, c1, 1.0))
						cu_colors.append(Color(c2, c2, c2, 1.0))
						cu_colors.append(Color(c3, c3, c3, 1.0))
						if flip_diag:
							cu_indices.append(base_idx + 1)
							cu_indices.append(base_idx + 2)
							cu_indices.append(base_idx + 3)
							cu_indices.append(base_idx + 1)
							cu_indices.append(base_idx + 3)
							cu_indices.append(base_idx + 0)
						else:
							cu_indices.append(base_idx + 0)
							cu_indices.append(base_idx + 1)
							cu_indices.append(base_idx + 2)
							cu_indices.append(base_idx + 0)
							cu_indices.append(base_idx + 2)
							cu_indices.append(base_idx + 3)
					else:
						var base_idx: int = tr_verts.size()
						tr_verts.append(qv0)
						tr_verts.append(qv1)
						tr_verts.append(qv2)
						tr_verts.append(qv3)
						tr_normals.append(f_normal)
						tr_normals.append(f_normal)
						tr_normals.append(f_normal)
						tr_normals.append(f_normal)
						tr_uvs.append(Vector2(u0, v0_uv))
						tr_uvs.append(Vector2(u1, v0_uv))
						tr_uvs.append(Vector2(u1, v1_uv))
						tr_uvs.append(Vector2(u0, v1_uv))
						tr_colors.append(Color(c0, c0, c0, 1.0))
						tr_colors.append(Color(c1, c1, c1, 1.0))
						tr_colors.append(Color(c2, c2, c2, 1.0))
						tr_colors.append(Color(c3, c3, c3, 1.0))
						tr_indices.append(base_idx + 0)
						tr_indices.append(base_idx + 1)
						tr_indices.append(base_idx + 2)
						tr_indices.append(base_idx + 0)
						tr_indices.append(base_idx + 2)
						tr_indices.append(base_idx + 3)

					if emit_collision:
						collision_faces.append(qv0)
						collision_faces.append(qv1)
						collision_faces.append(qv2)
						collision_faces.append(qv0)
						collision_faces.append(qv2)
						collision_faces.append(qv3)

	opaque.verts = op_verts
	opaque.normals = op_normals
	opaque.uvs = op_uvs
	opaque.colors = op_colors
	opaque.indices = op_indices

	cutout.verts = cu_verts
	cutout.normals = cu_normals
	cutout.uvs = cu_uvs
	cutout.colors = cu_colors
	cutout.indices = cu_indices

	translucent.verts = tr_verts
	translucent.normals = tr_normals
	translucent.uvs = tr_uvs
	translucent.colors = tr_colors
	translucent.indices = tr_indices

	return {
		"opaque": opaque,
		"cutout": cutout,
		"translucent": translucent,
		"collision_faces": collision_faces,
	}
