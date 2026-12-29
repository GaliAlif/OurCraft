extends Node

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Inventory := preload("res://scripts/player/inventory.gd")
const _Viewmodel := preload("res://scripts/player/held_item_viewmodel.gd")


func test_smart_hand_resolves_hotbar_mining_tool_and_bare_arm() -> String:
	var empty_slot := {"block_id": _Blocks.UDARA, "count": 0, "rarity": 0, "passive_id": 0}
	var empty_eq := {
		"pickaxe": empty_slot,
		"axe": empty_slot,
		"shovel": empty_slot,
		"head": empty_slot,
		"body": empty_slot,
	}

	# 1. Empty hotbar + no equipment -> bare arm
	var r1: Dictionary = _Viewmodel.resolve_display_item(empty_slot, empty_eq, _Blocks.UDARA, false)
	if int(r1.item_id) != _Blocks.UDARA or str(r1.mode) != "arm":
		return "Expected bare arm when empty, got %s" % str(r1)

	# 2. Empty hotbar + equipped pickaxe -> shows pickaxe
	var eq_both := {
		"pickaxe": {"block_id": _Items.BELIUNG_BESI, "count": 1, "rarity": _Items.RARITY_PUSAKA, "passive_id": _Items.PASSIVE_BELIUNG_BARA},
		"axe": {"block_id": _Items.KAPAK_BATU, "count": 1, "rarity": _Items.RARITY_LANGKA, "passive_id": _Items.PASSIVE_KAPAK_RIMBA},
		"shovel": empty_slot,
		"head": empty_slot,
		"body": empty_slot,
	}
	var r2: Dictionary = _Viewmodel.resolve_display_item(empty_slot, eq_both, _Blocks.UDARA, false)
	if int(r2.item_id) != _Items.BELIUNG_BESI or int(r2.rarity) != _Items.RARITY_PUSAKA or str(r2.mode) != "tool":
		return "Expected equipped BELIUNG_BESI when hotbar empty, got %s" % str(r2)

	# 3. Empty hotbar + targeting log -> switches to equipped axe
	var r3: Dictionary = _Viewmodel.resolve_display_item(empty_slot, eq_both, _Blocks.KAYU_TROPIS, false)
	if int(r3.item_id) != _Items.KAPAK_BATU or int(r3.rarity) != _Items.RARITY_LANGKA:
		return "Expected auto-switch to KAPAK_BATU when looking at log, got %s" % str(r3)

	# 4. Holding block in hotbar (not mining) -> shows block
	var plank_slot := {"block_id": _Blocks.PAPAN_KAYU, "count": 8, "rarity": 0, "passive_id": 0}
	var r4: Dictionary = _Viewmodel.resolve_display_item(plank_slot, eq_both, _Blocks.BATU, false)
	if int(r4.item_id) != _Blocks.PAPAN_KAYU or str(r4.mode) != "block":
		return "Expected hotbar PAPAN_KAYU while not mining, got %s" % str(r4)

	# 5. Holding block in hotbar + mining stone -> auto-pulls equipped Beliung
	var r5: Dictionary = _Viewmodel.resolve_display_item(plank_slot, eq_both, _Blocks.BATU, true)
	if int(r5.item_id) != _Items.BELIUNG_BESI or str(r5.mode) != "tool":
		return "Expected auto-pull BELIUNG_BESI while mining stone, got %s" % str(r5)

	# 6. Holding sprite consumable -> mode == sprite
	var rice_slot := {"block_id": _Blocks.NASI_PANGGANG, "count": 2, "rarity": 0, "passive_id": 0}
	var r6: Dictionary = _Viewmodel.resolve_display_item(rice_slot, empty_eq, _Blocks.UDARA, false)
	if int(r6.item_id) != _Blocks.NASI_PANGGANG or str(r6.mode) != "sprite":
		return "Expected NASI_PANGGANG sprite mode, got %s" % str(r6)
	return "OK"


