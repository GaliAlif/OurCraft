class_name Inventory
extends Node

signal inventory_changed()
signal equipment_changed()
signal item_added(block_id: int, count: int)
signal inventory_full(block_id: int, dropped_count: int)
signal creative_toggled(enabled: bool)

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")

const HOTBAR_SIZE: int = 8
const TOTAL_SLOTS: int = 32
const MAX_STACK: int = 64
const EQUIP_KEYS: Array[String] = ["pickaxe", "axe", "shovel", "head", "body"]

var creative_mode: bool = false
var _slots: Array[Dictionary] = []
var _equipment: Dictionary = {}


static func _empty_slot() -> Dictionary:
	return {"block_id": _Blocks.UDARA, "count": 0, "rarity": 0, "passive_id": 0}


func _init() -> void:
	_slots.resize(TOTAL_SLOTS)
	for i in range(TOTAL_SLOTS):
		_slots[i] = _empty_slot()
	for k in EQUIP_KEYS:
		_equipment[k] = _empty_slot()


func clear_all() -> void:
	for i in range(TOTAL_SLOTS):
		_slots[i] = _empty_slot()
	for k in EQUIP_KEYS:
		_equipment[k] = _empty_slot()
	equipment_changed.emit()
	inventory_changed.emit()


func dump_all_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in _slots:
		var bid: int = int(s.block_id)
		var cnt: int = int(s.count)
		if bid != _Blocks.UDARA and cnt > 0:
			out.append({
				"block_id": bid,
				"count": cnt,
				"rarity": int(s.rarity),
				"passive_id": int(s.passive_id),
			})
	for k in EQUIP_KEYS:
		var eq: Dictionary = _equipment[k]
		var bid: int = int(eq.block_id)
		var cnt: int = int(eq.count)
		if bid != _Blocks.UDARA and cnt > 0:
			out.append({
				"block_id": bid,
				"count": cnt,
				"rarity": int(eq.rarity),
				"passive_id": int(eq.passive_id),
			})
	clear_all()
	return out


func get_slot(index: int) -> Dictionary:
	if index < 0 or index >= TOTAL_SLOTS:
		return _empty_slot()
	return _slots[index].duplicate()


func get_equipment(equip_key: String) -> Dictionary:
	if not _equipment.has(equip_key):
		return _empty_slot()
	return _equipment[equip_key].duplicate()


func get_all_equipment() -> Dictionary:
	var out: Dictionary = {}
	for k in EQUIP_KEYS:
		out[k] = _equipment[k].duplicate()
	return out


func add_item(block_id: int, count: int = 1, rarity: int = 0, passive_id: int = 0) -> int:
	if not _Items.is_valid_item_id(block_id) or count <= 0:
		return 0
	var is_gear_item: bool = _Items.is_gear(block_id)
	var max_per_slot: int = _Items.get_max_stack(block_id)
	var r_val: int = rarity if is_gear_item else 0
	var p_val: int = passive_id if is_gear_item else 0
	var remaining: int = count
	var added_total: int = 0

	# 1. Stack stackable items onto existing partial stacks first.
	if max_per_slot > 1:
		for i in range(TOTAL_SLOTS):
			if remaining <= 0:
				break
			if int(_slots[i].block_id) == block_id and int(_slots[i].count) < max_per_slot:
				var space: int = max_per_slot - int(_slots[i].count)
				var put: int = mini(space, remaining)
				_slots[i].count = int(_slots[i].count) + put
				remaining -= put
				added_total += put

	# 2. Fill empty slots (hotbar 0..7 first, then bag 8..31).
	for i in range(TOTAL_SLOTS):
		if remaining <= 0:
			break
		if int(_slots[i].block_id) == _Blocks.UDARA or int(_slots[i].count) <= 0:
			var put: int = mini(max_per_slot, remaining)
			_slots[i] = {"block_id": block_id, "count": put, "rarity": r_val, "passive_id": p_val}
			remaining -= put
			added_total += put

	if added_total > 0:
		item_added.emit(block_id, added_total)
		inventory_changed.emit()
	if remaining > 0:
		inventory_full.emit(block_id, remaining)
	return remaining


