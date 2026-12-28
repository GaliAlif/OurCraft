extends RefCounted

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Assets := preload("res://scripts/core/item_asset_registry.gd")
const _Builder := preload("res://scripts/core/item_mesh_builder.gd")


static func _check_cw_winding(mesh: ArrayMesh) -> String:
	if mesh == null or mesh.get_surface_count() <= 0:
		return "Mesh has no surfaces"
	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	if verts.is_empty() or verts.size() % 3 != 0:
		return "Invalid vertex count %d" % verts.size()
	for i in range(0, verts.size(), 3):
		var v0: Vector3 = verts[i]
		var v1: Vector3 = verts[i + 1]
		var v2: Vector3 = verts[i + 2]
		var n: Vector3 = norms[i]
		# Godot 4 right-handed Y-up CW front face satisfies (v1-v0).cross(v2-v0).dot(n) < 0.
		var w: float = (v1 - v0).cross(v2 - v0).dot(n)
		if w >= -0.000001:
			return "Triangle %d has wrong winding (dot=%.6f, normal=%s)" % [int(i / 3), w, str(n)]
	return "OK"


func test_block_mesh_has_6_faces_and_valid_cw_winding() -> String:
	var mesh: ArrayMesh = _Builder.build_block_mesh(_Blocks.RUMPUT, 0.34)
	if mesh == null or mesh.get_surface_count() != 1:
		return "Expected 1 surface for RUMPUT mini-block"
	var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	if verts.size() != 36:
		return "Expected 36 vertices (6 faces * 6 verts), got %d" % verts.size()
	return _check_cw_winding(mesh)


func test_extruded_sprite_mesh_culls_interior_sides_and_valid_cw_winding() -> String:
	# 2x1 opaque test sprite -> 2 front + 2 back + 6 outer rim = 10 quads = 60 vertices
	var img := Image.create(2, 1, false, Image.FORMAT_RGBA8)
	img.set_pixel(0, 0, Color(1, 0, 0, 1))
	img.set_pixel(1, 0, Color(0, 1, 0, 1))
	var test_mesh: ArrayMesh = _Builder.build_extruded_sprite_mesh(img, 0.4, 0.04)
	var verts: PackedVector3Array = test_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	if verts.size() != 60:
		return "Expected 60 vertices (interior edge culled), got %d" % verts.size()
	var w_res: String = _check_cw_winding(test_mesh)
	if w_res != "OK":
		return "2x1 extruded mesh winding failed: %s" % w_res

	var pick_img: Image = _Assets.get_sprite_image(_Items.BELIUNG_PUSAKA)
	var pick_mesh: ArrayMesh = _Builder.build_extruded_sprite_mesh(pick_img)
	var pw_res: String = _check_cw_winding(pick_mesh)
	if pw_res != "OK":
		return "BELIUNG_PUSAKA extruded mesh failed: %s" % pw_res
	return "OK"


func test_bare_arm_mesh_valid() -> String:
	var arm: ArrayMesh = _Builder.build_bare_arm_mesh()
	if arm == null or arm.get_surface_count() != 1:
		return "Bare arm mesh missing surface"
	var arrays: Array = arm.surface_get_arrays(0)
	var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	if cols.size() != arrays[Mesh.ARRAY_VERTEX].size():
		return "Bare arm mesh must include vertex colors"
	return _check_cw_winding(arm)


func test_nasi_panggang_steam_does_not_extrude_floating_cubes() -> String:
	var img: Image = _Assets.get_sprite_image(_Blocks.NASI_PANGGANG)
	if img == null:
		return "Missing NASI_PANGGANG image"
	# Top rows y=0..4 contain only translucent steam wisps; none should pass alpha >= 0.5
	for y in range(5):
		for x in range(16):
			if img.get_pixel(x, y).a >= 0.5:
				return "Steam pixel (%d,%d) has alpha %.2f >= 0.5 and would extrude as floating cube" % [x, y, img.get_pixel(x, y).a]
	return "OK"