func test_viewmodel_caches_meshes_and_animates_cleanly() -> String:
	var inv = _Inventory.new()
	var vm = _Viewmodel.new()
	vm.inventory = inv
	add_child(inv)
	add_child(vm)
	vm._ready()

	# Step bare arm
	vm._process(0.05)
	if vm.get_displayed_item_id() != _Blocks.UDARA:
		vm.queue_free(); inv.queue_free()
		return "Expected initial bare arm"

	# Switch to block, sprite, and Pusaka tool
	inv.add_item(_Blocks.RUMPUT, 4)
	vm._process(0.05)
	var id_block: int = vm.get_displayed_item_id()
	vm.trigger_swing()
	for _i in range(6):
		vm._process(0.04)

	inv.clear_all()
	inv.add_item(_Blocks.NASI_PANGGANG, 2)
	vm._process(0.05)
	var id_food: int = vm.get_displayed_item_id()
	vm.trigger_consume()
	for _j in range(6):
		vm._process(0.04)

	inv.clear_all()
	inv.add_item(_Items.BELIUNG_PUSAKA, 1, _Items.RARITY_PUSAKA, _Items.PASSIVE_BELIUNG_BARA)
	inv.equip_from_slot(0)
	vm._process(0.05)
	var id_tool: int = vm.get_displayed_item_id()
	var rar_tool: int = vm.get_displayed_rarity()
	var cache_sz: int = vm.get_mesh_cache_size()
	var shadow_off: bool = vm.is_shadow_casting_disabled_for_test()
	var finite_pos: bool = vm.position.is_finite()

	vm.queue_free(); inv.queue_free()
	if id_block != _Blocks.RUMPUT or id_food != _Blocks.NASI_PANGGANG or id_tool != _Items.BELIUNG_PUSAKA:
		return "Displayed IDs mismatch: block=%d food=%d tool=%d" % [id_block, id_food, id_tool]
	if rar_tool != _Items.RARITY_PUSAKA:
		return "Expected RARITY_PUSAKA on equipped tool"
	if cache_sz != 4:
		return "Expected 4 cached meshes (arm, block, food, tool), got %d" % cache_sz
	if not shadow_off or not finite_pos:
		return "Shadow casting must be OFF and transform must stay finite"
	return "OK"


func test_main_scene_mounts_and_wires_held_item_viewmodel() -> String:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		return "Failed to load main.tscn"
	var main_node: Node = packed.instantiate()
	main_node.set("auto_load_on_ready", false)
	add_child(main_node)
	if not main_node.is_node_ready():
		main_node._ready()

	var vm: Node = main_node.get_node_or_null("Player/Camera3D/HeldItemViewmodel")
	var inv: Node = main_node.get_node("Player/Inventory")
	var inter: Node = main_node.get_node("Player/VoxelInteractor")
	if vm == null:
		main_node.queue_free()
		return "Missing Player/Camera3D/HeldItemViewmodel in main.tscn"

	inv.add_item(_Blocks.MEJA_TEMPA, 1)
	vm._process(0.05)
	var shown: int = int(vm.get_displayed_item_id())
	var has_target_api: bool = inter.has_method("get_targeted_block_id") and inter.has_method("is_mining")
	inter.block_placed.emit(_Blocks.MEJA_TEMPA, Vector3i(4, 30, 4))
	inter.food_eaten.emit()
	vm._process(0.05)
	main_node.queue_free()

	if shown != _Blocks.MEJA_TEMPA:
		return "Expected viewmodel to display MEJA_TEMPA in slot 0, got %d" % shown
	if not has_target_api:
		return "VoxelInteractor missing get_targeted_block_id() / is_mining()"
	return "OK"


func test_tool_points_forward_stays_inside_capsule_and_clears_consume_on_swap() -> String:
	var inv = _Inventory.new()
	var vm = _Viewmodel.new()
	vm.inventory = inv
	add_child(inv)
	add_child(vm)
	vm._ready()

	# 1. Equip Beliung Pusaka and verify head (+1,+1,0) is strictly in front of handle (-1,-1,0) in camera space (-Z)
	inv.add_item(_Items.BELIUNG_PUSAKA, 1, _Items.RARITY_PUSAKA, _Items.PASSIVE_BELIUNG_BARA)
	inv.equip_from_slot(0)
	vm._process(0.05)
	var xf: Transform3D = vm.transform
	var head_cam: Vector3 = xf * Vector3(0.21, 0.21, 0.0)
	var handle_cam: Vector3 = xf * Vector3(-0.21, -0.21, 0.0)
	var tip_forward_ok: bool = head_cam.z < handle_cam.z - 0.05

	# 2. Check closest & farthest Z across idle and swing peak stay inside camera near (0.05) .. capsule radius (0.35)
	vm.trigger_swing()
	var min_z: float = 0.0
	var max_z: float = -99.0
	for _i in range(12):
		vm._process(0.025)
		var mesh_box: AABB = vm.get_world_mesh_aabb_in_camera_for_test()
		min_z = minf(min_z, mesh_box.position.z)
		max_z = maxf(max_z, mesh_box.end.z)
	var bounds_ok: bool = (min_z > -0.35) and (max_z < -0.052)

	# 3. Switching from food to block cancels consume animation immediately
	inv.clear_all()
	inv.add_item(_Blocks.NASI_PANGGANG, 2)
	vm._process(0.05)
	vm.trigger_consume()
	vm._process(0.02)
	inv.clear_all()
	inv.add_item(_Blocks.BATU, 4)
	vm._process(0.02)
	var consume_cleared: bool = is_equal_approx(vm.get_consume_timer_for_test(), 0.0)

	vm.queue_free(); inv.free()
	if not tip_forward_ok:
		return "Tool head (z=%.3f) must point forward of handle (z=%.3f)" % [head_cam.z, handle_cam.z]
	if not bounds_ok:
		return "Viewmodel Z range [%.3f, %.3f] clips near plane (-0.05) or wall capsule (-0.35)" % [min_z, max_z]
	if not consume_cleared:
		return "Switching away from food must cancel consume animation"
	return "OK"


