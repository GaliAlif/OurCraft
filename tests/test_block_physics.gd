extends Node

const BlockRegistryScript := preload("res://scripts/core/block_registry.gd")
const ItemCatalogScript := preload("res://scripts/core/item_catalog.gd")
const ChunkManagerScript := preload("res://scripts/world/chunk_manager.gd")
const BlockMetaStoreScript := preload("res://scripts/world/block_meta_store.gd")
const BlockPhysicsScript := preload("res://scripts/world/block_physics.gd")


func _setup_world() -> Array:
	var cm: Node3D = ChunkManagerScript.new()
	cm.world_seed = 1337
	cm.render_distance = 3
	add_child(cm)
	cm.initialize_spawn()
	# Clear a clean test arena above terrain in chunk (0,0) at y=60..75
	for y in range(58, 76):
		for z in range(2, 14):
			for x in range(2, 14):
				cm.set_block_world(Vector3i(x, y, z), BlockRegistryScript.UDARA)
	var bp: Node = BlockPhysicsScript.new()
	bp.chunk_manager = cm
	add_child(bp)
	return [cm, bp]


func test_tree_felling_cascades_logs_leaves_and_coconuts() -> String:
	var pair := _setup_world()
	var cm: Node3D = pair[0]
	var bp: Node = pair[1]

	var harvested: Dictionary = {}
	bp.blocks_harvested.connect(func(bid: int, cnt: int) -> void:
		harvested[bid] = int(harvested.get(bid, 0)) + cnt
	)

	# Build 4-log palm + 3 leaves + 1 coconut at (7, 60..64, 7)
	for dy in range(4):
		cm.set_block_world(Vector3i(7, 60 + dy, 7), BlockRegistryScript.KAYU_KELAPA)
	cm.set_block_world(Vector3i(7, 64, 7), BlockRegistryScript.DAUN_KELAPA)
	cm.set_block_world(Vector3i(8, 64, 7), BlockRegistryScript.DAUN_KELAPA)
	cm.set_block_world(Vector3i(6, 64, 7), BlockRegistryScript.DAUN_KELAPA)
	cm.set_block_world(Vector3i(8, 63, 7), BlockRegistryScript.BUAH_KELAPA)

	# Break bottom log at (7, 60, 7)
	cm.set_block_world(Vector3i(7, 60, 7), BlockRegistryScript.UDARA)
	bp.on_block_broken(Vector3i(7, 60, 7), BlockRegistryScript.KAYU_KELAPA)

	var guard: int = 0
	while bp.get_pending_count() > 0 and guard < 40:
		bp.step_felling_tick()
		guard += 1

	var ok: bool = true
	var msg: String = "OK"
	for dy in range(1, 4):
		if cm.get_block_world(Vector3i(7, 60 + dy, 7)) != BlockRegistryScript.UDARA:
			ok = false
			msg = "upper log at y=%d did not fell" % (60 + dy)
	if ok and cm.get_block_world(Vector3i(8, 63, 7)) != BlockRegistryScript.UDARA:
		ok = false
		msg = "coconut did not fall with palm tree"
	if ok and int(harvested.get(BlockRegistryScript.KAYU_KELAPA, 0)) != 3:
		ok = false
		msg = "expected 3 felled logs harvested, got %d" % int(harvested.get(BlockRegistryScript.KAYU_KELAPA, 0))
	if ok and int(harvested.get(BlockRegistryScript.DAUN_KELAPA, 0)) != 3:
		ok = false
		msg = "expected 3 leaves harvested, got %d" % int(harvested.get(BlockRegistryScript.DAUN_KELAPA, 0))
	if ok and int(harvested.get(BlockRegistryScript.BUAH_KELAPA, 0)) != 1:
		ok = false
		msg = "expected 1 coconut harvested, got %d" % int(harvested.get(BlockRegistryScript.BUAH_KELAPA, 0))

	bp.queue_free()
	cm.queue_free()
	return msg


