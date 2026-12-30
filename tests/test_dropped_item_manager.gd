extends Node

const _DropMgr := preload("res://scripts/world/dropped_item_manager.gd")
const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Inventory := preload("res://scripts/player/inventory.gd")
const _Interactor := preload("res://scripts/player/voxel_interactor.gd")
const _ChunkManager := preload("res://scripts/world/chunk_manager.gd")


class MockChunkManager extends Node3D:
	var floor_y: int = 10

	func get_block_world(wpos: Vector3i) -> int:
		if wpos.y <= floor_y:
			return _Blocks.BATU
		return _Blocks.UDARA

	func set_block_world(_wpos: Vector3i, _bid: int, _player_edit: bool = false) -> bool:
		return true


class UnloadableChunkManager extends Node3D:
	var loaded: bool = true
	var floor_y: int = 10

	func is_chunk_loaded_at(_wpos: Vector3i) -> bool:
		return loaded

	func get_block_world(wpos: Vector3i) -> int:
		if not loaded:
			return _Blocks.UDARA
		if wpos.y <= floor_y:
			return _Blocks.BATU
		return _Blocks.UDARA


func _count_descendants_of_type(root_node: Node, script_type: String) -> int:
	var count: int = 0
	for child in root_node.get_children():
		if child.is_class(script_type):
			count += 1
		count += _count_descendants_of_type(child, script_type)
	return count


func test_pool_cap_and_no_rigidbody_nodes() -> String:
	var mgr := _DropMgr.new()
	add_child(mgr)

	if mgr.get_pool_size_for_test() != 48:
		mgr.queue_free()
		return "Expected pool size 48, got %d" % mgr.get_pool_size_for_test()
	if _count_descendants_of_type(mgr, "RigidBody3D") != 0 or _count_descendants_of_type(mgr, "PhysicsBody3D") != 0:
		mgr.queue_free()
		return "DroppedItemManager must create ZERO RigidBody3D / PhysicsBody3D nodes"

	var mesh_count: int = 0
	for child in mgr.get_children():
		if child is MeshInstance3D:
			mesh_count += 1
			var mi := child as MeshInstance3D
			if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				mgr.queue_free()
				return "All pooled drop MeshInstance3D nodes must set SHADOW_CASTING_SETTING_OFF"
	if mesh_count != 48:
		mgr.queue_free()
		return "Expected 48 pooled MeshInstance3D children, got %d" % mesh_count

	for i in range(80):
		mgr.spawn_drop(Vector3i(i * 4, 12, 0), _Blocks.BATU, 1)

	var pool_after: int = mgr.get_pool_size_for_test()
	var active_after: int = mgr.get_active_drop_count_for_test()
	mgr.queue_free()

	if pool_after != 48:
		return "Pool size grew past 48: %d" % pool_after
	if active_after != 48:
		return "Expected 48 active drops when capped, got %d" % active_after
	return "OK"