func consume_slot(index: int, count: int = 1) -> bool:
	if index < 0 or index >= TOTAL_SLOTS or count <= 0:
		return false
	var s: Dictionary = _slots[index]
	if int(s.block_id) == _Blocks.UDARA or int(s.count) <= 0:
		return false
	if creative_mode:
		return true
	if int(s.count) < count:
		return false
	s.count = int(s.count) - count
	if int(s.count) <= 0:
		_slots[index] = _empty_slot()
	inventory_changed.emit()
	return true


func swap_slots(a: int, b: int) -> void:
	if a < 0 or a >= TOTAL_SLOTS or b < 0 or b >= TOTAL_SLOTS or a == b:
		return
	var tmp: Dictionary = _slots[a]
	_slots[a] = _slots[b]
	_slots[b] = tmp
	inventory_changed.emit()


func move_or_swap_slots(from_idx: int, to_idx: int) -> bool:
	if from_idx < 0 or from_idx >= TOTAL_SLOTS or to_idx < 0 or to_idx >= TOTAL_SLOTS or from_idx == to_idx:
		return false
	var src: Dictionary = _slots[from_idx]
	var src_id: int = int(src.block_id)
	var src_cnt: int = int(src.count)
	if src_id == _Blocks.UDARA or src_cnt <= 0:
		return false
	var dst: Dictionary = _slots[to_idx]
	var dst_id: int = int(dst.block_id)
	var dst_cnt: int = int(dst.count)
	var max_stack: int = _Items.get_max_stack(src_id)
	if dst_id == src_id and max_stack > 1 and dst_cnt < max_stack:
		var put: int = mini(max_stack - dst_cnt, src_cnt)
		dst.count = dst_cnt + put
		var rem: int = src_cnt - put
		if rem <= 0:
			_slots[from_idx] = _empty_slot()
		else:
			src.count = rem
		inventory_changed.emit()
		return true
	_slots[from_idx] = dst
	_slots[to_idx] = src
	inventory_changed.emit()
	return true


func take_from_slot(slot_idx: int, count: int = -1) -> Dictionary:
	if slot_idx < 0 or slot_idx >= TOTAL_SLOTS:
		return {}
	var s: Dictionary = _slots[slot_idx]
	var bid: int = int(s.block_id)
	var avail: int = int(s.count)
	if bid == _Blocks.UDARA or avail <= 0:
		return {}
	var take_cnt: int = avail if (count <= 0 or count >= avail) else count
	var out := {
		"block_id": bid,
		"count": take_cnt,
		"rarity": int(s.rarity),
		"passive_id": int(s.passive_id),
	}
	var rem: int = avail - take_cnt
	if rem <= 0:
		_slots[slot_idx] = _empty_slot()
	else:
		s.count = rem
	inventory_changed.emit()
	return out


func take_from_equipment(equip_key: String) -> Dictionary:
	if not _equipment.has(equip_key):
		return {}
	var eq: Dictionary = _equipment[equip_key]
	if int(eq.block_id) == _Blocks.UDARA or int(eq.count) <= 0:
		return {}
	var out: Dictionary = eq.duplicate()
	_equipment[equip_key] = _empty_slot()
	equipment_changed.emit()
	return out


static func _storage_group_rank(bid: int) -> int:
	if _Items.is_gear(bid):
		return 0
	if _Blocks.is_edible(bid):
		return 2
	if not _Blocks.is_placeable(bid):
		return 1
	return 3


