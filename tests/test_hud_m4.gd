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


func test_hud_hotbar_empty_slot_clean_and_title_fades() -> String:
	var inv = _Inventory.new()
	var inter = preload("res://scripts/player/voxel_interactor.gd").new()
	var hud = _Hud.new()
	inter.inventory = inv
	hud.inventory = inv
	hud.interactor = inter
	add_child(inv)
	add_child(inter)
	add_child(hud)
	hud._ready()

	inv.add_item(_Blocks.BATU, 8)
	hud._on_slot_changed(0, _Blocks.BATU)
	var a_start: float = hud.get_active_label_alpha_for_test()
	hud._process(1.0)
	var a_mid: float = hud.get_active_label_alpha_for_test()
	hud._process(1.5)
	var a_end: float = hud.get_active_label_alpha_for_test()
	var empty_clean: bool = hud.is_empty_hotbar_slot_clean_for_test(5)
	hud.queue_free(); inter.queue_free(); inv.free()

	if a_start < 0.99 or a_mid < 0.90 or a_end > 0.05:
		return "Active item title fade curve wrong (start=%.2f, mid=%.2f, end=%.2f)" % [a_start, a_mid, a_end]
	if not empty_clean:
		return "Empty hotbar slot 5 must be clean without '-' placeholder"
	return "OK"


func test_hud_interact_prompt_and_phase_icon() -> String:
	var inv = _Inventory.new()
	var inter = preload("res://scripts/player/voxel_interactor.gd").new()
	var dn = preload("res://scripts/survival/day_night_cycle.gd").new()
	var ws = preload("res://scripts/survival/weather_system.gd").new()
	var hud = _Hud.new()
	inter.inventory = inv
	hud.inventory = inv
	hud.interactor = inter
	hud.day_night = dn
	hud.weather_system = ws
	add_child(inv); add_child(inter); add_child(dn); add_child(ws); add_child(hud)
	hud._ready()

	inter._current_hit = {"hit": true, "block_id": _Blocks.MEJA_TEMPA}
	hud._process(0.05)
	var prompt: String = hud.get_interact_prompt_text_for_test()
	var has_clock_icon: bool = hud._clock_icon != null and hud._clock_icon.texture != null
	hud.queue_free(); inter.queue_free(); dn.queue_free(); ws.queue_free(); inv.free()

	if prompt != "[F] Buka Meja Tempa":
		return "Expected HUD interact prompt '[F] Buka Meja Tempa', got '%s'" % prompt
	if not has_clock_icon:
		return "Expected HUD clock pill to render a phase/weather icon texture"
	return "OK"


func test_craft_filter_modes() -> String:
	var inv = _Inventory.new()
	var sk = _Skills.new()
	var hud = _Hud.new()
	hud.inventory = inv
	hud.skill_system = sk
	add_child(inv); add_child(sk); add_child(hud)
	hud._ready()
	hud._set_bag_open(true)
	hud.set_bag_tab(1)

	var total_all: int = _Recipes.get_all_recipes().size()
	var total_hand: int = 0
	var total_forge: int = 0
	for r in _Recipes.get_all_recipes():
		if bool(r.requires_forge):
			total_forge += 1
		else:
			total_hand += 1

	hud.set_craft_filter("all")
	var c_all: int = hud.get_visible_recipe_count_for_test()
	hud.set_craft_filter("hand")
	var c_hand: int = hud.get_visible_recipe_count_for_test()
	hud.set_craft_filter("forge")
	var c_forge: int = hud.get_visible_recipe_count_for_test()
	hud.set_craft_filter("craftable")
	var c_craft0: int = hud.get_visible_recipe_count_for_test()

	inv.add_item(_Blocks.KAYU_TROPIS, 4)
	hud.set_craft_filter("craftable")
	var c_craft1: int = hud.get_visible_recipe_count_for_test()

	hud.queue_free(); inv.free(); sk.free()
	if c_all != total_all or c_hand != total_hand or c_forge != total_forge:
		return "Filter counts mismatch (all=%d/%d, hand=%d/%d, forge=%d/%d)" % [c_all, total_all, c_hand, total_hand, c_forge, total_forge]
	if c_craft0 != 0 or c_craft1 < 1:
		return "Craftable filter failed (empty=%d, with_logs=%d)" % [c_craft0, c_craft1]
	return "OK"


