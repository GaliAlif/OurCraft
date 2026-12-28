class_name HudController
extends CanvasLayer

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")
const _Biomes := preload("res://scripts/world/biome_registry.gd")

@export var player_body: CharacterBody3D
@export var chunk_manager: Node3D
@export var interactor: Node3D
@export var inventory: Node
@export var survival_stats: Node
@export var day_night: Node
@export var weather_system: Node

var _clock_panel: PanelContainer
var _clock_label: Label
var _debug_panel: PanelContainer
var _debug_label: Label
var _hint_label: Label
var _warning_banner: PanelContainer
var _warning_label: Label
var _creative_badge: PanelContainer
var _active_block_label: Label
var _slot_panels: Array[PanelContainer] = []
var _slot_labels: Array[Label] = []
var _toast_box: VBoxContainer
var _bag_panel: PanelContainer
var _bag_buttons: Array[Button] = []
var _campfire_craft_btn: Button
var _creative_section: VBoxContainer

var _stats_panel: PanelContainer
var _hp_bar: ProgressBar
var _hunger_bar: ProgressBar
var _thirst_bar: ProgressBar
var _temp_bar: ProgressBar
var _temp_label: Label
var _stamina_bar: ProgressBar

var _style_slot_idle: StyleBoxFlat
var _style_slot_active: StyleBoxFlat

var _debug_visible: bool = false
var _bag_open: bool = false
var _selected_hotbar: int = 0
var _swap_source: int = -1
var _toasts: Array[Dictionary] = []


func _ready() -> void:
	_build_ui()
	if interactor != null and interactor.has_signal("slot_changed"):
		interactor.slot_changed.connect(_on_slot_changed)
		_selected_hotbar = interactor.get_selected_slot()
	if inventory != null:
		if inventory.has_signal("inventory_changed"):
			inventory.inventory_changed.connect(_refresh_slots)
		if inventory.has_signal("item_added"):
			inventory.item_added.connect(_on_item_added)
		if inventory.has_signal("inventory_full"):
			inventory.inventory_full.connect(_on_inventory_full)
		if inventory.has_signal("creative_toggled"):
			inventory.creative_toggled.connect(_on_creative_toggled)
	if survival_stats != null:
		if survival_stats.has_signal("stats_changed"):
			survival_stats.stats_changed.connect(_refresh_survival_bars)
		if survival_stats.has_signal("status_warning_changed"):
			survival_stats.status_warning_changed.connect(_on_warning_changed)
	_refresh_slots()
	_refresh_survival_bars()


func _make_bar(parent: GridContainer, label_text: String, fill_color: Color) -> Array:
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(72, 16)
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(lbl)

	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(130, 14)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.12, 0.12, 0.12, 0.85)
	bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_color
	fg.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	parent.add_child(bar)
	return [lbl, bar]


