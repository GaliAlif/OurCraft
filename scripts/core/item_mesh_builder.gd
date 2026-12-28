class_name ItemMeshBuilder
extends RefCounted

const _Blocks := preload("res://scripts/core/block_registry.gd")


static func _push_quad_cw(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	cols: PackedColorArray,
	v0: Vector3,
	v1: Vector3,
	v2: Vector3,
	v3: Vector3,
	n: Vector3,
	u0: Vector2,
	u1: Vector2,
	u2: Vector2,
	u3: Vector2,
	col: Color
) -> void:
	# Ensure right-handed Godot 4 CW front-face winding: (v1 - v0).cross(v2 - v0).dot(n) < 0
	if (v1 - v0).cross(v2 - v0).dot(n) > 0.0:
		var tv := v1; v1 = v3; v3 = tv
		var tu := u1; u1 = u3; u3 = tu

	verts.append(v0); verts.append(v1); verts.append(v2)
	verts.append(v0); verts.append(v2); verts.append(v3)
	for _i in range(6):
		norms.append(n)
		cols.append(col)
	uvs.append(u0); uvs.append(u1); uvs.append(u2)
	uvs.append(u0); uvs.append(u2); uvs.append(u3)


static func _finalize_mesh(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	cols: PackedColorArray
) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if verts.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func build_block_mesh(block_id: int, size: float = 0.34) -> ArrayMesh:
	var h: float = size * 0.5
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()

	# 6 faces: [dir, v0, v1, v2, v3, shade] (v0=BL, v1=TL, v2=TR, v3=BR facing outward)
	var faces: Array = [
		[Vector3i.UP, Vector3(-h, h, h), Vector3(-h, h, -h), Vector3(h, h, -h), Vector3(h, h, h), 1.0],
		[Vector3i.DOWN, Vector3(-h, -h, -h), Vector3(-h, -h, h), Vector3(h, -h, h), Vector3(h, -h, -h), 0.72],
		[Vector3i.FORWARD, Vector3(h, -h, -h), Vector3(h, h, -h), Vector3(-h, h, -h), Vector3(-h, -h, -h), 0.86],
		[Vector3i.BACK, Vector3(-h, -h, h), Vector3(-h, h, h), Vector3(h, h, h), Vector3(h, -h, h), 0.90],
		[Vector3i.RIGHT, Vector3(h, -h, h), Vector3(h, h, h), Vector3(h, h, -h), Vector3(h, -h, -h), 0.94],
		[Vector3i.LEFT, Vector3(-h, -h, -h), Vector3(-h, h, -h), Vector3(-h, h, h), Vector3(-h, -h, h), 0.82],
	]

	for f in faces:
		var dir: Vector3i = f[0]
		var tile: int = _Blocks.get_face_tile(block_id, dir)
		var rect: Rect2 = _Blocks.tile_uv_rect(tile)
		var u0 := Vector2(rect.position.x, rect.end.y)
		var u1 := Vector2(rect.position.x, rect.position.y)
		var u2 := Vector2(rect.end.x, rect.position.y)
		var u3 := Vector2(rect.end.x, rect.end.y)
		var sh: float = float(f[5])
		var col := Color(sh, sh, sh, 1.0)
		_push_quad_cw(verts, norms, uvs, cols, f[1], f[2], f[3], f[4], Vector3(dir), u0, u1, u2, u3, col)

	return _finalize_mesh(verts, norms, uvs, cols)


static func _is_opaque_pixel(img: Image, x: int, y: int, w: int, h: int) -> bool:
	if x < 0 or y < 0 or x >= w or y >= h:
		return false
	return img.get_pixel(x, y).a >= 0.5


