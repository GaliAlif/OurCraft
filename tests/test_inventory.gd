extends Node

const BlockRegistryScript := preload("res://scripts/core/block_registry.gd")
const ItemCatalogScript := preload("res://scripts/core/item_catalog.gd")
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
	# Verify _stats_panel sits flush on or above the unified Qian Kun bottom dock.
	var stats_top: float = hud._stats_panel.offset_top
	var stats_bottom: float = hud._stats_panel.offset_bottom
	var dock_top: float = hud.get_hotbar_dock_offset_top_for_test()
	# Verify _hint_label sits below top-left clock pill (y >= 44) and _warning_banner sits below _hint_label.
	var hint_top: float = hud._hint_label.offset_top
	var warn_top: float = hud._warning_banner.offset_top
	hud.queue_free()
	if stats_bottom > dock_top:
		return "_stats_panel bottom (%.1f) overlaps hotbar dock (%.1f)" % [stats_bottom, dock_top]
	if stats_top < -100.0:
		return "_stats_panel top (%.1f) exceeds compact dock ceiling (-100.0)" % stats_top
	if hint_top < 44.0:
		return "_hint_label top (%.1f) overlaps top-left clock / creative badge" % hint_top
	if warn_top < hint_top + 22.0:
		return "_warning_banner top (%.1f) overlaps _hint_label (%.1f)" % [warn_top, hint_top]
	return "OK"