func test_tree_felling_ignores_planks_and_respects_cap() -> String:
	var pair := _setup_world()
	var cm: Node3D = pair[0]
	var bp: Node = pair[1]

	# Place wooden planks adjacent to a log, plus a 55-block log zigzag above.
	cm.set_block_world(Vector3i(4, 60, 7), BlockRegistryScript.PAPAN_KAYU)
	cm.set_block_world(Vector3i(4, 61, 7), BlockRegistryScript.PAPAN_KAYU)
	var placed_logs: int = 0
	for y in range(60, 72):
		for x in range(5, 10):
			cm.set_block_world(Vector3i(x, y, 7), BlockRegistryScript.KAYU_TROPIS)
			placed_logs += 1

	cm.set_block_world(Vector3i(5, 60, 7), BlockRegistryScript.UDARA)
	bp.on_block_broken(Vector3i(5, 60, 7), BlockRegistryScript.KAYU_TROPIS)

	var total_felled: int = 0
	var guard: int = 0
	while bp.get_pending_count() > 0 and guard < 100:
		total_felled += bp.step_felling_tick()
		guard += 1

	var plank_intact: bool = (
		cm.get_block_world(Vector3i(4, 60, 7)) == BlockRegistryScript.PAPAN_KAYU
		and cm.get_block_world(Vector3i(4, 61, 7)) == BlockRegistryScript.PAPAN_KAYU
	)
	bp.queue_free()
	cm.queue_free()

	if not plank_intact:
		return "tree felling destroyed adjacent PAPAN_KAYU player structure"
	if total_felled > BlockPhysicsScript.MAX_TREE_LOGS:
		return "tree felling exceeded MAX_TREE_LOGS (%d > %d)" % [total_felled, BlockPhysicsScript.MAX_TREE_LOGS]
	if total_felled != BlockPhysicsScript.MAX_TREE_LOGS:
		return "expected exactly MAX_TREE_LOGS (%d) felled from 60-log cluster, got %d" % [BlockPhysicsScript.MAX_TREE_LOGS, total_felled]
	return "OK"


func test_bamboo_collapse_upward_only() -> String:
	var pair := _setup_world()
	var cm: Node3D = pair[0]
	var bp: Node = pair[1]

	for y in range(60, 65):
		cm.set_block_world(Vector3i(7, y, 7), BlockRegistryScript.BAMBU)

	# Break y=61 -> y=62..64 must collapse, y=60 must stay.
	cm.set_block_world(Vector3i(7, 61, 7), BlockRegistryScript.UDARA)
	bp.on_block_broken(Vector3i(7, 61, 7), BlockRegistryScript.BAMBU)

	var guard: int = 0
	while bp.get_pending_count() > 0 and guard < 20:
		bp.step_felling_tick()
		guard += 1

	var base_ok: bool = cm.get_block_world(Vector3i(7, 60, 7)) == BlockRegistryScript.BAMBU
	var upper_clear: bool = (
		cm.get_block_world(Vector3i(7, 62, 7)) == BlockRegistryScript.UDARA
		and cm.get_block_world(Vector3i(7, 63, 7)) == BlockRegistryScript.UDARA
		and cm.get_block_world(Vector3i(7, 64, 7)) == BlockRegistryScript.UDARA
	)
	bp.queue_free()
	cm.queue_free()

	if not base_ok:
		return "lower bamboo at y=60 must stay intact"
	if not upper_clear:
		return "upper bamboo segments did not collapse"
	return "OK"


func test_falling_block_settles_through_water_and_stops_on_solid() -> String:
	var pair := _setup_world()
	var cm: Node3D = pair[0]
	var bp: Node = pair[1]

	# Floor BATU at y=60, water AIR at y=61, UDARA at y=62..63, PASIR at y=64, ABU_VULKANIK at y=65.
	cm.set_block_world(Vector3i(7, 60, 7), BlockRegistryScript.BATU)
	cm.set_block_world(Vector3i(7, 61, 7), BlockRegistryScript.AIR)
	cm.set_block_world(Vector3i(7, 64, 7), BlockRegistryScript.PASIR)
	cm.set_block_world(Vector3i(7, 65, 7), BlockRegistryScript.ABU_VULKANIK)

	bp.on_block_placed(Vector3i(7, 64, 7), BlockRegistryScript.PASIR)

	var guard: int = 0
	while bp.get_pending_count() > 0 and guard < 40:
		bp.step_falling_tick()
		guard += 1

	var b61: int = cm.get_block_world(Vector3i(7, 61, 7))
	var b62: int = cm.get_block_world(Vector3i(7, 62, 7))
	var b64: int = cm.get_block_world(Vector3i(7, 64, 7))
	var bedrock: int = cm.get_block_world(Vector3i(7, 0, 7))
	bp.queue_free()
	cm.queue_free()

	if b61 != BlockRegistryScript.PASIR:
		return "expected PASIR settled at y=61, got %d" % b61
	if b62 != BlockRegistryScript.ABU_VULKANIK:
		return "expected ABU_VULKANIK settled at y=62, got %d" % b62
	if b64 != BlockRegistryScript.UDARA:
		return "expected y=64 vacated to UDARA, got %d" % b64
	if bedrock != BlockRegistryScript.BATU_DASAR:
		return "bedrock at y=0 was corrupted"
	return "OK"


