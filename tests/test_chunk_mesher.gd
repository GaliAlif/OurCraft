extends RefCounted

const BlockRegistryScript := preload("res://scripts/core/block_registry.gd")
const ChunkDataScript := preload("res://scripts/world/chunk_data.gd")
const ChunkMesherScript := preload("res://scripts/world/chunk_mesher.gd")


func test_empty_chunk_no_geometry() -> String:
	var c = ChunkDataScript.new(Vector2i.ZERO)
	var mesh: Dictionary = ChunkMesherScript.build_mesh_data(c, {})
	if mesh.opaque.verts.size() != 0:
		return "expected 0 opaque verts"
	if mesh.translucent.verts.size() != 0:
		return "expected 0 translucent verts"
	if mesh.collision_faces.size() != 0:
		return "expected 0 collision faces"
	return "OK"


func test_single_block_emits_6_faces() -> String:
	var c = ChunkDataScript.new(Vector2i.ZERO)
	c.set_block(5, 10, 5, BlockRegistryScript.BATU)
	var mesh: Dictionary = ChunkMesherScript.build_mesh_data(c, {})
	if mesh.opaque.verts.size() != 24:
		return "expected 24 verts, got %d" % mesh.opaque.verts.size()
	if mesh.opaque.indices.size() != 36:
		return "expected 36 indices, got %d" % mesh.opaque.indices.size()
	if mesh.collision_faces.size() != 36:
		return "expected 36 collision verts, got %d" % mesh.collision_faces.size()
	return "OK"


func test_adjacent_blocks_cull_shared_face() -> String:
	var c = ChunkDataScript.new(Vector2i.ZERO)
	c.set_block(5, 10, 5, BlockRegistryScript.BATU)
	c.set_block(6, 10, 5, BlockRegistryScript.BATU)
	var mesh: Dictionary = ChunkMesherScript.build_mesh_data(c, {})
	if mesh.opaque.verts.size() != 40:
		return "expected 40 verts (10 faces), got %d" % mesh.opaque.verts.size()
	if mesh.opaque.indices.size() != 60:
		return "expected 60 indices, got %d" % mesh.opaque.indices.size()
	return "OK"


func test_border_block_uses_neighbor_slice() -> String:
	var c = ChunkDataScript.new(Vector2i.ZERO)
	c.set_block(15, 10, 5, BlockRegistryScript.BATU)

	var empty_neighbor = ChunkDataScript.new(Vector2i(1, 0))
	var mesh_open: Dictionary = ChunkMesherScript.build_mesh_data(
		c, {Vector2i(1, 0): empty_neighbor.extract_edge_slice(Vector2i(-1, 0))}
	)
	if mesh_open.opaque.verts.size() != 24:
		return "expected 24 verts with empty +X slice, got %d" % mesh_open.opaque.verts.size()

	var solid_neighbor = ChunkDataScript.new(Vector2i(1, 0))
	solid_neighbor.set_block(0, 10, 5, BlockRegistryScript.BATU)
	var mesh_closed: Dictionary = ChunkMesherScript.build_mesh_data(
		c, {Vector2i(1, 0): solid_neighbor.extract_edge_slice(Vector2i(-1, 0))}
	)
	if mesh_closed.opaque.verts.size() != 20:
		return "expected 20 verts with solid +X slice, got %d" % mesh_closed.opaque.verts.size()
	return "OK"


func test_missing_neighbor_slice_skips_horizon_wall() -> String:
	var c = ChunkDataScript.new(Vector2i.ZERO)
	c.set_block(15, 10, 5, BlockRegistryScript.BATU)
	var mesh: Dictionary = ChunkMesherScript.build_mesh_data(c, {})
	if mesh.opaque.verts.size() != 20:
		return "expected 20 verts (missing +X treated opaque), got %d" % mesh.opaque.verts.size()
	return "OK"


