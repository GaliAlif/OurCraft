extends Node

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")
const _Save := preload("res://scripts/core/save_manager.gd")
const _ChunkManager := preload("res://scripts/world/chunk_manager.gd")
const _Inventory := preload("res://scripts/player/inventory.gd")
const _Skills := preload("res://scripts/player/skill_system.gd")
const _Survival := preload("res://scripts/survival/survival_stats.gd")
const _DayNight := preload("res://scripts/survival/day_night_cycle.gd")
const _Weather := preload("res://scripts/survival/weather_system.gd")


func test_atomic_save_and_load_roundtrip() -> String:
	var path: String = "user://worlds/test_m4_roundtrip.json"
	var inv = _Inventory.new()
	var sk = _Skills.new()
	var surv = _Survival.new()
	var dn = _DayNight.new()
	var wx = _Weather.new()
	var cm = _ChunkManager.new()
	add_child(cm)
	cm.world_seed = 4242
	cm.render_distance = 6
	cm.initialize_spawn()
	cm.set_block_world(Vector3i(4, 30, 4), _Blocks.MEJA_TEMPA)
	cm.set_block_world(Vector3i(5, 30, 4), _Blocks.API_UNGGUN)

	inv.add_item(_Blocks.PAPAN_KAYU, 15)
	inv.add_item(_Items.BELIUNG_PUSAKA, 1, _Items.RARITY_PUSAKA, _Items.PASSIVE_BELIUNG_BARA)
	inv.equip_from_slot(1)
	sk.add_xp(_Skills.SKILL_MENAMBANG, 120)
	surv.hp = 77.0
	surv.hunger = 64.0
	surv.thirst = 58.0
	surv.temperature = 61.0
	surv.stamina = 83.0
	dn.time_of_day = 0.72
	dn.day_count = 4
	wx.set_raining(true)

	var state: Dictionary = _Save.build_state_dict({
		"chunk_manager": cm,
		"inventory": inv,
		"skill_system": sk,
		"survival_stats": surv,
		"day_night": dn,
		"weather_system": wx,
		"player_pos": Vector3(12.5, 35.0, -4.5),
		"player_yaw": 1.25,
		"player_pitch": -0.3,
		"spawn_point": Vector3(8.5, 32.0, 8.5),
		"audio_volume": 0.65,
		"audio_muted": true,
	})
	var res: Dictionary = _Save.save_world(state, path)
	if not bool(res.ok):
		cm.queue_free(); inv.free(); sk.free(); surv.free(); dn.free(); wx.free()
		return "save_world failed: %s" % str(res)
	if FileAccess.file_exists(path + ".tmp"):
		cm.queue_free(); inv.free(); sk.free(); surv.free(); dn.free(); wx.free()
		return "Atomic save left .tmp file behind!"

	var loaded: Dictionary = _Save.load_world(path)
	if not bool(loaded.ok):
		cm.queue_free(); inv.free(); sk.free(); surv.free(); dn.free(); wx.free()
		return "load_world failed: %s" % str(loaded)

	var cm2 = _ChunkManager.new()
	var inv2 = _Inventory.new()
	var sk2 = _Skills.new()
	var surv2 = _Survival.new()
	var dn2 = _DayNight.new()
	var wx2 = _Weather.new()
	add_child(cm2)

	var applied: bool = _Save.apply_state_dict(loaded.data, {
		"chunk_manager": cm2,
		"inventory": inv2,
		"skill_system": sk2,
		"survival_stats": surv2,
		"day_night": dn2,
		"weather_system": wx2,
	})
	cm2.ensure_chunk_sync(Vector2i.ZERO)

	var ok_check: bool = (
		applied
		and cm2.world_seed == 4242
		and cm2.render_distance == 6
		and cm2.get_block_world(Vector3i(4, 30, 4)) == _Blocks.MEJA_TEMPA
		and cm2.get_block_world(Vector3i(5, 30, 4)) == _Blocks.API_UNGGUN
		and cm2.is_near_campfire(Vector3(5.5, 30.5, 4.5))
		and inv2.count_item(_Blocks.PAPAN_KAYU) == 15
		and int(inv2.get_equipment("pickaxe").block_id) == _Items.BELIUNG_PUSAKA
		and int(inv2.get_equipment("pickaxe").rarity) == _Items.RARITY_PUSAKA
		and int(inv2.get_equipment("pickaxe").passive_id) == _Items.PASSIVE_BELIUNG_BARA
		and sk2.get_level(_Skills.SKILL_MENAMBANG) == sk.get_level(_Skills.SKILL_MENAMBANG)
		and is_equal_approx(surv2.hp, 77.0)
		and is_equal_approx(dn2.time_of_day, 0.72)
		and dn2.day_count == 4
		and wx2.is_raining()
	)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	cm.queue_free(); cm2.queue_free()
	inv.free(); inv2.free(); sk.free(); sk2.free()
	surv.free(); surv2.free(); dn.free(); dn2.free(); wx.free(); wx2.free()

	if not ok_check:
		return "Roundtrip state mismatch after load"
	return "OK"


