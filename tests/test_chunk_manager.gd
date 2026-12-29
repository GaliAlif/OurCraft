extends Node

const BlockRegistryScript := preload("res://scripts/core/block_registry.gd")
const VoxelMathScript := preload("res://scripts/core/voxel_math.gd")
const ChunkManagerScript := preload("res://scripts/world/chunk_manager.gd")


func _make_manager() -> Node3D:
	var cm: Node3D = ChunkManagerScript.new()
	cm.world_seed = 1337
	cm.render_distance = 3
	cm.collision_radius = 2
	add_child(cm)
	return cm


func test_spawn_chunk_solid_before_play() -> String:
	var cm := _make_manager()
	var spawn: Vector3 = cm.initialize_spawn()
	if spawn.y < float(VoxelMathScript.SEA_LEVEL):
		cm.queue_free()
		return "spawn y below sea level: %s" % [spawn]
	if cm.get_loaded_chunk_count() < 1:
		cm.queue_free()
		return "spawn chunk (0,0) must be loaded synchronously"

	var ground_pos := Vector3i(floori(spawn.x), floori(spawn.y) - 1, floori(spawn.z))
	var ground_bid: int = cm.get_block_world(ground_pos)
	if not BlockRegistryScript.is_solid(ground_bid):
		cm.queue_free()
		return "block below spawn %s is not solid (id=%d)" % [ground_pos, ground_bid]

	var has_col: bool = false
	for child in cm.get_children():
		for sub in child.get_children():
			if sub is StaticBody3D:
				for shape_node in sub.get_children():
					if shape_node is CollisionShape3D and shape_node.shape != null:
						has_col = true
	cm.queue_free()
	if not has_col:
		return "spawn chunk must have active CollisionShape3D before play"
	return "OK"


func test_border_edit_marks_neighbor_dirty() -> String:
	var cm := _make_manager()
	cm.initialize_spawn()
	cm.ensure_chunk_sync(Vector2i(-1, 0))
	cm.clear_dirty_for_test()

	var ok: bool = cm.set_block_world(Vector3i(0, 30, 5), BlockRegistryScript.PAPAN_KAYU)
	if not ok:
		cm.queue_free()
		return "set_block_world returned false on loaded chunk"
	if not cm.has_dirty_chunk(Vector2i(0, 0)):
		cm.queue_free()
		return "chunk (0,0) not marked dirty after border edit"
	if not cm.has_dirty_chunk(Vector2i(-1, 0)):
		cm.queue_free()
		return "neighbor chunk (-1,0) not marked dirty after x=0 border edit"

	cm.queue_free()
	return "OK"


func test_delta_snapshot_tracks_edits() -> String:
	var cm := _make_manager()
	cm.initialize_spawn()
	cm.set_block_world(Vector3i(4, 32, 4), BlockRegistryScript.PASIR)
	var snap: Dictionary = cm.get_delta_snapshot()
	if not snap.has("0,0"):
		cm.queue_free()
		return "expected chunk key '0,0' in delta snapshot"
	var idx_str: String = str(VoxelMathScript.local_to_index(4, 32, 4))
	if int(snap["0,0"].get(idx_str, -1)) != BlockRegistryScript.PASIR:
		cm.queue_free()
		return "expected PASIR at delta %s" % idx_str
	cm.queue_free()
	return "OK"


func test_unload_far_chunks_keeps_deltas() -> String:
	var cm := _make_manager()
	cm.initialize_spawn()
	cm.set_block_world(Vector3i(4, 32, 4), BlockRegistryScript.PAPAN_KAYU)
	cm.update_viewer_position(Vector3(500.0, 30.0, 500.0))
	cm.unload_far_chunks_now()
	if cm.get_loaded_chunk_count() != 0:
		cm.queue_free()
		return "expected chunk (0,0) unloaded when viewer is far"
	var snap: Dictionary = cm.get_delta_snapshot()
	if not snap.has("0,0"):
		cm.queue_free()
		return "deltas must persist after chunk unload"
	cm.queue_free()
	return "OK"


