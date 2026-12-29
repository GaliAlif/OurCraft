class_name HudController
extends CanvasLayer

signal save_requested()
signal load_requested()
signal new_world_requested()
signal quit_requested()

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Assets := preload("res://scripts/core/item_asset_registry.gd")
const _UiTheme := preload("res://scripts/core/ui_theme.gd")
const _Recipes := preload("res://scripts/core/recipe_registry.gd")
const _Skills := preload("res://scripts/player/skill_system.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")
const _Biomes := preload("res://scripts/world/biome_registry.gd")

const ACTIVE_HOLD_SEC: float = 1.6
const ACTIVE_FADE_SEC: float = 0.6

@export var player_body: CharacterBody3D
@export var chunk_manager: Node3D
@export var interactor: Node3D
@export var inventory: Node
@export var survival_stats: Node
@export var day_night: Node
@export var weather_system: Node
@export var skill_system: Node
@export var audio_manager: Node

var _ui_built: bool = false
var _signals_wired: bool = false

var _clock_panel: PanelContainer
var _clock_icon: TextureRect
var _clock_label: Label
var _last_clock_icon_key: String = ""
var _debug_panel: PanelContainer
var _debug_label: Label
var _hint_label: Label
var _warning_banner: PanelContainer
var _warning_label: Label
var _creative_badge: PanelContainer
var _active_block_label: Label
var _active_label_timer: float = 0.0
var _last_active_key: String = ""
var _mining_bar: ProgressBar
var _interact_prompt_panel: PanelContainer
var _interact_prompt_label: Label
var _slot_panels: Array[PanelContainer] = []
var _slot_icons: Array[TextureRect] = []
var _slot_labels: Array[Label] = []
var _toast_box: VBoxContainer

var _bag_panel: PanelContainer
var _tab_buttons: Array[Button] = []
var _tab_contents: Array[Control] = []
var _bag_buttons: Array[Button] = []
var _bag_count_labels: Array[Label] = []
var _creative_section: VBoxContainer

var _forge_status_label: Label
var _catalyst_check: CheckBox
var _craft_filter: String = "all"
var _craft_filter_buttons: Dictionary = {}
var _recipe_rows: Array[Dictionary] = []

var _equip_buttons: Dictionary = {}
var _equip_desc_labels: Dictionary = {}
var _equip_summary_label: Label
var _skill_labels: Dictionary = {}
var _skill_bars: Dictionary = {}
var _skill_fill_styles: Dictionary = {}

var _tooltip_panel: PanelContainer
var _tooltip_label: Label

var _pause_panel: PanelContainer
var _rd_slider: HSlider
var _rd_value_label: Label
var _vol_slider: HSlider
var _vol_value_label: Label
var _mute_check: CheckBox

var _stats_panel: PanelContainer
var _hp_bar: ProgressBar
var _hunger_bar: ProgressBar
var _thirst_bar: ProgressBar
var _temp_bar: ProgressBar
var _temp_fill_style: StyleBoxFlat
var _temp_label: Label
var _stamina_bar: ProgressBar

var _style_slot_idle: StyleBox
var _style_slot_active: StyleBox
var _style_slot_hover: StyleBox
var _style_panel_frame: StyleBox
var _style_pill: StyleBox

var _debug_visible: bool = false
var _bag_open: bool = false
var _pause_open: bool = false
var _active_tab: int = 0
var _forced_forge_mode: bool = false
var _selected_hotbar: int = 0
var _swap_source: int = -1
var _toasts: Array[Dictionary] = []
var _test_mouse_mode: int = -1


static func compute_temp_bar_color(temp: float) -> Color:
	if temp < 35.0:
		return Color(0.24, 0.56, 0.94, 1.0)
	if temp <= 70.0:
		return Color(0.36, 0.78, 0.44, 1.0)
	if temp <= 78.0:
		return Color(0.92, 0.56, 0.18, 1.0)
	return Color(0.92, 0.22, 0.18, 1.0)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not _ui_built:
		_build_ui()
		_ui_built = true
	if not _signals_wired:
		_wire_signals()
		_signals_wired = true
	if player_body != null and "pause_handled_externally" in player_body:
		player_body.pause_handled_externally = true
	_refresh_slots()
	_refresh_survival_bars()
	_refresh_pause_controls()


func _exit_tree() -> void:
	if _pause_open:
		_set_tree_paused(false)


static func _set_tree_paused(paused: bool) -> void:
	var st := Engine.get_main_loop() as SceneTree
	if st != null:
		st.paused = paused


func _wire_signals() -> void:
	if interactor != null:
		if interactor.has_signal("slot_changed"):
			interactor.slot_changed.connect(_on_slot_changed)
			_selected_hotbar = interactor.get_selected_slot()
		if interactor.has_signal("forge_opened"):
			interactor.forge_opened.connect(open_forge_panel)
	if inventory != null:
		if inventory.has_signal("inventory_changed"):
			inventory.inventory_changed.connect(_refresh_all_panels)
		if inventory.has_signal("equipment_changed"):
			inventory.equipment_changed.connect(_refresh_all_panels)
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
	if skill_system != null and skill_system.has_signal("skills_changed"):
		skill_system.skills_changed.connect(_refresh_equipment_and_skills)


func _make_icon_bar(parent: Control, icon_name: String, fill_color: Color, bar_width: float = 148.0) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var ico := TextureRect.new()
	ico.texture = _UiTheme.get_texture(icon_name)
	ico.custom_minimum_size = Vector2(14, 14)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ico)

	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(bar_width, 10)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bg := _UiTheme.make_flat_style(_UiTheme.COLOR_BAR_BG, _UiTheme.COLOR_BORDER_DARK, 1, 0)
	var fg := _UiTheme.make_flat_style(fill_color, Color(0, 0, 0, 0), 0, 0)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	row.add_child(bar)

	parent.add_child(row)
	return [row, bar, fg]


func _apply_button_theme(btn: Button, accent: bool = false) -> void:
	var bg_norm: Color = Color(0.28, 0.21, 0.13, 0.96) if accent else _UiTheme.COLOR_JATI_MID
	var bg_hov: Color = Color(0.36, 0.27, 0.16, 0.98) if accent else Color(0.32, 0.24, 0.16, 0.98)
	var bg_prs: Color = Color(0.20, 0.15, 0.09, 0.98)
	var bg_dis: Color = Color(0.15, 0.13, 0.11, 0.78)
	btn.add_theme_stylebox_override("normal", _UiTheme.make_flat_style(bg_norm, _UiTheme.COLOR_EMAS_DIM, 2, 4))
	btn.add_theme_stylebox_override("hover", _UiTheme.make_flat_style(bg_hov, _UiTheme.COLOR_EMAS, 2, 4))
	btn.add_theme_stylebox_override("pressed", _UiTheme.make_flat_style(bg_prs, _UiTheme.COLOR_EMAS, 2, 4))
	btn.add_theme_stylebox_override("disabled", _UiTheme.make_flat_style(bg_dis, Color(0.32, 0.28, 0.22, 0.7), 1, 4))
	btn.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.82, 1.0))
	btn.add_theme_color_override("font_disabled_color", _UiTheme.COLOR_TEXT_MUTED)


func _apply_active_toggle_style(btn: Button, is_active: bool) -> void:
	btn.disabled = is_active
	if is_active:
		btn.add_theme_stylebox_override("disabled", _UiTheme.make_flat_style(Color(0.36, 0.27, 0.12, 0.98), _UiTheme.COLOR_EMAS, 2, 4))
		btn.add_theme_color_override("font_disabled_color", Color(1.0, 0.95, 0.72, 1.0))
	else:
		_apply_button_theme(btn, false)


static func should_show_interact_prompt(bag_open: bool, pause_open: bool, mouse_mode: int, prompt_txt: String) -> bool:
	return (not bag_open) and (not pause_open) and mouse_mode == Input.MOUSE_MODE_CAPTURED and not prompt_txt.is_empty()


func _get_effective_mouse_mode() -> int:
	if _test_mouse_mode >= 0:
		return _test_mouse_mode
	if DisplayServer.get_name() == "headless":
		return Input.MOUSE_MODE_CAPTURED
	return Input.get_mouse_mode()


