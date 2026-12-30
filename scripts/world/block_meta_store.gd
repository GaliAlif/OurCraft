class_name BlockMetaStore
extends Node

const _Math := preload("res://scripts/core/voxel_math.gd")

# Facing convention: 0 = +Z, 1 = -Z, 2 = +X, 3 = -X.
# Sapling species convention: 0 = Tropis, 1 = Kelapa, 2 = Akasia.
# Fluid level convention: 0 (absent) = source block, 1..7 = flowing level.

var _doors: Dictionary = {} # Vector3i -> {"open": bool, "facing": int, "is_top": bool}
var _facings: Dictionary = {} # Vector3i -> int
var _saplings: Dictionary = {} # Vector3i -> int
var _fluids: Dictionary = {} # Vector3i -> int


static func _is_num(v: Variant) -> bool:
	if v is int:
		return true
	if v is float:
		return not is_nan(v) and not is_inf(v)
	return false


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


func set_door(wpos: Vector3i, is_open: bool, facing: int, is_top: bool) -> void:
	_doors[wpos] = {
		"open": is_open,
		"facing": clampi(facing, 0, 3),
		"is_top": is_top,
	}


func get_door(wpos: Vector3i) -> Dictionary:
	if not _doors.has(wpos):
		return {}
	return (_doors[wpos] as Dictionary).duplicate()


func has_door(wpos: Vector3i) -> bool:
	return _doors.has(wpos)


func is_door_open(wpos: Vector3i) -> bool:
	if not _doors.has(wpos):
		return false
	return bool(_doors[wpos].open)


func get_door_pair_pos(wpos: Vector3i) -> Vector3i:
	if has_door(wpos) and bool(_doors[wpos].is_top):
		return wpos + Vector3i.DOWN
	return wpos + Vector3i.UP


func toggle_door(wpos: Vector3i) -> Dictionary:
	if not _doors.has(wpos):
		return {"ok": false, "open": false, "positions": []}
	var next_open: bool = not bool(_doors[wpos].open)
	_doors[wpos]["open"] = next_open
	var positions: Array[Vector3i] = [wpos]
	var pair: Vector3i = get_door_pair_pos(wpos)
	if _doors.has(pair):
		_doors[pair]["open"] = next_open
		positions.append(pair)
	return {"ok": true, "open": next_open, "positions": positions}


func remove_door(wpos: Vector3i) -> void:
	_doors.erase(wpos)


func set_facing(wpos: Vector3i, facing: int) -> void:
	_facings[wpos] = clampi(facing, 0, 3)


func get_facing(wpos: Vector3i, default_val: int = 0) -> int:
	return int(_facings.get(wpos, default_val))


func remove_facing(wpos: Vector3i) -> void:
	_facings.erase(wpos)


func set_sapling_species(wpos: Vector3i, species: int) -> void:
	_saplings[wpos] = clampi(species, 0, 2)


func get_sapling_species(wpos: Vector3i, default_val: int = 0) -> int:
	return int(_saplings.get(wpos, default_val))


func remove_sapling(wpos: Vector3i) -> void:
	_saplings.erase(wpos)


func set_fluid_level(wpos: Vector3i, level: int) -> void:
	if level <= 0:
		_fluids.erase(wpos)
	else:
		_fluids[wpos] = clampi(level, 1, 7)


func get_fluid_level(wpos: Vector3i) -> int:
	return int(_fluids.get(wpos, 0))


func remove_fluid(wpos: Vector3i) -> void:
	_fluids.erase(wpos)


func clear_pos(wpos: Vector3i) -> void:
	_doors.erase(wpos)
	_facings.erase(wpos)
	_saplings.erase(wpos)
	_fluids.erase(wpos)


func clear_all() -> void:
	_doors.clear()
	_facings.clear()
	_saplings.clear()
	_fluids.clear()


