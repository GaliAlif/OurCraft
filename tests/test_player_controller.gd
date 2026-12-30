extends Node

const VoxelMathScript := preload("res://scripts/core/voxel_math.gd")
const PlayerScript := preload("res://scripts/player/player_controller.gd")
const ChunkManagerScript := preload("res://scripts/world/chunk_manager.gd")
const SurvivalStatsScript := preload("res://scripts/survival/survival_stats.gd")
const BlockRegistryScript := preload("res://scripts/core/block_registry.gd")


class _ShallowPoolChunkStub extends Node3D:
	func get_block_world(wpos: Vector3i) -> int:
		if wpos.y == 10:
			return BlockRegistryScript.AIR
		if wpos.y <= 9:
			return BlockRegistryScript.BATU
		return BlockRegistryScript.UDARA

	func is_near_campfire(_pos: Vector3) -> bool:
		return false

	func is_near_lava(_pos: Vector3) -> bool:
		return false

	func get_biome_at_world(_pos: Vector3) -> int:
		return 0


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


func test_sneak_overhang_allows_retreat_and_blocks_push_out() -> String:
	var is_single_block := func(wpos: Vector3i) -> bool:
		return wpos == Vector3i(0, 10, 0)

	# Standing near edge (0.85, 11.0, 0.5): retreating (-0.04) must succeed, pushing out (+0.04) must block.
	var near_edge := Vector3(0.85, 11.0, 0.5)
	var retreat: Vector2 = PlayerScript.compute_sneak_clamped_motion(near_edge, -0.04, 0.0, is_single_block)
	if not is_equal_approx(retreat.x, -0.04):
		return "expected overhang retreat (-0.04, 0.0) to succeed, got %s" % str(retreat)

	var push_out: Vector2 = PlayerScript.compute_sneak_clamped_motion(near_edge, 0.04, 0.0, is_single_block)
	if not is_equal_approx(push_out.x, 0.0):
		return "expected overhang push-out (+0.04, 0.0) to be blocked, got %s" % str(push_out)

	# Slightly off-center on a 1-block bridge along X: walking along bridge succeeds, stepping off side blocks.
	var is_bridge := func(wpos: Vector3i) -> bool:
		return wpos == Vector3i(0, 10, 0) or wpos == Vector3i(1, 10, 0)
	var off_center := Vector3(0.5, 11.0, 0.82)
	var along_bridge: Vector2 = PlayerScript.compute_sneak_clamped_motion(off_center, 0.04, 0.0, is_bridge)
	if not is_equal_approx(along_bridge.x, 0.04):
		return "expected off-center walk along 1-block bridge to succeed, got %s" % str(along_bridge)
	var off_side: Vector2 = PlayerScript.compute_sneak_clamped_motion(off_center, 0.0, 0.04, is_bridge)
	if not is_equal_approx(off_side.y, 0.0):
		return "expected stepping off side of 1-block bridge to be blocked, got %s" % str(off_side)

	# Overhanging inner L-corner: diagonal push into missing (1,10,1) blocks, diagonal retreat succeeds.
	var is_l_ledge := func(wpos: Vector3i) -> bool:
		return wpos == Vector3i(0, 10, 0) or wpos == Vector3i(1, 10, 0) or wpos == Vector3i(0, 10, 1)
	var l_overhang := Vector3(0.85, 11.0, 0.85)
	var l_push_diag: Vector2 = PlayerScript.compute_sneak_clamped_motion(l_overhang, 0.04, 0.04, is_l_ledge)
	if l_push_diag != Vector2.ZERO:
		return "expected overhanging L-corner diagonal slip blocked, got %s" % str(l_push_diag)
	var l_retreat_diag: Vector2 = PlayerScript.compute_sneak_clamped_motion(l_overhang, -0.04, -0.04, is_l_ledge)
	if not is_equal_approx(l_retreat_diag.x, -0.04) or not is_equal_approx(l_retreat_diag.y, -0.04):
		return "expected overhanging L-corner diagonal retreat to succeed, got %s" % str(l_retreat_diag)
	return "OK"


