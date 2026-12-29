class_name BlockPhysics
extends Node

signal blocks_harvested(block_id: int, count: int)

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")

const MAX_TREE_LOGS: int = 48
const FELL_INTERVAL: float = 0.06
const FELL_PER_TICK: int = 5
const FALL_INTERVAL: float = 0.08
const FALL_STEPS_PER_TICK: int = 8

@export var chunk_manager: Node3D

var _felling_queue: Array[Vector3i] = []
var _felling_set: Dictionary = {}
var _falling_queue: Array[Vector3i] = []
var _falling_set: Dictionary = {}

var _fell_accum: float = 0.0
var _fall_accum: float = 0.0


func clear_queues() -> void:
	_felling_queue.clear()
	_felling_set.clear()
	_falling_queue.clear()
	_falling_set.clear()
	_fell_accum = 0.0
	_fall_accum = 0.0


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


func get_pending_count() -> int:
	return _felling_queue.size() + _falling_queue.size()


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
	elif above_bid == _Blocks.PADI_LIAR or above_bid == _Blocks.OBOR_BAMBU or above_bid == _Blocks.SEMAK_KERING:
		_enqueue_felling(above)
	elif _Blocks.is_falling_block(above_bid):
		_enqueue_falling(above)


func on_block_placed(wpos: Vector3i, placed_id: int) -> void:
	if chunk_manager == null:
		return
	if _Blocks.is_falling_block(placed_id):
		_enqueue_falling(wpos)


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
			drops[bid] = int(drops.get(bid, 0)) + 1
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
				crushed_drops[below_bid] = int(crushed_drops.get(below_bid, 0)) + 1
			var vacate_bid: int = _Blocks.AIR if _has_adjacent_water(pos) else _Blocks.UDARA
			chunk_manager.set_block_world(pos, vacate_bid)
			chunk_manager.set_block_world(below, bid)
			moved += 1
			_enqueue_falling(below)
			_try_enqueue_falling(Vector3i(pos.x, pos.y + 1, pos.z))

	for dbid in crushed_drops.keys():
		blocks_harvested.emit(int(dbid), int(crushed_drops[dbid]))
	return moved
