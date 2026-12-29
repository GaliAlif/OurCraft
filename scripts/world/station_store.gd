class_name StationStore
extends Node

signal furnace_lit_changed(wpos: Vector3i, is_lit: bool)
signal furnace_output_ready(wpos: Vector3i, item_id: int)
signal chest_changed(wpos: Vector3i)

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")

const CHEST_SLOTS: int = 16
const _TIME_EPS: float = 0.00001
const _MAX_TICK_STEPS: int = 128

var _chests: Dictionary = {} # Vector3i -> Array[Dictionary] ({id, count, rarity, passive})
var _furnaces: Dictionary = {} # Vector3i -> Dictionary


static func _empty_chest_slot() -> Dictionary:
	return {"id": 0, "count": 0, "rarity": 0, "passive": 0}


static func _new_chest_slots() -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	slots.resize(CHEST_SLOTS)
	for i in range(CHEST_SLOTS):
		slots[i] = _empty_chest_slot()
	return slots


static func _empty_furnace() -> Dictionary:
	return {
		"input_id": 0,
		"input_cnt": 0,
		"fuel_id": 0,
		"fuel_cnt": 0,
		"output_id": 0,
		"output_cnt": 0,
		"fuel_left": 0.0,
		"fuel_max": 0.0,
		"progress": 0.0,
		"smelt_time": 0.0,
	}


static func _is_num(v: Variant) -> bool:
	if v is int:
		return true
	if v is float:
		return not is_nan(v) and not is_inf(v)
	return false


static func _safe_int(v: Variant, fallback: int = 0) -> int:
	return int(v) if _is_num(v) else fallback


static func _safe_float(v: Variant, fallback: float = 0.0) -> float:
	return float(v) if _is_num(v) else fallback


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


static func get_smelt_recipe(item_id: int) -> Dictionary:
	match item_id:
		_Blocks.BIJIH_TEMBAGA:
			return {"out_id": _Items.BATANGAN_TEMBAGA, "out_qty": 1, "time": 8.0}
		_Blocks.BIJIH_BESI:
			return {"out_id": _Items.BATANGAN_BESI, "out_qty": 1, "time": 10.0}
		_Blocks.PASIR:
			return {"out_id": _Blocks.KACA, "out_qty": 1, "time": 5.0}
		_Blocks.TANAH_LIAT:
			return {"out_id": _Blocks.BATA_TANAH_LIAT, "out_qty": 2, "time": 6.0}
		_Blocks.PADI_LIAR:
			return {"out_id": _Blocks.NASI_PANGGANG, "out_qty": 1, "time": 4.0}
		_Items.DAGING_MENTAH:
			return {"out_id": _Items.DAGING_PANGGANG, "out_qty": 1, "time": 4.0}
		_:
			return {}


static func get_fuel_duration(item_id: int) -> float:
	match item_id:
		_Blocks.BATU_BARA:
			return 60.0
		_Blocks.KAYU_TROPIS, _Blocks.KAYU_KELAPA, _Blocks.KAYU_AKASIA:
			return 18.0
		_Blocks.PAPAN_KAYU, _Blocks.PAPAN_KELAPA, _Blocks.PAPAN_AKASIA:
			return 12.0
		_Blocks.BAMBU, _Items.TONGKAT:
			return 6.0
		_:
			return 0.0


func _process(delta: float) -> void:
	if not _furnaces.is_empty():
		tick_furnaces(delta)


func clear_all() -> void:
	var prev_lit: Array[Vector3i] = get_all_lit_furnace_positions()
	_chests.clear()
	_furnaces.clear()
	for wpos in prev_lit:
		furnace_lit_changed.emit(wpos, false)


# --- Chest API ---

func get_chest_slots(wpos: Vector3i) -> Array[Dictionary]:
	var out: Array[Dictionary] = _new_chest_slots()
	if not _chests.has(wpos):
		return out
	var src: Array[Dictionary] = _chests[wpos]
	for i in range(CHEST_SLOTS):
		out[i] = src[i].duplicate()
	return out


func is_chest_nonempty(wpos: Vector3i) -> bool:
	if not _chests.has(wpos):
		return false
	var slots: Array[Dictionary] = _chests[wpos]
	for s in slots:
		if int(s.id) != 0 and int(s.count) > 0:
			return true
	return false


