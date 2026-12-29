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


func test_chest_panel_transfer_flash_and_esc_close() -> String:
	var _Store := preload("res://scripts/world/station_store.gd")
	var p = _Player.new()
	var inv = _Inventory.new()
	var store = _Store.new()
	var hud = _Hud.new()
	hud.player_body = p
	hud.inventory = inv
	hud.station_store = store
	add_child(p); add_child(inv); add_child(store); add_child(hud)
	hud._ready()

	var events: Array = []
	hud.chest_panel_toggled.connect(func(wp: Vector3i, open: bool) -> void:
		events.append([wp, open])
	)

	var wpos := Vector3i(2, 10, 3)
	inv.add_item(_Blocks.BATU, 12)
	var st := Engine.get_main_loop() as SceneTree
	hud.open_chest_panel(wpos)
	var opened_ok: bool = hud.is_chest_open() and (not hud.is_bag_open()) and (not hud.is_pause_open()) and p.ui_open and (st == null or not st.paused)
	var clears_hotbar: bool = (324.0 + hud.get_chest_panel_offset_bottom_for_test()) < 556.0

	hud._on_chest_inv_slot_pressed(0)
	var in_chest_cnt: int = int(store.get_chest_slots(wpos)[0].count)
	var left_inv_cnt: int = inv.count_item(_Blocks.BATU)
	var chest_flashed: bool = hud._is_btn_flashing(hud._chest_slot_buttons[0])

	hud._on_chest_slot_pressed(0)
	var after_chest_cnt: int = int(store.get_chest_slots(wpos)[0].count)
	var back_inv_cnt: int = inv.count_item(_Blocks.BATU)
	var inv_flashed: bool = hud._is_btn_flashing(hud._chest_inv_buttons[0])

	hud.handle_escape_key()
	var closed_ok: bool = (not hud.is_chest_open()) and (not hud.is_pause_open()) and (not p.ui_open)

	hud.queue_free(); p.queue_free(); inv.free(); store.free()
	if not opened_ok:
		return "open_chest_panel state failed (must open chest, unlock ui_open, not pause tree)"
	if not clears_hotbar:
		return "Chest panel overlaps hotbar at 1152x648"
	if in_chest_cnt != 12 or left_inv_cnt != 0 or not chest_flashed:
		return "1-click Tas->Chest failed (chest=%d, inv=%d, flash=%s)" % [in_chest_cnt, left_inv_cnt, str(chest_flashed)]
	if after_chest_cnt != 0 or back_inv_cnt != 12 or not inv_flashed:
		return "1-click Chest->Tas failed (chest=%d, inv=%d, flash=%s)" % [after_chest_cnt, back_inv_cnt, str(inv_flashed)]
	if not closed_ok:
		return "Esc must close Chest without opening Pause"
	if events.size() != 2 or events[0] != [wpos, true] or events[1] != [wpos, false]:
		return "chest_panel_toggled events mismatch: %s" % str(events)
	return "OK"


func test_furnace_panel_bars_smart_route_and_esc_close() -> String:
	var _Store := preload("res://scripts/world/station_store.gd")
	var p = _Player.new()
	var inv = _Inventory.new()
	var store = _Store.new()
	var hud = _Hud.new()
	hud.player_body = p
	hud.inventory = inv
	hud.station_store = store
	add_child(p); add_child(inv); add_child(store); add_child(hud)
	hud._ready()

	var wpos := Vector3i(5, 11, 7)
	inv.add_item(_Blocks.BIJIH_TEMBAGA, 2)
	inv.add_item(_Blocks.BATU_BARA, 1)
	var st := Engine.get_main_loop() as SceneTree
	hud.open_furnace_panel(wpos)
	var opened_ok: bool = hud.is_furnace_open() and (not hud.is_chest_open()) and (not hud.is_pause_open()) and p.ui_open and (st == null or not st.paused)
	var clears_hotbar: bool = (324.0 + hud.get_furnace_panel_offset_bottom_for_test()) < 556.0

	hud._on_furnace_inv_slot_pressed(0) # ore -> input
	hud._on_furnace_inv_slot_pressed(1) # coal -> fuel
	store.tick_furnaces(4.0)
	hud._process(0.05)
	var fuel_mid: float = hud.get_furnace_fuel_ratio_for_test()
	var prog_mid: float = hud.get_furnace_progress_ratio_for_test()
	var prog_txt: String = hud.get_furnace_progress_text_for_test()

	store.tick_furnaces(4.5)
	var out_flashed: bool = hud._is_btn_flashing(hud._furnace_output_btn)
	hud._process(0.05)
	hud._on_furnace_output_pressed()
	var ingots: int = inv.count_item(_Items.BATANGAN_TEMBAGA)

	hud.handle_escape_key()
	var closed_ok: bool = (not hud.is_furnace_open()) and (not hud.is_pause_open()) and (not p.ui_open)

	hud.queue_free(); p.queue_free(); inv.free(); store.free()
	if not opened_ok:
		return "open_furnace_panel state failed"
	if not clears_hotbar:
		return "Furnace panel overlaps hotbar at 1152x648"
	if fuel_mid < 0.85 or prog_mid < 0.45 or prog_mid > 0.55:
		return "Furnace bars mismatch mid-smelt (fuel=%.2f, prog=%.2f)" % [fuel_mid, prog_mid]
	if not prog_txt.contains("%") or not prog_txt.contains("s"):
		return "Furnace progress label must show %% and seconds, got '%s'" % prog_txt
	if not out_flashed:
		return "Furnace output slot must highlight-flash when smelt output is ready"
	if ingots != 1:
		return "Expected 1 Batangan Tembaga taken from furnace output, got %d" % ingots
	if not closed_ok:
		return "Esc must close Furnace without opening Pause"
	return "OK"


func test_five_slot_equipment_shovel_and_catalog_names() -> String:
	var inv = _Inventory.new()
	var sk = _Skills.new()
	var hud = _Hud.new()
	hud.inventory = inv
	hud.skill_system = sk
	add_child(inv); add_child(sk); add_child(hud)
	hud._ready()

	inv.add_item(_Items.SEKOP_BESI, 1, _Items.RARITY_LANGKA, _Items.PASSIVE_RINGAN_TANGAN)
	inv.equip_from_slot(0)
	hud._set_bag_open(true)
	hud.set_bag_tab(2)

	var has_shovel: bool = hud.has_equip_slot_for_test("shovel")
	var shovel_btn: Button = hud._equip_buttons.get("shovel", null)
	var shovel_icon_ok: bool = shovel_btn != null and shovel_btn.icon != null
	hud._on_equip_slot_hover("shovel")
	var eq_tip: String = hud.get_tooltip_text_for_test()
	var summary_txt: String = hud._equip_summary_label.text if hud._equip_summary_label != null else ""
	var bag_bottom_at_648: float = 324.0 + hud.get_bag_panel_offset_bottom_for_test()

	hud.open_forge_panel(Vector3i(1, 2, 3))
	var forge_status: String = hud.get_forge_status_text_for_test()
	var expected_cat_cnt: int = _Blocks.all_creative_items().size() + _Items.all_non_block_items().size()
	var actual_cat_cnt: int = hud.get_creative_catalog_count_for_test()

	hud.queue_free(); inv.free(); sk.free()
	if not has_shovel or not shovel_icon_ok:
		return "Equipment tab missing 5th slot 'shovel' or its icon"
	if eq_tip.contains("Klik di Tas untuk langsung pasang") or not eq_tip.contains("Sekop Besi"):
		return "Equipped shovel tooltip invalid: %s" % eq_tip
	if not summary_txt.contains("Gali"):
		return "Equipment summary missing shovel speed ('Gali'): %s" % summary_txt
	if bag_bottom_at_648 >= 556.0:
		return "5-slot Equipment pushed Bag panel into hotbar (bottom=%.1f)" % bag_bottom_at_648
	if not forge_status.contains(str(_Recipes.get_all_recipes().size())):
		return "Forge status must show dynamic recipe count (%d), got '%s'" % [_Recipes.get_all_recipes().size(), forge_status]
	if actual_cat_cnt != expected_cat_cnt:
		return "Creative catalog must merge non-block items (%d), got %d" % [expected_cat_cnt, actual_cat_cnt]
	return "OK"