func _build_ui() -> void:
	_style_slot_idle = _UiTheme.make_nine_patch_style("slot_idle", 4, 4)
	_style_slot_active = _UiTheme.make_nine_patch_style("slot_active", 4, 4)
	_style_slot_hover = _UiTheme.make_nine_patch_style("slot_hover", 4, 4)
	_style_panel_frame = _UiTheme.make_nine_patch_style("panel_frame", 4, 10)
	_style_pill = _UiTheme.make_nine_patch_style("pill_dark", 4, 6)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Outlined pixel crosshair for high contrast over sand/sky/foliage
	var cross_bg_h := ColorRect.new()
	cross_bg_h.color = Color(0.05, 0.04, 0.03, 0.85)
	cross_bg_h.set_anchors_preset(Control.PRESET_CENTER)
	cross_bg_h.offset_left = -8; cross_bg_h.offset_top = -2; cross_bg_h.offset_right = 8; cross_bg_h.offset_bottom = 2
	cross_bg_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cross_bg_h)

	var cross_bg_v := ColorRect.new()
	cross_bg_v.color = Color(0.05, 0.04, 0.03, 0.85)
	cross_bg_v.set_anchors_preset(Control.PRESET_CENTER)
	cross_bg_v.offset_left = -2; cross_bg_v.offset_top = -8; cross_bg_v.offset_right = 2; cross_bg_v.offset_bottom = 8
	cross_bg_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cross_bg_v)

	var cross_h := ColorRect.new()
	cross_h.color = Color(0.98, 0.96, 0.90, 0.96)
	cross_h.set_anchors_preset(Control.PRESET_CENTER)
	cross_h.offset_left = -6; cross_h.offset_top = -1; cross_h.offset_right = 6; cross_h.offset_bottom = 1
	cross_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cross_h)

	var cross_v := ColorRect.new()
	cross_v.color = Color(0.98, 0.96, 0.90, 0.96)
	cross_v.set_anchors_preset(Control.PRESET_CENTER)
	cross_v.offset_left = -1; cross_v.offset_top = -6; cross_v.offset_right = 1; cross_v.offset_bottom = 6
	cross_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cross_v)

	# Crosshair hold-mining progress bar
	_mining_bar = ProgressBar.new()
	_mining_bar.min_value = 0.0
	_mining_bar.max_value = 1.0
	_mining_bar.value = 0.0
	_mining_bar.show_percentage = false
	_mining_bar.set_anchors_preset(Control.PRESET_CENTER)
	_mining_bar.offset_left = -30; _mining_bar.offset_top = 14
	_mining_bar.offset_right = 30; _mining_bar.offset_bottom = 20
	_mining_bar.visible = false
	_mining_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mining_bar.add_theme_stylebox_override("background", _UiTheme.make_flat_style(_UiTheme.COLOR_BAR_BG, _UiTheme.COLOR_BORDER_DARK, 1, 0))
	_mining_bar.add_theme_stylebox_override("fill", _UiTheme.make_flat_style(_UiTheme.COLOR_EMAS, Color(0, 0, 0, 0), 0, 0))
	root.add_child(_mining_bar)

	# Contextual [F] interact prompt below crosshair
	_interact_prompt_panel = PanelContainer.new()
	_interact_prompt_panel.set_anchors_preset(Control.PRESET_CENTER)
	_interact_prompt_panel.offset_left = -140; _interact_prompt_panel.offset_top = 28
	_interact_prompt_panel.offset_right = 140; _interact_prompt_panel.offset_bottom = 54
	_interact_prompt_panel.visible = false
	_interact_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interact_prompt_panel.add_theme_stylebox_override("panel", _style_pill)
	_interact_prompt_label = Label.new()
	_interact_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_interact_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_interact_prompt_label.add_theme_font_size_override("font_size", 12)
	_interact_prompt_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	_interact_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interact_prompt_panel.add_child(_interact_prompt_label)
	root.add_child(_interact_prompt_panel)

	# Clock & Weather pill (top-left)
	_clock_panel = PanelContainer.new()
	_clock_panel.position = Vector2(12, 12)
	_clock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock_panel.add_theme_stylebox_override("panel", _style_pill)
	var cl_row := HBoxContainer.new()
	cl_row.add_theme_constant_override("separation", 6)
	cl_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock_icon = TextureRect.new()
	_clock_icon.texture = _UiTheme.get_texture("pagi")
	_last_clock_icon_key = "pagi"
	_clock_icon.custom_minimum_size = Vector2(16, 16)
	_clock_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_clock_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_clock_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_clock_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl_row.add_child(_clock_icon)
	_clock_label = Label.new()
	_clock_label.text = "Hari 1 • 06:43 (Pagi) • Cerah"
	_clock_label.add_theme_font_size_override("font_size", 13)
	_clock_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	_clock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl_row.add_child(_clock_label)
	_clock_panel.add_child(cl_row)
	root.add_child(_clock_panel)

	# Debug overlay (top-left below clock, F3)
	_debug_panel = PanelContainer.new()
	_debug_panel.position = Vector2(12, 48)
	_debug_panel.visible = false
	_debug_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debug_panel.add_theme_stylebox_override("panel", _style_pill)
	_debug_label = Label.new()
	_debug_label.add_theme_font_size_override("font_size", 12)
	_debug_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	_debug_panel.add_child(_debug_label)
	root.add_child(_debug_panel)

	# Creative badge (top-right, F4)
	_creative_badge = PanelContainer.new()
	_creative_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_creative_badge.offset_left = -246; _creative_badge.offset_top = 12
	_creative_badge.offset_right = -12; _creative_badge.offset_bottom = 42
	_creative_badge.visible = false
	_creative_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_creative_badge.add_theme_stylebox_override("panel", _UiTheme.make_flat_style(Color(0.46, 0.31, 0.08, 0.94), _UiTheme.COLOR_EMAS, 2, 4))
	var cb_lbl := Label.new()
	cb_lbl.text = "F4: MODE KREATIF (Kebal)"
	cb_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cb_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cb_lbl.add_theme_font_size_override("font_size", 12)
	cb_lbl.add_theme_color_override("font_color", Color(1.0, 0.93, 0.68, 1.0))
	_creative_badge.add_child(cb_lbl)
	root.add_child(_creative_badge)

	# Framed Nusantara hint card (top-center below top bar, visible only while mouse unlocked)
	_hint_label = Label.new()
	_hint_label.text = "Klik: Main  •  E: Tas & Tempa  •  F: Interaksi  •  Esc: Pause"
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hint_label.offset_left = -290; _hint_label.offset_top = 48
	_hint_label.offset_right = 290; _hint_label.offset_bottom = 74
	_hint_label.add_theme_font_size_override("font_size", 12)
	_hint_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	_hint_label.add_theme_stylebox_override("normal", _style_pill)
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hint_label)

	# Unified survival warning banner (top-center below hint)
	_warning_banner = PanelContainer.new()
	_warning_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_warning_banner.offset_left = -220; _warning_banner.offset_top = 80
	_warning_banner.offset_right = 220; _warning_banner.offset_bottom = 112
	_warning_banner.visible = false
	_warning_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warning_banner.add_theme_stylebox_override("panel", _UiTheme.make_flat_style(Color(0.68, 0.16, 0.08, 0.94), _UiTheme.COLOR_EMAS, 2, 4))
	_warning_label = Label.new()
	_warning_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_warning_label.add_theme_font_size_override("font_size", 13)
	_warning_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	_warning_banner.add_child(_warning_label)
	root.add_child(_warning_banner)

	# Symmetric 5-stat survival bar strip right above hotbar (offset_bottom = -92 <= -90)
	_stats_panel = PanelContainer.new()
	_stats_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_stats_panel.offset_left = -238; _stats_panel.offset_top = -150
	_stats_panel.offset_right = 238; _stats_panel.offset_bottom = -92
	_stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_panel.add_theme_stylebox_override("panel", _UiTheme.make_nine_patch_style("pill_dark", 4, 5))

	var s_hbox := HBoxContainer.new()
	s_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	s_hbox.add_theme_constant_override("separation", 14)
	s_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_panel.add_child(s_hbox)

	var left_col := VBoxContainer.new()
	left_col.add_theme_constant_override("separation", 3)
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s_hbox.add_child(left_col)

	_hp_bar = _make_icon_bar(left_col, "hp", Color(0.86, 0.22, 0.22), 160.0)[1]
	_hunger_bar = _make_icon_bar(left_col, "lapar", Color(0.86, 0.56, 0.20), 160.0)[1]
	_thirst_bar = _make_icon_bar(left_col, "haus", Color(0.22, 0.68, 0.88), 160.0)[1]

	var right_col := VBoxContainer.new()
	right_col.alignment = BoxContainer.ALIGNMENT_CENTER
	right_col.add_theme_constant_override("separation", 6)
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s_hbox.add_child(right_col)

	var temp_triple := _make_icon_bar(right_col, "suhu", Color(0.36, 0.78, 0.44), 108.0)
	var temp_row: HBoxContainer = temp_triple[0]
	_temp_bar = temp_triple[1]
	_temp_fill_style = temp_triple[2]
	_temp_label = Label.new()
	_temp_label.text = "Nyaman"
	_temp_label.custom_minimum_size = Vector2(56, 14)
	_temp_label.add_theme_font_size_override("font_size", 11)
	_temp_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	_temp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	temp_row.add_child(_temp_label)

	_stamina_bar = _make_icon_bar(right_col, "stamina", Color(0.82, 0.88, 0.28), 169.0)[1]
	root.add_child(_stats_panel)

	# Aggregated toast pill feed (bottom-right)
	_toast_box = VBoxContainer.new()
	_toast_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_toast_box.offset_left = -310; _toast_box.offset_top = -260
	_toast_box.offset_right = -14; _toast_box.offset_bottom = -94
	_toast_box.alignment = BoxContainer.ALIGNMENT_END
	_toast_box.add_theme_constant_override("separation", 4)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toast_box)

	# Fading active item title above survival bars
	_active_block_label = Label.new()
	_active_block_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_active_block_label.offset_top = -176; _active_block_label.offset_bottom = -152
	_active_block_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_active_block_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_active_block_label.add_theme_font_size_override("font_size", 15)
	_active_block_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	_active_block_label.add_theme_color_override("font_outline_color", _UiTheme.COLOR_BORDER_DARK)
	_active_block_label.add_theme_constant_override("outline_size", 3)
	_active_block_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_active_block_label)

	# Minecraft-style square 52x52 hotbar (bottom center)
	var bottom_box := VBoxContainer.new()
	bottom_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_box.offset_top = -80; bottom_box.offset_bottom = -14
	bottom_box.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom_box)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 6)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_box.add_child(hbox)

	for i in range(8):
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(52, 52)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var cell := Control.new()
		cell.custom_minimum_size = Vector2(44, 44)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(cell)

		var icon := TextureRect.new()
		icon.position = Vector2(6, 6)
		icon.size = Vector2(32, 32)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.visible = false
		cell.add_child(icon)

		var hk := Label.new()
		hk.text = str(i + 1)
		hk.position = Vector2(1, -1)
		hk.add_theme_font_size_override("font_size", 10)
		hk.add_theme_color_override("font_color", _UiTheme.COLOR_EMAS_DIM)
		hk.add_theme_color_override("font_outline_color", _UiTheme.COLOR_BORDER_DARK)
		hk.add_theme_constant_override("outline_size", 2)
		hk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(hk)

		var lbl := Label.new()
		lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		lbl.offset_right = -1; lbl.offset_bottom = 1
		lbl.clip_text = true
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
		lbl.add_theme_color_override("font_outline_color", _UiTheme.COLOR_BORDER_DARK)
		lbl.add_theme_constant_override("outline_size", 3)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(lbl)

		hbox.add_child(panel)
		_slot_panels.append(panel)
		_slot_icons.append(icon)
		_slot_labels.append(lbl)

	_build_unified_bag_panel(root)
	_build_pause_panel(root)