static func build_extruded_sprite_mesh(img: Image, size: float = 0.48, thickness: float = 0.032) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	if img == null:
		return ArrayMesh.new()

	var w: int = img.get_width()
	var h: int = img.get_height()
	if w <= 0 or h <= 0:
		return ArrayMesh.new()

	var px_w: float = size / float(w)
	var px_h: float = size / float(h)
	var half_w: float = size * 0.5
	var half_h: float = size * 0.5
	var hz: float = thickness * 0.5

	for py in range(h):
		for px in range(w):
			if not _is_opaque_pixel(img, px, py, w, h):
				continue
			var pcol: Color = img.get_pixel(px, py)
			pcol.a = 1.0

			# Image y=0 is top -> +Y in 3D space.
			var x0: float = -half_w + float(px) * px_w
			var x1: float = x0 + px_w
			var y1: float = half_h - float(py) * px_h
			var y0: float = y1 - px_h

			var u_c := Vector2((float(px) + 0.5) / float(w), (float(py) + 0.5) / float(h))
			var col_front := pcol
			var col_back := Color(pcol.r * 0.88, pcol.g * 0.88, pcol.b * 0.88, 1.0)
			var col_side_x := Color(pcol.r * 0.78, pcol.g * 0.78, pcol.b * 0.78, 1.0)
			var col_side_top := Color(minf(1.0, pcol.r * 1.04), minf(1.0, pcol.g * 1.04), minf(1.0, pcol.b * 1.04), 1.0)
			var col_side_bot := Color(pcol.r * 0.68, pcol.g * 0.68, pcol.b * 0.68, 1.0)

			# Front (+Z) and Back (-Z)
			_push_quad_cw(
				verts, norms, uvs, cols,
				Vector3(x0, y0, hz), Vector3(x0, y1, hz), Vector3(x1, y1, hz), Vector3(x1, y0, hz),
				Vector3(0, 0, 1), u_c, u_c, u_c, u_c, col_front
			)
			_push_quad_cw(
				verts, norms, uvs, cols,
				Vector3(x1, y0, -hz), Vector3(x1, y1, -hz), Vector3(x0, y1, -hz), Vector3(x0, y0, -hz),
				Vector3(0, 0, -1), u_c, u_c, u_c, u_c, col_back
			)

			# Exterior rim faces only (face-culled against adjacent opaque pixels)
			if not _is_opaque_pixel(img, px - 1, py, w, h):
				_push_quad_cw(
					verts, norms, uvs, cols,
					Vector3(x0, y0, -hz), Vector3(x0, y1, -hz), Vector3(x0, y1, hz), Vector3(x0, y0, hz),
					Vector3(-1, 0, 0), u_c, u_c, u_c, u_c, col_side_x
				)
			if not _is_opaque_pixel(img, px + 1, py, w, h):
				_push_quad_cw(
					verts, norms, uvs, cols,
					Vector3(x1, y0, hz), Vector3(x1, y1, hz), Vector3(x1, y1, -hz), Vector3(x1, y0, -hz),
					Vector3(1, 0, 0), u_c, u_c, u_c, u_c, col_side_x
				)
			if not _is_opaque_pixel(img, px, py - 1, w, h):
				_push_quad_cw(
					verts, norms, uvs, cols,
					Vector3(x0, y1, hz), Vector3(x0, y1, -hz), Vector3(x1, y1, -hz), Vector3(x1, y1, hz),
					Vector3(0, 1, 0), u_c, u_c, u_c, u_c, col_side_top
				)
			if not _is_opaque_pixel(img, px, py + 1, w, h):
				_push_quad_cw(
					verts, norms, uvs, cols,
					Vector3(x0, y0, -hz), Vector3(x0, y0, hz), Vector3(x1, y0, hz), Vector3(x1, y0, -hz),
					Vector3(0, -1, 0), u_c, u_c, u_c, u_c, col_side_bot
				)

	return _finalize_mesh(verts, norms, uvs, cols)


static func _append_colored_box(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	cols: PackedColorArray,
	bmin: Vector3,
	bmax: Vector3,
	base_col: Color
) -> void:
	var z := Vector2.ZERO
	var faces: Array = [
		[Vector3.UP, Vector3(bmin.x, bmax.y, bmax.z), Vector3(bmin.x, bmax.y, bmin.z), Vector3(bmax.x, bmax.y, bmin.z), Vector3(bmax.x, bmax.y, bmax.z), 1.0],
		[Vector3.DOWN, Vector3(bmin.x, bmin.y, bmin.z), Vector3(bmin.x, bmin.y, bmax.z), Vector3(bmax.x, bmin.y, bmax.z), Vector3(bmax.x, bmin.y, bmin.z), 0.72],
		[Vector3.FORWARD, Vector3(bmax.x, bmin.y, bmin.z), Vector3(bmax.x, bmax.y, bmin.z), Vector3(bmin.x, bmax.y, bmin.z), Vector3(bmin.x, bmin.y, bmin.z), 0.88],
		[Vector3.BACK, Vector3(bmin.x, bmin.y, bmax.z), Vector3(bmin.x, bmax.y, bmax.z), Vector3(bmax.x, bmax.y, bmax.z), Vector3(bmax.x, bmin.y, bmax.z), 0.92],
		[Vector3.RIGHT, Vector3(bmax.x, bmin.y, bmax.z), Vector3(bmax.x, bmax.y, bmax.z), Vector3(bmax.x, bmax.y, bmin.z), Vector3(bmax.x, bmin.y, bmin.z), 0.96],
		[Vector3.LEFT, Vector3(bmin.x, bmin.y, bmin.z), Vector3(bmin.x, bmax.y, bmin.z), Vector3(bmin.x, bmax.y, bmax.z), Vector3(bmin.x, bmin.y, bmax.z), 0.84],
	]
	for f in faces:
		var s: float = float(f[5])
		var c := Color(base_col.r * s, base_col.g * s, base_col.b * s, 1.0)
		_push_quad_cw(verts, norms, uvs, cols, f[1], f[2], f[3], f[4], f[0], z, z, z, z, c)


static func build_bare_arm_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()

	# Warm Nusantara skin tone forearm extending forward (-Z) and woven tenun cuff at wrist/back (+Z).
	var skin := Color(0.76, 0.54, 0.38, 1.0)
	var cuff := Color(0.56, 0.24, 0.20, 1.0)
	var gold_trim := Color(0.86, 0.68, 0.28, 1.0)
	_append_colored_box(verts, norms, uvs, cols, Vector3(-0.065, -0.065, -0.22), Vector3(0.065, 0.065, 0.06), skin)
	_append_colored_box(verts, norms, uvs, cols, Vector3(-0.072, -0.072, 0.06), Vector3(0.072, 0.072, 0.095), gold_trim)
	_append_colored_box(verts, norms, uvs, cols, Vector3(-0.074, -0.074, 0.095), Vector3(0.074, 0.074, 0.22), cuff)
	return _finalize_mesh(verts, norms, uvs, cols)