func test_forge_queue_double_click_guard_and_close_mid_forge() -> String:
	var inv = _Inventory.new()
	var sk = _Skills.new()
	var hud = _Hud.new()
	hud.inventory = inv
	hud.skill_system = sk
	add_child(inv); add_child(sk); add_child(hud)
	hud._ready()

	var started: Array = []
	var completed: Array = []
	hud.forge_started.connect(func(wp: Vector3i, oid: int, r: int) -> void:
		started.append([wp, oid, r])
	)
	hud.forge_completed.connect(func(wp: Vector3i, oid: int, r: int, pv: int) -> void:
		completed.append([wp, oid, r, pv])
	)

	# Hand recipe remains instant
	inv.add_item(_Blocks.BAMBU, 2)
	hud._on_craft_recipe_pressed("tongkat_bambu")
	var hand_sticks: int = inv.count_item(_Items.TONGKAT)
	var hand_started_cnt: int = started.size()

	# Forge recipe uses 0.45s queue
	var fpos := Vector3i(4, 12, 6)
	inv.clear_all()
	inv.add_item(_Blocks.BATU, 6)
	inv.add_item(_Items.TONGKAT, 4)
	hud.open_forge_panel(fpos)
	hud._on_craft_recipe_pressed("beliung_batu")
	var after_start_batu: int = inv.count_item(_Blocks.BATU)
	var after_start_pick: int = inv.count_item(_Items.BELIUNG_BATU)
	var p0: float = hud.get_active_forge_progress_for_test()

	hud._process(0.20)
	var p_mid: float = hud.get_active_forge_progress_for_test()
	# Double-click while forging must be ignored even with spare ingredients
	hud._on_craft_recipe_pressed("beliung_batu")
	var after_dbl_batu: int = inv.count_item(_Blocks.BATU)

	# Close Menu E mid-forge; pause must freeze timer, resume must finish safely
	hud._set_bag_open(false)
	hud.set_pause_open(true)
	hud._process(0.50)
	var p_paused: float = hud.get_active_forge_progress_for_test()
	hud.set_pause_open(false)

	hud._process(0.30)
	var p_done: float = hud.get_active_forge_progress_for_test()
	var final_pick: int = inv.count_item(_Items.BELIUNG_BATU)
	var final_batu: int = inv.count_item(_Blocks.BATU)
	var card_vis: bool = hud.is_forge_result_card_visible_for_test()
	var card_txt: String = hud.get_forge_result_card_text_for_test()
	hud._process(2.5)
	var card_after: bool = hud.is_forge_result_card_visible_for_test()

	# Zero-loss guard: even if all 32 Tas slots fill up mid-forge, completed gear delivers once a slot frees
	inv.clear_all()
	inv.add_item(_Blocks.BATU, 3)
	inv.add_item(_Items.TONGKAT, 2)
	hud.open_forge_panel(fpos)
	hud._on_craft_recipe_pressed("beliung_batu")
	hud._set_bag_open(false)
	for s_i in range(32):
		inv.add_item(_Items.BELIUNG_BESI, 1)
	hud._process(0.50)
	var pick_while_full: int = inv.count_item(_Items.BELIUNG_BATU)
	inv.consume_slot(0, 1)
	var pick_after_free: int = inv.count_item(_Items.BELIUNG_BATU)

	hud.queue_free(); inv.free(); sk.free()
	if hand_sticks != 2 or hand_started_cnt != 0:
		return "Hand recipe must remain instant without forge_started (sticks=%d, started=%d)" % [hand_sticks, hand_started_cnt]
	if started.size() != 2 or started[0][0] != fpos or started[0][1] != _Items.BELIUNG_BATU:
		return "Expected 2 forge_started for beliung_batu at %s, got %s" % [str(fpos), str(started)]
	if after_start_batu != 3 or after_start_pick != 0 or p0 != 0.0:
		return "Forge start must consume once & hold output (batu=%d, pick=%d, p0=%.2f)" % [after_start_batu, after_start_pick, p0]
	if p_mid < 0.40 or p_mid > 0.50 or after_dbl_batu != 3:
		return "Forge mid-progress / double-click guard failed (p_mid=%.2f, batu=%d)" % [p_mid, after_dbl_batu]
	if p_paused < 0.40 or p_paused > 0.50:
		return "Forge progress must freeze while Pause menu is open, got %.2f" % p_paused
	if completed.size() != 2 or p_done != 0.0 or final_pick != 1 or final_batu != 3:
		return "Forge completion mismatch (completed=%d, p_done=%.2f, pick=%d, batu=%d)" % [completed.size(), p_done, final_pick, final_batu]
	if not card_vis or not card_txt.contains("Beliung Batu") or card_after:
		return "Hasil Tempa Card lifecycle failed (vis=%s, txt='%s', after=%s)" % [str(card_vis), card_txt, str(card_after)]
	if pick_while_full != 0 or pick_after_free != 1:
		return "Zero-loss mid-forge full-bag delivery failed (full=%d, after_free=%d)" % [pick_while_full, pick_after_free]
	return "OK"


func test_pause_save_mid_forge_commits_before_save_and_furnace_live_reuses_styles() -> String:
	var _Store := preload("res://scripts/world/station_store.gd")
	var inv = _Inventory.new()
	var sk = _Skills.new()
	var store = _Store.new()
	var hud = _Hud.new()
	hud.inventory = inv
	hud.skill_system = sk
	hud.station_store = store
	add_child(inv); add_child(sk); add_child(store); add_child(hud)
	hud._ready()

	# 1. Pause mid-forge and press "Simpan Dunia (Manual)": forged item MUST be in inventory BEFORE save_requested emits.
	inv.add_item(_Blocks.BATU, 3)
	inv.add_item(_Items.TONGKAT, 2)
	hud.open_forge_panel(Vector3i(4, 12, 6))
	hud._on_craft_recipe_pressed("beliung_batu")
	hud._process(0.20)
	hud.set_pause_open(true)

	var seen_in_save_cb := {"called": false, "picks": -1, "prog": -1.0}
	hud.save_requested.connect(func() -> void:
		seen_in_save_cb.called = true
		seen_in_save_cb.picks = inv.count_item(_Items.BELIUNG_BATU)
		seen_in_save_cb.prog = hud.get_active_forge_progress_for_test()
	)
	var save_btn: Button = null
	for ch in hud._pause_panel.find_children("*", "Button", true, false):
		if ch is Button and (ch as Button).text.contains("Simpan Dunia"):
			save_btn = ch as Button
			break
	if save_btn != null:
		save_btn.pressed.emit()
	hud.set_pause_open(false)

	# 2. Furnace live _process() must reuse cached rarity StyleBox (no per-frame StyleBoxFlat allocation).
	inv.clear_all()
	inv.add_item(_Items.BELIUNG_PUSAKA, 1, _Items.RARITY_PUSAKA, _Items.PASSIVE_BELIUNG_BARA)
	inv.add_item(_Blocks.BIJIH_TEMBAGA, 2)
	inv.add_item(_Blocks.BATU_BARA, 1)
	var fwpos := Vector3i(8, 10, 9)
	hud.open_furnace_panel(fwpos)
	hud._on_furnace_inv_slot_pressed(1)
	hud._on_furnace_inv_slot_pressed(2)
	var style_before: StyleBox = hud._furnace_inv_buttons[0].get_theme_stylebox("normal")
	store.tick_furnaces(4.0)
	hud._process(0.05)
	hud._process(0.05)
	var style_after: StyleBox = hud._furnace_inv_buttons[0].get_theme_stylebox("normal")
	var live_prog_mid: float = hud.get_furnace_progress_ratio_for_test()
	store.tick_furnaces(4.5)
	hud._process(0.05)
	var out_icon_ok: bool = hud._furnace_output_btn.icon != null

	hud.queue_free(); inv.free(); sk.free(); store.free()
	if save_btn == null or not bool(seen_in_save_cb.called):
		return "Pause save button not found or did not emit save_requested"
	if int(seen_in_save_cb.picks) != 1 or float(seen_in_save_cb.prog) != 0.0:
		return "Mid-forge save must commit output BEFORE save_requested (picks=%d, prog=%.2f)" % [int(seen_in_save_cb.picks), float(seen_in_save_cb.prog)]
	if style_before == null or style_before != style_after:
		return "Furnace _process() reallocated rarity StyleBoxFlat on inventory slot every frame"
	if live_prog_mid < 0.45 or live_prog_mid > 0.55 or not out_icon_ok:
		return "Furnace live UI update failed (prog=%.2f, out_icon=%s)" % [live_prog_mid, str(out_icon_ok)]
	return "OK"