func _build_unified_bag_panel(root: Control) -> void:
	# Strictly clears hotbar at 1152x648 (center 324 + 200 = 524 < 556).
	_bag_panel = PanelContainer.new()
	_bag_panel.set_anchors_preset(Control.PRESET_CENTER)
	_bag_panel.offset_left = -415; _bag_panel.offset_top = -260
	_bag_panel.offset_right = 415; _bag_panel.offset_bottom = 200
	_bag_panel.visible = false
	_bag_panel.add_theme_stylebox_override("panel", _style_panel_frame)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 6)
	_bag_panel.add_child(main_vbox)

	# Tab Bar
	var tab_bar := HBoxContainer.new()
	tab_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_bar.add_theme_constant_override("separation", 8)
	var tab_names: Array[String] = ["1. Tas", "2. Craft & Tempa", "3. Equipment & Skill"]
	for i in range(tab_names.size()):
		var tbtn := Button.new()
		tbtn.text = tab_names[i]
		tbtn.focus_mode = Control.FOCUS_NONE
		tbtn.custom_minimum_size = Vector2(210, 30)
		tbtn.add_theme_font_size_override("font_size", 13)
		_apply_button_theme(tbtn, true)
		tbtn.pressed.connect(set_bag_tab.bind(i))
		tab_bar.add_child(tbtn)
		_tab_buttons.append(tbtn)
	main_vbox.add_child(tab_bar)

	# --- TAB 0: TAS ---
	var tab_bag := VBoxContainer.new()
	tab_bag.add_theme_constant_override("separation", 6)
	var bag_hint := Label.new()
	bag_hint.text = "Arahkan kursor untuk detail • Klik alat/armor langsung pasang • Klik 2 slot untuk tukar"
	bag_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bag_hint.add_theme_font_size_override("font_size", 12)
	bag_hint.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_MUTED)
	tab_bag.add_child(bag_hint)

	var storage_center := CenterContainer.new()
	var storage_grid := GridContainer.new()
	storage_grid.columns = 8
	storage_grid.add_theme_constant_override("h_separation", 6)
	storage_grid.add_theme_constant_override("v_separation", 6)
	storage_center.add_child(storage_grid)
	tab_bag.add_child(storage_center)

	var sep_center := CenterContainer.new()
	var sep_bar := ColorRect.new()
	sep_bar.custom_minimum_size = Vector2(426, 2)
	sep_bar.color = _UiTheme.COLOR_EMAS_DIM
	sep_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sep_center.add_child(sep_bar)
	tab_bag.add_child(sep_center)

	var hb_center := CenterContainer.new()
	var hb_grid := GridContainer.new()
	hb_grid.columns = 8
	hb_grid.add_theme_constant_override("h_separation", 6)
	hb_grid.add_theme_constant_override("v_separation", 6)
	hb_center.add_child(hb_grid)
	tab_bag.add_child(hb_center)

	_bag_buttons.resize(32)
	_bag_count_labels.resize(32)
	for s_idx in range(8, 32):
		_create_bag_slot_button(storage_grid, s_idx)
	for s_idx in range(0, 8):
		_create_bag_slot_button(hb_grid, s_idx)

	_creative_section = VBoxContainer.new()
	_creative_section.visible = false
	_creative_section.add_theme_constant_override("separation", 4)
	var cat_title := Label.new()
	cat_title.text = "Katalog Kreatif Nusantara (Klik untuk taruh di slot hotbar aktif)"
	cat_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cat_title.add_theme_font_size_override("font_size", 11)
	cat_title.add_theme_color_override("font_color", _UiTheme.COLOR_EMAS)
	_creative_section.add_child(cat_title)

	var cat_scroll := ScrollContainer.new()
	cat_scroll.custom_minimum_size = Vector2(780, 102)
	var cat_grid := GridContainer.new()
	cat_grid.columns = 8
	cat_grid.add_theme_constant_override("h_separation", 4)
	cat_grid.add_theme_constant_override("v_separation", 4)
	for bid in _Blocks.all_creative_items():
		var cbtn := Button.new()
		cbtn.custom_minimum_size = Vector2(92, 28)
		cbtn.clip_text = true
		cbtn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cbtn.icon = _Assets.get_item_icon(bid)
		cbtn.expand_icon = true
		cbtn.add_theme_constant_override("icon_max_width", 16)
		cbtn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cbtn.focus_mode = Control.FOCUS_NONE
		cbtn.text = _Blocks.get_name_id(bid)
		cbtn.add_theme_font_size_override("font_size", 10)
		_apply_button_theme(cbtn, false)
		cbtn.pressed.connect(_on_creative_pick.bind(bid))
		cbtn.mouse_entered.connect(_on_creative_item_hover.bind(bid))
		cbtn.mouse_exited.connect(_hide_tooltip)
		cat_grid.add_child(cbtn)
	cat_scroll.add_child(cat_grid)
	_creative_section.add_child(cat_scroll)
	tab_bag.add_child(_creative_section)
	main_vbox.add_child(tab_bag)
	_tab_contents.append(tab_bag)

	# --- TAB 1: CRAFT & TEMPA ---
	var tab_craft := VBoxContainer.new()
	tab_craft.visible = false
	tab_craft.add_theme_constant_override("separation", 6)

	var craft_top := HBoxContainer.new()
	craft_top.add_theme_constant_override("separation", 12)
	_forge_status_label = Label.new()
	_forge_status_label.text = "Mode: Kerajinan Tangan"
	_forge_status_label.add_theme_font_size_override("font_size", 12)
	craft_top.add_child(_forge_status_label)

	_catalyst_check = CheckBox.new()
	_catalyst_check.text = "Katalis Batu Pusaka (+Langka/Pusaka)"
	_catalyst_check.focus_mode = Control.FOCUS_NONE
	_catalyst_check.add_theme_font_size_override("font_size", 12)
	_catalyst_check.add_theme_color_override("font_color", _UiTheme.COLOR_EMAS)
	_catalyst_check.toggled.connect(func(_v: bool) -> void: _refresh_craft_list())
	craft_top.add_child(_catalyst_check)
	tab_craft.add_child(craft_top)

	var filter_bar := HBoxContainer.new()
	filter_bar.add_theme_constant_override("separation", 6)
	var filter_defs: Array = [
		["all", "Semua"],
		["craftable", "Bisa Dibuat"],
		["hand", "Tangan"],
		["forge", "Tempa"],
	]
	for fdef in filter_defs:
		var fkey: String = fdef[0]
		var fbtn := Button.new()
		fbtn.text = fdef[1]
		fbtn.focus_mode = Control.FOCUS_NONE
		fbtn.custom_minimum_size = Vector2(110, 26)
		fbtn.add_theme_font_size_override("font_size", 11)
		_apply_button_theme(fbtn, false)
		fbtn.pressed.connect(set_craft_filter.bind(fkey))
		filter_bar.add_child(fbtn)
		_craft_filter_buttons[fkey] = fbtn
	tab_craft.add_child(filter_bar)

	var r_scroll := ScrollContainer.new()
	r_scroll.custom_minimum_size = Vector2(785, 304)
	var r_vbox := VBoxContainer.new()
	r_vbox.add_theme_constant_override("separation", 4)
	r_scroll.add_child(r_vbox)
	for rec in _Recipes.get_all_recipes():
		var row_panel := PanelContainer.new()
		row_panel.add_theme_stylebox_override("panel", _UiTheme.make_flat_style(Color(0.14, 0.11, 0.08, 0.88), Color(0.32, 0.25, 0.16, 0.8), 1, 4))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row_panel.add_child(row)

		var icon_rect := TextureRect.new()
		icon_rect.custom_minimum_size = Vector2(26, 26)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_rect.texture = _Assets.get_item_icon(int(rec.output_id))
		row.add_child(icon_rect)

		var name_lbl := Label.new()
		name_lbl.custom_minimum_size = Vector2(195, 26)
		name_lbl.clip_text = true
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 12)
		name_lbl.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
		row.add_child(name_lbl)

		var ing_box := HBoxContainer.new()
		ing_box.custom_minimum_size = Vector2(395, 26)
		ing_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ing_box.add_theme_constant_override("separation", 8)
		row.add_child(ing_box)

		var cbtn := Button.new()
		cbtn.custom_minimum_size = Vector2(96, 26)
		cbtn.focus_mode = Control.FOCUS_NONE
		cbtn.text = "Tempa" if bool(rec.requires_forge) else "Buat"
		cbtn.add_theme_font_size_override("font_size", 12)
		_apply_button_theme(cbtn, bool(rec.requires_forge))
		cbtn.pressed.connect(_on_craft_recipe_pressed.bind(str(rec.id)))
		row.add_child(cbtn)

		r_vbox.add_child(row_panel)
		_recipe_rows.append({"recipe": rec, "row_node": row_panel, "icon": icon_rect, "name_lbl": name_lbl, "ing_box": ing_box, "btn": cbtn})
	tab_craft.add_child(r_scroll)
	main_vbox.add_child(tab_craft)
	_tab_contents.append(tab_craft)

	# --- TAB 2: EQUIPMENT & SKILL ---
	var tab_eq := VBoxContainer.new()
	tab_eq.visible = false
	tab_eq.add_theme_constant_override("separation", 8)

	var eq_title := Label.new()
	eq_title.text = "Slot Equipment Aktif (Klik slot terisi untuk melepas ke Tas)"
	eq_title.add_theme_font_size_override("font_size", 13)
	eq_title.add_theme_color_override("font_color", _UiTheme.COLOR_EMAS)
	tab_eq.add_child(eq_title)

	var eq_grid := GridContainer.new()
	eq_grid.columns = 2
	eq_grid.add_theme_constant_override("h_separation", 12)
	eq_grid.add_theme_constant_override("v_separation", 8)
	var eq_meta: Array = [
		["pickaxe", "Beliung (Tambang)"],
		["axe", "Kapak (Tebang)"],
		["head", "Kepala"],
		["body", "Badan"],
	]
	for pair in eq_meta:
		var key: String = pair[0]
		var box := VBoxContainer.new()
		box.custom_minimum_size = Vector2(375, 58)
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(370, 34)
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.expand_icon = true
		btn.add_theme_constant_override("icon_max_width", 22)
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		btn.add_theme_font_size_override("font_size", 12)
		_apply_button_theme(btn, false)
		btn.pressed.connect(_on_unequip_pressed.bind(key))
		btn.mouse_entered.connect(_on_equip_slot_hover.bind(key))
		btn.mouse_exited.connect(_hide_tooltip)
		box.add_child(btn)
		var dlbl := Label.new()
		dlbl.add_theme_font_size_override("font_size", 11)
		dlbl.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_MUTED)
		box.add_child(dlbl)
		eq_grid.add_child(box)
		_equip_buttons[key] = btn
		_equip_desc_labels[key] = dlbl
	tab_eq.add_child(eq_grid)

	var sum_panel := PanelContainer.new()
	sum_panel.add_theme_stylebox_override("panel", _style_pill)
	_equip_summary_label = Label.new()
	_equip_summary_label.text = "Stat Aktif: Tambang 1.0x • Tebang 1.0x • Tahan Panas +0 • Tahan Dingin +0 • Hujan 0%"
	_equip_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_equip_summary_label.add_theme_font_size_override("font_size", 11)
	_equip_summary_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	sum_panel.add_child(_equip_summary_label)
	tab_eq.add_child(sum_panel)

	var sk_title := Label.new()
	sk_title.text = "Skill Nusantara (Lv 1–10: +5% cepat, -3% stamina/Lv, +10% bonus drop tiap 3 Lv)"
	sk_title.add_theme_font_size_override("font_size", 12)
	sk_title.add_theme_color_override("font_color", _UiTheme.COLOR_EMAS)
	tab_eq.add_child(sk_title)

	for sid in [_Skills.SKILL_MENAMBANG, _Skills.SKILL_MENEBANG, _Skills.SKILL_BERTARUNG]:
		var srow := HBoxContainer.new()
		srow.add_theme_constant_override("separation", 10)
		var slbl := Label.new()
		slbl.custom_minimum_size = Vector2(460, 22)
		slbl.add_theme_font_size_override("font_size", 12)
		slbl.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
		srow.add_child(slbl)
		var sbar := ProgressBar.new()
		sbar.custom_minimum_size = Vector2(280, 14)
		sbar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sbar.show_percentage = false
		var sfill := _UiTheme.make_flat_style(_UiTheme.COLOR_BAMBU, Color(0, 0, 0, 0), 0, 0)
		sbar.add_theme_stylebox_override("background", _UiTheme.make_flat_style(_UiTheme.COLOR_BAR_BG, _UiTheme.COLOR_EMAS_DIM, 1, 0))
		sbar.add_theme_stylebox_override("fill", sfill)
		srow.add_child(sbar)
		tab_eq.add_child(srow)
		_skill_labels[sid] = slbl
		_skill_bars[sid] = sbar
		_skill_fill_styles[sid] = sfill

	main_vbox.add_child(tab_eq)
	_tab_contents.append(tab_eq)

	root.add_child(_bag_panel)

	# Floating hover tooltip (clamped to viewport, hidden on tab switch/close)
	_tooltip_panel = PanelContainer.new()
	_tooltip_panel.top_level = true
	_tooltip_panel.z_index = 100
	_tooltip_panel.visible = false
	_tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_panel.add_theme_stylebox_override("panel", _UiTheme.make_nine_patch_style("panel_frame", 4, 8))
	_tooltip_label = Label.new()
	_tooltip_label.add_theme_font_size_override("font_size", 12)
	_tooltip_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	_tooltip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_panel.add_child(_tooltip_label)
	root.add_child(_tooltip_panel)