func _build_ui() -> void:
	_style_slot_idle = StyleBoxFlat.new()
	_style_slot_idle.bg_color = Color(0.12, 0.14, 0.12, 0.82)
	_style_slot_idle.border_color = Color(0.45, 0.45, 0.45, 0.7)
	_style_slot_idle.set_border_width_all(1)
	_style_slot_idle.set_corner_radius_all(4)

	_style_slot_active = StyleBoxFlat.new()
	_style_slot_active.bg_color = Color(0.24, 0.28, 0.16, 0.94)
	_style_slot_active.border_color = Color(0.96, 0.82, 0.34, 1.0)
	_style_slot_active.set_border_width_all(3)
	_style_slot_active.set_corner_radius_all(4)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Crosshair
	var cross_h := ColorRect.new()
	cross_h.color = Color(1, 1, 1, 0.85)
	cross_h.set_anchors_preset(Control.PRESET_CENTER)
	cross_h.offset_left = -7; cross_h.offset_top = -1; cross_h.offset_right = 7; cross_h.offset_bottom = 1
	cross_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cross_h)

	var cross_v := ColorRect.new()
	cross_v.color = Color(1, 1, 1, 0.85)
	cross_v.set_anchors_preset(Control.PRESET_CENTER)
	cross_v.offset_left = -1; cross_v.offset_top = -7; cross_v.offset_right = 1; cross_v.offset_bottom = 7
	cross_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cross_v)

	# Clock & Weather pill (top-left)
	_clock_panel = PanelContainer.new()
	_clock_panel.position = Vector2(12, 12)
	_clock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cl_style := StyleBoxFlat.new()
	cl_style.bg_color = Color(0.08, 0.10, 0.12, 0.78)
	cl_style.set_corner_radius_all(5)
	cl_style.set_content_margin_all(6)
	_clock_panel.add_theme_stylebox_override("panel", cl_style)
	_clock_label = Label.new()
	_clock_label.text = "Hari 1 • 06:43 (Pagi) • Cerah"
	_clock_label.add_theme_font_size_override("font_size", 13)
	_clock_panel.add_child(_clock_label)
	root.add_child(_clock_panel)

	# Debug overlay (top-left below clock, F3)
	_debug_panel = PanelContainer.new()
	_debug_panel.position = Vector2(12, 48)
	_debug_panel.visible = false
	_debug_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debug_label = Label.new()
	_debug_label.add_theme_font_size_override("font_size", 13)
	_debug_panel.add_child(_debug_label)
	root.add_child(_debug_panel)

	# Creative badge (top-right, F4)
	_creative_badge = PanelContainer.new()
	_creative_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_creative_badge.offset_left = -240; _creative_badge.offset_top = 12
	_creative_badge.offset_right = -12; _creative_badge.offset_bottom = 44
	_creative_badge.visible = false
	_creative_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cb_style := StyleBoxFlat.new()
	cb_style.bg_color = Color(0.55, 0.38, 0.08, 0.9)
	cb_style.set_corner_radius_all(4)
	_creative_badge.add_theme_stylebox_override("panel", cb_style)
	var cb_lbl := Label.new()
	cb_lbl.text = "F4: MODE KREATIF (Kebal Survival)"
	cb_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cb_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cb_lbl.add_theme_font_size_override("font_size", 12)
	_creative_badge.add_child(cb_lbl)
	root.add_child(_creative_badge)

	# Mouse release hint (top-center below top bar so it never collides with clock or F4 badge)
	_hint_label = Label.new()
	_hint_label.text = "Klik layar: Main • F: Makan/Minum/Masak • E/Tab: Tas • F3: Debug • F4: Kreatif • F5/F6: Waktu/Hujan"
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_hint_label.offset_top = 48
	_hint_label.add_theme_font_size_override("font_size", 12)
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hint_label)

	# Unified survival warning banner (top-center below hint)
	_warning_banner = PanelContainer.new()
	_warning_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_warning_banner.offset_left = -210; _warning_banner.offset_top = 74
	_warning_banner.offset_right = 210; _warning_banner.offset_bottom = 108
	_warning_banner.visible = false
	_warning_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wb_style := StyleBoxFlat.new()
	wb_style.bg_color = Color(0.76, 0.18, 0.06, 0.92)
	wb_style.set_corner_radius_all(5)
	_warning_banner.add_theme_stylebox_override("panel", wb_style)
	_warning_label = Label.new()
	_warning_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_warning_label.add_theme_font_size_override("font_size", 14)
	_warning_banner.add_child(_warning_label)
	root.add_child(_warning_banner)

	# Survival 5-stat bars (bottom-left strictly above hotbar so slot 1 never overlaps)
	_stats_panel = PanelContainer.new()
	_stats_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_stats_panel.offset_left = 14; _stats_panel.offset_top = -224
	_stats_panel.offset_right = 240; _stats_panel.offset_bottom = -96
	_stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sp_style := StyleBoxFlat.new()
	sp_style.bg_color = Color(0.08, 0.10, 0.09, 0.78)
	sp_style.set_corner_radius_all(6)
	sp_style.set_content_margin_all(8)
	_stats_panel.add_theme_stylebox_override("panel", sp_style)

	var s_grid := GridContainer.new()
	s_grid.columns = 2
	s_grid.add_theme_constant_override("h_separation", 6)
	s_grid.add_theme_constant_override("v_separation", 4)
	s_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_panel.add_child(s_grid)

	_hp_bar = _make_bar(s_grid, "HP", Color(0.86, 0.22, 0.22))[1]
	_hunger_bar = _make_bar(s_grid, "Lapar", Color(0.84, 0.54, 0.20))[1]
	_thirst_bar = _make_bar(s_grid, "Haus", Color(0.22, 0.68, 0.88))[1]
	var temp_pair := _make_bar(s_grid, "Suhu", Color(0.36, 0.78, 0.44))
	_temp_label = temp_pair[0]
	_temp_bar = temp_pair[1]
	_stamina_bar = _make_bar(s_grid, "Stamina", Color(0.76, 0.84, 0.26))[1]
	root.add_child(_stats_panel)

	# Aggregated toast feed (bottom-right)
	_toast_box = VBoxContainer.new()
	_toast_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_toast_box.offset_left = -300; _toast_box.offset_top = -250
	_toast_box.offset_right = -14; _toast_box.offset_bottom = -94
	_toast_box.alignment = BoxContainer.ALIGNMENT_END
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toast_box)

	# Bottom hotbar container
	var bottom_box := VBoxContainer.new()
	bottom_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_box.offset_top = -84; bottom_box.offset_bottom = -12
	bottom_box.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom_box)

	_active_block_label = Label.new()
	_active_block_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_active_block_label.add_theme_font_size_override("font_size", 15)
	_active_block_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_box.add_child(_active_block_label)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 6)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_box.add_child(hbox)

	for i in range(8):
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(96, 46)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lbl := Label.new()
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(lbl)
		hbox.add_child(panel)
		_slot_panels.append(panel)
		_slot_labels.append(lbl)

	# Modal Bag + Mini-Craft + Creative Catalog Panel (E / Tab)
	_bag_panel = PanelContainer.new()
	_bag_panel.set_anchors_preset(Control.PRESET_CENTER)
	_bag_panel.offset_left = -410; _bag_panel.offset_top = -260
	_bag_panel.offset_right = 410; _bag_panel.offset_bottom = 260
	_bag_panel.visible = false
	var bag_style := StyleBoxFlat.new()
	bag_style.bg_color = Color(0.09, 0.11, 0.1, 0.94)
	bag_style.border_color = Color(0.82, 0.72, 0.36, 0.9)
	bag_style.set_border_width_all(2)
	bag_style.set_corner_radius_all(8)
	bag_style.set_content_margin_all(12)
	_bag_panel.add_theme_stylebox_override("panel", bag_style)

	var bag_vbox := VBoxContainer.new()
	bag_vbox.add_theme_constant_override("separation", 8)
	_bag_panel.add_child(bag_vbox)

	var title := Label.new()
	title.text = "Tas & Hotbar (Klik 2 slot untuk tukar • E/Tab/Esc tutup)"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 15)
	bag_vbox.add_child(title)

	# Mini-craft Api Unggun button
	_campfire_craft_btn = Button.new()
	_campfire_craft_btn.focus_mode = Control.FOCUS_NONE
	_campfire_craft_btn.custom_minimum_size = Vector2(360, 34)
	_campfire_craft_btn.add_theme_font_size_override("font_size", 13)
	_campfire_craft_btn.pressed.connect(_on_craft_campfire_pressed)
	bag_vbox.add_child(_campfire_craft_btn)

	var bag_grid := GridContainer.new()
	bag_grid.columns = 8
	bag_grid.add_theme_constant_override("h_separation", 4)
	bag_grid.add_theme_constant_override("v_separation", 4)
	bag_vbox.add_child(bag_grid)

	var slot_order: Array[int] = []
	for s in range(8, 32):
		slot_order.append(s)
	for s in range(0, 8):
		slot_order.append(s)

	_bag_buttons.resize(32)
	for s_idx in slot_order:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(94, 40)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(_on_bag_slot_pressed.bind(s_idx))
		bag_grid.add_child(btn)
		_bag_buttons[s_idx] = btn

	_creative_section = VBoxContainer.new()
	_creative_section.visible = false
	_creative_section.add_theme_constant_override("separation", 4)
	var cat_title := Label.new()
	cat_title.text = "Katalog Kreatif Nusantara (Klik item untuk masuk ke slot hotbar aktif)"
	cat_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cat_title.add_theme_font_size_override("font_size", 13)
	_creative_section.add_child(cat_title)

	var cat_scroll := ScrollContainer.new()
	cat_scroll.custom_minimum_size = Vector2(780, 128)
	var cat_grid := GridContainer.new()
	cat_grid.columns = 8
	cat_grid.add_theme_constant_override("h_separation", 4)
	cat_grid.add_theme_constant_override("v_separation", 4)
	for bid in _Blocks.all_creative_items():
		var cbtn := Button.new()
		cbtn.custom_minimum_size = Vector2(92, 32)
		cbtn.focus_mode = Control.FOCUS_NONE
		cbtn.text = _Blocks.get_name_id(bid)
		cbtn.add_theme_font_size_override("font_size", 11)
		cbtn.pressed.connect(_on_creative_pick.bind(bid))
		cat_grid.add_child(cbtn)
	cat_scroll.add_child(cat_grid)
	_creative_section.add_child(cat_scroll)
	bag_vbox.add_child(_creative_section)

	root.add_child(_bag_panel)


