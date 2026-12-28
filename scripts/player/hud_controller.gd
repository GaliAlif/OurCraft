class_name HudController
extends CanvasLayer

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")
const _Biomes := preload("res://scripts/world/biome_registry.gd")

@export var player_body: CharacterBody3D
@export var chunk_manager: Node3D
@export var interactor: Node3D
@export var inventory: Node

var _debug_panel: PanelContainer
var _debug_label: Label
var _hint_label: Label
var _lava_banner: PanelContainer
var _creative_badge: PanelContainer
var _active_block_label: Label
var _slot_panels: Array[PanelContainer] = []
var _slot_labels: Array[Label] = []
var _toast_box: VBoxContainer
var _bag_panel: PanelContainer
var _bag_buttons: Array[Button] = []
var _creative_section: VBoxContainer

var _debug_visible: bool = false
var _bag_open: bool = false
var _selected_hotbar: int = 0
var _swap_source: int = -1
var _toasts: Array[Dictionary] = [] # {key: String, block_id: int, count: int, text: String, ttl: float, label: Label}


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
	if player_body != null and player_body.has_signal("lava_contact_changed"):
		player_body.lava_contact_changed.connect(_on_lava_contact_changed)
	_refresh_slots()


func _build_ui() -> void:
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

	# Debug overlay (top-left, F3)
	_debug_panel = PanelContainer.new()
	_debug_panel.position = Vector2(12, 12)
	_debug_panel.visible = false
	_debug_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debug_label = Label.new()
	_debug_label.add_theme_font_size_override("font_size", 14)
	_debug_panel.add_child(_debug_label)
	root.add_child(_debug_panel)

	# Creative badge (top-right, F4)
	_creative_badge = PanelContainer.new()
	_creative_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_creative_badge.offset_left = -220; _creative_badge.offset_top = 12
	_creative_badge.offset_right = -12; _creative_badge.offset_bottom = 44
	_creative_badge.visible = false
	_creative_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cb_style := StyleBoxFlat.new()
	cb_style.bg_color = Color(0.55, 0.38, 0.08, 0.9)
	cb_style.set_corner_radius_all(4)
	_creative_badge.add_theme_stylebox_override("panel", cb_style)
	var cb_lbl := Label.new()
	cb_lbl.text = "F4: MODE KREATIF (E: Katalog)"
	cb_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cb_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cb_lbl.add_theme_font_size_override("font_size", 13)
	_creative_badge.add_child(cb_lbl)
	root.add_child(_creative_badge)

	# Mouse release hint (top-center)
	_hint_label = Label.new()
	_hint_label.text = "Klik layar untuk main • E/Tab: Tas • F3: Debug • F4: Mode Kreatif • Esc: Lepas kursor"
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_hint_label.offset_top = 12
	_hint_label.add_theme_font_size_override("font_size", 13)
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hint_label)

	# Lava warning banner (top-center below hint)
	_lava_banner = PanelContainer.new()
	_lava_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_lava_banner.offset_left = -160; _lava_banner.offset_top = 42
	_lava_banner.offset_right = 160; _lava_banner.offset_bottom = 76
	_lava_banner.visible = false
	_lava_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lb_style := StyleBoxFlat.new()
	lb_style.bg_color = Color(0.78, 0.18, 0.04, 0.92)
	lb_style.set_corner_radius_all(5)
	_lava_banner.add_theme_stylebox_override("panel", lb_style)
	var lb_lbl := Label.new()
	lb_lbl.text = "AWAS! Lava Panas! Segera menjauh!"
	lb_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lb_lbl.add_theme_font_size_override("font_size", 15)
	_lava_banner.add_child(lb_lbl)
	root.add_child(_lava_banner)

	# Aggregated toast feed (bottom-right)
	_toast_box = VBoxContainer.new()
	_toast_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_toast_box.offset_left = -260; _toast_box.offset_top = -250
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

	# Modal Bag + Creative Catalog Panel (E / Tab)
	_bag_panel = PanelContainer.new()
	_bag_panel.set_anchors_preset(Control.PRESET_CENTER)
	_bag_panel.offset_left = -410; _bag_panel.offset_top = -240
	_bag_panel.offset_right = 410; _bag_panel.offset_bottom = 240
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
	title.text = "Tas & Hotbar (Klik 2 slot untuk tukar • E/Esc untuk tutup)"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 15)
	bag_vbox.add_child(title)

	var bag_grid := GridContainer.new()
	bag_grid.columns = 8
	bag_grid.add_theme_constant_override("h_separation", 4)
	bag_grid.add_theme_constant_override("v_separation", 4)
	bag_vbox.add_child(bag_grid)

	# Show bag slots 8..31 first, then hotbar 0..7 along bottom row
	var slot_order: Array[int] = []
	for s in range(8, 32):
		slot_order.append(s)
	for s in range(0, 8):
		slot_order.append(s)

	_bag_buttons.resize(32)
	for s_idx in slot_order:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(94, 42)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(_on_bag_slot_pressed.bind(s_idx))
		bag_grid.add_child(btn)
		_bag_buttons[s_idx] = btn

	_creative_section = VBoxContainer.new()
	_creative_section.visible = false
	_creative_section.add_theme_constant_override("separation", 4)
	var cat_title := Label.new()
	cat_title.text = "Katalog Kreatif Nusantara (Klik blok untuk masuk ke slot hotbar aktif)"
	cat_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cat_title.add_theme_font_size_override("font_size", 13)
	_creative_section.add_child(cat_title)

	var cat_scroll := ScrollContainer.new()
	cat_scroll.custom_minimum_size = Vector2(780, 140)
	var cat_grid := GridContainer.new()
	cat_grid.columns = 8
	cat_grid.add_theme_constant_override("h_separation", 4)
	cat_grid.add_theme_constant_override("v_separation", 4)
	for bid in _Blocks.all_placeable_blocks():
		var cbtn := Button.new()
		cbtn.custom_minimum_size = Vector2(92, 34)
		cbtn.focus_mode = Control.FOCUS_NONE
		cbtn.text = _Blocks.get_name_id(bid)
		cbtn.add_theme_font_size_override("font_size", 11)
		cbtn.pressed.connect(_on_creative_pick.bind(bid))
		cat_grid.add_child(cbtn)
	cat_scroll.add_child(cat_grid)
	_creative_section.add_child(cat_scroll)
	bag_vbox.add_child(_creative_section)

	root.add_child(_bag_panel)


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
	_push_text_toast("mode", "Mode Kreatif AKTIF (Tekan E untuk katalog)" if enabled else "Mode Survival AKTIF")
	_refresh_slots()


