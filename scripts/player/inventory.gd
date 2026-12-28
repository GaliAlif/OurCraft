class_name Inventory
extends Node

signal inventory_changed()
signal item_added(block_id: int, count: int)
signal inventory_full(block_id: int, dropped_count: int)
signal creative_toggled(enabled: bool)

const _Blocks := preload("res://scripts/core/block_registry.gd")

const HOTBAR_SIZE: int = 8
const TOTAL_SLOTS: int = 32
const MAX_STACK: int = 64

var creative_mode: bool = false
var _slots: Array[Dictionary] = []


func _init() -> void:
	_slots.resize(TOTAL_SLOTS)
	for i in range(TOTAL_SLOTS):
		_slots[i] = {"block_id": _Blocks.UDARA, "count": 0}


func get_slot(index: int) -> Dictionary:
	if index < 0 or index >= TOTAL_SLOTS:
		return {"block_id": _Blocks.UDARA, "count": 0}
	return _slots[index].duplicate()


func add_item(block_id: int, count: int = 1) -> int:
	if block_id == _Blocks.UDARA or count <= 0:
		return 0
	var remaining: int = count
	var added_total: int = 0

	# 1. Stack onto existing partial stacks first.
	for i in range(TOTAL_SLOTS):
		if remaining <= 0:
			break
		if _slots[i].block_id == block_id and _slots[i].count < MAX_STACK:
			var space: int = MAX_STACK - int(_slots[i].count)
			var put: int = mini(space, remaining)
			_slots[i].count += put
			remaining -= put
			added_total += put

	# 2. Fill empty slots (hotbar 0..7 first, then bag 8..31).
	for i in range(TOTAL_SLOTS):
		if remaining <= 0:
			break
		if _slots[i].block_id == _Blocks.UDARA or _slots[i].count <= 0:
			var put: int = mini(MAX_STACK, remaining)
			_slots[i].block_id = block_id
			_slots[i].count = put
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
	if s.block_id == _Blocks.UDARA or int(s.count) <= 0:
		return false
	if creative_mode:
		return true
	if int(s.count) < count:
		return false
	s.count = int(s.count) - count
	if int(s.count) <= 0:
		s.block_id = _Blocks.UDARA
		s.count = 0
	inventory_changed.emit()
	return true


func swap_slots(a: int, b: int) -> void:
	if a < 0 or a >= TOTAL_SLOTS or b < 0 or b >= TOTAL_SLOTS or a == b:
		return
	var tmp: Dictionary = _slots[a]
	_slots[a] = _slots[b]
	_slots[b] = tmp
	inventory_changed.emit()


func set_slot_creative(index: int, block_id: int) -> void:
	if not creative_mode or index < 0 or index >= TOTAL_SLOTS:
		return
	if block_id == _Blocks.UDARA:
		_slots[index] = {"block_id": _Blocks.UDARA, "count": 0}
	else:
		_slots[index] = {"block_id": block_id, "count": 1}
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


func _has_space_for(block_id: int, count: int) -> bool:
	var need: int = count
	for s in _slots:
		var bid: int = int(s.block_id)
		if bid == _Blocks.UDARA or int(s.count) <= 0:
			need -= MAX_STACK
		elif bid == block_id and int(s.count) < MAX_STACK:
			need -= (MAX_STACK - int(s.count))
		if need <= 0:
			return true
	return false


func _consume_matching(pred: Callable, amount: int) -> bool:
	var rem: int = amount
	for s in _slots:
		if rem <= 0:
			break
		var bid: int = int(s.block_id)
		var cnt: int = int(s.count)
		if bid != _Blocks.UDARA and cnt > 0 and bool(pred.call(bid)):
			var take: int = mini(cnt, rem)
			s.count = cnt - take
			if int(s.count) <= 0:
				s.block_id = _Blocks.UDARA
				s.count = 0
			rem -= take
	return rem == 0


func can_craft_campfire() -> bool:
	if creative_mode:
		return true
	return count_natural_logs() >= 3 and count_stones() >= 2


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