func get_chunk_render_meta(coord: Vector2i) -> Dictionary:
	# Return fresh local-coord snapshots so WorkerThreadPool mesher tasks never alias live state.
	var doors_out: Dictionary = {}
	for raw_wp in _doors.keys():
		var wp: Vector3i = raw_wp
		if _Math.world_to_chunk(wp.x, wp.z) == coord:
			var lp := _Math.world_to_local(wp.x, wp.y, wp.z)
			doors_out[lp] = (_doors[wp] as Dictionary).duplicate()

	var facings_out: Dictionary = {}
	for raw_wp in _facings.keys():
		var wp: Vector3i = raw_wp
		if _Math.world_to_chunk(wp.x, wp.z) == coord:
			var lp := _Math.world_to_local(wp.x, wp.y, wp.z)
			facings_out[lp] = int(_facings[wp])

	var fluids_out: Dictionary = {}
	for raw_wp in _fluids.keys():
		var wp: Vector3i = raw_wp
		if _Math.world_to_chunk(wp.x, wp.z) == coord:
			var lp := _Math.world_to_local(wp.x, wp.y, wp.z)
			fluids_out[lp] = int(_fluids[wp])

	return {
		"doors": doors_out,
		"facings": facings_out,
		"fluids": fluids_out,
	}


func to_dict() -> Dictionary:
	var doors_out: Dictionary = {}
	for raw_wp in _doors.keys():
		var wp: Vector3i = raw_wp
		var d: Dictionary = _doors[wp]
		doors_out[_pos_key(wp)] = {
			"open": bool(d.get("open", false)),
			"facing": clampi(int(d.get("facing", 0)), 0, 3),
			"is_top": bool(d.get("is_top", false)),
		}

	var facings_out: Dictionary = {}
	for raw_wp in _facings.keys():
		var wp: Vector3i = raw_wp
		facings_out[_pos_key(wp)] = clampi(int(_facings[wp]), 0, 3)

	var saplings_out: Dictionary = {}
	for raw_wp in _saplings.keys():
		var wp: Vector3i = raw_wp
		saplings_out[_pos_key(wp)] = clampi(int(_saplings[wp]), 0, 2)

	var fluids_out: Dictionary = {}
	for raw_wp in _fluids.keys():
		var wp: Vector3i = raw_wp
		var lvl: int = int(_fluids[wp])
		if lvl > 0:
			fluids_out[_pos_key(wp)] = clampi(lvl, 1, 7)

	return {
		"doors": doors_out,
		"facings": facings_out,
		"saplings": saplings_out,
		"fluids": fluids_out,
	}


func from_dict(data: Variant) -> void:
	clear_all()
	if not (data is Dictionary):
		return
	var root: Dictionary = data

	var raw_doors: Variant = root.get("doors", {})
	if raw_doors is Dictionary:
		var dd: Dictionary = raw_doors
		for raw_k in dd.keys():
			var parsed_k: Dictionary = _parse_pos_key(raw_k)
			if not bool(parsed_k.ok):
				continue
			var raw_v: Variant = dd[raw_k]
			if not (raw_v is Dictionary):
				continue
			var sd: Dictionary = raw_v
			var open_v: Variant = sd.get("open", false)
			var facing_v: Variant = sd.get("facing", 0)
			var top_v: Variant = sd.get("is_top", false)
			if not (open_v is bool) or not (top_v is bool) or not _is_num(facing_v):
				continue
			set_door(parsed_k.pos, bool(open_v), int(facing_v), bool(top_v))

	var raw_facings: Variant = root.get("facings", {})
	if raw_facings is Dictionary:
		var fd: Dictionary = raw_facings
		for raw_k in fd.keys():
			var parsed_k: Dictionary = _parse_pos_key(raw_k)
			if not bool(parsed_k.ok):
				continue
			var raw_v: Variant = fd[raw_k]
			if not _is_num(raw_v):
				continue
			set_facing(parsed_k.pos, int(raw_v))

	var raw_saplings: Variant = root.get("saplings", {})
	if raw_saplings is Dictionary:
		var sd: Dictionary = raw_saplings
		for raw_k in sd.keys():
			var parsed_k: Dictionary = _parse_pos_key(raw_k)
			if not bool(parsed_k.ok):
				continue
			var raw_v: Variant = sd[raw_k]
			if not _is_num(raw_v):
				continue
			set_sapling_species(parsed_k.pos, int(raw_v))

	var raw_fluids: Variant = root.get("fluids", {})
	if raw_fluids is Dictionary:
		var fld: Dictionary = raw_fluids
		for raw_k in fld.keys():
			var parsed_k: Dictionary = _parse_pos_key(raw_k)
			if not bool(parsed_k.ok):
				continue
			var raw_v: Variant = fld[raw_k]
			if not _is_num(raw_v):
				continue
			var lvl: int = int(raw_v)
			if lvl <= 0:
				continue
			set_fluid_level(parsed_k.pos, lvl)
