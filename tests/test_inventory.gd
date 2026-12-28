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


func test_full_inventory_emits_inventory_full_signal() -> String:
	var inv: Node = InventoryScript.new()
	add_child(inv)
	var full_events: Array = []
	inv.inventory_full.connect(func(bid: int, rem: int) -> void:
		full_events.append([bid, rem])
	)
	for _i in range(32):
		inv.add_item(BlockRegistryScript.BATU, 64)
	var leftover: int = inv.add_item(BlockRegistryScript.PASIR, 5)
	inv.queue_free()
	if leftover != 5:
		return "expected leftover 5 when full, got %d" % leftover
	if full_events.size() != 1 or full_events[0][0] != BlockRegistryScript.PASIR or full_events[0][1] != 5:
		return "expected inventory_full(PASIR, 5), got %s" % [full_events]
	return "OK"


func test_bag_buttons_disable_focus_so_tab_closes_bag() -> String:
	var HudScript := preload("res://scripts/player/hud_controller.gd")
	var hud: CanvasLayer = HudScript.new()
	add_child(hud)
	hud._build_ui()
	if hud._bag_buttons.size() != 32:
		hud.queue_free()
		return "expected 32 bag buttons, got %d" % hud._bag_buttons.size()
	var bad_focus: int = 0
	for btn in hud._bag_buttons:
		if btn == null or btn.focus_mode != Control.FOCUS_NONE:
			bad_focus += 1
	hud.queue_free()
	if bad_focus > 0:
		return "found %d bag buttons with focus enabled (breaks Tab close)" % bad_focus
	return "OK"


func test_craft_campfire_and_cook_rice() -> String:
	var inv: Node = InventoryScript.new()
	add_child(inv)
	if inv.can_craft_campfire():
		inv.queue_free()
		return "empty inventory must not be able to craft campfire"
	inv.add_item(BlockRegistryScript.KAYU_TROPIS, 2)
	inv.add_item(BlockRegistryScript.KAYU_KELAPA, 1)
	inv.add_item(BlockRegistryScript.BATU_VULKANIK, 2)
	var crafted: bool = inv.craft_campfire()
	var camp_cnt: int = inv.count_item(BlockRegistryScript.API_UNGGUN)
	var logs_left: int = inv.count_natural_logs()
	var stones_left: int = inv.count_stones()

	inv.add_item(BlockRegistryScript.PADI_LIAR, 2)
	var rice_slot: int = -1
	for i in range(32):
		if int(inv.get_slot(i).block_id) == BlockRegistryScript.PADI_LIAR:
			rice_slot = i
			break
	var cooked: bool = inv.cook_rice_in_slot(rice_slot)
	var nasi_cnt: int = inv.count_item(BlockRegistryScript.NASI_PANGGANG)
	var padi_left: int = inv.count_item(BlockRegistryScript.PADI_LIAR)
	inv.queue_free()

	if not crafted or camp_cnt != 1 or logs_left != 0 or stones_left != 0:
		return "craft_campfire failed: crafted=%s camp=%d logs=%d stones=%d" % [str(crafted), camp_cnt, logs_left, stones_left]
	if not cooked or nasi_cnt != 1 or padi_left != 1:
		return "cook_rice_in_slot failed: cooked=%s nasi=%d padi=%d" % [str(cooked), nasi_cnt, padi_left]
	return "OK"


func test_craft_campfire_full_bag_creative_and_mixed_survival() -> String:
	# Case A: Creative Mode with 32 full slots (holding 3 logs in slot 0) must return false, not false success.
	var inv_c: Node = InventoryScript.new()
	add_child(inv_c)
	inv_c.set_creative_mode(true)
	inv_c.add_item(BlockRegistryScript.KAYU_TROPIS, 3)
	for _i in range(31):
		inv_c.add_item(BlockRegistryScript.BATU, 64)
	var c_res: bool = inv_c.craft_campfire()
	inv_c.queue_free()
	if c_res:
		return "creative craft_campfire returned true when all 32 slots were full"

	# Case B: Survival Mode full bag where slot 0 has 2 KAYU_TROPIS + slot 1 has 64 KAYU_KELAPA -> consuming 3 logs frees slot 0!
	var inv_s: Node = InventoryScript.new()
	add_child(inv_s)
	inv_s.add_item(BlockRegistryScript.KAYU_TROPIS, 2)
	inv_s.add_item(BlockRegistryScript.KAYU_KELAPA, 64)
	for _i in range(30):
		inv_s.add_item(BlockRegistryScript.BATU, 64)
	var s_res: bool = inv_s.craft_campfire()
	var camps: int = inv_s.count_item(BlockRegistryScript.API_UNGGUN)
	inv_s.queue_free()
	if not s_res or camps != 1:
		return "survival craft_campfire falsely rejected full bag when consuming mixed logs freed slot 0"
	return "OK"


func test_hud_layout_no_overlaps_at_1152x648() -> String:
	var HudScript := preload("res://scripts/player/hud_controller.gd")
	var hud: CanvasLayer = HudScript.new()
	add_child(hud)
	hud._build_ui()
	# Verify _stats_panel sits strictly above bottom hotbar (hotbar starts at offset_top = -84).
	var stats_bottom: float = hud._stats_panel.offset_bottom
	# Verify _hint_label sits below top-left clock pill (y >= 44) and _warning_banner sits below _hint_label.
	var hint_top: float = hud._hint_label.offset_top
	var warn_top: float = hud._warning_banner.offset_top
	hud.queue_free()
	if stats_bottom > -90.0:
		return "_stats_panel bottom (%.1f) overlaps hotbar (-84)" % stats_bottom
	if hint_top < 44.0:
		return "_hint_label top (%.1f) overlaps top-left clock / creative badge" % hint_top
	if warn_top < hint_top + 22.0:
		return "_warning_banner top (%.1f) overlaps _hint_label (%.1f)" % [warn_top, hint_top]
	return "OK"
