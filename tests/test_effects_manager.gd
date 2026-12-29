extends Node

const _Effects := preload("res://scripts/world/effects_manager.gd")
const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")


func _get_cpu_emitters(fx: Node) -> Array[CPUParticles3D]:
	var result: Array[CPUParticles3D] = []
	for child in fx.get_children():
		if child is CPUParticles3D:
			result.append(child as CPUParticles3D)
	return result


func test_pool_caps_never_grow_on_repeated_bursts() -> String:
	var fx := _Effects.new()
	add_child(fx)

	if fx.get_burst_pool_size_for_test() != 6:
		fx.queue_free()
		return "Expected initial burst pool size 6, got %d" % fx.get_burst_pool_size_for_test()
	if fx.get_station_pool_size_for_test() != 8:
		fx.queue_free()
		return "Expected initial station pool size 8, got %d" % fx.get_station_pool_size_for_test()

	var total_emitters_before: int = _get_cpu_emitters(fx).size()
	if total_emitters_before != 14:
		fx.queue_free()
		return "Expected 14 pooled CPUParticles3D nodes (6 burst + 8 station), got %d" % total_emitters_before

	for e in _get_cpu_emitters(fx):
		if e.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			fx.queue_free()
			return "Particle emitter must have SHADOW_CASTING_SETTING_OFF"
		var bm := e.mesh as BoxMesh
		if bm == null:
			fx.queue_free()
			return "Particle emitter mesh must be BoxMesh"
		if not bm.size.is_equal_approx(Vector3(0.06, 0.06, 0.06)):
			fx.queue_free()
			return "Expected 0.06m BoxMesh, got %s" % [bm.size]
		var mat := bm.material as StandardMaterial3D
		if mat == null:
			mat = e.material_override as StandardMaterial3D
		if mat == null or mat.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED or not mat.vertex_color_use_as_albedo:
			fx.queue_free()
			return "Particle material must be unshaded StandardMaterial3D with vertex_color_use_as_albedo = true"

	for i in range(20):
		var pos := Vector3i(i, 4, i % 5)
		match i % 4:
			0:
				fx.spawn_block_burst(pos, Color(0.55, 0.42, 0.25), 8)
			1:
				fx.spawn_water_splash(pos)
			2:
				fx.spawn_cook_burst(pos)
			3:
				fx.spawn_forge_burst(pos, i % 3)

	var burst_after: int = fx.get_burst_pool_size_for_test()
	var station_after: int = fx.get_station_pool_size_for_test()
	var total_after: int = _get_cpu_emitters(fx).size()
	fx.queue_free()

	if burst_after != 6:
		return "Burst pool grew beyond 6: %d" % burst_after
	if station_after != 8:
		return "Station pool changed from 8: %d" % station_after
	if total_after != 14:
		return "Total CPUParticles3D children grew beyond 14: %d" % total_after
	return "OK"


func test_station_emitters_capped_and_prioritize_nearest() -> String:
	var fx := _Effects.new()
	add_child(fx)

	var campfires: Array = [
		Vector3i(2, 0, 0),
		Vector3i(6, 0, 0),
		Vector3i(12, 0, 0),
		Vector3i(30, 0, 0),
		Vector3i(45, 0, 0),
	]
	var furnaces: Array = [
		Vector3i(3, 0, 0),
		Vector3i(8, 0, 0),
		Vector3i(14, 0, 0),
		Vector3i(19, 0, 0),
		Vector3i(50, 0, 0),
	]
	var torches: Array = [
		Vector3i(4, 0, 0),
		Vector3i(10, 0, 0),
		Vector3i(16, 0, 0),
		Vector3i(22, 0, 0),
		Vector3i(40, 0, 0),
	]

	fx.update_station_emitters(Vector3.ZERO, campfires, furnaces, torches)
	if fx.get_station_pool_size_for_test() != 8:
		fx.queue_free()
		return "Station pool must remain capped at 8"

	var active_count: int = 0
	var max_dist: float = 0.0
	for e in _get_cpu_emitters(fx):
		if e.name.begins_with("StationEmitter") and e.emitting:
			active_count += 1
			var p: Vector3 = e.global_position if e.is_inside_tree() else e.position
			var d: float = p.length()
			if d > max_dist:
				max_dist = d

	if active_count != 8:
		fx.queue_free()
		return "Expected 8 active station emitters for 12 nearby stations, got %d" % active_count
	# 8 nearest among [2,3,4,6,8,10,12,14,16,19,22] end at furnace (14,0,0) -> ~14.6m with offset.
	if max_dist < 13.0 or max_dist > 16.0:
		fx.queue_free()
		return "Expected nearest 8 stations prioritized (13..16m), got max_dist=%.2f" % max_dist

	fx.update_station_emitters(Vector3.ZERO, [Vector3i(2, 0, 2)], [], [])
	var single_active: int = 0
	for e in _get_cpu_emitters(fx):
		if e.name.begins_with("StationEmitter") and e.emitting:
			single_active += 1
	if single_active != 1:
		fx.queue_free()
		return "Expected 1 active station emitter, got %d" % single_active

	fx.update_station_emitters(Vector3.ZERO, [], [], [])
	var zero_active: int = 0
	for e in _get_cpu_emitters(fx):
		if e.name.begins_with("StationEmitter") and e.emitting:
			zero_active += 1
	fx.queue_free()
	if zero_active != 0:
		return "Expected 0 active station emitters when cleared, got %d" % zero_active
	return "OK"


