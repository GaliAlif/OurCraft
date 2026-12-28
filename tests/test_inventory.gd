extends Node

const BlockRegistryScript := preload("res://scripts/core/block_registry.gd")
const InventoryScript := preload("res://scripts/player/inventory.gd")


func test_add_stacks_up_to_64_and_spills_to_next_slot() -> String:
	var inv: Node = InventoryScript.new()
	add_child(inv)
	var rem1: int = inv.add_item(BlockRegistryScript.BATU, 50)
	var rem2: int = inv.add_item(BlockRegistryScript.BATU, 30)
	var s0: Dictionary = inv.get_slot(0)
	var s1: Dictionary = inv.get_slot(1)
	inv.queue_free()
	if rem1 != 0 or rem2 != 0:
		return "expected 0 overflow, got %d, %d" % [rem1, rem2]
	if s0.block_id != BlockRegistryScript.BATU or s0.count != 64:
		return "expected slot 0 = 64 BATU, got %s" % [s0]
	if s1.block_id != BlockRegistryScript.BATU or s1.count != 16:
		return "expected slot 1 = 16 BATU, got %s" % [s1]
	return "OK"


func test_consume_decrements_and_clears_slot() -> String:
	var inv: Node = InventoryScript.new()
	add_child(inv)
	inv.add_item(BlockRegistryScript.PASIR, 2)
	var ok1: bool = inv.consume_slot(0, 1)
	var mid: Dictionary = inv.get_slot(0)
	var ok2: bool = inv.consume_slot(0, 1)
	var after: Dictionary = inv.get_slot(0)
	var ok3: bool = inv.consume_slot(0, 1)
	inv.queue_free()
	if not ok1 or mid.count != 1:
		return "expected count 1 after first consume, got %s" % [mid]
	if not ok2 or after.block_id != 0 or after.count != 0:
		return "expected empty slot after second consume, got %s" % [after]
	if ok3:
		return "consuming empty slot must return false"
	return "OK"


func test_creative_mode_does_not_decrement_stock() -> String:
	var inv: Node = InventoryScript.new()
	add_child(inv)
	inv.set_creative_mode(true)
	inv.set_slot_creative(0, BlockRegistryScript.BATU_PUSAKA)
	var ok: bool = inv.consume_slot(0, 1)
	var s0: Dictionary = inv.get_slot(0)
	inv.queue_free()
	if not ok or s0.block_id != BlockRegistryScript.BATU_PUSAKA or s0.count < 1:
		return "creative mode consume must succeed without emptying slot: %s" % [s0]
	return "OK"


func test_swap_slots_exchanges_contents() -> String:
	var inv: Node = InventoryScript.new()
	add_child(inv)
	inv.add_item(BlockRegistryScript.BATU, 5)
	inv.add_item(BlockRegistryScript.BAMBU, 12)
	inv.swap_slots(0, 8)
	var s0: Dictionary = inv.get_slot(0)
	var s8: Dictionary = inv.get_slot(8)
	inv.queue_free()
	if s0.block_id != 0 or s8.block_id != BlockRegistryScript.BATU or s8.count != 5:
		return "swap_slots failed: s0=%s s8=%s" % [s0, s8]
	return "OK"
