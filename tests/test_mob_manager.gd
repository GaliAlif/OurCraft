extends Node

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Biomes := preload("res://scripts/world/biome_registry.gd")
const _MobReg := preload("res://scripts/entities/mob_registry.gd")
const _MobMgr := preload("res://scripts/entities/mob_manager.gd")


class MockMobChunkManager extends Node3D:
	var floor_y: int = 9
	var unloaded_cells: Dictionary = {} # Vector3i -> true (or chunk coords)
	var unloaded_box_min: Vector3 = Vector3(1e9, 1e9, 1e9)
	var unloaded_box_max: Vector3 = Vector3(-1e9, -1e9, -1e9)
	var extra_blocks: Dictionary = {} # Vector3i -> int
	var biome_id: int = _Biomes.HUTAN_TROPIS
	var block_meta_store: Node = null

	func is_block_solid_for_entity(wpos: Vector3i) -> bool:
		var bid: int = get_block_world(wpos)
		if not _Blocks.is_solid(bid):
			return false
		if bid == _Blocks.PINTU_KAYU and block_meta_store != null and block_meta_store.has_method("is_door_open") and bool(block_meta_store.is_door_open(wpos)):
			return false
		return true

	func is_chunk_loaded_at(wpos: Vector3i) -> bool:
		if (
			float(wpos.x) >= unloaded_box_min.x and float(wpos.x) <= unloaded_box_max.x
			and float(wpos.z) >= unloaded_box_min.z and float(wpos.z) <= unloaded_box_max.z
		):
			return false
		return not unloaded_cells.has(wpos)

	func get_block_world(wpos: Vector3i) -> int:
		if extra_blocks.has(wpos):
			return int(extra_blocks[wpos])
		if not is_chunk_loaded_at(wpos):
			return _Blocks.UDARA
		if wpos.y <= floor_y:
			return _Blocks.BATU
		return _Blocks.UDARA

	func get_biome_at_world(_world_pos: Vector3) -> int:
		return biome_id


func _count_descendants_of_type(root_node: Node, class_str: String) -> int:
	var count: int = 0
	for child in root_node.get_children():
		if child.is_class(class_str):
			count += 1
		count += _count_descendants_of_type(child, class_str)
	return count


func test_mob_registry_specs() -> String:
	var kinds: Array[int] = _MobReg.all_kinds()
	if kinds.size() != 4:
		return "Expected 4 mob kinds, got %d" % kinds.size()
	if _MobReg.is_valid_kind(0) or _MobReg.is_valid_kind(999):
		return "Invalid mob kinds reported as valid"
	if not _MobReg.get_spec(999).is_empty():
		return "Expected empty spec for invalid kind"

	var ayam: Dictionary = _MobReg.get_spec(_MobReg.AYAM_HUTAN)
	var babi: Dictionary = _MobReg.get_spec(_MobReg.BABI_HUTAN)
	var hantu: Dictionary = _MobReg.get_spec(_MobReg.HANTU_RIMBA)
	var bara: Dictionary = _MobReg.get_spec(_MobReg.BARA_API)

	if str(ayam.get("name", "")) != "Ayam Hutan" or float(ayam.get("hp", 0.0)) != 12.0 or bool(ayam.get("hostile", true)):
		return "Unexpected AYAM_HUTAN spec: %s" % str(ayam)
	if str(babi.get("name", "")) != "Babi Hutan" or float(babi.get("hp", 0.0)) != 24.0 or bool(babi.get("hostile", true)):
		return "Unexpected BABI_HUTAN spec: %s" % str(babi)
	if str(hantu.get("name", "")) != "Hantu Rimba" or float(hantu.get("hp", 0.0)) != 36.0 or not bool(hantu.get("hostile", false)) or not bool(hantu.get("burns_in_daylight", false)):
		return "Unexpected HANTU_RIMBA spec: %s" % str(hantu)
	if str(bara.get("name", "")) != "Bara Api" or float(bara.get("hp", 0.0)) != 48.0 or not bool(bara.get("hostile", false)) or bool(bara.get("burns_in_daylight", true)) or not bool(bara.get("fire_immune", false)):
		return "Unexpected BARA_API spec: %s" % str(bara)
	return "OK"


