class_name CropManager
extends Node

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")
const _WorldGen := preload("res://scripts/world/world_gen.gd")

const MAX_TRACKED_CROPS: int = 256
const TICK_INTERVAL: float = 1.0
const HYDRATION_RADIUS: int = 4
const PADI_WET_STAGE_SEC: float = 28.0
const PADI_DRY_STAGE_SEC: float = 65.0
const SAPLING_GROW_SEC: float = 45.0

signal crop_grew(wpos: Vector3i, new_block_id: int)
signal tree_grown(wpos: Vector3i, species: int)

@export var chunk_manager: Node3D
@export var block_meta_store: Node

var _farmland: Dictionary = {} # Vector3i -> true
var _crops: Dictionary = {} # Vector3i -> {"timer": float}
var _saplings: Dictionary = {} # Vector3i -> {"species": int, "timer": float}
var _tick_accum: float = 0.0


static func _is_num(v: Variant) -> bool:
	if v is int:
		return true
	if v is float:
		return not is_nan(v) and not is_inf(v)
	return false


static func _is_coord_num(v: Variant) -> bool:
	if not _is_num(v):
		return false
	if v is float:
		return floor(v) == v
	return true


static func _pos_key(p: Vector3i) -> String:
	return "%d,%d,%d" % [p.x, p.y, p.z]


static func _parse_pos_key(raw_key: Variant) -> Dictionary:
	var parts: PackedStringArray = str(raw_key).split(",")
	if parts.size() != 3:
		return {"ok": false}
	if not parts[0].is_valid_int() or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return {"ok": false}
	var y: int = parts[1].to_int()
	if y < 0 or y >= _Math.CHUNK_H:
		return {"ok": false}
	return {"ok": true, "pos": Vector3i(parts[0].to_int(), y, parts[2].to_int())}


func _is_loaded(p: Vector3i) -> bool:
	if chunk_manager == null:
		return false
	if not chunk_manager.has_method("is_chunk_loaded_at"):
		return true
	return bool(chunk_manager.is_chunk_loaded_at(p))


func get_tracked_count() -> int:
	return _farmland.size() + _crops.size() + _saplings.size()


func register_farmland(wpos: Vector3i) -> bool:
	if _farmland.has(wpos):
		return true
	if get_tracked_count() >= MAX_TRACKED_CROPS:
		return false
	_farmland[wpos] = true
	return true


func register_crop(wpos: Vector3i) -> bool:
	if _crops.has(wpos):
		return true
	if get_tracked_count() >= MAX_TRACKED_CROPS:
		return false
	_crops[wpos] = {"timer": 0.0}
	return true


func register_sapling(wpos: Vector3i, species: int = 0) -> bool:
	if _saplings.has(wpos):
		(_saplings[wpos] as Dictionary)["species"] = clampi(species, 0, 2)
		return true
	if get_tracked_count() >= MAX_TRACKED_CROPS:
		return false
	_saplings[wpos] = {"species": clampi(species, 0, 2), "timer": 0.0}
	return true


func remove_at(wpos: Vector3i) -> void:
	_farmland.erase(wpos)
	_crops.erase(wpos)
	_saplings.erase(wpos)


func is_hydrated(wpos: Vector3i) -> bool:
	if chunk_manager == null:
		return false
	for dy in range(-1, 1):
		for dz in range(-HYDRATION_RADIUS, HYDRATION_RADIUS + 1):
			for dx in range(-HYDRATION_RADIUS, HYDRATION_RADIUS + 1):
				var p := Vector3i(wpos.x + dx, wpos.y + dy, wpos.z + dz)
				if int(chunk_manager.get_block_world(p)) == _Blocks.AIR:
					return true
	return false