func test_furnace_slot_click_withdraws_and_blocked_arrow_stays_idle() -> String:
	var _Store := preload("res://scripts/world/station_store.gd")
	var _UiTheme := preload("res://scripts/core/ui_theme.gd")
	var inv = _Inventory.new()
	var store = _Store.new()
	var hud = _Hud.new()
	hud.inventory = inv
	hud.station_store = store
	add_child(inv); add_child(store); add_child(hud)
	hud._ready()

	var wpos := Vector3i(6, 12, 8)
	hud.open_furnace_panel(wpos)

	# Empty clicks fall back to hint toasts.
	hud._furnace_input_btn.pressed.emit()
	var in_hint_ok: bool = not hud._toasts.is_empty() and str(hud._toasts.back().label.text).contains("bahan lebur")
	hud._furnace_fuel_btn.pressed.emit()
	var fuel_hint_ok: bool = not hud._toasts.is_empty() and str(hud._toasts.back().label.text).contains("bahan bakar")

	# Populate input & fuel, hover to open tooltip, then click to withdraw back to Tas.
	inv.add_item(_Blocks.BIJIH_TEMBAGA, 3)
	inv.add_item(_Blocks.BATU_BARA, 2)
	hud._on_furnace_inv_slot_pressed(0)
	hud._on_furnace_inv_slot_pressed(1)
	hud._on_furnace_slot_hover("input")
	var tip_before: String = hud.get_tooltip_text_for_test()
	hud._furnace_input_btn.pressed.emit()
	var tip_after: String = hud.get_tooltip_text_for_test()
	var ore_back: int = inv.count_item(_Blocks.BIJIH_TEMBAGA)
	var in_flash_ok: bool = hud._is_btn_flashing(hud._furnace_inv_buttons[0])
	hud._furnace_fuel_btn.pressed.emit()
	var coal_back: int = inv.count_item(_Blocks.BATU_BARA)
	var furnace_empty: bool = not store.is_furnace_nonempty(wpos)

	# Blocked furnace (fuel burning, clay input present, output=63 bricks so progress==0.0) must NOT animate arrow.
	store.from_dict({
		"chests": {},
		"furnaces": {
			"6,12,8": {
				"input_id": _Blocks.TANAH_LIAT,
				"input_cnt": 2,
				"fuel_id": 0,
				"fuel_cnt": 0,
				"output_id": _Blocks.BATA_TANAH_LIAT,
				"output_cnt": 63,
				"fuel_left": 20.0,
				"fuel_max": 60.0,
				"progress": 0.0,
				"smelt_time": 6.0,
			},
		},
	})
	hud._ui_anim_time = 0.0
	hud._process(0.35) # floor(0.35*4)=1 -> would show "→→" if animating
	var blocked_arrow_txt: String = hud._furnace_arrow_label.text
	var blocked_arrow_col: Color = hud._furnace_arrow_label.get_theme_color("font_color")

	hud.queue_free(); inv.free(); store.free()
	if not in_hint_ok or not fuel_hint_ok:
		return "Empty furnace input/fuel click must show existing hint toast"
	if tip_before.is_empty() or not tip_after.is_empty():
		return "Withdrawing furnace input must hide tooltip (before='%s', after='%s')" % [tip_before, tip_after]
	if ore_back != 3 or coal_back != 2 or not furnace_empty or not in_flash_ok:
		return "Furnace input/fuel click withdrawal failed (ore=%d, coal=%d, empty=%s, flash=%s)" % [ore_back, coal_back, str(furnace_empty), str(in_flash_ok)]
	if blocked_arrow_txt != "→" or not blocked_arrow_col.is_equal_approx(_UiTheme.COLOR_TEXT_MUTED):
		return "Blocked furnace at progress=0 must keep arrow idle, got '%s' col=%s" % [blocked_arrow_txt, str(blocked_arrow_col)]
	return "OK"


func test_implicit_bag_close_resets_forge_pos_and_nearest_forge_fallback() -> String:
	var _CM := preload("res://scripts/world/chunk_manager.gd")
	var _Inter := preload("res://scripts/player/voxel_interactor.gd")
	var _Store := preload("res://scripts/world/station_store.gd")
	var cm = _CM.new()
	cm.world_seed = 1337
	cm.render_distance = 3
	var p = _Player.new()
	var inv = _Inventory.new()
	var sk = _Skills.new()
	var store = _Store.new()
	var inter = _Inter.new()
	var hud = _Hud.new()
	inter.chunk_manager = cm
	inter.player_body = p
	inter.inventory = inv
	inter.station_store = store
	hud.chunk_manager = cm
	hud.player_body = p
	hud.interactor = inter
	hud.inventory = inv
	hud.skill_system = sk
	hud.station_store = store
	add_child(cm); add_child(p); add_child(inv); add_child(sk); add_child(store); add_child(inter); add_child(hud)
	cm.initialize_spawn()
	hud._ready()

	var forge_a := Vector3i(3, 40, 3)
	var forge_b := Vector3i(12, 40, 12)
	cm.set_block_world(forge_a, _Blocks.MEJA_TEMPA)
	cm.set_block_world(forge_b, _Blocks.MEJA_TEMPA)

	# 1. Implicit bag closes via open_chest_panel, open_furnace_panel, and set_pause_open(true) must reset _forge_world_pos & _swap_source.
	hud.open_forge_panel(forge_a)
	hud._swap_source = 2
	hud.open_chest_panel(Vector3i(4, 40, 3))
	var chest_reset_ok: bool = hud._forge_world_pos == Vector3i.ZERO and (not bool(hud.get("_has_forge_world_pos"))) and hud._swap_source == -1

	hud.open_forge_panel(forge_a)
	hud._swap_source = 4
	hud.open_furnace_panel(Vector3i(5, 40, 3))
	var furn_reset_ok: bool = hud._forge_world_pos == Vector3i.ZERO and (not bool(hud.get("_has_forge_world_pos"))) and hud._swap_source == -1

	hud.open_forge_panel(forge_a)
	hud._swap_source = 5
	hud.set_pause_open(true)
	var pause_reset_ok: bool = hud._forge_world_pos == Vector3i.ZERO and (not bool(hud.get("_has_forge_world_pos"))) and hud._swap_source == -1
	hud.set_pause_open(false)

	# 2. Player stands near Forge B without aiming at it and opens Menu E -> forge_started resolves Forge B, never Vector3i.ZERO or stale Forge A.
	p.position = Vector3(11.2, 40.0, 11.2)
	inter._current_hit = {"hit": false}
	var cm_near: Dictionary = cm.find_nearest_block_in_radius(p.position, _Blocks.MEJA_TEMPA, 4.0)
	var inter_near: Dictionary = inter.find_nearest_forge_pos()

	var started_positions: Array[Vector3i] = []
	hud.forge_started.connect(func(wp: Vector3i, _oid: int, _r: int) -> void:
		started_positions.append(wp)
	)
	inv.add_item(_Blocks.BATU, 3)
	inv.add_item(_Items.TONGKAT, 2)
	hud._set_bag_open(true)
	hud._on_craft_recipe_pressed("beliung_batu")
	hud._process(0.50)

	# 3. If no MEJA_TEMPA is in radius (even with forced forge panel), forge_started must NOT fire at Vector3i.ZERO.
	p.position = Vector3(24.0, 40.0, 24.0)
	inter._current_hit = {"hit": false}
	inv.clear_all()
	inv.add_item(_Blocks.BATU, 3)
	inv.add_item(_Items.TONGKAT, 2)
	hud.open_forge_panel()
	hud._on_craft_recipe_pressed("beliung_batu")
	hud._process(0.50)

	hud.queue_free(); inter.queue_free(); store.free(); sk.free(); inv.free(); p.queue_free(); cm.queue_free()
	if not chest_reset_ok or not furn_reset_ok or not pause_reset_ok:
		return "Implicit bag close did not reset forge pos / swap source (chest=%s, furn=%s, pause=%s)" % [str(chest_reset_ok), str(furn_reset_ok), str(pause_reset_ok)]
	if not bool(cm_near.get("found", false)) or cm_near.get("pos", Vector3i.ZERO) != forge_b:
		return "ChunkManager.find_nearest_block_in_radius mismatch: %s" % [cm_near]
	if not bool(inter_near.get("found", false)) or inter_near.get("pos", Vector3i.ZERO) != forge_b:
		return "VoxelInteractor.find_nearest_forge_pos mismatch: %s" % [inter_near]
	if started_positions.size() != 1 or started_positions[0] != forge_b:
		return "Expected forge_started once at %s (none when no forge nearby), got %s" % [str(forge_b), str(started_positions)]
	return "OK"