func _create_bag_slot_button(parent: GridContainer, s_idx: int) -> void:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(48, 48)
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.expand_icon = true
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	btn.add_theme_constant_override("icon_max_width", 30)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = ""
	btn.add_theme_stylebox_override("normal", _style_slot_idle)
	btn.add_theme_stylebox_override("hover", _style_slot_hover)
	btn.add_theme_stylebox_override("pressed", _style_slot_active)
	btn.pressed.connect(_on_bag_slot_pressed.bind(s_idx))
	btn.mouse_entered.connect(_on_bag_slot_hover.bind(s_idx))
	btn.mouse_exited.connect(_hide_tooltip)

	if s_idx < 8:
		var hk := Label.new()
		hk.text = str(s_idx + 1)
		hk.position = Vector2(3, 1)
		hk.add_theme_font_size_override("font_size", 9)
		hk.add_theme_color_override("font_color", _UiTheme.COLOR_EMAS_DIM)
		hk.add_theme_color_override("font_outline_color", _UiTheme.COLOR_BORDER_DARK)
		hk.add_theme_constant_override("outline_size", 2)
		hk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(hk)

	var cnt_lbl := Label.new()
	cnt_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	cnt_lbl.offset_right = -3; cnt_lbl.offset_bottom = -1
	cnt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cnt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	cnt_lbl.add_theme_font_size_override("font_size", 11)
	cnt_lbl.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	cnt_lbl.add_theme_color_override("font_outline_color", _UiTheme.COLOR_BORDER_DARK)
	cnt_lbl.add_theme_constant_override("outline_size", 3)
	cnt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(cnt_lbl)

	parent.add_child(btn)
	_bag_buttons[s_idx] = btn
	_bag_count_labels[s_idx] = cnt_lbl