func test_held_block_pose_compact_and_within_capsule() -> String:
	var inv = _Inventory.new()
	var vm = _Viewmodel.new()
	vm.inventory = inv
	add_child(inv)
	add_child(vm)
	vm._ready()

	inv.add_item(_Blocks.KAYU_KELAPA, 8)
	vm._process(0.05)
	var idle_box: AABB = vm.get_world_mesh_aabb_in_camera_for_test()
	var compact_ok: bool = idle_box.size.x < 0.145 and idle_box.size.y < 0.145

	vm.trigger_swing()
	var min_z: float = idle_box.position.z
	var max_z: float = idle_box.end.z
	for _i in range(12):
		vm._process(0.025)
		var b: AABB = vm.get_world_mesh_aabb_in_camera_for_test()
		min_z = minf(min_z, b.position.z)
		max_z = maxf(max_z, b.end.z)

	vm.queue_free(); inv.free()
	if not compact_ok:
		return "Held block AABB too large (size=%s, expected x,y < 0.145)" % str(idle_box.size)
	if not (min_z > -0.35 and max_z < -0.052):
		return "Held block Z range [%.3f, %.3f] clips near plane or capsule" % [min_z, max_z]
	return "OK"


func test_shovel_autodraw_and_materials_for_glass_and_torch() -> String:
	var empty_slot := {"block_id": _Blocks.UDARA, "count": 0, "rarity": 0, "passive_id": 0}
	var eq_shovel := {
		"pickaxe": empty_slot,
		"axe": empty_slot,
		"shovel": {"block_id": _Items.SEKOP_BATU, "count": 1, "rarity": _Items.RARITY_BIASA, "passive_id": 0},
		"head": empty_slot,
		"body": empty_slot,
	}
	var plank_slot := {"block_id": _Blocks.PAPAN_KAYU, "count": 4, "rarity": 0, "passive_id": 0}
	var r_idle_dirt: Dictionary = _Viewmodel.resolve_display_item(empty_slot, eq_shovel, _Blocks.TANAH, false)
	var r_mine_dirt: Dictionary = _Viewmodel.resolve_display_item(plank_slot, eq_shovel, _Blocks.TANAH, true)
	var shovel_slot := {"block_id": _Items.SEKOP_BATU, "count": 1, "rarity": _Items.RARITY_BIASA, "passive_id": 0}
	var r_hb_shovel: Dictionary = _Viewmodel.resolve_display_item(shovel_slot, eq_shovel, _Blocks.UDARA, false)

	var vm = _Viewmodel.new()
	add_child(vm)
	vm._ready()
	var mat_glass: StandardMaterial3D = vm._material_for_item(_Blocks.KACA, "block")
	var mat_torch: StandardMaterial3D = vm._material_for_item(_Blocks.OBOR_BAMBU, "block")
	vm.queue_free()

	if int(r_idle_dirt.item_id) != _Items.SEKOP_BATU or str(r_idle_dirt.mode) != "tool":
		return "Empty hotbar targeting TANAH must draw equipped SEKOP_BATU (got %s)" % str(r_idle_dirt)
	if int(r_mine_dirt.item_id) != _Items.SEKOP_BATU or str(r_mine_dirt.mode) != "tool":
		return "Mining TANAH must auto-draw equipped SEKOP_BATU (got %s)" % str(r_mine_dirt)
	if int(r_hb_shovel.item_id) != _Items.SEKOP_BATU or str(r_hb_shovel.mode) != "tool":
		return "Hotbar SEKOP_BATU must resolve with mode='tool' (got %s)" % str(r_hb_shovel)
	if mat_glass.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA or mat_glass.cull_mode != BaseMaterial3D.CULL_DISABLED:
		return "KACA material must use translucent alpha & CULL_DISABLED"
	if not mat_torch.emission_enabled or mat_torch.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or mat_torch.cull_mode != BaseMaterial3D.CULL_DISABLED:
		return "OBOR_BAMBU material must use emissive_cutout (ALPHA_SCISSOR + emission + CULL_DISABLED)"
	return "OK"