func test_qian_kun_unified_dock_menu_badge_and_rarity() -> String:
	var _Store := preload("res://scripts/world/station_store.gd")
	var p = _Player.new()
	var inv = _Inventory.new()
	var sk = _Skills.new()
	var store = _Store.new()
	var hud = _Hud.new()
	hud.player_body = p
	hud.inventory = inv
	hud.skill_system = sk
	hud.station_store = store
	add_child(p); add_child(inv); add_child(sk); add_child(store); add_child(hud)
	hud._ready()

	# 1. Verify dock mini menu buttons and bag medallion exist with FOCUS_NONE.
	var required_keys: Array[String] = ["tas", "craft", "skill", "pause"]
	for k in required_keys:
		if not hud._dock_menu_buttons.has(k) or hud._dock_menu_buttons[k] == null:
			hud.queue_free(); store.free(); sk.free(); inv.free(); p.queue_free()
			return "Missing dock menu button '%s'" % k
		if hud._dock_menu_buttons[k].focus_mode != Control.FOCUS_NONE:
			hud.queue_free(); store.free(); sk.free(); inv.free(); p.queue_free()
			return "Dock menu button '%s' must use FOCUS_NONE" % k
	if hud._dock_bag_medallion == null or hud._dock_bag_medallion.focus_mode != Control.FOCUS_NONE:
		hud.queue_free(); store.free(); sk.free(); inv.free(); p.queue_free()
		return "Missing _dock_bag_medallion or focus_mode != FOCUS_NONE"

	# 2. Verify dock geometry matches Qian Kun Nusantara spec (690px wide, flush stats strip).
	var dock_top: float = hud.get_hotbar_dock_offset_top_for_test()
	var dock_geom_ok: bool = (
		is_equal_approx(hud._hotbar_dock.offset_left, -345.0)
		and is_equal_approx(hud._hotbar_dock.offset_right, 345.0)
		and is_equal_approx(dock_top, -72.0)
		and is_equal_approx(hud._hotbar_dock.offset_bottom, -10.0)
		and is_equal_approx(hud._stats_panel.offset_left, -345.0)
		and is_equal_approx(hud._stats_panel.offset_right, 345.0)
		and is_equal_approx(hud._stats_panel.offset_top, -96.0)
		and is_equal_approx(hud._stats_panel.offset_bottom, -72.0)
		and hud._stats_panel.get_combined_minimum_size().x <= 690.0
		and hud._hotbar_dock.get_combined_minimum_size().x <= 690.0
		and is_equal_approx(hud._active_block_label.offset_top, -126.0)
		and is_equal_approx(hud._active_block_label.offset_bottom, -102.0)
		and is_equal_approx(hud._toast_box.offset_bottom, -104.0)
	)

	# 3. Clicking mini buttons opens matching tabs and respects Pause & Peti modal safety.
	hud.trigger_dock_button_for_test("craft")
	var craft_ok: bool = hud.is_bag_open() and hud.get_bag_tab() == 1
	hud.trigger_dock_button_for_test("pause")
	var pause_ok: bool = hud.is_pause_open() and (not hud.is_bag_open())
	hud.trigger_dock_button_for_test("tas")
	var blocked_tas_ok: bool = hud.is_pause_open() and (not hud.is_bag_open())
	hud.trigger_dock_button_for_test("craft")
	var blocked_craft_ok: bool = hud.is_pause_open() and (not hud.is_bag_open())
	hud.trigger_dock_button_for_test("skill")
	var blocked_skill_ok: bool = hud.is_pause_open() and (not hud.is_bag_open())
	hud.trigger_dock_button_for_test("medallion")
	var blocked_med_ok: bool = hud.is_pause_open() and (not hud.is_bag_open())
	hud.trigger_dock_button_for_test("pause")
	var unpause_ok: bool = not hud.is_pause_open()

	hud.open_chest_panel(Vector3i(2, 10, 2))
	hud.trigger_dock_button_for_test("tas")
	var chest_to_tas_ok: bool = (not hud.is_chest_open()) and hud.is_bag_open() and hud.get_bag_tab() == 0
	hud.trigger_dock_button_for_test("medallion")
	var med_close_ok: bool = not hud.is_bag_open()
	hud.trigger_dock_button_for_test("medallion")
	var med_open_ok: bool = hud.is_bag_open()

	# 4. Badge tracks occupied slot count ("2/32") and inactive RARITY_PUSAKA slot uses _style_slot_pusaka.
	inv.add_item(_Blocks.BATU, 8)
	inv.add_item(_Items.BELIUNG_PUSAKA, 1, _Items.RARITY_PUSAKA, _Items.PASSIVE_BELIUNG_BARA)
	var badge_txt: String = hud.get_dock_bag_badge_text_for_test()
	var slot0_style: StyleBox = hud._slot_panels[0].get_theme_stylebox("panel")
	var slot1_style: StyleBox = hud._slot_panels[1].get_theme_stylebox("panel")

	hud.queue_free(); store.free(); sk.free(); inv.free(); p.queue_free()
	if not dock_geom_ok:
		return "Qian Kun dock geometry mismatch or overflowed 690px"
	if not craft_ok or not pause_ok or not unpause_ok:
		return "Dock buttons failed (craft=%s, pause=%s, unpause=%s)" % [str(craft_ok), str(pause_ok), str(unpause_ok)]
	if not blocked_tas_ok or not blocked_craft_ok or not blocked_skill_ok or not blocked_med_ok:
		return "Dock buttons bypassed Pause modal (tas=%s, craft=%s, skill=%s, med=%s)" % [str(blocked_tas_ok), str(blocked_craft_ok), str(blocked_skill_ok), str(blocked_med_ok)]
	if not chest_to_tas_ok or not med_close_ok or not med_open_ok:
		return "Dock chest/medallion toggle failed (chest_to_tas=%s, close=%s, open=%s)" % [str(chest_to_tas_ok), str(med_close_ok), str(med_open_ok)]
	if badge_txt != "2/32":
		return "Expected dock bag badge '2/32', got '%s'" % badge_txt
	if slot0_style != hud._style_slot_active:
		return "Expected active hotbar slot 0 to keep _style_slot_active"
	if slot1_style != hud._style_slot_pusaka:
		return "Expected inactive RARITY_PUSAKA hotbar slot 1 to use _style_slot_pusaka"
	return "OK"