func _on_lava_contact_changed(in_lava: bool) -> void:
	if _lava_banner != null:
		_lava_banner.visible = in_lava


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
			t.ttl = 2.4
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
	_toasts.append({"key": key, "block_id": block_id, "count": count, "ttl": 2.2, "label": lbl})
	while _toasts.size() > 6:
		var old: Dictionary = _toasts.pop_front()
		if is_instance_valid(old.label):
			old.label.queue_free()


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

		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.12, 0.14, 0.12, 0.82) if i != _selected_hotbar else Color(0.24, 0.28, 0.16, 0.94)
		sb.border_color = Color(0.45, 0.45, 0.45, 0.7) if i != _selected_hotbar else Color(0.96, 0.82, 0.34, 1.0)
		sb.set_border_width_all(1 if i != _selected_hotbar else 3)
		sb.set_corner_radius_all(4)
		_slot_panels[i].add_theme_stylebox_override("panel", sb)

	if _active_block_label != null:
		var active_bid: int = interactor.get_selected_block() if interactor != null else _Blocks.UDARA
		_active_block_label.text = _Blocks.get_name_id(active_bid) if active_bid != _Blocks.UDARA else "(Tangan Kosong — Gali blok atau tekan F4)"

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
	if _bag_open and event.is_action_pressed("pause"):
		_set_bag_open(false)
		get_viewport().set_input_as_handled()
		return


func _process(delta: float) -> void:
	if _hint_label != null:
		_hint_label.visible = (not _bag_open) and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED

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
	if player_body != null:
		pos = player_body.global_position
		chunk = _Math.world_to_chunk(floori(pos.x), floori(pos.z))
		if chunk_manager != null and chunk_manager.has_method("get_biome_at_world"):
			biome_name = _Biomes.get_biome_name_id(chunk_manager.get_biome_at_world(pos))
	var loaded: int = chunk_manager.get_loaded_chunk_count() if chunk_manager != null else 0
	var dirty: int = chunk_manager.get_dirty_queue_size() if chunk_manager != null else 0
	_debug_label.text = (
		"OurCraft M2 | FPS: %d | Bioma: %s\nPosisi: %.1f, %.1f, %.1f | Chunk: (%d, %d)\nChunk termuat: %d | Antrian mesh: %d"
		% [fps, biome_name, pos.x, pos.y, pos.z, chunk.x, chunk.y, loaded, dirty]
	)