func test_trigger_scoop_animates_within_capsule_and_clears_on_swap() -> String:
	var inv = _Inventory.new()
	var vm = _Viewmodel.new()
	vm.inventory = inv
	add_child(inv)
	add_child(vm)
	vm._ready()

	inv.add_item(_Items.TABUNG_AIR, 1)
	vm._process(0.05)
	vm.trigger_scoop()
	var started_at: float = vm.get_scoop_timer_for_test()
	var min_z: float = 0.0
	var max_z: float = -99.0
	for _i in range(12):
		vm._process(0.025)
		var b: AABB = vm.get_world_mesh_aabb_in_camera_for_test()
		min_z = minf(min_z, b.position.z)
		max_z = maxf(max_z, b.end.z)

	vm.trigger_scoop()
	vm._process(0.02)
	inv.clear_all()
	inv.add_item(_Blocks.BATU, 4)
	vm._process(0.02)
	var scoop_cleared: bool = is_equal_approx(vm.get_scoop_timer_for_test(), 0.0)

	# Real fill flow: swap TABUNG_AIR (206) -> TABUNG_AIR_ISI (207) and call trigger_scoop()
	# BEFORE the next _process() — scoop animation must survive the swap without equip drop.
	inv.clear_all()
	inv.add_item(_Items.TABUNG_AIR, 1)
	vm._process(0.05)
	inv.clear_all()
	inv.add_item(_Items.TABUNG_AIR_ISI, 1)
	vm.trigger_scoop()
	vm._process(0.02)
	var fill_displayed_id: int = vm.get_displayed_item_id()
	var fill_scoop_t: float = vm.get_scoop_timer_for_test()
	var fill_equip_t: float = vm._equip_t

	vm.queue_free(); inv.free()
	if not is_equal_approx(started_at, 1.0):
		return "trigger_scoop() must set scoop timer to 1.0 (got %.3f)" % started_at
	if not (min_z > -0.35 and max_z < -0.052):
		return "Scoop Z range [%.3f, %.3f] clips near plane or capsule" % [min_z, max_z]
	if not scoop_cleared:
		return "Switching items must cancel scoop animation"
	if fill_displayed_id != _Items.TABUNG_AIR_ISI or fill_scoop_t <= 0.5 or not is_equal_approx(fill_equip_t, 1.0):
		return "TABUNG_AIR->TABUNG_AIR_ISI fill must preserve scoop & equip_t=1.0 (id=%d, scoop=%.3f, equip=%.3f)" % [fill_displayed_id, fill_scoop_t, fill_equip_t]
	return "OK"