func test_tatsu_three_column_menu_radial_equip_stats_and_sort() -> String:
	var _Surv := preload("res://scripts/survival/survival_stats.gd")
	var inv = _Inventory.new()
	var sk = _Skills.new()
	var surv = _Surv.new()
	var hud = _Hud.new()
	hud.inventory = inv
	hud.skill_system = sk
	hud.survival_stats = surv
	add_child(inv); add_child(sk); add_child(surv); add_child(hud)
	hud._ready()

	# 1. Bounds: 960px wide, bottom strictly clears Qian Kun dock top (552px).
	var panel_w: float = hud.get_bag_panel_width_for_test()
	var bag_bottom_648: float = 324.0 + hud.get_bag_panel_offset_bottom_for_test()

	# 2. Equip BELIUNG_PUSAKA with PASSIVE_BELIUNG_BARA; verify radial slots & passive socket stay visible across tabs 0, 1, 2.
	inv.add_item(_Items.BELIUNG_PUSAKA, 1, _Items.RARITY_PUSAKA, _Items.PASSIVE_BELIUNG_BARA)
	inv.equip_from_slot(0)
	hud._set_bag_open(true)
	var eq_keys: Array[String] = ["head", "pickaxe", "axe", "shovel", "body"]
	var equip_visible_all_tabs: bool = true
	var tab1_gold_ok: bool = false
	for t in range(3):
		hud.set_bag_tab(t)
		for k in eq_keys:
			var eb: Button = hud._equip_buttons.get(k, null)
			if eb == null or eb.focus_mode != Control.FOCUS_NONE:
				equip_visible_all_tabs = false
				continue
			# SceneTree._initialize() runs before root enters tree, so check ancestor visibility chain to _bag_panel.
			var cur: Node = eb
			var reached_bag: bool = false
			while cur != null:
				if cur is CanvasItem and not (cur as CanvasItem).visible:
					equip_visible_all_tabs = false
					break
				if hud._tab_contents.has(cur):
					equip_visible_all_tabs = false
					break
				if cur == hud._bag_panel:
					reached_bag = true
					break
				cur = cur.get_parent()
			if not reached_bag:
				equip_visible_all_tabs = false
		if t == 1:
			var t1_col: Color = hud._tab_buttons[1].get_theme_color("font_disabled_color")
			tab1_gold_ok = t1_col.r > 0.90 and t1_col.g > 0.85

	var passive_cnt: int = hud.get_passive_socket_count_for_test()

	# 3. Craft rows & buttons fit strictly inside Tab 1 right column (~496px).
	hud.set_bag_tab(1)
	var craft_inside_ok: bool = hud.are_craft_buttons_inside_panel_for_test()

	# 4. Sort button merges & sorts storage 8..31 while preserving hotbar 0..7 intact.
	hud.set_bag_tab(0)
	inv.clear_all()
	inv._slots[0] = {"block_id": _Blocks.BATU, "count": 4, "rarity": 0, "passive_id": 0}
	inv._slots[3] = {"block_id": _Blocks.PASIR, "count": 2, "rarity": 0, "passive_id": 0}
	inv._slots[10] = {"block_id": _Blocks.BATU, "count": 5, "rarity": 0, "passive_id": 0}
	inv._slots[14] = {"block_id": _Blocks.KAYU_TROPIS, "count": 2, "rarity": 0, "passive_id": 0}
	inv._slots[20] = {"block_id": _Blocks.BATU, "count": 3, "rarity": 0, "passive_id": 0}
	var hb0_before: int = int(inv.get_slot(0).block_id)
	var hb3_before: int = int(inv.get_slot(3).block_id)
	var hb_seeded: bool = hb0_before == _Blocks.BATU and hb3_before == _Blocks.PASIR
	hud._swap_source = 10
	hud.trigger_sort_button_for_test()
	hud._process(0.25)
	var swap_cleared: bool = hud._swap_source == -1
	var sort_style_restored: bool = hud._sort_btn != null and hud._sort_btn.get_theme_stylebox("normal") == hud._style_btn_accent
	var hb0_after: Dictionary = inv.get_slot(0)
	var hb3_after: Dictionary = inv.get_slot(3)
	var hb_preserved: bool = (
		hb_seeded
		and int(hb0_after.block_id) == _Blocks.BATU and int(hb0_after.count) == 4
		and int(hb3_after.block_id) == _Blocks.PASIR and int(hb3_after.count) == 2
	)
	var merged_batu: int = 0
	var slot8_filled: bool = int(inv.get_slot(8).block_id) != _Blocks.UDARA
	var slot20_cleared: bool = int(inv.get_slot(20).block_id) == _Blocks.UDARA
	for si in range(8, 32):
		var s: Dictionary = inv.get_slot(si)
		if int(s.block_id) == _Blocks.BATU:
			merged_batu += int(s.count)

	# 5. Live STATS column updates when survival_stats changes.
	surv.hp = 64.0
	surv.stats_changed.emit()
	var hp_lbl: Label = hud._menu_stat_labels.get("hp", null)
	var hp_txt: String = hp_lbl.text if hp_lbl != null else ""

	hud.queue_free(); surv.free(); sk.free(); inv.free()
	if not is_equal_approx(panel_w, 960.0):
		return "Expected _bag_panel width 960.0, got %.1f" % panel_w
	if bag_bottom_648 >= 552.0:
		return "Expected _bag_panel bottom at 648p < 552.0, got %.1f" % bag_bottom_648
	if not equip_visible_all_tabs:
		return "All 5 radial _equip_buttons must stay visible (FOCUS_NONE) on tabs 0, 1, and 2"
	if passive_cnt < 1:
		return "Expected >= 1 populated passive socket for PASSIVE_BELIUNG_BARA, got %d" % passive_cnt
	if not tab1_gold_ok:
		return "Vertical tab 1 must keep bright gold active font_disabled_color"
	if not craft_inside_ok:
		return "Tab 1 recipe rows/buttons overflow the right column width"
	if not hb_preserved or not slot8_filled or not slot20_cleared or merged_batu != 8 or not sort_style_restored or not swap_cleared:
		return "Sort button failed (hb=%s, s8=%s, s20_clear=%s, merged_batu=%d, style_ok=%s, swap_clr=%s)" % [str(hb_preserved), str(slot8_filled), str(slot20_cleared), merged_batu, str(sort_style_restored), str(swap_cleared)]
	if not hp_txt.contains("64"):
		return "Expected _menu_stat_labels['hp'] to show '64', got '%s'" % hp_txt
	return "OK"


func _panel_has_header_bar_for_test(panel: Control, header_tex: Texture2D) -> bool:
	if panel == null or header_tex == null:
		return false
	for ch in panel.find_children("*", "PanelContainer", true, false):
		var pc := ch as PanelContainer
		var sb: StyleBox = pc.get_theme_stylebox("panel")
		if sb is StyleBoxTexture and (sb as StyleBoxTexture).texture == header_tex:
			var has_close: bool = false
			var has_icon: bool = false
			var label_count: int = 0
			for sub in pc.find_children("*", "", true, false):
				if sub is Button and (sub as Button).text == "X" and (sub as Button).focus_mode == Control.FOCUS_NONE:
					has_close = true
				elif sub is TextureRect and (sub as TextureRect).texture != null:
					has_icon = true
				elif sub is Label and not (sub as Label).text.is_empty():
					label_count += 1
			if has_close and has_icon and label_count >= 2:
				return true
	return false


func _is_crisp_zero_radius_flat(sb: StyleBox) -> bool:
	if not (sb is StyleBoxFlat):
		return false
	var fl := sb as StyleBoxFlat
	return (
		fl.corner_radius_top_left == 0
		and fl.corner_radius_top_right == 0
		and fl.corner_radius_bottom_left == 0
		and fl.corner_radius_bottom_right == 0
	)