func test_vertex_ao_darkens_occluded_corner() -> String:
	var c = ChunkDataScript.new(Vector2i.ZERO)
	c.set_block(5, 10, 5, BlockRegistryScript.BATU)
	c.set_block(6, 11, 5, BlockRegistryScript.BATU)
	var mesh: Dictionary = ChunkMesherScript.build_mesh_data(c, {})
	var verts: PackedVector3Array = mesh.opaque.verts
	var normals: PackedVector3Array = mesh.opaque.normals
	var colors: PackedColorArray = mesh.opaque.colors

	var min_near_wall: float = 2.0
	var max_far_wall: float = 0.0
	for i in range(verts.size()):
		if normals[i] == Vector3.UP and is_equal_approx(verts[i].y, 11.0) and verts[i].x <= 6.01 and verts[i].x >= 4.99:
			if is_equal_approx(verts[i].x, 6.0):
				min_near_wall = minf(min_near_wall, colors[i].r)
			elif is_equal_approx(verts[i].x, 5.0):
				max_far_wall = maxf(max_far_wall, colors[i].r)

	if min_near_wall >= 0.99:
		return "expected occluded corner near wall to darken (< 0.99), got %f" % min_near_wall
	if max_far_wall < 0.99:
		return "expected unoccluded corner to be bright (~1.0), got %f" % max_far_wall
	return "OK"


func test_ao_diagonal_flip() -> String:
	# Case A: occlude corner 0 & 2 -> ao0+ao2 < ao1+ao3 (flipped diagonal)
	var c_a = ChunkDataScript.new(Vector2i.ZERO)
	c_a.set_block(5, 10, 5, BlockRegistryScript.BATU)
	c_a.set_block(4, 11, 4, BlockRegistryScript.BATU)
	var mesh_a: Dictionary = ChunkMesherScript.build_mesh_data(c_a, {})

	# Case B: occlude corner 1 -> ao0+ao2 > ao1+ao3 (default diagonal)
	var c_b = ChunkDataScript.new(Vector2i.ZERO)
	c_b.set_block(5, 10, 5, BlockRegistryScript.BATU)
	c_b.set_block(6, 11, 4, BlockRegistryScript.BATU)
	var mesh_b: Dictionary = ChunkMesherScript.build_mesh_data(c_b, {})

	var diag_a := _extract_top_face_local_indices(mesh_a.opaque, Vector3(5, 11, 5))
	var diag_b := _extract_top_face_local_indices(mesh_b.opaque, Vector3(5, 11, 5))
	if diag_a.is_empty() or diag_b.is_empty():
		return "could not locate top face on (5,10,5)"
	if diag_a == diag_b:
		return "expected quad diagonal to flip between opposite corner AO cases: %s" % [diag_a]
	return "OK"


func _extract_top_face_local_indices(surf: Dictionary, min_corner: Vector3) -> Array[int]:
	var verts: PackedVector3Array = surf.verts
	var normals: PackedVector3Array = surf.normals
	var indices: PackedInt32Array = surf.indices
	for q in range(0, indices.size(), 6):
		var i0: int = indices[q]
		if normals[i0] != Vector3.UP:
			continue
		var base_v: int = int(i0 / 4) * 4
		var center := (verts[base_v] + verts[base_v + 1] + verts[base_v + 2] + verts[base_v + 3]) * 0.25
		if center.distance_to(min_corner + Vector3(0.5, 0.0, 0.5)) < 0.05:
			var out: Array[int] = []
			for k in range(6):
				out.append(indices[q + k] - base_v)
			return out
	return []


func test_water_goes_to_translucent_no_collision() -> String:
	var c = ChunkDataScript.new(Vector2i.ZERO)
	c.set_block(5, 10, 5, BlockRegistryScript.AIR)
	var mesh: Dictionary = ChunkMesherScript.build_mesh_data(c, {})
	if mesh.opaque.verts.size() != 0:
		return "water must not emit opaque verts"
	if mesh.translucent.verts.size() != 24:
		return "expected 24 translucent verts for isolated water, got %d" % mesh.translucent.verts.size()
	if mesh.collision_faces.size() != 0:
		return "water must emit 0 collision faces"
	var max_y: float = -1.0
	for v in mesh.translucent.verts:
		max_y = maxf(max_y, v.y)
	if not is_equal_approx(max_y, 10.875):
		return "expected lowered water top at 10.875, got %f" % max_y
	return "OK"