func test_pool_cap_and_zero_rigidbody_nodes() -> String:
	var mgr := _MobMgr.new()
	mgr.auto_spawn_enabled = false
	add_child(mgr)

	var invalid_id: int = mgr.spawn_mob(999, Vector3(0.0, 10.0, 0.0))
	if invalid_id != -1:
		mgr.queue_free()
		return "Expected -1 for invalid kind, got %d" % invalid_id

	var spawned_ok: int = 0
	var rejected: int = 0
	for i in range(24):
		var kind: int = _MobReg.all_kinds()[i % 4]
		var mid: int = mgr.spawn_mob(kind, Vector3(float(i) * 2.0, 10.0, 0.0))
		if mid > 0:
			spawned_ok += 1
		else:
			rejected += 1

	var active: int = mgr.get_active_mob_count()
	var rb_count: int = _count_descendants_of_type(mgr, "RigidBody3D")
	var pb_count: int = _count_descendants_of_type(mgr, "PhysicsBody3D")
	mgr.queue_free()

	if active != 16 or spawned_ok != 16 or rejected != 8:
		return "Expected cap 16 (spawned=%d, rejected=%d, active=%d)" % [spawned_ok, rejected, active]
	if rb_count != 0 or pb_count != 0:
		return "MobManager must have ZERO RigidBody3D/PhysicsBody3D nodes (rb=%d, pb=%d)" % [rb_count, pb_count]
	return "OK"


func test_raycast_mob_hits_nearest_and_damage_kills_with_drops() -> String:
	var mgr := _MobMgr.new()
	mgr.auto_spawn_enabled = false
	add_child(mgr)

	var ayam_id: int = mgr.spawn_mob(_MobReg.AYAM_HUTAN, Vector3(0.0, 10.0, -2.5))
	var babi_id: int = mgr.spawn_mob(_MobReg.BABI_HUTAN, Vector3(0.0, 10.0, -4.5))
	if ayam_id <= 0 or babi_id <= 0:
		mgr.queue_free()
		return "Failed to spawn test mobs"

	var hit: Dictionary = mgr.raycast_mob(Vector3(0.0, 10.4, 0.0), Vector3(0.0, 0.0, -1.0), 6.0)
	if not bool(hit.get("hit", false)) or int(hit.get("mob_id", -1)) != ayam_id or int(hit.get("kind", -1)) != _MobReg.AYAM_HUTAN:
		mgr.queue_free()
		return "Expected raycast to hit nearer AYAM_HUTAN (id=%d), got %s" % [ayam_id, str(hit)]

	var miss: Dictionary = mgr.raycast_mob(Vector3(0.0, 10.4, 0.0), Vector3(0.0, 0.0, 1.0), 6.0)
	if bool(miss.get("hit", false)):
		mgr.queue_free()
		return "Expected raycast pointing away to miss, got %s" % str(miss)

	var died_events: Array = []
	mgr.mob_died.connect(func(kind: int, wpos: Vector3, drops: Array) -> void:
		died_events.append({"kind": kind, "pos": wpos, "drops": drops})
	)

	var dmg_res: Dictionary = mgr.damage_mob(ayam_id, 50.0, Vector3(0.0, 0.0, -1.0))
	var active_after: int = mgr.get_active_mob_count()
	var dead_state: Dictionary = mgr.get_mob_state(ayam_id)
	var bad_dmg: Dictionary = mgr.damage_mob(99999, 10.0, Vector3.FORWARD)
	mgr.queue_free()

	if not bool(dmg_res.get("ok", false)) or not bool(dmg_res.get("killed", false)) or float(dmg_res.get("hp_left", 1.0)) != 0.0:
		return "Expected lethal damage_mob result, got %s" % str(dmg_res)
	if active_after != 1 or not dead_state.is_empty():
		return "Expected active count 1 and empty state after kill (active=%d, state=%s)" % [active_after, str(dead_state)]
	if bool(bad_dmg.get("ok", true)):
		return "Expected ok=false for invalid mob_id, got %s" % str(bad_dmg)
	if died_events.size() != 1 or int(died_events[0].kind) != _MobReg.AYAM_HUTAN:
		return "Expected 1 mob_died signal for AYAM_HUTAN, got %s" % str(died_events)

	var found_meat: bool = false
	for d in died_events[0].drops:
		if int(d.get("item_id", 0)) == _Items.DAGING_MENTAH and int(d.get("count", 0)) >= 1:
			found_meat = true
			break
	if not found_meat:
		return "Expected AYAM_HUTAN drops to contain DAGING_MENTAH, got %s" % str(died_events[0].drops)
	return "OK"