func show_toast_message(msg: String) -> void:
	_push_text_toast("msg_%d" % Time.get_ticks_msec(), msg)


func _set_bag_open(open: bool) -> void:
	_bag_open = open
	_swap_source = -1
	if _bag_panel != null:
		_bag_panel.visible = open
	if player_body != null:
		player_body.ui_open = open
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED)
	_refresh_slots()


func _on_craft_campfire_pressed() -> void:
	if inventory == null:
		return
	if inventory.craft_campfire():
		_push_text_toast("craft", "Berhasil membuat +1 Api Unggun!")
	else:
		_push_text_toast("craft", "Bahan kurang! Butuh 3 Kayu alami + 2 Batu")
	_refresh_slots()


func _on_bag_slot_pressed(slot_idx: int) -> void:
	if inventory == null:
		return
	if _swap_source < 0:
		_swap_source = slot_idx
		_refresh_slots()
	else:
		if _swap_source != slot_idx:
			inventory.swap_slots(_swap_source, slot_idx)
		_swap_source = -1
		_refresh_slots()


func _on_creative_pick(block_id: int) -> void:
	if inventory == null or not inventory.creative_mode:
		return
	inventory.set_slot_creative(_selected_hotbar, block_id)
	_refresh_slots()


func _on_slot_changed(slot_index: int, _block_id: int) -> void:
	_selected_hotbar = slot_index
	_refresh_slots()