func test_unified_jati_rimba_headers_bounds_cards_and_pills() -> String:
	var _UiTheme := preload("res://scripts/core/ui_theme.gd")
	var hud = _Hud.new()
	add_child(hud)
	hud._ready()

	var header_tex: Texture2D = _UiTheme.get_texture("header_bar")
	var pill_tex: Texture2D = _UiTheme.get_texture("pill_dark")

	var chest_hdr: bool = _panel_has_header_bar_for_test(hud._chest_panel, header_tex)
	var furnace_hdr: bool = _panel_has_header_bar_for_test(hud._furnace_panel, header_tex)
	var pause_hdr: bool = _panel_has_header_bar_for_test(hud._pause_panel, header_tex)
	var legacy_header_removed: bool = not hud.has_method("_build_panel_header")

	# Bounds at 1152x648 (center_y = 324.0, dock starts at 552.0) + minimum-height fit check.
	var chest_top: float = 324.0 + hud._chest_panel.offset_top
	var chest_bot: float = 324.0 + hud._chest_panel.offset_bottom
	var chest_min_h: float = hud._chest_panel.get_combined_minimum_size().y
	var chest_box_h: float = hud._chest_panel.offset_bottom - hud._chest_panel.offset_top
	var furnace_top: float = 324.0 + hud._furnace_panel.offset_top
	var furnace_bot: float = 324.0 + hud._furnace_panel.offset_bottom
	var furnace_min_h: float = hud._furnace_panel.get_combined_minimum_size().y
	var furnace_box_h: float = hud._furnace_panel.offset_bottom - hud._furnace_panel.offset_top
	var pause_top: float = 324.0 + hud._pause_panel.offset_top
	var pause_bot: float = 324.0 + hud._pause_panel.offset_bottom
	var pause_min_h: float = hud._pause_panel.get_combined_minimum_size().y
	var pause_box_h: float = hud._pause_panel.offset_bottom - hud._pause_panel.offset_top
	var pause_centered: bool = is_equal_approx(hud._pause_panel.offset_top, -hud._pause_panel.offset_bottom)

	var pause_has_save: bool = false
	for ch in hud._pause_panel.find_children("*", "Button", true, false):
		if ch is Button and (ch as Button).text.contains("Simpan Dunia"):
			pause_has_save = true
			break

	# Hasil Tempa Card, Tooltip, Creative Badge & Warning Banner: crisp 0px Jati-Rimba StyleBoxFlat.
	var card_sb: StyleBox = hud._forge_result_card.get_theme_stylebox("panel")
	var card_ok: bool = (
		_is_crisp_zero_radius_flat(card_sb)
		and (card_sb as StyleBoxFlat).bg_color.is_equal_approx(_UiTheme.COLOR_CHARCOAL)
		and (card_sb as StyleBoxFlat).border_color.is_equal_approx(_UiTheme.COLOR_KUNINGAN)
	)
	var tip_sb: StyleBox = hud._tooltip_panel.get_theme_stylebox("panel")
	var tip_ok: bool = (
		_is_crisp_zero_radius_flat(tip_sb)
		and (tip_sb as StyleBoxFlat).bg_color.is_equal_approx(_UiTheme.COLOR_CHARCOAL)
		and (tip_sb as StyleBoxFlat).border_color.is_equal_approx(_UiTheme.COLOR_KUNINGAN)
	)
	var creative_sb: StyleBox = hud._creative_badge.get_theme_stylebox("panel")
	var creative_ok: bool = (
		_is_crisp_zero_radius_flat(creative_sb)
		and (creative_sb as StyleBoxFlat).bg_color.is_equal_approx(_UiTheme.COLOR_RIMBA)
		and (creative_sb as StyleBoxFlat).border_color.is_equal_approx(_UiTheme.COLOR_KUNINGAN)
	)
	var warn_sb: StyleBox = hud._warning_banner.get_theme_stylebox("panel")
	var warn_ok: bool = (
		_is_crisp_zero_radius_flat(warn_sb)
		and (warn_sb as StyleBoxFlat).border_color.is_equal_approx(_UiTheme.COLOR_KUNINGAN)
	)

	# Clock pill, hint bar & toast pill: crisp Jati-Rimba pill_dark 9-slice with NEAREST filtering.
	var clock_sb: StyleBox = hud._clock_panel.get_theme_stylebox("panel")
	var clock_ok: bool = (
		clock_sb is StyleBoxTexture
		and (clock_sb as StyleBoxTexture).texture == pill_tex
		and hud._clock_panel.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
	)
	var hint_sb: StyleBox = hud._hint_label.get_theme_stylebox("normal")
	var hint_ok: bool = (
		hint_sb is StyleBoxTexture
		and (hint_sb as StyleBoxTexture).texture == pill_tex
		and hud._hint_label.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
	)
	hud.show_toast_message("Uji tema Jati-Rimba")
	var toast_ok: bool = false
	if hud._toast_box.get_child_count() > 0:
		var tpill := hud._toast_box.get_child(hud._toast_box.get_child_count() - 1) as PanelContainer
		if tpill != null:
			var tsb: StyleBox = tpill.get_theme_stylebox("panel")
			toast_ok = (
				tsb is StyleBoxTexture
				and (tsb as StyleBoxTexture).texture == pill_tex
				and tpill.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
			)

	hud.queue_free()
	if not chest_hdr or not furnace_hdr or not pause_hdr:
		return "Missing header_bar StyleBoxTexture/icon/subtitle/X on panels (chest=%s, furnace=%s, pause=%s)" % [str(chest_hdr), str(furnace_hdr), str(pause_hdr)]
	if not legacy_header_removed:
		return "Legacy _build_panel_header() must be removed after migrating panels to _build_header_bar()"
	if chest_top < 40.0 or chest_bot > 524.0 or chest_bot >= 552.0 or chest_min_h > chest_box_h:
		return "Chest panel bounds/fit failed (top=%.1f, bot=%.1f, min_h=%.1f, box_h=%.1f)" % [chest_top, chest_bot, chest_min_h, chest_box_h]
	if furnace_top < 40.0 or furnace_bot > 524.0 or furnace_bot >= 552.0 or furnace_min_h > furnace_box_h:
		return "Furnace panel bounds/fit failed (top=%.1f, bot=%.1f, min_h=%.1f, box_h=%.1f)" % [furnace_top, furnace_bot, furnace_min_h, furnace_box_h]
	if not pause_centered or pause_top < 40.0 or pause_bot > 524.0 or pause_bot >= 552.0 or pause_min_h > pause_box_h:
		return "Pause panel bounds/fit failed (top=%.1f, bot=%.1f, centered=%s, min_h=%.1f, box_h=%.1f)" % [pause_top, pause_bot, str(pause_centered), pause_min_h, pause_box_h]
	if not pause_has_save:
		return "Pause panel missing 'Simpan Dunia' button"
	if not card_ok:
		return "Hasil Tempa Card must use crisp 0px Jati-Rimba charcoal/kuningan StyleBoxFlat"
	if not tip_ok:
		return "Tooltip must use crisp 0px Jati-Rimba charcoal/kuningan StyleBoxFlat"
	if not creative_ok:
		return "Creative badge must use crisp 0px Jati-Rimba rimba/kuningan StyleBoxFlat"
	if not warn_ok:
		return "Warning banner must use crisp 0px Jati-Rimba StyleBoxFlat with kuningan border"
	if not clock_ok or not hint_ok or not toast_ok:
		return "HUD pills must use Jati-Rimba pill_dark StyleBoxTexture with NEAREST (clock=%s, hint=%s, toast=%s)" % [str(clock_ok), str(hint_ok), str(toast_ok)]
	return "OK"


