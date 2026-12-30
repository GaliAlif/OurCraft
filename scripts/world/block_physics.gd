class_name BlockPhysics
extends Node

signal blocks_harvested(block_id: int, count: int)

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")

const MAX_TREE_LOGS: int = 48
const FELL_INTERVAL: float = 0.06
const FELL_PER_TICK: int = 5
const FALL_INTERVAL: float = 0.08
const FALL_STEPS_PER_TICK: int = 8
const WATER_MAX_LEVEL: int = 7
const LAVA_MAX_LEVEL: int = 3
const WATER_FLOW_INTERVAL: float = 0.22
const LAVA_FLOW_INTERVAL: float = 0.65
const FLUID_STEPS_PER_TICK: int = 24
const HORIZ_DIRS: Array[Vector3i] = [
	Vector3i(1, 0, 0),
	Vector3i(-1, 0, 0),
	Vector3i(0, 0, 1),
	Vector3i(0, 0, -1),
]

@export var chunk_manager: Node3D
@export var block_meta_store: Node

var _felling_queue: Array[Vector3i] = []
var _felling_set: Dictionary = {}
var _falling_queue: Array[Vector3i] = []
var _falling_set: Dictionary = {}
var _water_queue: Array[Vector3i] = []
var _water_set: Dictionary = {}
var _lava_queue: Array[Vector3i] = []
var _lava_set: Dictionary = {}

var _fell_accum: float = 0.0
var _fall_accum: float = 0.0
var _water_accum: float = 0.0
var _lava_accum: float = 0.0


func clear_queues() -> void:
	_felling_queue.clear()
	_felling_set.clear()
	_falling_queue.clear()
	_falling_set.clear()
	_water_queue.clear()
	_water_set.clear()
	_lava_queue.clear()
	_lava_set.clear()
	_fell_accum = 0.0
	_fall_accum = 0.0
	_water_accum = 0.0
	_lava_accum = 0.0


func _process(delta: float) -> void:
	if chunk_manager == null:
		return
	if not _felling_queue.is_empty():
		_fell_accum += delta
		if _fell_accum >= FELL_INTERVAL:
			_fell_accum = 0.0
			step_felling_tick()
	else:
		_fell_accum = 0.0

	if not _falling_queue.is_empty():
		_fall_accum += delta
		if _fall_accum >= FALL_INTERVAL:
			_fall_accum = 0.0
			step_falling_tick()
	else:
		_fall_accum = 0.0

	if not _water_queue.is_empty():
		_water_accum += delta
		if _water_accum >= WATER_FLOW_INTERVAL:
			_water_accum = 0.0
			step_fluid_tick(_Blocks.AIR)
	else:
		_water_accum = 0.0

	if not _lava_queue.is_empty():
		_lava_accum += delta
		if _lava_accum >= LAVA_FLOW_INTERVAL:
			_lava_accum = 0.0
			step_fluid_tick(_Blocks.LAVA)
	else:
		_lava_accum = 0.0


func get_pending_fluid_count() -> int:
	return _water_queue.size() + _lava_queue.size()


func get_pending_count() -> int:
	return _felling_queue.size() + _falling_queue.size() + _water_queue.size() + _lava_queue.size()


func on_block_broken(wpos: Vector3i, broken_id: int) -> void:
	if chunk_manager == null:
		return
	if _Blocks.is_natural_log(broken_id):
		_queue_tree_felling(wpos, broken_id)
	elif broken_id == _Blocks.BAMBU:
		_queue_bamboo_collapse(wpos)

	var above := wpos + Vector3i(0, 1, 0)
	var above_bid: int = int(chunk_manager.get_block_world(above))
	if above_bid == _Blocks.BAMBU:
		_queue_bamboo_collapse(wpos)
	elif above_bid == _Blocks.PADI_LIAR or above_bid == _Blocks.OBOR_BAMBU or above_bid == _Blocks.SEMAK_KERING or _Blocks.is_crop(above_bid):
		_enqueue_felling(above)
	elif _Blocks.is_falling_block(above_bid):
		_enqueue_falling(above)

	enqueue_fluid_around(wpos)


func on_block_placed(wpos: Vector3i, placed_id: int) -> void:
	if chunk_manager == null:
		return
	if _Blocks.is_falling_block(placed_id):
		_enqueue_falling(wpos)
	if placed_id == _Blocks.AIR or placed_id == _Blocks.LAVA:
		enqueue_fluid(wpos, placed_id)
	enqueue_fluid_around(wpos)


func _enqueue_felling(pos: Vector3i) -> void:
	if _felling_set.has(pos):
		return
	_felling_set[pos] = true
	_felling_queue.append(pos)


func _enqueue_falling(pos: Vector3i) -> void:
	if pos.y <= 1 or pos.y >= _Math.CHUNK_H or _falling_set.has(pos):
		return
	_falling_set[pos] = true
	_falling_queue.append(pos)