func test_hostile_chase_attack_and_passive_flee() -> String:
	var cm := MockMobChunkManager.new()
	add_child(cm)
	var mgr := _MobMgr.new()
	mgr.chunk_manager = cm
	mgr.auto_spawn_enabled = false
	add_child(mgr)

	var player_pos := Vector3(0.0, 10.0, 0.0)
	var hantu_id: int = mgr.spawn_mob(_MobReg.HANTU_RIMBA, Vector3(0.0, 10.0, 6.0))
	var babi_id: int = mgr.spawn_mob(_MobReg.BABI_HUTAN, Vector3(0.0, 10.0, -4.0))

	if not mgr.has_hostile_near(player_pos, 8.0) or mgr.has_hostile_near(player_pos, 4.0):
		mgr.queue_free()
		cm.queue_free()
		return "has_hostile_near() boundary check failed"

	var attacks: Array = []
	mgr.mob_attacked_player.connect(func(kind: int, dmg: float, kb: Vector3) -> void:
		attacks.append({"kind": kind, "damage": dmg, "kb": kb})
	)

	# Hostile chases player at night in survival mode.
	var dist_before: float = (mgr.get_mob_state(hantu_id).pos as Vector3).distance_to(player_pos)
	mgr.step_simulation(0.5, player_pos, true, false)
	var hantu_after_chase: Dictionary = mgr.get_mob_state(hantu_id)
	var dist_after: float = (hantu_after_chase.pos as Vector3).distance_to(player_pos)
	if dist_after >= dist_before - 0.5:
		mgr.queue_free()
		cm.queue_free()
		return "Expected HANTU_RIMBA to chase player closer (before=%.2f, after=%.2f)" % [dist_before, dist_after]

	# Spawn hostile within 1.8m attack range: should NOT attack in creative, MUST attack in survival.
	var close_id: int = mgr.spawn_mob(_MobReg.HANTU_RIMBA, Vector3(0.0, 10.0, 1.4))
	mgr.step_simulation(0.1, player_pos, true, true)
	if attacks.size() != 0:
		mgr.queue_free()
		cm.queue_free()
		return "Hostile mob must NOT attack player in creative mode, got %d attacks" % attacks.size()

	mgr.step_simulation(0.1, player_pos, true, false)
	if attacks.size() != 1 or int(attacks[0].kind) != _MobReg.HANTU_RIMBA or float(attacks[0].damage) != 12.0:
		mgr.queue_free()
		cm.queue_free()
		return "Expected 1 attack from HANTU_RIMBA with 12.0 damage, got %s" % str(attacks)

	# Hitting passive BABI_HUTAN switches it to STATE_FLEE and moves it farther from player.
	var babi_dist_before: float = (mgr.get_mob_state(babi_id).pos as Vector3).distance_to(player_pos)
	var hit_res: Dictionary = mgr.damage_mob(babi_id, 5.0, Vector3(0.0, 0.0, -1.0))
	var babi_hit_state: Dictionary = mgr.get_mob_state(babi_id)
	if not bool(hit_res.get("ok", false)) or bool(hit_res.get("killed", true)) or int(babi_hit_state.get("state", -1)) != _MobMgr.STATE_FLEE:
		mgr.queue_free()
		cm.queue_free()
		return "Expected BABI_HUTAN to survive hit and enter STATE_FLEE, got res=%s state=%s" % [str(hit_res), str(babi_hit_state)]

	mgr.step_simulation(0.6, player_pos, true, false)
	var babi_dist_after: float = (mgr.get_mob_state(babi_id).pos as Vector3).distance_to(player_pos)
	mgr.queue_free()
	cm.queue_free()

	if close_id <= 0:
		return "Failed to spawn close hostile"
	if babi_dist_after <= babi_dist_before + 0.8:
		return "Expected fleeing BABI_HUTAN to move farther from player (before=%.2f, after=%.2f)" % [babi_dist_before, babi_dist_after]
	return "OK"