func test_falling_block_preserves_water_and_passes_lava_and_plants() -> String:
	var pair := _setup_world()
	var cm: Node3D = pair[0]
	var bp: Node = pair[1]

	var harvested: Dictionary = {}
	bp.blocks_harvested.connect(func(bid: int, cnt: int) -> void:
		harvested[bid] = int(harvested.get(bid, 0)) + cnt
	)

	# Floor BATU at y=60, LAVA at y=61, water AIR at y=62 (adjacent water at (8,62,7)), PADI_LIAR at y=63, PASIR at y=64.
	cm.set_block_world(Vector3i(7, 60, 7), BlockRegistryScript.BATU)
	cm.set_block_world(Vector3i(7, 61, 7), BlockRegistryScript.LAVA)
	cm.set_block_world(Vector3i(7, 62, 7), BlockRegistryScript.AIR)
	cm.set_block_world(Vector3i(8, 62, 7), BlockRegistryScript.AIR)
	cm.set_block_world(Vector3i(7, 63, 7), BlockRegistryScript.PADI_LIAR)
	cm.set_block_world(Vector3i(7, 64, 7), BlockRegistryScript.PASIR)

	bp.on_block_placed(Vector3i(7, 64, 7), BlockRegistryScript.PASIR)
	var guard: int = 0
	while bp.get_pending_count() > 0 and guard < 40:
		bp.step_falling_tick()
		guard += 1

	var b61: int = cm.get_block_world(Vector3i(7, 61, 7))
	var b62: int = cm.get_block_world(Vector3i(7, 62, 7))
	var padi_drops: int = int(harvested.get(BlockRegistryScript.PADI_LIAR, 0))
	bp.queue_free()
	cm.queue_free()

	if b61 != BlockRegistryScript.PASIR:
		return "expected PASIR to pass PADI_LIAR/AIR/LAVA and land at y=61, got %d" % b61
	if b62 != BlockRegistryScript.AIR:
		return "falling PASIR erased adjacent water at y=62 (got %d)" % b62
	if padi_drops != 1:
		return "expected displaced PADI_LIAR to be harvested once, got %d" % padi_drops
	return "OK"


func test_breaking_ground_under_bamboo_and_padi_collapses_plants() -> String:
	var pair := _setup_world()
	var cm: Node3D = pair[0]
	var bp: Node = pair[1]

	cm.set_block_world(Vector3i(5, 60, 7), BlockRegistryScript.TANAH_SUBUR)
	cm.set_block_world(Vector3i(5, 61, 7), BlockRegistryScript.PADI_LIAR)
	cm.set_block_world(Vector3i(9, 60, 7), BlockRegistryScript.RUMPUT_RAWA)
	for y in range(61, 64):
		cm.set_block_world(Vector3i(9, y, 7), BlockRegistryScript.BAMBU)

	cm.set_block_world(Vector3i(5, 60, 7), BlockRegistryScript.UDARA)
	bp.on_block_broken(Vector3i(5, 60, 7), BlockRegistryScript.TANAH_SUBUR)
	cm.set_block_world(Vector3i(9, 60, 7), BlockRegistryScript.UDARA)
	bp.on_block_broken(Vector3i(9, 60, 7), BlockRegistryScript.RUMPUT_RAWA)

	var guard: int = 0
	while bp.get_pending_count() > 0 and guard < 30:
		bp.step_felling_tick()
		guard += 1

	var padi_left: int = cm.get_block_world(Vector3i(5, 61, 7))
	var bam1: int = cm.get_block_world(Vector3i(9, 61, 7))
	var bam3: int = cm.get_block_world(Vector3i(9, 63, 7))
	bp.queue_free()
	cm.queue_free()

	if padi_left != BlockRegistryScript.UDARA:
		return "PADI_LIAR remained floating after soil broken"
	if bam1 != BlockRegistryScript.UDARA or bam3 != BlockRegistryScript.UDARA:
		return "BAMBU remained floating after ground broken"
	return "OK"