func test_sort_storage_slots_merges_preserves_hotbar_and_metadata() -> String:
	var inv: Node = InventoryScript.new()
	add_child(inv)

	var slots: Array = []
	for _i in range(InventoryScript.TOTAL_SLOTS):
		slots.append({"block_id": BlockRegistryScript.UDARA, "count": 0, "rarity": 0, "passive_id": 0})

	# Seed hotbar boundaries (0 and 7) that must remain untouched.
	slots[0] = {"block_id": BlockRegistryScript.PASIR, "count": 5, "rarity": 0, "passive_id": 0}
	slots[7] = {"block_id": BlockRegistryScript.BATU, "count": 3, "rarity": 0, "passive_id": 0}

	# Seed fragmented storage slots (8..31) with an explicit gap at slot 9.
	slots[8] = {"block_id": BlockRegistryScript.BATU, "count": 10, "rarity": 0, "passive_id": 0}
	slots[10] = {"block_id": ItemCatalogScript.BELIUNG_BESI, "count": 1, "rarity": ItemCatalogScript.RARITY_LANGKA, "passive_id": ItemCatalogScript.PASSIVE_NONE}
	slots[11] = {"block_id": BlockRegistryScript.BATU, "count": 60, "rarity": 0, "passive_id": 0}
	slots[12] = {"block_id": BlockRegistryScript.NASI_PANGGANG, "count": 4, "rarity": 0, "passive_id": 0}
	slots[13] = {"block_id": ItemCatalogScript.BELIUNG_PUSAKA, "count": 1, "rarity": ItemCatalogScript.RARITY_PUSAKA, "passive_id": ItemCatalogScript.PASSIVE_BELIUNG_BARA}
	slots[14] = {"block_id": ItemCatalogScript.TABUNG_AIR, "count": 1, "rarity": 0, "passive_id": 0}
	slots[15] = {"block_id": ItemCatalogScript.TABUNG_AIR, "count": 1, "rarity": 0, "passive_id": 0}
	inv.from_dict({"slots": slots})

	var changed_count: Array[int] = [0]
	inv.inventory_changed.connect(func() -> void:
		changed_count[0] += 1
	)

	var first_changed: bool = inv.sort_storage_slots()
	var signals_after_first: int = changed_count[0]
	var second_changed: bool = inv.sort_storage_slots()
	var signals_after_second: int = changed_count[0]

	var s0: Dictionary = inv.get_slot(0)
	var s7: Dictionary = inv.get_slot(7)
	var s8: Dictionary = inv.get_slot(8)
	var s9: Dictionary = inv.get_slot(9)
	var s10: Dictionary = inv.get_slot(10)
	var s11: Dictionary = inv.get_slot(11)
	var s12: Dictionary = inv.get_slot(12)
	var s13: Dictionary = inv.get_slot(13)
	var s14: Dictionary = inv.get_slot(14)

	var total_pasir: int = inv.count_item(BlockRegistryScript.PASIR)
	var total_batu: int = inv.count_item(BlockRegistryScript.BATU)
	var total_besi_pick: int = inv.count_item(ItemCatalogScript.BELIUNG_BESI)
	var total_pusaka_pick: int = inv.count_item(ItemCatalogScript.BELIUNG_PUSAKA)
	var total_tabung: int = inv.count_item(ItemCatalogScript.TABUNG_AIR)
	var total_nasi: int = inv.count_item(BlockRegistryScript.NASI_PANGGANG)

	var non_empty_tail: int = 0
	for i in range(15, InventoryScript.TOTAL_SLOTS):
		if int(inv.get_slot(i).block_id) != BlockRegistryScript.UDARA or int(inv.get_slot(i).count) != 0:
			non_empty_tail += 1
	var non_empty_hotbar_mid: int = 0
	for i in range(1, 7):
		if int(inv.get_slot(i).block_id) != BlockRegistryScript.UDARA or int(inv.get_slot(i).count) != 0:
			non_empty_hotbar_mid += 1

	inv.queue_free()

	if not first_changed or signals_after_first != 1:
		return "expected first sort_storage_slots() -> true with 1 signal, got %s and %d" % [str(first_changed), signals_after_first]
	if second_changed or signals_after_second != 1:
		return "expected second sort_storage_slots() -> false with no extra signal, got %s and %d" % [str(second_changed), signals_after_second]
	if int(s0.block_id) != BlockRegistryScript.PASIR or int(s0.count) != 5:
		return "hotbar slot 0 mutated: %s" % [s0]
	if int(s7.block_id) != BlockRegistryScript.BATU or int(s7.count) != 3:
		return "hotbar slot 7 mutated: %s" % [s7]
	if non_empty_hotbar_mid != 0:
		return "hotbar slots 1..6 mutated: %d non-empty" % non_empty_hotbar_mid
	if int(s8.block_id) != ItemCatalogScript.BELIUNG_BESI or int(s8.count) != 1 or int(s8.rarity) != ItemCatalogScript.RARITY_LANGKA or int(s8.passive_id) != ItemCatalogScript.PASSIVE_NONE:
		return "expected slot 8 = BELIUNG_BESI Langka, got %s" % [s8]
	if int(s9.block_id) != ItemCatalogScript.BELIUNG_PUSAKA or int(s9.count) != 1 or int(s9.rarity) != ItemCatalogScript.RARITY_PUSAKA or int(s9.passive_id) != ItemCatalogScript.PASSIVE_BELIUNG_BARA:
		return "expected slot 9 = BELIUNG_PUSAKA Pusaka/Beliung Bara, got %s" % [s9]
	if int(s10.block_id) != ItemCatalogScript.TABUNG_AIR or int(s10.count) != 1:
		return "expected slot 10 = TABUNG_AIR x1, got %s" % [s10]
	if int(s11.block_id) != ItemCatalogScript.TABUNG_AIR or int(s11.count) != 1:
		return "expected slot 11 = TABUNG_AIR x1, got %s" % [s11]
	if int(s12.block_id) != BlockRegistryScript.NASI_PANGGANG or int(s12.count) != 4:
		return "expected slot 12 = NASI_PANGGANG x4, got %s" % [s12]
	if int(s13.block_id) != BlockRegistryScript.BATU or int(s13.count) != 64:
		return "expected slot 13 = BATU x64, got %s" % [s13]
	if int(s14.block_id) != BlockRegistryScript.BATU or int(s14.count) != 6:
		return "expected slot 14 = BATU x6, got %s" % [s14]
	if non_empty_tail != 0:
		return "expected slots 15..31 empty, found %d non-empty" % non_empty_tail
	if total_pasir != 5 or total_batu != 73 or total_besi_pick != 1 or total_pusaka_pick != 1 or total_tabung != 2 or total_nasi != 4:
		return "item totals not conserved: pasir=%d batu=%d besi=%d pusaka=%d tabung=%d nasi=%d" % [total_pasir, total_batu, total_besi_pick, total_pusaka_pick, total_tabung, total_nasi]
	return "OK"