func test_unloaded_chunk_suspension_and_daylight_burn_roof_check() -> String:
	var cm := MockMobChunkManager.new()
	cm.floor_y = 9
	cm.unloaded_box_min = Vector3(44.0, 0.0, 44.0)
	cm.unloaded_box_max = Vector3(56.0, 80.0, 56.0)
	cm.extra_blocks[Vector3i(6, 13, 0)] = _Blocks.BATU
	cm.extra_blocks[Vector3i(-6, 14, 0)] = _Blocks.DAUN_TROPIS
	add_child(cm)

	var mgr := _MobMgr.new()
	mgr.chunk_manager = cm
	mgr.auto_spawn_enabled = false
	add_child(mgr)

	# 1. Mob in unloaded chunk within DESPAWN_DIST stays suspended at exact y=20.0.
	var suspended_id: int = mgr.spawn_mob(_MobReg.BABI_HUTAN, Vector3(50.0, 20.0, 50.0))
	mgr.step_simulation(1.0, Vector3(42.0, 20.0, 42.0), false, true)
	var susp_near_state: Dictionary = mgr.get_mob_state(suspended_id)
	if susp_near_state.is_empty() or not is_equal_approx((susp_near_state.pos as Vector3).y, 20.0):
		mgr.queue_free()
		cm.queue_free()
		return "Expected mob in unloaded chunk within DESPAWN_DIST to stay suspended at y=20.0, got %s" % str(susp_near_state)

	# 2. Moving player > DESPAWN_DIST away despawns unloaded-chunk mob & recycles slot,
	#    while loaded mobs undergo daylight burn with roof / leaf-canopy / fire-immune checks.
	var exposed_hantu_id: int = mgr.spawn_mob(_MobReg.HANTU_RIMBA, Vector3(0.0, 10.0, 0.0))
	var shaded_hantu_id: int = mgr.spawn_mob(_MobReg.HANTU_RIMBA, Vector3(6.0, 10.0, 0.0))
	var canopy_hantu_id: int = mgr.spawn_mob(_MobReg.HANTU_RIMBA, Vector3(-6.0, 10.0, 0.0))
	var bara_id: int = mgr.spawn_mob(_MobReg.BARA_API, Vector3(12.0, 10.0, 0.0))

	var player_pos := Vector3(6.0, 10.0, 28.0)
	mgr.step_simulation(1.0, player_pos, false, true)

	var susp_far_state: Dictionary = mgr.get_mob_state(suspended_id)
	var active_after: int = mgr.get_active_mob_count()
	var exposed_state: Dictionary = mgr.get_mob_state(exposed_hantu_id)
	var shaded_state: Dictionary = mgr.get_mob_state(shaded_hantu_id)
	var canopy_state: Dictionary = mgr.get_mob_state(canopy_hantu_id)
	var bara_state: Dictionary = mgr.get_mob_state(bara_id)

	mgr.queue_free()
	cm.queue_free()

	if not susp_far_state.is_empty() or active_after != 4:
		return "Expected unloaded-chunk mob beyond DESPAWN_DIST to despawn & free slot (state=%s, active=%d)" % [str(susp_far_state), active_after]
	var exp_hp: float = float(exposed_state.get("hp", -1.0))
	if absf(exp_hp - 32.0) > 0.25:
		return "Expected open-sky HANTU_RIMBA to lose ~4.0 HP during 1.0s daylight (36 -> ~32), got %.3f" % exp_hp
	var shd_hp: float = float(shaded_state.get("hp", -1.0))
	if not is_equal_approx(shd_hp, 36.0):
		return "Expected roof-shaded HANTU_RIMBA to keep full 36.0 HP, got %.3f" % shd_hp
	var can_hp: float = float(canopy_state.get("hp", -1.0))
	if not is_equal_approx(can_hp, 36.0):
		return "Expected leaf-canopy-shaded HANTU_RIMBA to keep full 36.0 HP, got %.3f" % can_hp
	var bara_hp: float = float(bara_state.get("hp", -1.0))
	if not is_equal_approx(bara_hp, 48.0):
		return "Expected fire-immune BARA_API to keep full 48.0 HP under daylight, got %.3f" % bara_hp
	return "OK"