func has_sapling_headroom(wpos: Vector3i) -> bool:
	if chunk_manager == null or wpos.y + 7 >= _Math.CHUNK_H:
		return false
	for dy in range(1, 8):
		var bid: int = int(chunk_manager.get_block_world(Vector3i(wpos.x, wpos.y + dy, wpos.z)))
		if _Blocks.is_solid(bid) and not _Blocks.is_tree_foliage(bid):
			return false
	return true


func step_tick(dt: float) -> int:
	if chunk_manager == null or dt <= 0.0:
		return 0
	var mutations: int = 0

	for raw_pos in _farmland.keys():
		var pos: Vector3i = raw_pos
		if not _is_loaded(pos):
			continue
		var bid: int = int(chunk_manager.get_block_world(pos))
		if not _Blocks.is_farmland(bid):
			_farmland.erase(pos)
			continue
		var above: int = int(chunk_manager.get_block_world(pos + Vector3i.UP))
		if _Blocks.is_solid(above):
			chunk_manager.set_block_world(pos, _Blocks.TANAH)
			_farmland.erase(pos)
			mutations += 1
			continue
		var target: int = _Blocks.TANAH_GARAPAN_BASAH if is_hydrated(pos) else _Blocks.TANAH_GARAPAN
		if bid != target:
			chunk_manager.set_block_world(pos, target)
			mutations += 1

	for raw_pos in _crops.keys():
		var pos: Vector3i = raw_pos
		if not _is_loaded(pos):
			continue
		var bid: int = int(chunk_manager.get_block_world(pos))
		if bid != _Blocks.PADI_1 and bid != _Blocks.PADI_2:
			_crops.erase(pos)
			continue
		var below: int = int(chunk_manager.get_block_world(pos + Vector3i.DOWN))
		if not _Blocks.is_farmland(below):
			_crops.erase(pos)
			continue
		var entry: Dictionary = _crops[pos]
		var stage_sec: float = PADI_WET_STAGE_SEC if below == _Blocks.TANAH_GARAPAN_BASAH else PADI_DRY_STAGE_SEC
		entry["timer"] = float(entry.get("timer", 0.0)) + dt
		while float(entry["timer"]) >= stage_sec and (bid == _Blocks.PADI_1 or bid == _Blocks.PADI_2):
			entry["timer"] = float(entry["timer"]) - stage_sec
			var next_bid: int = _Blocks.PADI_2 if bid == _Blocks.PADI_1 else _Blocks.PADI_3
			chunk_manager.set_block_world(pos, next_bid)
			bid = next_bid
			mutations += 1
			crop_grew.emit(pos, next_bid)
			if bid == _Blocks.PADI_3:
				_crops.erase(pos)
				break

	for raw_pos in _saplings.keys():
		var pos: Vector3i = raw_pos
		if not _is_loaded(pos):
			continue
		var bid: int = int(chunk_manager.get_block_world(pos))
		if bid != _Blocks.BIBIT_POHON:
			_saplings.erase(pos)
			continue
		var entry: Dictionary = _saplings[pos]
		entry["timer"] = minf(SAPLING_GROW_SEC, float(entry.get("timer", 0.0)) + dt)
		if float(entry["timer"]) >= SAPLING_GROW_SEC:
			if not has_sapling_headroom(pos):
				continue
			var species: int = clampi(int(entry.get("species", 0)), 0, 2)
			var hsh: int = absi(pos.x * 374761393 + pos.y * 2246822519 + pos.z * 668265263)
			chunk_manager.set_block_world(pos, _Blocks.UDARA)
			if block_meta_store != null and block_meta_store.has_method("remove_sapling"):
				block_meta_store.remove_sapling(pos)
			for item in _WorldGen.get_tree_offsets(species, hsh):
				var wp: Vector3i = pos + Vector3i(item.offset)
				if wp.y <= 0 or wp.y >= _Math.CHUNK_H or not _is_loaded(wp):
					continue
				var cur: int = int(chunk_manager.get_block_world(wp))
				if bool(item.overwrite) or cur == _Blocks.UDARA or _Blocks.is_tree_foliage(cur):
					chunk_manager.set_block_world(wp, int(item.bid))
			_saplings.erase(pos)
			mutations += 1
			tree_grown.emit(pos, species)

	return mutations