func _prune_chest_if_empty(wpos: Vector3i) -> void:
	if _chests.has(wpos) and not is_chest_nonempty(wpos):
		_chests.erase(wpos)


func transfer_inv_to_chest(wpos: Vector3i, inv: Node, inv_slot: int) -> bool:
	if inv == null or not inv.has_method("get_slot") or not inv.has_method("consume_slot"):
		return false
	var src: Dictionary = inv.get_slot(inv_slot)
	var iid: int = int(src.get("block_id", 0))
	var cnt: int = int(src.get("count", 0))
	if not _Items.is_valid_item_id(iid) or cnt <= 0:
		return false

	var is_gear_item: bool = _Items.is_gear(iid)
	var max_stack: int = _Items.get_max_stack(iid)
	var rarity: int = clampi(int(src.get("rarity", 0)), 0, 2) if is_gear_item else 0
	var passive: int = clampi(int(src.get("passive_id", 0)), 0, 4) if is_gear_item else 0

	# Work on a copy so a failed consume_slot never duplicates or corrupts chest contents.
	var working: Array[Dictionary] = get_chest_slots(wpos)
	var remaining: int = cnt

	if max_stack > 1:
		for i in range(CHEST_SLOTS):
			if remaining <= 0:
				break
			var s: Dictionary = working[i]
			if int(s.id) == iid and int(s.count) < max_stack:
				var put: int = mini(max_stack - int(s.count), remaining)
				s.count = int(s.count) + put
				remaining -= put

	for i in range(CHEST_SLOTS):
		if remaining <= 0:
			break
		var s: Dictionary = working[i]
		if int(s.id) == 0 or int(s.count) <= 0:
			var put: int = mini(max_stack, remaining)
			working[i] = {"id": iid, "count": put, "rarity": rarity, "passive": passive}
			remaining -= put

	var moved: int = cnt - remaining
	if moved <= 0:
		return false
	if not inv.consume_slot(inv_slot, moved):
		return false

	_chests[wpos] = working
	chest_changed.emit(wpos)
	return true


func transfer_chest_to_inv(wpos: Vector3i, chest_slot: int, inv: Node) -> bool:
	if inv == null or not inv.has_method("add_item"):
		return false
	if not _chests.has(wpos) or chest_slot < 0 or chest_slot >= CHEST_SLOTS:
		return false
	var slots: Array[Dictionary] = _chests[wpos]
	var cs: Dictionary = slots[chest_slot]
	var iid: int = int(cs.id)
	var cnt: int = int(cs.count)
	if not _Items.is_valid_item_id(iid) or cnt <= 0:
		return false

	var remaining: int = int(inv.add_item(iid, cnt, int(cs.rarity), int(cs.passive)))
	if cnt - remaining <= 0:
		return false

	if remaining <= 0:
		slots[chest_slot] = _empty_chest_slot()
	else:
		cs.count = remaining
	_prune_chest_if_empty(wpos)
	chest_changed.emit(wpos)
	return true


func remove_chest(wpos: Vector3i) -> void:
	if _chests.erase(wpos):
		chest_changed.emit(wpos)


func move_or_swap_chest_slots(wpos: Vector3i, from_idx: int, to_idx: int) -> bool:
	if from_idx < 0 or from_idx >= CHEST_SLOTS or to_idx < 0 or to_idx >= CHEST_SLOTS or from_idx == to_idx:
		return false
	if not _chests.has(wpos):
		return false
	var slots: Array[Dictionary] = _chests[wpos]
	var src: Dictionary = slots[from_idx]
	var src_id: int = int(src.id)
	var src_cnt: int = int(src.count)
	if not _Items.is_valid_item_id(src_id) or src_cnt <= 0:
		return false
	var dst: Dictionary = slots[to_idx]
	var dst_id: int = int(dst.id)
	var dst_cnt: int = int(dst.count)
	var max_stack: int = _Items.get_max_stack(src_id)
	if dst_id == src_id and max_stack > 1 and dst_cnt < max_stack:
		var put: int = mini(max_stack - dst_cnt, src_cnt)
		dst.count = dst_cnt + put
		var rem: int = src_cnt - put
		if rem <= 0:
			slots[from_idx] = _empty_chest_slot()
		else:
			src.count = rem
		chest_changed.emit(wpos)
		return true
	slots[from_idx] = dst
	slots[to_idx] = src
	chest_changed.emit(wpos)
	return true