func test_mob_serialization_roundtrip_and_corrupt_filtering() -> String:
	var mgr := _MobMgr.new()
	mgr.auto_spawn_enabled = false
	add_child(mgr)

	var id1: int = mgr.spawn_mob(_MobReg.AYAM_HUTAN, Vector3(3.5, 11.0, -2.5))
	var id2: int = mgr.spawn_mob(_MobReg.BARA_API, Vector3(-4.0, 12.0, 8.25))
	mgr.damage_mob(id2, 10.0, Vector3.ZERO)

	var saved: Array = mgr.to_dict()
	if saved.size() != 2:
		mgr.queue_free()
		return "Expected 2 serialized mobs, got %d" % saved.size()

	# Inject corrupt entries + overflow beyond MAX_MOBS.
	var payload: Array = []
	payload.append_array(saved)
	payload.append({"kind": 999, "pos": [1.0, 10.0, 1.0], "hp": 10.0})
	payload.append({"kind": _MobReg.BABI_HUTAN, "pos": [NAN, 10.0, 1.0], "hp": 10.0})
	payload.append({"kind": _MobReg.BABI_HUTAN, "pos": [1.0, INF, 1.0], "hp": 10.0})
	payload.append({"kind": _MobReg.BABI_HUTAN, "pos": [1.0, 10.0, 1.0], "hp": 0.0})
	payload.append({"kind": _MobReg.BABI_HUTAN, "pos": [1.0, 10.0, 1.0], "hp": -5.0})
	payload.append({"kind": _MobReg.BABI_HUTAN, "pos": [1.0, 10.0], "hp": 10.0})
	payload.append("not_a_dict")

	mgr.from_dict(payload)
	if mgr.get_active_mob_count() != 2:
		var c: int = mgr.get_active_mob_count()
		mgr.queue_free()
		return "Expected 2 valid mobs restored after filtering corrupt entries, got %d" % c

	var restored: Array = mgr.to_dict()
	var saw_ayam: bool = false
	var saw_bara: bool = false
	for entry in restored:
		var k: int = int(entry.get("kind", 0))
		var p: Array = entry.get("pos", [])
		var hp: float = float(entry.get("hp", 0.0))
		if k == _MobReg.AYAM_HUTAN and is_equal_approx(float(p[0]), 3.5) and is_equal_approx(hp, 12.0):
			saw_ayam = true
		elif k == _MobReg.BARA_API and is_equal_approx(float(p[2]), 8.25) and is_equal_approx(hp, 38.0):
			saw_bara = true

	# Enforce MAX_MOBS cap on from_dict.
	var bulk: Array = []
	for i in range(25):
		bulk.append({"kind": _MobReg.AYAM_HUTAN, "pos": [float(i), 10.0, 0.0], "hp": 12.0})
	mgr.from_dict(bulk)
	var capped: int = mgr.get_active_mob_count()
	mgr.queue_free()

	if id1 <= 0 or not saw_ayam or not saw_bara:
		return "Serialization roundtrip lost mob kind/pos/hp: %s" % str(restored)
	if capped != _MobMgr.MAX_MOBS:
		return "Expected from_dict to cap at MAX_MOBS (16), got %d" % capped
	return "OK"