func _on_creative_toggled(enabled: bool) -> void:
	if _creative_badge != null:
		_creative_badge.visible = enabled
	if _creative_section != null:
		_creative_section.visible = enabled
	_push_text_toast("mode", "Mode Kreatif AKTIF (Kebal Survival • E: Katalog)" if enabled else "Mode Survival AKTIF")
	_refresh_slots()
	_refresh_survival_bars()


func _on_warning_changed(warning_text: String) -> void:
	if _warning_banner == null or _warning_label == null:
		return
	_warning_label.text = warning_text
	_warning_banner.visible = not warning_text.is_empty()


func _on_item_added(block_id: int, count: int) -> void:
	var key: String = "item_%d" % block_id
	for t in _toasts:
		if t.key == key:
			t.count = int(t.count) + count
			t.ttl = 2.2
			t.label.text = "+%d %s" % [int(t.count), _Blocks.get_name_id(block_id)]
			return
	_push_toast_entry(key, block_id, count, "+%d %s" % [count, _Blocks.get_name_id(block_id)])


func _on_inventory_full(block_id: int, dropped_count: int) -> void:
	_push_text_toast("inv_full", "Tas penuh! +%d %s tidak tertampung" % [dropped_count, _Blocks.get_name_id(block_id)])


func _push_text_toast(key: String, msg: String) -> void:
	for t in _toasts:
		if t.key == key:
			t.ttl = 2.5
			t.label.text = msg
			return
	_push_toast_entry(key, 0, 0, msg)