func test_leaves_emit_to_cutout_surface_not_translucent() -> String:
	var c = ChunkDataScript.new(Vector2i.ZERO)
	c.set_block(5, 10, 5, BlockRegistryScript.DAUN_TROPIS)
	var mesh: Dictionary = ChunkMesherScript.build_mesh_data(c, {})
	if not mesh.has("cutout"):
		return "mesh data must separate cutout surface for leaves"
	if mesh.cutout.verts.size() != 24:
		return "expected 24 cutout verts for isolated leaf block, got %d" % mesh.cutout.verts.size()
	if mesh.translucent.verts.size() != 0:
		return "leaves must not be placed in translucent water surface"
	return "OK"


func test_face_winding_matches_normal() -> String:
	var c = ChunkDataScript.new(Vector2i.ZERO)
	c.set_block(5, 10, 5, BlockRegistryScript.BATU)
	var mesh: Dictionary = ChunkMesherScript.build_mesh_data(c, {})
	var verts: PackedVector3Array = mesh.opaque.verts
	var normals: PackedVector3Array = mesh.opaque.normals
	var indices: PackedInt32Array = mesh.opaque.indices
	for t in range(0, indices.size(), 3):
		var v0: Vector3 = verts[indices[t]]
		var v1: Vector3 = verts[indices[t + 1]]
		var v2: Vector3 = verts[indices[t + 2]]
		var n: Vector3 = normals[indices[t]]
		# Godot ArrayMesh uses CW front-face winding in right-handed Y-up space:
		# (v1 - v0).cross(v2 - v0) points opposite to outward normal.
		var d: float = (v1 - v0).cross(v2 - v0).dot(n)
		if d >= 0.0:
			return "triangle %d has reversed winding (dot=%f, normal=%s)" % [t / 3, d, n]
	return "OK"


func test_multithread_worker_pool_meshing() -> String:
	var WorldGenScript := preload("res://scripts/world/world_gen.gd")
	var gen = WorldGenScript.new(1337)
	var chunks: Array = []
	for cx in range(-2, 2):
		for cz in range(-2, 2):
			chunks.append(gen.generate_chunk(Vector2i(cx, cz)))

	var mtx := Mutex.new()
	var results: Array[Dictionary] = []
	var task_ids: Array[int] = []
	for c in chunks:
		var tid: int = WorkerThreadPool.add_task(func() -> void:
			var m: Dictionary = ChunkMesherScript.build_mesh_data(c, {})
			mtx.lock()
			results.append(m)
			mtx.unlock()
		)
		task_ids.append(tid)

	for tid in task_ids:
		WorkerThreadPool.wait_for_task_completion(tid)

	if results.size() != chunks.size():
		return "expected %d results, got %d" % [chunks.size(), results.size()]
	for i in range(results.size()):
		var m: Dictionary = results[i]
		if not m.has("opaque") or not m.has("collision_faces"):
			return "worker mesh %d returned invalid/aborted dict: %s" % [i, m.keys()]
		if m.opaque.verts.size() == 0:
			return "worker mesh %d produced 0 opaque verts on solid terrain" % i
	return "OK"


func test_cross_plant_targetable_without_collision() -> String:
	var VoxelMathScript := preload("res://scripts/core/voxel_math.gd")
	var c = ChunkDataScript.new(Vector2i.ZERO)
	c.set_block(5, 10, 5, BlockRegistryScript.BAMBU)
	var mesh: Dictionary = ChunkMesherScript.build_mesh_data(c, {})
	if mesh.cutout.verts.size() != 8 or mesh.cutout.indices.size() != 12:
		return "expected 8 verts / 12 indices X-cross for BAMBU, got %d / %d" % [mesh.cutout.verts.size(), mesh.cutout.indices.size()]
	if mesh.opaque.verts.size() != 0 or mesh.translucent.verts.size() != 0:
		return "BAMBU must only emit to cutout surface"
	if mesh.collision_faces.size() != 0:
		return "BAMBU must emit 0 collision faces"
	var getter := func(pos: Vector3i) -> int:
		return BlockRegistryScript.BAMBU if pos == Vector3i(5, 10, 5) else BlockRegistryScript.UDARA
	var hit: Dictionary = VoxelMathScript.raycast_dda(Vector3(2.5, 10.5, 5.5), Vector3(1, 0, 0), 6.0, getter)
	if not hit.get("hit", false) or hit.get("block") != Vector3i(5, 10, 5):
		return "raycast_dda must hit cross-plant BAMBU at (5,10,5), got %s" % [hit]
	return "OK"