func _try_enqueue_falling(pos: Vector3i) -> void:
	if pos.y <= 1 or pos.y >= _Math.CHUNK_H:
		return
	var bid: int = int(chunk_manager.get_block_world(pos))
	if _Blocks.is_falling_block(bid):
		_enqueue_falling(pos)


func _queue_bamboo_collapse(broken_pos: Vector3i) -> void:
	var y: int = broken_pos.y + 1
	while y < _Math.CHUNK_H:
		var p := Vector3i(broken_pos.x, y, broken_pos.z)
		if int(chunk_manager.get_block_world(p)) != _Blocks.BAMBU:
			break
		_enqueue_felling(p)
		y += 1


func _queue_tree_felling(origin: Vector3i, log_id: int) -> void:
	var logs: Array[Vector3i] = []
	var log_set: Dictionary = {}
	var frontier: Array[Vector3i] = [origin]
	var visited: Dictionary = {origin: true}

	while not frontier.is_empty() and logs.size() < MAX_TREE_LOGS:
		var cur: Vector3i = frontier.pop_front()
		for dy in range(0, 2):
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					if dx == 0 and dy == 0 and dz == 0:
						continue
					var nxt := Vector3i(cur.x + dx, cur.y + dy, cur.z + dz)
					if nxt.y < origin.y or nxt.y >= _Math.CHUNK_H or visited.has(nxt):
						continue
					visited[nxt] = true
					if int(chunk_manager.get_block_world(nxt)) == log_id:
						if logs.size() < MAX_TREE_LOGS:
							logs.append(nxt)
							log_set[nxt] = true
							frontier.append(nxt)

	if logs.is_empty():
		return

	# Collect nearby leaves & coconuts belonging to felled logs (skip foliage touching an unfelled trunk).
	var foliage: Array[Vector3i] = []
	var foliage_set: Dictionary = {}
	for lp in logs:
		for dy in range(-1, 3):
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					var fp := Vector3i(lp.x + dx, lp.y + dy, lp.z + dz)
					if fp.y <= 0 or fp.y >= _Math.CHUNK_H or foliage_set.has(fp) or log_set.has(fp):
						continue
					var bid: int = int(chunk_manager.get_block_world(fp))
					if not _Blocks.is_tree_foliage(bid):
						continue
					if _touches_other_log(fp, log_set):
						continue
					foliage_set[fp] = true
					foliage.append(fp)

	logs.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.y < b.y)
	foliage.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.y < b.y)

	for p in logs:
		_enqueue_felling(p)
	for p in foliage:
		_enqueue_felling(p)


func _touches_other_log(pos: Vector3i, felled_logs: Dictionary) -> bool:
	for dy in range(-1, 2):
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dy == 0 and dz == 0:
					continue
				var nb := Vector3i(pos.x + dx, pos.y + dy, pos.z + dz)
				if felled_logs.has(nb):
					continue
				if _Blocks.is_natural_log(int(chunk_manager.get_block_world(nb))):
					return true
	return false


func step_felling_tick() -> int:
	if chunk_manager == null or _felling_queue.is_empty():
		return 0
	var count: int = mini(FELL_PER_TICK, _felling_queue.size())
	var felled: int = 0
	var drops: Dictionary = {}

	for _i in range(count):
		var pos: Vector3i = _felling_queue.pop_front()
		_felling_set.erase(pos)
		var bid: int = int(chunk_manager.get_block_world(pos))
		if bid == _Blocks.UDARA or not _Blocks.is_breakable(bid):
			continue
		if chunk_manager.set_block_world(pos, _Blocks.UDARA):
			felled += 1
			_record_plant_drop(drops, bid)
			_try_enqueue_falling(pos + Vector3i(0, 1, 0))

	for bid in drops.keys():
		blocks_harvested.emit(int(bid), int(drops[bid]))
	return felled


func _has_adjacent_water(pos: Vector3i) -> bool:
	for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		if int(chunk_manager.get_block_world(pos + d)) == _Blocks.AIR:
			return true
	return false