func _push_toast_entry(key: String, block_id: int, count: int, text: String) -> void:
	if _toast_box == null:
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.72, 1.0))
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_box.add_child(lbl)
	_toasts.append({"key": key, "block_id": block_id, "count": count, "ttl": 2.4, "label": lbl})
	while _toasts.size() > 6:
		var old: Dictionary = _toasts.pop_front()
		if is_instance_valid(old.label):
			old.label.queue_free()


func _refresh_survival_bars() -> void:
	if survival_stats == null or _stats_panel == null:
		return
	var is_creative: bool = bool(survival_stats.creative_mode)
	_stats_panel.modulate = Color(1, 1, 1, 0.45) if is_creative else Color(1, 1, 1, 1.0)
	_hp_bar.value = float(survival_stats.hp)
	_hunger_bar.value = float(survival_stats.hunger)
	_thirst_bar.value = float(survival_stats.thirst)
	_temp_bar.value = float(survival_stats.temperature)
	_stamina_bar.value = float(survival_stats.stamina)
	if _temp_label != null:
		_temp_label.text = "Suhu: %s" % survival_stats.get_temp_status_id()


func _refresh_slots() -> void:
	var is_creative: bool = inventory != null and bool(inventory.creative_mode)
	if _creative_badge != null:
		_creative_badge.visible = is_creative
	if _creative_section != null:
		_creative_section.visible = is_creative

	for i in range(_slot_panels.size()):
		var bid: int = _Blocks.UDARA
		var cnt: int = 0
		if inventory != null and inventory.has_method("get_slot"):
			var s: Dictionary = inventory.get_slot(i)
			bid = int(s.block_id)
			cnt = int(s.count)
		else:
			var hb: Array[int] = _Blocks.hotbar_blocks()
			if i < hb.size():
				bid = hb[i]
				cnt = 1

		if bid == _Blocks.UDARA:
			_slot_labels[i].text = "%d. -" % (i + 1)
		elif is_creative:
			_slot_labels[i].text = "%d. %s\n(∞)" % [i + 1, _Blocks.get_name_id(bid)]
		else:
			_slot_labels[i].text = "%d. %s\n(%d)" % [i + 1, _Blocks.get_name_id(bid), cnt]

		_slot_panels[i].add_theme_stylebox_override("panel", _style_slot_active if i == _selected_hotbar else _style_slot_idle)

	if _active_block_label != null:
		var active_bid: int = interactor.get_selected_block() if interactor != null else _Blocks.UDARA
		_active_block_label.text = _Blocks.get_name_id(active_bid) if active_bid != _Blocks.UDARA else "(Tangan Kosong — Gali blok atau tekan F4)"

	if _campfire_craft_btn != null and inventory != null:
		var logs: int = inventory.count_natural_logs()
		var stones: int = inventory.count_stones()
		var can_c: bool = inventory.can_craft_campfire()
		_campfire_craft_btn.text = "Bikin Api Unggun (Kayu %d/3 • Batu %d/2)%s" % [
			logs, stones, " [Kreatif]" if is_creative else ""
		]
		_campfire_craft_btn.disabled = not can_c

	if _bag_open and inventory != null:
		for i in range(32):
			if _bag_buttons[i] == null:
				continue
			var s: Dictionary = inventory.get_slot(i)
			var prefix: String = "[%d] " % (i + 1) if i < 8 else ""
			var sel: String = "*" if i == _swap_source else ""
			if int(s.block_id) == _Blocks.UDARA:
				_bag_buttons[i].text = "%s%s-" % [sel, prefix]
			else:
				var qty: String = "∞" if is_creative else str(int(s.count))
				_bag_buttons[i].text = "%s%s%s (%s)" % [sel, prefix, _Blocks.get_name_id(int(s.block_id)), qty]


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_inventory"):
		_set_bag_open(not _bag_open)
		get_viewport().set_input_as_handled()
		return


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_debug"):
		_debug_visible = not _debug_visible
		if _debug_panel != null:
			_debug_panel.visible = _debug_visible
		return
	if event.is_action_pressed("toggle_creative") and inventory != null:
		inventory.toggle_creative()
		return
	if event.is_action_pressed("debug_time") and day_night != null:
		day_night.advance_hours(3.0)
		_push_text_toast("dbg_time", "Waktu maju +3 jam (%s %s)" % [day_night.get_clock_string(), day_night.get_phase_name_id()])
		return
	if event.is_action_pressed("debug_rain") and weather_system != null:
		weather_system.toggle_rain()
		_push_text_toast("dbg_rain", "Cuaca: %s" % weather_system.get_weather_name_id())
		return
	if _bag_open and event.is_action_pressed("pause"):
		_set_bag_open(false)
		get_viewport().set_input_as_handled()
		return