func test_merge_stackable_within_radius_and_keep_gear_separate() -> String:
	var mgr := _DropMgr.new()
	add_child(mgr)

	# Within 1.5m -> merges into 1 stack of 55.
	mgr.spawn_drop(Vector3i(4, 12, 4), _Blocks.BATU, 30)
	mgr.spawn_drop(Vector3i(5, 12, 4), _Blocks.BATU, 25)
	if mgr.get_active_drop_count_for_test() != 1 or mgr.get_total_item_count_for_test(_Blocks.BATU) != 55:
		var a1 := mgr.get_active_drop_count_for_test()
		var t1 := mgr.get_total_item_count_for_test(_Blocks.BATU)
		mgr.queue_free()
		return "Expected nearby stackable drops to merge (active=1, total=55), got active=%d total=%d" % [a1, t1]

	# Overflowing max_stack (64): 55 + 20 -> 64 in first slot + 11 in second slot.
	mgr.spawn_drop(Vector3i(4, 12, 4), _Blocks.BATU, 20)
	if mgr.get_active_drop_count_for_test() != 2 or mgr.get_total_item_count_for_test(_Blocks.BATU) != 75:
		var a2 := mgr.get_active_drop_count_for_test()
		var t2 := mgr.get_total_item_count_for_test(_Blocks.BATU)
		mgr.queue_free()
		return "Expected stack split at max_stack=64 (active=2, total=75), got active=%d total=%d" % [a2, t2]

	# Farther than 1.5m -> separate slot.
	mgr.spawn_drop(Vector3i(20, 12, 4), _Blocks.BATU, 5)
	if mgr.get_active_drop_count_for_test() != 3 or mgr.get_total_item_count_for_test(_Blocks.BATU) != 80:
		mgr.queue_free()
		return "Expected distant BATU drop to allocate separate slot (active=3, total=80)"

	# Gear (max_stack=1) and utility (TABUNG_AIR, max_stack=1) must never merge.
	mgr.spawn_drop(Vector3i(4, 12, 4), _Items.BELIUNG_BATU, 1, _Items.RARITY_LANGKA, _Items.PASSIVE_BELIUNG_BARA)
	mgr.spawn_drop(Vector3i(4, 12, 4), _Items.BELIUNG_BATU, 1, _Items.RARITY_BIASA, _Items.PASSIVE_NONE)
	mgr.spawn_drop(Vector3i(4, 12, 4), _Items.TABUNG_AIR, 1)
	mgr.spawn_drop(Vector3i(4, 12, 4), _Items.TABUNG_AIR, 1)

	var active_final: int = mgr.get_active_drop_count_for_test()
	var pick_total: int = mgr.get_total_item_count_for_test(_Items.BELIUNG_BATU)
	var tube_total: int = mgr.get_total_item_count_for_test(_Items.TABUNG_AIR)
	mgr.queue_free()

	if active_final != 7 or pick_total != 2 or tube_total != 2:
		return "Gear/utility drops must remain separate (active=7, picks=2, tubes=2), got active=%d picks=%d tubes=%d" % [active_final, pick_total, tube_total]
	return "OK"


func test_pool_overflow_auto_grants_to_inventory_zero_loss() -> String:
	var inv := _Inventory.new()
	var mgr := _DropMgr.new()
	mgr.inventory = inv
	add_child(mgr)

	for i in range(48):
		mgr.spawn_drop(Vector3i(i * 3, 12, 0), _Items.BELIUNG_BATU, 1, _Items.RARITY_BIASA, _Items.PASSIVE_NONE)

	if mgr.get_active_drop_count_for_test() != 48 or inv.count_item(_Items.BELIUNG_BATU) != 0:
		mgr.queue_free(); inv.free()
		return "First 48 drops should fill pool without spilling to inventory"

	# Drop #49 (gear with rarity/passive) and #50 (stackable with no matching slot) must auto-grant to inventory.
	mgr.spawn_drop(Vector3i(0, 12, 0), _Items.BELIUNG_PUSAKA, 1, _Items.RARITY_PUSAKA, _Items.PASSIVE_BELIUNG_BARA)
	mgr.spawn_drop(Vector3i(0, 12, 0), _Blocks.BATU, 5)

	var active_after: int = mgr.get_active_drop_count_for_test()
	var pool_after: int = mgr.get_pool_size_for_test()
	var got_pusaka: int = inv.count_item(_Items.BELIUNG_PUSAKA)
	var got_batu: int = inv.count_item(_Blocks.BATU)
	var slot0: Dictionary = inv.get_slot(0)
	mgr.queue_free(); inv.free()

	if active_after != 48 or pool_after != 48:
		return "Pool cap violated on overflow: active=%d pool=%d" % [active_after, pool_after]
	if got_pusaka != 1 or int(slot0.rarity) != _Items.RARITY_PUSAKA or int(slot0.passive_id) != _Items.PASSIVE_BELIUNG_BARA:
		return "Overflow gear item lost or metadata stripped: count=%d slot0=%s" % [got_pusaka, str(slot0)]
	if got_batu != 5:
		return "Overflow stackable item lost: expected 5 BATU in inventory, got %d" % got_batu
	return "OK"


