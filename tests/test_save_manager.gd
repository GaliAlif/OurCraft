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


func test_main_scene_v11_station_effects_and_collapse_wiring() -> String:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		return "Failed to load main.tscn"
	var main_node: Node = packed.instantiate()
	main_node.set("auto_load_on_ready", false)
	add_child(main_node)
	if not main_node.is_node_ready():
		main_node._ready()

	var stations: Node = main_node.get_node_or_null("StationStore")
	var fx: Node = main_node.get_node_or_null("EffectsManager")
	var cm: Node = main_node.get_node_or_null("ChunkManager")
	var inter: Node = main_node.get_node_or_null("Player/VoxelInteractor")
	var hud: Node = main_node.get_node_or_null("Hud")
	if hud != null and not hud.is_node_ready():
		hud._ready()
	var phys: Node = main_node.get_node_or_null("BlockPhysics")
	var inv: Node = main_node.get_node_or_null("Player/Inventory")
	if stations == null or fx == null:
		main_node.queue_free()
		return "main.tscn must mount StationStore and EffectsManager"
	if cm.station_store != stations or inter.station_store != stations or hud.station_store != stations:
		main_node.queue_free()
		return "station_store must be wired into ChunkManager, VoxelInteractor, and Hud"

	var em_cut: Material = cm.emissive_cutout_material
	if not (em_cut is StandardMaterial3D):
		main_node.queue_free()
		return "ChunkManager.emissive_cutout_material must be a StandardMaterial3D"
	var em_cut_std := em_cut as StandardMaterial3D
	if not em_cut_std.emission_enabled or em_cut_std.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		main_node.queue_free()
		return "emissive_cutout_material must enable emission and TRANSPARENCY_ALPHA_SCISSOR"

	var refs: Dictionary = main_node._world_refs()
	if not refs.has("station_store") or refs["station_store"] != stations:
		main_node.queue_free()
		return "_world_refs() must include station_store"

	# Verify StationStore save/reset/load roundtrip via main.gd
	var chest_pos := Vector3i(4, 30, 5)
	var furnace_pos := Vector3i(5, 30, 5)
	var tmp_path: String = "user://worlds/test_v11_stations_main.json"
	inv.clear_all()
	inv.add_item(_Blocks.BATU, 6)
	inv.add_item(_Blocks.BIJIH_TEMBAGA, 2)
	stations.transfer_inv_to_chest(chest_pos, inv, 0)
	stations.insert_furnace_input(furnace_pos, inv, 1)
	var saved_ok: bool = main_node.save_current_world(tmp_path)
	main_node.start_new_world(8888)
	var cleared_after_new: bool = (not stations.is_chest_nonempty(chest_pos)) and (not stations.is_furnace_nonempty(furnace_pos))
	var loaded_ok: bool = main_node.load_saved_world(tmp_path)
	var chest_restored: bool = int(stations.get_chest_slots(chest_pos)[0].id) == _Blocks.BATU and int(stations.get_chest_slots(chest_pos)[0].count) == 6
	var furnace_restored: bool = int(stations.get_furnace(furnace_pos).input_id) == _Blocks.BIJIH_TEMBAGA and int(stations.get_furnace(furnace_pos).input_cnt) == 2
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))

	var panel_signals_ok: bool = (
		inter.chest_opened.is_connected(hud.open_chest_panel)
		and inter.furnace_opened.is_connected(hud.open_furnace_panel)
		and inter.forge_opened.is_connected(hud.open_forge_panel)
	)

	# Verify SEMAK_KERING collapse drop mapping in non-creative mode (routed via DroppedItemManager when mounted)
	inv.clear_all()
	inv.set_creative_mode(false)
	var dm: Node = main_node.get_node_or_null("DroppedItemManager")
	if dm != null and dm.has_method("reset_all"):
		dm.reset_all()
	phys.blocks_harvested.emit(_Blocks.SEMAK_KERING, 2)
	var sticks: int = inv.count_item(_Items.TONGKAT) + (int(dm.get_total_item_count_for_test(_Items.TONGKAT)) if dm != null else 0)
	var fibers: int = inv.count_item(_Items.SERAT_ALAM) + (int(dm.get_total_item_count_for_test(_Items.SERAT_ALAM)) if dm != null else 0)
	var bush_items: int = inv.count_item(_Blocks.SEMAK_KERING) + (int(dm.get_total_item_count_for_test(_Blocks.SEMAK_KERING)) if dm != null else 0)

	# Verify HUD -> EffectsManager signal wiring
	hud.forge_started.emit(Vector3i(2, 30, 2), _Items.BELIUNG_BATU, _Items.RARITY_LANGKA)
	var forge_active: bool = bool(fx.is_forge_anim_active_for_test())
	hud.chest_panel_toggled.emit(chest_pos, true)
	fx._process(0.25)
	var lid_angle: float = float(fx.get_chest_lid_angle_for_test())

	main_node.queue_free()

	if not panel_signals_ok:
		return "VoxelInteractor station panel signals must be connected to Hud"
	if not saved_ok or not loaded_ok:
		return "save/load failed for v1.1 station roundtrip"
	if not cleared_after_new:
		return "start_new_world must clear StationStore"
	if not chest_restored or not furnace_restored:
		return "StationStore chest/furnace did not survive main.gd save/load roundtrip"
	if sticks != 2 or fibers != 2 or bush_items != 0:
		return "SEMAK_KERING collapse must grant TONGKAT+SERAT_ALAM, got sticks=%d fibers=%d bush=%d" % [sticks, fibers, bush_items]
	if not forge_active:
		return "hud.forge_started must trigger EffectsManager.trigger_forge_anim"
	if lid_angle >= -0.5:
		return "hud.chest_panel_toggled must open EffectsManager chest lid, got %.3f" % lid_angle
	return "OK"


