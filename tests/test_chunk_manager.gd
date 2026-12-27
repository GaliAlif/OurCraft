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
