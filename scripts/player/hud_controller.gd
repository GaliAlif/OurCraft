class_name HudController
extends CanvasLayer

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")

@export var player_body: CharacterBody3D
@export var chunk_manager: Node3D
@export var interactor: Node3D

var _debug_panel: PanelContainer
var _debug_label: Label
var _hint_label: Label
var _active_block_label: Label
var _slot_panels: Array[PanelContainer] = []
var _debug_visible: bool = false


func _ready() -> void:
	_build_ui()
	if interactor != null and interactor.has_signal("slot_changed"):
		interactor.slot_changed.connect(_on_slot_changed)
		_on_slot_changed(interactor.get_selected_slot(), interactor.get_selected_block())


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Crosshair
	var cross_h := ColorRect.new()
	cross_h.color = Color(1, 1, 1, 0.85)
	cross_h.custom_minimum_size = Vector2(14, 2)
	cross_h.set_anchors_preset(Control.PRESET_CENTER)
	cross_h.offset_left = -7
	cross_h.offset_top = -1
	cross_h.offset_right = 7
	cross_h.offset_bottom = 1
	cross_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cross_h)

	var cross_v := ColorRect.new()
	cross_v.color = Color(1, 1, 1, 0.85)
	cross_v.custom_minimum_size = Vector2(2, 14)
	cross_v.set_anchors_preset(Control.PRESET_CENTER)
	cross_v.offset_left = -1
	cross_v.offset_top = -7
	cross_v.offset_right = 1
	cross_v.offset_bottom = 7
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

	# Mouse release hint (top-center)
	_hint_label = Label.new()
	_hint_label.text = "Klik layar untuk kontrol kamera • Esc: Lepas kursor • F3: Debug"
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_hint_label.offset_top = 12
	_hint_label.add_theme_font_size_override("font_size", 14)
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hint_label)

	# Bottom hotbar container
	var bottom_box := VBoxContainer.new()
	bottom_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_box.offset_top = -84
	bottom_box.offset_bottom = -12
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

	var blocks: Array[int] = _Blocks.hotbar_blocks()
	for i in range(blocks.size()):
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(88, 44)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lbl := Label.new()
		lbl.text = "%d. %s" % [i + 1, _Blocks.get_name_id(blocks[i])]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(lbl)
		hbox.add_child(panel)
		_slot_panels.append(panel)


func _on_slot_changed(slot_index: int, block_id: int) -> void:
	if _active_block_label != null:
		_active_block_label.text = _Blocks.get_name_id(block_id)
	for i in range(_slot_panels.size()):
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.12, 0.14, 0.12, 0.82) if i != slot_index else Color(0.24, 0.28, 0.16, 0.94)
		sb.border_color = Color(0.45, 0.45, 0.45, 0.7) if i != slot_index else Color(0.96, 0.82, 0.34, 1.0)
		var bw: int = 1 if i != slot_index else 3
		sb.set_border_width_all(bw)
		sb.set_corner_radius_all(4)
		_slot_panels[i].add_theme_stylebox_override("panel", sb)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_debug"):
		_debug_visible = not _debug_visible
		if _debug_panel != null:
			_debug_panel.visible = _debug_visible


func _process(_delta: float) -> void:
	if _hint_label != null:
		_hint_label.visible = Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED

	if not _debug_visible or _debug_label == null:
		return

	var fps: int = Engine.get_frames_per_second()
	var pos := Vector3.ZERO
	var chunk := Vector2i.ZERO
	if player_body != null:
		pos = player_body.global_position
		chunk = _Math.world_to_chunk(floori(pos.x), floori(pos.z))
	var loaded: int = chunk_manager.get_loaded_chunk_count() if chunk_manager != null else 0
	var dirty: int = chunk_manager.get_dirty_queue_size() if chunk_manager != null else 0
	_debug_label.text = (
		"OurCraft M1 | FPS: %d\nPosisi: %.1f, %.1f, %.1f | Chunk: (%d, %d)\nChunk termuat: %d | Antrian mesh: %d"
		% [fps, pos.x, pos.y, pos.z, chunk.x, chunk.y, loaded, dirty]
	)