func test_main_world_load_and_new_world_reset_fx_and_hud_state() -> String:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		return "Failed to load main.tscn"
	var main_node: Node = packed.instantiate()
	main_node.set("auto_load_on_ready", false)
	add_child(main_node)
	if not main_node.is_node_ready():
		main_node._ready()

	var fx: Node = main_node.get_node_or_null("EffectsManager")
	var hud: Node = main_node.get_node_or_null("Hud")
	var inv: Node = main_node.get_node_or_null("Player/Inventory")
	if hud != null and not hud.is_node_ready():
		hud._ready()

	var tmp_path: String = "user://worlds/test_v11_reset_fx_hud.json"
	inv.clear_all()
	var saved_ok: bool = main_node.save_current_world(tmp_path)

	# Dirty HUD & FX state before start_new_world().
	inv.add_item(_Blocks.BATU, 3)
	inv.add_item(_Items.TONGKAT, 2)
	hud.open_forge_panel(Vector3i(2, 30, 2))
	hud._swap_source = 3
	hud._on_craft_recipe_pressed("beliung_batu")
	hud._process(0.10)
	hud._pending_forge_deliveries.append({"id": _Items.BELIUNG_PUSAKA, "count": 1, "rarity": _Items.RARITY_PUSAKA, "passive_id": 0})
	fx.set_chest_lid_open(Vector3i(4, 30, 5), true)
	fx._process(0.10)

	main_node.start_new_world(9001)
	var new_ok: bool = (
		not hud.is_bag_open()
		and hud.get_active_forge_progress_for_test() == 0.0
		and hud._pending_forge_deliveries.is_empty()
		and inv.count_item(_Items.BELIUNG_PUSAKA) == 0
		and not fx.is_forge_anim_active_for_test()
		and is_zero_approx(fx.get_chest_lid_angle_for_test())
		and not (fx.get_node("ChestLidPivot") as Node3D).visible
	)

	# Dirty HUD & FX state again before load_saved_world().
	inv.add_item(_Blocks.BATU, 3)
	inv.add_item(_Items.TONGKAT, 2)
	hud.open_forge_panel(Vector3i(3, 30, 3))
	hud._swap_source = 2
	hud._on_craft_recipe_pressed("beliung_batu")
	hud._process(0.10)
	hud._pending_forge_deliveries.append({"id": _Items.BELIUNG_PUSAKA, "count": 1, "rarity": _Items.RARITY_PUSAKA, "passive_id": 0})
	fx.set_chest_lid_open(Vector3i(4, 30, 5), true)
	fx._process(0.10)

	var loaded_ok: bool = main_node.load_saved_world(tmp_path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
	var load_ok: bool = (
		loaded_ok
		and not hud.is_bag_open()
		and hud.get_active_forge_progress_for_test() == 0.0
		and hud._pending_forge_deliveries.is_empty()
		and inv.count_item(_Items.BELIUNG_PUSAKA) == 0
		and not fx.is_forge_anim_active_for_test()
		and is_zero_approx(fx.get_chest_lid_angle_for_test())
		and not (fx.get_node("ChestLidPivot") as Node3D).visible
	)

	main_node.queue_free()
	if not saved_ok:
		return "save_current_world failed"
	if not new_ok:
		return "start_new_world failed to reset EffectsManager / HudController bag & forge state"
	if not load_ok:
		return "load_saved_world failed to reset EffectsManager / HudController bag & forge state"
	return "OK"


func test_drops_save_load_roundtrip_and_old_save_compat() -> String:
	var drop_script: GDScript = load("res://scripts/world/dropped_item_manager.gd") as GDScript
	if drop_script == null:
		return "Failed to load dropped_item_manager.gd"
	var path: String = "user://worlds/test_v12_drops_roundtrip.json"
	var dm: Node = drop_script.new()
	add_child(dm)
	dm.spawn_drop(Vector3i(4, 20, 4), _Blocks.BATU, 9)
	dm.spawn_drop(Vector3i(7, 20, 4), _Items.BELIUNG_PUSAKA, 1, _Items.RARITY_PUSAKA, _Items.PASSIVE_BELIUNG_BARA)

	var state: Dictionary = _Save.build_state_dict({
		"dropped_item_manager": dm,
	})
	if not state.has("drops") or not (state["drops"] is Array) or (state["drops"] as Array).size() != 2:
		dm.queue_free()
		return "build_state_dict must include 2 serialized drops when dropped_item_manager is provided"

	var save_res: Dictionary = _Save.save_world(state, path)
	if not bool(save_res.ok):
		dm.queue_free()
		return "save_world failed: %s" % str(save_res)

	var loaded: Dictionary = _Save.load_world(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not bool(loaded.ok):
		dm.queue_free()
		return "load_world failed: %s" % str(loaded)

	var dm2: Node = drop_script.new()
	add_child(dm2)
	var applied: bool = _Save.apply_state_dict(loaded.data, {
		"dropped_item_manager": dm2,
	})
	var roundtrip_ok: bool = (
		applied
		and dm2.get_active_drop_count_for_test() == 2
		and dm2.get_total_item_count_for_test(_Blocks.BATU) == 9
		and dm2.get_total_item_count_for_test(_Items.BELIUNG_PUSAKA) == 1
	)

	# Backward compatibility: older save lacking "drops" key must load cleanly and clear existing drops.
	var old_state: Dictionary = _Save.build_state_dict({})
	if old_state.has("drops"):
		dm.queue_free(); dm2.queue_free()
		return "build_state_dict without dropped_item_manager should omit optional 'drops' key"
	var old_applied: bool = _Save.apply_state_dict(old_state, {
		"dropped_item_manager": dm2,
	})
	var cleared_ok: bool = old_applied and dm2.get_active_drop_count_for_test() == 0

	dm.queue_free(); dm2.queue_free()
	if not roundtrip_ok:
		return "DroppedItemManager state failed save/load roundtrip"
	if not cleared_ok:
		return "Old save lacking 'drops' must apply cleanly and reset DroppedItemManager"
	return "OK"


func test_apply_state_restores_drops_after_chunk_collision_loaded() -> String:
	var drop_script: GDScript = load("res://scripts/world/dropped_item_manager.gd") as GDScript
	if drop_script == null:
		return "Failed to load dropped_item_manager.gd"
	var cm := _ChunkManager.new()
	var dm: Node = drop_script.new()
	dm.chunk_manager = cm
	var player := CharacterBody3D.new()
	add_child(cm)
	add_child(player)
	add_child(dm)
	cm.world_seed = 1337
	cm.ensure_chunk_sync(Vector2i.ZERO)
	cm.set_block_world(Vector3i(4, 30, 4), _Blocks.BATU)
	cm.set_block_world(Vector3i(4, 31, 4), _Blocks.UDARA)

	var state: Dictionary = _Save.build_state_dict({
		"chunk_manager": cm,
		"player_pos": Vector3(4.5, 32.0, 4.5),
		"spawn_point": Vector3(4.5, 32.0, 4.5),
	})
	state["drops"] = [
		{"item_id": _Blocks.BATU, "count": 5, "rarity": 0, "passive_id": 0, "pos": [4.5, 31.16, 4.5], "age": 1.0},
	]

	var applied: bool = _Save.apply_state_dict(state, {
		"chunk_manager": cm,
		"player_body": player,
		"dropped_item_manager": dm,
	})
	var resting_immediately: bool = applied and dm.get_active_drop_count_for_test() == 1 and bool(dm._slots[0].resting)
	dm.step_drops(0.5)
	var y_after: float = float(dm.to_dict()[0].pos[1]) if dm.get_active_drop_count_for_test() == 1 else -999.0

	dm.queue_free(); player.queue_free(); cm.queue_free()

	if not resting_immediately:
		return "apply_state_dict must restore drops AFTER ensure_chunk_collision_at so grounded drops start resting"
	if absf(y_after - 31.16) > 0.05:
		return "Restored drop fell instead of resting on solid voxel after reload: got y=%.3f" % y_after
	return "OK"


func test_main_scene_mounts_wires_drops_and_interactive_fx() -> String:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		return "Failed to load main.tscn"
	var main_node: Node = packed.instantiate()
	main_node.set("auto_load_on_ready", false)
	add_child(main_node)
	if not main_node.is_node_ready():
		main_node._ready()

	var dm: Node = main_node.get_node_or_null("DroppedItemManager")
	var cm: Node = main_node.get_node_or_null("ChunkManager")
	var inv: Node = main_node.get_node_or_null("Player/Inventory")
	var player: Node = main_node.get_node_or_null("Player")
	var inter: Node = main_node.get_node_or_null("Player/VoxelInteractor")
	var fx: Node = main_node.get_node_or_null("EffectsManager")
	var hud: Node = main_node.get_node_or_null("Hud")
	if hud != null and not hud.is_node_ready():
		hud._ready()

	if dm == null:
		main_node.queue_free()
		return "main.tscn must mount DroppedItemManager"
	var wired_ok: bool = (
		dm.chunk_manager == cm
		and dm.inventory == inv
		and dm.player_body == player
		and inter.dropped_item_manager == dm
	)
	var refs: Dictionary = main_node._world_refs()
	var refs_ok: bool = refs.has("dropped_item_manager") and refs["dropped_item_manager"] == dm

	# Save/load roundtrip and start_new_world() reset for drops via main.gd.
	var tmp_path: String = "user://worlds/test_v12_main_drops.json"
	dm.reset_all()
	dm.spawn_drop(Vector3i(4, 30, 4), _Blocks.BATU, 7)
	var saved_ok: bool = main_node.save_current_world(tmp_path)
	main_node.start_new_world(9123)
	var cleared_on_new: bool = int(dm.get_active_drop_count_for_test()) == 0
	var loaded_ok: bool = main_node.load_saved_world(tmp_path)
	var restored_drops: int = int(dm.get_total_item_count_for_test(_Blocks.BATU))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))

	# Block placement puff reuses burst pool (cap == 6).
	fx.reset_all()
	inter.block_placed.emit(_Blocks.PAPAN_KAYU, Vector3i(5, 30, 5))
	var puff_emitted: bool = false
	for ch in fx.get_children():
		if ch is CPUParticles3D and ch.name.begins_with("BurstEmitter") and (ch as CPUParticles3D).emitting:
			puff_emitted = true
			break
	var burst_cap_ok: bool = int(fx.get_burst_pool_size_for_test()) == 6

	# Micro camera-recoil nudge on block_mined decays smoothly back to base pitch without drifting _pitch.
	var cam: Camera3D = player.get_node("Camera3D") as Camera3D
	player.set("_pitch", 0.25)
	cam.rotation.x = 0.25
	inter.block_mined.emit(_Blocks.BATU, Vector3i(5, 30, 6))
	main_node._process(0.016)
	var kicked_rot: float = cam.rotation.x
	var kick_delta: float = kicked_rot - 0.25
	for _i in range(20):
		main_node._process(0.02)
	var settled_rot: float = cam.rotation.x
	var pitch_unchanged: bool = is_equal_approx(float(player.get("_pitch")), 0.25)

	# Drop pickup triggers medallion pulse on HUD.
	dm.item_picked_up.emit(_Blocks.BATU, 1)
	var med_pulsed: bool = hud._control_pop_tweens.has(hud._dock_bag_medallion.get_instance_id())

	main_node.queue_free()
	if not wired_ok:
		return "DroppedItemManager exports or VoxelInteractor.dropped_item_manager not wired"
	if not refs_ok:
		return "main.gd:_world_refs() must include 'dropped_item_manager'"
	if not saved_ok or not loaded_ok or not cleared_on_new or restored_drops != 7:
		return "main.gd drop save/new/load failed (saved=%s, loaded=%s, cleared=%s, restored=%d)" % [str(saved_ok), str(loaded_ok), str(cleared_on_new), restored_drops]
	if not puff_emitted or not burst_cap_ok:
		return "interactor.block_placed must trigger EffectsManager.spawn_place_puff within pool cap 6"
	if not (kick_delta > 0.002 and kick_delta <= 0.019) or not is_equal_approx(settled_rot, 0.25) or not pitch_unchanged:
		return "Camera recoil must nudge smoothly and settle to _pitch without drift (delta=%.4f, settled=%.4f, pitch_ok=%s)" % [kick_delta, settled_rot, str(pitch_unchanged)]
	if not med_pulsed:
		return "dropped_item_manager.item_picked_up must pulse HUD dock medallion"
	return "OK"