func _build_pause_panel(root: Control) -> void:
	_pause_panel = PanelContainer.new()
	_pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	_pause_panel.offset_left = -195; _pause_panel.offset_top = -215
	_pause_panel.offset_right = 195; _pause_panel.offset_bottom = 215
	_pause_panel.visible = false
	_pause_panel.add_theme_stylebox_override("panel", _UiTheme.make_nine_patch_style("panel_frame", 4, 14))

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	_pause_panel.add_child(pv)

	var ptitle := Label.new()
	ptitle.text = "Menu Pause — OurCraft v1"
	ptitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ptitle.add_theme_font_size_override("font_size", 16)
	ptitle.add_theme_color_override("font_color", _UiTheme.COLOR_EMAS)
	pv.add_child(ptitle)

	var btn_resume := Button.new()
	btn_resume.text = "Lanjutkan Bermain"
	btn_resume.focus_mode = Control.FOCUS_NONE
	btn_resume.custom_minimum_size = Vector2(340, 34)
	_apply_button_theme(btn_resume, true)
	btn_resume.pressed.connect(func() -> void: set_pause_open(false))
	pv.add_child(btn_resume)

	var btn_save := Button.new()
	btn_save.text = "Simpan Dunia (Manual)"
	btn_save.focus_mode = Control.FOCUS_NONE
	btn_save.custom_minimum_size = Vector2(340, 34)
	_apply_button_theme(btn_save, false)
	btn_save.pressed.connect(func() -> void: save_requested.emit())
	pv.add_child(btn_save)

	var btn_load := Button.new()
	btn_load.text = "Muat Dunia Tersimpan"
	btn_load.focus_mode = Control.FOCUS_NONE
	btn_load.custom_minimum_size = Vector2(340, 34)
	_apply_button_theme(btn_load, false)
	btn_load.pressed.connect(func() -> void:
		load_requested.emit()
		set_pause_open(false)
	)
	pv.add_child(btn_load)

	var btn_new := Button.new()
	btn_new.text = "Dunia Baru (Seed Acak)"
	btn_new.focus_mode = Control.FOCUS_NONE
	btn_new.custom_minimum_size = Vector2(340, 34)
	_apply_button_theme(btn_new, false)
	btn_new.pressed.connect(func() -> void:
		new_world_requested.emit()
		set_pause_open(false)
	)
	pv.add_child(btn_new)

	# Render Distance 3-8 slider
	_rd_value_label = Label.new()
	_rd_value_label.text = "Jarak Pandang: 5 chunk"
	_rd_value_label.add_theme_font_size_override("font_size", 12)
	_rd_value_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	pv.add_child(_rd_value_label)

	_rd_slider = HSlider.new()
	_rd_slider.min_value = 3
	_rd_slider.max_value = 8
	_rd_slider.step = 1
	_rd_slider.value = 5
	_rd_slider.focus_mode = Control.FOCUS_NONE
	_rd_slider.value_changed.connect(_on_rd_slider_changed)
	pv.add_child(_rd_slider)

	# Audio Volume + Mute
	_vol_value_label = Label.new()
	_vol_value_label.text = "Volume Audio: 80%"
	_vol_value_label.add_theme_font_size_override("font_size", 12)
	_vol_value_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	pv.add_child(_vol_value_label)

	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 1.0
	_vol_slider.step = 0.05
	_vol_slider.value = 0.8
	_vol_slider.focus_mode = Control.FOCUS_NONE
	_vol_slider.value_changed.connect(_on_vol_slider_changed)
	pv.add_child(_vol_slider)

	_mute_check = CheckBox.new()
	_mute_check.text = "Bisukan Audio"
	_mute_check.focus_mode = Control.FOCUS_NONE
	_mute_check.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	_mute_check.toggled.connect(_on_mute_toggled)
	pv.add_child(_mute_check)

	var btn_quit := Button.new()
	btn_quit.text = "Keluar Game"
	btn_quit.focus_mode = Control.FOCUS_NONE
	btn_quit.custom_minimum_size = Vector2(340, 34)
	_apply_button_theme(btn_quit, false)
	btn_quit.pressed.connect(func() -> void: quit_requested.emit())
	pv.add_child(btn_quit)

	root.add_child(_pause_panel)


func show_toast_message(msg: String) -> void:
	_push_text_toast("msg_%d" % Time.get_ticks_msec(), msg)


func is_bag_open() -> bool:
	return _bag_open


func is_pause_open() -> bool:
	return _pause_open


func get_bag_tab() -> int:
	return _active_tab


func is_forge_mode() -> bool:
	if _forced_forge_mode:
		return true
	if interactor != null and interactor.has_method("is_near_forge"):
		return bool(interactor.is_near_forge())
	return false


func set_bag_tab(tab_idx: int) -> void:
	_active_tab = clampi(tab_idx, 0, _tab_contents.size() - 1)
	_swap_source = -1
	_hide_tooltip()
	for i in range(_tab_contents.size()):
		_tab_contents[i].visible = (i == _active_tab)
	for i in range(_tab_buttons.size()):
		_apply_active_toggle_style(_tab_buttons[i], i == _active_tab)
	_refresh_all_panels()


func set_craft_filter(mode: String) -> void:
	if mode != "all" and mode != "craftable" and mode != "hand" and mode != "forge":
		mode = "all"
	_craft_filter = mode
	for fkey in _craft_filter_buttons.keys():
		_apply_active_toggle_style(_craft_filter_buttons[fkey], fkey == _craft_filter)
	_refresh_craft_list()


func _hide_tooltip() -> void:
	if _tooltip_panel != null:
		_tooltip_panel.visible = false
	if _tooltip_label != null:
		_tooltip_label.text = ""


func _get_viewport_size() -> Vector2:
	var vp := get_viewport()
	if vp != null:
		var sz: Vector2 = vp.get_visible_rect().size
		if sz.x > 1.0 and sz.y > 1.0:
			return sz
	return Vector2(1152.0, 648.0)


func _position_tooltip(anchor_pos: Vector2) -> void:
	if _tooltip_panel == null:
		return
	var vp: Vector2 = _get_viewport_size()
	var sz: Vector2 = _tooltip_panel.get_combined_minimum_size()
	if sz.x < 40.0 or sz.y < 20.0:
		var line_cnt: int = maxi(1, _tooltip_label.text.count("\n") + 1) if _tooltip_label != null else 1
		sz = Vector2(240.0, float(line_cnt * 18 + 20))
	var px: float = anchor_pos.x + 14.0
	var py: float = anchor_pos.y + 14.0
	if px + sz.x > vp.x - 8.0:
		px = vp.x - sz.x - 8.0
	if py + sz.y > vp.y - 8.0:
		py = vp.y - sz.y - 8.0
	_tooltip_panel.position = Vector2(maxf(8.0, px), maxf(8.0, py))
	_tooltip_panel.size = sz


func _show_tooltip_item(item_id: int, rarity: int, passive_id: int, count: int, anchor_pos: Vector2) -> void:
	if _tooltip_panel == null or _tooltip_label == null or item_id == _Blocks.UDARA:
		_hide_tooltip()
		return
	var is_creative: bool = inventory != null and bool(inventory.creative_mode)
	var txt: String = _UiTheme.build_item_tooltip_text(item_id, rarity, passive_id, count, is_creative)
	if txt.is_empty():
		_hide_tooltip()
		return
	_tooltip_label.text = txt
	_tooltip_panel.visible = true
	_position_tooltip(anchor_pos)


func _on_bag_slot_hover(slot_idx: int) -> void:
	if not _bag_open or inventory == null:
		return
	var s: Dictionary = inventory.get_slot(slot_idx)
	var bid: int = int(s.get("block_id", _Blocks.UDARA))
	if bid == _Blocks.UDARA:
		_hide_tooltip()
		return
	var vp := get_viewport()
	var mpos: Vector2 = vp.get_mouse_position() if vp != null else Vector2(200.0, 200.0)
	_show_tooltip_item(bid, int(s.get("rarity", 0)), int(s.get("passive_id", 0)), int(s.get("count", 1)), mpos)


func _on_creative_item_hover(block_id: int) -> void:
	if not _bag_open:
		return
	var vp := get_viewport()
	var mpos: Vector2 = vp.get_mouse_position() if vp != null else Vector2(200.0, 200.0)
	_show_tooltip_item(block_id, 0, 0, 1, mpos)