func step_falling_tick() -> int:
	if chunk_manager == null or _falling_queue.is_empty():
		return 0
	var count: int = mini(FALL_STEPS_PER_TICK, _falling_queue.size())
	var moved: int = 0
	var crushed_drops: Dictionary = {}

	for _i in range(count):
		var pos: Vector3i = _falling_queue.pop_front()
		_falling_set.erase(pos)
		if pos.y <= 1 or pos.y >= _Math.CHUNK_H:
			continue
		var bid: int = int(chunk_manager.get_block_world(pos))
		if not _Blocks.is_falling_block(bid):
			continue
		var below := Vector3i(pos.x, pos.y - 1, pos.z)
		var below_bid: int = int(chunk_manager.get_block_world(below))
		if below_bid == _Blocks.UDARA or _Blocks.is_liquid(below_bid) or _Blocks.is_cross_plant(below_bid):
			if _Blocks.is_cross_plant(below_bid):
				_record_plant_drop(crushed_drops, below_bid)
			var vacate_bid: int = _Blocks.AIR if _has_adjacent_water(pos) else _Blocks.UDARA
			chunk_manager.set_block_world(pos, vacate_bid)
			chunk_manager.set_block_world(below, bid)
			moved += 1
			_enqueue_falling(below)
			_try_enqueue_falling(Vector3i(pos.x, pos.y + 1, pos.z))

	for dbid in crushed_drops.keys():
		blocks_harvested.emit(int(dbid), int(crushed_drops[dbid]))
	return moved


func _is_loaded(pos: Vector3i) -> bool:
	if chunk_manager == null:
		return false
	if chunk_manager.has_method("is_chunk_loaded_at"):
		return bool(chunk_manager.is_chunk_loaded_at(pos))
	return true


func _meta_store() -> Node:
	if block_meta_store != null:
		return block_meta_store
	if chunk_manager != null:
		var cm_store: Variant = chunk_manager.get("block_meta_store")
		if cm_store is Node:
			return cm_store
	return null


func _get_fluid_level(pos: Vector3i) -> int:
	var store: Node = _meta_store()
	if store != null and store.has_method("get_fluid_level"):
		return int(store.get_fluid_level(pos))
	return 0


func _set_fluid_meta(pos: Vector3i, level: int) -> void:
	var store: Node = _meta_store()
	if store != null and store.has_method("set_fluid_level"):
		store.set_fluid_level(pos, level)


func _remove_fluid_meta(pos: Vector3i) -> void:
	var store: Node = _meta_store()
	if store != null and store.has_method("remove_fluid"):
		store.remove_fluid(pos)


func _mark_visual_dirty(pos: Vector3i) -> void:
	if chunk_manager != null and chunk_manager.has_method("mark_block_visual_dirty"):
		chunk_manager.mark_block_visual_dirty(pos, false)


func _record_plant_drop(drops: Dictionary, bid: int) -> void:
	if bid == _Blocks.PADI_1 or bid == _Blocks.PADI_2:
		drops[_Items.BIBIT_PADI] = int(drops.get(_Items.BIBIT_PADI, 0)) + 1
	elif bid == _Blocks.PADI_3:
		drops[_Blocks.PADI_LIAR] = int(drops.get(_Blocks.PADI_LIAR, 0)) + 2
		drops[_Items.BIBIT_PADI] = int(drops.get(_Items.BIBIT_PADI, 0)) + 1
	else:
		drops[bid] = int(drops.get(bid, 0)) + 1


func _liquid_reaction_block(liquid_id: int, target_pos: Vector3i) -> int:
	if liquid_id == _Blocks.AIR and _get_fluid_level(target_pos) == 0:
		return _Blocks.OBSIDIAN
	return _Blocks.BATU


func enqueue_fluid(pos: Vector3i, liquid_id: int) -> void:
	if chunk_manager == null or pos.y <= 0 or pos.y >= _Math.CHUNK_H or not _is_loaded(pos):
		return
	if liquid_id == _Blocks.AIR:
		if _water_set.has(pos):
			return
		_water_set[pos] = true
		_water_queue.append(pos)
	elif liquid_id == _Blocks.LAVA:
		if _lava_set.has(pos):
			return
		_lava_set[pos] = true
		_lava_queue.append(pos)


func enqueue_fluid_around(wpos: Vector3i) -> void:
	if chunk_manager == null:
		return
	var check_dirs: Array[Vector3i] = [
		Vector3i.ZERO,
		Vector3i.UP,
		Vector3i.DOWN,
		Vector3i(1, 0, 0),
		Vector3i(-1, 0, 0),
		Vector3i(0, 0, 1),
		Vector3i(0, 0, -1),
	]
	for d in check_dirs:
		var p: Vector3i = wpos + d
		if p.y <= 0 or p.y >= _Math.CHUNK_H or not _is_loaded(p):
			continue
		var bid: int = int(chunk_manager.get_block_world(p))
		if bid == _Blocks.AIR or bid == _Blocks.LAVA:
			enqueue_fluid(p, bid)


func _enqueue_fluid_neighbors_of_type(pos: Vector3i, liquid_id: int, include_self: bool) -> void:
	if include_self:
		enqueue_fluid(pos, liquid_id)
	var below: Vector3i = pos + Vector3i.DOWN
	if below.y > 0 and _is_loaded(below) and int(chunk_manager.get_block_world(below)) == liquid_id:
		enqueue_fluid(below, liquid_id)
	for d in HORIZ_DIRS:
		var nb: Vector3i = pos + d
		if _is_loaded(nb) and int(chunk_manager.get_block_world(nb)) == liquid_id:
			enqueue_fluid(nb, liquid_id)