func test_corrupted_json_returns_error_safely() -> String:
	var path: String = "user://worlds/test_m4_corrupt.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://worlds"))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{bad truncated json...")
	f.close()

	var loaded: Dictionary = _Save.load_world(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if bool(loaded.ok):
		return "Corrupted JSON must return ok == false"
	return "OK"


func test_chunk_manager_reset_world_drains_workers_and_applies_deltas() -> String:
	var cm = _ChunkManager.new()
	add_child(cm)
	cm.world_seed = 1337
	cm.render_distance = 3
	cm.initialize_spawn()
	# Trigger async worker tasks
	for _i in range(5):
		cm._process(0.016)

	var idx: int = _Math.local_to_index(4, 30, 4)
	cm.reset_world(9001, {"0,0": {str(idx): _Blocks.MEJA_TEMPA}}, [[5, 30, 5]])
	cm.ensure_chunk_sync(Vector2i.ZERO)
	# Process extra frames to confirm no stale seed-1337 meshes/chunks bleed in
	for _j in range(5):
		cm._process(0.016)

	var got_seed: int = cm.world_seed
	var got_block: int = cm.get_block_world(Vector3i(4, 30, 4))
	var has_forge: bool = cm.has_block_near(Vector3(4.5, 30.5, 4.5), _Blocks.MEJA_TEMPA, 4)
	cm.set_render_distance(99)
	var clamped_hi: int = cm.render_distance
	cm.set_render_distance(1)
	var clamped_lo: int = cm.render_distance
	cm.queue_free()

	if got_seed != 9001:
		return "Expected seed 9001, got %d" % got_seed
	if got_block != _Blocks.MEJA_TEMPA:
		return "Expected saved delta MEJA_TEMPA restored, got %d" % got_block
	if not has_forge:
		return "Expected has_block_near to find MEJA_TEMPA"
	if clamped_hi != 8 or clamped_lo != 3:
		return "Expected render_distance clamped to 3..8, got hi=%d lo=%d" % [clamped_hi, clamped_lo]
	return "OK"


func test_main_scene_save_load_new_world_flow() -> String:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		return "Failed to load main.tscn"
	var main_node: Node = packed.instantiate()
	main_node.set("auto_load_on_ready", false)
	add_child(main_node)
	if not main_node.is_node_ready():
		main_node._ready()

	var tmp_path: String = "user://worlds/test_m4_main_flow.json"
	var cm: Node = main_node.get_node("ChunkManager")
	var inv: Node = main_node.get_node("Player/Inventory")
	var sk: Node = main_node.get_node("Player/SkillSystem")
	var audio: Node = main_node.get_node("AudioManager")
	if sk == null or audio == null:
		main_node.queue_free()
		return "Missing SkillSystem or AudioManager in main.tscn"

	cm.set_block_world(Vector3i(6, 30, 6), _Blocks.MEJA_TEMPA)
	inv.add_item(_Items.BELIUNG_PUSAKA, 1, _Items.RARITY_PUSAKA, _Items.PASSIVE_BELIUNG_BARA)
	inv.equip_from_slot(0)
	sk.add_xp(_Skills.SKILL_MENAMBANG, 95)

	var saved_ok: bool = main_node.save_current_world(tmp_path)
	main_node.start_new_world(7777)
	var after_new_seed: int = int(cm.world_seed)
	var after_new_pick: int = int(inv.get_equipment("pickaxe").block_id)
	var after_new_lv: int = int(sk.get_level(_Skills.SKILL_MENAMBANG))

	var loaded_ok: bool = main_node.load_saved_world(tmp_path)
	cm.ensure_chunk_sync(Vector2i.ZERO)
	var restored_block: int = int(cm.get_block_world(Vector3i(6, 30, 6)))
	var restored_pick: int = int(inv.get_equipment("pickaxe").block_id)
	var restored_rarity: int = int(inv.get_equipment("pickaxe").rarity)
	var restored_lv: int = int(sk.get_level(_Skills.SKILL_MENAMBANG))

	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
	main_node.queue_free()

	if not saved_ok or not loaded_ok:
		return "save_current_world or load_saved_world failed"
	if after_new_seed != 7777 or after_new_pick != _Blocks.UDARA or after_new_lv != 1:
		return "start_new_world did not cleanly reset world/gear/skills"
	if restored_block != _Blocks.MEJA_TEMPA or restored_pick != _Items.BELIUNG_PUSAKA or restored_rarity != _Items.RARITY_PUSAKA or restored_lv < 2:
		return "load_saved_world did not restore delta/gear/skill state"
	return "OK"


func test_corrupt_field_types_and_invalid_ids_handled_safely() -> String:
	var path: String = "user://worlds/test_m4_bad_types.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://worlds"))
	var bad_version := FileAccess.open(path, FileAccess.WRITE)
	bad_version.store_string('{"version": "not_a_number"}')
	bad_version.close()
	var res_v: Dictionary = _Save.load_world(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if bool(res_v.ok):
		return "String version must fail load_world safely"

	# Non-numeric delta values & campfire entries must be skipped without crashing or erasing to UDARA
	var cm = _ChunkManager.new()
	var inv = _Inventory.new()
	add_child(cm)
	cm.reset_world(1337, {
		"0,0": {"256": "oops", "257": null, "258": _Blocks.PAPAN_KAYU}
	}, [["bad", 10, 2], [3, 30, 3]])
	cm.ensure_chunk_sync(Vector2i.ZERO)
	var b258: int = cm.get_block_world(Vector3i(2, 1, 0))
	var d_snap: Dictionary = cm.get_delta_snapshot()

	inv.from_dict({
		"slots": [
			{"block_id": 999, "count": 5, "rarity": 0, "passive_id": 0},
			{"block_id": -3, "count": 2, "rarity": 0, "passive_id": 0},
			{"block_id": _Blocks.BATU, "count": 4, "rarity": 0, "passive_id": 0},
		]
	})
	var bad_slot0: int = int(inv.get_slot(0).block_id)
	var bad_slot1: int = int(inv.get_slot(1).block_id)
	var good_slot2: int = int(inv.get_slot(2).block_id)
	cm.queue_free(); inv.free()

	if b258 != _Blocks.PAPAN_KAYU:
		return "Valid delta 258 should still apply"
	if d_snap.has("0,0") and (d_snap["0,0"].has("256") or d_snap["0,0"].has("257")):
		return "Non-numeric delta entries must NOT be stored as UDARA"
	if bad_slot0 != _Blocks.UDARA or bad_slot1 != _Blocks.UDARA or good_slot2 != _Blocks.BATU:
		return "Out-of-range block_id in Inventory.from_dict must be rejected"
	return "OK"


func test_world_reset_clears_block_physics_queues() -> String:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var main_node: Node = packed.instantiate()
	main_node.set("auto_load_on_ready", false)
	add_child(main_node)
	if not main_node.is_node_ready():
		main_node._ready()

	var phys: Node = main_node.get_node("BlockPhysics")
	var cm: Node = main_node.get_node("ChunkManager")
	cm.set_block_world(Vector3i(7, 35, 7), _Blocks.PASIR)
	cm.set_block_world(Vector3i(7, 34, 7), _Blocks.UDARA)
	phys.on_block_broken(Vector3i(7, 34, 7), _Blocks.BATU)
	var queued_before: int = phys.get_pending_count()
	main_node.start_new_world(5555)
	var queued_after: int = phys.get_pending_count()
	main_node.queue_free()

	if queued_before <= 0:
		return "Expected falling block queued before reset"
	if queued_after != 0:
		return "start_new_world must clear BlockPhysics queues, got %d" % queued_after
	return "OK"