func _on_equip_slot_hover(equip_key: String) -> void:
	if not _bag_open or inventory == null or not inventory.has_method("get_equipment"):
		return
	var eq: Dictionary = inventory.get_equipment(equip_key)
	var bid: int = int(eq.get("block_id", _Blocks.UDARA))
	if bid == _Blocks.UDARA:
		_hide_tooltip()
		return
	var vp := get_viewport()
	var mpos: Vector2 = vp.get_mouse_position() if vp != null else Vector2(200.0, 200.0)
	_show_tooltip_item(bid, int(eq.get("rarity", 0)), int(eq.get("passive_id", 0)), 1, mpos)


func open_forge_panel() -> void:
	_forced_forge_mode = true
	if _pause_open:
		_pause_open = false
		if _pause_panel != null:
			_pause_panel.visible = false
	_set_bag_open(true)
	set_bag_tab(1)


func set_pause_open(open: bool) -> void:
	if open:
		_hide_tooltip()
	if open and _bag_open:
		_bag_open = false
		_forced_forge_mode = false
		if _bag_panel != null:
			_bag_panel.visible = false
	_pause_open = open
	if _pause_panel != null:
		_pause_panel.visible = open
	_set_tree_paused(open)
	if open:
		_refresh_pause_controls()
	_sync_ui_cursor_state()


func _set_bag_open(open: bool) -> void:
	if open and _pause_open:
		_pause_open = false
		if _pause_panel != null:
			_pause_panel.visible = false
	_bag_open = open
	if not open:
		_forced_forge_mode = false
		_hide_tooltip()
	_swap_source = -1
	if _bag_panel != null:
		_bag_panel.visible = open
	_sync_ui_cursor_state()
	if open:
		set_bag_tab(_active_tab)
	else:
		_refresh_slots()


func _sync_ui_cursor_state() -> void:
	var any_open: bool = _bag_open or _pause_open
	if player_body != null:
		player_body.ui_open = any_open
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if any_open else Input.MOUSE_MODE_CAPTURED)


func handle_escape_key() -> void:
	if _bag_open:
		_set_bag_open(false)
	else:
		set_pause_open(not _pause_open)


func _refresh_pause_controls() -> void:
	if _rd_slider != null and chunk_manager != null:
		var rd: int = clampi(int(chunk_manager.render_distance), 3, 8)
		_rd_slider.set_value_no_signal(rd)
		_rd_value_label.text = "Jarak Pandang: %d chunk" % rd
	if _vol_slider != null and audio_manager != null:
		var v: float = float(audio_manager.master_volume)
		_vol_slider.set_value_no_signal(v)
		_vol_value_label.text = "Volume Audio: %d%%" % int(round(v * 100.0))
	if _mute_check != null and audio_manager != null:
		_mute_check.set_pressed_no_signal(bool(audio_manager.muted))


func _on_rd_slider_changed(val: float) -> void:
	var rd: int = clampi(int(round(val)), 3, 8)
	if _rd_value_label != null:
		_rd_value_label.text = "Jarak Pandang: %d chunk" % rd
	if chunk_manager != null and chunk_manager.has_method("set_render_distance"):
		chunk_manager.set_render_distance(rd)


func _on_vol_slider_changed(val: float) -> void:
	if _vol_value_label != null:
		_vol_value_label.text = "Volume Audio: %d%%" % int(round(val * 100.0))
	if audio_manager != null and audio_manager.has_method("set_volume"):
		audio_manager.set_volume(val)


func _on_mute_toggled(pressed: bool) -> void:
	if audio_manager != null and audio_manager.has_method("set_muted"):
		audio_manager.set_muted(pressed)


func _on_craft_recipe_pressed(recipe_id: String) -> void:
	if inventory == null:
		return
	var at_forge: bool = is_forge_mode()
	var use_cat: bool = at_forge and _catalyst_check != null and _catalyst_check.button_pressed
	var res: Dictionary = _Recipes.craft(recipe_id, inventory, skill_system, at_forge, use_cat)
	_push_text_toast("craft", str(res.message))
	if bool(res.ok) and audio_manager != null and audio_manager.has_method("play_craft"):
		audio_manager.play_craft(int(res.rarity) >= _Items.RARITY_LANGKA)
	_refresh_all_panels()


func _on_bag_slot_pressed(slot_idx: int) -> void:
	if inventory == null:
		return
	_hide_tooltip()
	if _swap_source < 0:
		var s: Dictionary = inventory.get_slot(slot_idx)
		if _Items.is_gear(int(s.block_id)):
			if inventory.equip_from_slot(slot_idx):
				_push_text_toast("equip", "Dipasang: %s" % _Items.get_display_name(int(s.block_id), int(s.rarity)))
				_refresh_all_panels()
				return
		_swap_source = slot_idx
		_refresh_slots()
	else:
		if _swap_source != slot_idx:
			inventory.swap_slots(_swap_source, slot_idx)
		_swap_source = -1
		_refresh_slots()


func _on_unequip_pressed(equip_key: String) -> void:
	if inventory == null:
		return
	_hide_tooltip()
	var eq: Dictionary = inventory.get_equipment(equip_key)
	if int(eq.block_id) == _Blocks.UDARA:
		return
	if inventory.unequip_slot(equip_key):
		_push_text_toast("equip", "Dilepas: %s" % _Items.get_item_name(int(eq.block_id)))
	_refresh_all_panels()


func _on_creative_pick(block_id: int) -> void:
	if inventory == null or not inventory.creative_mode:
		return
	inventory.set_slot_creative(_selected_hotbar, block_id)
	_refresh_slots()


func _on_slot_changed(slot_index: int, _block_id: int) -> void:
	_selected_hotbar = slot_index
	_refresh_slots()


func _trigger_active_label_fade() -> void:
	_active_label_timer = ACTIVE_HOLD_SEC + ACTIVE_FADE_SEC
	if _active_block_label != null:
		_active_block_label.modulate.a = 1.0


func _on_creative_toggled(enabled: bool) -> void:
	_hide_tooltip()
	if _creative_badge != null:
		_creative_badge.visible = enabled
	if _creative_section != null:
		_creative_section.visible = enabled
	_push_text_toast("mode", "Mode Kreatif AKTIF (Kebal Survival • E: Katalog)" if enabled else "Mode Survival AKTIF")
	_refresh_all_panels()
	_refresh_survival_bars()


func _on_warning_changed(warning_text: String) -> void:
	if _warning_banner == null or _warning_label == null:
		return
	_warning_label.text = warning_text
	_warning_banner.visible = not warning_text.is_empty()


func _on_item_added(block_id: int, count: int) -> void:
	var key: String = "item_%d" % block_id
	var label_name: String = _Items.get_item_name(block_id)
	for t in _toasts:
		if t.key == key:
			t.count = int(t.count) + count
			t.ttl = 2.2
			t.label.text = "+%d %s" % [int(t.count), label_name]
			return
	_push_toast_entry(key, block_id, count, "+%d %s" % [count, label_name])


func _on_inventory_full(block_id: int, dropped_count: int) -> void:
	_push_text_toast("inv_full", "Tas penuh! +%d %s tidak tertampung" % [dropped_count, _Items.get_item_name(block_id)])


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
	var pill := PanelContainer.new()
	pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", _style_pill if _style_pill != null else _UiTheme.make_nine_patch_style("pill_dark", 4, 6))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(row)

	if block_id != 0:
		var ico_tex: Texture2D = _Assets.get_item_icon(block_id)
		if ico_tex != null:
			var ico := TextureRect.new()
			ico.texture = ico_tex
			ico.custom_minimum_size = Vector2(16, 16)
			ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(ico)

	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)

	_toast_box.add_child(pill)
	_toasts.append({"key": key, "block_id": block_id, "count": count, "ttl": 2.4, "label": lbl, "panel": pill})
	while _toasts.size() > 6:
		var old: Dictionary = _toasts.pop_front()
		if is_instance_valid(old.panel):
			old.panel.queue_free()


func _refresh_all_panels() -> void:
	_hide_tooltip()
	_refresh_slots()
	if _bag_open and _active_tab == 1:
		_refresh_craft_list()
	elif _bag_open and _active_tab == 2:
		_refresh_equipment_and_skills()


func _refresh_survival_bars() -> void:
	if survival_stats == null or _stats_panel == null:
		return
	var is_creative: bool = bool(survival_stats.creative_mode)
	_stats_panel.modulate = Color(1, 1, 1, 0.45) if is_creative else Color(1, 1, 1, 1.0)
	_hp_bar.value = float(survival_stats.hp)
	_hunger_bar.value = float(survival_stats.hunger)
	_thirst_bar.value = float(survival_stats.thirst)
	var temp_val: float = float(survival_stats.temperature)
	_temp_bar.value = temp_val
	if _temp_fill_style != null:
		_temp_fill_style.bg_color = compute_temp_bar_color(temp_val)
	_stamina_bar.value = float(survival_stats.stamina)
	if _temp_label != null:
		_temp_label.text = survival_stats.get_temp_status_id()


