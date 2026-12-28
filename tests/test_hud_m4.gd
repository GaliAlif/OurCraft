extends Node

const _Hud := preload("res://scripts/player/hud_controller.gd")
const _Player := preload("res://scripts/player/player_controller.gd")
const _Inventory := preload("res://scripts/player/inventory.gd")
const _Skills := preload("res://scripts/player/skill_system.gd")
const _Audio := preload("res://scripts/core/audio_manager.gd")
const _Recipes := preload("res://scripts/core/recipe_registry.gd")
const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")


func test_temp_bar_color_bands() -> String:
	var cold: Color = _Hud.compute_temp_bar_color(20.0)
	var comfy: Color = _Hud.compute_temp_bar_color(52.0)
	var hot: Color = _Hud.compute_temp_bar_color(85.0)
	if not (cold.b > cold.r):
		return "Cold color should be blue-dominant, got %s" % str(cold)
	if not (comfy.g > comfy.r and comfy.g > comfy.b):
		return "Comfortable color should be green-dominant, got %s" % str(comfy)
	if not (hot.r > hot.g and hot.r > hot.b):
		return "Extreme heat color should be red-dominant, got %s" % str(hot)
	return "OK"


func test_bag_tabs_and_forge_panel_open() -> String:
	var p = _Player.new()
	var inv = _Inventory.new()
	var sk = _Skills.new()
	var hud = _Hud.new()
	hud.player_body = p
	hud.inventory = inv
	hud.skill_system = sk
	add_child(p)
	add_child(inv)
	add_child(sk)
	add_child(hud)
	hud._ready()

	hud.open_forge_panel()
	var ok_forge: bool = hud.is_bag_open() and hud.get_bag_tab() == 1 and hud.is_forge_mode() and p.ui_open
	hud.handle_escape_key()
	var ok_closed: bool = (not hud.is_bag_open()) and (not hud.is_pause_open()) and (not p.ui_open)

	hud.queue_free(); p.queue_free(); inv.queue_free(); sk.queue_free()
	if not ok_forge:
		return "open_forge_panel must open Bag on tab 1 in forge mode with player.ui_open"
	if not ok_closed:
		return "Esc while Bag is open must close Bag without opening Pause"
	return "OK"


func test_pause_menu_toggle_and_signals() -> String:
	var p = _Player.new()
	var audio = _Audio.new()
	var hud = _Hud.new()
	hud.player_body = p
	hud.audio_manager = audio
	add_child(p)
	add_child(audio)
	add_child(hud)
	hud._ready()

	var counts := {"save": 0, "load": 0, "new": 0}
	hud.save_requested.connect(func() -> void: counts.save += 1)
	hud.load_requested.connect(func() -> void: counts.load += 1)
	hud.new_world_requested.connect(func() -> void: counts.new += 1)

	hud.handle_escape_key()
	var opened: bool = hud.is_pause_open() and p.ui_open
	hud.trigger_save_button_for_test()
	hud.trigger_load_button_for_test()
	hud.trigger_new_world_button_for_test()
	hud.handle_escape_key()
	var closed: bool = (not hud.is_pause_open()) and (not p.ui_open)

	hud.queue_free(); p.queue_free(); audio.queue_free()
	if not opened or not closed:
		return "Pause menu Esc toggle failed (opened=%s, closed=%s)" % [str(opened), str(closed)]
	if counts.save != 1 or counts.load != 1 or counts.new != 1:
		return "Expected save/load/new signals emitted once each, got %s" % str(counts)
	return "OK"


func test_bag_panel_clears_hotbar_at_1152x648() -> String:
	var hud = _Hud.new()
	add_child(hud)
	hud._ready()
	var bag_bottom_at_648: float = 324.0 + hud.get_bag_panel_offset_bottom_for_test()
	hud.queue_free()
	if bag_bottom_at_648 >= 556.0:
		return "Bag panel bottom (%.1f) overlaps hotbar area (>=556) at 1152x648" % bag_bottom_at_648
	return "OK"


func test_pause_menu_pauses_tree_and_clips_long_labels() -> String:
	var p = _Player.new()
	var hud = _Hud.new()
	hud.player_body = p
	add_child(p)
	add_child(hud)
	hud._ready()

	var st := Engine.get_main_loop() as SceneTree
	hud.set_pause_open(true)
	var paused_while_open: bool = st != null and st.paused
	hud.set_pause_open(false)
	var paused_after_close: bool = st != null and st.paused
	var clips_ok: bool = hud.labels_clip_overflow_for_test()
	hud.queue_free(); p.queue_free()

	if not paused_while_open or paused_after_close:
		return "Pause menu must pause/unpause SceneTree (open=%s, close=%s)" % [str(paused_while_open), str(paused_after_close)]
	if not clips_ok:
		return "Hotbar labels and bag buttons must clip long gear names"

	# Verify merged catalyst ingredient count for beliung_pusaka (2 base + 1 catalyst = 3)
	var rec: Dictionary = _Recipes.get_recipe("beliung_pusaka")
	var eff: Array[Dictionary] = _Recipes.get_effective_ingredients(rec, true)
	var pusaka_need: int = 0
	for ing in eff:
		if int(ing.get("block_id", -1)) == _Blocks.BATU_PUSAKA:
			pusaka_need += int(ing.count)
	if pusaka_need != 3:
		return "Expected merged Batu Pusaka requirement 3 with catalyst, got %d" % pusaka_need
	return "OK"


func test_hud_renders_pixel_art_icons_in_hotbar_bag_craft_and_equip() -> String:
	var inv = _Inventory.new()
	var sk = _Skills.new()
	var hud = _Hud.new()
	hud.inventory = inv
	hud.skill_system = sk
	add_child(inv)
	add_child(sk)
	add_child(hud)
	hud._ready()

	inv.add_item(_Blocks.BATU, 8)
	inv.add_item(_Blocks.NASI_PANGGANG, 2)
	inv.add_item(_Items.BELIUNG_PUSAKA, 1, _Items.RARITY_PUSAKA, _Items.PASSIVE_BELIUNG_BARA)
	inv.equip_from_slot(2)

	hud._set_bag_open(true)
	hud.set_bag_tab(0)
	hud.set_bag_tab(1)
	hud.set_bag_tab(2)
	hud.set_bag_tab(0)

	var icons_ok: bool = hud.has_hotbar_and_craft_icons_for_test()
	var bag_bottom_at_648: float = 324.0 + hud.get_bag_panel_offset_bottom_for_test()
	hud.queue_free(); inv.free(); sk.free()

	if not icons_ok:
		return "Expected non-null pixel-art icons in Hotbar, Bag, Craft, and Equipment"
	if bag_bottom_at_648 >= 556.0:
		return "Adding icons pushed Bag panel into hotbar (bottom=%.1f)" % bag_bottom_at_648
	return "OK"