class _MockDeadFlagPlayer extends CharacterBody3D:
	var is_dead: bool = false
	var _spawn_point: Vector3 = Vector3.ZERO
	var _pitch: float = 0.0
	var _ready_for_physics: bool = false


func test_save_load_preserves_bed_spawn_mobs_and_oxygen_with_v1_2_compat() -> String:
	var _MobMgr := preload("res://scripts/entities/mob_manager.gd")
	var _MobReg := preload("res://scripts/entities/mob_registry.gd")

	var cm := _ChunkManager.new()
	var surv := _Survival.new()
	var mobs: Node3D = _MobMgr.new()
	var player := CharacterBody3D.new()
	mobs.chunk_manager = cm
	mobs.auto_spawn_enabled = false
	add_child(cm); add_child(surv); add_child(mobs); add_child(player)

	cm.world_seed = 2026
	cm.render_distance = 3
	cm.ensure_chunk_sync(Vector2i.ZERO)
	# Prepare safe bed spot at (6, 30, 6) and safe mob spot at (8.5, 31.0, 8.5).
	cm.set_block_world(Vector3i(6, 29, 6), _Blocks.BATU)
	cm.set_block_world(Vector3i(6, 30, 6), _Blocks.TIKAR_TIDUR)
	cm.set_block_world(Vector3i(6, 31, 6), _Blocks.UDARA)
	cm.set_block_world(Vector3i(6, 32, 6), _Blocks.UDARA)
	cm.set_bed_spawn(Vector3i(6, 30, 6))

	cm.set_block_world(Vector3i(8, 30, 8), _Blocks.BATU)
	cm.set_block_world(Vector3i(8, 31, 8), _Blocks.UDARA)
	cm.set_block_world(Vector3i(8, 32, 8), _Blocks.UDARA)
	var mid: int = mobs.spawn_mob(_MobReg.HANTU_RIMBA, Vector3(8.5, 31.0, 8.5))
	mobs.damage_mob(mid, 15.0, Vector3.ZERO) # 36.0 -> 21.0
	surv.oxygen = 42.5

	var state: Dictionary = _Save.build_state_dict({
		"chunk_manager": cm,
		"survival_stats": surv,
		"mob_manager": mobs,
		"player_body": player,
		"player_pos": Vector3(6.5, 31.0, 6.5),
		"spawn_point": Vector3(2.5, 35.0, 2.5),
	})

	var has_keys: bool = state.has("bed_spawn") and state.has("mobs")

	var cm2 := _ChunkManager.new()
	var surv2 := _Survival.new()
	var mobs2: Node3D = _MobMgr.new()
	var player2 := _MockDeadFlagPlayer.new()
	player2.is_dead = true
	mobs2.chunk_manager = cm2
	mobs2.auto_spawn_enabled = false
	add_child(cm2); add_child(surv2); add_child(mobs2); add_child(player2)

	var applied: bool = _Save.apply_state_dict(state, {
		"chunk_manager": cm2,
		"survival_stats": surv2,
		"mob_manager": mobs2,
		"player_body": player2,
	})
	var dead_after_load: bool = player2.is_dead
	var restored_oxy: float = surv2.oxygen
	var restored_bed_snap: Array = cm2.get_bed_spawn_snapshot()
	var fallback := Vector3(2.5, 35.0, 2.5)
	var respawn_clear: Vector3 = cm2.get_respawn_position(fallback)

	# Obstruct headroom above bed -> must fall back cleanly to default spawn.
	cm2.set_block_world(Vector3i(6, 31, 6), _Blocks.BATU)
	var respawn_blocked: Vector3 = cm2.get_respawn_position(fallback)

	# Restored mob survives in loaded chunk.
	var mob_count_after_load: int = mobs2.get_active_mob_count()
	var mob_snap: Array = mobs2.to_dict()
	var mob_hp_ok: bool = mob_snap.size() == 1 and int(mob_snap[0].kind) == _MobReg.HANTU_RIMBA and is_equal_approx(float(mob_snap[0].hp), 21.0)
	mobs2.step_simulation(0.1, Vector3(6.5, 31.0, 6.5), true, false)
	var mob_survived_step: bool = mobs2.get_active_mob_count() == 1

	# v1.2 backward-compatibility: save without "bed_spawn", "mobs", or "oxygen".
	var v12_state: Dictionary = state.duplicate(true)
	v12_state.erase("bed_spawn")
	v12_state.erase("mobs")
	(v12_state["player"]["stats"] as Dictionary).erase("oxygen")
	var applied_v12: bool = _Save.apply_state_dict(v12_state, {
		"chunk_manager": cm2,
		"survival_stats": surv2,
		"mob_manager": mobs2,
		"player_body": player2,
	})
	var v12_oxy: float = surv2.oxygen
	var v12_mobs: int = mobs2.get_active_mob_count()
	var v12_bed: Array = cm2.get_bed_spawn_snapshot()

	cm.queue_free(); surv.free(); mobs.queue_free(); player.queue_free()
	cm2.queue_free(); surv2.free(); mobs2.queue_free(); player2.queue_free()

	if not has_keys:
		return "build_state_dict must include 'bed_spawn' and 'mobs' keys"
	if not applied or not is_equal_approx(restored_oxy, 42.5):
		return "Failed to restore oxygen (applied=%s, oxy=%.2f)" % [str(applied), restored_oxy]
	if dead_after_load:
		return "apply_state_dict must reset player.is_dead to false on load"
	if restored_bed_snap != [6, 30, 6] or not respawn_clear.is_equal_approx(Vector3(6.5, 31.05, 6.5)):
		return "Bed spawn failed roundtrip (snap=%s, pos=%s)" % [str(restored_bed_snap), str(respawn_clear)]
	if not respawn_blocked.is_equal_approx(fallback):
		return "Obstructed bed headroom must fall back to default spawn (got %s)" % str(respawn_blocked)
	if mob_count_after_load != 1 or not mob_hp_ok or not mob_survived_step:
		return "Restored mob failed (count=%d, hp_ok=%s, survived=%s)" % [mob_count_after_load, str(mob_hp_ok), str(mob_survived_step)]
	if not applied_v12 or not is_equal_approx(v12_oxy, 100.0) or v12_mobs != 0 or not v12_bed.is_empty():
		return "v1.2 compat load failed (applied=%s, oxy=%.2f, mobs=%d, bed=%s)" % [str(applied_v12), v12_oxy, v12_mobs, str(v12_bed)]
	return "OK"