func test_forge_anim_timing_completion_and_retrigger() -> String:
	var fx := _Effects.new()
	add_child(fx)

	if fx.is_forge_anim_active_for_test():
		fx.queue_free()
		return "Forge anim must start inactive"

	var forge_pos := Vector3i(5, 10, 5)
	fx.trigger_forge_anim(forge_pos, _Items.BELIUNG_PUSAKA, _Items.RARITY_PUSAKA)
	if not fx.is_forge_anim_active_for_test():
		fx.queue_free()
		return "Forge anim should be active immediately after trigger"

	fx._process(0.20)
	if not fx.is_forge_anim_active_for_test():
		fx.queue_free()
		return "Forge anim ended too early at 0.20s"

	# Retrigger resets the 0.45s timer cleanly.
	fx.trigger_forge_anim(forge_pos, _Items.BELIUNG_BATU, _Items.RARITY_LANGKA)
	fx._process(0.30)
	if not fx.is_forge_anim_active_for_test():
		fx.queue_free()
		return "Retriggered forge anim should still be active at 0.30s"

	fx._process(0.20)
	var active_after: bool = fx.is_forge_anim_active_for_test()
	var pool_after: int = fx.get_burst_pool_size_for_test()
	var forge_node := fx.get_node_or_null("ForgeAnimRoot") as Node3D
	var root_hidden: bool = forge_node != null and not forge_node.visible
	var burst_fired: bool = false
	for e in _get_cpu_emitters(fx):
		if e.name.begins_with("BurstEmitter") and e.emitting:
			burst_fired = true
			break
	fx.queue_free()

	if active_after:
		return "Forge anim should complete and become inactive after 0.45s"
	if not root_hidden:
		return "ForgeAnimRoot must hide cleanly on completion"
	if not burst_fired:
		return "Expected forge burst emitted on animation completion"
	if pool_after != 6:
		return "Burst pool cap broken after forge anim burst: %d" % pool_after
	return "OK"


func test_chest_lid_hinge_open_and_close() -> String:
	var fx := _Effects.new()
	add_child(fx)

	if not is_zero_approx(fx.get_chest_lid_angle_for_test()):
		fx.queue_free()
		return "Chest lid must start closed at 0.0 rad"

	var chest_a := Vector3i(3, 5, 7)
	var chest_b := Vector3i(9, 5, 7)
	fx.set_chest_lid_open(chest_a, true)

	fx._process(0.09)
	var mid_open: float = fx.get_chest_lid_angle_for_test()
	if not (mid_open < -0.2 and mid_open > deg_to_rad(-65.0)):
		fx.queue_free()
		return "Expected mid-open chest lid angle between -0.2 and -65deg, got %.4f" % mid_open

	fx._process(0.12)
	var full_open: float = fx.get_chest_lid_angle_for_test()
	if full_open >= -1.0 or not is_equal_approx(full_open, deg_to_rad(-65.0)):
		fx.queue_free()
		return "Expected fully open chest lid near -65deg (<-1.0 rad), got %.4f" % full_open

	# Switching open target to chest_b resets cleanly; stale close for chest_a must not close chest_b.
	fx.set_chest_lid_open(chest_b, true)
	var switched_angle: float = fx.get_chest_lid_angle_for_test()
	fx._process(0.20)
	fx.set_chest_lid_open(chest_a, false)
	fx._process(0.20)
	var still_open_b: float = fx.get_chest_lid_angle_for_test()

	fx.set_chest_lid_open(chest_b, false)
	fx._process(0.09)
	var mid_close: float = fx.get_chest_lid_angle_for_test()
	fx._process(0.12)
	var full_close: float = fx.get_chest_lid_angle_for_test()
	var lid_node := fx.get_node_or_null("ChestLidPivot") as Node3D
	var lid_hidden: bool = lid_node != null and not lid_node.visible
	fx.queue_free()

	if not is_zero_approx(switched_angle):
		return "Switching open chest should reset hinge angle cleanly before opening chest B, got %.4f" % switched_angle
	if still_open_b >= -1.0:
		return "Stale close on chest A should not close chest B, got %.4f" % still_open_b
	if not (mid_close < -0.1 and mid_close > deg_to_rad(-65.0)):
		return "Expected mid-close chest lid angle between -65deg and 0, got %.4f" % mid_close
	if not is_zero_approx(full_close):
		return "Expected closed chest lid at 0.0 rad, got %.4f" % full_close
	if not lid_hidden:
		return "ChestLidPivot must hide when closed to avoid z-fighting"
	return "OK"


