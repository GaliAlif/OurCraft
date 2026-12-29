extends Node

const BlockRegistryScript := preload("res://scripts/core/block_registry.gd")
const ChunkManagerScript := preload("res://scripts/world/chunk_manager.gd")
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