func test_kinematics_voxel_ground_landing_and_despawn() -> String:
	var cm := MockChunkManager.new()
	cm.floor_y = 10
	var mgr := _DropMgr.new()
	mgr.chunk_manager = cm
	add_child(cm)
	add_child(mgr)

	mgr.spawn_drop(Vector3i(4, 11, 4), _Blocks.TANAH, 1)
	for _i in range(40):
		mgr.step_drops(0.05)

	var landed_mesh: MeshInstance3D = null
	for child in mgr.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).visible:
			landed_mesh = child as MeshInstance3D
			break

	if landed_mesh == null:
		mgr.queue_free(); cm.queue_free()
		return "Expected visible landed drop mesh after 2.0s"

	var wy: float = landed_mesh.global_position.y if landed_mesh.is_inside_tree() else landed_mesh.position.y
	# Floor block is y=10 (top surface 11.0), resting offset 0.16 +/- 0.05 bobbing -> [11.08, 11.24].
	if wy < 11.05 or wy > 11.30:
		mgr.queue_free(); cm.queue_free()
		return "Drop did not rest on voxel ground top (expected y in 11.05..11.30), got %.3f" % wy

	# Advance past DESPAWN_SEC (120.0s).
	mgr.step_drops(120.0)
	var active_after_despawn: int = mgr.get_active_drop_count_for_test()
	mgr.queue_free(); cm.queue_free()

	if active_after_despawn != 0:
		return "Expected drop to despawn after 120s, got active=%d" % active_after_despawn
	return "OK"


func test_pickup_delay_magnet_bag_full_and_collect_signal() -> String:
	var cm := MockChunkManager.new()
	cm.floor_y = 10
	var inv := _Inventory.new()
	var player := Node3D.new()
	var mgr := _DropMgr.new()
	mgr.chunk_manager = cm
	mgr.inventory = inv
	mgr.player_body = player
	add_child(cm)
	add_child(player)
	add_child(mgr)
	player.position = Vector3(5.6, 10.6, 4.5)

	var picked_events: Array[Dictionary] = []
	mgr.item_picked_up.connect(func(item_id: int, count: int) -> void:
		picked_events.append({"id": item_id, "count": count})
	)

	mgr.spawn_drop(Vector3i(4, 11, 4), _Blocks.BATU, 3)

	# Before PICKUP_DELAY (0.22s): must not be collected even if player is near.
	mgr.step_drops(0.10)
	if mgr.get_active_drop_count_for_test() != 1 or inv.count_item(_Blocks.BATU) != 0:
		mgr.queue_free(); player.queue_free(); cm.queue_free(); inv.free()
		return "Drop must not be picked up before PICKUP_DELAY (0.22s)"

	# Fill entire inventory with TANAH so there is zero space for BATU.
	for _s in range(_Inventory.TOTAL_SLOTS):
		inv.add_item(_Blocks.TANAH, 64)

	for _i in range(25):
		mgr.step_drops(0.05)

	if mgr.get_active_drop_count_for_test() != 1 or inv.count_item(_Blocks.BATU) != 0 or not picked_events.is_empty():
		mgr.queue_free(); player.queue_free(); cm.queue_free(); inv.free()
		return "Full inventory must leave drop resting on ground without magnet pickup"

	# Free 1 slot -> magnet pulls drop in and collects it.
	inv.consume_slot(0, 64)
	for _j in range(40):
		mgr.step_drops(0.05)

	var active_after: int = mgr.get_active_drop_count_for_test()
	var inv_batu: int = inv.count_item(_Blocks.BATU)
	mgr.queue_free(); player.queue_free(); cm.queue_free(); inv.free()

	if active_after != 0 or inv_batu != 3:
		return "Expected magnet to collect 3 BATU once bag has space, got active=%d inv=%d" % [active_after, inv_batu]
	if picked_events.size() != 1 or int(picked_events[0].id) != _Blocks.BATU or int(picked_events[0].count) != 3:
		return "Expected item_picked_up(BATU, 3) signal, got %s" % str(picked_events)
	return "OK"