func test_interactive_process_pops_medallion_sort_and_furnace_chevrons() -> String:
	var _Store := preload("res://scripts/world/station_store.gd")
	var inv = _Inventory.new()
	var store = _Store.new()
	var hud = _Hud.new()
	hud.inventory = inv
	hud.station_store = store

	# Safe off-tree check before add_child.
	hud._ready()
	if not hud.has_method("pulse_dock_medallion"):
		hud.free(); inv.free(); store.free()
		return "HudController must expose pulse_dock_medallion()"
	hud.pulse_dock_medallion()
	var off_tree_scale_ok: bool = hud._dock_bag_medallion != null and hud._dock_bag_medallion.scale.is_equal_approx(Vector2.ONE)

	add_child(inv); add_child(store); add_child(hud)

	# 1. Rapid pulse_dock_medallion() creates a single tracked pop that peaks > 1.05 and settles to 1.0.
	hud.pulse_dock_medallion()
	hud.pulse_dock_medallion()
	var med_id: int = hud._dock_bag_medallion.get_instance_id()
	var med_tween_ok: bool = hud._control_pop_tweens.has(med_id)
	hud._process(0.08)
	var med_peak_ok: bool = hud._dock_bag_medallion.scale.x > 1.05
	hud._process(0.12)
	var med_settle_ok: bool = hud._dock_bag_medallion.scale.is_equal_approx(Vector2.ONE) and not hud._control_pop_tweens.has(med_id)

	# 2. Active hotbar slot pops on slot switch.
	hud._on_slot_changed(2, _Blocks.BATU)
	var hb_pop_ok: bool = hud._control_pop_tweens.has(hud._slot_panels[2].get_instance_id())

	# 3. Sort cascade pops non-empty storage slots without shifting layout bounds.
	hud._set_bag_open(true)
	inv.clear_all()
	inv._slots[12] = {"block_id": _Blocks.BATU, "count": 4, "rarity": 0, "passive_id": 0}
	inv._slots[18] = {"block_id": _Blocks.KAYU_TROPIS, "count": 2, "rarity": 0, "passive_id": 0}
	hud.trigger_sort_button_for_test()
	var sort_pop_ok: bool = hud._control_pop_tweens.has(hud._bag_buttons[8].get_instance_id())
	var bag_bottom_648: float = 324.0 + hud.get_bag_panel_offset_bottom_for_test()

	# 4. Equip pops radial equip socket and populated passive socket.
	inv._slots[15] = {"block_id": _Items.BELIUNG_PUSAKA, "count": 1, "rarity": _Items.RARITY_PUSAKA, "passive_id": _Items.PASSIVE_BELIUNG_BARA}
	hud._on_bag_slot_pressed(15)
	var equip_pop_ok: bool = hud._control_pop_tweens.has((hud._equip_buttons["pickaxe"] as Control).get_instance_id())
	var passive_pop_ok: bool = hud._control_pop_tweens.has(hud._passive_socket_buttons[0].get_instance_id())

	# 5. Active smelting furnace animates chevron arrow through › / ›› / ›››.
	var fpos := Vector3i(5, 10, 5)
	store.from_dict({
		"chests": {},
		"furnaces": {
			"5,10,5": {
				"input_id": _Blocks.BIJIH_TEMBAGA,
				"input_cnt": 2,
				"fuel_id": _Blocks.BATU_BARA,
				"fuel_cnt": 1,
				"output_id": 0,
				"output_cnt": 0,
				"fuel_left": 20.0,
				"fuel_max": 60.0,
				"progress": 1.2,
				"smelt_time": 6.0,
			},
		},
	})
	hud.open_furnace_panel(fpos)
	hud._ui_anim_time = 0.0
	hud._update_furnace_live_ui(false)
	var chev_0: String = hud._furnace_arrow_label.text
	hud._ui_anim_time = 0.30
	hud._update_furnace_live_ui(false)
	var chev_1: String = hud._furnace_arrow_label.text
	hud._ui_anim_time = 0.55
	hud._update_furnace_live_ui(false)
	var chev_2: String = hud._furnace_arrow_label.text

	hud.queue_free(); store.queue_free(); inv.queue_free()
	if not off_tree_scale_ok:
		return "pulse_dock_medallion() off-tree must safely keep scale=ONE"
	if not med_tween_ok or not med_peak_ok or not med_settle_ok:
		return "pulse_dock_medallion() pop curve failed (reg=%s, peak=%s, settle=%s)" % [str(med_tween_ok), str(med_peak_ok), str(med_settle_ok)]
	if not hb_pop_ok:
		return "_on_slot_changed() must pop active hotbar slot panel"
	if not sort_pop_ok or bag_bottom_648 >= 552.0:
		return "Sort cascade pop failed or broke layout (sort_pop=%s, bottom=%.1f)" % [str(sort_pop_ok), bag_bottom_648]
	if not equip_pop_ok or not passive_pop_ok:
		return "Equipping passive gear must pop radial equip socket and passive socket (eq=%s, pas=%s)" % [str(equip_pop_ok), str(passive_pop_ok)]
	if chev_0 != "›" or chev_1 != "››" or chev_2 != "›››":
		return "Active smelting arrow must animate › / ›› / ›››, got ['%s', '%s', '%s']" % [chev_0, chev_1, chev_2]
	return "OK"


func test_drag_move_merge_equip_and_drop_via_drag_or_button() -> String:
	var _Store := preload("res://scripts/world/station_store.gd")
	var inv = _Inventory.new()
	var store = _Store.new()
	var hud = _Hud.new()
	hud.inventory = inv
	hud.station_store = store
	add_child(inv); add_child(store); add_child(hud)
	hud._ready()

	var drops: Array = []
	hud.item_drop_requested.connect(func(id: int, cnt: int, rar: int, pas: int) -> void:
		drops.append([id, cnt, rar, pas])
	)

	hud._set_bag_open(true)
	inv._slots[0] = {"block_id": _Blocks.BATU, "count": 40, "rarity": 0, "passive_id": 0}
	inv._slots[8] = {"block_id": _Blocks.BATU, "count": 30, "rarity": 0, "passive_id": 0}
	inv._slots[9] = {"block_id": _Items.BELIUNG_BESI, "count": 1, "rarity": _Items.RARITY_LANGKA, "passive_id": _Items.PASSIVE_RINGAN_TANGAN}

	# 1. Drag bag slot 8 onto hotbar slot 0 -> merges 40+30 -> 64 + 6.
	var ok_merge: bool = hud.simulate_drag_drop_for_test({"kind": "inv", "slot": 8}, "inv", 0)
	var s0_cnt: int = int(inv.get_slot(0).count)
	var s8_cnt: int = int(inv.get_slot(8).count)

	# 2. Drag gear from slot 9 onto radial equip socket "pickaxe" -> equips it.
	var ok_eq: bool = hud.simulate_drag_drop_for_test({"kind": "inv", "slot": 9}, "equip", "pickaxe")
	var eq_id: int = int(inv.get_equipment("pickaxe").block_id)

	# 3. Drag equipped pickaxe onto empty bag slot 10 -> unequips into slot 10.
	var ok_uneq: bool = hud.simulate_drag_drop_for_test({"kind": "equip", "key": "pickaxe"}, "inv", 10)
	var s10_id: int = int(inv.get_slot(10).block_id)

	# 4. Drag slot 8 onto drop_zone button -> emits item_drop_requested and empties slot 8.
	var ok_drag_drop: bool = hud.simulate_drag_drop_for_test({"kind": "inv", "slot": 8}, "drop_zone")
	var s8_after_drop: int = int(inv.get_slot(8).block_id)

	# 5. Drag slot 10 onto backdrop (outside panel) -> emits item_drop_requested with gear metadata.
	var ok_backdrop_drop: bool = hud.simulate_drag_drop_for_test({"kind": "inv", "slot": 10}, "backdrop")
	var s10_after_drop: int = int(inv.get_slot(10).block_id)

	# 6. Drop via BUANG button (drops selected hotbar slot 0).
	hud._selected_hotbar = 0
	var ok_btn_drop: bool = hud.drop_slot_via_button_for_test(-1, true)
	var s0_after_btn: int = int(inv.get_slot(0).block_id)

	# 7. Drag between Tas & Peti Kayu + rearrange inside Peti.
	var cpos := Vector3i(3, 10, 3)
	inv.add_item(_Blocks.PASIR, 5)
	hud.open_chest_panel(cpos)
	var ok_to_chest: bool = hud.simulate_drag_drop_for_test({"kind": "inv", "slot": 0}, "chest", 0)
	var ok_chest_swap: bool = hud.simulate_drag_drop_for_test({"kind": "chest", "slot": 0}, "chest", 5)
	var chest_s5: int = int(store.get_chest_slots(cpos)[5].count)
	var ok_chest_drop: bool = hud.simulate_drag_drop_for_test({"kind": "chest", "slot": 5}, "backdrop")
	var chest_empty_after: bool = not store.is_chest_nonempty(cpos)

	var bag_bottom_648: float = 324.0 + hud.get_bag_panel_offset_bottom_for_test()
	hud.queue_free(); store.queue_free(); inv.free()

	if not ok_merge or s0_cnt != 64 or s8_cnt != 6:
		return "Drag merge failed (ok=%s, s0=%d, s8=%d)" % [str(ok_merge), s0_cnt, s8_cnt]
	if not ok_eq or eq_id != _Items.BELIUNG_BESI:
		return "Drag equip failed (ok=%s, eq_id=%d)" % [str(ok_eq), eq_id]
	if not ok_uneq or s10_id != _Items.BELIUNG_BESI:
		return "Drag unequip into slot 10 failed (ok=%s, s10_id=%d)" % [str(ok_uneq), s10_id]
	if not ok_drag_drop or s8_after_drop != 0:
		return "Drag to drop_zone failed (ok=%s, s8=%d)" % [str(ok_drag_drop), s8_after_drop]
	if not ok_backdrop_drop or s10_after_drop != 0:
		return "Drag to backdrop failed (ok=%s, s10=%d)" % [str(ok_backdrop_drop), s10_after_drop]
	if not ok_btn_drop or s0_after_btn != 0:
		return "Drop via BUANG button failed (ok=%s, s0=%d)" % [str(ok_btn_drop), s0_after_btn]
	if not ok_to_chest or not ok_chest_swap or chest_s5 != 5 or not ok_chest_drop or not chest_empty_after:
		return "Chest drag/swap/drop failed (to=%s swap=%s s5=%d drop=%s empty=%s)" % [
			str(ok_to_chest), str(ok_chest_swap), chest_s5, str(ok_chest_drop), str(chest_empty_after),
		]
	if drops.size() != 4 or drops[0] != [_Blocks.BATU, 6, 0, 0] or drops[1] != [_Items.BELIUNG_BESI, 1, _Items.RARITY_LANGKA, _Items.PASSIVE_RINGAN_TANGAN] or drops[2] != [_Blocks.BATU, 64, 0, 0] or drops[3] != [_Blocks.PASIR, 5, 0, 0]:
		return "Unexpected item_drop_requested payloads: %s" % str(drops)
	if bag_bottom_648 >= 552.0:
		return "Adding BUANG button pushed Menu E into dock (bottom=%.1f)" % bag_bottom_648
	return "OK"