func test_breaking_ground_under_torch_and_dry_bush_collapses_and_harvests() -> String:
	var pair := _setup_world()
	var cm: Node3D = pair[0]
	var bp: Node = pair[1]

	var harvested: Dictionary = {}
	bp.blocks_harvested.connect(func(bid: int, cnt: int) -> void:
		harvested[bid] = int(harvested.get(bid, 0)) + cnt
	)

	cm.set_block_world(Vector3i(5, 60, 7), BlockRegistryScript.BATU)
	cm.set_block_world(Vector3i(5, 61, 7), BlockRegistryScript.OBOR_BAMBU)
	cm.set_block_world(Vector3i(9, 60, 7), BlockRegistryScript.BATU_VULKANIK)
	cm.set_block_world(Vector3i(9, 61, 7), BlockRegistryScript.SEMAK_KERING)

	cm.set_block_world(Vector3i(5, 60, 7), BlockRegistryScript.UDARA)
	bp.on_block_broken(Vector3i(5, 60, 7), BlockRegistryScript.BATU)
	cm.set_block_world(Vector3i(9, 60, 7), BlockRegistryScript.UDARA)
	bp.on_block_broken(Vector3i(9, 60, 7), BlockRegistryScript.BATU_VULKANIK)

	var guard: int = 0
	while bp.get_pending_count() > 0 and guard < 30:
		bp.step_felling_tick()
		guard += 1

	var torch_left: int = cm.get_block_world(Vector3i(5, 61, 7))
	var bush_left: int = cm.get_block_world(Vector3i(9, 61, 7))
	var torch_drops: int = int(harvested.get(BlockRegistryScript.OBOR_BAMBU, 0))
	var bush_drops: int = int(harvested.get(BlockRegistryScript.SEMAK_KERING, 0))
	bp.queue_free()
	cm.queue_free()

	if torch_left != BlockRegistryScript.UDARA:
		return "OBOR_BAMBU remained floating after support broken"
	if bush_left != BlockRegistryScript.UDARA:
		return "SEMAK_KERING remained floating after support broken"
	if torch_drops != 1:
		return "expected 1 OBOR_BAMBU harvested, got %d" % torch_drops
	if bush_drops != 1:
		return "expected 1 SEMAK_KERING harvested, got %d" % bush_drops
	return "OK"


func _setup_fluid_world() -> Array:
	var store: Node = BlockMetaStoreScript.new()
	add_child(store)
	var cm: Node3D = ChunkManagerScript.new()
	cm.world_seed = 1337
	cm.render_distance = 3
	cm.block_meta_store = store
	add_child(cm)
	cm.initialize_spawn()
	# Flat stone floor at y=61 and clean UDARA at y=62..66 across (-4..15, -1..15)
	for z in range(-1, 16):
		for x in range(-4, 16):
			cm.set_block_world(Vector3i(x, 61, z), BlockRegistryScript.BATU)
			for y in range(62, 67):
				cm.set_block_world(Vector3i(x, y, z), BlockRegistryScript.UDARA)
	var bp: Node = BlockPhysicsScript.new()
	bp.chunk_manager = cm
	bp.block_meta_store = store
	add_child(bp)
	return [cm, bp, store]