func test_scoop_and_consume_mutually_exclusive_with_sharp_dip_lift_curve() -> String:
	var inv = _Inventory.new()
	var vm = _Viewmodel.new()
	vm.inventory = inv
	add_child(inv)
	add_child(vm)
	vm._ready()

	inv.add_item(_Items.TABUNG_AIR, 1)
	vm._process(0.25)
	var base_y: float = vm.position.y

	# Mutually exclusive timers: scoop cancels consume, consume cancels scoop.
	vm.trigger_consume()
	vm.trigger_scoop()
	var scoop_cancels_consume: bool = is_zero_approx(vm.get_consume_timer_for_test()) and is_equal_approx(vm.get_scoop_timer_for_test(), 1.0)
	vm.trigger_consume()
	var consume_cancels_scoop: bool = is_zero_approx(vm.get_scoop_timer_for_test()) and is_equal_approx(vm.get_consume_timer_for_test(), 1.0)

	# Sharp dip-then-lift curve during trigger_scoop(), staying inside camera Z bounds (-0.35, -0.052).
	vm.trigger_scoop()
	var early_min_y: float = 99.0
	var late_max_y: float = -99.0
	var min_z: float = 0.0
	var max_z: float = -99.0
	for i in range(24):
		vm._process(0.012)
		var b: AABB = vm.get_world_mesh_aabb_in_camera_for_test()
		min_z = minf(min_z, b.position.z)
		max_z = maxf(max_z, b.end.z)
		if i < 12:
			early_min_y = minf(early_min_y, vm.position.y)
		else:
			late_max_y = maxf(late_max_y, vm.position.y)

	# Also check consume Z bounds.
	vm.trigger_consume()
	for _j in range(16):
		vm._process(0.02)
		var cb: AABB = vm.get_world_mesh_aabb_in_camera_for_test()
		min_z = minf(min_z, cb.position.z)
		max_z = maxf(max_z, cb.end.z)

	vm.queue_free(); inv.free()
	if not scoop_cancels_consume:
		return "trigger_scoop() must reset _consume_t to 0.0"
	if not consume_cancels_scoop:
		return "trigger_consume() must reset _scoop_t to 0.0"
	if early_min_y >= base_y - 0.025 or late_max_y <= base_y + 0.015:
		return "Scoop curve must dip clearly below base_y (%.3f -> %.3f) then lift above (%.3f)" % [base_y, early_min_y, late_max_y]
	if not (min_z > -0.35 and max_z < -0.052):
		return "Scoop/consume Z range [%.3f, %.3f] clips near plane (-0.052) or capsule (-0.35)" % [min_z, max_z]
	return "OK"


func test_shield_block_pose_stays_within_camera_z_bounds() -> String:
	var _Player := preload("res://scripts/player/player_controller.gd")
	var inv = _Inventory.new()
	var player: CharacterBody3D = _Player.new()
	var vm = _Viewmodel.new()
	vm.inventory = inv
	vm.player_body = player
	add_child(inv)
	add_child(player)
	add_child(vm)
	vm._ready()

	inv.add_item(_Items.PERISAI_KAYU, 1)
	# Settle equip animation in idle pose.
	for _i in range(8):
		vm._process(0.1)
	var idle_x: float = vm.position.x
	var idle_y: float = vm.position.y

	# Raise shield guard pose and verify smooth blend + strict Z bounds (-0.35, -0.052).
	player.is_blocking = true
	var min_pos_z: float = 0.0
	var max_pos_z: float = -99.0
	var min_box_z: float = 0.0
	var max_box_z: float = -99.0
	for _j in range(8):
		vm._process(0.1)
		min_pos_z = minf(min_pos_z, vm.position.z)
		max_pos_z = maxf(max_pos_z, vm.position.z)
		var b: AABB = vm.get_world_mesh_aabb_in_camera_for_test()
		min_box_z = minf(min_box_z, b.position.z)
		max_box_z = maxf(max_box_z, b.end.z)

	var guard_x: float = vm.position.x
	var guard_y: float = vm.position.y

	# Also check weapon forward thrust swing stays strictly within (-0.35, -0.052).
	player.is_blocking = false
	inv.clear_all()
	inv.add_item(_Items.TOMBAK_BESI, 1)
	for _k in range(6):
		vm._process(0.05)
	vm.trigger_swing()
	for _m in range(12):
		vm._process(0.025)
		min_pos_z = minf(min_pos_z, vm.position.z)
		max_pos_z = maxf(max_pos_z, vm.position.z)
		var wb: AABB = vm.get_world_mesh_aabb_in_camera_for_test()
		min_box_z = minf(min_box_z, wb.position.z)
		max_box_z = maxf(max_box_z, wb.end.z)

	vm.queue_free(); player.queue_free(); inv.free()
	if not (min_pos_z > -0.35 and max_pos_z < -0.052):
		return "Shield/weapon position.z [%.3f, %.3f] outside (-0.35, -0.052)" % [min_pos_z, max_pos_z]
	if not (min_box_z > -0.35 and max_box_z < -0.052):
		return "Shield/weapon mesh AABB Z [%.3f, %.3f] outside (-0.35, -0.052)" % [min_box_z, max_box_z]
	if guard_x >= idle_x - 0.03 or guard_y <= idle_y + 0.015:
		return "Shield guard pose did not shift inward/upward (idle=(%.3f,%.3f) guard=(%.3f,%.3f))" % [idle_x, idle_y, guard_x, guard_y]
	return "OK"