func test_stale_async_mesh_does_not_overwrite_sync_remesh() -> String:
	var cm := _make_manager()
	cm.initialize_spawn()
	var coord := Vector2i(0, 0)
	var stale_ver: int = cm.get_chunk_version_for_test(coord)
	# Simulate an older worker finishing with empty geometry while a sync remesh runs.
	var empty_mesh: Dictionary = {
		"opaque": {"verts": PackedVector3Array(), "normals": PackedVector3Array(), "uvs": PackedVector2Array(), "colors": PackedColorArray(), "indices": PackedInt32Array()},
		"cutout": {"verts": PackedVector3Array(), "normals": PackedVector3Array(), "uvs": PackedVector2Array(), "colors": PackedColorArray(), "indices": PackedInt32Array()},
		"translucent": {"verts": PackedVector3Array(), "normals": PackedVector3Array(), "uvs": PackedVector2Array(), "colors": PackedColorArray(), "indices": PackedInt32Array()},
		"collision_faces": PackedVector3Array(),
	}
	cm.remesh_chunk_sync_for_test(coord, true)
	cm.inject_completed_mesh_for_test(coord, empty_mesh, stale_ver, false)
	cm.drain_completed_mesh_now()

	var mi: MeshInstance3D = cm.get_chunk_node_for_test(coord)
	if mi == null or mi.mesh == null or mi.mesh.get_surface_count() == 0:
		cm.queue_free()
		return "stale async mesh overwrote fresh sync remesh"
	cm.queue_free()
	return "OK"


func test_drain_skips_unloaded_without_consuming_budget() -> String:
	var cm := _make_manager()
	cm.max_uploads_per_frame = 1
	cm.initialize_spawn()
	var coord := Vector2i(0, 0)
	var valid_ver: int = cm.get_chunk_version_for_test(coord)
	var single_mesh: Dictionary = preload("res://scripts/world/chunk_mesher.gd").build_mesh_data(
		cm.get_chunk_data_for_test(coord), {}
	)
	# Push 2 unloaded chunks ahead of valid chunk (0,0) with upload budget = 1.
	cm.inject_completed_mesh_for_test(Vector2i(99, 99), single_mesh, 1, false)
	cm.inject_completed_mesh_for_test(Vector2i(98, 98), single_mesh, 1, false)
	cm.inject_completed_mesh_for_test(coord, single_mesh, valid_ver, true)
	cm.drain_completed_mesh_now()

	if cm.get_completed_mesh_queue_size_for_test() != 0:
		cm.queue_free()
		return "unloaded chunks consumed upload budget instead of letting valid priority chunk upload"
	cm.queue_free()
	return "OK"


func test_ensure_spawn_collision_restores_unloaded_origin() -> String:
	var cm := _make_manager()
	var spawn: Vector3 = cm.initialize_spawn()
	cm.update_viewer_position(Vector3(500.0, 30.0, 500.0))
	cm.unload_far_chunks_now()
	if cm.get_loaded_chunk_count() != 0:
		cm.queue_free()
		return "precondition failed: origin did not unload"

	cm.ensure_chunk_collision_at(spawn)
	if cm.get_loaded_chunk_count() < 1:
		cm.queue_free()
		return "ensure_chunk_collision_at did not reload origin chunk"
	var mi: MeshInstance3D = cm.get_chunk_node_for_test(Vector2i(0, 0))
	var has_col: bool = mi != null and mi.has_node("Body")
	cm.queue_free()
	if not has_col:
		return "ensure_chunk_collision_at did not rebuild collision body"
	return "OK"


func test_noop_set_block_returns_false() -> String:
	var cm := _make_manager()
	cm.initialize_spawn()
	var existing: int = cm.get_block_world(Vector3i(4, 0, 4))
	cm.clear_dirty_for_test()
	var changed: bool = cm.set_block_world(Vector3i(4, 0, 4), existing)
	var dirty: bool = cm.has_dirty_chunk(Vector2i(0, 0))
	cm.queue_free()
	if changed or dirty:
		return "no-op set_block_world must return false without dirtying chunk"
	return "OK"