func test_main_scene_mounts_and_wires_v1_3_combat_sleep_death_and_mobs() -> String:
	var _MobReg := preload("res://scripts/entities/mob_registry.gd")
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		return "Failed to load main.tscn"
	var main_node: Node = packed.instantiate()
	main_node.set("auto_load_on_ready", false)
	add_child(main_node)
	if not main_node.is_node_ready():
		main_node._ready()

	var mobs: Node = main_node.get_node_or_null("MobManager")
	var cm: Node = main_node.get_node_or_null("ChunkManager")
	var dn: Node = main_node.get_node_or_null("DayNightCycle")
	var player: Node = main_node.get_node_or_null("Player")
	var surv: Node = main_node.get_node_or_null("Player/SurvivalStats")
	var inv: Node = main_node.get_node_or_null("Player/Inventory")
	var inter: Node = main_node.get_node_or_null("Player/VoxelInteractor")
	var dm: Node = main_node.get_node_or_null("DroppedItemManager")
	var hud: Node = main_node.get_node_or_null("Hud")
	if hud != null and not hud.is_node_ready():
		hud._ready()

	if mobs == null:
		main_node.queue_free()
		return "main.tscn must mount MobManager"

	var wired_ok: bool = (
		mobs.chunk_manager == cm
		and mobs.day_night == dn
		and mobs.player_body == player
		and mobs.survival_stats == surv
		and inter.mob_manager == mobs
		and inter.day_night == dn
		and bool(player.death_screen_enabled)
		and main_node._world_refs().get("mob_manager", null) == mobs
	)

	# 1. Mob attack with shield blocking deals reduced damage & knockback.
	surv.hp = 100.0
	surv.invuln_timer = 0.0
	player.velocity = Vector3.ZERO
	player.is_blocking = true
	mobs.mob_attacked_player.emit(_MobReg.HANTU_RIMBA, 10.0, Vector3(0.0, 2.0, -5.0))
	var hp_blocked: float = surv.hp
	var kb_z_blocked: float = player.velocity.z
	player.is_blocking = false

	# 2. Mob death spawns drop in DroppedItemManager.
	dm.reset_all()
	mobs.mob_died.emit(_MobReg.HANTU_RIMBA, Vector3(6.5, 30.0, 6.5), [{"item_id": _Blocks.BLOK_TULANG, "count": 1}])
	var drop_count: int = int(dm.get_total_item_count_for_test(_Blocks.BLOK_TULANG))

	# 3. Sleep skips to morning and heals +30 HP & 100 stamina.
	dn.time_of_day = 0.85
	dn.day_count = 2
	surv.hp = 50.0
	surv.stamina = 20.0
	inter.sleep_requested.emit(Vector3i(6, 30, 6))
	var slept_ok: bool = is_equal_approx(dn.time_of_day, 0.25) and dn.day_count == 3 and is_equal_approx(surv.hp, 80.0) and is_equal_approx(surv.stamina, 100.0)

	# 4. Player death opens HUD death screen; respawn_confirmed(true) drops bag at death pos.
	inv.clear_all()
	inv.add_item(_Blocks.BATU, 4)
	dm.reset_all()
	player.position = Vector3(10.5, 32.0, 10.5)
	player.player_died.emit("Hantu Rimba")
	var death_shown: bool = hud.is_death_screen_open()
	hud.respawn_confirmed.emit(true)
	var dropped_on_death: int = int(dm.get_total_item_count_for_test(_Blocks.BATU))
	var bag_empty_after: int = inv.count_item(_Blocks.BATU)

	# 5. 3rd-person item drop spawns in front of player eye pivot, not behind pulled-back camera.
	dm.reset_all()
	player.position = Vector3(10.5, 32.0, 10.5)
	player.rotation = Vector3.ZERO
	player.third_person = true
	player.set("_eye_height", 1.55)
	var pcam: Camera3D = player.get_node_or_null("Camera3D") as Camera3D
	if pcam != null:
		pcam.position = Vector3(0.0, 1.55, 3.4)
		pcam.rotation = Vector3.ZERO
	main_node._on_player_item_dropped(_Blocks.BATU, 1, 0, 0)
	var thrown_drops: Array = dm.to_dict()
	var drop_in_front_ok: bool = false
	if thrown_drops.size() == 1:
		var dpos: Array = thrown_drops[0].get("pos", [])
		if dpos.size() == 3:
			drop_in_front_ok = float(dpos[2]) < player.position.z

	# 6. start_new_world resets mobs.
	mobs.spawn_mob(_MobReg.AYAM_HUTAN, Vector3(8.5, 31.0, 8.5))
	main_node.start_new_world(54321)
	var mobs_after_new: int = mobs.get_active_mob_count()

	main_node.queue_free()

	if not wired_ok:
		return "main.tscn/main.gd v1.3 exports or death_screen_enabled not wired"
	if not is_equal_approx(hp_blocked, 96.5) or absf(kb_z_blocked - (-1.75)) > 0.05:
		return "Shield block damage/knockback mismatch (hp=%.2f expected 96.5, kb_z=%.2f expected -1.75)" % [hp_blocked, kb_z_blocked]
	if drop_count != 1:
		return "mob_died must spawn drops via DroppedItemManager (got %d)" % drop_count
	if not slept_ok:
		return "sleep_requested must skip to morning, heal +30 HP and restore 100 stamina"
	if not death_shown or dropped_on_death != 4 or bag_empty_after != 0:
		return "Death/respawn wiring failed (shown=%s, dropped=%d, bag_left=%d)" % [str(death_shown), dropped_on_death, bag_empty_after]
	if not drop_in_front_ok:
		return "3rd-person _on_player_item_dropped must spawn item in front of player (drops=%s)" % str(thrown_drops)
	if mobs_after_new != 0:
		return "start_new_world must reset MobManager (got %d active mobs)" % mobs_after_new
	return "OK"