func test_water_and_lava_spread_respects_max_distance_and_step_cap() -> String:
	var triple := _setup_fluid_world()
	var cm: Node3D = triple[0]
	var bp: Node = triple[1]
	var store: Node = triple[2]

	# Place water source at (4, 62, 7) on flat stone floor
	var water_src := Vector3i(4, 62, 7)
	cm.set_block_world(water_src, BlockRegistryScript.AIR)
	store.set_fluid_level(water_src, 0)
	bp.on_block_placed(water_src, BlockRegistryScript.AIR)

	var guard: int = 0
	var max_step_changes: int = 0
	while bp.get_pending_fluid_count() > 0 and guard < 60:
		var ch: int = bp.step_fluid_tick(BlockRegistryScript.AIR)
		max_step_changes = maxi(max_step_changes, ch)
		guard += 1

	var msg: String = "OK"
	if guard >= 60:
		msg = "water spread did not settle within 60 ticks"
	elif max_step_changes > BlockPhysicsScript.FLUID_STEPS_PER_TICK:
		msg = "step_fluid_tick exceeded FLUID_STEPS_PER_TICK: %d" % max_step_changes
	else:
		for dist in range(1, 8):
			var p := Vector3i(4 + dist, 62, 7)
			if cm.get_block_world(p) != BlockRegistryScript.AIR:
				msg = "expected water at Manhattan dist %d (%s)" % [dist, str(p)]
				break
			if store.get_fluid_level(p) != dist:
				msg = "expected water level %d at dist %d, got %d" % [dist, dist, store.get_fluid_level(p)]
				break
		if msg == "OK" and cm.get_block_world(Vector3i(4 + 8, 62, 7)) != BlockRegistryScript.UDARA:
			msg = "water spread beyond max distance 7 to dist 8"

	if msg == "OK":
		# Test lava max distance 3 (and NOT 4) in separate area
		for z in range(2, 12):
			for x in range(0, 14):
				cm.set_block_world(Vector3i(x, 62, z), BlockRegistryScript.UDARA)
		bp.clear_queues()
		var lava_src := Vector3i(4, 62, 7)
		cm.set_block_world(lava_src, BlockRegistryScript.LAVA)
		store.set_fluid_level(lava_src, 0)
		bp.on_block_placed(lava_src, BlockRegistryScript.LAVA)

		var lguard: int = 0
		while bp.get_pending_fluid_count() > 0 and lguard < 30:
			bp.step_fluid_tick(BlockRegistryScript.LAVA)
			lguard += 1

		for dist in range(1, 4):
			var lp := Vector3i(4 + dist, 62, 7)
			if cm.get_block_world(lp) != BlockRegistryScript.LAVA:
				msg = "expected lava at dist %d" % dist
				break
			if store.get_fluid_level(lp) != dist:
				msg = "expected lava level %d at dist %d, got %d" % [dist, dist, store.get_fluid_level(lp)]
				break
		if msg == "OK" and cm.get_block_world(Vector3i(4 + 4, 62, 7)) != BlockRegistryScript.UDARA:
			msg = "lava spread beyond max distance 3 to dist 4"

	if msg == "OK":
		# Verify single step_fluid_tick never pops more than FLUID_STEPS_PER_TICK (24)
		for z in range(2, 12):
			for x in range(0, 14):
				cm.set_block_world(Vector3i(x, 62, z), BlockRegistryScript.UDARA)
		bp.clear_queues()
		for i in range(30):
			var sx: int = 1 + (i % 10)
			var sz: int = 2 + (i / 10) * 2
			var sp := Vector3i(sx, 62, sz)
			cm.set_block_world(sp, BlockRegistryScript.AIR)
			store.set_fluid_level(sp, 0)
			bp.enqueue_fluid(sp, BlockRegistryScript.AIR)
		var before_cnt: int = bp.get_pending_fluid_count()
		bp.step_fluid_tick(BlockRegistryScript.AIR)
		# Even with enqueued neighbors, at least (30 - 24) = 6 original sources remain + new neighbors
		if before_cnt != 30:
			msg = "expected 30 queued sources before cap test, got %d" % before_cnt
		elif bp.get_pending_fluid_count() < 6:
			msg = "step_fluid_tick processed more than FLUID_STEPS_PER_TICK (24)"
		elif cm.get_block_world(Vector3i(11, 62, 6)) != BlockRegistryScript.UDARA:
			msg = "step_fluid_tick popped beyond FLUID_STEPS_PER_TICK (source #30 at (10,62,6) already spread)"

	bp.queue_free()
	cm.queue_free()
	store.queue_free()
	return msg