func test_knockback_persists_across_physics_step_even_while_steering() -> String:
	var player: CharacterBody3D = PlayerScript.new()
	add_child(player)
	player._ready_for_physics = true
	player.position = Vector3(0.0, 20.0, 0.0)
	player.velocity = Vector3.ZERO
	player.apply_knockback(Vector3(6.0, 4.0, -2.0))

	# Hold opposite movement key during physics step — knockback must NOT be hard-overwritten to -walk_speed.
	Input.action_press("move_left")
	player._physics_process(0.05)
	Input.action_release("move_left")

	var vx_after_steer: float = player.velocity.x
	var vz_after_steer: float = player.velocity.z

	# Run one more idle physics step while knockback timer is still active.
	player._physics_process(0.05)
	var vx_after_idle: float = player.velocity.x
	player.queue_free()

	if vx_after_steer < 4.5:
		return "expected horizontal knockback to persist while steering (vx >= 4.5), got %.2f" % vx_after_steer
	if vz_after_steer > -1.0:
		return "expected Z knockback to persist while steering (vz <= -1.0), got %.2f" % vz_after_steer
	if vx_after_idle < 3.5:
		return "expected knockback to decay gently across idle physics step (vx >= 3.5), got %.2f" % vx_after_idle
	return "OK"


func test_fast_fall_into_shallow_water_resamples_liquid_after_move() -> String:
	var cm := _ShallowPoolChunkStub.new()
	var stats: Node = SurvivalStatsScript.new()
	var player: CharacterBody3D = PlayerScript.new()
	player.chunk_manager = cm
	player.survival_stats = stats
	add_child(cm)
	add_child(stats)
	add_child(player)

	# Start in UDARA just above 1-block water (y=10), falling fast from peak y=20.0.
	# Pre-move_and_slide in_water is false (y+0.5 = 11.8 -> UDARA); after move_and_slide player is inside y=10 (AIR).
	player._ready_for_physics = true
	player.position = Vector3(0.5, 11.3, 0.5)
	player.velocity = Vector3(0.0, -24.0, 0.0)
	player.update_fall_tracking(20.0, false, false, false, false)

	player._physics_process(0.05)

	# Now simulate landing on solid pool floor at y=10.0 — post-move liquid resample must have already reset fall tracking.
	var res: Dictionary = player.update_fall_tracking(10.0, true, false, false, false)
	var hp_after: float = stats.hp
	var still_airborne: bool = player._was_airborne
	player.queue_free()
	stats.queue_free()
	cm.queue_free()

	if still_airborne:
		return "expected post-move water resample to clear _was_airborne"
	if float(res.get("damage", 0.0)) > 0.0 or not is_equal_approx(hp_after, 100.0):
		return "expected 0.0 fall damage after fast fall into shallow water, got dmg=%.2f hp=%.2f" % [
			float(res.get("damage", 0.0)), hp_after
		]
	return "OK"


class _LadderChunkStub extends Node3D:
	func get_block_world(wpos: Vector3i) -> int:
		if wpos == Vector3i(0, 10, 0):
			return BlockRegistryScript.TANGGA_BAMBU
		if wpos.y <= 9:
			return BlockRegistryScript.BATU
		return BlockRegistryScript.UDARA

	func is_near_campfire(_pos: Vector3) -> bool:
		return false

	func is_near_lava(_pos: Vector3) -> bool:
		return false

	func get_biome_at_world(_pos: Vector3) -> int:
		return 0


