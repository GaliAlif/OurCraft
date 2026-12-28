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