func take_from_chest_slot(wpos: Vector3i, chest_slot: int) -> Dictionary:
	if not _chests.has(wpos) or chest_slot < 0 or chest_slot >= CHEST_SLOTS:
		return {}
	var slots: Array[Dictionary] = _chests[wpos]
	var cs: Dictionary = slots[chest_slot]
	var iid: int = int(cs.id)
	var cnt: int = int(cs.count)
	if not _Items.is_valid_item_id(iid) or cnt <= 0:
		return {}
	var out := {
		"block_id": iid,
		"count": cnt,
		"rarity": int(cs.rarity),
		"passive_id": int(cs.passive),
	}
	slots[chest_slot] = _empty_chest_slot()
	_prune_chest_if_empty(wpos)
	chest_changed.emit(wpos)
	return out


# --- Furnace API ---

func get_furnace(wpos: Vector3i) -> Dictionary:
	if not _furnaces.has(wpos):
		return _empty_furnace()
	return _furnaces[wpos].duplicate()


func is_furnace_nonempty(wpos: Vector3i) -> bool:
	if not _furnaces.has(wpos):
		return false
	var f: Dictionary = _furnaces[wpos]
	return int(f.input_cnt) > 0 or int(f.fuel_cnt) > 0 or int(f.output_cnt) > 0


func is_furnace_lit(wpos: Vector3i) -> bool:
	return _furnaces.has(wpos) and float(_furnaces[wpos].fuel_left) > 0.0


func get_lit_furnaces_in_chunk(coord: Vector2i) -> Dictionary:
	# Always return a fresh local Dictionary snapshot for WorkerThreadPool safety.
	var out: Dictionary = {}
	for wpos in _furnaces.keys():
		var f: Dictionary = _furnaces[wpos]
		if float(f.fuel_left) > 0.0 and _Math.world_to_chunk(wpos.x, wpos.z) == coord:
			out[_Math.world_to_local(wpos.x, wpos.y, wpos.z)] = true
	return out


func get_all_lit_furnace_positions() -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for wpos in _furnaces.keys():
		if float(_furnaces[wpos].fuel_left) > 0.0:
			out.append(wpos)
	return out


func _get_or_create_furnace(wpos: Vector3i) -> Dictionary:
	if not _furnaces.has(wpos):
		_furnaces[wpos] = _empty_furnace()
	return _furnaces[wpos]


func _prune_furnace_if_idle(wpos: Vector3i) -> void:
	if not _furnaces.has(wpos):
		return
	var f: Dictionary = _furnaces[wpos]
	if int(f.input_cnt) <= 0 and int(f.fuel_cnt) <= 0 and int(f.output_cnt) <= 0 and float(f.fuel_left) <= 0.0:
		_furnaces.erase(wpos)


func _can_smelt(f: Dictionary) -> Dictionary:
	var in_id: int = int(f.input_id)
	if in_id == 0 or int(f.input_cnt) <= 0:
		return {}
	var recipe: Dictionary = get_smelt_recipe(in_id)
	if recipe.is_empty():
		return {}
	var out_id: int = int(recipe.out_id)
	var out_qty: int = int(recipe.out_qty)
	var cur_out_id: int = int(f.output_id)
	var cur_out_cnt: int = int(f.output_cnt)
	if cur_out_id != 0 and cur_out_id != out_id:
		return {}
	if cur_out_cnt + out_qty > _Items.get_max_stack(out_id):
		return {}
	return recipe


func insert_furnace_input(wpos: Vector3i, inv: Node, inv_slot: int) -> bool:
	if inv == null or not inv.has_method("get_slot") or not inv.has_method("consume_slot"):
		return false
	var src: Dictionary = inv.get_slot(inv_slot)
	var iid: int = int(src.get("block_id", 0))
	var cnt: int = int(src.get("count", 0))
	if cnt <= 0:
		return false
	var recipe: Dictionary = get_smelt_recipe(iid)
	if recipe.is_empty():
		return false

	var cur: Dictionary = get_furnace(wpos)
	var cur_id: int = int(cur.input_id)
	var cur_cnt: int = int(cur.input_cnt)
	var max_stack: int = _Items.get_max_stack(iid)
	if cur_id != 0 and cur_cnt > 0 and cur_id != iid:
		return false
	var space: int = max_stack if (cur_id == 0 or cur_cnt <= 0) else (max_stack - cur_cnt)
	var move: int = mini(space, cnt)
	if move <= 0:
		return false
	if not inv.consume_slot(inv_slot, move):
		return false

	var f: Dictionary = _get_or_create_furnace(wpos)
	f.input_id = iid
	f.input_cnt = (0 if (cur_id == 0 or cur_cnt <= 0) else cur_cnt) + move
	f.smelt_time = float(recipe.time)
	return true