func test_ladder_climb_velocity_and_fall_damage_reset() -> String:
	var v_up: float = PlayerScript.compute_ladder_vertical_velocity(true, false, false)
	var v_down: float = PlayerScript.compute_ladder_vertical_velocity(false, true, false)
	var v_hold: float = PlayerScript.compute_ladder_vertical_velocity(true, false, true)
	var v_idle: float = PlayerScript.compute_ladder_vertical_velocity(false, false, false)
	if not is_equal_approx(v_up, 3.4):
		return "expected ladder climb_up velocity 3.4, got %.2f" % v_up
	if not is_equal_approx(v_down, -2.8):
		return "expected ladder climb_down velocity -2.8, got %.2f" % v_down
	if not is_equal_approx(v_hold, 0.0):
		return "expected ladder sneak-hold velocity 0.0, got %.2f" % v_hold
	if not is_equal_approx(v_idle, -1.6):
		return "expected ladder idle velocity -1.6, got %.2f" % v_idle

	var cm := _LadderChunkStub.new()
	var stats: Node = SurvivalStatsScript.new()
	var player: CharacterBody3D = PlayerScript.new()
	player.chunk_manager = cm
	player.survival_stats = stats
	add_child(cm)
	add_child(stats)
	add_child(player)

	player.position = Vector3(0.5, 10.0, 0.5)
	if not player.is_on_ladder():
		player.queue_free(); stats.queue_free(); cm.queue_free()
		return "expected player.is_on_ladder() == true inside TANGGA_BAMBU"

	player._ready_for_physics = true
	player._physics_process(0.016)
	var climbing_after_tick: bool = player.is_climbing
	player.reset_env_cache()
	var climbing_after_reset: bool = player.is_climbing
	if not climbing_after_tick or climbing_after_reset:
		player.queue_free(); stats.queue_free(); cm.queue_free()
		return "expected is_climbing true on ladder and false after reset_env_cache (tick=%s, reset=%s)" % [
			str(climbing_after_tick), str(climbing_after_reset)
		]

	# Fall from y=25.0 onto ladder at y=10.0, then step to solid floor at y=10.0 -> 0.0 fall damage.
	player.update_fall_tracking(25.0, false, false, false, false, false)
	var lad_res: Dictionary = player.update_fall_tracking(10.0, false, false, false, false, true)
	var floor_res: Dictionary = player.update_fall_tracking(10.0, true, false, false, false, false)
	var hp_after: float = stats.hp
	player.queue_free()
	stats.queue_free()
	cm.queue_free()

	if float(lad_res.get("damage", 0.0)) > 0.0 or float(floor_res.get("damage", 0.0)) > 0.0:
		return "expected 0.0 fall damage after ladder catch, got lad=%.2f floor=%.2f" % [
			float(lad_res.get("damage", 0.0)), float(floor_res.get("damage", 0.0))
		]
	if not is_equal_approx(hp_after, 100.0):
		return "expected hp=100.0 after ladder catch, got %.2f" % hp_after
	return "OK"


func test_v14_open_door_non_solid_for_player_and_camera() -> String:
	var _BlockMeta := preload("res://scripts/world/block_meta_store.gd")

	var cm: Node3D = ChunkManagerScript.new()
	cm.world_seed = 1337
	var meta := _BlockMeta.new()
	cm.block_meta_store = meta
	var player: CharacterBody3D = PlayerScript.new()
	player.chunk_manager = cm
	add_child(cm)
	add_child(meta)
	add_child(player)
	cm.ensure_chunk_sync(Vector2i(0, 0))

	var door_pos := Vector3i(4, 20, 4)
	cm.set_block_world(door_pos, BlockRegistryScript.PINTU_KAYU)
	meta.set_door(door_pos, false, 0, false)

	var closed_solid: bool = player._is_solid_world_block(door_pos)
	var closed_cam: int = player._get_solid_block_for_camera(door_pos)

	meta.toggle_door(door_pos)
	var open_solid: bool = player._is_solid_world_block(door_pos)
	var open_cam: int = player._get_solid_block_for_camera(door_pos)

	player.queue_free()
	meta.queue_free()
	cm.queue_free()

	if not closed_solid or closed_cam != BlockRegistryScript.BATU:
		return "Closed PINTU_KAYU must be solid for player/camera (solid=%s cam=%d)" % [str(closed_solid), closed_cam]
	if open_solid or open_cam != BlockRegistryScript.UDARA:
		return "Open PINTU_KAYU must be non-solid for player/camera (solid=%s cam=%d)" % [str(open_solid), open_cam]
	return "OK"