func test_partial_pickup_leaves_remainder_resting() -> String:
	var cm := MockChunkManager.new()
	cm.floor_y = 10
	var inv := _Inventory.new()
	var player := Node3D.new()
	var mgr := _DropMgr.new()
	mgr.chunk_manager = cm
	mgr.inventory = inv
	mgr.player_body = player
	add_child(cm)
	add_child(player)
	add_child(mgr)
	player.position = Vector3(4.5, 11.0, 4.5)

	inv.add_item(_Blocks.BATU, 62)
	for _s in range(_Inventory.TOTAL_SLOTS - 1):
		inv.add_item(_Blocks.TANAH, 64)

	var picked_events: Array[Dictionary] = []
	mgr.item_picked_up.connect(func(item_id: int, count: int) -> void:
		picked_events.append({"id": item_id, "count": count})
	)

	mgr.spawn_drop(Vector3i(4, 11, 4), _Blocks.BATU, 5)
	for _i in range(25):
		mgr.step_drops(0.05)

	var inv_batu: int = inv.count_item(_Blocks.BATU)
	var active_left: int = mgr.get_active_drop_count_for_test()
	var rem_total: int = mgr.get_total_item_count_for_test(_Blocks.BATU)
	mgr.queue_free(); player.queue_free(); cm.queue_free(); inv.free()

	if inv_batu != 64 or active_left != 1 or rem_total != 3:
		return "Expected partial pickup (inv=64, active=1, rem=3), got inv=%d active=%d rem=%d" % [inv_batu, active_left, rem_total]
	if picked_events.size() != 1 or int(picked_events[0].count) != 2:
		return "Expected item_picked_up(BATU, 2) for partial pickup, got %s" % str(picked_events)
	return "OK"


func test_serialization_roundtrip_and_corrupt_filtering() -> String:
	var mgr := _DropMgr.new()
	add_child(mgr)

	mgr.spawn_drop(Vector3i(4, 12, 4), _Blocks.BATU, 12)
	mgr.spawn_drop(Vector3i(8, 12, 4), _Items.BELIUNG_PUSAKA, 1, _Items.RARITY_PUSAKA, _Items.PASSIVE_BELIUNG_BARA)
	var saved: Array[Dictionary] = mgr.to_dict()
	if saved.size() != 2:
		mgr.queue_free()
		return "Expected 2 serialized drops, got %d" % saved.size()

	# Append corrupt entries and verify sanitization on load.
	var mixed: Array = []
	for entry in saved:
		mixed.append(entry)
	mixed.append("not_a_dict")
	mixed.append({"item_id": 99999, "count": 1, "pos": [1.0, 12.0, 1.0], "age": 1.0})
	mixed.append({"item_id": _Blocks.TANAH, "count": 1, "pos": [NAN, 12.0, 1.0], "age": 1.0})
	mixed.append({"item_id": _Blocks.TANAH, "count": 1, "pos": [INF, 12.0, 1.0], "age": 1.0})
	mixed.append({"item_id": _Blocks.TANAH, "count": 0, "pos": [2.0, 12.0, 2.0], "age": 1.0})
	mixed.append({"item_id": _Blocks.TANAH, "count": 5, "pos": [2.0, 12.0, 2.0], "age": 999.0})
	mixed.append({"item_id": _Blocks.TANAH, "count": 999, "pos": [2.0, 12.0, 2.0], "age": 0.0})

	var mgr2 := _DropMgr.new()
	add_child(mgr2)
	mgr2.from_dict(mixed)

	var active2: int = mgr2.get_active_drop_count_for_test()
	var batu2: int = mgr2.get_total_item_count_for_test(_Blocks.BATU)
	var pick2: int = mgr2.get_total_item_count_for_test(_Items.BELIUNG_PUSAKA)
	var tanah2: int = mgr2.get_total_item_count_for_test(_Blocks.TANAH)
	var resaved: Array[Dictionary] = mgr2.to_dict()
	mgr.queue_free(); mgr2.queue_free()

	if active2 != 3:
		return "Expected 3 valid restored drops (2 original + 1 clamped TANAH), got %d" % active2
	if batu2 != 12 or pick2 != 1 or tanah2 != 64:
		return "Restored counts mismatch: batu=%d pick=%d tanah=%d" % [batu2, pick2, tanah2]

	var found_pick: bool = false
	for d in resaved:
		if int(d.item_id) == _Items.BELIUNG_PUSAKA:
			found_pick = (int(d.rarity) == _Items.RARITY_PUSAKA and int(d.passive_id) == _Items.PASSIVE_BELIUNG_BARA)
		if float(d.age) < _DropMgr.PICKUP_DELAY:
			return "Restored drops must start with age >= PICKUP_DELAY, got %.3f" % float(d.age)
	if not found_pick:
		return "Gear rarity/passive lost during to_dict/from_dict roundtrip"
	return "OK"