func insert_furnace_fuel(wpos: Vector3i, inv: Node, inv_slot: int) -> bool:
	if inv == null or not inv.has_method("get_slot") or not inv.has_method("consume_slot"):
		return false
	var src: Dictionary = inv.get_slot(inv_slot)
	var fid: int = int(src.get("block_id", 0))
	var cnt: int = int(src.get("count", 0))
	if cnt <= 0 or get_fuel_duration(fid) <= 0.0:
		return false

	var cur: Dictionary = get_furnace(wpos)
	var cur_id: int = int(cur.fuel_id)
	var cur_cnt: int = int(cur.fuel_cnt)
	var max_stack: int = _Items.get_max_stack(fid)
	if cur_id != 0 and cur_cnt > 0 and cur_id != fid:
		return false
	var space: int = max_stack if (cur_id == 0 or cur_cnt <= 0) else (max_stack - cur_cnt)
	var move: int = mini(space, cnt)
	if move <= 0:
		return false
	if not inv.consume_slot(inv_slot, move):
		return false

	var f: Dictionary = _get_or_create_furnace(wpos)
	f.fuel_id = fid
	f.fuel_cnt = (0 if (cur_id == 0 or cur_cnt <= 0) else cur_cnt) + move
	return true


func take_furnace_input(wpos: Vector3i, inv: Node) -> int:
	if inv == null or not inv.has_method("add_item") or not _furnaces.has(wpos):
		return 0
	var f: Dictionary = _furnaces[wpos]
	var in_id: int = int(f.input_id)
	var in_cnt: int = int(f.input_cnt)
	if not _Items.is_valid_item_id(in_id) or in_cnt <= 0:
		return 0

	var remaining: int = int(inv.add_item(in_id, in_cnt, 0, 0))
	var taken: int = in_cnt - remaining
	if taken <= 0:
		return 0
	f.input_cnt = remaining
	if remaining <= 0:
		f.input_id = 0
		f.progress = 0.0
		f.smelt_time = 0.0
	_prune_furnace_if_idle(wpos)
	return taken


func take_furnace_fuel(wpos: Vector3i, inv: Node) -> int:
	if inv == null or not inv.has_method("add_item") or not _furnaces.has(wpos):
		return 0
	var f: Dictionary = _furnaces[wpos]
	var fuel_id: int = int(f.fuel_id)
	var fuel_cnt: int = int(f.fuel_cnt)
	if not _Items.is_valid_item_id(fuel_id) or fuel_cnt <= 0:
		return 0

	var remaining: int = int(inv.add_item(fuel_id, fuel_cnt, 0, 0))
	var taken: int = fuel_cnt - remaining
	if taken <= 0:
		return 0
	f.fuel_cnt = remaining
	if remaining <= 0:
		f.fuel_id = 0
	_prune_furnace_if_idle(wpos)
	return taken


func take_furnace_output(wpos: Vector3i, inv: Node) -> int:
	if inv == null or not inv.has_method("add_item") or not _furnaces.has(wpos):
		return 0
	var f: Dictionary = _furnaces[wpos]
	var out_id: int = int(f.output_id)
	var out_cnt: int = int(f.output_cnt)
	if not _Items.is_valid_item_id(out_id) or out_cnt <= 0:
		return 0

	var remaining: int = int(inv.add_item(out_id, out_cnt, 0, 0))
	var taken: int = out_cnt - remaining
	if taken <= 0:
		return 0
	f.output_cnt = remaining
	if remaining <= 0:
		f.output_id = 0
	_prune_furnace_if_idle(wpos)
	return taken