func test_mini_item_fallback_without_sprite() -> String:
	var fx := _Effects.new()
	add_child(fx)

	var pos := Vector3i(2, 2, 2)
	for item_id in [_Blocks.BATU, _Items.BELIUNG_TEMBAGA, 9999]:
		fx.trigger_forge_anim(pos, item_id, _Items.RARITY_BIASA)
		if not fx.is_forge_anim_active_for_test():
			fx.queue_free()
			return "Forge anim failed to activate for item_id=%d" % item_id
		fx._process(0.50)
		if fx.is_forge_anim_active_for_test():
			fx.queue_free()
			return "Forge anim failed to finish for item_id=%d" % item_id

	fx.queue_free()
	return "OK"


func test_reset_all_and_same_frame_chest_close() -> String:
	var fx := _Effects.new()
	add_child(fx)

	# Dirty forge anim, chest lid, burst pool, and station pool.
	fx.trigger_forge_anim(Vector3i(3, 10, 4), _Items.BELIUNG_BATU, _Items.RARITY_LANGKA)
	fx.set_chest_lid_open(Vector3i(5, 10, 6), true)
	fx._process(0.10)
	fx.spawn_block_burst(Vector3i(1, 2, 3), Color.WHITE, 8)
	fx.update_station_emitters(Vector3.ZERO, [Vector3i(2, 0, 2)], [], [])

	fx.reset_all()
	var forge_active: bool = fx.is_forge_anim_active_for_test()
	var forge_root := fx.get_node_or_null("ForgeAnimRoot") as Node3D
	var lid_pivot := fx.get_node_or_null("ChestLidPivot") as Node3D
	var lid_angle: float = fx.get_chest_lid_angle_for_test()
	var lid_has_target: bool = bool(fx.get("_chest_lid_has_target"))
	var any_emitter_active: bool = false
	for e in _get_cpu_emitters(fx):
		if e.emitting or e.visible:
			any_emitter_active = true
			break

	# Same-frame open-then-close (no _process in between) must hide ChestLidPivot immediately.
	var cpos := Vector3i(8, 12, 9)
	fx.set_chest_lid_open(cpos, true)
	fx.set_chest_lid_open(cpos, false)
	var same_frame_lid_visible: bool = lid_pivot != null and lid_pivot.visible
	var same_frame_has_target: bool = bool(fx.get("_chest_lid_has_target"))

	fx.queue_free()
	if forge_active or (forge_root != null and forge_root.visible):
		return "reset_all must clear active forge anim and hide ForgeAnimRoot"
	if not is_zero_approx(lid_angle) or (lid_pivot != null and lid_pivot.visible) or lid_has_target:
		return "reset_all must reset chest lid angle/target and hide ChestLidPivot (angle=%.3f)" % lid_angle
	if any_emitter_active:
		return "reset_all must stop and hide all burst & station CPUParticles3D emitters"
	if same_frame_lid_visible or same_frame_has_target:
		return "Same-frame chest open-then-close must hide ChestLidPivot and clear target immediately"
	return "OK"


func test_place_puff_and_smelt_burst_reuse_burst_pool() -> String:
	var fx := _Effects.new()
	add_child(fx)

	if not fx.has_method("spawn_place_puff") or not fx.has_method("spawn_smelt_burst"):
		fx.queue_free()
		return "EffectsManager must implement spawn_place_puff() and spawn_smelt_burst()"

	for i in range(10):
		fx.spawn_place_puff(Vector3i(i, 6, 2), Color(0.56, 0.36, 0.20, 1.0))
	var smelt_pos := Vector3i(6, 10, 8)
	fx.spawn_smelt_burst(smelt_pos)

	var expected_front := Vector3(6.5, 10.65, 9.05)
	var found_smelt_emitter: bool = false
	for e in _get_cpu_emitters(fx):
		if e.name.begins_with("BurstEmitter"):
			var p: Vector3 = e.global_position if e.is_inside_tree() else e.position
			if p.distance_to(expected_front) < 0.05 and e.emitting:
				found_smelt_emitter = true
				break

	var burst_sz: int = fx.get_burst_pool_size_for_test()
	var total_emitters: int = _get_cpu_emitters(fx).size()
	fx.queue_free()

	if burst_sz != 6 or total_emitters != 14:
		return "spawn_place_puff/spawn_smelt_burst must reuse burst pool (burst=%d, total=%d)" % [burst_sz, total_emitters]
	if not found_smelt_emitter:
		return "spawn_smelt_burst must emit near TUNGKU +Z front face (6.5, 10.65, 9.05)"
	return "OK"