func test_voxel_interactor_routes_break_drops_when_wired() -> String:
	var cm := MockChunkManager.new()
	var inv := _Inventory.new()
	var mgr := _DropMgr.new()
	var inter := _Interactor.new()
	inter.chunk_manager = cm
	inter.inventory = inv
	inter.dropped_item_manager = mgr
	add_child(cm)
	add_child(mgr)
	add_child(inter)

	# Break SEMAK_KERING -> must spawn TONGKAT + SERAT_ALAM 3D drops instead of direct inventory grant.
	inter._complete_break(Vector3i(4, 12, 4), _Blocks.SEMAK_KERING)
	if inv.count_item(_Items.TONGKAT) != 0 or inv.count_item(_Items.SERAT_ALAM) != 0:
		inter.queue_free(); mgr.queue_free(); cm.queue_free(); inv.free()
		return "SEMAK_KERING break must NOT directly add to inventory when dropped_item_manager is wired"
	if mgr.get_total_item_count_for_test(_Items.TONGKAT) != 1 or mgr.get_total_item_count_for_test(_Items.SERAT_ALAM) != 1:
		inter.queue_free(); mgr.queue_free(); cm.queue_free(); inv.free()
		return "SEMAK_KERING break must spawn 1 TONGKAT + 1 SERAT_ALAM drop"

	# Break normal block -> spawns 3D drop.
	inter._complete_break(Vector3i(6, 12, 4), _Blocks.BATU)
	if inv.count_item(_Blocks.BATU) != 0 or mgr.get_total_item_count_for_test(_Blocks.BATU) < 1:
		inter.queue_free(); mgr.queue_free(); cm.queue_free(); inv.free()
		return "Normal block break must spawn 3D drop when dropped_item_manager is wired"

	# Backward compatibility: when dropped_item_manager == null, direct inventory add is preserved.
	inter.dropped_item_manager = null
	inter._complete_break(Vector3i(8, 12, 4), _Blocks.TANAH)
	var direct_tanah: int = inv.count_item(_Blocks.TANAH)
	inter.queue_free(); mgr.queue_free(); cm.queue_free(); inv.free()

	if direct_tanah < 1:
		return "When dropped_item_manager is null, _complete_break must still add directly to inventory"
	return "OK"