func test_fluid_dries_up_when_source_removed_and_respects_unloaded_chunks() -> String:
	var triple := _setup_fluid_world()
	var cm: Node3D = triple[0]
	var bp: Node = triple[1]
	var store: Node = triple[2]

	var src := Vector3i(4, 62, 7)
	cm.set_block_world(src, BlockRegistryScript.AIR)
	store.set_fluid_level(src, 0)
	bp.on_block_placed(src, BlockRegistryScript.AIR)

	var guard: int = 0
	while bp.get_pending_fluid_count() > 0 and guard < 60:
		bp.step_fluid_tick(BlockRegistryScript.AIR)
		guard += 1

	# Remove source and notify BlockPhysics
	cm.set_block_world(src, BlockRegistryScript.UDARA)
	bp.on_block_broken(src, BlockRegistryScript.AIR)

	var dry_guard: int = 0
	while bp.get_pending_fluid_count() > 0 and dry_guard < 120:
		bp.step_fluid_tick(BlockRegistryScript.AIR)
		dry_guard += 1

	var msg: String = "OK"
	if bp.get_pending_fluid_count() != 0:
		msg = "fluid decay did not finish within 120 ticks (%d pending)" % bp.get_pending_fluid_count()
	else:
		for z in range(0, 15):
			for x in range(-3, 13):
				var p := Vector3i(x, 62, z)
				if cm.get_block_world(p) != BlockRegistryScript.UDARA:
					msg = "fluid cell did not dry up at %s (got %d)" % [str(p), cm.get_block_world(p)]
					break
				if store.get_fluid_level(p) != 0:
					msg = "leftover fluid meta at %s (level %d)" % [str(p), store.get_fluid_level(p)]
					break
			if msg != "OK":
				break

	if msg == "OK":
		# Review Focus #3: unload chunk (1, 0) while keeping chunk (0, 0) loaded.
		# With render_distance = 3 (keep_r = 4), viewer at (-4, 0) keeps (0,0) (dist_sq=16) and unloads (1,0) (dist_sq=25).
		cm.update_viewer_position(Vector3(-56.0, 64.0, 8.0))
		cm.unload_far_chunks_now()
		var edge := Vector3i(15, 62, 7)
		var outside := Vector3i(16, 62, 7)
		if not cm.is_chunk_loaded_at(edge) or cm.is_chunk_loaded_at(outside):
			msg = "precondition failed: edge loaded=%s outside loaded=%s" % [str(cm.is_chunk_loaded_at(edge)), str(cm.is_chunk_loaded_at(outside))]
		else:
			cm.set_block_world(edge, BlockRegistryScript.AIR)
			store.set_fluid_level(edge, 0)
			bp.on_block_placed(edge, BlockRegistryScript.AIR)
			var edge_guard: int = 0
			while bp.get_pending_fluid_count() > 0 and edge_guard < 40:
				bp.step_fluid_tick(BlockRegistryScript.AIR)
				edge_guard += 1
			if cm.is_chunk_loaded_at(outside):
				msg = "fluid tick loaded unloaded chunk (1,0)"
			elif cm.get_block_world(outside) != BlockRegistryScript.UDARA or store.get_fluid_level(outside) != 0:
				msg = "fluid mutated unloaded cell at (16, 62, 7)"
			elif cm.get_block_world(Vector3i(14, 62, 7)) != BlockRegistryScript.AIR:
				msg = "water at chunk edge failed to spread inward to (14, 62, 7)"

	bp.queue_free()
	cm.queue_free()
	store.queue_free()
	return msg