func tick_furnaces(delta: float) -> void:
	if delta <= 0.0 or _furnaces.is_empty():
		return
	var keys: Array = _furnaces.keys().duplicate()
	for raw_pos in keys:
		var wpos: Vector3i = raw_pos
		if not _furnaces.has(wpos):
			continue
		var f: Dictionary = _furnaces[wpos]
		var was_lit: bool = float(f.fuel_left) > 0.0
		var ready_outputs: Array[int] = []
		var rem: float = delta
		var steps: int = 0

		while rem > _TIME_EPS and steps < _MAX_TICK_STEPS:
			steps += 1
			var recipe: Dictionary = _can_smelt(f)
			var input_recipe: Dictionary = get_smelt_recipe(int(f.input_id)) if int(f.input_cnt) > 0 else {}
			f.smelt_time = float(input_recipe.time) if not input_recipe.is_empty() else 0.0

			if float(f.fuel_left) <= 0.0:
				if recipe.is_empty() or int(f.fuel_cnt) <= 0:
					f.progress = 0.0
					break
				var dur: float = get_fuel_duration(int(f.fuel_id))
				if dur <= 0.0:
					f.progress = 0.0
					break
				f.fuel_cnt = int(f.fuel_cnt) - 1
				if int(f.fuel_cnt) <= 0:
					f.fuel_id = 0
				f.fuel_left = dur
				f.fuel_max = dur

			if recipe.is_empty():
				# Active fuel keeps burning down even when input is empty or output is full.
				f.progress = 0.0
				var idle_dt: float = minf(rem, float(f.fuel_left))
				f.fuel_left = float(f.fuel_left) - idle_dt
				rem -= idle_dt
				if float(f.fuel_left) <= _TIME_EPS:
					f.fuel_left = 0.0
					f.fuel_max = 0.0
				continue

			var smelt_time: float = float(recipe.time)
			var to_done: float = maxf(0.0, smelt_time - float(f.progress))
			var dt: float = minf(rem, minf(float(f.fuel_left), to_done))
			f.fuel_left = float(f.fuel_left) - dt
			f.progress = float(f.progress) + dt
			rem -= dt

			if float(f.fuel_left) <= _TIME_EPS:
				f.fuel_left = 0.0
				f.fuel_max = 0.0

			if float(f.progress) + _TIME_EPS >= smelt_time:
				var out_id: int = int(recipe.out_id)
				var out_qty: int = int(recipe.out_qty)
				f.progress = 0.0
				f.input_cnt = int(f.input_cnt) - 1
				if int(f.input_cnt) <= 0:
					f.input_id = 0
					f.smelt_time = 0.0
				f.output_id = out_id
				f.output_cnt = int(f.output_cnt) + out_qty
				ready_outputs.append(out_id)

		var now_lit: bool = float(f.fuel_left) > 0.0
		_prune_furnace_if_idle(wpos)
		if now_lit != was_lit:
			furnace_lit_changed.emit(wpos, now_lit)
		for out_item_id in ready_outputs:
			furnace_output_ready.emit(wpos, out_item_id)


func remove_furnace(wpos: Vector3i) -> void:
	if not _furnaces.has(wpos):
		return
	var was_lit: bool = float(_furnaces[wpos].fuel_left) > 0.0
	_furnaces.erase(wpos)
	if was_lit:
		furnace_lit_changed.emit(wpos, false)


# --- Persistence ---

func to_dict() -> Dictionary:
	var chests_out: Dictionary = {}
	for wpos in _chests.keys():
		if not is_chest_nonempty(wpos):
			continue
		var slots: Array[Dictionary] = _chests[wpos]
		var arr: Array = []
		for s in slots:
			arr.append({
				"id": int(s.id),
				"count": int(s.count),
				"rarity": int(s.rarity),
				"passive": int(s.passive),
			})
		chests_out[_pos_key(wpos)] = arr

	var furnaces_out: Dictionary = {}
	for wpos in _furnaces.keys():
		var f: Dictionary = _furnaces[wpos]
		if int(f.input_cnt) <= 0 and int(f.fuel_cnt) <= 0 and int(f.output_cnt) <= 0 and float(f.fuel_left) <= 0.0:
			continue
		furnaces_out[_pos_key(wpos)] = {
			"input_id": int(f.input_id),
			"input_cnt": int(f.input_cnt),
			"fuel_id": int(f.fuel_id),
			"fuel_cnt": int(f.fuel_cnt),
			"output_id": int(f.output_id),
			"output_cnt": int(f.output_cnt),
			"fuel_left": float(f.fuel_left),
			"fuel_max": float(f.fuel_max),
			"progress": float(f.progress),
			"smelt_time": float(f.smelt_time),
		}

	return {"chests": chests_out, "furnaces": furnaces_out}