func _process(delta: float) -> void:
	if _hint_label != null:
		_hint_label.visible = (not _bag_open) and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED

	if _clock_label != null and day_night != null:
		var w_str: String = weather_system.get_weather_name_id() if weather_system != null else "Cerah"
		_clock_label.text = "Hari %d • %s (%s) • %s" % [
			int(day_night.day_count), day_night.get_clock_string(), day_night.get_phase_name_id(), w_str
		]

	var ti: int = _toasts.size() - 1
	while ti >= 0:
		_toasts[ti].ttl = float(_toasts[ti].ttl) - delta
		if float(_toasts[ti].ttl) <= 0.0:
			if is_instance_valid(_toasts[ti].label):
				_toasts[ti].label.queue_free()
			_toasts.remove_at(ti)
		ti -= 1

	if not _debug_visible or _debug_label == null:
		return

	var fps: int = Engine.get_frames_per_second()
	var pos := Vector3.ZERO
	var chunk := Vector2i.ZERO
	var biome_name: String = "-"
	var sheltered_str: String = "Tidak"
	if player_body != null:
		pos = player_body.global_position
		chunk = _Math.world_to_chunk(floori(pos.x), floori(pos.z))
		if chunk_manager != null and chunk_manager.has_method("get_biome_at_world"):
			biome_name = _Biomes.get_biome_name_id(chunk_manager.get_biome_at_world(pos))
		if "is_sheltered" in player_body and bool(player_body.is_sheltered):
			sheltered_str = "Ya"
	var loaded: int = chunk_manager.get_loaded_chunk_count() if chunk_manager != null else 0
	var dirty: int = chunk_manager.get_dirty_queue_size() if chunk_manager != null else 0
	var temp_val: float = float(survival_stats.temperature) if survival_stats != null else 52.0
	var temp_st: String = survival_stats.get_temp_status_id() if survival_stats != null else "Nyaman"
	_debug_label.text = (
		"OurCraft M3 | FPS: %d\nBioma: %s\nPosisi: %.1f, %.1f, %.1f | Chunk: (%d, %d)\nSuhu: %.0f (%s) | Berteduh: %s\nChunk: %d | Antrian mesh: %d"
		% [fps, biome_name, pos.x, pos.y, pos.z, chunk.x, chunk.y, temp_val, temp_st, sheltered_str, loaded, dirty]
	)