func test_water_lava_reaction_obsidian_vs_stone_and_plant_wash() -> String:
	var triple := _setup_fluid_world()
	var cm: Node3D = triple[0]
	var bp: Node = triple[1]
	var store: Node = triple[2]

	var harvested: Dictionary = {}
	bp.blocks_harvested.connect(func(bid: int, cnt: int) -> void:
		harvested[bid] = int(harvested.get(bid, 0)) + cnt
	)

	# Case 1: Water flowing into lava source (level == 0) produces OBSIDIAN
	var w1 := Vector3i(4, 62, 5)
	var lava_src := Vector3i(5, 62, 5)
	cm.set_block_world(w1, BlockRegistryScript.AIR)
	store.set_fluid_level(w1, 0)
	cm.set_block_world(lava_src, BlockRegistryScript.LAVA)
	store.set_fluid_level(lava_src, 0)
	bp.enqueue_fluid(w1, BlockRegistryScript.AIR)
	bp.step_fluid_tick(BlockRegistryScript.AIR)

	# Case 2: Water flowing into flowing lava (level == 1) produces BATU
	var w2 := Vector3i(4, 62, 9)
	var lava_flow := Vector3i(5, 62, 9)
	cm.set_block_world(w2, BlockRegistryScript.AIR)
	store.set_fluid_level(w2, 0)
	cm.set_block_world(lava_flow, BlockRegistryScript.LAVA)
	store.set_fluid_level(lava_flow, 1)
	bp.enqueue_fluid(w2, BlockRegistryScript.AIR)
	bp.step_fluid_tick(BlockRegistryScript.AIR)

	# Case 3: Water flowing over PADI_3 washes it away and emits PADI_LIAR + BIBIT_PADI (not raw PADI_3)
	var w3 := Vector3i(9, 62, 7)
	var crop_pos := Vector3i(10, 62, 7)
	cm.set_block_world(Vector3i(10, 61, 7), BlockRegistryScript.TANAH_GARAPAN_BASAH)
	cm.set_block_world(crop_pos, BlockRegistryScript.PADI_3)
	cm.set_block_world(w3, BlockRegistryScript.AIR)
	store.set_fluid_level(w3, 0)
	bp.enqueue_fluid(w3, BlockRegistryScript.AIR)
	bp.step_fluid_tick(BlockRegistryScript.AIR)

	var b_obs: int = cm.get_block_world(lava_src)
	var b_stone: int = cm.get_block_world(lava_flow)
	var b_crop: int = cm.get_block_world(crop_pos)
	var padi_liar_cnt: int = int(harvested.get(BlockRegistryScript.PADI_LIAR, 0))
	var bibit_cnt: int = int(harvested.get(ItemCatalogScript.BIBIT_PADI, 0))
	var raw_padi3_cnt: int = int(harvested.get(BlockRegistryScript.PADI_3, 0))

	bp.queue_free()
	cm.queue_free()
	store.queue_free()

	if b_obs != BlockRegistryScript.OBSIDIAN:
		return "expected water into lava source to produce OBSIDIAN, got %d" % b_obs
	if b_stone != BlockRegistryScript.BATU:
		return "expected water into flowing lava to produce BATU, got %d" % b_stone
	if b_crop != BlockRegistryScript.AIR:
		return "expected water to wash PADI_3 and replace with AIR, got %d" % b_crop
	if raw_padi3_cnt != 0:
		return "raw PADI_3 must never be emitted on wash, got %d" % raw_padi3_cnt
	if padi_liar_cnt != 2 or bibit_cnt != 1:
		return "expected PADI_3 wash to emit 2 PADI_LIAR + 1 BIBIT_PADI, got %d + %d" % [padi_liar_cnt, bibit_cnt]
	return "OK"


func test_v14_water_flowing_onto_bamboo_base_collapses_upper_stalk() -> String:
	var triple := _setup_fluid_world()
	var cm: Node3D = triple[0]
	var bp: Node = triple[1]
	var store: Node = triple[2]

	var harvested: Dictionary = {}
	bp.blocks_harvested.connect(func(bid: int, cnt: int) -> void:
		harvested[bid] = int(harvested.get(bid, 0)) + cnt
	)

	# 3-block BAMBU stalk at (6, 62..64, 7), water source at (5, 62, 7).
	for y in range(62, 65):
		cm.set_block_world(Vector3i(6, y, 7), BlockRegistryScript.BAMBU)
	var water_src := Vector3i(5, 62, 7)
	cm.set_block_world(water_src, BlockRegistryScript.AIR)
	store.set_fluid_level(water_src, 0)
	bp.enqueue_fluid(water_src, BlockRegistryScript.AIR)

	bp.step_fluid_tick(BlockRegistryScript.AIR)
	var guard: int = 0
	while bp._felling_queue.size() > 0 and guard < 20:
		bp.step_felling_tick()
		guard += 1

	var base_bid: int = cm.get_block_world(Vector3i(6, 62, 7))
	var mid_bid: int = cm.get_block_world(Vector3i(6, 63, 7))
	var top_bid: int = cm.get_block_world(Vector3i(6, 64, 7))
	var bamboo_drops: int = int(harvested.get(BlockRegistryScript.BAMBU, 0))

	bp.queue_free()
	cm.queue_free()
	store.queue_free()

	if base_bid != BlockRegistryScript.AIR:
		return "expected water to wash bamboo base into AIR, got %d" % base_bid
	if mid_bid != BlockRegistryScript.UDARA or top_bid != BlockRegistryScript.UDARA:
		return "expected upper bamboo blocks to collapse to UDARA, got mid=%d top=%d" % [mid_bid, top_bid]
	if bamboo_drops != 3:
		return "expected 3 BAMBU drops harvested (1 washed + 2 collapsed), got %d" % bamboo_drops
	return "OK"