func test_death_overlay_modal_and_contextual_oxygen_bar() -> String:
	var _Survival := preload("res://scripts/survival/survival_stats.gd")
	var inv = _Inventory.new()
	var stats = _Survival.new()
	var player = _Player.new()
	player.death_screen_enabled = true
	player.inventory = inv
	player.survival_stats = stats
	var hud = _Hud.new()
	hud.inventory = inv
	hud.survival_stats = stats
	hud.player_body = player
	add_child(inv); add_child(stats); add_child(player); add_child(hud)
	player._ready()
	hud._ready()

	var respawn_calls: Array[bool] = []
	hud.respawn_confirmed.connect(func(drop_inv: bool) -> void:
		respawn_calls.append(drop_inv)
	)

	# 1. Contextual Oxygen Bar hidden at 100%, visible at 50%, hidden in creative.
	stats.oxygen = 100.0
	stats.stats_changed.emit()
	var oxy_hidden_full: bool = hud._oxygen_panel != null and not hud._oxygen_panel.visible

	stats.oxygen = 50.0
	stats.stats_changed.emit()
	var oxy_vis_half: bool = hud._oxygen_panel != null and hud._oxygen_panel.visible
	var oxy_val_half: float = hud._oxygen_bar.value if hud._oxygen_bar != null else -1.0

	var oxy_clears_stats: bool = hud._oxygen_panel != null and hud._oxygen_panel.offset_bottom <= hud._stats_panel.offset_top
	var stats_clears_dock: bool = hud._stats_panel.offset_bottom <= hud._hotbar_dock.offset_top
	var hint_ok: bool = hud._hint_label.offset_top >= 44.0
	var warn_ok: bool = hud._warning_banner.offset_top >= hud._hint_label.offset_top + 22.0
	var bag_cnt_ok: bool = hud._bag_buttons.size() == 32

	stats.set_creative_mode(true)
	var oxy_hidden_creative: bool = hud._oxygen_panel != null and not hud._oxygen_panel.visible
	stats.set_creative_mode(false)

	# 2. Death Overlay Modal: opens cleanly above dock, default "Simpan Tas" -> drop_inventory=false.
	hud.show_death_screen("Terjatuh dari ketinggian")
	var open_1: bool = hud.is_death_screen_open()
	var death_bottom_648: float = 324.0 + hud._death_panel.offset_bottom if hud._death_panel != null else 999.0
	var cause_shown: bool = hud._death_cause_label != null and hud._death_cause_label.text.contains("Terjatuh dari ketinggian")
	var default_keep: bool = hud._death_keep_bag_check != null and hud._death_keep_bag_check.button_pressed
	if hud._death_respawn_btn != null:
		hud._death_respawn_btn.pressed.emit()
	var closed_after_click_1: bool = not hud.is_death_screen_open()

	# 3. Unchecking "Simpan Tas" emits respawn_confirmed(true) and closes modal.
	hud.show_death_screen("Tenggelam di dalam air")
	if hud._death_keep_bag_check != null:
		hud._death_keep_bag_check.button_pressed = false
	if hud._death_respawn_btn != null:
		hud._death_respawn_btn.pressed.emit()
	var closed_after_click_2: bool = not hud.is_death_screen_open()

	# 4. reset_session_ui hides death screen if open.
	hud.show_death_screen("Test reset")
	hud.reset_session_ui()
	var closed_after_reset: bool = not hud.is_death_screen_open()

	# 5. PlayerController death_screen_enabled + confirm_respawn(drop_inventory).
	var died_causes: Array[String] = []
	player.player_died.connect(func(c: String) -> void: died_causes.append(c))
	inv.add_item(_Blocks.BATU, 5)
	stats.apply_damage(999.0, "Terjatuh dari ketinggian", true)
	var dead_flag_on: bool = player.is_dead
	var dumped: Array[Dictionary] = player.confirm_respawn(true)
	var dead_flag_off: bool = not player.is_dead
	var inv_empty_after_drop: bool = inv.count_item(_Blocks.BATU) == 0

	hud.queue_free(); player.queue_free(); stats.free(); inv.free()

	if not oxy_hidden_full or not oxy_vis_half or not is_equal_approx(oxy_val_half, 50.0) or not oxy_hidden_creative:
		return "Contextual oxygen bar visibility/value failed (full_hidden=%s half_vis=%s val=%.1f creative_hidden=%s)" % [
			str(oxy_hidden_full), str(oxy_vis_half), oxy_val_half, str(oxy_hidden_creative),
		]
	if not oxy_clears_stats or not stats_clears_dock or not hint_ok or not warn_ok or not bag_cnt_ok:
		return "HUD layout invariant broken (oxy_stats=%s stats_dock=%s hint=%s warn=%s bag=%s)" % [
			str(oxy_clears_stats), str(stats_clears_dock), str(hint_ok), str(warn_ok), str(bag_cnt_ok),
		]
	if not open_1 or death_bottom_648 >= 552.0 or death_bottom_648 > 524.0 or not cause_shown or not default_keep:
		return "Death modal open/bounds/cause/default failed (open=%s bot=%.1f cause=%s keep=%s)" % [
			str(open_1), death_bottom_648, str(cause_shown), str(default_keep),
		]
	if not closed_after_click_1 or not closed_after_click_2 or not closed_after_reset:
		return "Death modal close failed (c1=%s c2=%s reset=%s)" % [str(closed_after_click_1), str(closed_after_click_2), str(closed_after_reset)]
	if respawn_calls != [false, true]:
		return "Expected respawn_confirmed signals [false, true], got %s" % str(respawn_calls)
	if died_causes != ["Terjatuh dari ketinggian"] or not dead_flag_on or not dead_flag_off or dumped.size() != 1 or not inv_empty_after_drop:
		return "PlayerController death/confirm_respawn failed (causes=%s dead_on=%s dead_off=%s dumped=%d empty=%s)" % [
			str(died_causes), str(dead_flag_on), str(dead_flag_off), dumped.size(), str(inv_empty_after_drop),
		]
	return "OK"