func _process(delta: float) -> void:
	_tick_accum += delta
	while _tick_accum >= TICK_INTERVAL:
		_tick_accum -= TICK_INTERVAL
		step_tick(TICK_INTERVAL)


func reset_all() -> void:
	_farmland.clear()
	_crops.clear()
	_saplings.clear()
	_tick_accum = 0.0


func to_dict() -> Dictionary:
	var farmland_out: Array = []
	for raw_pos in _farmland.keys():
		var pos: Vector3i = raw_pos
		farmland_out.append([pos.x, pos.y, pos.z])

	var crops_out: Dictionary = {}
	for raw_pos in _crops.keys():
		var pos: Vector3i = raw_pos
		var entry: Dictionary = _crops[pos]
		crops_out[_pos_key(pos)] = float(entry.get("timer", 0.0))

	var saplings_out: Dictionary = {}
	for raw_pos in _saplings.keys():
		var pos: Vector3i = raw_pos
		var entry: Dictionary = _saplings[pos]
		saplings_out[_pos_key(pos)] = {
			"species": clampi(int(entry.get("species", 0)), 0, 2),
			"timer": float(entry.get("timer", 0.0)),
		}

	return {
		"farmland": farmland_out,
		"crops": crops_out,
		"saplings": saplings_out,
	}


func from_dict(data: Variant) -> void:
	reset_all()
	if not (data is Dictionary):
		return
	var root: Dictionary = data

	var raw_farmland: Variant = root.get("farmland", [])
	if raw_farmland is Array:
		for item in (raw_farmland as Array):
			if get_tracked_count() >= MAX_TRACKED_CROPS:
				break
			if not (item is Array):
				continue
			var arr: Array = item
			if arr.size() != 3:
				continue
			if not _is_coord_num(arr[0]) or not _is_coord_num(arr[1]) or not _is_coord_num(arr[2]):
				continue
			var y: int = int(arr[1])
			if y < 0 or y >= _Math.CHUNK_H:
				continue
			register_farmland(Vector3i(int(arr[0]), y, int(arr[2])))

	var raw_crops: Variant = root.get("crops", {})
	if raw_crops is Dictionary:
		var cd: Dictionary = raw_crops
		for raw_k in cd.keys():
			if get_tracked_count() >= MAX_TRACKED_CROPS:
				break
			var parsed_k: Dictionary = _parse_pos_key(raw_k)
			if not bool(parsed_k.ok):
				continue
			var raw_v: Variant = cd[raw_k]
			if not _is_num(raw_v):
				continue
			var timer_val: float = float(raw_v)
			if timer_val < 0.0:
				continue
			var pos: Vector3i = parsed_k.pos
			_crops[pos] = {"timer": timer_val}

	var raw_saplings: Variant = root.get("saplings", {})
	if raw_saplings is Dictionary:
		var sd: Dictionary = raw_saplings
		for raw_k in sd.keys():
			if get_tracked_count() >= MAX_TRACKED_CROPS:
				break
			var parsed_k: Dictionary = _parse_pos_key(raw_k)
			if not bool(parsed_k.ok):
				continue
			var raw_v: Variant = sd[raw_k]
			if not (raw_v is Dictionary):
				continue
			var entry: Dictionary = raw_v
			var sp_v: Variant = entry.get("species", 0)
			var tm_v: Variant = entry.get("timer", 0.0)
			if not _is_coord_num(sp_v) or not _is_num(tm_v):
				continue
			var tm: float = float(tm_v)
			if tm < 0.0:
				continue
			var pos: Vector3i = parsed_k.pos
			_saplings[pos] = {
				"species": clampi(int(sp_v), 0, 2),
				"timer": minf(SAPLING_GROW_SEC, tm),
			}