func test_save_load_preserves_v14_block_meta_and_crops_with_v13_compat() -> String:
	var _MetaStore := preload("res://scripts/world/block_meta_store.gd")
	var _CropMgr := preload("res://scripts/world/crop_manager.gd")

	var cm := _ChunkManager.new()
	var meta := _MetaStore.new()
	var crops := _CropMgr.new()
	var player := CharacterBody3D.new()
	cm.block_meta_store = meta
	crops.chunk_manager = cm
	crops.block_meta_store = meta
	add_child(cm); add_child(meta); add_child(crops); add_child(player)

	cm.world_seed = 4014
	cm.render_distance = 3
	cm.ensure_chunk_sync(Vector2i.ZERO)

	var door_bot := Vector3i(6, 30, 6)
	var door_top := Vector3i(6, 31, 6)
	var stair_pos := Vector3i(7, 30, 6)
	var sapling_pos := Vector3i(8, 30, 6)
	var fluid_pos := Vector3i(9, 30, 6)
	var farm_pos := Vector3i(10, 29, 6)
	var crop_pos := Vector3i(10, 30, 6)

	cm.set_block_world(door_bot, _Blocks.PINTU_KAYU)
	cm.set_block_world(door_top, _Blocks.PINTU_KAYU)
	meta.set_door(door_bot, true, 2, false)
	meta.set_door(door_top, true, 2, true)

	cm.set_block_world(stair_pos, _Blocks.TANGGA_BLOK)
	meta.set_facing(stair_pos, 3)

	cm.set_block_world(sapling_pos, _Blocks.BIBIT_POHON)
	meta.set_sapling_species(sapling_pos, 2)

	cm.set_block_world(fluid_pos, _Blocks.AIR)
	meta.set_fluid_level(fluid_pos, 3)

	cm.set_block_world(farm_pos, _Blocks.TANAH_GARAPAN_BASAH)
	crops.register_farmland(farm_pos)
	cm.set_block_world(crop_pos, _Blocks.PADI_1)
	crops.register_crop(crop_pos)
	crops._crops[crop_pos]["timer"] = 12.5
	crops.register_sapling(sapling_pos, 2)
	crops._saplings[sapling_pos]["timer"] = 19.25

	var state: Dictionary = _Save.build_state_dict({
		"chunk_manager": cm,
		"block_meta_store": meta,
		"crop_manager": crops,
		"player_body": player,
		"player_pos": Vector3(6.5, 31.0, 6.5),
		"spawn_point": Vector3(6.5, 31.0, 6.5),
	})
	var has_keys: bool = state.has("block_meta") and state.has("crops")

	var cm2 := _ChunkManager.new()
	var meta2 := _MetaStore.new()
	var crops2 := _CropMgr.new()
	var player2 := _MockDeadFlagPlayer.new()
	cm2.block_meta_store = meta2
	crops2.chunk_manager = cm2
	crops2.block_meta_store = meta2
	add_child(cm2); add_child(meta2); add_child(crops2); add_child(player2)

	var applied: bool = _Save.apply_state_dict(state, {
		"chunk_manager": cm2,
		"block_meta_store": meta2,
		"crop_manager": crops2,
		"player_body": player2,
	})

	var door_bot_d: Dictionary = meta2.get_door(door_bot)
	var door_top_d: Dictionary = meta2.get_door(door_top)
	var door_ok: bool = (
		meta2.has_door(door_bot)
		and bool(door_bot_d.get("open", false))
		and int(door_bot_d.get("facing", -1)) == 2
		and not bool(door_bot_d.get("is_top", true))
		and meta2.has_door(door_top)
		and bool(door_top_d.get("open", false))
		and int(door_top_d.get("facing", -1)) == 2
		and bool(door_top_d.get("is_top", false))
	)
	var facing_ok: bool = meta2.get_facing(stair_pos, -1) == 3
	var species_ok: bool = meta2.get_sapling_species(sapling_pos, -1) == 2
	var fluid_ok: bool = meta2.get_fluid_level(fluid_pos) == 3
	var crops_dict2: Dictionary = crops2.to_dict()
	var farm_ok: bool = (crops_dict2.get("farmland", []) as Array).has([farm_pos.x, farm_pos.y, farm_pos.z])
	var crop_timer_ok: bool = is_equal_approx(float((crops_dict2.get("crops", {}) as Dictionary).get("10,30,6", -1.0)), 12.5)
	var sap_entry: Dictionary = (crops_dict2.get("saplings", {}) as Dictionary).get("8,30,6", {})
	var sap_timer_ok: bool = int(sap_entry.get("species", -1)) == 2 and is_equal_approx(float(sap_entry.get("timer", -1.0)), 19.25)

	# Legacy v1.3 save dict without "block_meta" or "crops" must load cleanly and clear both stores.
	var v13_state: Dictionary = state.duplicate(true)
	v13_state.erase("block_meta")
	v13_state.erase("crops")
	var applied_v13: bool = _Save.apply_state_dict(v13_state, {
		"chunk_manager": cm2,
		"block_meta_store": meta2,
		"crop_manager": crops2,
		"player_body": player2,
	})
	var v13_cleared_ok: bool = (
		applied_v13
		and not meta2.has_door(door_bot)
		and meta2.get_facing(stair_pos, -1) == -1
		and meta2.get_fluid_level(fluid_pos) == 0
		and crops2.get_tracked_count() == 0
	)

	cm.queue_free(); meta.free(); crops.free(); player.queue_free()
	cm2.queue_free(); meta2.free(); crops2.free(); player2.queue_free()

	if not has_keys:
		return "build_state_dict must include 'block_meta' and 'crops' keys"
	if not applied:
		return "apply_state_dict failed for v1.4 state"
	if not door_ok or not facing_ok or not species_ok or not fluid_ok:
		return "BlockMetaStore roundtrip mismatch (door=%s, facing=%s, species=%s, fluid=%s)" % [str(door_ok), str(facing_ok), str(species_ok), str(fluid_ok)]
	if not farm_ok or not crop_timer_ok or not sap_timer_ok:
		return "CropManager roundtrip mismatch (farm=%s, crop=%s, sapling=%s)" % [str(farm_ok), str(crop_timer_ok), str(sap_timer_ok)]
	if not v13_cleared_ok:
		return "v1.3 compat load failed to clear BlockMetaStore and CropManager"
	return "OK"


