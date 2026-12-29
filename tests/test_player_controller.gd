extends Node

const VoxelMathScript := preload("res://scripts/core/voxel_math.gd")
const PlayerScript := preload("res://scripts/player/player_controller.gd")
const ChunkManagerScript := preload("res://scripts/world/chunk_manager.gd")
const SurvivalStatsScript := preload("res://scripts/survival/survival_stats.gd")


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


func test_sneak_ledge_clamp_blocks_cardinal_and_diagonal_cliff_slip() -> String:
	var is_single_block := func(wpos: Vector3i) -> bool:
		return wpos == Vector3i(0, 10, 0)

	var center := Vector3(0.5, 11.0, 0.5)
	var step_x: Vector2 = PlayerScript.compute_sneak_clamped_motion(center, 0.4, 0.0, is_single_block)
	if not is_equal_approx(step_x.x, 0.0):
		return "expected cardinal +X over ledge clamped to 0.0, got %s" % str(step_x)

	var step_z: Vector2 = PlayerScript.compute_sneak_clamped_motion(center, 0.0, 0.4, is_single_block)
	if not is_equal_approx(step_z.y, 0.0):
		return "expected cardinal +Z over ledge clamped to 0.0, got %s" % str(step_z)

	var corner := Vector3(0.74, 11.0, 0.74)
	var step_diag: Vector2 = PlayerScript.compute_sneak_clamped_motion(corner, 0.4, 0.4, is_single_block)
	if step_diag != Vector2.ZERO:
		return "expected diagonal cliff-slip from corner clamped to Vector2.ZERO, got %s" % str(step_diag)

	var safe_step: Vector2 = PlayerScript.compute_sneak_clamped_motion(center, 0.1, 0.1, is_single_block)
	if not is_equal_approx(safe_step.x, 0.1) or not is_equal_approx(safe_step.y, 0.1):
		return "expected safe step (0.1, 0.1) preserved, got %s" % str(safe_step)

	# Also verify inner L-corner where +X alone and +Z alone are supported, but (dx, dz) steps off.
	var is_l_ledge := func(wpos: Vector3i) -> bool:
		return wpos == Vector3i(0, 10, 0) or wpos == Vector3i(1, 10, 0) or wpos == Vector3i(0, 10, 1)
	var inner_diag: Vector2 = PlayerScript.compute_sneak_clamped_motion(Vector3(0.73, 11.0, 0.73), 0.1, 0.1, is_l_ledge)
	if inner_diag != Vector2.ZERO:
		return "expected inner L-corner diagonal slip clamped to Vector2.ZERO, got %s" % str(inner_diag)

	return "OK"