func sort_storage_slots() -> bool:
	var storage_count: int = TOTAL_SLOTS - HOTBAR_SIZE
	var stack_totals: Dictionary = {}
	var entries: Array[Dictionary] = []

	for i in range(HOTBAR_SIZE, TOTAL_SLOTS):
		var s: Dictionary = _slots[i]
		var bid: int = int(s.block_id)
		var cnt: int = int(s.count)
		if bid == _Blocks.UDARA or cnt <= 0:
			continue
		var is_valid: bool = _Items.is_valid_item_id(bid)
		var max_stack: int = _Items.get_max_stack(bid) if is_valid else 1
		if max_stack > 1:
			stack_totals[bid] = int(stack_totals.get(bid, 0)) + cnt
		else:
			var is_g: bool = is_valid and _Items.is_gear(bid)
			entries.append({
				"block_id": bid,
				"count": cnt,
				"rarity": int(s.rarity) if is_g else 0,
				"passive_id": int(s.passive_id) if is_g else 0,
			})

	for bid_var in stack_totals.keys():
		var bid: int = int(bid_var)
		var rem: int = int(stack_totals[bid_var])
		var max_stack: int = _Items.get_max_stack(bid)
		while rem > 0:
			var put: int = mini(rem, max_stack)
			entries.append({"block_id": bid, "count": put, "rarity": 0, "passive_id": 0})
			rem -= put

	if entries.size() > storage_count:
		return false

	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra: int = _storage_group_rank(int(a.block_id))
		var rb: int = _storage_group_rank(int(b.block_id))
		if ra != rb:
			return ra < rb
		var ida: int = int(a.block_id)
		var idb: int = int(b.block_id)
		if ida != idb:
			return ida < idb
		var rara: int = int(a.rarity)
		var rarb: int = int(b.rarity)
		if rara != rarb:
			return rara > rarb
		var cnta: int = int(a.count)
		var cntb: int = int(b.count)
		if cnta != cntb:
			return cnta > cntb
		return int(a.passive_id) < int(b.passive_id)
	)

	while entries.size() < storage_count:
		entries.append(_empty_slot())

	var changed: bool = false
	for idx in range(storage_count):
		var slot_idx: int = HOTBAR_SIZE + idx
		var cur: Dictionary = _slots[slot_idx]
		var nxt: Dictionary = entries[idx]
		if (
			int(cur.block_id) != int(nxt.block_id)
			or int(cur.count) != int(nxt.count)
			or int(cur.rarity) != int(nxt.rarity)
			or int(cur.passive_id) != int(nxt.passive_id)
		):
			_slots[slot_idx] = nxt
			changed = true

	if changed:
		inventory_changed.emit()
	return changed