func test_main_scene_mounts_and_wires_v1_4_meta_crops_and_fluids() -> String:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		return "Failed to load main.tscn"
	var main_node: Node = packed.instantiate()
	main_node.set("auto_load_on_ready", false)
	add_child(main_node)
	if not main_node.is_node_ready():
		main_node._ready()

	var meta: Node = main_node.get_node_or_null("BlockMetaStore")
	var crops: Node = main_node.get_node_or_null("CropManager")
	var cm: Node = main_node.get_node_or_null("ChunkManager")
	var phys: Node = main_node.get_node_or_null("BlockPhysics")
	var inter: Node = main_node.get_node_or_null("Player/VoxelInteractor")
	var audio: Node = main_node.get_node_or_null("AudioManager")
	var fx: Node = main_node.get_node_or_null("EffectsManager")

	if meta == null or crops == null:
		main_node.queue_free()
		return "main.tscn must mount BlockMetaStore and CropManager"

	var refs: Dictionary = main_node._world_refs()
	var wired_ok: bool = (
		cm.block_meta_store == meta
		and phys.block_meta_store == meta
		and crops.chunk_manager == cm
		and crops.block_meta_store == meta
		and inter.block_meta_store == meta
		and inter.crop_manager == crops
		and refs.get("block_meta_store", null) == meta
		and refs.get("crop_manager", null) == crops
	)

	# Trigger v1.4 interactor signals and verify audio/effects handlers run cleanly without error.
	if fx != null:
		fx.reset_all()
	inter.door_toggled.emit(Vector3i(5, 30, 5), true)
	inter.soil_tilled.emit(Vector3i(6, 30, 5))
	inter.fluid_bucket_used.emit(Vector3i(7, 30, 5), true, _Blocks.AIR)
	var fx_active_count: int = 0
	if fx != null:
		for ch in fx.get_children():
			if ch is CPUParticles3D and ch.name.begins_with("BurstEmitter") and (ch as CPUParticles3D).emitting:
				fx_active_count += 1

	# start_new_world resets BlockMetaStore and CropManager.
	meta.set_door(Vector3i(4, 30, 4), true, 1, false)
	crops.register_farmland(Vector3i(4, 29, 4))
	main_node.start_new_world(9911)
	var cleared_on_new: bool = (not meta.has_door(Vector3i(4, 30, 4))) and crops.get_tracked_count() == 0

	var colors_ok: bool = (
		main_node._block_particle_color(_Blocks.PINTU_KAYU) != Color(0.58, 0.55, 0.50, 1.0)
		and main_node._block_particle_color(_Blocks.LEMPENG_BATU) != Color(0.58, 0.55, 0.50, 1.0)
		and main_node._block_particle_color(_Blocks.TANGGA_BAMBU) != Color(0.58, 0.55, 0.50, 1.0)
		and main_node._block_particle_color(_Blocks.TANAH_GARAPAN) != Color(0.58, 0.55, 0.50, 1.0)
		and main_node._block_particle_color(_Blocks.PADI_1) != Color(0.58, 0.55, 0.50, 1.0)
		and main_node._block_particle_color(_Blocks.BIBIT_POHON) != Color(0.58, 0.55, 0.50, 1.0)
	)

	main_node.queue_free()

	if not wired_ok:
		return "BlockMetaStore/CropManager exports or _world_refs not wired in main.tscn/main.gd"
	if fx_active_count < 2:
		return "soil_tilled and fluid_bucket_used must emit particle bursts via EffectsManager (got %d)" % fx_active_count
	if not cleared_on_new:
		return "start_new_world must clear BlockMetaStore and CropManager"
	if not colors_ok:
		return "_block_particle_color missing v1.4 block colors"
	return "OK"