func test_async_streaming_uploads_multiple_nonempty_meshes() -> String:
	var cm := _make_manager()
	cm.render_distance = 3
	cm.max_uploads_per_frame = 4
	cm.initialize_spawn()
	# Pump streaming loop across frames until async workers generate & mesh neighbors.
	var deadline_ms: int = Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < deadline_ms:
		cm._process(0.016)
		if cm.get_loaded_chunk_count() >= 9 and cm.get_dirty_queue_size() == 0:
			break
		OS.delay_msec(10)

	var non_empty_meshes: int = 0
	for child in cm.get_children():
		if child is MeshInstance3D and child.mesh != null and child.mesh.get_surface_count() > 0:
			non_empty_meshes += 1
	cm.queue_free()
	if non_empty_meshes < 9:
		return "expected >= 9 non-empty async chunk meshes uploaded, got %d" % non_empty_meshes
	return "OK"


func test_spawn_avoids_lava_and_prefers_ground_over_foliage() -> String:
	var ChunkDataScript := preload("res://scripts/world/chunk_data.gd")
	var c = ChunkDataScript.new(Vector2i.ZERO)
	# Center (8,8): obsidian floor submerged in LAVA
	c.set_block(8, 48, 8, BlockRegistryScript.OBSIDIAN)
	c.set_block(8, 49, 8, BlockRegistryScript.LAVA)
	c.set_block(8, 50, 8, BlockRegistryScript.LAVA)
	# (7,8): tree canopy over ground
	c.set_block(7, 25, 8, BlockRegistryScript.RUMPUT)
	c.set_block(7, 30, 8, BlockRegistryScript.DAUN_TROPIS)
	# (6,8): clean open grass ground
	c.set_block(6, 26, 8, BlockRegistryScript.RUMPUT)

	var col: Vector3i = ChunkManagerScript.find_safe_spawn_column(c)
	if col != Vector3i(6, 26, 8):
		return "expected safe ground spawn (6,26,8) avoiding lava & canopy, got %s" % [col]
	return "OK"


func test_campfire_light_pool_caps_at_six() -> String:
	var cm := _make_manager()
	cm.initialize_spawn()
	for i in range(10):
		cm.set_block_world(Vector3i(3 + i, 40, 8), BlockRegistryScript.API_UNGGUN)
	cm.refresh_campfire_lights(Vector3(8.5, 40.5, 8.5))
	var active: int = cm.get_active_campfire_light_count()
	var near: bool = cm.is_near_campfire(Vector3(8.5, 40.5, 8.5))
	cm.queue_free()
	if active != 6:
		return "expected campfire light pool capped at 6, got %d" % active
	if not near:
		return "expected is_near_campfire == true next to placed campfires"
	return "OK"


func test_respawn_falls_back_if_campfire_broken() -> String:
	var cm := _make_manager()
	var default_spawn: Vector3 = cm.initialize_spawn()
	# Build solid floor + clear headspace at (10, 45, 10) and place campfire
	cm.set_block_world(Vector3i(10, 44, 10), BlockRegistryScript.BATU)
	cm.set_block_world(Vector3i(10, 45, 10), BlockRegistryScript.API_UNGGUN)
	cm.set_block_world(Vector3i(10, 46, 10), BlockRegistryScript.UDARA)
	cm.set_block_world(Vector3i(10, 47, 10), BlockRegistryScript.UDARA)

	var camp_respawn: Vector3 = cm.get_respawn_position(default_spawn)
	cm.set_block_world(Vector3i(10, 45, 10), BlockRegistryScript.UDARA)
	var after_break: Vector3 = cm.get_respawn_position(default_spawn)
	cm.queue_free()

	if camp_respawn.distance_to(Vector3(10.5, 46.05, 10.5)) > 1.8:
		return "expected respawn near campfire (10,45,10), got %s" % [camp_respawn]
	if after_break != default_spawn:
		return "expected fallback to default_spawn after campfire broken, got %s" % [after_break]
	return "OK"