func test_lava_emits_to_emissive_surface_no_collision() -> String:
	var c = ChunkDataScript.new(Vector2i.ZERO)
	c.set_block(5, 10, 5, BlockRegistryScript.LAVA)
	var mesh: Dictionary = ChunkMesherScript.build_mesh_data(c, {})
	if not mesh.has("emissive"):
		return "mesh data must include emissive surface for LAVA"
	if mesh.emissive.verts.size() != 24:
		return "expected 24 emissive verts for isolated LAVA, got %d" % mesh.emissive.verts.size()
	if mesh.opaque.verts.size() != 0 or mesh.translucent.verts.size() != 0 or mesh.cutout.verts.size() != 0:
		return "LAVA must only emit to emissive surface"
	if mesh.collision_faces.size() != 0:
		return "LAVA must emit 0 collision faces"
	var max_y: float = -1.0
	for v in mesh.emissive.verts:
		max_y = maxf(max_y, v.y)
	if not is_equal_approx(max_y, 10.875):
		return "expected lowered lava top at 10.875, got %f" % max_y
	return "OK"


func test_obor_bambu_emits_to_emissive_cutout_no_collision() -> String:
	var empty_c = ChunkDataScript.new(Vector2i.ZERO)
	var empty_mesh: Dictionary = ChunkMesherScript.build_mesh_data(empty_c, {})
	if not empty_mesh.has("emissive_cutout"):
		return "empty mesh data must include emissive_cutout key"

	var c = ChunkDataScript.new(Vector2i.ZERO)
	c.set_block(5, 10, 5, BlockRegistryScript.OBOR_BAMBU)
	var mesh: Dictionary = ChunkMesherScript.build_mesh_data(c, {})
	if not mesh.has("emissive_cutout"):
		return "mesh data must include emissive_cutout surface for OBOR_BAMBU"
	if mesh.emissive_cutout.verts.size() != 8 or mesh.emissive_cutout.indices.size() != 12:
		return "expected 8 verts / 12 indices for OBOR_BAMBU, got %d / %d" % [
			mesh.emissive_cutout.verts.size(), mesh.emissive_cutout.indices.size()
		]
	if mesh.opaque.verts.size() != 0 or mesh.cutout.verts.size() != 0 or mesh.translucent.verts.size() != 0 or mesh.emissive.verts.size() != 0:
		return "OBOR_BAMBU must only emit to emissive_cutout surface"
	if mesh.collision_faces.size() != 0:
		return "OBOR_BAMBU must emit 0 collision faces"
	var min_x: float = 999.0
	var max_x: float = -999.0
	var max_y: float = -999.0
	for v in mesh.emissive_cutout.verts:
		min_x = minf(min_x, v.x)
		max_x = maxf(max_x, v.x)
		max_y = maxf(max_y, v.y)
	if max_y >= 10.9 or max_y <= 10.5 or (max_x - min_x) >= 0.6:
		return "OBOR_BAMBU cross-quad size unexpected: width=%.2f max_y=%.2f" % [max_x - min_x, max_y]
	var expected_uv: Vector2 = BlockRegistryScript.tile_uv_rect(40).position
	if not mesh.emissive_cutout.uvs[0].is_equal_approx(expected_uv):
		return "OBOR_BAMBU UV mismatch: got %s expected %s" % [mesh.emissive_cutout.uvs[0], expected_uv]
	return "OK"


