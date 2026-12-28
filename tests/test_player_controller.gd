extends Node

const VoxelMathScript := preload("res://scripts/core/voxel_math.gd")
const PlayerScript := preload("res://scripts/player/player_controller.gd")
const ChunkManagerScript := preload("res://scripts/world/chunk_manager.gd")


func test_water_surface_jump_clears_shore_and_raft() -> String:
	# Feet at water surface cut-off (y = 22.5); shore top is at y = 23.0 (SEA_LEVEL + 1).
	var vy: float = PlayerScript.compute_water_jump_velocity(true, true, true)
	var gravity: float = 20.0
	var peak_y: float = 22.5 + (vy * vy) / (2.0 * gravity)
	var shore_top: float = float(VoxelMathScript.SEA_LEVEL + 1)
	if peak_y <= shore_top + 0.15:
		return "water surface jump peak %.3f cannot clear shore top %.1f (vy=%.2f)" % [peak_y, shore_top, vy]
	return "OK"


func test_void_rescue_rebuilds_unloaded_spawn_chunk() -> String:
	var cm: Node3D = ChunkManagerScript.new()
	cm.world_seed = 1337
	cm.render_distance = 3
	add_child(cm)

	var player: CharacterBody3D = PlayerScript.new()
	player.chunk_manager = cm
	add_child(player)
	player.spawn_in_world()

	# Move far away so (0,0) unloads, then trigger void rescue.
	cm.update_viewer_position(Vector3(500.0, 30.0, 500.0))
	cm.unload_far_chunks_now()
	player.position = Vector3(500.0, -20.0, 500.0)
	player._physics_process(0.016)

	var mi: MeshInstance3D = cm.get_chunk_node_for_test(Vector2i(0, 0))
	var has_col: bool = mi != null and mi.has_node("Body")
	var rescued_y: float = player.position.y
	player.queue_free()
	cm.queue_free()

	if rescued_y < float(VoxelMathScript.SEA_LEVEL):
		return "player was not rescued back to spawn height, y=%.2f" % rescued_y
	if not has_col:
		return "void rescue did not restore spawn chunk collision before teleport"
	return "OK"


func test_lava_pushback_impulse() -> String:
	var push_in: float = PlayerScript.compute_lava_pushback(true)
	var push_out: float = PlayerScript.compute_lava_pushback(false)
	if push_in < 5.0:
		return "expected lava pushback >= 5.0, got %.2f" % push_in
	if not is_equal_approx(push_out, 0.0):
		return "expected 0.0 pushback outside lava, got %.2f" % push_out
	return "OK"