class _MockDeadPlayer extends CharacterBody3D:
	var is_dead: bool = false


class _MockNightCycle extends Node:
	func is_night() -> bool:
		return true


func test_process_freezes_mobs_and_spawning_when_player_is_dead() -> String:
	var cm := MockMobChunkManager.new()
	var player := _MockDeadPlayer.new()
	player.position = Vector3(0.0, 10.0, 0.0)
	player.is_dead = true
	var dn := _MockNightCycle.new()
	var mgr := _MobMgr.new()
	mgr.chunk_manager = cm
	mgr.player_body = player
	mgr.day_night = dn
	mgr.auto_spawn_enabled = true
	add_child(cm); add_child(player); add_child(dn); add_child(mgr)

	var spawn_pos := Vector3(0.0, 10.0, -1.2)
	var mid: int = mgr.spawn_mob(_MobReg.HANTU_RIMBA, spawn_pos)
	mgr.set("_spawn_timer", 10.0)

	var attacks := {"n": 0}
	mgr.mob_attacked_player.connect(func(_k: int, _dmg: float, _kb: Vector3) -> void:
		attacks.n += 1
	)

	# While player is dead, _process(0.5) must be a complete no-op: no attacks, no movement, no auto-spawning.
	for _i in range(4):
		mgr._process(0.5)

	var attacks_while_dead: int = attacks.n
	var count_while_dead: int = mgr.get_active_mob_count()
	var pos_while_dead: Vector3 = mgr.get_mob_state(mid).get("pos", Vector3.ZERO) as Vector3

	# Once player is alive again, _process(0.5) resumes normal hostile combat.
	player.is_dead = false
	mgr._process(0.5)
	var attacks_after_alive: int = attacks.n

	mgr.queue_free(); dn.queue_free(); player.queue_free(); cm.queue_free()

	if attacks_while_dead != 0:
		return "Hostile mob must not attack while player.is_dead == true (attacks=%d)" % attacks_while_dead
	if count_while_dead != 1:
		return "Auto-spawn must not run while player.is_dead == true (count=%d)" % count_while_dead
	if not pos_while_dead.is_equal_approx(spawn_pos):
		return "Mob must remain frozen while player.is_dead == true (pos=%s expected %s)" % [str(pos_while_dead), str(spawn_pos)]
	if attacks_after_alive < 1:
		return "Mob combat must resume when player.is_dead == false (attacks=%d)" % attacks_after_alive
	return "OK"