func test_unloaded_chunk_suspends_drops_instead_of_falling_into_void() -> String:
	var cm := UnloadableChunkManager.new()
	cm.floor_y = 10
	cm.loaded = true
	var mgr := _DropMgr.new()
	mgr.chunk_manager = cm
	add_child(cm)
	add_child(mgr)

	# 1. Land a drop on solid ground, then unload its chunk -> must stay suspended, not fall into void.
	mgr.spawn_drop(Vector3i(4, 11, 4), _Blocks.BATU, 2)
	for _i in range(40):
		mgr.step_drops(0.05)

	var landed_y: float = float(mgr.to_dict()[0].pos[1])
	if landed_y < 11.10 or landed_y > 11.25:
		mgr.queue_free(); cm.queue_free()
		return "Drop failed to land before unload check, got y=%.3f" % landed_y

	cm.loaded = false
	for _j in range(40):
		mgr.step_drops(0.05)

	var suspended_y: float = float(mgr.to_dict()[0].pos[1])
	if absf(suspended_y - landed_y) > 0.05:
		mgr.queue_free(); cm.queue_free()
		return "Drop fell when chunk unloaded! landed_y=%.3f after_unload_y=%.3f" % [landed_y, suspended_y]

	# 2. Restore a drop via from_dict while its chunk is still unloaded -> must stay suspended until chunk loads.
	mgr.from_dict([{"item_id": _Blocks.TANAH, "count": 4, "pos": [4.5, 11.16, 4.5], "age": 1.0}])
	for _k in range(40):
		mgr.step_drops(0.05)

	var restored_y: float = float(mgr.to_dict()[0].pos[1])
	if absf(restored_y - 11.16) > 0.05:
		mgr.queue_free(); cm.queue_free()
		return "Restored drop fell in unloaded chunk! expected 11.16, got %.3f" % restored_y

	# Re-load chunk -> remains safely resting on ground.
	cm.loaded = true
	for _m in range(15):
		mgr.step_drops(0.05)
	var after_reload_y: float = float(mgr.to_dict()[0].pos[1])

	# 3. Verify real ChunkManager exposes is_chunk_loaded_at(wpos).
	var real_cm := _ChunkManager.new()
	add_child(real_cm)
	var has_api: bool = real_cm.has_method("is_chunk_loaded_at")
	var loaded_before: bool = bool(real_cm.call("is_chunk_loaded_at", Vector3i(4, 12, 4))) if has_api else true
	real_cm.ensure_chunk_sync(Vector2i.ZERO)
	var loaded_after: bool = bool(real_cm.call("is_chunk_loaded_at", Vector3i(4, 12, 4))) if has_api else false

	real_cm.queue_free(); mgr.queue_free(); cm.queue_free()

	if absf(after_reload_y - 11.16) > 0.05:
		return "Drop drifted after chunk reload: got %.3f" % after_reload_y
	if not has_api or loaded_before or not loaded_after:
		return "ChunkManager.is_chunk_loaded_at check failed: has_api=%s before=%s after=%s" % [str(has_api), str(loaded_before), str(loaded_after)]
	return "OK"


func test_cutout_and_translucent_block_drops_use_correct_materials() -> String:
	var mgr := _DropMgr.new()
	add_child(mgr)

	mgr.spawn_drop(Vector3i(0, 12, 0), _Blocks.DAUN_TROPIS, 1)
	mgr.spawn_drop(Vector3i(4, 12, 0), _Blocks.OBOR_BAMBU, 1)
	mgr.spawn_drop(Vector3i(8, 12, 0), _Blocks.KACA, 1)
	mgr.spawn_drop(Vector3i(12, 12, 0), _Blocks.BATU, 1)

	var mats_by_id: Dictionary = {}
	for s in mgr._slots:
		if bool(s.active):
			var mi: MeshInstance3D = s.mesh as MeshInstance3D
			mats_by_id[int(s.item_id)] = mi.material_override as StandardMaterial3D

	var daun_mat: StandardMaterial3D = mats_by_id.get(_Blocks.DAUN_TROPIS, null)
	var obor_mat: StandardMaterial3D = mats_by_id.get(_Blocks.OBOR_BAMBU, null)
	var kaca_mat: StandardMaterial3D = mats_by_id.get(_Blocks.KACA, null)
	var batu_mat: StandardMaterial3D = mats_by_id.get(_Blocks.BATU, null)
	mgr.queue_free()

	if daun_mat == null or daun_mat.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or daun_mat.cull_mode != BaseMaterial3D.CULL_DISABLED:
		return "DAUN_TROPIS drop must use TRANSPARENCY_ALPHA_SCISSOR + CULL_DISABLED"
	if obor_mat == null or obor_mat.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or obor_mat.cull_mode != BaseMaterial3D.CULL_DISABLED:
		return "OBOR_BAMBU drop must use TRANSPARENCY_ALPHA_SCISSOR + CULL_DISABLED"
	if kaca_mat == null or kaca_mat.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA or kaca_mat.cull_mode != BaseMaterial3D.CULL_DISABLED:
		return "KACA drop must use TRANSPARENCY_ALPHA + CULL_DISABLED"
	if batu_mat == null or batu_mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or batu_mat.cull_mode != BaseMaterial3D.CULL_BACK:
		return "Opaque BATU drop must remain TRANSPARENCY_DISABLED + CULL_BACK"
	return "OK"