func test_kaca_emits_to_translucent_with_collision_and_culls_same_block() -> String:
	var c = ChunkDataScript.new(Vector2i.ZERO)
	c.set_block(5, 10, 5, BlockRegistryScript.KACA)
	var mesh: Dictionary = ChunkMesherScript.build_mesh_data(c, {})
	if mesh.translucent.verts.size() != 24 or mesh.translucent.indices.size() != 36:
		return "expected 24 verts / 36 indices for single KACA, got %d / %d" % [
			mesh.translucent.verts.size(), mesh.translucent.indices.size()
		]
	if mesh.collision_faces.size() != 36:
		return "expected 36 collision verts for single KACA, got %d" % mesh.collision_faces.size()
	if mesh.opaque.verts.size() != 0 or mesh.cutout.verts.size() != 0 or mesh.emissive.verts.size() != 0 or mesh.emissive_cutout.verts.size() != 0:
		return "KACA must only emit to translucent surface"
	var max_y: float = -1.0
	for v in mesh.translucent.verts:
		max_y = maxf(max_y, v.y)
	if not is_equal_approx(max_y, 11.0):
		return "KACA must stay full height 11.0, got %f" % max_y

	var c2 = ChunkDataScript.new(Vector2i.ZERO)
	c2.set_block(5, 10, 5, BlockRegistryScript.KACA)
	c2.set_block(6, 10, 5, BlockRegistryScript.KACA)
	var mesh2: Dictionary = ChunkMesherScript.build_mesh_data(c2, {})
	if mesh2.translucent.verts.size() != 40 or mesh2.collision_faces.size() != 60:
		return "adjacent KACA must cull shared face (expected 40 verts / 60 col, got %d / %d)" % [
			mesh2.translucent.verts.size(), mesh2.collision_faces.size()
		]

	var c3 = ChunkDataScript.new(Vector2i.ZERO)
	c3.set_block(5, 10, 5, BlockRegistryScript.KACA)
	c3.set_block(6, 10, 5, BlockRegistryScript.BATU)
	var mesh3: Dictionary = ChunkMesherScript.build_mesh_data(c3, {})
	if mesh3.translucent.verts.size() != 20 or mesh3.opaque.verts.size() != 24:
		return "KACA next to BATU expected 20 translucent / 24 opaque verts, got %d / %d" % [
			mesh3.translucent.verts.size(), mesh3.opaque.verts.size()
		]
	return "OK"


func test_lit_tungku_emits_only_front_face_to_emissive() -> String:
	var c = ChunkDataScript.new(Vector2i.ZERO)
	c.set_block(5, 10, 5, BlockRegistryScript.TUNGKU)

	var unlit: Dictionary = ChunkMesherScript.build_mesh_data(c, {})
	if unlit.opaque.verts.size() != 24 or unlit.emissive.verts.size() != 0 or unlit.collision_faces.size() != 36:
		return "unlit TUNGKU expected 24 opaque / 0 emissive / 36 col, got %d / %d / %d" % [
			unlit.opaque.verts.size(), unlit.emissive.verts.size(), unlit.collision_faces.size()
		]

	var lit: Dictionary = ChunkMesherScript.build_mesh_data(c, {}, {Vector3i(5, 10, 5): true})
	if lit.emissive.verts.size() != 4 or lit.emissive.indices.size() != 6:
		return "lit TUNGKU expected 4 emissive verts / 6 indices, got %d / %d" % [
			lit.emissive.verts.size(), lit.emissive.indices.size()
		]
	if lit.opaque.verts.size() != 20 or lit.opaque.indices.size() != 30:
		return "lit TUNGKU expected 20 opaque verts / 30 indices, got %d / %d" % [
			lit.opaque.verts.size(), lit.opaque.indices.size()
		]
	if lit.collision_faces.size() != 36:
		return "lit TUNGKU must keep 36 collision verts, got %d" % lit.collision_faces.size()
	for n in lit.emissive.normals:
		if n != Vector3(0, 0, 1):
			return "lit TUNGKU emissive face must be +Z (BACK), got normal %s" % [n]
	var expected_uv: Vector2 = BlockRegistryScript.tile_uv_rect(44).position
	if not lit.emissive.uvs[0].is_equal_approx(expected_uv):
		return "lit TUNGKU front UV mismatch: got %s expected %s" % [lit.emissive.uvs[0], expected_uv]
	return "OK"