func equip_from_slot(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= TOTAL_SLOTS:
		return false
	var s: Dictionary = _slots[slot_index]
	var bid: int = int(s.block_id)
	if bid == _Blocks.UDARA or int(s.count) <= 0:
		return false
	var eq_key: String = _Items.get_equip_slot(bid)
	if eq_key == "" or not _equipment.has(eq_key):
		return false

	var prev_eq: Dictionary = _equipment[eq_key]
	_equipment[eq_key] = s.duplicate()
	_equipment[eq_key].count = 1
	if int(prev_eq.block_id) != _Blocks.UDARA and int(prev_eq.count) > 0:
		_slots[slot_index] = prev_eq.duplicate()
		_slots[slot_index].count = 1
	else:
		_slots[slot_index] = _empty_slot()
	equipment_changed.emit()
	inventory_changed.emit()
	return true


func unequip_slot(equip_key: String) -> bool:
	if not _equipment.has(equip_key):
		return false
	var eq: Dictionary = _equipment[equip_key]
	var bid: int = int(eq.block_id)
	if bid == _Blocks.UDARA or int(eq.count) <= 0:
		return false
	# Find an empty slot before mutating equipment so a full bag never deletes gear.
	var empty_idx: int = -1
	for i in range(TOTAL_SLOTS):
		if int(_slots[i].block_id) == _Blocks.UDARA or int(_slots[i].count) <= 0:
			empty_idx = i
			break
	if empty_idx < 0:
		inventory_full.emit(bid, 1)
		return false
	_slots[empty_idx] = eq.duplicate()
	_slots[empty_idx].count = 1
	_equipment[equip_key] = _empty_slot()
	equipment_changed.emit()
	inventory_changed.emit()
	return true


func get_equipment_modifiers() -> Dictionary:
	var pick_eq: Dictionary = _equipment["pickaxe"]
	var axe_eq: Dictionary = _equipment["axe"]
	var shovel_eq: Dictionary = _equipment["shovel"]
	var head_eq: Dictionary = _equipment["head"]
	var body_eq: Dictionary = _equipment["body"]

	var pick_id: int = int(pick_eq.block_id)
	var pick_r: int = int(pick_eq.rarity)
	var pick_p: int = int(pick_eq.passive_id)

	var axe_id: int = int(axe_eq.block_id)
	var axe_r: int = int(axe_eq.rarity)
	var axe_p: int = int(axe_eq.passive_id)

	var shovel_id: int = int(shovel_eq.block_id)
	var shovel_r: int = int(shovel_eq.rarity)
	var shovel_p: int = int(shovel_eq.passive_id)

	var pick_tier: int = _Items.get_tier(pick_id)
	var pick_speed: float = _Items.get_base_speed_mult(pick_id) * (_Items.get_rarity_mult(pick_r) if pick_tier > 0 else 1.0)
	var axe_tier: int = _Items.get_tier(axe_id)
	var axe_speed: float = _Items.get_base_speed_mult(axe_id) * (_Items.get_rarity_mult(axe_r) if axe_tier > 0 else 1.0)
	var shovel_tier: int = _Items.get_tier(shovel_id)
	var shovel_speed: float = _Items.get_base_speed_mult(shovel_id) * (_Items.get_rarity_mult(shovel_r) if shovel_tier > 0 else 1.0)

	var pick_stamina_mult: float = 1.0
	var axe_stamina_mult: float = 1.0
	var shovel_stamina_mult: float = 1.0
	var bonus_ore_chance: float = 0.0
	var bonus_wood_chance: float = 0.0
	var cold_protect: float = 0.0
	var heat_protect: float = 0.0
	var rain_protect: float = 0.0
	var lava_dmg_mult: float = 1.0
	var combat_dmg_mult: float = 1.0
	var hunger_thirst_mult: float = 1.0

	if pick_p == _Items.PASSIVE_BELIUNG_BARA:
		heat_protect += 6.0
		bonus_ore_chance += 0.20
	elif pick_p == _Items.PASSIVE_RINGAN_TANGAN:
		pick_speed *= 1.15

	if axe_p == _Items.PASSIVE_KAPAK_RIMBA:
		axe_stamina_mult *= 0.80
		bonus_wood_chance += 0.18
	elif axe_p == _Items.PASSIVE_RINGAN_TANGAN:
		axe_speed *= 1.15

	if shovel_p == _Items.PASSIVE_RINGAN_TANGAN:
		shovel_speed *= 1.15

	for arm_eq in [head_eq, body_eq]:
		var aid: int = int(arm_eq.block_id)
		if aid == _Blocks.UDARA:
			continue
		var rmult: float = _Items.get_rarity_mult(int(arm_eq.rarity))
		var st: Dictionary = _Items.get_armor_stats(aid)
		cold_protect += float(st.cold_protect) * rmult
		heat_protect += float(st.heat_protect) * rmult
		rain_protect = maxf(rain_protect, clampf(float(st.rain_protect) * rmult, 0.0, 0.95))
		lava_dmg_mult *= float(st.lava_dmg_mult)
		combat_dmg_mult *= float(st.get("combat_dmg_mult", 1.0))
		if int(arm_eq.passive_id) == _Items.PASSIVE_SENTOSA:
			hunger_thirst_mult *= 0.90

	return {
		"pickaxe_tier": pick_tier,
		"pickaxe_speed": pick_speed,
		"axe_tier": axe_tier,
		"axe_speed": axe_speed,
		"shovel_tier": shovel_tier,
		"shovel_speed": shovel_speed,
		"pickaxe_stamina_mult": pick_stamina_mult,
		"axe_stamina_mult": axe_stamina_mult,
		"shovel_stamina_mult": shovel_stamina_mult,
		"cold_protect": cold_protect,
		"heat_protect": heat_protect,
		"rain_protect": clampf(rain_protect, 0.0, 0.95),
		"lava_dmg_mult": clampf(lava_dmg_mult, 0.35, 1.0),
		"combat_dmg_mult": clampf(combat_dmg_mult, 0.45, 1.0),
		"hunger_thirst_mult": clampf(hunger_thirst_mult, 0.75, 1.0),
		"bonus_ore_chance": bonus_ore_chance,
		"bonus_wood_chance": bonus_wood_chance,
	}


func set_slot_creative(index: int, block_id: int) -> void:
	if not creative_mode or index < 0 or index >= TOTAL_SLOTS:
		return
	if block_id == _Blocks.UDARA:
		_slots[index] = _empty_slot()
	else:
		_slots[index] = {"block_id": block_id, "count": 1, "rarity": 0, "passive_id": 0}
	inventory_changed.emit()


func set_creative_mode(enabled: bool) -> void:
	if creative_mode == enabled:
		return
	creative_mode = enabled
	creative_toggled.emit(creative_mode)
	inventory_changed.emit()


func toggle_creative() -> void:
	set_creative_mode(not creative_mode)


func count_item(block_id: int) -> int:
	var total: int = 0
	for s in _slots:
		if int(s.block_id) == block_id:
			total += int(s.count)
	return total


func count_natural_logs() -> int:
	var total: int = 0
	for s in _slots:
		if _Blocks.is_natural_log(int(s.block_id)):
			total += int(s.count)
	return total


func count_stones() -> int:
	var total: int = 0
	for s in _slots:
		var bid: int = int(s.block_id)
		if bid == _Blocks.BATU or bid == _Blocks.BATU_VULKANIK:
			total += int(s.count)
	return total


func has_space_for_item(item_id: int, count: int) -> bool:
	return _has_space_for(item_id, count)


func _has_space_for(block_id: int, count: int) -> bool:
	if not _Items.is_valid_item_id(block_id):
		return false
	if count <= 0:
		return true
	var max_per_slot: int = _Items.get_max_stack(block_id)
	var need: int = count
	for s in _slots:
		var bid: int = int(s.block_id)
		if bid == _Blocks.UDARA or int(s.count) <= 0:
			need -= max_per_slot
		elif max_per_slot > 1 and bid == block_id and int(s.count) < max_per_slot:
			need -= (max_per_slot - int(s.count))
		if need <= 0:
			return true
	return false


func count_matching(pred: Callable) -> int:
	var total: int = 0
	for s in _slots:
		var bid: int = int(s.block_id)
		var cnt: int = int(s.count)
		if bid != _Blocks.UDARA and cnt > 0 and bool(pred.call(bid)):
			total += cnt
	return total


func consume_matching(pred: Callable, amount: int) -> bool:
	return _consume_matching(pred, amount)


func _consume_matching(pred: Callable, amount: int) -> bool:
	var rem: int = amount
	for i in range(TOTAL_SLOTS):
		if rem <= 0:
			break
		var s: Dictionary = _slots[i]
		var bid: int = int(s.block_id)
		var cnt: int = int(s.count)
		if bid != _Blocks.UDARA and cnt > 0 and bool(pred.call(bid)):
			var take: int = mini(cnt, rem)
			s.count = cnt - take
			if int(s.count) <= 0:
				_slots[i] = _empty_slot()
			rem -= take
	if rem == 0:
		inventory_changed.emit()
	return rem == 0


func will_consume_free_a_slot(pred: Callable, amount: int) -> bool:
	return _will_consume_free_a_slot(pred, amount)


func _will_consume_free_a_slot(pred: Callable, amount: int) -> bool:
	var rem: int = amount
	for s in _slots:
		if rem <= 0:
			break
		var bid: int = int(s.block_id)
		var cnt: int = int(s.count)
		if bid != _Blocks.UDARA and cnt > 0 and bool(pred.call(bid)):
			var take: int = mini(cnt, rem)
			rem -= take
			if cnt - take <= 0:
				return true
	return false


func can_craft_campfire() -> bool:
	if creative_mode:
		return true
	return count_natural_logs() >= 3 and count_stones() >= 2


func craft_campfire() -> bool:
	if not can_craft_campfire():
		return false
	if creative_mode:
		if not _has_space_for(_Blocks.API_UNGGUN, 1):
			inventory_full.emit(_Blocks.API_UNGGUN, 1)
			return false
		return add_item(_Blocks.API_UNGGUN, 1) == 0

	var log_pred := func(bid: int) -> bool: return _Blocks.is_natural_log(bid)
	var stone_pred := func(bid: int) -> bool: return bid == _Blocks.BATU or bid == _Blocks.BATU_VULKANIK
	var has_space: bool = (
		_has_space_for(_Blocks.API_UNGGUN, 1)
		or _will_consume_free_a_slot(log_pred, 3)
		or _will_consume_free_a_slot(stone_pred, 2)
	)
	if not has_space:
		inventory_full.emit(_Blocks.API_UNGGUN, 1)
		return false

	_consume_matching(log_pred, 3)
	_consume_matching(stone_pred, 2)
	return add_item(_Blocks.API_UNGGUN, 1) == 0


func cook_rice_in_slot(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= TOTAL_SLOTS:
		return false
	var s: Dictionary = _slots[slot_idx]
	if int(s.block_id) != _Blocks.PADI_LIAR or int(s.count) <= 0:
		return false
	var frees_slot: bool = (not creative_mode) and int(s.count) == 1
	if not frees_slot and not _has_space_for(_Blocks.NASI_PANGGANG, 1):
		inventory_full.emit(_Blocks.NASI_PANGGANG, 1)
		return false
	if not consume_slot(slot_idx, 1):
		return false
	add_item(_Blocks.NASI_PANGGANG, 1)
	return true


func to_dict() -> Dictionary:
	var s_arr: Array = []
	for s in _slots:
		s_arr.append({
			"block_id": int(s.block_id),
			"count": int(s.count),
			"rarity": int(s.rarity),
			"passive_id": int(s.passive_id),
		})
	var eq_out: Dictionary = {}
	for k in EQUIP_KEYS:
		var e: Dictionary = _equipment[k]
		eq_out[k] = {
			"block_id": int(e.block_id),
			"count": int(e.count),
			"rarity": int(e.rarity),
			"passive_id": int(e.passive_id),
		}
	return {
		"creative_mode": creative_mode,
		"slots": s_arr,
		"equipment": eq_out,
	}


func from_dict(data: Dictionary) -> void:
	for i in range(TOTAL_SLOTS):
		_slots[i] = _empty_slot()
	for k in EQUIP_KEYS:
		_equipment[k] = _empty_slot()

	if data.has("slots") and data["slots"] is Array:
		var s_arr: Array = data["slots"]
		for i in range(mini(TOTAL_SLOTS, s_arr.size())):
			if s_arr[i] is Dictionary:
				var sd: Dictionary = s_arr[i]
				var raw_bid: Variant = sd.get("block_id", _Blocks.UDARA)
				var raw_cnt: Variant = sd.get("count", 0)
				if not ((raw_bid is int or raw_bid is float) and (raw_cnt is int or raw_cnt is float)):
					continue
				var bid: int = int(raw_bid)
				var cnt: int = maxi(0, int(raw_cnt))
				var is_valid_id: bool = _Items.is_valid_item_id(bid)
				if is_valid_id and cnt > 0:
					var is_g: bool = _Items.is_gear(bid)
					var raw_r: Variant = sd.get("rarity", 0)
					var raw_p: Variant = sd.get("passive_id", 0)
					var r_val: int = clampi(int(raw_r), 0, 2) if (is_g and (raw_r is int or raw_r is float)) else 0
					var p_val: int = clampi(int(raw_p), 0, 4) if (is_g and (raw_p is int or raw_p is float)) else 0
					_slots[i] = {
						"block_id": bid,
						"count": mini(cnt, _Items.get_max_stack(bid)),
						"rarity": r_val,
						"passive_id": p_val,
					}

	if data.has("equipment") and data["equipment"] is Dictionary:
		var eq_in: Dictionary = data["equipment"]
		for k in EQUIP_KEYS:
			if eq_in.has(k) and eq_in[k] is Dictionary:
				var ed: Dictionary = eq_in[k]
				var raw_ebid: Variant = ed.get("block_id", _Blocks.UDARA)
				if not (raw_ebid is int or raw_ebid is float):
					continue
				var bid: int = int(raw_ebid)
				if bid != _Blocks.UDARA and _Items.get_equip_slot(bid) == k:
					var raw_er: Variant = ed.get("rarity", 0)
					var raw_ep: Variant = ed.get("passive_id", 0)
					_equipment[k] = {
						"block_id": bid,
						"count": 1,
						"rarity": clampi(int(raw_er), 0, 2) if (raw_er is int or raw_er is float) else 0,
						"passive_id": clampi(int(raw_ep), 0, 4) if (raw_ep is int or raw_ep is float) else 0,
					}

	var next_creative: bool = bool(data.get("creative_mode", false))
	var creative_changed: bool = (next_creative != creative_mode)
	creative_mode = next_creative
	if creative_changed:
		creative_toggled.emit(creative_mode)
	equipment_changed.emit()
	inventory_changed.emit()