func test_immediate_border_place_uses_instant_proxy_and_clears_on_async_upload() -> String:
	var cm := _make_manager()
	cm.initialize_spawn()
	cm.ensure_chunk_sync(Vector2i(-1, 0))
	cm.remesh_chunk_sync_for_test(Vector2i(-1, 0), true)
	cm.clear_dirty_for_test()

	var pos := Vector3i(0, 40, 5)
	var t0: int = Time.get_ticks_usec()
	var ok: bool = cm.set_block_world(pos, BlockRegistryScript.PAPAN_KAYU, true)
	var elapsed_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	if not ok:
		cm.queue_free()
		return "immediate set_block_world returned false"
	if elapsed_ms > 20.0:
		cm.queue_free()
		return "immediate set_block_world blocked main thread for %.2f ms (expected non-blocking < 20ms)" % elapsed_ms
	if not cm.has_placement_proxy_for_test(pos):
		cm.queue_free()
		return "immediate block place must spawn instant visual+collision proxy on frame 0"

	# Pump worker loop until both origin (0,0) and border neighbor (-1,0) finish async remesh.
	var deadline_ms: int = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < deadline_ms:
		cm._process(0.016)
		if not cm.has_placement_proxy_for_test(pos) and cm.get_dirty_queue_size() == 0:
			break
		OS.delay_msec(5)

	var proxy_cleared: bool = not cm.has_placement_proxy_for_test(pos)
	var mi0: MeshInstance3D = cm.get_chunk_node_for_test(Vector2i(0, 0))
	var mi_nb: MeshInstance3D = cm.get_chunk_node_for_test(Vector2i(-1, 0))
	var has_mesh_and_col: bool = (
		mi0 != null and mi0.mesh != null and mi0.mesh.get_surface_count() > 0 and mi0.has_node("Body")
		and mi_nb != null and mi_nb.mesh != null and mi_nb.mesh.get_surface_count() > 0 and mi_nb.has_node("Body")
	)

	# Breaking a freshly placed block before async upload completes must immediately clear its proxy.
	var pos2 := Vector3i(3, 41, 3)
	cm.set_block_world(pos2, BlockRegistryScript.PAPAN_KAYU, true)
	var had_proxy2: bool = cm.has_placement_proxy_for_test(pos2)
	cm.set_block_world(pos2, BlockRegistryScript.UDARA, true)
	var cleared_on_break: bool = not cm.has_placement_proxy_for_test(pos2)

	cm.queue_free()
	if not proxy_cleared:
		return "placement proxy was not cleared after chunk mesh uploaded"
	if not has_mesh_and_col:
		return "async border remesh missing live mesh or collision body"
	if not had_proxy2 or not cleared_on_break:
		return "breaking block before async upload must immediately remove proxy (had=%s, cleared=%s)" % [str(had_proxy2), str(cleared_on_break)]
	return "OK"


func test_priority_completed_mesh_bypasses_normal_upload_budget() -> String:
	var cm := _make_manager()
	cm.max_uploads_per_frame = 1
	cm.initialize_spawn()
	cm.ensure_chunk_sync(Vector2i(1, 0))
	cm.ensure_chunk_sync(Vector2i(0, 1))

	var MesherScript := preload("res://scripts/world/chunk_mesher.gd")
	var m00: Dictionary = MesherScript.build_mesh_data(cm.get_chunk_data_for_test(Vector2i(0, 0)), {})
	var m10: Dictionary = MesherScript.build_mesh_data(cm.get_chunk_data_for_test(Vector2i(1, 0)), {})
	var m01: Dictionary = MesherScript.build_mesh_data(cm.get_chunk_data_for_test(Vector2i(0, 1)), {})

	cm.inject_completed_mesh_for_test(Vector2i(0, 1), m01, cm.get_chunk_version_for_test(Vector2i(0, 1)), false)
	cm.inject_completed_mesh_for_test(Vector2i(0, 0), m00, cm.get_chunk_version_for_test(Vector2i(0, 0)), true)
	cm.inject_completed_mesh_for_test(Vector2i(1, 0), m10, cm.get_chunk_version_for_test(Vector2i(1, 0)), true)
	cm.drain_completed_mesh_now()

	var leftover: int = cm.get_completed_mesh_queue_size_for_test()
	var mi10: MeshInstance3D = cm.get_chunk_node_for_test(Vector2i(1, 0))
	var ok10: bool = mi10 != null and mi10.mesh != null and mi10.mesh.get_surface_count() > 0
	cm.queue_free()
	if not ok10 or leftover != 0:
		return "priority meshes must bypass normal upload budget=1 (ok10=%s, leftover=%d)" % [str(ok10), leftover]
	return "OK"