func test_v14_non_cube_geometry_collision_and_fluid_heights() -> String:
	# 1. LEMPENG_KAYU: half-height opaque slab (max_y == 0.5) with collision.
	var c_slab = ChunkDataScript.new(Vector2i.ZERO)
	c_slab.set_block(5, 10, 5, BlockRegistryScript.LEMPENG_KAYU)
	var m_slab: Dictionary = ChunkMesherScript.build_mesh_data(c_slab, {})
	if m_slab.opaque.verts.is_empty() or m_slab.collision_faces.is_empty():
		return "LEMPENG_KAYU must emit opaque visual and collision faces"
	var slab_max_y: float = -1.0
	for v in m_slab.opaque.verts:
		slab_max_y = maxf(slab_max_y, v.y)
	if not is_equal_approx(slab_max_y, 10.5):
		return "LEMPENG_KAYU max_y expected 10.5, got %.3f" % slab_max_y
	for cv in m_slab.collision_faces:
		if cv.y > 10.501:
			return "LEMPENG_KAYU collision exceeded 10.5: %.3f" % cv.y

	# 2. TANGGA_BLOK: facing 0 (+Z) vs facing 2 (+X) upper-step coordinates.
	var c_st = ChunkDataScript.new(Vector2i.ZERO)
	c_st.set_block(5, 10, 5, BlockRegistryScript.TANGGA_BLOK)
	var m_st0: Dictionary = ChunkMesherScript.build_mesh_data(c_st, {}, {}, {"facings": {Vector3i(5, 10, 5): 0}})
	var m_st2: Dictionary = ChunkMesherScript.build_mesh_data(c_st, {}, {}, {"facings": {Vector3i(5, 10, 5): 2}})
	var st0_min_upper_z: float = 999.0
	for v in m_st0.opaque.verts:
		if v.y > 10.55:
			st0_min_upper_z = minf(st0_min_upper_z, v.z)
	if not is_equal_approx(st0_min_upper_z, 5.5):
		return "TANGGA_BLOK facing 0 upper step min_z expected 5.5, got %.3f" % st0_min_upper_z
	var st2_min_upper_x: float = 999.0
	for v in m_st2.opaque.verts:
		if v.y > 10.55:
			st2_min_upper_x = minf(st2_min_upper_x, v.x)
	if not is_equal_approx(st2_min_upper_x, 5.5):
		return "TANGGA_BLOK facing 2 upper step min_x expected 5.5, got %.3f" % st2_min_upper_x

	# 3. PAGAR_KAYU: 1.0 visual height, 1.5 collision height, rails connect to neighbors.
	var c_fence = ChunkDataScript.new(Vector2i.ZERO)
	c_fence.set_block(5, 10, 5, BlockRegistryScript.PAGAR_KAYU)
	var m_fence_iso: Dictionary = ChunkMesherScript.build_mesh_data(c_fence, {})
	if m_fence_iso.opaque.verts.is_empty() or m_fence_iso.collision_faces.is_empty():
		return "PAGAR_KAYU must emit opaque visual and collision faces"
	var fence_vis_max_y: float = -1.0
	for v in m_fence_iso.opaque.verts:
		fence_vis_max_y = maxf(fence_vis_max_y, v.y)
	if not is_equal_approx(fence_vis_max_y, 11.0):
		return "PAGAR_KAYU visual max_y expected 11.0, got %.3f" % fence_vis_max_y
	var fence_col_max_y: float = -1.0
	for cv in m_fence_iso.collision_faces:
		fence_col_max_y = maxf(fence_col_max_y, cv.y)
	if not is_equal_approx(fence_col_max_y, 11.5):
		return "PAGAR_KAYU collision max_y expected 11.5, got %.3f" % fence_col_max_y
	c_fence.set_block(6, 10, 5, BlockRegistryScript.PAGAR_KAYU)
	var m_fence_conn: Dictionary = ChunkMesherScript.build_mesh_data(c_fence, {})
	if m_fence_conn.opaque.verts.size() <= m_fence_iso.opaque.verts.size() * 2:
		return "connected PAGAR_KAYU must emit connecting rails"

	# 4. PINTU_KAYU: closed emits collision, open emits 0 collision.
	var c_door = ChunkDataScript.new(Vector2i.ZERO)
	c_door.set_block(5, 10, 5, BlockRegistryScript.PINTU_KAYU)
	var m_door_closed: Dictionary = ChunkMesherScript.build_mesh_data(c_door, {}, {}, {
		"doors": {Vector3i(5, 10, 5): {"open": false, "facing": 0, "is_top": false}},
	})
	var m_door_open: Dictionary = ChunkMesherScript.build_mesh_data(c_door, {}, {}, {
		"doors": {Vector3i(5, 10, 5): {"open": true, "facing": 0, "is_top": false}},
	})
	if m_door_closed.cutout.verts.is_empty() or m_door_closed.collision_faces.is_empty():
		return "closed PINTU_KAYU must emit cutout visual and collision faces"
	if m_door_open.cutout.verts.is_empty() or not m_door_open.collision_faces.is_empty():
		return "open PINTU_KAYU must emit cutout visual and 0 collision faces (got %d)" % m_door_open.collision_faces.size()

	# 5. TANGGA_BAMBU: cutout vertical quad, 0 collision.
	var c_lad = ChunkDataScript.new(Vector2i.ZERO)
	c_lad.set_block(5, 10, 5, BlockRegistryScript.TANGGA_BAMBU)
	var m_lad: Dictionary = ChunkMesherScript.build_mesh_data(c_lad, {}, {}, {"facings": {Vector3i(5, 10, 5): 1}})
	if m_lad.cutout.verts.size() != 4 or not m_lad.collision_faces.is_empty():
		return "TANGGA_BAMBU expected 4 cutout verts and 0 collision, got %d / %d" % [
			m_lad.cutout.verts.size(), m_lad.collision_faces.size()
		]

	# 6. TANAH_GARAPAN: 0.9375 height opaque + collision.
	var c_farm = ChunkDataScript.new(Vector2i.ZERO)
	c_farm.set_block(5, 10, 5, BlockRegistryScript.TANAH_GARAPAN)
	var m_farm: Dictionary = ChunkMesherScript.build_mesh_data(c_farm, {})
	var farm_max_y: float = -1.0
	for v in m_farm.opaque.verts:
		farm_max_y = maxf(farm_max_y, v.y)
	if not is_equal_approx(farm_max_y, 10.9375) or m_farm.collision_faces.is_empty():
		return "TANAH_GARAPAN expected max_y=10.9375 with collision, got %.4f / col=%d" % [farm_max_y, m_farm.collision_faces.size()]

	# 7. PADI_1, PADI_2, PADI_3, BIBIT_POHON -> cutout cross-quads with 0 collision.
	var c_crop = ChunkDataScript.new(Vector2i.ZERO)
	c_crop.set_block(2, 10, 2, BlockRegistryScript.PADI_1)
	c_crop.set_block(4, 10, 2, BlockRegistryScript.PADI_2)
	c_crop.set_block(6, 10, 2, BlockRegistryScript.BIBIT_POHON)
	var m_crop: Dictionary = ChunkMesherScript.build_mesh_data(c_crop, {})
	if m_crop.cutout.verts.size() != 24 or not m_crop.collision_faces.is_empty():
		return "crops/sapling must emit 24 cutout verts and 0 collision, got %d / %d" % [
			m_crop.cutout.verts.size(), m_crop.collision_faces.size()
		]

	# 8. Flowing AIR (level=4) has lower top Y than source AIR (level=0).
	var c_liq = ChunkDataScript.new(Vector2i.ZERO)
	c_liq.set_block(5, 10, 5, BlockRegistryScript.AIR)
	var m_src: Dictionary = ChunkMesherScript.build_mesh_data(c_liq, {}, {}, {})
	var m_flow: Dictionary = ChunkMesherScript.build_mesh_data(c_liq, {}, {}, {"fluids": {Vector3i(5, 10, 5): 4}})
	var src_max_y: float = -1.0
	for v in m_src.translucent.verts:
		src_max_y = maxf(src_max_y, v.y)
	var flow_max_y: float = -1.0
	for v in m_flow.translucent.verts:
		flow_max_y = maxf(flow_max_y, v.y)
	if not is_equal_approx(src_max_y, 10.875) or flow_max_y >= src_max_y - 0.05:
		return "flowing AIR (lvl=4) must be lower than source (src=%.3f, flow=%.3f)" % [src_max_y, flow_max_y]

	return "OK"