func from_dict(data: Dictionary) -> void:
	clear_all()

	var raw_chests: Variant = data.get("chests", {})
	if raw_chests is Dictionary:
		var cd: Dictionary = raw_chests
		for raw_k in cd.keys():
			var parsed_k: Dictionary = _parse_pos_key(raw_k)
			if not bool(parsed_k.ok):
				continue
			var raw_slots: Variant = cd[raw_k]
			if not (raw_slots is Array):
				continue
			var arr: Array = raw_slots
			var slots: Array[Dictionary] = _new_chest_slots()
			var nonempty: bool = false
			for i in range(mini(CHEST_SLOTS, arr.size())):
				if not (arr[i] is Dictionary):
					continue
				var sd: Dictionary = arr[i]
				var iid: int = _safe_int(sd.get("id", 0), 0)
				var cnt: int = maxi(0, _safe_int(sd.get("count", 0), 0))
				if not _Items.is_valid_item_id(iid) or cnt <= 0:
					continue
				var is_g: bool = _Items.is_gear(iid)
				slots[i] = {
					"id": iid,
					"count": mini(cnt, _Items.get_max_stack(iid)),
					"rarity": clampi(_safe_int(sd.get("rarity", 0), 0), 0, 2) if is_g else 0,
					"passive": clampi(_safe_int(sd.get("passive", 0), 0), 0, 4) if is_g else 0,
				}
				nonempty = true
			if nonempty:
				_chests[parsed_k.pos] = slots

	var lit_loaded: Array[Vector3i] = []
	var raw_furnaces: Variant = data.get("furnaces", {})
	if raw_furnaces is Dictionary:
		var fd: Dictionary = raw_furnaces
		for raw_k in fd.keys():
			var parsed_k: Dictionary = _parse_pos_key(raw_k)
			if not bool(parsed_k.ok):
				continue
			var raw_f: Variant = fd[raw_k]
			if not (raw_f is Dictionary):
				continue
			var src: Dictionary = raw_f
			var f: Dictionary = _empty_furnace()

			var in_id: int = _safe_int(src.get("input_id", 0), 0)
			var in_cnt: int = maxi(0, _safe_int(src.get("input_cnt", 0), 0))
			var in_recipe: Dictionary = get_smelt_recipe(in_id) if _Items.is_valid_item_id(in_id) else {}
			if not in_recipe.is_empty() and in_cnt > 0:
				f.input_id = in_id
				f.input_cnt = mini(in_cnt, _Items.get_max_stack(in_id))
				f.smelt_time = float(in_recipe.time)

			var fuel_id: int = _safe_int(src.get("fuel_id", 0), 0)
			var fuel_cnt: int = maxi(0, _safe_int(src.get("fuel_cnt", 0), 0))
			if _Items.is_valid_item_id(fuel_id) and get_fuel_duration(fuel_id) > 0.0 and fuel_cnt > 0:
				f.fuel_id = fuel_id
				f.fuel_cnt = mini(fuel_cnt, _Items.get_max_stack(fuel_id))

			var out_id: int = _safe_int(src.get("output_id", 0), 0)
			var out_cnt: int = maxi(0, _safe_int(src.get("output_cnt", 0), 0))
			if _Items.is_valid_item_id(out_id) and out_cnt > 0:
				f.output_id = out_id
				f.output_cnt = mini(out_cnt, _Items.get_max_stack(out_id))

			var fuel_left: float = maxf(0.0, _safe_float(src.get("fuel_left", 0.0), 0.0))
			f.fuel_left = fuel_left
			f.fuel_max = maxf(fuel_left, _safe_float(src.get("fuel_max", 0.0), 0.0)) if fuel_left > 0.0 else 0.0
			var smelt_t: float = float(f.smelt_time)
			f.progress = clampf(_safe_float(src.get("progress", 0.0), 0.0), 0.0, smelt_t) if smelt_t > 0.0 else 0.0

			if int(f.input_cnt) > 0 or int(f.fuel_cnt) > 0 or int(f.output_cnt) > 0 or fuel_left > 0.0:
				var wpos: Vector3i = parsed_k.pos
				_furnaces[wpos] = f
				if fuel_left > 0.0:
					lit_loaded.append(wpos)

	for wpos in lit_loaded:
		furnace_lit_changed.emit(wpos, true)