func test_tooltip_clamps_inside_viewport_and_hides_on_close_or_tab_switch() -> String:
	var inv = _Inventory.new()
	var hud = _Hud.new()
	hud.inventory = inv
	add_child(inv); add_child(hud)
	hud._ready()
	hud._set_bag_open(true)
	hud.set_bag_tab(0)

	hud.show_item_tooltip_for_test(_Items.BELIUNG_PUSAKA, _Items.RARITY_PUSAKA, _Items.PASSIVE_BELIUNG_BARA, 1, Vector2(1140, 635))
	var txt: String = hud.get_tooltip_text_for_test()
	var clamped: bool = hud.is_tooltip_clamped_inside_viewport_for_test()

	hud.set_bag_tab(1)
	var after_tab: String = hud.get_tooltip_text_for_test()

	hud.show_item_tooltip_for_test(_Blocks.BATU, 0, 0, 10, Vector2(100, 100))
	hud._set_bag_open(false)
	var after_close: String = hud.get_tooltip_text_for_test()

	hud.queue_free(); inv.free()
	if not txt.contains("Beliung Pusaka") or not txt.contains("Beliung Bara"):
		return "Tooltip text missing expected gear details: %s" % txt
	if not clamped:
		return "Tooltip at (1140, 635) escaped viewport bounds"
	if after_tab != "":
		return "Tooltip must hide when switching bag tab, got: %s" % after_tab
	if after_close != "":
		return "Tooltip must hide when closing bag, got: %s" % after_close
	return "OK"


func test_review_fixes_tooltip_stale_fade_dedup_active_gold_and_unlocked_prompt() -> String:
	var inv = _Inventory.new()
	var inter = preload("res://scripts/player/voxel_interactor.gd").new()
	var hud = _Hud.new()
	inter.inventory = inv
	hud.inventory = inv
	hud.interactor = inter
	add_child(inv); add_child(inter); add_child(hud)
	hud._ready()

	# 1. Tooltip must clear when hovered slot is mutated via equip/swap/unequip or F4 creative toggle
	inv.add_item(_Items.BELIUNG_BESI, 1, _Items.RARITY_LANGKA, _Items.PASSIVE_NONE)
	hud._set_bag_open(true)
	hud.set_bag_tab(0)
	hud.show_item_tooltip_for_test(_Items.BELIUNG_BESI, _Items.RARITY_LANGKA, 0, 1, Vector2(200, 200))
	hud._on_bag_slot_pressed(0)
	var tip_after_equip: String = hud.get_tooltip_text_for_test()

	hud.set_bag_tab(2)
	hud.show_item_tooltip_for_test(_Items.BELIUNG_BESI, _Items.RARITY_LANGKA, 0, 1, Vector2(200, 200))
	hud._on_unequip_pressed("pickaxe")
	var tip_after_unequip: String = hud.get_tooltip_text_for_test()

	# 2. Active tab & craft filter buttons must show gold highlight (not muted grey disabled text)
	hud.set_bag_tab(1)
	hud.set_craft_filter("hand")
	var tab1_col: Color = hud._tab_buttons[1].get_theme_color("font_disabled_color")
	var hand_btn: Button = hud._craft_filter_buttons.get("hand", null)
	var filt_col: Color = hand_btn.get_theme_color("font_disabled_color") if hand_btn != null else Color.BLACK
	var active_gold_ok: bool = tab1_col.r > 0.90 and tab1_col.g > 0.85 and filt_col.r > 0.90 and filt_col.g > 0.85

	# 3. Unrelated inventory mutation (adding to slot 10 / decrementing active stack) must NOT re-flash faded title
	hud._set_bag_open(false)
	inv.clear_all()
	inv.add_item(_Blocks.BATU, 10)
	hud._process(3.0) # fully faded
	var alpha_before_unrelated: float = hud.get_active_label_alpha_for_test()
	inv.set_slot_creative(10, _Blocks.PASIR) # unrelated slot 10 emits inventory_changed -> interactor slot_changed
	inv.consume_slot(0, 1) # stack 10 -> 9 on same block must not re-flash
	var alpha_after_unrelated: float = hud.get_active_label_alpha_for_test()

	# 4. Contextual [F] prompt must stay hidden when mouse is unlocked (MOUSE_MODE_VISIBLE)
	inter._current_hit = {"hit": true, "block_id": _Blocks.MEJA_TEMPA}
	hud._test_mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud._process(0.05)
	var prompt_unlocked: String = hud.get_interact_prompt_text_for_test()
	hud._test_mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud._process(0.05)
	var prompt_captured: String = hud.get_interact_prompt_text_for_test()

	hud.queue_free(); inter.queue_free(); inv.free()
	if tip_after_equip != "" or tip_after_unequip != "":
		return "Tooltip stayed stale after equip/unequip (equip='%s', unequip='%s')" % [tip_after_equip, tip_after_unequip]
	if not active_gold_ok:
		return "Active tab/filter button should have bright gold text, got tab=%s filter=%s" % [str(tab1_col), str(filt_col)]
	if alpha_before_unrelated > 0.05 or alpha_after_unrelated > 0.05:
		return "Unrelated inventory edit re-flashed faded item title (before=%.2f, after=%.2f)" % [alpha_before_unrelated, alpha_after_unrelated]
	if prompt_unlocked != "" or prompt_captured != "[F] Buka Meja Tempa":
		return "Interact prompt mouse-mode gating wrong (unlocked='%s', captured='%s')" % [prompt_unlocked, prompt_captured]
	return "OK"