func test_spawn_thrown_drop_flies_forward_and_delays_magnet_pickup() -> String:
	var cm := MockChunkManager.new()
	var inv := _Inventory.new()
	var player := Node3D.new()
	player.position = Vector3(4.5, 11.0, 4.5)
	var mgr := _DropMgr.new()
	mgr.chunk_manager = cm
	mgr.inventory = inv
	mgr.player_body = player
	add_child(cm); add_child(inv); add_child(player); add_child(mgr)

	mgr.spawn_thrown_drop(Vector3(4.5, 12.2, 3.8), Vector3(0.0, 0.0, -1.0), _Blocks.BATU, 5)
	var saved_now: Array = mgr.to_dict()
	var saved_age_nonneg: bool = saved_now.size() == 1 and float(saved_now[0].age) >= 0.0

	# Must NOT immediately suck back into player's bag within 0.5s of throwing.
	for _i in range(10):
		mgr.step_drops(0.05)
	var inv_mid: int = inv.count_item(_Blocks.BATU)
	var z_after_throw: float = float(mgr.to_dict()[0].pos[2]) if not mgr.to_dict().is_empty() else 999.0

	# Move player next to landed drop and step past throw grace period -> collects cleanly.
	player.position = Vector3(4.5, 11.0, z_after_throw)
	for _i in range(25):
		mgr.step_drops(0.05)
	var inv_after: int = inv.count_item(_Blocks.BATU)

	mgr.queue_free(); player.queue_free(); inv.free(); cm.queue_free()
	if not saved_age_nonneg:
		return "to_dict() must clamp thrown drop age >= 0.0, got %s" % str(saved_now)
	if inv_mid != 0 or z_after_throw >= 3.2:
		return "Thrown drop must travel forward and avoid instant re-pickup (inv_mid=%d, z=%.2f)" % [inv_mid, z_after_throw]
	if inv_after != 5:
		return "Thrown drop must be collectible after throw grace delay (got %d)" % inv_after
	return "OK"


func test_v14_open_door_non_solid_for_dropped_items() -> String:
	var _BlockMeta := preload("res://scripts/world/block_meta_store.gd")

	var cm := _ChunkManager.new()
	cm.world_seed = 1337
	var meta := _BlockMeta.new()
	cm.block_meta_store = meta
	var mgr := _DropMgr.new()
	mgr.chunk_manager = cm
	add_child(cm)
	add_child(meta)
	add_child(mgr)
	cm.ensure_chunk_sync(Vector2i(0, 0))

	var door_pos := Vector3i(4, 20, 4)
	cm.set_block_world(door_pos, _Blocks.PINTU_KAYU)
	meta.set_door(door_pos, false, 0, false)

	var closed_solid: bool = mgr._is_solid_at(door_pos)
	meta.toggle_door(door_pos)
	var open_solid: bool = mgr._is_solid_at(door_pos)

	mgr.queue_free()
	meta.queue_free()
	cm.queue_free()

	if not closed_solid:
		return "Closed PINTU_KAYU must be solid for DroppedItemManager._is_solid_at()"
	if open_solid:
		return "Open PINTU_KAYU must be non-solid for DroppedItemManager._is_solid_at()"
	return "OK"