func test_fall_tracking_deals_damage_on_solid_and_resets_in_water_or_creative() -> String:
	var player: CharacterBody3D = PlayerScript.new()
	var stats: Node = SurvivalStatsScript.new()
	player.survival_stats = stats
	add_child(stats)
	add_child(player)

	var landed_events: Array = []
	player.landed_from_fall.connect(func(dist: float, dmg: float) -> void:
		landed_events.append({"dist": dist, "dmg": dmg})
	)

	# 1. Fall from y=20.0 onto solid ground y=12.0 (8.0 m drop -> (8.0 - 3.5) * 9.0 = 40.5).
	player.update_fall_tracking(20.0, false, false, false, false)
	var solid_res: Dictionary = player.update_fall_tracking(12.0, true, false, false, false)
	if not bool(solid_res.get("landed", false)):
		player.queue_free()
		stats.queue_free()
		return "expected solid landing to report landed=true"
	if not is_equal_approx(float(solid_res.get("damage", 0.0)), 40.5):
		player.queue_free()
		stats.queue_free()
		return "expected 40.5 fall damage on 8.0m drop, got %.2f" % float(solid_res.get("damage", 0.0))
	if not is_equal_approx(stats.hp, 59.5):
		player.queue_free()
		stats.queue_free()
		return "expected hp=59.5 after 40.5 fall damage, got %.2f" % stats.hp
	if landed_events.size() != 1 or not is_equal_approx(float(landed_events[0].dmg), 40.5):
		player.queue_free()
		stats.queue_free()
		return "expected landed_from_fall signal with dmg=40.5, got %s" % str(landed_events)

	# 2. Fall from y=20.0 into water at y=12.0, then step onto solid ground at y=12.0 -> 0.0 damage!
	stats.reset_after_respawn()
	player.update_fall_tracking(20.0, false, false, false, false)
	var water_res: Dictionary = player.update_fall_tracking(12.0, false, true, false, false)
	var shore_res: Dictionary = player.update_fall_tracking(12.0, true, false, false, false)
	if float(water_res.get("damage", 0.0)) > 0.0 or float(shore_res.get("damage", 0.0)) > 0.0:
		player.queue_free()
		stats.queue_free()
		return "expected 0.0 fall damage after water landing, got water=%.2f shore=%.2f" % [
			float(water_res.get("damage", 0.0)), float(shore_res.get("damage", 0.0))
		]
	if not is_equal_approx(stats.hp, 100.0):
		player.queue_free()
		stats.queue_free()
		return "expected hp=100.0 after water landing, got %.2f" % stats.hp

	# 3. Fall from y=20.0 to y=12.0 in creative mode -> 0.0 damage.
	player.update_fall_tracking(20.0, false, false, false, true)
	var creative_res: Dictionary = player.update_fall_tracking(12.0, true, false, false, true)
	var creative_hp: float = stats.hp
	player.queue_free()
	stats.queue_free()
	if float(creative_res.get("damage", 0.0)) > 0.0 or not is_equal_approx(creative_hp, 100.0):
		return "expected 0.0 fall damage in creative mode, got dmg=%.2f hp=%.2f" % [
			float(creative_res.get("damage", 0.0)), creative_hp
		]
	return "OK"


func test_third_person_toggle_and_knockback() -> String:
	var player: CharacterBody3D = PlayerScript.new()
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	var vm := Node3D.new()
	vm.name = "HeldItemViewmodel"
	cam.add_child(vm)
	player.add_child(cam)
	add_child(player)

	var modes: Array[bool] = []
	player.camera_mode_changed.connect(func(is_tp: bool) -> void:
		modes.append(is_tp)
	)

	if player.third_person:
		player.queue_free()
		return "expected third_person to start false"

	player.toggle_third_person()
	var tp_after_first: bool = player.third_person
	var vm_vis_in_tp: bool = vm.visible

	player.toggle_third_person()
	var tp_after_second: bool = player.third_person
	var vm_vis_in_fp: bool = vm.visible

	player.velocity = Vector3.ZERO
	player.apply_knockback(Vector3(6.0, 4.0, -2.0))
	var kb_vel: Vector3 = player.velocity
	player.queue_free()

	if not tp_after_first or tp_after_second:
		return "expected third_person toggle false->true->false, got %s->%s" % [str(tp_after_first), str(tp_after_second)]
	if vm_vis_in_tp or not vm_vis_in_fp:
		return "expected HeldItemViewmodel hidden in 3rd-person and visible in 1st-person"
	if modes != [true, false]:
		return "expected camera_mode_changed emissions [true, false], got %s" % str(modes)
	if not kb_vel.is_equal_approx(Vector3(6.0, 4.0, -2.0)):
		return "expected knockback velocity (6, 4, -2), got %s" % str(kb_vel)

	if not InputMap.has_action("sneak"):
		return "missing InputMap action 'sneak'"
	if not InputMap.has_action("toggle_camera"):
		return "missing InputMap action 'toggle_camera'"
	if not InputMap.has_action("debug_time"):
		return "InputMap action 'debug_time' (F5) was removed or corrupted"
	var f5_ok: bool = false
	for ev in InputMap.action_get_events("debug_time"):
		if ev is InputEventKey and ev.physical_keycode == 4194336:
			f5_ok = true
			break
	if not f5_ok:
		return "debug_time no longer bound to F5 (4194336)"
	return "OK"