func _refresh_slots() -> void:
	var is_creative: bool = inventory != null and bool(inventory.creative_mode)
	if _creative_badge != null:
		_creative_badge.visible = is_creative
	if _creative_section != null:
		_creative_section.visible = is_creative

	for i in range(_slot_panels.size()):
		var bid: int = _Blocks.UDARA
		var cnt: int = 0
		var r_val: int = 0
		if inventory != null and inventory.has_method("get_slot"):
			var s: Dictionary = inventory.get_slot(i)
			bid = int(s.block_id)
			cnt = int(s.count)
			r_val = int(s.get("rarity", 0))
		else:
			var hb: Array[int] = _Blocks.hotbar_blocks()
			if i < hb.size():
				bid = hb[i]
				cnt = 1

		var slot_tex: Texture2D = _Assets.get_item_icon(bid) if bid != _Blocks.UDARA else null
		if i < _slot_icons.size():
			_slot_icons[i].texture = slot_tex
			_slot_icons[i].visible = (slot_tex != null)

		if bid == _Blocks.UDARA:
			_slot_labels[i].text = ""
			_slot_labels[i].add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
		elif _Items.is_gear(bid):
			_slot_labels[i].text = ""
			_slot_labels[i].add_theme_color_override("font_color", _Items.get_rarity_color(r_val))
		elif is_creative:
			_slot_labels[i].text = "∞"
			_slot_labels[i].add_theme_color_override("font_color", _UiTheme.COLOR_EMAS)
		else:
			_slot_labels[i].text = str(cnt) if cnt > 1 else ""
			_slot_labels[i].add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)

		if i == _selected_hotbar:
			_slot_panels[i].add_theme_stylebox_override("panel", _style_slot_active)
		elif _Items.is_gear(bid) and r_val >= _Items.RARITY_LANGKA:
			_slot_panels[i].add_theme_stylebox_override("panel", _UiTheme.make_flat_style(_UiTheme.COLOR_CANDI, _Items.get_rarity_color(r_val), 2, 4))
		else:
			_slot_panels[i].add_theme_stylebox_override("panel", _style_slot_idle)

	if _active_block_label != null:
		var active_bid: int = interactor.get_selected_block() if interactor != null else _Blocks.UDARA
		var active_rarity: int = 0
		if active_bid != _Blocks.UDARA and _Items.is_gear(active_bid) and inventory != null:
			var act_s: Dictionary = inventory.get_slot(_selected_hotbar)
			active_rarity = int(act_s.get("rarity", 0))
			_active_block_label.text = _Items.get_display_name(active_bid, active_rarity)
			_active_block_label.add_theme_color_override("font_color", _Items.get_rarity_color(active_rarity))
		elif active_bid != _Blocks.UDARA:
			_active_block_label.text = _Blocks.get_name_id(active_bid)
			_active_block_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
		else:
			_active_block_label.text = ""
		var cur_key: String = "%d:%d:%d" % [_selected_hotbar, active_bid, active_rarity]
		if cur_key != _last_active_key:
			_last_active_key = cur_key
			if active_bid != _Blocks.UDARA:
				_trigger_active_label_fade()

	if _bag_open and _active_tab == 0 and inventory != null:
		for i in range(32):
			if _bag_buttons[i] == null:
				continue
			var s: Dictionary = inventory.get_slot(i)
			var bid: int = int(s.block_id)
			var cnt: int = int(s.count)
			var rv: int = int(s.get("rarity", 0))
			var btn: Button = _bag_buttons[i]
			var clbl: Label = _bag_count_labels[i] if i < _bag_count_labels.size() else null

			btn.text = ""
			if bid == _Blocks.UDARA:
				btn.icon = null
				if clbl != null:
					clbl.text = ""
			else:
				btn.icon = _Assets.get_item_icon(bid)
				if clbl != null:
					if _Items.is_gear(bid):
						clbl.text = _Items.get_rarity_badge(rv) if rv >= _Items.RARITY_LANGKA else ""
						clbl.add_theme_color_override("font_color", _Items.get_rarity_color(rv))
					elif is_creative:
						clbl.text = "∞"
						clbl.add_theme_color_override("font_color", _UiTheme.COLOR_EMAS)
					else:
						clbl.text = str(cnt) if cnt > 1 else ""
						clbl.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)

			if i == _swap_source:
				btn.add_theme_stylebox_override("normal", _style_slot_hover)
			elif _Items.is_gear(bid) and rv >= _Items.RARITY_LANGKA:
				btn.add_theme_stylebox_override("normal", _UiTheme.make_flat_style(_UiTheme.COLOR_CANDI, _Items.get_rarity_color(rv), 2, 4))
			else:
				btn.add_theme_stylebox_override("normal", _style_slot_idle)


func _refresh_craft_list() -> void:
	var at_forge: bool = is_forge_mode()
	var use_cat: bool = at_forge and _catalyst_check != null and _catalyst_check.button_pressed
	if _forge_status_label != null:
		_forge_status_label.text = (
			"Mode: MEJA TEMPA AKTIF (Semua 17 Resep)" if at_forge
			else "Mode: Kerajinan Tangan (Dekati / F di Meja Tempa)"
		)
		_forge_status_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_OK if at_forge else _UiTheme.COLOR_TEXT_MUTED)
	if _catalyst_check != null:
		_catalyst_check.disabled = not at_forge
		if not at_forge:
			_catalyst_check.set_pressed_no_signal(false)

	for fkey in _craft_filter_buttons.keys():
		_apply_active_toggle_style(_craft_filter_buttons[fkey], fkey == _craft_filter)

	var is_creative: bool = inventory != null and bool(inventory.creative_mode)
	for entry in _recipe_rows:
		var rec: Dictionary = entry.recipe
		var row_node: Control = entry.row_node
		var name_lbl: Label = entry.name_lbl
		var ing_box: HBoxContainer = entry.ing_box
		var btn: Button = entry.btn
		var req_forge: bool = bool(rec.requires_forge)
		var craftable: bool = _Recipes.can_craft(str(rec.id), inventory, at_forge, use_cat)

		var visible_by_filter: bool = true
		match _craft_filter:
			"craftable":
				visible_by_filter = craftable
			"hand":
				visible_by_filter = not req_forge
			"forge":
				visible_by_filter = req_forge
			_:
				visible_by_filter = true
		row_node.visible = visible_by_filter

		var tag: String = "[Tempa] " if req_forge else "[Tangan] "
		name_lbl.text = "%s%s" % [tag, str(rec.name)]

		for ch in ing_box.get_children():
			ch.queue_free()
		var eff_ings: Array[Dictionary] = _Recipes.get_effective_ingredients(rec, use_cat)
		for ing in eff_ings:
			var have: int = _Recipes.count_ingredient(inventory, ing)
			var need: int = int(ing.count)
			var ilbl := Label.new()
			ilbl.text = "%s %d/%d" % [_Recipes.get_ingredient_label(ing), have, need]
			ilbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			ilbl.add_theme_font_size_override("font_size", 11)
			ilbl.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_OK if (is_creative or have >= need) else _UiTheme.COLOR_TEXT_MISSING)
			ing_box.add_child(ilbl)
		if is_creative:
			var clbl := Label.new()
			clbl.text = "[Kreatif]"
			clbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			clbl.add_theme_font_size_override("font_size", 10)
			clbl.add_theme_color_override("font_color", _UiTheme.COLOR_EMAS)
			ing_box.add_child(clbl)

		btn.disabled = not craftable