func _flow_into_cell(target: Vector3i, liquid_id: int, other_liquid: int, new_level: int, washed_drops: Dictionary) -> Dictionary:
	var target_bid: int = int(chunk_manager.get_block_world(target))
	if target_bid == other_liquid:
		var solid_out: int = _liquid_reaction_block(liquid_id, target)
		_remove_fluid_meta(target)
		chunk_manager.set_block_world(target, solid_out)
		enqueue_fluid_around(target)
		return {"changed": true, "fell": false}
	if target_bid == _Blocks.UDARA or _Blocks.is_washable_plant(target_bid):
		if _Blocks.is_washable_plant(target_bid):
			_record_plant_drop(washed_drops, target_bid)
			if target_bid == _Blocks.BAMBU:
				_queue_bamboo_collapse(target)
		chunk_manager.set_block_world(target, liquid_id)
		_set_fluid_meta(target, new_level)
		_mark_visual_dirty(target)
		enqueue_fluid(target, liquid_id)
		return {"changed": true, "fell": true}
	if target_bid == liquid_id:
		var cur_lvl: int = _get_fluid_level(target)
		if cur_lvl > new_level:
			_set_fluid_meta(target, new_level)
			_mark_visual_dirty(target)
			enqueue_fluid(target, liquid_id)
			return {"changed": true, "fell": true}
		return {"changed": false, "fell": true}
	return {"changed": false, "fell": false}


func step_fluid_tick(liquid_id: int) -> int:
	if chunk_manager == null:
		return 0
	var queue: Array[Vector3i]
	var qset: Dictionary
	var max_level: int
	var other_liquid: int
	if liquid_id == _Blocks.AIR:
		queue = _water_queue
		qset = _water_set
		max_level = WATER_MAX_LEVEL
		other_liquid = _Blocks.LAVA
	elif liquid_id == _Blocks.LAVA:
		queue = _lava_queue
		qset = _lava_set
		max_level = LAVA_MAX_LEVEL
		other_liquid = _Blocks.AIR
	else:
		return 0

	if queue.is_empty():
		return 0

	var steps: int = mini(FLUID_STEPS_PER_TICK, queue.size())
	var changes: int = 0
	var washed_drops: Dictionary = {}

	for _i in range(steps):
		var pos: Vector3i = queue.pop_front()
		qset.erase(pos)
		if pos.y <= 0 or pos.y >= _Math.CHUNK_H or not _is_loaded(pos):
			continue
		var bid: int = int(chunk_manager.get_block_world(pos))
		if bid != liquid_id:
			continue

		var level: int = _get_fluid_level(pos)

		# A. Source-supply validation / decay for flowing cells (level > 0).
		if level > 0:
			var expected: int = max_level + 1
			var above: Vector3i = pos + Vector3i.UP
			if above.y < _Math.CHUNK_H and _is_loaded(above) and int(chunk_manager.get_block_world(above)) == liquid_id:
				expected = 1
			else:
				for d in HORIZ_DIRS:
					var nb: Vector3i = pos + d
					if not _is_loaded(nb):
						continue
					if int(chunk_manager.get_block_world(nb)) == liquid_id:
						var nb_lvl: int = _get_fluid_level(nb)
						if nb_lvl < max_level:
							expected = mini(expected, nb_lvl + 1)

			if expected > max_level:
				_remove_fluid_meta(pos)
				chunk_manager.set_block_world(pos, _Blocks.UDARA)
				changes += 1
				_enqueue_fluid_neighbors_of_type(pos, liquid_id, false)
				continue
			if expected != level:
				_set_fluid_meta(pos, expected)
				_mark_visual_dirty(pos)
				changes += 1
				_enqueue_fluid_neighbors_of_type(pos, liquid_id, true)
				continue

		# B. Downward flow / reaction.
		var fell_down: bool = false
		var below: Vector3i = pos + Vector3i.DOWN
		if below.y > 0 and _is_loaded(below):
			var res_down: Dictionary = _flow_into_cell(below, liquid_id, other_liquid, 1, washed_drops)
			if bool(res_down.changed):
				changes += 1
			fell_down = bool(res_down.fell)

		# C. Horizontal spread / reaction (only when not falling into open/same-liquid below and below max_level).
		if not fell_down and level < max_level:
			for d in HORIZ_DIRS:
				var nb: Vector3i = pos + d
				if not _is_loaded(nb):
					continue
				var res_h: Dictionary = _flow_into_cell(nb, liquid_id, other_liquid, level + 1, washed_drops)
				if bool(res_h.changed):
					changes += 1

	for drop_id in washed_drops.keys():
		blocks_harvested.emit(int(drop_id), int(washed_drops[drop_id]))
	return changes