func test_move_or_swap_and_take_from_slot_and_equipment() -> String:
	var ItemCatalogScript := preload("res://scripts/core/item_catalog.gd")
	var inv: Node = InventoryScript.new()
	add_child(inv)

	# 1. Partial stack merge (50 + 30 -> 64 in target, 16 remaining in source).
	inv._slots[0] = {"block_id": BlockRegistryScript.BATU, "count": 50, "rarity": 0, "passive_id": 0}
	inv._slots[8] = {"block_id": BlockRegistryScript.BATU, "count": 30, "rarity": 0, "passive_id": 0}
	var merged: bool = inv.move_or_swap_slots(8, 0)
	var s0_m: Dictionary = inv.get_slot(0)
	var s8_m: Dictionary = inv.get_slot(8)

	# 2. Swap different items preserving gear metadata.
	inv._slots[1] = {"block_id": ItemCatalogScript.BELIUNG_PUSAKA, "count": 1, "rarity": ItemCatalogScript.RARITY_PUSAKA, "passive_id": ItemCatalogScript.PASSIVE_BELIUNG_BARA}
	var swapped: bool = inv.move_or_swap_slots(1, 9)
	var s1_s: Dictionary = inv.get_slot(1)
	var s9_s: Dictionary = inv.get_slot(9)

	# 3. No-op on empty source or same index.
	var noop_empty: bool = inv.move_or_swap_slots(15, 2)
	var noop_same: bool = inv.move_or_swap_slots(0, 0)

	# 4. take_from_slot: partial (1) and full (-1), plus works in creative mode.
	var taken1: Dictionary = inv.take_from_slot(8, 1)
	var s8_after1: Dictionary = inv.get_slot(8)
	var taken_all: Dictionary = inv.take_from_slot(8, -1)
	var s8_after_all: Dictionary = inv.get_slot(8)

	inv.set_creative_mode(true)
	inv.set_slot_creative(2, BlockRegistryScript.PASIR)
	var taken_creative: Dictionary = inv.take_from_slot(2, -1)
	var s2_after_creative: Dictionary = inv.get_slot(2)
	inv.set_creative_mode(false)

	# 5. take_from_equipment removes equipped gear cleanly without needing bag space.
	inv.equip_from_slot(9)
	var taken_eq: Dictionary = inv.take_from_equipment("pickaxe")
	var eq_after: Dictionary = inv.get_equipment("pickaxe")

	inv.queue_free()
	if not merged or int(s0_m.count) != 64 or int(s8_m.count) != 16:
		return "move_or_swap_slots merge failed: merged=%s s0=%s s8=%s" % [str(merged), str(s0_m), str(s8_m)]
	if not swapped or int(s1_s.block_id) != 0 or int(s9_s.block_id) != ItemCatalogScript.BELIUNG_PUSAKA or int(s9_s.passive_id) != ItemCatalogScript.PASSIVE_BELIUNG_BARA:
		return "move_or_swap_slots gear swap failed: swapped=%s s1=%s s9=%s" % [str(swapped), str(s1_s), str(s9_s)]
	if noop_empty or noop_same:
		return "move_or_swap_slots must return false for empty source / same index"
	if int(taken1.block_id) != BlockRegistryScript.BATU or int(taken1.count) != 1 or int(s8_after1.count) != 15:
		return "take_from_slot(1) failed: taken=%s s8=%s" % [str(taken1), str(s8_after1)]
	if int(taken_all.count) != 15 or int(s8_after_all.block_id) != 0:
		return "take_from_slot(-1) failed: taken=%s s8=%s" % [str(taken_all), str(s8_after_all)]
	if int(taken_creative.block_id) != BlockRegistryScript.PASIR or int(s2_after_creative.block_id) != 0:
		return "take_from_slot must discard creative slot too: taken=%s s2=%s" % [str(taken_creative), str(s2_after_creative)]
	if int(taken_eq.block_id) != ItemCatalogScript.BELIUNG_PUSAKA or int(eq_after.block_id) != 0:
		return "take_from_equipment failed: taken=%s eq=%s" % [str(taken_eq), str(eq_after)]
	return "OK"