func _refresh_equipment_and_skills() -> void:
	var labels_map := {"pickaxe": "Beliung", "axe": "Kapak", "head": "Kepala", "body": "Badan"}
	if inventory != null and inventory.has_method("get_equipment"):
		for k in labels_map.keys():
			var eq: Dictionary = inventory.get_equipment(k)
			var btn: Button = _equip_buttons.get(k, null)
			var dlbl: Label = _equip_desc_labels.get(k, null)
			if btn == null or dlbl == null:
				continue
			var bid: int = int(eq.block_id)
			if bid == _Blocks.UDARA:
				btn.icon = null
				btn.text = "%s: (Kosong)" % labels_map[k]
				btn.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_MUTED)
				_apply_button_theme(btn, false)
				dlbl.text = "Pasang dari tab Tas"
			else:
				var rv: int = int(eq.get("rarity", 0))
				var pv: int = int(eq.get("passive_id", 0))
				btn.icon = _Assets.get_item_icon(bid)
				btn.text = "%s: %s [Klik Lepas]" % [labels_map[k], _Items.get_display_name(bid, rv)]
				var rcol: Color = _Items.get_rarity_color(rv)
				btn.add_theme_color_override("font_color", rcol)
				if rv >= _Items.RARITY_LANGKA:
					btn.add_theme_stylebox_override("normal", _UiTheme.make_flat_style(_UiTheme.COLOR_CANDI, rcol, 2, 4))
				else:
					_apply_button_theme(btn, false)
				var p_txt: String = "%s (%s)" % [_Items.get_passive_name(pv), _Items.get_passive_desc(pv)] if pv != 0 else "Efek Pasif: -"
				dlbl.text = p_txt

		if _equip_summary_label != null and inventory.has_method("get_equipment_modifiers"):
			var m: Dictionary = inventory.get_equipment_modifiers()
			var lava_red: int = int(round((1.0 - float(m.get("lava_dmg_mult", 1.0))) * 100.0))
			_equip_summary_label.text = (
				"Stat Aktif: Tambang %.2fx • Tebang %.2fx • Panas +%d • Dingin +%d • Hujan %d%% • Redam Lava -%d%%"
				% [
					float(m.get("pickaxe_speed", 1.0)),
					float(m.get("axe_speed", 1.0)),
					int(m.get("heat_protect", 0.0)),
					int(m.get("cold_protect", 0.0)),
					int(round(float(m.get("rain_protect", 0.0)) * 100.0)),
					lava_red,
				]
			)

	for sid in [_Skills.SKILL_MENAMBANG, _Skills.SKILL_MENEBANG, _Skills.SKILL_BERTARUNG]:
		var slbl: Label = _skill_labels.get(sid, null)
		var sbar: ProgressBar = _skill_bars.get(sid, null)
		var sfill: StyleBoxFlat = _skill_fill_styles.get(sid, null)
		if slbl == null or sbar == null:
			continue
		if _Skills.is_stub_skill(sid):
			slbl.text = "%s: Segera di v2" % _Skills.get_skill_name(sid)
			sbar.max_value = 100.0
			sbar.value = 0.0
		elif skill_system != null:
			var lv: int = int(skill_system.get_level(sid))
			var xp: int = int(skill_system.get_xp(sid))
			var need: int = int(_Skills.get_xp_for_next(lv))
			var spd_pct: int = int(round((float(skill_system.get_speed_mult(sid)) - 1.0) * 100.0))
			var drop_pct: int = int(round(float(skill_system.get_bonus_drop_chance(sid)) * 100.0))
			var xp_str: String = "MAKS" if lv >= _Skills.MAX_LEVEL else "%d/%d XP" % [xp, need]
			slbl.text = "%s Lv %d (%s) • +%d%% cepat • +%d%% drop" % [
				_Skills.get_skill_name(sid), lv, xp_str, spd_pct, drop_pct
			]
			sbar.max_value = float(maxi(1, need))
			sbar.value = float(need if lv >= _Skills.MAX_LEVEL else xp)
			if sfill != null:
				sfill.bg_color = _UiTheme.COLOR_EMAS if lv >= _Skills.MAX_LEVEL else _UiTheme.COLOR_BAMBU


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		handle_escape_key()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("toggle_inventory") and not _pause_open:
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


func _process(delta: float) -> void:
	if _tooltip_panel != null and _tooltip_panel.visible and DisplayServer.get_name() != "headless":
		var vp := get_viewport()
		if vp != null:
			_position_tooltip(vp.get_mouse_position())

	if _hint_label != null:
		_hint_label.visible = (not _bag_open) and (not _pause_open) and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED

	if _mining_bar != null and interactor != null and interactor.has_method("get_mining_progress"):
		var mp: float = float(interactor.get_mining_progress())
		_mining_bar.visible = (mp > 0.001) and (not _bag_open) and (not _pause_open)
		_mining_bar.value = mp

	if _interact_prompt_panel != null and _interact_prompt_label != null:
		var prompt_txt: String = ""
		if interactor != null and interactor.has_method("get_interact_prompt"):
			prompt_txt = str(interactor.get_interact_prompt())
		var show_prompt: bool = should_show_interact_prompt(_bag_open, _pause_open, _get_effective_mouse_mode(), prompt_txt)
		_interact_prompt_label.text = prompt_txt if show_prompt else ""
		_interact_prompt_panel.visible = show_prompt

	if _active_block_label != null:
		if _active_label_timer > 0.0:
			_active_label_timer = maxf(0.0, _active_label_timer - delta)
			if _active_label_timer > ACTIVE_FADE_SEC:
				_active_block_label.modulate.a = 1.0
			else:
				_active_block_label.modulate.a = clampf(_active_label_timer / ACTIVE_FADE_SEC, 0.0, 1.0)
		else:
			_active_block_label.modulate.a = 0.0

	if _clock_label != null and day_night != null:
		var phase_str: String = str(day_night.get_phase_name_id())
		var raining: bool = weather_system != null and weather_system.has_method("is_raining") and bool(weather_system.is_raining())
		var w_str: String = weather_system.get_weather_name_id() if weather_system != null else "Cerah"
		_clock_label.text = "Hari %d • %s (%s) • %s" % [
			int(day_night.day_count), day_night.get_clock_string(), phase_str, w_str
		]
		var ico_key: String = _UiTheme.get_phase_icon_name(phase_str, raining)
		if _clock_icon != null and ico_key != _last_clock_icon_key:
			_last_clock_icon_key = ico_key
			_clock_icon.texture = _UiTheme.get_texture(ico_key)

	var ti: int = _toasts.size() - 1
	while ti >= 0:
		var next_ttl: float = float(_toasts[ti].ttl) - delta
		_toasts[ti].ttl = next_ttl
		var pnl: Control = _toasts[ti].get("panel", null)
		if next_ttl <= 0.0:
			if is_instance_valid(pnl):
				pnl.queue_free()
			_toasts.remove_at(ti)
		elif is_instance_valid(pnl):
			pnl.modulate.a = clampf(next_ttl / 0.4, 0.0, 1.0) if next_ttl < 0.4 else 1.0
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
		"OurCraft v1 | FPS: %d\nBioma: %s\nPosisi: %.1f, %.1f, %.1f | Chunk: (%d, %d)\nSuhu: %.0f (%s) | Berteduh: %s\nChunk: %d | Antrian mesh: %d"
		% [fps, biome_name, pos.x, pos.y, pos.z, chunk.x, chunk.y, temp_val, temp_st, sheltered_str, loaded, dirty]
	)


func get_bag_panel_offset_bottom_for_test() -> float:
	return _bag_panel.offset_bottom if _bag_panel != null else 999.0


func labels_clip_overflow_for_test() -> bool:
	if _slot_labels.is_empty() or _bag_buttons.is_empty():
		return false
	for l in _slot_labels:
		if not l.clip_text:
			return false
	for b in _bag_buttons:
		if b != null and not b.clip_text:
			return false
	return true


func has_hotbar_and_craft_icons_for_test() -> bool:
	if _slot_icons.size() != 8 or _slot_icons[0].texture == null or _slot_icons[1].texture == null:
		return false
	if _bag_buttons[0].icon == null or _bag_buttons[1].icon == null:
		return false
	if _recipe_rows.is_empty():
		return false
	for row in _recipe_rows:
		var ir: TextureRect = row.get("icon", null)
		if ir == null or ir.texture == null:
			return false
	var pick_btn: Button = _equip_buttons.get("pickaxe", null)
	if pick_btn == null or pick_btn.icon == null:
		return false
	return true


func trigger_save_button_for_test() -> void:
	save_requested.emit()


func trigger_load_button_for_test() -> void:
	load_requested.emit()


func trigger_new_world_button_for_test() -> void:
	new_world_requested.emit()


func get_active_label_alpha_for_test() -> float:
	return _active_block_label.modulate.a if _active_block_label != null else 0.0


func get_interact_prompt_text_for_test() -> String:
	if _interact_prompt_panel == null or not _interact_prompt_panel.visible or _interact_prompt_label == null:
		return ""
	return _interact_prompt_label.text


func is_empty_hotbar_slot_clean_for_test(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= _slot_labels.size():
		return false
	return _slot_labels[slot_idx].text == "" and not _slot_icons[slot_idx].visible


func get_visible_recipe_count_for_test() -> int:
	var n: int = 0
	for entry in _recipe_rows:
		var rn: Control = entry.get("row_node", null)
		if rn != null and rn.visible:
			n += 1
	return n


func get_tooltip_text_for_test() -> String:
	if _tooltip_panel == null or not _tooltip_panel.visible or _tooltip_label == null:
		return ""
	return _tooltip_label.text


func show_item_tooltip_for_test(
	item_id: int,
	rarity: int = 0,
	passive_id: int = 0,
	count: int = 1,
	anchor_pos: Vector2 = Vector2(1100.0, 620.0)
) -> void:
	_show_tooltip_item(item_id, rarity, passive_id, count, anchor_pos)


func is_tooltip_clamped_inside_viewport_for_test() -> bool:
	if _tooltip_panel == null or not _tooltip_panel.visible:
		return false
	var vp: Vector2 = _get_viewport_size()
	var pos: Vector2 = _tooltip_panel.position
	var sz: Vector2 = _tooltip_panel.size
	return pos.x >= 0.0 and pos.y >= 0.0 and (pos.x + sz.x) <= vp.x and (pos.y + sz.y) <= vp.y