func test_mob_blocked_by_fence_and_passes_open_door() -> String:
	var BlockMetaStoreScript := preload("res://scripts/world/block_meta_store.gd")
	var store: Node = BlockMetaStoreScript.new()
	var cm := MockMobChunkManager.new()
	cm.floor_y = 9
	cm.block_meta_store = store
	var mgr := _MobMgr.new()
	mgr.chunk_manager = cm
	mgr.auto_spawn_enabled = false
	add_child(store)
	add_child(cm)
	add_child(mgr)

	# 1. Row of PAGAR_KAYU at z=11 blocks chasing HANTU_RIMBA at z=10 (no 1-block auto-step over fence).
	for x in range(-2, 3):
		cm.extra_blocks[Vector3i(x, 10, 11)] = _Blocks.PAGAR_KAYU

	var player_pos := Vector3(0.5, 10.0, 14.5)
	var mid1: int = mgr.spawn_mob(_MobReg.HANTU_RIMBA, Vector3(0.5, 10.0, 10.0))
	for _i in range(20):
		mgr.step_simulation(0.1, player_pos, true, false)
	var fence_pos: Vector3 = mgr.get_mob_state(mid1).get("pos", Vector3.ZERO) as Vector3
	if fence_pos.z >= 11.0 or fence_pos.y >= 10.5:
		mgr.queue_free(); cm.queue_free(); store.queue_free()
		return "HANTU_RIMBA must be blocked by 1.5m PAGAR_KAYU fence, got pos=%s" % str(fence_pos)

	# 2. Closed PINTU_KAYU at (0, 10..11, 11) blocks mob; toggle_door() lets mob walk through.
	mgr.reset_all()
	for x in [-1, 1]:
		cm.extra_blocks[Vector3i(x, 10, 11)] = _Blocks.BATU
		cm.extra_blocks[Vector3i(x, 11, 11)] = _Blocks.BATU
	cm.extra_blocks[Vector3i(0, 10, 11)] = _Blocks.PINTU_KAYU
	cm.extra_blocks[Vector3i(0, 11, 11)] = _Blocks.PINTU_KAYU
	store.set_door(Vector3i(0, 10, 11), false, 0, false)
	store.set_door(Vector3i(0, 11, 11), false, 0, true)

	var mid2: int = mgr.spawn_mob(_MobReg.HANTU_RIMBA, Vector3(0.5, 10.0, 10.0))
	for _i in range(15):
		mgr.step_simulation(0.1, player_pos, true, false)
	var closed_pos: Vector3 = mgr.get_mob_state(mid2).get("pos", Vector3.ZERO) as Vector3
	if closed_pos.z >= 11.0:
		mgr.queue_free(); cm.queue_free(); store.queue_free()
		return "HANTU_RIMBA must be blocked by closed PINTU_KAYU, got pos=%s" % str(closed_pos)

	store.toggle_door(Vector3i(0, 10, 11))
	for _i in range(25):
		mgr.step_simulation(0.1, player_pos, true, false)
	var open_pos: Vector3 = mgr.get_mob_state(mid2).get("pos", Vector3.ZERO) as Vector3
	mgr.queue_free(); cm.queue_free(); store.queue_free()

	if open_pos.z <= 12.0:
		return "HANTU_RIMBA must walk cleanly past open PINTU_KAYU (z > 12.0), got pos=%s" % str(open_pos)
	return "OK"


func test_mob_landing_on_fence_settles_without_bouncing() -> String:
	var cm := MockMobChunkManager.new()
	cm.floor_y = 9
	cm.extra_blocks[Vector3i(5, 10, 5)] = _Blocks.PAGAR_KAYU
	var mgr := _MobMgr.new()
	mgr.chunk_manager = cm
	mgr.auto_spawn_enabled = false
	add_child(cm)
	add_child(mgr)

	var player_pos := Vector3(5.5, 11.5, 5.5)
	var mid: int = mgr.spawn_mob(_MobReg.HANTU_RIMBA, Vector3(5.5, 13.0, 5.5))
	for _i in range(30):
		mgr.step_simulation(0.05, player_pos, true, false)

	var max_settled_y: float = -1.0
	var min_settled_y: float = 999.0
	for _i in range(10):
		mgr.step_simulation(0.05, player_pos, true, false)
		var p: Vector3 = mgr.get_mob_state(mid).get("pos", Vector3.ZERO) as Vector3
		max_settled_y = maxf(max_settled_y, p.y)
		min_settled_y = minf(min_settled_y, p.y)

	mgr.queue_free()
	cm.queue_free()

	if absf(max_settled_y - 11.5) >= 0.05 or absf(min_settled_y - 11.5) >= 0.05:
		return "Expected mob to settle smoothly at y=11.5 on PAGAR_KAYU without bouncing, got y range [%.3f, %.3f]" % [
			min_settled_y, max_settled_y
		]
	return "OK"
