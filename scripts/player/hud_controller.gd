class_name HudController
extends CanvasLayer

signal save_requested()
signal load_requested()
signal new_world_requested()
signal quit_requested()
signal forge_started(world_pos: Vector3i, output_id: int, rarity: int)
signal forge_completed(world_pos: Vector3i, output_id: int, rarity: int, passive_id: int)
signal chest_panel_toggled(wpos: Vector3i, open: bool)
signal item_drop_requested(item_id: int, count: int, rarity: int, passive_id: int)
signal respawn_confirmed(drop_inventory: bool)

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Assets := preload("res://scripts/core/item_asset_registry.gd")
const _UiTheme := preload("res://scripts/core/ui_theme.gd")
const _Recipes := preload("res://scripts/core/recipe_registry.gd")
const _Skills := preload("res://scripts/player/skill_system.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")
const _Biomes := preload("res://scripts/world/biome_registry.gd")
const _StationStore := preload("res://scripts/world/station_store.gd")

const ACTIVE_HOLD_SEC: float = 1.6
const ACTIVE_FADE_SEC: float = 0.6
const FORGE_DURATION: float = 0.45
const FORGE_CARD_DURATION: float = 2.2
const PANEL_ANIM_DURATION: float = 0.14
const SLOT_FLASH_SEC: float = 0.18
const _INVALID_FORGE_POS := Vector3i(0, -9999, 0)

@export var player_body: CharacterBody3D
@export var chunk_manager: Node3D
@export var interactor: Node3D
@export var inventory: Node
@export var survival_stats: Node
@export var day_night: Node
@export var weather_system: Node
@export var skill_system: Node
@export var audio_manager: Node
@export var station_store: Node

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
var _hotbar_dock: PanelContainer
var _slot_panels: Array[PanelContainer] = []
var _slot_icons: Array[TextureRect] = []
var _slot_labels: Array[Label] = []
var _dock_menu_buttons: Dictionary = {}
var _dock_bag_medallion: Button
var _dock_bag_count_label: Label
var _toast_box: VBoxContainer

var _bag_panel: PanelContainer
var _tab_buttons: Array[Button] = []
var _tab_contents: Array[Control] = []
var _bag_buttons: Array[Button] = []
var _bag_count_labels: Array[Label] = []
var _creative_section: VBoxContainer
var _creative_catalog_count: int = 0

var _forge_status_label: Label
var _catalyst_check: CheckBox
var _forge_progress_row: HBoxContainer
var _forge_progress_bar: ProgressBar
var _forge_progress_label: Label
var _craft_filter: String = "all"
var _craft_filter_buttons: Dictionary = {}
var _recipe_rows: Array[Dictionary] = []

var _forge_result_card: PanelContainer
var _forge_card_style: StyleBoxFlat
var _forge_card_icon: TextureRect
var _forge_card_title: Label
var _forge_card_detail: Label
var _forge_card_timer: float = 0.0
var _forge_card_age: float = 0.0
var _forge_card_rarity: int = 0

var _chest_panel: PanelContainer
var _chest_slot_buttons: Array[Button] = []
var _chest_slot_counts: Array[Label] = []
var _chest_inv_buttons: Array[Button] = []
var _chest_inv_counts: Array[Label] = []

var _furnace_panel: PanelContainer
var _furnace_input_btn: Button
var _furnace_input_cnt: Label
var _furnace_fuel_btn: Button
var _furnace_fuel_cnt: Label
var _furnace_output_btn: Button
var _furnace_output_cnt: Label
var _furnace_fuel_bar: ProgressBar
var _furnace_fuel_fill: StyleBoxFlat
var _furnace_fuel_label: Label
var _furnace_progress_bar: ProgressBar
var _furnace_arrow_label: Label
var _furnace_progress_label: Label
var _furnace_inv_buttons: Array[Button] = []
var _furnace_inv_counts: Array[Label] = []

var _equip_buttons: Dictionary = {}
var _equip_desc_labels: Dictionary = {}
var _equip_summary_label: Label
var _passive_socket_buttons: Array[Button] = []
var _passive_socket_meta: Array[Dictionary] = []
var _menu_stat_labels: Dictionary = {}
var _sort_btn: Button
var _drop_zone_btn: Button
var _drag_drop_backdrop: Control
var _craft_scroll: ScrollContainer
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

var _death_panel: PanelContainer
var _death_cause_label: Label
var _death_keep_bag_check: CheckBox
var _death_respawn_btn: Button

var _stats_panel: PanelContainer
var _oxygen_panel: PanelContainer
var _oxygen_bar: ProgressBar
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
var _style_slot_flash: StyleBox
var _style_slot_langka: StyleBox
var _style_slot_pusaka: StyleBox
var _style_panel_frame: StyleBox
var _style_pill: StyleBox
var _style_dock_frame: StyleBox
var _style_stats_band: StyleBox
var _style_dock_btn_idle: StyleBox
var _style_dock_btn_hover: StyleBox
var _style_dock_btn_pressed: StyleBox
var _style_medallion_idle: StyleBox
var _style_medallion_hover: StyleBox
var _style_medallion_pressed: StyleBox
var _style_medallion_badge: StyleBoxFlat
var _style_header_bar: StyleBox
var _style_column_box: StyleBox
var _style_slot_socket: StyleBox
var _style_slot_socket_active: StyleBox
var _style_recipe_row: StyleBox
var _style_skill_card: StyleBox
var _style_btn_normal: StyleBox
var _style_btn_accent: StyleBox
var _style_btn_hover: StyleBox
var _style_btn_pressed: StyleBox
var _style_btn_disabled: StyleBox
var _style_btn_active: StyleBox
var _style_drop_normal: StyleBox
var _style_drop_hover: StyleBox

var _debug_visible: bool = false
var _bag_open: bool = false
var _chest_open: bool = false
var _furnace_open: bool = false
var _pause_open: bool = false
var _death_open: bool = false
var _chest_pos: Vector3i = Vector3i.ZERO
var _furnace_pos: Vector3i = Vector3i.ZERO
var _furnace_last_in: Vector2i = Vector2i(-1, -1)
var _furnace_last_fuel: Vector2i = Vector2i(-1, -1)
var _furnace_last_out: Vector2i = Vector2i(-1, -1)
var _forge_world_pos: Vector3i = Vector3i.ZERO
var _has_forge_world_pos: bool = false
var _active_tab: int = 0
var _forced_forge_mode: bool = false
var _selected_hotbar: int = 0
var _swap_source: int = -1
var _hovered_bag_slot: int = -1
var _toasts: Array[Dictionary] = []
var _slot_flashes: Array[Dictionary] = []
var _panel_tweens: Dictionary = {}
var _control_pop_tweens: Dictionary = {}
var _ui_anim_time: float = 0.0
var _test_mouse_mode: int = -1
var _pending_forge_deliveries: Array[Dictionary] = []
var _flushing_forge_deliveries: bool = false
var _forge_state: Dictionary = {
	"active": false,
	"elapsed": 0.0,
	"duration": FORGE_DURATION,
	"world_pos": Vector3i.ZERO,
	"output_id": 0,
	"output_count": 0,
	"rarity": 0,
	"passive_id": 0,
	"recipe_id": "",
	"recipe_name": "",
	"strikes_played": 0,
}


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
	for tw in _panel_tweens.values():
		if tw != null and is_instance_valid(tw):
			(tw as Tween).kill()
	_panel_tweens.clear()
	_control_pop_tweens.clear()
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
		if interactor.has_signal("chest_opened"):
			interactor.chest_opened.connect(open_chest_panel)
		if interactor.has_signal("furnace_opened"):
			interactor.furnace_opened.connect(open_furnace_panel)
	if station_store != null:
		if station_store.has_signal("chest_changed"):
			station_store.chest_changed.connect(_on_chest_changed)
		if station_store.has_signal("furnace_output_ready"):
			station_store.furnace_output_ready.connect(_on_furnace_output_ready)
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
	if _style_btn_normal != null:
		btn.add_theme_stylebox_override("normal", _style_btn_accent if accent else _style_btn_normal)
		btn.add_theme_stylebox_override("hover", _style_btn_hover)
		btn.add_theme_stylebox_override("pressed", _style_btn_pressed)
		btn.add_theme_stylebox_override("disabled", _style_btn_disabled)
	else:
		var bg_norm: Color = _UiTheme.COLOR_RIMBA_HI if accent else _UiTheme.COLOR_RIMBA
		btn.add_theme_stylebox_override("normal", _UiTheme.make_flat_style(bg_norm, _UiTheme.COLOR_KUNINGAN_DIM, 2, 4))
		btn.add_theme_stylebox_override("hover", _UiTheme.make_flat_style(_UiTheme.COLOR_RIMBA_HI, _UiTheme.COLOR_KUNINGAN, 2, 4))
		btn.add_theme_stylebox_override("pressed", _UiTheme.make_flat_style(_UiTheme.COLOR_CHARCOAL, _UiTheme.COLOR_KUNINGAN, 2, 4))
		btn.add_theme_stylebox_override("disabled", _UiTheme.make_flat_style(Color(0.10, 0.12, 0.11, 0.78), Color(0.28, 0.30, 0.28, 0.70), 1, 4))
	btn.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.82, 1.0))
	btn.add_theme_color_override("font_disabled_color", _UiTheme.COLOR_TEXT_MUTED)


func _apply_active_toggle_style(btn: Button, is_active: bool) -> void:
	btn.disabled = is_active
	if is_active:
		var sb: StyleBox = _style_btn_active if _style_btn_active != null else _UiTheme.make_flat_style(Color(0.26, 0.24, 0.12, 0.98), _UiTheme.COLOR_KUNINGAN, 2, 4)
		btn.add_theme_stylebox_override("disabled", sb)
		btn.add_theme_color_override("font_disabled_color", Color(1.0, 0.95, 0.72, 1.0))
		btn.add_theme_color_override("icon_disabled_color", Color(1.0, 0.98, 0.88, 1.0))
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
	_style_slot_flash = _UiTheme.make_flat_style(Color(0.34, 0.29, 0.12, 0.96), _UiTheme.COLOR_KUNINGAN, 2, 4)
	_style_slot_langka = _UiTheme.make_flat_style(_UiTheme.COLOR_SLOT_SLATE, _Items.get_rarity_color(_Items.RARITY_LANGKA), 2, 4)
	_style_slot_pusaka = _UiTheme.make_flat_style(_UiTheme.COLOR_SLOT_SLATE, _Items.get_rarity_color(_Items.RARITY_PUSAKA), 2, 4)
	_style_panel_frame = _UiTheme.make_nine_patch_style("panel_frame", 4, 10)
	_style_pill = _UiTheme.make_nine_patch_style("pill_dark", 4, 6)
	_style_dock_frame = _UiTheme.make_nine_patch_style("dock_frame", 4, 6)
	_style_dock_frame.content_margin_left = 10.0
	_style_dock_frame.content_margin_right = 10.0
	_style_dock_frame.content_margin_top = 6.0
	_style_dock_frame.content_margin_bottom = 6.0
	_style_stats_band = _UiTheme.make_nine_patch_style("pill_dark", 4, 2)
	_style_stats_band.content_margin_left = 10.0
	_style_stats_band.content_margin_right = 10.0
	_style_stats_band.content_margin_top = 2.0
	_style_stats_band.content_margin_bottom = 2.0
	_style_dock_btn_idle = _UiTheme.make_nine_patch_style("slot_idle", 4, 4)
	_style_dock_btn_hover = _UiTheme.make_nine_patch_style("slot_hover", 4, 4)
	_style_dock_btn_pressed = _UiTheme.make_nine_patch_style("slot_active", 4, 4)
	_style_medallion_idle = _make_medallion_style(Color(1.0, 1.0, 1.0, 1.0))
	_style_medallion_hover = _make_medallion_style(Color(1.16, 1.12, 0.98, 1.0))
	_style_medallion_pressed = _make_medallion_style(Color(0.86, 0.84, 0.80, 1.0))
	_style_medallion_badge = _UiTheme.make_flat_style(
		Color(_UiTheme.COLOR_OUTLINE.r, _UiTheme.COLOR_OUTLINE.g, _UiTheme.COLOR_OUTLINE.b, 0.90),
		_UiTheme.COLOR_KUNINGAN_DIM,
		1,
		0
	)
	_style_medallion_badge.content_margin_left = 3.0
	_style_medallion_badge.content_margin_right = 3.0
	_style_medallion_badge.content_margin_top = 0.0
	_style_medallion_badge.content_margin_bottom = 0.0
	_style_header_bar = _UiTheme.make_nine_patch_style("header_bar", 4, 4)
	_style_header_bar.content_margin_left = 8.0
	_style_header_bar.content_margin_right = 8.0
	_style_header_bar.content_margin_top = 4.0
	_style_header_bar.content_margin_bottom = 4.0
	_style_column_box = _UiTheme.make_flat_style(_UiTheme.COLOR_CHARCOAL, _UiTheme.COLOR_KUNINGAN_DIM, 1, 6)
	_style_slot_socket = _UiTheme.make_nine_patch_style("slot_socket", 4, 4)
	_style_slot_socket_active = _UiTheme.make_flat_style(_UiTheme.COLOR_SLOT_SLATE, _UiTheme.COLOR_KUNINGAN, 2, 4)
	_style_recipe_row = _UiTheme.make_flat_style(
		Color(_UiTheme.COLOR_CHARCOAL.r, _UiTheme.COLOR_CHARCOAL.g, _UiTheme.COLOR_CHARCOAL.b, 0.92),
		Color(_UiTheme.COLOR_KUNINGAN_DIM.r, _UiTheme.COLOR_KUNINGAN_DIM.g, _UiTheme.COLOR_KUNINGAN_DIM.b, 0.78),
		1,
		4
	)
	_style_skill_card = _UiTheme.make_flat_style(_UiTheme.COLOR_CHARCOAL, _UiTheme.COLOR_KUNINGAN_DIM, 1, 8)
	_style_btn_normal = _UiTheme.make_flat_style(_UiTheme.COLOR_RIMBA, _UiTheme.COLOR_KUNINGAN_DIM, 2, 4)
	_style_btn_accent = _UiTheme.make_flat_style(_UiTheme.COLOR_RIMBA_HI, _UiTheme.COLOR_KUNINGAN_DIM, 2, 4)
	_style_btn_hover = _UiTheme.make_flat_style(_UiTheme.COLOR_RIMBA_HI, _UiTheme.COLOR_KUNINGAN, 2, 4)
	_style_btn_pressed = _UiTheme.make_flat_style(_UiTheme.COLOR_CHARCOAL, _UiTheme.COLOR_KUNINGAN, 2, 4)
	_style_drop_normal = _UiTheme.make_flat_style(Color(0.32, 0.11, 0.09, 0.96), Color(0.76, 0.34, 0.24, 0.92), 2, 4)
	_style_drop_hover = _UiTheme.make_flat_style(Color(0.46, 0.15, 0.11, 0.98), Color(0.98, 0.48, 0.32, 1.0), 2, 4)
	_style_btn_disabled = _UiTheme.make_flat_style(Color(0.10, 0.12, 0.11, 0.78), Color(0.28, 0.30, 0.28, 0.70), 1, 4)
	_style_btn_active = _UiTheme.make_flat_style(Color(0.26, 0.24, 0.12, 0.98), _UiTheme.COLOR_KUNINGAN, 2, 4)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Outlined pixel crosshair for high contrast over sand/sky/foliage
	var cross_bg_col := Color(_UiTheme.COLOR_OUTLINE.r, _UiTheme.COLOR_OUTLINE.g, _UiTheme.COLOR_OUTLINE.b, 0.88)
	var cross_bg_h := ColorRect.new()
	cross_bg_h.color = cross_bg_col
	cross_bg_h.set_anchors_preset(Control.PRESET_CENTER)
	cross_bg_h.offset_left = -8; cross_bg_h.offset_top = -2; cross_bg_h.offset_right = 8; cross_bg_h.offset_bottom = 2
	cross_bg_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cross_bg_h)

	var cross_bg_v := ColorRect.new()
	cross_bg_v.color = cross_bg_col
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
	_mining_bar.add_theme_stylebox_override("background", _UiTheme.make_flat_style(_UiTheme.COLOR_CHARCOAL, _UiTheme.COLOR_OUTLINE, 1, 0))
	_mining_bar.add_theme_stylebox_override("fill", _UiTheme.make_flat_style(_UiTheme.COLOR_KUNINGAN, Color(0, 0, 0, 0), 0, 0))
	root.add_child(_mining_bar)

	# Contextual [F] interact prompt below crosshair
	_interact_prompt_panel = PanelContainer.new()
	_interact_prompt_panel.set_anchors_preset(Control.PRESET_CENTER)
	_interact_prompt_panel.offset_left = -140; _interact_prompt_panel.offset_top = 28
	_interact_prompt_panel.offset_right = 140; _interact_prompt_panel.offset_bottom = 54
	_interact_prompt_panel.visible = false
	_interact_prompt_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	_clock_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	_debug_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	_creative_badge.add_theme_stylebox_override("panel", _UiTheme.make_flat_style(_UiTheme.COLOR_RIMBA, _UiTheme.COLOR_KUNINGAN, 2, 4))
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
	_hint_label.text = "Klik: Main  •  E: Tas & Tempa  •  F: Interaksi  •  Q: Buang  •  Esc: Pause"
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hint_label.offset_left = -290; _hint_label.offset_top = 48
	_hint_label.offset_right = 290; _hint_label.offset_bottom = 74
	_hint_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	_warning_banner.add_theme_stylebox_override("panel", _UiTheme.make_flat_style(Color(0.42, 0.10, 0.09, 0.96), _UiTheme.COLOR_KUNINGAN, 2, 4))
	_warning_label = Label.new()
	_warning_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_warning_label.add_theme_font_size_override("font_size", 13)
	_warning_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	_warning_banner.add_child(_warning_label)
	root.add_child(_warning_banner)

	# Slim 5-stat survival strip flush atop the Qian Kun unified dock (690px wide, 24px tall)
	_stats_panel = PanelContainer.new()
	_stats_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_stats_panel.offset_left = -345; _stats_panel.offset_top = -96
	_stats_panel.offset_right = 345; _stats_panel.offset_bottom = -72
	_stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_panel.add_theme_stylebox_override("panel", _style_stats_band)

	var s_hbox := HBoxContainer.new()
	s_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	s_hbox.add_theme_constant_override("separation", 12)
	s_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_panel.add_child(s_hbox)

	_hp_bar = _make_icon_bar(s_hbox, "hp", Color(0.86, 0.22, 0.22), 94.0)[1]
	_hunger_bar = _make_icon_bar(s_hbox, "lapar", Color(0.86, 0.56, 0.20), 90.0)[1]
	_thirst_bar = _make_icon_bar(s_hbox, "haus", Color(0.22, 0.68, 0.88), 90.0)[1]

	var temp_triple := _make_icon_bar(s_hbox, "suhu", Color(0.36, 0.78, 0.44), 72.0)
	var temp_row: HBoxContainer = temp_triple[0]
	_temp_bar = temp_triple[1]
	_temp_fill_style = temp_triple[2]
	_temp_label = Label.new()
	_temp_label.text = "Nyaman"
	_temp_label.custom_minimum_size = Vector2(46, 14)
	_temp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_temp_label.add_theme_font_size_override("font_size", 10)
	_temp_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	_temp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	temp_row.add_child(_temp_label)

	_stamina_bar = _make_icon_bar(s_hbox, "stamina", Color(0.82, 0.88, 0.28), 94.0)[1]
	root.add_child(_stats_panel)

	# Contextual Oxygen bar tucked above _stats_panel left edge (visible only when oxygen < 99.5).
	_oxygen_panel = PanelContainer.new()
	_oxygen_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_oxygen_panel.offset_left = -345; _oxygen_panel.offset_top = -120
	_oxygen_panel.offset_right = -185; _oxygen_panel.offset_bottom = -98
	_oxygen_panel.visible = false
	_oxygen_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_oxygen_panel.add_theme_stylebox_override("panel", _style_stats_band)
	var oxy_hbox := HBoxContainer.new()
	oxy_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	oxy_hbox.add_theme_constant_override("separation", 5)
	oxy_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_oxygen_panel.add_child(oxy_hbox)
	var oxy_lbl := Label.new()
	oxy_lbl.text = "O2"
	oxy_lbl.add_theme_font_size_override("font_size", 10)
	oxy_lbl.add_theme_color_override("font_color", Color(0.68, 0.92, 1.0, 1.0))
	oxy_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	oxy_hbox.add_child(oxy_lbl)
	_oxygen_bar = _make_icon_bar(oxy_hbox, "haus", Color(0.30, 0.80, 0.98), 98.0)[1]
	root.add_child(_oxygen_panel)

	# Aggregated toast pill feed (bottom-right, clears unified dock)
	_toast_box = VBoxContainer.new()
	_toast_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_toast_box.offset_left = -310; _toast_box.offset_top = -270
	_toast_box.offset_right = -14; _toast_box.offset_bottom = -104
	_toast_box.alignment = BoxContainer.ALIGNMENT_END
	_toast_box.add_theme_constant_override("separation", 4)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toast_box)

	# Fading active item title above Qian Kun survival strip
	_active_block_label = Label.new()
	_active_block_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_active_block_label.offset_top = -126; _active_block_label.offset_bottom = -102
	_active_block_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_active_block_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_active_block_label.add_theme_font_size_override("font_size", 15)
	_active_block_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	_active_block_label.add_theme_color_override("font_outline_color", _UiTheme.COLOR_OUTLINE)
	_active_block_label.add_theme_constant_override("outline_size", 3)
	_active_block_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_active_block_label)

	# Qian Kun Nusantara unified bottom dock (690px wide, 62px tall, flush beneath _stats_panel)
	_hotbar_dock = PanelContainer.new()
	_hotbar_dock.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hotbar_dock.offset_left = -345; _hotbar_dock.offset_top = -72
	_hotbar_dock.offset_right = 345; _hotbar_dock.offset_bottom = -10
	_hotbar_dock.mouse_filter = Control.MOUSE_FILTER_STOP
	_hotbar_dock.add_theme_stylebox_override("panel", _style_dock_frame)
	root.add_child(_hotbar_dock)

	var dock_hbox := HBoxContainer.new()
	dock_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	dock_hbox.add_theme_constant_override("separation", 12)
	dock_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hotbar_dock.add_child(dock_hbox)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 4)
	hbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_hbox.add_child(hbox)

	for i in range(8):
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(46, 46)
		panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var cell := Control.new()
		cell.custom_minimum_size = Vector2(38, 38)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(cell)

		var icon := TextureRect.new()
		icon.position = Vector2(4, 4)
		icon.size = Vector2(30, 30)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.visible = false
		cell.add_child(icon)

		var hk := Label.new()
		hk.text = str(i + 1)
		hk.position = Vector2(1, -2)
		hk.add_theme_font_size_override("font_size", 9)
		hk.add_theme_color_override("font_color", _UiTheme.COLOR_KUNINGAN_DIM)
		hk.add_theme_color_override("font_outline_color", _UiTheme.COLOR_OUTLINE)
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
		lbl.add_theme_color_override("font_outline_color", _UiTheme.COLOR_OUTLINE)
		lbl.add_theme_constant_override("outline_size", 3)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(lbl)

		hbox.add_child(panel)
		_slot_panels.append(panel)
		_slot_icons.append(icon)
		_slot_labels.append(lbl)

	var divider := TextureRect.new()
	divider.texture = _UiTheme.get_texture("dock_divider")
	divider.custom_minimum_size = Vector2(10, 42)
	divider.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	divider.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	divider.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_hbox.add_child(divider)

	var menu_hbox := HBoxContainer.new()
	menu_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	menu_hbox.add_theme_constant_override("separation", 5)
	menu_hbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_hbox.add_child(menu_hbox)

	var menu_specs: Array[Dictionary] = [
		{"key": "tas", "icon": "tab_tas", "tip": "Tas & Perlengkapan (E)"},
		{"key": "craft", "icon": "tab_craft", "tip": "Craft & Tempa"},
		{"key": "skill", "icon": "tab_skill", "tip": "Skill Karakter"},
		{"key": "pause", "icon": "tab_pause", "tip": "Pause & Pengaturan (Esc)"},
	]
	for spec in menu_specs:
		var mkey: String = str(spec.key)
		var mtip: String = str(spec.tip)
		var mbtn := Button.new()
		mbtn.custom_minimum_size = Vector2(30, 30)
		mbtn.focus_mode = Control.FOCUS_NONE
		mbtn.icon = _UiTheme.get_texture(str(spec.icon))
		mbtn.expand_icon = true
		mbtn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mbtn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mbtn.add_theme_stylebox_override("normal", _style_dock_btn_idle)
		mbtn.add_theme_stylebox_override("hover", _style_dock_btn_hover)
		mbtn.add_theme_stylebox_override("pressed", _style_dock_btn_pressed)
		mbtn.pressed.connect(_on_dock_menu_pressed.bind(mkey))
		mbtn.mouse_entered.connect(_on_dock_menu_hover.bind(mkey, mtip))
		mbtn.mouse_exited.connect(_hide_tooltip)
		menu_hbox.add_child(mbtn)
		_dock_menu_buttons[mkey] = mbtn

	var dock_spacer := Control.new()
	dock_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dock_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_hbox.add_child(dock_spacer)

	_dock_bag_medallion = Button.new()
	_dock_bag_medallion.custom_minimum_size = Vector2(46, 46)
	_dock_bag_medallion.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dock_bag_medallion.focus_mode = Control.FOCUS_NONE
	_dock_bag_medallion.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dock_bag_medallion.add_theme_stylebox_override("normal", _style_medallion_idle)
	_dock_bag_medallion.add_theme_stylebox_override("hover", _style_medallion_hover)
	_dock_bag_medallion.add_theme_stylebox_override("pressed", _style_medallion_pressed)
	_dock_bag_medallion.pressed.connect(_on_dock_bag_medallion_pressed)
	_dock_bag_medallion.mouse_entered.connect(_on_dock_tooltip_hover.bind("Tas (E) — Slot Terisi"))
	_dock_bag_medallion.mouse_exited.connect(_hide_tooltip)

	var med_icon := TextureRect.new()
	med_icon.texture = _UiTheme.get_texture("tab_tas")
	med_icon.position = Vector2(11, 6)
	med_icon.size = Vector2(24, 24)
	med_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	med_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	med_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	med_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock_bag_medallion.add_child(med_icon)

	_dock_bag_count_label = Label.new()
	_dock_bag_count_label.text = "0/32"
	_dock_bag_count_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_dock_bag_count_label.offset_left = 3; _dock_bag_count_label.offset_top = -15
	_dock_bag_count_label.offset_right = -3; _dock_bag_count_label.offset_bottom = -2
	_dock_bag_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dock_bag_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_dock_bag_count_label.clip_text = true
	_dock_bag_count_label.add_theme_font_size_override("font_size", 9)
	_dock_bag_count_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	_dock_bag_count_label.add_theme_color_override("font_outline_color", _UiTheme.COLOR_OUTLINE)
	_dock_bag_count_label.add_theme_constant_override("outline_size", 2)
	_dock_bag_count_label.add_theme_stylebox_override("normal", _style_medallion_badge)
	_dock_bag_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock_bag_medallion.add_child(_dock_bag_count_label)

	dock_hbox.add_child(_dock_bag_medallion)

	# Full-rect backdrop active only while an inventory/station panel is open so dragging an item outside drops it.
	_drag_drop_backdrop = Control.new()
	_drag_drop_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_drag_drop_backdrop.visible = false
	_drag_drop_backdrop.mouse_filter = Control.MOUSE_FILTER_PASS
	_drag_drop_backdrop.set_drag_forwarding(
		Callable(),
		_can_drop_item_data.bind("backdrop", -1),
		_drop_item_data.bind("backdrop", -1)
	)
	root.add_child(_drag_drop_backdrop)
	# Keep behind _hotbar_dock and all modal panels so dock buttons stay clickable while menus are open.
	root.move_child(_drag_drop_backdrop, 0)

	_build_unified_bag_panel(root)
	_build_chest_panel(root)
	_build_furnace_panel(root)
	_build_forge_result_card(root)
	_build_pause_panel(root)
	_build_death_panel(root)


func _build_unified_bag_panel(root: Control) -> void:
	# Tatsu AFTER 3-column layout: 960x480 at 1152x648 (y=44..524, clears dock y=552 by 28px).
	_bag_panel = PanelContainer.new()
	_bag_panel.set_anchors_preset(Control.PRESET_CENTER)
	_bag_panel.offset_left = -480; _bag_panel.offset_top = -280
	_bag_panel.offset_right = 480; _bag_panel.offset_bottom = 200
	_bag_panel.visible = false
	_bag_panel.add_theme_stylebox_override("panel", _style_panel_frame)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 6)
	_bag_panel.add_child(main_vbox)

	_build_header_bar(
		main_vbox,
		"tab_tas",
		"TAS & PERLENGKAPAN",
		"Kelola tas, perlengkapan radial, kerajinan & skill",
		func() -> void: _set_bag_open(false)
	)

	var body_hbox := HBoxContainer.new()
	body_hbox.add_theme_constant_override("separation", 10)
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(body_hbox)

	# --- LEFT COLUMN (252px, always visible on tabs 0, 1, 2): Passive sockets + radial equipment ---
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(252, 0)
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", _style_column_box)
	body_hbox.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 6)
	left_panel.add_child(left_vbox)

	var pas_hdr := Label.new()
	pas_hdr.text = "PASIF AKTIF"
	pas_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pas_hdr.add_theme_font_size_override("font_size", 11)
	pas_hdr.add_theme_color_override("font_color", _UiTheme.COLOR_KUNINGAN)
	left_vbox.add_child(pas_hdr)

	var pas_row := HBoxContainer.new()
	pas_row.alignment = BoxContainer.ALIGNMENT_CENTER
	pas_row.add_theme_constant_override("separation", 8)
	_passive_socket_buttons.clear()
	_passive_socket_meta.clear()
	for p_idx in range(3):
		var pbtn := Button.new()
		pbtn.custom_minimum_size = Vector2(34, 34)
		pbtn.focus_mode = Control.FOCUS_NONE
		pbtn.clip_text = true
		pbtn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		pbtn.expand_icon = true
		pbtn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pbtn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		pbtn.add_theme_constant_override("icon_max_width", 22)
		pbtn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pbtn.text = ""
		pbtn.add_theme_stylebox_override("normal", _style_slot_socket)
		pbtn.add_theme_stylebox_override("hover", _style_slot_hover)
		pbtn.add_theme_stylebox_override("pressed", _style_slot_socket)
		pbtn.mouse_entered.connect(_on_passive_socket_hover.bind(p_idx))
		pbtn.mouse_exited.connect(_hide_tooltip)
		pas_row.add_child(pbtn)
		_passive_socket_buttons.append(pbtn)
		_passive_socket_meta.append({})
	left_vbox.add_child(pas_row)

	var left_div := ColorRect.new()
	left_div.custom_minimum_size = Vector2(0, 2)
	left_div.color = _UiTheme.COLOR_KUNINGAN_DIM
	left_div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_vbox.add_child(left_div)

	var radial_canvas := Control.new()
	radial_canvas.custom_minimum_size = Vector2(240, 232)
	radial_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var socket_defs: Array = [
		["head", "KEPALA", Vector2(99, 2)],
		["pickaxe", "BELIUNG", Vector2(8, 66)],
		["axe", "KAPAK", Vector2(190, 66)],
		["shovel", "SEKOP", Vector2(14, 166)],
		["body", "BADAN", Vector2(184, 166)],
	]
	radial_canvas.draw.connect(func() -> void:
		var c := Vector2(120.0, 130.0)
		var spoke_col := Color(_UiTheme.COLOR_KUNINGAN_DIM.r, _UiTheme.COLOR_KUNINGAN_DIM.g, _UiTheme.COLOR_KUNINGAN_DIM.b, 0.45)
		var ring_col := Color(_UiTheme.COLOR_KUNINGAN_DIM.r, _UiTheme.COLOR_KUNINGAN_DIM.g, _UiTheme.COLOR_KUNINGAN_DIM.b, 0.58)
		var inner_col := Color(_UiTheme.COLOR_RIMBA_HI.r, _UiTheme.COLOR_RIMBA_HI.g, _UiTheme.COLOR_RIMBA_HI.b, 0.72)
		for sdef in socket_defs:
			var sc: Vector2 = sdef[2] + Vector2(21.0, 21.0)
			radial_canvas.draw_line(c, sc, spoke_col, 1.5, false)
		radial_canvas.draw_arc(c, 84.0, 0.0, TAU, 48, ring_col, 1.5, false)
		radial_canvas.draw_arc(c, 64.0, 0.0, TAU, 40, inner_col, 1.0, false)
		for ang in [0.0, PI * 0.5, PI, PI * 1.5]:
			var dir := Vector2(cos(ang), sin(ang))
			radial_canvas.draw_line(c + dir * 79.0, c + dir * 89.0, _UiTheme.COLOR_KUNINGAN, 1.5, false)
	)

	var paperdoll := TextureRect.new()
	paperdoll.texture = _UiTheme.get_paperdoll_texture()
	paperdoll.position = Vector2(72, 60)
	paperdoll.size = Vector2(96, 144)
	paperdoll.custom_minimum_size = Vector2(96, 144)
	paperdoll.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paperdoll.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	paperdoll.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	paperdoll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radial_canvas.add_child(paperdoll)

	for sdef in socket_defs:
		var eq_key: String = sdef[0]
		var eq_cap: String = sdef[1]
		var eq_pos: Vector2 = sdef[2]
		var ebtn := Button.new()
		ebtn.position = eq_pos
		ebtn.size = Vector2(42, 42)
		ebtn.custom_minimum_size = Vector2(42, 42)
		ebtn.focus_mode = Control.FOCUS_NONE
		ebtn.clip_text = true
		ebtn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ebtn.expand_icon = true
		ebtn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ebtn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		ebtn.add_theme_constant_override("icon_max_width", 26)
		ebtn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ebtn.text = ""
		ebtn.add_theme_stylebox_override("normal", _style_slot_socket)
		ebtn.add_theme_stylebox_override("hover", _style_slot_hover)
		ebtn.add_theme_stylebox_override("pressed", _style_slot_active)
		ebtn.pressed.connect(_on_unequip_pressed.bind(eq_key))
		ebtn.mouse_entered.connect(_on_equip_slot_hover.bind(eq_key))
		ebtn.mouse_exited.connect(_hide_tooltip)
		ebtn.set_drag_forwarding(
			_get_drag_data_for.bind("equip", eq_key, ebtn),
			_can_drop_item_data.bind("equip", eq_key),
			_drop_item_data.bind("equip", eq_key)
		)
		radial_canvas.add_child(ebtn)

		var cap := Label.new()
		cap.text = eq_cap
		cap.position = Vector2(eq_pos.x - 7.0, eq_pos.y + 42.0)
		cap.size = Vector2(56.0, 12.0)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.clip_text = true
		cap.add_theme_font_size_override("font_size", 9)
		cap.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_MUTED)
		cap.add_theme_color_override("font_outline_color", _UiTheme.COLOR_OUTLINE)
		cap.add_theme_constant_override("outline_size", 2)
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		radial_canvas.add_child(cap)

		_equip_buttons[eq_key] = ebtn
		_equip_desc_labels[eq_key] = cap
	left_vbox.add_child(radial_canvas)

	var sum_panel := PanelContainer.new()
	sum_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sum_panel.add_theme_stylebox_override("panel", _style_skill_card)
	_equip_summary_label = Label.new()
	_equip_summary_label.text = "Tambang 1.00x • Tebang 1.00x\nGali 1.00x • Lava -0%\nPanas +0 • Dingin +0 • Hujan 0%"
	_equip_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_equip_summary_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_equip_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_equip_summary_label.clip_text = true
	_equip_summary_label.add_theme_font_size_override("font_size", 10)
	_equip_summary_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	sum_panel.add_child(_equip_summary_label)
	left_vbox.add_child(sum_panel)

	# --- MIDDLE COLUMN (172px): Live STATS card + vertical category tabs + URUTKAN button ---
	var mid_col := VBoxContainer.new()
	mid_col.custom_minimum_size = Vector2(172, 0)
	mid_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_col.add_theme_constant_override("separation", 8)
	body_hbox.add_child(mid_col)

	var stats_card := PanelContainer.new()
	stats_card.add_theme_stylebox_override("panel", _style_column_box)
	var stats_vbox := VBoxContainer.new()
	stats_vbox.add_theme_constant_override("separation", 5)
	stats_card.add_child(stats_vbox)

	var st_hdr := Label.new()
	st_hdr.text = "STATS"
	st_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st_hdr.add_theme_font_size_override("font_size", 11)
	st_hdr.add_theme_color_override("font_color", _UiTheme.COLOR_KUNINGAN)
	stats_vbox.add_child(st_hdr)

	var st_div := ColorRect.new()
	st_div.custom_minimum_size = Vector2(0, 1)
	st_div.color = _UiTheme.COLOR_KUNINGAN_DIM
	st_div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_vbox.add_child(st_div)

	_menu_stat_labels.clear()
	var stat_defs: Array = [
		["hp", "hp", "HP", "100"],
		["hunger", "lapar", "Lapar", "100"],
		["thirst", "haus", "Haus", "100"],
		["temp", "suhu", "Suhu", "52°"],
		["stamina", "stamina", "Stamina", "100"],
	]
	for stdef in stat_defs:
		var srow := HBoxContainer.new()
		srow.add_theme_constant_override("separation", 6)
		var sico := TextureRect.new()
		sico.texture = _UiTheme.get_texture(stdef[1])
		sico.custom_minimum_size = Vector2(14, 14)
		sico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		srow.add_child(sico)
		var sname := Label.new()
		sname.text = stdef[2]
		sname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sname.add_theme_font_size_override("font_size", 11)
		sname.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_MUTED)
		srow.add_child(sname)
		var sval := Label.new()
		sval.text = stdef[3]
		sval.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sval.add_theme_font_size_override("font_size", 11)
		sval.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
		srow.add_child(sval)
		stats_vbox.add_child(srow)
		_menu_stat_labels[stdef[0]] = sval
	mid_col.add_child(stats_card)

	var menu_hdr := Label.new()
	menu_hdr.text = "MENU"
	menu_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_hdr.add_theme_font_size_override("font_size", 10)
	menu_hdr.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_MUTED)
	mid_col.add_child(menu_hdr)

	var tab_col := VBoxContainer.new()
	tab_col.add_theme_constant_override("separation", 6)
	var tab_defs: Array = [
		["TAS", "tab_tas"],
		["CRAFT", "tab_craft"],
		["SKILL", "tab_skill"],
	]
	for i in range(tab_defs.size()):
		var tbtn := Button.new()
		tbtn.text = tab_defs[i][0]
		tbtn.icon = _UiTheme.get_texture(tab_defs[i][1])
		tbtn.expand_icon = true
		tbtn.add_theme_constant_override("icon_max_width", 18)
		tbtn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tbtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tbtn.focus_mode = Control.FOCUS_NONE
		tbtn.custom_minimum_size = Vector2(172, 34)
		tbtn.add_theme_font_size_override("font_size", 12)
		_apply_button_theme(tbtn, false)
		tbtn.pressed.connect(set_bag_tab.bind(i))
		tab_col.add_child(tbtn)
		_tab_buttons.append(tbtn)
	mid_col.add_child(tab_col)

	var mid_spacer := Control.new()
	mid_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_col.add_child(mid_spacer)

	_drop_zone_btn = Button.new()
	_drop_zone_btn.text = "BUANG (Q)"
	_drop_zone_btn.focus_mode = Control.FOCUS_NONE
	_drop_zone_btn.custom_minimum_size = Vector2(172, 30)
	_drop_zone_btn.add_theme_font_size_override("font_size", 11)
	_apply_drop_zone_theme(_drop_zone_btn)
	_drop_zone_btn.pressed.connect(_on_drop_zone_pressed)
	_drop_zone_btn.mouse_entered.connect(_on_dock_tooltip_hover.bind("Seret item ke sini / keluar panel, atau klik / tekan Q untuk membuang ke dunia"))
	_drop_zone_btn.mouse_exited.connect(_hide_tooltip)
	_drop_zone_btn.set_drag_forwarding(
		Callable(),
		_can_drop_item_data.bind("drop_zone", -1),
		_drop_item_data.bind("drop_zone", -1)
	)
	mid_col.add_child(_drop_zone_btn)

	_sort_btn = Button.new()
	_sort_btn.text = "URUTKAN →"
	_sort_btn.focus_mode = Control.FOCUS_NONE
	_sort_btn.custom_minimum_size = Vector2(172, 30)
	_sort_btn.add_theme_font_size_override("font_size", 12)
	_apply_button_theme(_sort_btn, true)
	_sort_btn.pressed.connect(_on_sort_storage_pressed)
	mid_col.add_child(_sort_btn)

	# --- RIGHT COLUMN (expand_fill ~496px outer / ~484px inner): Active tab content ---
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", _style_column_box)
	body_hbox.add_child(right_panel)

	var right_stack := VBoxContainer.new()
	right_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_child(right_stack)

	# --- TAB 0: TAS ---
	var tab_bag := VBoxContainer.new()
	tab_bag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_bag.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_bag.add_theme_constant_override("separation", 5)

	var bag_hint := Label.new()
	bag_hint.text = "Seret item untuk pindah • Klik gear pasang • Q / seret ke BUANG"
	bag_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bag_hint.clip_text = true
	bag_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bag_hint.add_theme_font_size_override("font_size", 10)
	bag_hint.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_MUTED)
	tab_bag.add_child(bag_hint)

	var storage_center := CenterContainer.new()
	var storage_grid := GridContainer.new()
	storage_grid.columns = 8
	storage_grid.add_theme_constant_override("h_separation", 5)
	storage_grid.add_theme_constant_override("v_separation", 5)
	storage_center.add_child(storage_grid)
	tab_bag.add_child(storage_center)

	var sep_center := CenterContainer.new()
	var sep_bar := ColorRect.new()
	sep_bar.custom_minimum_size = Vector2(419, 2)
	sep_bar.color = _UiTheme.COLOR_KUNINGAN_DIM
	sep_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sep_center.add_child(sep_bar)
	tab_bag.add_child(sep_center)

	var hb_lbl := Label.new()
	hb_lbl.text = "HOTBAR (1–8)"
	hb_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hb_lbl.add_theme_font_size_override("font_size", 10)
	hb_lbl.add_theme_color_override("font_color", _UiTheme.COLOR_KUNINGAN)
	tab_bag.add_child(hb_lbl)

	var hb_center := CenterContainer.new()
	var hb_grid := GridContainer.new()
	hb_grid.columns = 8
	hb_grid.add_theme_constant_override("h_separation", 5)
	hb_grid.add_theme_constant_override("v_separation", 5)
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
	_creative_section.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_creative_section.add_theme_constant_override("separation", 3)
	var cat_title := Label.new()
	cat_title.text = "Katalog Kreatif (Klik untuk taruh di hotbar aktif)"
	cat_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cat_title.clip_text = true
	cat_title.add_theme_font_size_override("font_size", 10)
	cat_title.add_theme_color_override("font_color", _UiTheme.COLOR_KUNINGAN)
	_creative_section.add_child(cat_title)

	var cat_scroll := ScrollContainer.new()
	cat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cat_scroll.custom_minimum_size = Vector2(468, 108)
	cat_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var cat_grid := GridContainer.new()
	cat_grid.columns = 5
	cat_grid.add_theme_constant_override("h_separation", 4)
	cat_grid.add_theme_constant_override("v_separation", 4)
	var catalog_ids: Array[int] = []
	for bid in _Blocks.all_creative_items():
		catalog_ids.append(bid)
	for iid in _Items.all_non_block_items():
		if not catalog_ids.has(iid):
			catalog_ids.append(iid)
	_creative_catalog_count = catalog_ids.size()
	for bid in catalog_ids:
		var cbtn := Button.new()
		cbtn.custom_minimum_size = Vector2(86, 26)
		cbtn.clip_text = true
		cbtn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cbtn.icon = _Assets.get_item_icon(bid)
		cbtn.expand_icon = true
		cbtn.add_theme_constant_override("icon_max_width", 16)
		cbtn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cbtn.focus_mode = Control.FOCUS_NONE
		cbtn.text = _Items.get_item_name(bid)
		cbtn.add_theme_font_size_override("font_size", 10)
		_apply_button_theme(cbtn, false)
		cbtn.pressed.connect(_on_creative_pick.bind(bid))
		cbtn.mouse_entered.connect(_on_creative_item_hover.bind(bid))
		cbtn.mouse_exited.connect(_hide_tooltip)
		cat_grid.add_child(cbtn)
	cat_scroll.add_child(cat_grid)
	_creative_section.add_child(cat_scroll)
	tab_bag.add_child(_creative_section)
	right_stack.add_child(tab_bag)
	_tab_contents.append(tab_bag)

	# --- TAB 1: CRAFT & TEMPA ---
	var tab_craft := VBoxContainer.new()
	tab_craft.visible = false
	tab_craft.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_craft.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_craft.add_theme_constant_override("separation", 5)

	_forge_status_label = Label.new()
	_forge_status_label.text = "Mode: Kerajinan Tangan"
	_forge_status_label.clip_text = true
	_forge_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_forge_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_forge_status_label.add_theme_font_size_override("font_size", 11)
	tab_craft.add_child(_forge_status_label)

	_catalyst_check = CheckBox.new()
	_catalyst_check.text = "Katalis Batu Pusaka (+Langka/Pusaka)"
	_catalyst_check.focus_mode = Control.FOCUS_NONE
	_catalyst_check.add_theme_font_size_override("font_size", 11)
	_catalyst_check.add_theme_color_override("font_color", _UiTheme.COLOR_KUNINGAN)
	_catalyst_check.toggled.connect(func(_v: bool) -> void: _refresh_craft_list())
	tab_craft.add_child(_catalyst_check)

	var filter_bar := HBoxContainer.new()
	filter_bar.add_theme_constant_override("separation", 5)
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
		fbtn.custom_minimum_size = Vector2(96, 24)
		fbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fbtn.clip_text = true
		fbtn.add_theme_font_size_override("font_size", 11)
		_apply_button_theme(fbtn, false)
		fbtn.pressed.connect(set_craft_filter.bind(fkey))
		filter_bar.add_child(fbtn)
		_craft_filter_buttons[fkey] = fbtn
	tab_craft.add_child(filter_bar)

	_forge_progress_row = HBoxContainer.new()
	_forge_progress_row.add_theme_constant_override("separation", 8)
	_forge_progress_row.custom_minimum_size = Vector2(476, 20)
	_forge_progress_bar = ProgressBar.new()
	_forge_progress_bar.min_value = 0.0
	_forge_progress_bar.max_value = 1.0
	_forge_progress_bar.value = 0.0
	_forge_progress_bar.show_percentage = false
	_forge_progress_bar.custom_minimum_size = Vector2(180, 12)
	_forge_progress_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_forge_progress_bar.add_theme_stylebox_override("background", _UiTheme.make_flat_style(_UiTheme.COLOR_BAR_BG, _UiTheme.COLOR_KUNINGAN_DIM, 1, 0))
	_forge_progress_bar.add_theme_stylebox_override("fill", _UiTheme.make_flat_style(_UiTheme.COLOR_KUNINGAN, Color(0, 0, 0, 0), 0, 0))
	_forge_progress_bar.visible = false
	_forge_progress_row.add_child(_forge_progress_bar)
	_forge_progress_label = Label.new()
	_forge_progress_label.text = ""
	_forge_progress_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_forge_progress_label.clip_text = true
	_forge_progress_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_forge_progress_label.add_theme_font_size_override("font_size", 11)
	_forge_progress_label.add_theme_color_override("font_color", _UiTheme.COLOR_KUNINGAN)
	_forge_progress_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_forge_progress_row.add_child(_forge_progress_label)
	tab_craft.add_child(_forge_progress_row)

	_craft_scroll = ScrollContainer.new()
	_craft_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_craft_scroll.custom_minimum_size = Vector2(476, 280)
	_craft_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_craft_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var r_vbox := VBoxContainer.new()
	r_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_vbox.add_theme_constant_override("separation", 4)
	_craft_scroll.add_child(r_vbox)
	for rec in _Recipes.get_all_recipes():
		var row_panel := PanelContainer.new()
		row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_panel.add_theme_stylebox_override("panel", _style_recipe_row)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row_panel.add_child(row)

		var icon_rect := TextureRect.new()
		icon_rect.custom_minimum_size = Vector2(24, 24)
		icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_rect.texture = _Assets.get_item_icon(int(rec.output_id))
		row.add_child(icon_rect)

		var name_lbl := Label.new()
		name_lbl.custom_minimum_size = Vector2(112, 24)
		name_lbl.clip_text = true
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 11)
		name_lbl.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
		row.add_child(name_lbl)

		var ing_box := HFlowContainer.new()
		ing_box.custom_minimum_size = Vector2(0, 24)
		ing_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ing_box.add_theme_constant_override("h_separation", 6)
		ing_box.add_theme_constant_override("v_separation", 1)
		row.add_child(ing_box)

		var cbtn := Button.new()
		cbtn.custom_minimum_size = Vector2(64, 26)
		cbtn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cbtn.clip_text = true
		cbtn.focus_mode = Control.FOCUS_NONE
		cbtn.text = "Tempa" if bool(rec.requires_forge) else "Buat"
		cbtn.add_theme_font_size_override("font_size", 11)
		_apply_button_theme(cbtn, bool(rec.requires_forge))
		cbtn.pressed.connect(_on_craft_recipe_pressed.bind(str(rec.id)))
		row.add_child(cbtn)

		r_vbox.add_child(row_panel)
		_recipe_rows.append({"recipe": rec, "row_node": row_panel, "icon": icon_rect, "name_lbl": name_lbl, "ing_box": ing_box, "btn": cbtn})
	tab_craft.add_child(_craft_scroll)
	right_stack.add_child(tab_craft)
	_tab_contents.append(tab_craft)

	# --- TAB 2: SKILL ---
	var tab_sk := VBoxContainer.new()
	tab_sk.visible = false
	tab_sk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_sk.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_sk.add_theme_constant_override("separation", 10)

	var sk_title := Label.new()
	sk_title.text = "SKILL NUSANTARA"
	sk_title.add_theme_font_size_override("font_size", 12)
	sk_title.add_theme_color_override("font_color", _UiTheme.COLOR_KUNINGAN)
	tab_sk.add_child(sk_title)

	var sk_legend := Label.new()
	sk_legend.text = "Lv 1–10: +5% kecepatan aksi & -3% stamina per Lv, +10% bonus drop tiap 3 Lv."
	sk_legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sk_legend.add_theme_font_size_override("font_size", 10)
	sk_legend.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_MUTED)
	tab_sk.add_child(sk_legend)

	for sid in [_Skills.SKILL_MENAMBANG, _Skills.SKILL_MENEBANG, _Skills.SKILL_BERTARUNG]:
		var scard := PanelContainer.new()
		scard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scard.add_theme_stylebox_override("panel", _style_skill_card)
		var scol := VBoxContainer.new()
		scol.add_theme_constant_override("separation", 5)
		scard.add_child(scol)

		var slbl := Label.new()
		slbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slbl.clip_text = true
		slbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		slbl.add_theme_font_size_override("font_size", 11)
		slbl.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
		scol.add_child(slbl)

		var sbar := ProgressBar.new()
		sbar.custom_minimum_size = Vector2(0, 14)
		sbar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sbar.show_percentage = false
		var sfill := _UiTheme.make_flat_style(_UiTheme.COLOR_BAMBU, Color(0, 0, 0, 0), 0, 0)
		sbar.add_theme_stylebox_override("background", _UiTheme.make_flat_style(_UiTheme.COLOR_BAR_BG, _UiTheme.COLOR_KUNINGAN_DIM, 1, 0))
		sbar.add_theme_stylebox_override("fill", sfill)
		scol.add_child(sbar)

		tab_sk.add_child(scard)
		_skill_labels[sid] = slbl
		_skill_bars[sid] = sbar
		_skill_fill_styles[sid] = sfill

	var sk_note := Label.new()
	sk_note.text = "Tip: Slot perlengkapan radial & Pasif Aktif di panel kiri selalu aktif di semua tab. Klik slot terisi untuk melepas ke Tas."
	sk_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sk_note.add_theme_font_size_override("font_size", 10)
	sk_note.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_MUTED)
	tab_sk.add_child(sk_note)

	right_stack.add_child(tab_sk)
	_tab_contents.append(tab_sk)

	root.add_child(_bag_panel)

	# Floating hover tooltip (clamped to viewport, hidden on tab switch/close)
	_tooltip_panel = PanelContainer.new()
	_tooltip_panel.top_level = true
	_tooltip_panel.z_index = 100
	_tooltip_panel.visible = false
	_tooltip_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_panel.add_theme_stylebox_override("panel", _UiTheme.make_flat_style(_UiTheme.COLOR_CHARCOAL, _UiTheme.COLOR_KUNINGAN, 2, 8))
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
	btn.mouse_exited.connect(_on_bag_slot_unhover.bind(s_idx))
	btn.set_drag_forwarding(
		_get_drag_data_for.bind("inv", s_idx, btn),
		_can_drop_item_data.bind("inv", s_idx),
		_drop_item_data.bind("inv", s_idx)
	)

	if s_idx < 8:
		var hk := Label.new()
		hk.text = str(s_idx + 1)
		hk.position = Vector2(3, 1)
		hk.add_theme_font_size_override("font_size", 9)
		hk.add_theme_color_override("font_color", _UiTheme.COLOR_KUNINGAN_DIM)
		hk.add_theme_color_override("font_outline_color", _UiTheme.COLOR_OUTLINE)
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


func _make_station_slot_cell(
	parent: Control,
	slot_size: float,
	icon_px: int,
	hotkey_idx: int,
	on_press: Callable,
	on_hover: Callable
) -> Dictionary:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(slot_size, slot_size)
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.expand_icon = true
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	btn.add_theme_constant_override("icon_max_width", icon_px)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = ""
	btn.add_theme_stylebox_override("normal", _style_slot_idle)
	btn.add_theme_stylebox_override("hover", _style_slot_hover)
	btn.add_theme_stylebox_override("pressed", _style_slot_active)
	btn.pressed.connect(on_press)
	if on_hover.is_valid():
		btn.mouse_entered.connect(on_hover)
	btn.mouse_exited.connect(_hide_tooltip)

	if hotkey_idx >= 0 and hotkey_idx < 8:
		var hk := Label.new()
		hk.text = str(hotkey_idx + 1)
		hk.position = Vector2(3, 0)
		hk.add_theme_font_size_override("font_size", 9)
		hk.add_theme_color_override("font_color", _UiTheme.COLOR_KUNINGAN_DIM)
		hk.add_theme_color_override("font_outline_color", _UiTheme.COLOR_OUTLINE)
		hk.add_theme_constant_override("outline_size", 2)
		hk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(hk)

	var cnt_lbl := Label.new()
	cnt_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	cnt_lbl.offset_right = -2; cnt_lbl.offset_bottom = -1
	cnt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cnt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	cnt_lbl.add_theme_font_size_override("font_size", 10)
	cnt_lbl.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	cnt_lbl.add_theme_color_override("font_outline_color", _UiTheme.COLOR_BORDER_DARK)
	cnt_lbl.add_theme_constant_override("outline_size", 3)
	cnt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(cnt_lbl)

	parent.add_child(btn)
	return {"btn": btn, "cnt": cnt_lbl}


func _build_header_bar(
	parent: VBoxContainer,
	icon_key: String,
	title_text: String,
	subtitle_text: String,
	close_cb: Callable
) -> HBoxContainer:
	var bar := PanelContainer.new()
	bar.custom_minimum_size = Vector2(0, 38)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bar.add_theme_stylebox_override("panel", _style_header_bar if _style_header_bar != null else _UiTheme.make_nine_patch_style("header_bar", 4, 4))

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	bar.add_child(header)

	if not icon_key.is_empty():
		var ico := TextureRect.new()
		ico.texture = _UiTheme.get_texture(icon_key)
		ico.custom_minimum_size = Vector2(20, 20)
		ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		header.add_child(ico)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text_col.add_theme_constant_override("separation", 0)
	var title := Label.new()
	title.text = title_text
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	text_col.add_child(title)
	if not subtitle_text.is_empty():
		var sub := Label.new()
		sub.text = subtitle_text
		sub.clip_text = true
		sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sub.add_theme_font_size_override("font_size", 10)
		sub.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_MUTED)
		text_col.add_child(sub)
	header.add_child(text_col)

	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.custom_minimum_size = Vector2(28, 24)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_btn.add_theme_font_size_override("font_size", 11)
	_apply_button_theme(close_btn, false)
	close_btn.pressed.connect(close_cb)
	header.add_child(close_btn)

	parent.add_child(bar)
	return header


func _build_chest_panel(root: Control) -> void:
	_chest_panel = PanelContainer.new()
	_chest_panel.set_anchors_preset(Control.PRESET_CENTER)
	_chest_panel.offset_left = -260; _chest_panel.offset_top = -264
	_chest_panel.offset_right = 260; _chest_panel.offset_bottom = 200
	_chest_panel.visible = false
	_chest_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_chest_panel.add_theme_stylebox_override("panel", _style_panel_frame)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	_chest_panel.add_child(v)
	_build_header_bar(
		v,
		"tab_tas",
		"PETI KAYU (16 SLOT)",
		"Klik slot untuk memindah item antara Peti & Tas",
		func() -> void: _set_chest_open(false)
	)

	var chest_center := CenterContainer.new()
	var chest_grid := GridContainer.new()
	chest_grid.columns = 4
	chest_grid.add_theme_constant_override("h_separation", 5)
	chest_grid.add_theme_constant_override("v_separation", 4)
	chest_center.add_child(chest_grid)
	v.add_child(chest_center)

	_chest_slot_buttons.resize(_StationStore.CHEST_SLOTS)
	_chest_slot_counts.resize(_StationStore.CHEST_SLOTS)
	for i in range(_StationStore.CHEST_SLOTS):
		var cell := _make_station_slot_cell(
			chest_grid, 40.0, 25, -1,
			_on_chest_slot_pressed.bind(i),
			_on_chest_slot_hover.bind(i)
		)
		_chest_slot_buttons[i] = cell.btn
		_chest_slot_counts[i] = cell.cnt
		(cell.btn as Button).set_drag_forwarding(
			_get_drag_data_for.bind("chest", i, cell.btn),
			_can_drop_item_data.bind("chest", i),
			_drop_item_data.bind("chest", i)
		)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(360, 2)
	sep.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sep.color = _UiTheme.COLOR_KUNINGAN_DIM
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sep)

	var inv_lbl := Label.new()
	inv_lbl.text = "Tas Pemain (Klik untuk simpan ke Peti)"
	inv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inv_lbl.add_theme_font_size_override("font_size", 11)
	inv_lbl.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_MUTED)
	v.add_child(inv_lbl)

	var inv_center := CenterContainer.new()
	var inv_grid := GridContainer.new()
	inv_grid.columns = 8
	inv_grid.add_theme_constant_override("h_separation", 5)
	inv_grid.add_theme_constant_override("v_separation", 4)
	inv_center.add_child(inv_grid)
	v.add_child(inv_center)

	_chest_inv_buttons.resize(32)
	_chest_inv_counts.resize(32)
	for s_idx in range(8, 32):
		var cell := _make_station_slot_cell(
			inv_grid, 40.0, 24, -1,
			_on_chest_inv_slot_pressed.bind(s_idx),
			_on_station_inv_slot_hover.bind(s_idx, true)
		)
		_chest_inv_buttons[s_idx] = cell.btn
		_chest_inv_counts[s_idx] = cell.cnt
		(cell.btn as Button).set_drag_forwarding(
			_get_drag_data_for.bind("inv", s_idx, cell.btn),
			_can_drop_item_data.bind("inv", s_idx),
			_drop_item_data.bind("inv", s_idx)
		)
	for s_idx in range(0, 8):
		var cell := _make_station_slot_cell(
			inv_grid, 40.0, 24, s_idx,
			_on_chest_inv_slot_pressed.bind(s_idx),
			_on_station_inv_slot_hover.bind(s_idx, true)
		)
		_chest_inv_buttons[s_idx] = cell.btn
		_chest_inv_counts[s_idx] = cell.cnt
		(cell.btn as Button).set_drag_forwarding(
			_get_drag_data_for.bind("inv", s_idx, cell.btn),
			_can_drop_item_data.bind("inv", s_idx),
			_drop_item_data.bind("inv", s_idx)
		)

	root.add_child(_chest_panel)


func _build_furnace_panel(root: Control) -> void:
	_furnace_panel = PanelContainer.new()
	_furnace_panel.set_anchors_preset(Control.PRESET_CENTER)
	_furnace_panel.offset_left = -260; _furnace_panel.offset_top = -264
	_furnace_panel.offset_right = 260; _furnace_panel.offset_bottom = 200
	_furnace_panel.visible = false
	_furnace_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_furnace_panel.add_theme_stylebox_override("panel", _style_panel_frame)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	_furnace_panel.add_child(v)
	_build_header_bar(
		v,
		"tab_craft",
		"TUNGKU PELEBURAN",
		"Lebur bijih, pasir, tanah liat & masak bahan pangan",
		func() -> void: _set_furnace_open(false)
	)

	var stage_center := CenterContainer.new()
	var stage := HBoxContainer.new()
	stage.alignment = BoxContainer.ALIGNMENT_CENTER
	stage.add_theme_constant_override("separation", 20)
	stage_center.add_child(stage)
	v.add_child(stage_center)

	# Left column: Bahan -> Flame -> Bahan Bakar
	var left := VBoxContainer.new()
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 3)
	var in_lbl := Label.new()
	in_lbl.text = "Bahan"
	in_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	in_lbl.add_theme_font_size_override("font_size", 11)
	in_lbl.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	left.add_child(in_lbl)
	var in_center := CenterContainer.new()
	var in_cell := _make_station_slot_cell(
		in_center, 46.0, 28, -1,
		_on_furnace_input_pressed,
		_on_furnace_slot_hover.bind("input")
	)
	_furnace_input_btn = in_cell.btn
	_furnace_input_cnt = in_cell.cnt
	_furnace_input_btn.set_drag_forwarding(
		_get_drag_data_for.bind("furnace_input", 0, _furnace_input_btn),
		_can_drop_item_data.bind("furnace_input", 0),
		_drop_item_data.bind("furnace_input", 0)
	)
	left.add_child(in_center)

	_furnace_fuel_bar = ProgressBar.new()
	_furnace_fuel_bar.min_value = 0.0
	_furnace_fuel_bar.max_value = 1.0
	_furnace_fuel_bar.value = 0.0
	_furnace_fuel_bar.show_percentage = false
	_furnace_fuel_bar.custom_minimum_size = Vector2(98, 12)
	_furnace_fuel_fill = _UiTheme.make_flat_style(Color(0.98, 0.56, 0.14, 1.0), Color(0, 0, 0, 0), 0, 0)
	_furnace_fuel_bar.add_theme_stylebox_override("background", _UiTheme.make_flat_style(_UiTheme.COLOR_CHARCOAL, _UiTheme.COLOR_KUNINGAN_DIM, 1, 0))
	_furnace_fuel_bar.add_theme_stylebox_override("fill", _furnace_fuel_fill)
	left.add_child(_furnace_fuel_bar)

	_furnace_fuel_label = Label.new()
	_furnace_fuel_label.text = "Api: Padam"
	_furnace_fuel_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_furnace_fuel_label.add_theme_font_size_override("font_size", 10)
	_furnace_fuel_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_MUTED)
	left.add_child(_furnace_fuel_label)

	var fuel_lbl := Label.new()
	fuel_lbl.text = "Bahan Bakar"
	fuel_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fuel_lbl.add_theme_font_size_override("font_size", 11)
	fuel_lbl.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	left.add_child(fuel_lbl)
	var fuel_center := CenterContainer.new()
	var fuel_cell := _make_station_slot_cell(
		fuel_center, 46.0, 28, -1,
		_on_furnace_fuel_pressed,
		_on_furnace_slot_hover.bind("fuel")
	)
	_furnace_fuel_btn = fuel_cell.btn
	_furnace_fuel_cnt = fuel_cell.cnt
	_furnace_fuel_btn.set_drag_forwarding(
		_get_drag_data_for.bind("furnace_fuel", 0, _furnace_fuel_btn),
		_can_drop_item_data.bind("furnace_fuel", 0),
		_drop_item_data.bind("furnace_fuel", 0)
	)
	left.add_child(fuel_center)
	stage.add_child(left)

	# Middle column: animated arrow + progress bar + %/s
	var mid := VBoxContainer.new()
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 5)
	_furnace_arrow_label = Label.new()
	_furnace_arrow_label.text = "→"
	_furnace_arrow_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_furnace_arrow_label.add_theme_font_size_override("font_size", 22)
	_furnace_arrow_label.add_theme_color_override("font_color", _UiTheme.COLOR_KUNINGAN)
	mid.add_child(_furnace_arrow_label)

	_furnace_progress_bar = ProgressBar.new()
	_furnace_progress_bar.min_value = 0.0
	_furnace_progress_bar.max_value = 1.0
	_furnace_progress_bar.value = 0.0
	_furnace_progress_bar.show_percentage = false
	_furnace_progress_bar.custom_minimum_size = Vector2(120, 14)
	_furnace_progress_bar.add_theme_stylebox_override("background", _UiTheme.make_flat_style(_UiTheme.COLOR_CHARCOAL, _UiTheme.COLOR_KUNINGAN_DIM, 1, 0))
	_furnace_progress_bar.add_theme_stylebox_override("fill", _UiTheme.make_flat_style(_UiTheme.COLOR_KUNINGAN, Color(0, 0, 0, 0), 0, 0))
	mid.add_child(_furnace_progress_bar)

	_furnace_progress_label = Label.new()
	_furnace_progress_label.text = "0%"
	_furnace_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_furnace_progress_label.add_theme_font_size_override("font_size", 11)
	_furnace_progress_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	mid.add_child(_furnace_progress_label)
	stage.add_child(mid)

	# Right column: Hasil
	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 4)
	var out_lbl := Label.new()
	out_lbl.text = "Hasil (Klik Ambil)"
	out_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	out_lbl.add_theme_font_size_override("font_size", 11)
	out_lbl.add_theme_color_override("font_color", _UiTheme.COLOR_KUNINGAN)
	right.add_child(out_lbl)
	var out_center := CenterContainer.new()
	var out_cell := _make_station_slot_cell(
		out_center, 54.0, 32, -1,
		_on_furnace_output_pressed,
		_on_furnace_slot_hover.bind("output")
	)
	_furnace_output_btn = out_cell.btn
	_furnace_output_cnt = out_cell.cnt
	_furnace_output_btn.set_drag_forwarding(
		_get_drag_data_for.bind("furnace_output", 0, _furnace_output_btn),
		Callable(),
		Callable()
	)
	right.add_child(out_center)
	stage.add_child(right)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(360, 2)
	sep.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sep.color = _UiTheme.COLOR_KUNINGAN_DIM
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sep)

	var inv_lbl := Label.new()
	inv_lbl.text = "Tas Pemain (Klik item lebur/bahan bakar untuk masukkan)"
	inv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inv_lbl.add_theme_font_size_override("font_size", 11)
	inv_lbl.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_MUTED)
	v.add_child(inv_lbl)

	var inv_center := CenterContainer.new()
	var inv_grid := GridContainer.new()
	inv_grid.columns = 8
	inv_grid.add_theme_constant_override("h_separation", 5)
	inv_grid.add_theme_constant_override("v_separation", 4)
	inv_center.add_child(inv_grid)
	v.add_child(inv_center)

	_furnace_inv_buttons.resize(32)
	_furnace_inv_counts.resize(32)
	for s_idx in range(8, 32):
		var cell := _make_station_slot_cell(
			inv_grid, 40.0, 24, -1,
			_on_furnace_inv_slot_pressed.bind(s_idx),
			_on_station_inv_slot_hover.bind(s_idx, false)
		)
		_furnace_inv_buttons[s_idx] = cell.btn
		_furnace_inv_counts[s_idx] = cell.cnt
		(cell.btn as Button).set_drag_forwarding(
			_get_drag_data_for.bind("inv", s_idx, cell.btn),
			_can_drop_item_data.bind("inv", s_idx),
			_drop_item_data.bind("inv", s_idx)
		)
	for s_idx in range(0, 8):
		var cell := _make_station_slot_cell(
			inv_grid, 40.0, 24, s_idx,
			_on_furnace_inv_slot_pressed.bind(s_idx),
			_on_station_inv_slot_hover.bind(s_idx, false)
		)
		_furnace_inv_buttons[s_idx] = cell.btn
		_furnace_inv_counts[s_idx] = cell.cnt
		(cell.btn as Button).set_drag_forwarding(
			_get_drag_data_for.bind("inv", s_idx, cell.btn),
			_can_drop_item_data.bind("inv", s_idx),
			_drop_item_data.bind("inv", s_idx)
		)

	root.add_child(_furnace_panel)


func _build_forge_result_card(root: Control) -> void:
	_forge_result_card = PanelContainer.new()
	_forge_result_card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_forge_result_card.offset_left = -165; _forge_result_card.offset_top = -256
	_forge_result_card.offset_right = 165; _forge_result_card.offset_bottom = -184
	_forge_result_card.visible = false
	_forge_result_card.z_index = 40
	_forge_result_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_forge_result_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_forge_card_style = _UiTheme.make_flat_style(_UiTheme.COLOR_CHARCOAL, _UiTheme.COLOR_KUNINGAN, 2, 8)
	_forge_result_card.add_theme_stylebox_override("panel", _forge_card_style)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_forge_result_card.add_child(row)

	_forge_card_icon = TextureRect.new()
	_forge_card_icon.custom_minimum_size = Vector2(32, 32)
	_forge_card_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_forge_card_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_forge_card_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_forge_card_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_forge_card_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_forge_card_icon)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_forge_card_title = Label.new()
	_forge_card_title.clip_text = true
	_forge_card_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_forge_card_title.add_theme_font_size_override("font_size", 13)
	_forge_card_title.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	_forge_card_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_forge_card_title)
	_forge_card_detail = Label.new()
	_forge_card_detail.clip_text = true
	_forge_card_detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_forge_card_detail.add_theme_font_size_override("font_size", 11)
	_forge_card_detail.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_MUTED)
	_forge_card_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_forge_card_detail)
	row.add_child(col)

	root.add_child(_forge_result_card)


func _build_pause_panel(root: Control) -> void:
	_pause_panel = PanelContainer.new()
	_pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	_pause_panel.offset_left = -205; _pause_panel.offset_top = -200
	_pause_panel.offset_right = 205; _pause_panel.offset_bottom = 200
	_pause_panel.visible = false
	_pause_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pause_panel.add_theme_stylebox_override("panel", _style_panel_frame)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	_pause_panel.add_child(pv)

	_build_header_bar(
		pv,
		"tab_pause",
		"MENU PAUSE",
		"OurCraft v1.2 • Simpan Dunia & Pengaturan",
		func() -> void: set_pause_open(false)
	)

	var btn_resume := Button.new()
	btn_resume.text = "Lanjutkan Bermain"
	btn_resume.focus_mode = Control.FOCUS_NONE
	btn_resume.custom_minimum_size = Vector2(340, 30)
	btn_resume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_button_theme(btn_resume, true)
	btn_resume.pressed.connect(func() -> void: set_pause_open(false))
	pv.add_child(btn_resume)

	var btn_save := Button.new()
	btn_save.text = "Simpan Dunia (Manual)"
	btn_save.focus_mode = Control.FOCUS_NONE
	btn_save.custom_minimum_size = Vector2(340, 30)
	btn_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_button_theme(btn_save, false)
	btn_save.pressed.connect(_on_save_button_pressed)
	pv.add_child(btn_save)

	var btn_load := Button.new()
	btn_load.text = "Muat Dunia Tersimpan"
	btn_load.focus_mode = Control.FOCUS_NONE
	btn_load.custom_minimum_size = Vector2(340, 30)
	btn_load.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_button_theme(btn_load, false)
	btn_load.pressed.connect(func() -> void:
		_reset_all_forge_state()
		load_requested.emit()
		set_pause_open(false)
	)
	pv.add_child(btn_load)

	var btn_new := Button.new()
	btn_new.text = "Dunia Baru (Seed Acak)"
	btn_new.focus_mode = Control.FOCUS_NONE
	btn_new.custom_minimum_size = Vector2(340, 30)
	btn_new.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_button_theme(btn_new, false)
	btn_new.pressed.connect(func() -> void:
		_reset_all_forge_state()
		new_world_requested.emit()
		set_pause_open(false)
	)
	pv.add_child(btn_new)

	var settings_box := PanelContainer.new()
	settings_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_box.add_theme_stylebox_override("panel", _style_column_box)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 3)
	settings_box.add_child(sv)
	pv.add_child(settings_box)

	# Render Distance 3-8 slider
	_rd_value_label = Label.new()
	_rd_value_label.text = "Jarak Pandang: 5 chunk"
	_rd_value_label.add_theme_font_size_override("font_size", 11)
	_rd_value_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	sv.add_child(_rd_value_label)

	_rd_slider = HSlider.new()
	_rd_slider.min_value = 3
	_rd_slider.max_value = 8
	_rd_slider.step = 1
	_rd_slider.value = 5
	_rd_slider.focus_mode = Control.FOCUS_NONE
	_rd_slider.value_changed.connect(_on_rd_slider_changed)
	sv.add_child(_rd_slider)

	# Audio Volume + Mute
	_vol_value_label = Label.new()
	_vol_value_label.text = "Volume Audio: 80%"
	_vol_value_label.add_theme_font_size_override("font_size", 11)
	_vol_value_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	sv.add_child(_vol_value_label)

	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 1.0
	_vol_slider.step = 0.05
	_vol_slider.value = 0.8
	_vol_slider.focus_mode = Control.FOCUS_NONE
	_vol_slider.value_changed.connect(_on_vol_slider_changed)
	sv.add_child(_vol_slider)

	_mute_check = CheckBox.new()
	_mute_check.text = "Bisukan Audio"
	_mute_check.focus_mode = Control.FOCUS_NONE
	_mute_check.add_theme_font_size_override("font_size", 11)
	_mute_check.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	_mute_check.toggled.connect(_on_mute_toggled)
	sv.add_child(_mute_check)

	var btn_quit := Button.new()
	btn_quit.text = "Keluar Game"
	btn_quit.focus_mode = Control.FOCUS_NONE
	btn_quit.custom_minimum_size = Vector2(340, 30)
	btn_quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_button_theme(btn_quit, false)
	btn_quit.pressed.connect(func() -> void: quit_requested.emit())
	pv.add_child(btn_quit)

	root.add_child(_pause_panel)


func _build_death_panel(root: Control) -> void:
	_death_panel = PanelContainer.new()
	_death_panel.set_anchors_preset(Control.PRESET_CENTER)
	_death_panel.offset_left = -210; _death_panel.offset_top = -155
	_death_panel.offset_right = 210; _death_panel.offset_bottom = 75
	_death_panel.visible = false
	_death_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_death_panel.add_theme_stylebox_override("panel", _style_panel_frame)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 10)
	_death_panel.add_child(dv)

	var hdr_box := PanelContainer.new()
	hdr_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr_box.add_theme_stylebox_override("panel", _style_header_bar)
	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 8)
	hdr_box.add_child(hdr_row)
	var hdr_icon := TextureRect.new()
	hdr_icon.texture = _UiTheme.get_texture("hp")
	hdr_icon.custom_minimum_size = Vector2(20, 20)
	hdr_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hdr_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hdr_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr_row.add_child(hdr_icon)
	var hdr_txt := VBoxContainer.new()
	hdr_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_txt.add_theme_constant_override("separation", 0)
	hdr_row.add_child(hdr_txt)
	var title_lbl := Label.new()
	title_lbl.text = "KAMU TUMBANG"
	title_lbl.add_theme_font_size_override("font_size", 15)
	title_lbl.add_theme_color_override("font_color", Color(0.98, 0.78, 0.62, 1.0))
	hdr_txt.add_child(title_lbl)
	var sub_lbl := Label.new()
	sub_lbl.text = "Bangkit kembali di titik spawn terakhir"
	sub_lbl.add_theme_font_size_override("font_size", 11)
	sub_lbl.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_MUTED)
	hdr_txt.add_child(sub_lbl)
	dv.add_child(hdr_box)

	var cause_box := PanelContainer.new()
	cause_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cause_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cause_box.add_theme_stylebox_override("panel", _style_column_box)
	_death_cause_label = Label.new()
	_death_cause_label.text = "Kamu tumbang!"
	_death_cause_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_cause_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_death_cause_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_death_cause_label.add_theme_font_size_override("font_size", 14)
	_death_cause_label.add_theme_color_override("font_color", Color(0.98, 0.72, 0.66, 1.0))
	cause_box.add_child(_death_cause_label)
	dv.add_child(cause_box)

	_death_keep_bag_check = CheckBox.new()
	_death_keep_bag_check.text = "Simpan Tas"
	_death_keep_bag_check.button_pressed = true
	_death_keep_bag_check.focus_mode = Control.FOCUS_NONE
	_death_keep_bag_check.add_theme_font_size_override("font_size", 13)
	_death_keep_bag_check.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
	dv.add_child(_death_keep_bag_check)

	_death_respawn_btn = Button.new()
	_death_respawn_btn.text = "Bangun Kembali"
	_death_respawn_btn.focus_mode = Control.FOCUS_NONE
	_death_respawn_btn.custom_minimum_size = Vector2(360, 36)
	_death_respawn_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_button_theme(_death_respawn_btn, true)
	_death_respawn_btn.pressed.connect(_on_death_respawn_pressed)
	dv.add_child(_death_respawn_btn)

	root.add_child(_death_panel)


func show_death_screen(cause: String) -> void:
	_hide_tooltip()
	_close_bag_implicitly()
	if _chest_open:
		var prev_pos: Vector3i = _chest_pos
		_chest_open = false
		_animate_panel(_chest_panel, false)
		chest_panel_toggled.emit(prev_pos, false)
	if _furnace_open:
		_furnace_open = false
		_animate_panel(_furnace_panel, false)
	if _pause_open:
		_pause_open = false
		_animate_panel(_pause_panel, false)
		_set_tree_paused(false)
	if _death_cause_label != null:
		_death_cause_label.text = cause if not cause.is_empty() else "Kamu tumbang!"
	_death_open = true
	_animate_panel(_death_panel, true)
	_sync_ui_cursor_state()


func hide_death_screen() -> void:
	_death_open = false
	_animate_panel(_death_panel, false)
	_sync_ui_cursor_state()


func is_death_screen_open() -> bool:
	return _death_open


func _on_death_respawn_pressed() -> void:
	var keep_bag: bool = _death_keep_bag_check == null or _death_keep_bag_check.button_pressed
	hide_death_screen()
	respawn_confirmed.emit(not keep_bag)


func show_toast_message(msg: String) -> void:
	_push_text_toast("msg_%d" % Time.get_ticks_msec(), msg)


func is_bag_open() -> bool:
	return _bag_open


func is_chest_open() -> bool:
	return _chest_open


func is_furnace_open() -> bool:
	return _furnace_open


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


func _make_medallion_style(modulate_col: Color) -> StyleBox:
	var tex: Texture2D = _UiTheme.get_texture("dock_medallion")
	if tex == null:
		return _UiTheme.make_flat_style(
			_UiTheme.COLOR_RIMBA.lightened(0.08 if modulate_col.r > 1.05 else 0.0),
			_UiTheme.COLOR_KUNINGAN,
			2,
			2
		)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.modulate_color = modulate_col
	return sb


func _show_tooltip_text(txt: String, anchor_pos: Vector2) -> void:
	if _tooltip_panel == null or _tooltip_label == null or txt.is_empty():
		_hide_tooltip()
		return
	_tooltip_label.text = txt
	_tooltip_panel.visible = true
	_position_tooltip(anchor_pos)


func _pop_control(ctrl: Control, peak: float = 1.10, dur: float = 0.14, delay: float = 0.0) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	var cid: int = ctrl.get_instance_id()
	var sz: Vector2 = ctrl.size
	if sz.x < 1.0 or sz.y < 1.0:
		sz = ctrl.custom_minimum_size
	ctrl.pivot_offset = sz * 0.5
	ctrl.scale = Vector2.ONE
	_control_pop_tweens[cid] = {
		"ctrl": ctrl,
		"peak": maxf(1.0, peak),
		"dur": maxf(0.04, dur),
		"delay": maxf(0.0, delay),
		"elapsed": 0.0,
	}


func pulse_dock_medallion() -> void:
	_pop_control(_dock_bag_medallion, 1.14, 0.16)


func _pop_active_passive_sockets() -> void:
	for i in range(mini(_passive_socket_buttons.size(), _passive_socket_meta.size())):
		var meta: Dictionary = _passive_socket_meta[i]
		if int(meta.get("passive_id", 0)) != _Items.PASSIVE_NONE:
			_pop_control(_passive_socket_buttons[i], 1.12, 0.15, float(i) * 0.025)


func _on_dock_tooltip_hover(txt: String) -> void:
	if _pause_open:
		return
	var vp := get_viewport()
	var mpos: Vector2 = vp.get_mouse_position() if vp != null else Vector2(576.0, 560.0)
	_show_tooltip_text(txt, mpos)


func _on_dock_menu_hover(key: String, txt: String) -> void:
	_on_dock_tooltip_hover(txt)
	if not _pause_open and _dock_menu_buttons.has(key):
		_pop_control(_dock_menu_buttons[key] as Control, 1.09, 0.13)


func _on_dock_menu_pressed(key: String) -> void:
	if _death_open:
		return
	_hide_tooltip()
	if _dock_menu_buttons.has(key):
		_pop_control(_dock_menu_buttons[key] as Control, 1.12, 0.14)
	if key == "pause":
		set_pause_open(not _pause_open)
		return
	# Never open or switch Menu E behind an active Pause modal.
	if _pause_open:
		return
	var target_tab: int = -1
	match key:
		"tas":
			target_tab = 0
		"craft":
			target_tab = 1
		"skill":
			target_tab = 2
	if target_tab < 0:
		return
	if _bag_open and _active_tab == target_tab:
		_set_bag_open(false)
	elif _bag_open:
		set_bag_tab(target_tab)
	else:
		_active_tab = target_tab
		_set_bag_open(true)


func _on_dock_bag_medallion_pressed() -> void:
	if _pause_open or _death_open:
		return
	_hide_tooltip()
	pulse_dock_medallion()
	_set_bag_open(not _bag_open)


func _show_tooltip_item(
	item_id: int,
	rarity: int,
	passive_id: int,
	count: int,
	anchor_pos: Vector2,
	is_equipped: bool = false
) -> void:
	if _tooltip_panel == null or _tooltip_label == null or item_id == _Blocks.UDARA:
		_hide_tooltip()
		return
	var is_creative: bool = inventory != null and bool(inventory.creative_mode)
	var txt: String = _UiTheme.build_item_tooltip_text(item_id, rarity, passive_id, count, is_creative, is_equipped)
	if txt.is_empty():
		_hide_tooltip()
		return
	_tooltip_label.text = txt
	_tooltip_panel.visible = true
	_position_tooltip(anchor_pos)


func _on_bag_slot_hover(slot_idx: int) -> void:
	_hovered_bag_slot = slot_idx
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


func _on_bag_slot_unhover(slot_idx: int) -> void:
	if _hovered_bag_slot == slot_idx:
		_hovered_bag_slot = -1
	_hide_tooltip()


func _on_station_inv_slot_hover(slot_idx: int, is_chest: bool) -> void:
	if (is_chest and not _chest_open) or (not is_chest and not _furnace_open) or inventory == null:
		return
	var s: Dictionary = inventory.get_slot(slot_idx)
	var bid: int = int(s.get("block_id", _Blocks.UDARA))
	if bid == _Blocks.UDARA:
		_hide_tooltip()
		return
	var vp := get_viewport()
	var mpos: Vector2 = vp.get_mouse_position() if vp != null else Vector2(200.0, 200.0)
	_show_tooltip_item(bid, int(s.get("rarity", 0)), int(s.get("passive_id", 0)), int(s.get("count", 1)), mpos, true)


func _on_chest_slot_hover(chest_slot: int) -> void:
	if not _chest_open or station_store == null or not station_store.has_method("get_chest_slots"):
		return
	var slots: Array[Dictionary] = station_store.get_chest_slots(_chest_pos)
	if chest_slot < 0 or chest_slot >= slots.size():
		_hide_tooltip()
		return
	var s: Dictionary = slots[chest_slot]
	var bid: int = int(s.get("id", 0))
	if bid == _Blocks.UDARA:
		_hide_tooltip()
		return
	var vp := get_viewport()
	var mpos: Vector2 = vp.get_mouse_position() if vp != null else Vector2(200.0, 200.0)
	_show_tooltip_item(bid, int(s.get("rarity", 0)), int(s.get("passive", 0)), int(s.get("count", 1)), mpos, true)


func _on_furnace_slot_hover(kind: String) -> void:
	if not _furnace_open or station_store == null or not station_store.has_method("get_furnace"):
		return
	var f: Dictionary = station_store.get_furnace(_furnace_pos)
	var bid: int = 0
	var cnt: int = 0
	match kind:
		"input":
			bid = int(f.get("input_id", 0)); cnt = int(f.get("input_cnt", 0))
		"fuel":
			bid = int(f.get("fuel_id", 0)); cnt = int(f.get("fuel_cnt", 0))
		"output":
			bid = int(f.get("output_id", 0)); cnt = int(f.get("output_cnt", 0))
	if bid == _Blocks.UDARA or cnt <= 0:
		_hide_tooltip()
		return
	var vp := get_viewport()
	var mpos: Vector2 = vp.get_mouse_position() if vp != null else Vector2(200.0, 200.0)
	_show_tooltip_item(bid, 0, 0, cnt, mpos, true)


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
	_show_tooltip_item(bid, int(eq.get("rarity", 0)), int(eq.get("passive_id", 0)), 1, mpos, true)


func _on_passive_socket_hover(p_idx: int) -> void:
	if not _bag_open or p_idx < 0 or p_idx >= _passive_socket_meta.size():
		return
	var meta: Dictionary = _passive_socket_meta[p_idx]
	if meta.is_empty():
		_hide_tooltip()
		return
	var pv: int = int(meta.get("passive_id", 0))
	var bid: int = int(meta.get("block_id", _Blocks.UDARA))
	var rv: int = int(meta.get("rarity", 0))
	if pv == _Items.PASSIVE_NONE or bid == _Blocks.UDARA:
		_hide_tooltip()
		return
	var txt: String = "Pasif: %s\n%s\nSumber: %s" % [
		_Items.get_passive_name(pv),
		_Items.get_passive_desc(pv),
		_Items.get_display_name(bid, rv),
	]
	var vp := get_viewport()
	var mpos: Vector2 = vp.get_mouse_position() if vp != null else Vector2(200.0, 200.0)
	_show_tooltip_text(txt, mpos)


func _on_sort_storage_pressed() -> void:
	if inventory == null:
		return
	_hide_tooltip()
	var had_swap: bool = _swap_source >= 0
	_swap_source = -1
	if inventory.sort_storage_slots():
		_push_text_toast("sort", "Tas dirapikan")
		if _sort_btn != null:
			_flash_button(_sort_btn)
		var cascade_idx: int = 0
		for si in range(8, mini(32, _bag_buttons.size())):
			var slot_d: Dictionary = inventory.get_slot(si)
			if int(slot_d.get("block_id", _Blocks.UDARA)) != _Blocks.UDARA and int(slot_d.get("count", 0)) > 0:
				var delay_s: float = minf(float(cascade_idx) * 0.014, 0.22)
				_pop_control(_bag_buttons[si], 1.09, 0.13, delay_s)
				cascade_idx += 1
	else:
		if had_swap:
			_refresh_slots()
		_push_text_toast("sort", "Tas sudah rapi")


func _animate_panel(panel: Control, open: bool, use_pause_process: bool = false) -> void:
	if panel == null:
		return
	var pkey: int = panel.get_instance_id()
	if _panel_tweens.has(pkey):
		var old_tw: Tween = _panel_tweens[pkey]
		if old_tw != null and old_tw.is_valid():
			old_tw.kill()
		_panel_tweens.erase(pkey)
	if not open:
		panel.visible = false
		panel.modulate.a = 1.0
		panel.scale = Vector2.ONE
		return
	var sz: Vector2 = panel.size
	if sz.x < 1.0 or sz.y < 1.0:
		sz = Vector2(panel.offset_right - panel.offset_left, panel.offset_bottom - panel.offset_top)
	panel.pivot_offset = sz * 0.5
	panel.visible = true
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.95, 0.95)
	if not is_inside_tree():
		panel.modulate.a = 1.0
		panel.scale = Vector2.ONE
		return
	var tw: Tween = create_tween()
	if tw == null:
		panel.modulate.a = 1.0
		panel.scale = Vector2.ONE
		return
	if use_pause_process:
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, PANEL_ANIM_DURATION)
	tw.tween_property(panel, "scale", Vector2.ONE, PANEL_ANIM_DURATION)
	_panel_tweens[pkey] = tw


func _close_bag_implicitly() -> void:
	if not _bag_open:
		return
	_bag_open = false
	_forced_forge_mode = false
	_forge_world_pos = Vector3i.ZERO
	_has_forge_world_pos = false
	_swap_source = -1
	_animate_panel(_bag_panel, false)


func _resolve_forge_world_pos() -> Dictionary:
	if _has_forge_world_pos:
		return {"found": true, "pos": _forge_world_pos}
	if interactor != null:
		var hit: Variant = interactor.get("_current_hit")
		if hit is Dictionary and bool(hit.get("hit", false)) and int(hit.get("block_id", 0)) == _Blocks.MEJA_TEMPA:
			return {"found": true, "pos": hit.get("block", Vector3i.ZERO)}
		if interactor.has_method("find_nearest_forge_pos"):
			var near_res: Dictionary = interactor.find_nearest_forge_pos()
			if bool(near_res.get("found", false)):
				return near_res
	if chunk_manager != null and player_body != null and chunk_manager.has_method("find_nearest_block_in_radius"):
		var ppos: Vector3 = player_body.global_position if player_body.is_inside_tree() else player_body.position
		var cm_res: Dictionary = chunk_manager.find_nearest_block_in_radius(ppos, _Blocks.MEJA_TEMPA, 4.0)
		if bool(cm_res.get("found", false)):
			return cm_res
	return {"found": false, "pos": Vector3i.ZERO}


func open_forge_panel(wpos: Vector3i = _INVALID_FORGE_POS) -> void:
	_has_forge_world_pos = false
	_forge_world_pos = Vector3i.ZERO
	if wpos != _INVALID_FORGE_POS:
		_forge_world_pos = wpos
		_has_forge_world_pos = true
	else:
		var resolved: Dictionary = _resolve_forge_world_pos()
		if bool(resolved.get("found", false)):
			_forge_world_pos = resolved.get("pos", Vector3i.ZERO)
			_has_forge_world_pos = true
	_forced_forge_mode = true
	if _pause_open:
		_pause_open = false
		_animate_panel(_pause_panel, false)
		_set_tree_paused(false)
	_set_chest_open(false)
	_set_furnace_open(false)
	_set_bag_open(true)
	set_bag_tab(1)


func open_chest_panel(wpos: Vector3i) -> void:
	if _pause_open:
		_pause_open = false
		_animate_panel(_pause_panel, false)
		_set_tree_paused(false)
	_close_bag_implicitly()
	if _furnace_open:
		_furnace_open = false
		_animate_panel(_furnace_panel, false)
	var should_emit_open: bool = (not _chest_open) or (_chest_pos != wpos)
	if _chest_open and _chest_pos != wpos:
		chest_panel_toggled.emit(_chest_pos, false)
	_chest_pos = wpos
	_chest_open = true
	_hide_tooltip()
	_sync_ui_cursor_state()
	_refresh_chest_panel()
	_animate_panel(_chest_panel, true)
	if should_emit_open:
		chest_panel_toggled.emit(wpos, true)


func _set_chest_open(open: bool) -> void:
	if not open:
		if not _chest_open:
			return
		var prev_pos: Vector3i = _chest_pos
		_chest_open = false
		_hide_tooltip()
		_animate_panel(_chest_panel, false)
		_sync_ui_cursor_state()
		_refresh_slots()
		chest_panel_toggled.emit(prev_pos, false)
	else:
		open_chest_panel(_chest_pos)


func open_furnace_panel(wpos: Vector3i) -> void:
	if _pause_open:
		_pause_open = false
		_animate_panel(_pause_panel, false)
		_set_tree_paused(false)
	_close_bag_implicitly()
	if _chest_open:
		var prev_pos: Vector3i = _chest_pos
		_chest_open = false
		_animate_panel(_chest_panel, false)
		chest_panel_toggled.emit(prev_pos, false)
	_furnace_pos = wpos
	_furnace_open = true
	_hide_tooltip()
	_sync_ui_cursor_state()
	_refresh_furnace_panel()
	_animate_panel(_furnace_panel, true)


func _set_furnace_open(open: bool) -> void:
	if not open:
		if not _furnace_open:
			return
		_furnace_open = false
		_hide_tooltip()
		_animate_panel(_furnace_panel, false)
		_sync_ui_cursor_state()
		_refresh_slots()
	else:
		open_furnace_panel(_furnace_pos)


func set_pause_open(open: bool) -> void:
	if open:
		_hide_tooltip()
		_close_bag_implicitly()
	if open and _chest_open:
		var prev_pos: Vector3i = _chest_pos
		_chest_open = false
		_animate_panel(_chest_panel, false)
		chest_panel_toggled.emit(prev_pos, false)
	if open and _furnace_open:
		_furnace_open = false
		_animate_panel(_furnace_panel, false)
	_pause_open = open
	_animate_panel(_pause_panel, open, true)
	_set_tree_paused(open)
	if open:
		_refresh_pause_controls()
	_sync_ui_cursor_state()


func _set_bag_open(open: bool) -> void:
	if open and _pause_open:
		_pause_open = false
		_animate_panel(_pause_panel, false)
		_set_tree_paused(false)
	if open and _chest_open:
		var prev_pos: Vector3i = _chest_pos
		_chest_open = false
		_animate_panel(_chest_panel, false)
		chest_panel_toggled.emit(prev_pos, false)
	if open and _furnace_open:
		_furnace_open = false
		_animate_panel(_furnace_panel, false)
	_bag_open = open
	if not open:
		_forced_forge_mode = false
		_forge_world_pos = Vector3i.ZERO
		_has_forge_world_pos = false
		_hide_tooltip()
	_swap_source = -1
	_animate_panel(_bag_panel, open)
	_sync_ui_cursor_state()
	if open:
		set_bag_tab(_active_tab)
	else:
		_refresh_slots()


func _sync_ui_cursor_state() -> void:
	var any_open: bool = _bag_open or _chest_open or _furnace_open or _pause_open or _death_open
	if _drag_drop_backdrop != null:
		_drag_drop_backdrop.visible = (_bag_open or _chest_open or _furnace_open) and not _pause_open and not _death_open
	if not _bag_open:
		_hovered_bag_slot = -1
	if player_body != null:
		player_body.ui_open = any_open
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if any_open else Input.MOUSE_MODE_CAPTURED)


func handle_escape_key() -> void:
	if _death_open:
		return
	if _chest_open:
		_set_chest_open(false)
	elif _furnace_open:
		_set_furnace_open(false)
	elif _bag_open:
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


func _clear_forge_state() -> void:
	_forge_state = {
		"active": false,
		"elapsed": 0.0,
		"duration": FORGE_DURATION,
		"world_pos": Vector3i.ZERO,
		"output_id": 0,
		"output_count": 0,
		"rarity": 0,
		"passive_id": 0,
		"recipe_id": "",
		"recipe_name": "",
		"strikes_played": 0,
	}
	if _forge_progress_bar != null:
		_forge_progress_bar.visible = false
		_forge_progress_bar.value = 0.0
	if _forge_progress_label != null:
		_forge_progress_label.text = ""


func _reset_all_forge_state() -> void:
	_clear_forge_state()
	_pending_forge_deliveries.clear()


func reset_session_ui() -> void:
	for entry in _control_pop_tweens.values():
		var c: Control = entry.ctrl as Control
		if is_instance_valid(c):
			c.scale = Vector2.ONE
	_control_pop_tweens.clear()
	_reset_all_forge_state()
	_forge_card_timer = 0.0
	_forge_card_age = 0.0
	if _forge_result_card != null:
		_forge_result_card.visible = false
	_set_chest_open(false)
	_set_furnace_open(false)
	_set_bag_open(false)
	hide_death_screen()
	_forge_world_pos = Vector3i.ZERO
	_has_forge_world_pos = false
	_forced_forge_mode = false
	_swap_source = -1
	_hide_tooltip()
	_refresh_slots()


func _flush_pending_forge_deliveries() -> void:
	if _flushing_forge_deliveries or _pending_forge_deliveries.is_empty() or inventory == null:
		return
	_flushing_forge_deliveries = true
	var i: int = 0
	while i < _pending_forge_deliveries.size():
		var entry: Dictionary = _pending_forge_deliveries[i]
		var iid: int = int(entry.id)
		var cnt: int = int(entry.count)
		var rv: int = int(entry.rarity)
		var pv: int = int(entry.passive_id)
		if not inventory.has_space_for_item(iid, 1):
			i += 1
			continue
		var rem: int = int(inventory.add_item(iid, cnt, rv, pv))
		if rem <= 0:
			_pending_forge_deliveries.remove_at(i)
		else:
			entry.count = rem
			i += 1
	_flushing_forge_deliveries = false


func _on_craft_recipe_pressed(recipe_id: String) -> void:
	if inventory == null:
		return
	var rec: Dictionary = _Recipes.get_recipe(recipe_id)
	if rec.is_empty():
		_push_text_toast("craft", "Resep tidak dikenal.")
		return
	var at_forge: bool = is_forge_mode()
	var use_cat: bool = at_forge and _catalyst_check != null and _catalyst_check.button_pressed

	# Hand recipes remain instant.
	if not bool(rec.requires_forge):
		var res: Dictionary = _Recipes.craft(recipe_id, inventory, skill_system, at_forge, use_cat)
		_push_text_toast("craft", str(res.message))
		if bool(res.ok):
			if audio_manager != null and audio_manager.has_method("play_craft"):
				audio_manager.play_craft(int(res.rarity) >= _Items.RARITY_LANGKA)
			for entry in _recipe_rows:
				if str(entry.recipe.id) == recipe_id:
					_pop_control(entry.btn as Control, 1.12, 0.14)
					break
		_refresh_all_panels()
		return

	# Forge recipes run a 0.45s queue; ignore duplicate clicks while active.
	if bool(_forge_state.active):
		return
	if not at_forge:
		_push_text_toast("craft", "Butuh Meja Tempa!")
		return
	if not _Recipes.can_craft(recipe_id, inventory, at_forge, use_cat):
		_push_text_toast("craft", "Bahan belum cukup.")
		return

	var out_id: int = int(rec.output_id)
	var out_cnt: int = int(rec.output_count)
	var is_creative: bool = bool(inventory.creative_mode)
	var reqs: Array[Dictionary] = _Recipes.get_effective_ingredients(rec, use_cat)
	var has_space: bool = inventory.has_space_for_item(out_id, out_cnt)
	if not has_space and not is_creative:
		for ing in reqs:
			if inventory.will_consume_free_a_slot(_Recipes._ingredient_pred(ing), int(ing.count)):
				has_space = true
				break
	if not has_space:
		inventory.inventory_full.emit(out_id, out_cnt)
		_push_text_toast("craft", "Tas penuh!")
		return

	# Consume ingredients atomically on start so closing Menu E mid-strike never loses or duplicates items.
	if not is_creative:
		for ing in reqs:
			inventory.consume_matching(_Recipes._ingredient_pred(ing), int(ing.count))

	var local_rng := RandomNumberGenerator.new()
	local_rng.randomize()
	var skill_lv: int = 1
	if skill_system != null and skill_system.has_method("get_level"):
		skill_lv = int(skill_system.get_level(int(rec.skill_id)))
	var rarity: int = _Recipes.roll_rarity(rec, skill_lv, use_cat, local_rng)
	var passive_id: int = _Recipes.roll_passive(out_id, rarity, local_rng)

	var resolved: Dictionary = _resolve_forge_world_pos()
	var has_world_pos: bool = bool(resolved.get("found", false))
	var target_wpos: Vector3i = resolved.get("pos", Vector3i.ZERO) if has_world_pos else Vector3i.ZERO
	var has_world_ctx: bool = chunk_manager != null or (interactor != null and interactor.get("chunk_manager") != null)

	_forge_state = {
		"active": true,
		"elapsed": 0.0,
		"duration": FORGE_DURATION,
		"world_pos": target_wpos,
		"output_id": out_id,
		"output_count": out_cnt,
		"rarity": rarity,
		"passive_id": passive_id,
		"recipe_id": recipe_id,
		"recipe_name": str(rec.name),
		"strikes_played": 0,
	}
	_update_forge_progress_ui()
	if has_world_pos or not has_world_ctx:
		forge_started.emit(target_wpos, out_id, rarity)
	_refresh_all_panels()


func _complete_active_forge() -> void:
	if not bool(_forge_state.active):
		return
	var wpos: Vector3i = _forge_state.world_pos
	var out_id: int = int(_forge_state.output_id)
	var out_cnt: int = int(_forge_state.output_count)
	var rarity: int = int(_forge_state.rarity)
	var passive_id: int = int(_forge_state.passive_id)
	_clear_forge_state()

	var undelivered: int = 0
	if inventory != null:
		undelivered = int(inventory.add_item(out_id, out_cnt, rarity, passive_id))
		if undelivered > 0:
			_pending_forge_deliveries.append({
				"id": out_id,
				"count": undelivered,
				"rarity": rarity,
				"passive_id": passive_id,
			})
	var msg: String = "Dibuat: %s" % _Items.get_display_name(out_id, rarity)
	if out_cnt > 1:
		msg = "Dibuat: %s x%d" % [_Items.get_item_name(out_id), out_cnt]
	elif passive_id != _Items.PASSIVE_NONE:
		msg += " [%s]" % _Items.get_passive_name(passive_id)
	if undelivered > 0:
		msg = "Tas penuh! Hasil tempa (%s) menunggu slot kosong." % _Items.get_item_name(out_id)
	_push_text_toast("craft", msg)
	if audio_manager != null and audio_manager.has_method("play_craft"):
		audio_manager.play_craft(rarity >= _Items.RARITY_LANGKA)
	_show_forge_result_card(out_id, out_cnt, rarity, passive_id)
	forge_completed.emit(wpos, out_id, rarity, passive_id)
	_refresh_all_panels()


func _update_forge_progress_ui() -> void:
	if _forge_progress_bar == null or _forge_progress_label == null:
		return
	if not bool(_forge_state.active):
		_forge_progress_bar.visible = false
		_forge_progress_bar.value = 0.0
		_forge_progress_label.text = ""
		return
	var ratio: float = clampf(float(_forge_state.elapsed) / maxf(0.01, float(_forge_state.duration)), 0.0, 1.0)
	_forge_progress_bar.visible = true
	_forge_progress_bar.value = ratio
	_forge_progress_label.text = "Menempa %s... %d%%" % [str(_forge_state.recipe_name), int(round(ratio * 100.0))]


func _show_forge_result_card(item_id: int, count: int, rarity: int, passive_id: int) -> void:
	if _forge_result_card == null:
		return
	_forge_card_timer = FORGE_CARD_DURATION
	_forge_card_age = 0.0
	_forge_card_rarity = rarity
	if _forge_card_icon != null:
		_forge_card_icon.texture = _Assets.get_item_icon(item_id)
	if _forge_card_title != null:
		_forge_card_title.text = (
			"%s x%d" % [_Items.get_item_name(item_id), count] if count > 1
			else _Items.get_display_name(item_id, rarity)
		)
		_forge_card_title.add_theme_color_override("font_color", _Items.get_rarity_color(rarity))
	if _forge_card_detail != null:
		if passive_id != _Items.PASSIVE_NONE:
			_forge_card_detail.text = "%s: %s" % [_Items.get_passive_name(passive_id), _Items.get_passive_desc(passive_id)]
		elif _Items.is_gear(item_id):
			_forge_card_detail.text = "Hasil Tempa • %s" % _Items.get_rarity_name(rarity)
		else:
			_forge_card_detail.text = "Berhasil ditempa!"
	if _forge_card_style != null:
		_forge_card_style.border_color = _Items.get_rarity_color(rarity) if rarity >= _Items.RARITY_LANGKA else _UiTheme.COLOR_KUNINGAN
	_forge_result_card.visible = true
	_forge_result_card.modulate.a = 1.0
	_forge_result_card.offset_top = -238.0
	_forge_result_card.offset_bottom = -166.0
	_forge_result_card.scale = Vector2.ONE


func _snapshot_inv_slots() -> Array[Dictionary]:
	var snap: Array[Dictionary] = []
	if inventory == null or not inventory.has_method("get_slot"):
		return snap
	for i in range(32):
		snap.append(inventory.get_slot(i).duplicate())
	return snap


func _is_btn_flashing(btn: Button) -> bool:
	for fl in _slot_flashes:
		if fl.btn == btn:
			return true
	return false


func _flash_button(btn: Button, duration: float = SLOT_FLASH_SEC) -> void:
	if btn == null:
		return
	for i in range(_slot_flashes.size() - 1, -1, -1):
		if _slot_flashes[i].btn == btn:
			_slot_flashes.remove_at(i)
	_pop_control(btn, 1.12, duration)
	btn.add_theme_stylebox_override("normal", _style_slot_flash)
	_slot_flashes.append({"btn": btn, "remaining": duration, "duration": duration})


func _on_chest_changed(wpos: Vector3i) -> void:
	if _chest_open and wpos == _chest_pos:
		_refresh_chest_panel()


func _on_save_button_pressed() -> void:
	if bool(_forge_state.active):
		_complete_active_forge()
	_flush_pending_forge_deliveries()
	save_requested.emit()


func _on_furnace_output_ready(wpos: Vector3i, _item_id: int) -> void:
	if _furnace_open and wpos == _furnace_pos:
		_flash_button(_furnace_output_btn)
		if audio_manager != null and audio_manager.has_method("play_craft"):
			audio_manager.play_craft(false)
		_update_furnace_live_ui(true)


func _on_chest_slot_pressed(chest_slot: int) -> void:
	if not _chest_open or station_store == null or inventory == null:
		return
	_hide_tooltip()
	var before: Array[Dictionary] = _snapshot_inv_slots()
	if station_store.transfer_chest_to_inv(_chest_pos, chest_slot, inventory):
		_refresh_chest_panel()
		for i in range(mini(before.size(), _chest_inv_buttons.size())):
			var after_s: Dictionary = inventory.get_slot(i)
			if int(after_s.get("block_id", 0)) != int(before[i].get("block_id", 0)) or int(after_s.get("count", 0)) != int(before[i].get("count", 0)):
				_flash_button(_chest_inv_buttons[i])
	else:
		_push_text_toast("chest", "Tas penuh atau slot kosong.")


func _on_chest_inv_slot_pressed(inv_slot: int) -> void:
	if not _chest_open or station_store == null or inventory == null:
		return
	_hide_tooltip()
	var before: Array[Dictionary] = station_store.get_chest_slots(_chest_pos)
	if station_store.transfer_inv_to_chest(_chest_pos, inventory, inv_slot):
		_refresh_chest_panel()
		var after: Array[Dictionary] = station_store.get_chest_slots(_chest_pos)
		for i in range(mini(before.size(), after.size())):
			if int(after[i].get("id", 0)) != int(before[i].get("id", 0)) or int(after[i].get("count", 0)) != int(before[i].get("count", 0)):
				_flash_button(_chest_slot_buttons[i])
	else:
		_push_text_toast("chest", "Peti penuh atau slot kosong.")


func _on_furnace_inv_slot_pressed(inv_slot: int) -> void:
	if not _furnace_open or station_store == null or inventory == null:
		return
	_hide_tooltip()
	var s: Dictionary = inventory.get_slot(inv_slot)
	var bid: int = int(s.get("block_id", 0))
	if bid == _Blocks.UDARA or int(s.get("count", 0)) <= 0:
		return
	if not _StationStore.get_smelt_recipe(bid).is_empty():
		if station_store.insert_furnace_input(_furnace_pos, inventory, inv_slot):
			_flash_button(_furnace_input_btn)
			_refresh_furnace_panel()
		else:
			_push_text_toast("furnace", "Slot Bahan tidak cocok atau penuh.")
	elif _StationStore.get_fuel_duration(bid) > 0.0:
		if station_store.insert_furnace_fuel(_furnace_pos, inventory, inv_slot):
			_flash_button(_furnace_fuel_btn)
			_refresh_furnace_panel()
		else:
			_push_text_toast("furnace", "Slot Bahan Bakar tidak cocok atau penuh.")
	else:
		_push_text_toast("furnace", "Item tidak bisa dilebur atau dijadikan bahan bakar.")


func _withdraw_furnace_slot(is_fuel: bool) -> void:
	if not _furnace_open or station_store == null or inventory == null:
		return
	var f: Dictionary = station_store.get_furnace(_furnace_pos) if station_store.has_method("get_furnace") else {}
	var item_id: int = int(f.get("fuel_id", 0) if is_fuel else f.get("input_id", 0))
	var item_cnt: int = int(f.get("fuel_cnt", 0) if is_fuel else f.get("input_cnt", 0))
	if item_id == 0 or item_cnt <= 0:
		var hint: String = "Klik bahan bakar di Tas untuk memasukkan." if is_fuel else "Klik bahan lebur di Tas untuk memasukkan."
		_push_text_toast("furnace_hint", hint)
		return
	_hide_tooltip()
	var before: Array[Dictionary] = _snapshot_inv_slots()
	var taken: int = int(
		station_store.take_furnace_fuel(_furnace_pos, inventory) if is_fuel
		else station_store.take_furnace_input(_furnace_pos, inventory)
	)
	if taken > 0:
		_refresh_furnace_panel()
		for i in range(mini(before.size(), _furnace_inv_buttons.size())):
			var after_s: Dictionary = inventory.get_slot(i)
			if int(after_s.get("block_id", 0)) != int(before[i].get("block_id", 0)) or int(after_s.get("count", 0)) != int(before[i].get("count", 0)):
				_flash_button(_furnace_inv_buttons[i])
		_push_text_toast("furnace", "Diambil: %s x%d" % [_Items.get_item_name(item_id), taken])
	else:
		_push_text_toast("furnace", "Tas penuh!")


func _on_furnace_input_pressed() -> void:
	_withdraw_furnace_slot(false)


func _on_furnace_fuel_pressed() -> void:
	_withdraw_furnace_slot(true)


func _on_furnace_output_pressed() -> void:
	if not _furnace_open or station_store == null or inventory == null:
		return
	_hide_tooltip()
	var before: Array[Dictionary] = _snapshot_inv_slots()
	var taken: int = int(station_store.take_furnace_output(_furnace_pos, inventory))
	if taken > 0:
		_refresh_furnace_panel()
		for i in range(mini(before.size(), _furnace_inv_buttons.size())):
			var after_s: Dictionary = inventory.get_slot(i)
			if int(after_s.get("block_id", 0)) != int(before[i].get("block_id", 0)) or int(after_s.get("count", 0)) != int(before[i].get("count", 0)):
				_flash_button(_furnace_inv_buttons[i])
	else:
		_push_text_toast("furnace", "Belum ada hasil atau Tas penuh.")


func _on_bag_slot_pressed(slot_idx: int) -> void:
	if inventory == null:
		return
	_hide_tooltip()
	if _swap_source < 0:
		var s: Dictionary = inventory.get_slot(slot_idx)
		if _Items.is_gear(int(s.block_id)):
			if inventory.equip_from_slot(slot_idx):
				var eq_key: String = _Items.get_equip_slot(int(s.block_id))
				_push_text_toast("equip", "Dipasang: %s" % _Items.get_display_name(int(s.block_id), int(s.rarity)))
				_refresh_all_panels()
				if slot_idx >= 0 and slot_idx < _bag_buttons.size():
					_flash_button(_bag_buttons[slot_idx])
				if _equip_buttons.has(eq_key):
					_pop_control(_equip_buttons[eq_key] as Control, 1.14, 0.16)
				_pop_active_passive_sockets()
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
	var unequipped: bool = inventory.unequip_slot(equip_key)
	if unequipped:
		_push_text_toast("equip", "Dilepas: %s" % _Items.get_item_name(int(eq.block_id)))
	_refresh_all_panels()
	if unequipped:
		if _equip_buttons.has(equip_key):
			_pop_control(_equip_buttons[equip_key] as Control, 1.12, 0.15)
		_pop_active_passive_sockets()


func _on_creative_pick(block_id: int) -> void:
	if inventory == null or not inventory.creative_mode:
		return
	inventory.set_slot_creative(_selected_hotbar, block_id)
	_refresh_slots()


func _on_slot_changed(slot_index: int, _block_id: int) -> void:
	var switched: bool = slot_index != _selected_hotbar
	_selected_hotbar = slot_index
	_refresh_slots()
	if switched and _selected_hotbar >= 0 and _selected_hotbar < _slot_panels.size():
		_pop_control(_slot_panels[_selected_hotbar], 1.10, 0.14)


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
	pulse_dock_medallion()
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
	pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	_toasts.append({"key": key, "block_id": block_id, "count": count, "ttl": 2.4, "age": 0.0, "label": lbl, "panel": pill})
	while _toasts.size() > 6:
		var old: Dictionary = _toasts.pop_front()
		if is_instance_valid(old.panel):
			old.panel.queue_free()


func _get_rarity_slot_style(rarity: int) -> StyleBox:
	if rarity >= _Items.RARITY_PUSAKA and _style_slot_pusaka != null:
		return _style_slot_pusaka
	if rarity >= _Items.RARITY_LANGKA and _style_slot_langka != null:
		return _style_slot_langka
	return _style_slot_idle


func _populate_slot_button(
	btn: Button,
	clbl: Label,
	bid: int,
	cnt: int,
	rv: int,
	is_creative: bool,
	preserve_flash: bool = true
) -> void:
	if btn == null:
		return
	btn.text = ""
	if bid == _Blocks.UDARA or cnt <= 0:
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
				clbl.add_theme_color_override("font_color", _UiTheme.COLOR_KUNINGAN)
			else:
				clbl.text = str(cnt) if cnt > 1 else ""
				clbl.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)

	if preserve_flash and _is_btn_flashing(btn):
		return
	if _Items.is_gear(bid) and cnt > 0 and rv >= _Items.RARITY_LANGKA:
		btn.add_theme_stylebox_override("normal", _get_rarity_slot_style(rv))
	else:
		btn.add_theme_stylebox_override("normal", _style_slot_idle)


func _refresh_chest_panel() -> void:
	if not _chest_open:
		return
	var is_creative: bool = inventory != null and bool(inventory.creative_mode)
	if station_store != null and station_store.has_method("get_chest_slots"):
		var slots: Array[Dictionary] = station_store.get_chest_slots(_chest_pos)
		for i in range(mini(slots.size(), _chest_slot_buttons.size())):
			var s: Dictionary = slots[i]
			_populate_slot_button(
				_chest_slot_buttons[i], _chest_slot_counts[i],
				int(s.get("id", 0)), int(s.get("count", 0)), int(s.get("rarity", 0)), false
			)
	if inventory != null:
		for i in range(mini(32, _chest_inv_buttons.size())):
			var s: Dictionary = inventory.get_slot(i)
			_populate_slot_button(
				_chest_inv_buttons[i], _chest_inv_counts[i],
				int(s.get("block_id", 0)), int(s.get("count", 0)), int(s.get("rarity", 0)), is_creative
			)


func _update_furnace_live_ui(force_slots: bool = false) -> void:
	if not _furnace_open:
		return
	var f: Dictionary = station_store.get_furnace(_furnace_pos) if (station_store != null and station_store.has_method("get_furnace")) else {}
	var in_key := Vector2i(int(f.get("input_id", 0)), int(f.get("input_cnt", 0)))
	var fuel_key := Vector2i(int(f.get("fuel_id", 0)), int(f.get("fuel_cnt", 0)))
	var out_key := Vector2i(int(f.get("output_id", 0)), int(f.get("output_cnt", 0)))
	if force_slots or in_key != _furnace_last_in:
		_furnace_last_in = in_key
		_populate_slot_button(_furnace_input_btn, _furnace_input_cnt, in_key.x, in_key.y, 0, false)
	if force_slots or fuel_key != _furnace_last_fuel:
		_furnace_last_fuel = fuel_key
		_populate_slot_button(_furnace_fuel_btn, _furnace_fuel_cnt, fuel_key.x, fuel_key.y, 0, false)
	if force_slots or out_key != _furnace_last_out:
		_furnace_last_out = out_key
		_populate_slot_button(_furnace_output_btn, _furnace_output_cnt, out_key.x, out_key.y, 0, false)

	var fuel_left: float = float(f.get("fuel_left", 0.0))
	var fuel_max: float = float(f.get("fuel_max", 0.0))
	var fuel_ratio: float = clampf(fuel_left / fuel_max, 0.0, 1.0) if fuel_max > 0.001 else 0.0
	if _furnace_fuel_bar != null:
		_furnace_fuel_bar.value = fuel_ratio
	if _furnace_fuel_fill != null:
		if fuel_left > 0.0:
			var flicker: float = 0.5 + 0.35 * sin(_ui_anim_time * 14.0) + 0.15 * sin(_ui_anim_time * 27.0)
			_furnace_fuel_fill.bg_color = Color(1.0, lerpf(0.36, 0.76, flicker), lerpf(0.06, 0.24, flicker), 1.0)
		else:
			_furnace_fuel_fill.bg_color = Color(0.45, 0.24, 0.14, 0.6)
	if _furnace_fuel_label != null:
		_furnace_fuel_label.text = "Api: %.1fs / %.0fs" % [fuel_left, fuel_max] if fuel_left > 0.0 else "Api: Padam"

	var progress: float = float(f.get("progress", 0.0))
	var smelt_time: float = float(f.get("smelt_time", 0.0))
	var prog_ratio: float = clampf(progress / smelt_time, 0.0, 1.0) if smelt_time > 0.001 else 0.0
	var smelting: bool = smelt_time > 0.001 and fuel_left > 0.0 and in_key.y > 0 and progress > 0.0
	if _furnace_progress_bar != null:
		_furnace_progress_bar.value = prog_ratio
	if _furnace_arrow_label != null:
		if smelting:
			var phase: int = int(floor(_ui_anim_time * 4.0)) % 3
			_furnace_arrow_label.text = ["›", "››", "›››"][phase]
			_furnace_arrow_label.add_theme_color_override("font_color", _UiTheme.COLOR_KUNINGAN)
		else:
			_furnace_arrow_label.text = "→"
			_furnace_arrow_label.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_MUTED)
	if _furnace_progress_label != null:
		if smelt_time > 0.001 and progress > 0.0:
			var rem_s: float = maxf(0.0, smelt_time - progress)
			_furnace_progress_label.text = "%d%% • %.1fs" % [int(round(prog_ratio * 100.0)), rem_s]
		else:
			_furnace_progress_label.text = "0%"


func _refresh_furnace_panel() -> void:
	if not _furnace_open:
		return
	_update_furnace_live_ui(true)
	var is_creative: bool = inventory != null and bool(inventory.creative_mode)
	if inventory != null:
		for i in range(mini(32, _furnace_inv_buttons.size())):
			var s: Dictionary = inventory.get_slot(i)
			_populate_slot_button(
				_furnace_inv_buttons[i], _furnace_inv_counts[i],
				int(s.get("block_id", 0)), int(s.get("count", 0)), int(s.get("rarity", 0)), is_creative
			)


func _refresh_all_panels() -> void:
	_flush_pending_forge_deliveries()
	_hide_tooltip()
	_refresh_slots()
	_refresh_survival_bars()
	if _bag_open:
		_refresh_equipment_and_skills()
	if _bag_open and _active_tab == 1:
		_refresh_craft_list()
	elif _chest_open:
		_refresh_chest_panel()
	elif _furnace_open:
		_refresh_furnace_panel()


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
	var temp_col: Color = compute_temp_bar_color(temp_val)
	if _temp_fill_style != null:
		_temp_fill_style.bg_color = temp_col
	_stamina_bar.value = float(survival_stats.stamina)
	if _oxygen_panel != null and _oxygen_bar != null:
		var oxy_val: float = float(survival_stats.oxygen) if ("oxygen" in survival_stats) else 100.0
		_oxygen_panel.visible = (not is_creative) and oxy_val < 99.5
		_oxygen_bar.value = clampf(oxy_val, 0.0, 100.0)
	if _temp_label != null:
		_temp_label.text = survival_stats.get_temp_status_id()
	if not _menu_stat_labels.is_empty():
		var hp_l: Label = _menu_stat_labels.get("hp", null)
		var hu_l: Label = _menu_stat_labels.get("hunger", null)
		var th_l: Label = _menu_stat_labels.get("thirst", null)
		var te_l: Label = _menu_stat_labels.get("temp", null)
		var st_l: Label = _menu_stat_labels.get("stamina", null)
		if hp_l != null:
			hp_l.text = str(int(round(float(survival_stats.hp))))
		if hu_l != null:
			hu_l.text = str(int(round(float(survival_stats.hunger))))
		if th_l != null:
			th_l.text = str(int(round(float(survival_stats.thirst))))
		if te_l != null:
			te_l.text = "%d°" % int(round(temp_val))
			te_l.add_theme_color_override("font_color", temp_col)
		if st_l != null:
			st_l.text = str(int(round(float(survival_stats.stamina))))


func _refresh_slots() -> void:
	var is_creative: bool = inventory != null and bool(inventory.creative_mode)
	if _creative_badge != null:
		_creative_badge.visible = is_creative
	if _creative_section != null:
		_creative_section.visible = is_creative

	var used_slots: int = 0
	for i in range(_slot_panels.size()):
		var bid: int = _Blocks.UDARA
		var cnt: int = 0
		var r_val: int = 0
		if inventory != null and inventory.has_method("get_slot"):
			var s: Dictionary = inventory.get_slot(i)
			bid = int(s.block_id)
			cnt = int(s.count)
			r_val = int(s.get("rarity", 0))
			if bid != _Blocks.UDARA and cnt > 0:
				used_slots += 1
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
			_slot_panels[i].add_theme_stylebox_override("panel", _get_rarity_slot_style(r_val))
		else:
			_slot_panels[i].add_theme_stylebox_override("panel", _style_slot_idle)

	if _dock_bag_count_label != null:
		if inventory != null and inventory.has_method("get_slot"):
			for i in range(_slot_panels.size(), 32):
				var extra_s: Dictionary = inventory.get_slot(i)
				if int(extra_s.get("block_id", _Blocks.UDARA)) != _Blocks.UDARA and int(extra_s.get("count", 0)) > 0:
					used_slots += 1
		_dock_bag_count_label.text = "%d/32" % used_slots

	if _active_block_label != null:
		var active_bid: int = interactor.get_selected_block() if interactor != null else _Blocks.UDARA
		var active_rarity: int = 0
		if active_bid != _Blocks.UDARA and _Items.is_gear(active_bid) and inventory != null:
			var act_s: Dictionary = inventory.get_slot(_selected_hotbar)
			active_rarity = int(act_s.get("rarity", 0))
			_active_block_label.text = _Items.get_display_name(active_bid, active_rarity)
			_active_block_label.add_theme_color_override("font_color", _Items.get_rarity_color(active_rarity))
		elif active_bid != _Blocks.UDARA:
			_active_block_label.text = _Items.get_item_name(active_bid)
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

			if _is_btn_flashing(btn):
				continue
			if i == _swap_source:
				btn.add_theme_stylebox_override("normal", _style_slot_hover)
			elif _Items.is_gear(bid) and rv >= _Items.RARITY_LANGKA:
				btn.add_theme_stylebox_override("normal", _get_rarity_slot_style(rv))
			else:
				btn.add_theme_stylebox_override("normal", _style_slot_idle)


func _refresh_craft_list() -> void:
	var at_forge: bool = is_forge_mode()
	var use_cat: bool = at_forge and _catalyst_check != null and _catalyst_check.button_pressed
	if _forge_status_label != null:
		var total_recipes: int = _Recipes.get_all_recipes().size()
		_forge_status_label.text = (
			"Mode: MEJA TEMPA AKTIF (Semua %d Resep)" % total_recipes if at_forge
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
		var ing_box: Control = entry.ing_box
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
			ilbl.add_theme_font_size_override("font_size", 10)
			ilbl.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_OK if (is_creative or have >= need) else _UiTheme.COLOR_TEXT_MISSING)
			ing_box.add_child(ilbl)
		if is_creative:
			var clbl := Label.new()
			clbl.text = "[Kreatif]"
			clbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			clbl.add_theme_font_size_override("font_size", 10)
			clbl.add_theme_color_override("font_color", _UiTheme.COLOR_EMAS)
			ing_box.add_child(clbl)

		btn.disabled = (not craftable) or (req_forge and bool(_forge_state.active))


func _refresh_equipment_and_skills() -> void:
	var labels_map := {"head": "KEPALA", "pickaxe": "BELIUNG", "axe": "KAPAK", "shovel": "SEKOP", "body": "BADAN"}
	var active_passives: Array[Dictionary] = []
	if inventory != null and inventory.has_method("get_equipment"):
		for k in labels_map.keys():
			var eq: Dictionary = inventory.get_equipment(k)
			var btn: Button = _equip_buttons.get(k, null)
			var cap: Label = _equip_desc_labels.get(k, null)
			if btn == null or cap == null:
				continue
			var bid: int = int(eq.block_id)
			btn.text = ""
			cap.text = labels_map[k]
			if bid == _Blocks.UDARA:
				btn.icon = null
				btn.add_theme_stylebox_override("normal", _style_slot_socket)
				cap.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_MUTED)
			else:
				var rv: int = int(eq.get("rarity", 0))
				var pv: int = int(eq.get("passive_id", 0))
				btn.icon = _Assets.get_item_icon(bid)
				btn.add_theme_stylebox_override("normal", _get_rarity_slot_style(rv) if rv >= _Items.RARITY_LANGKA else _style_slot_socket_active)
				cap.add_theme_color_override("font_color", _Items.get_rarity_color(rv))
				if pv != _Items.PASSIVE_NONE:
					active_passives.append({"block_id": bid, "rarity": rv, "passive_id": pv})

		if _equip_summary_label != null and inventory.has_method("get_equipment_modifiers"):
			var m: Dictionary = inventory.get_equipment_modifiers()
			var lava_red: int = int(round((1.0 - float(m.get("lava_dmg_mult", 1.0))) * 100.0))
			_equip_summary_label.text = (
				"Tambang %.2fx • Tebang %.2fx\nGali %.2fx • Lava -%d%%\nPanas +%d • Dingin +%d • Hujan %d%%"
				% [
					float(m.get("pickaxe_speed", 1.0)),
					float(m.get("axe_speed", 1.0)),
					float(m.get("shovel_speed", 1.0)),
					lava_red,
					int(m.get("heat_protect", 0.0)),
					int(m.get("cold_protect", 0.0)),
					int(round(float(m.get("rain_protect", 0.0)) * 100.0)),
				]
			)

	for p_idx in range(_passive_socket_buttons.size()):
		var pbtn: Button = _passive_socket_buttons[p_idx]
		pbtn.text = ""
		if p_idx < active_passives.size():
			var pm: Dictionary = active_passives[p_idx]
			var prv: int = int(pm.get("rarity", 0))
			pbtn.icon = _Assets.get_item_icon(int(pm.get("block_id", _Blocks.UDARA)))
			pbtn.add_theme_stylebox_override("normal", _get_rarity_slot_style(prv) if prv >= _Items.RARITY_LANGKA else _style_slot_socket_active)
			_passive_socket_meta[p_idx] = pm
		else:
			pbtn.icon = null
			pbtn.add_theme_stylebox_override("normal", _style_slot_socket)
			_passive_socket_meta[p_idx] = {}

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
	if event.is_action_pressed("toggle_inventory") and not _pause_open and not _death_open:
		if _chest_open:
			_set_chest_open(false)
		elif _furnace_open:
			_set_furnace_open(false)
		else:
			_set_bag_open(not _bag_open)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("drop_item") and _bag_open and not _pause_open and not _death_open:
		var drop_all: bool = (event is InputEventWithModifiers) and ((event as InputEventWithModifiers).ctrl_pressed or (event as InputEventWithModifiers).shift_pressed)
		var target_slot: int = _hovered_bag_slot if _hovered_bag_slot >= 0 else (_swap_source if _swap_source >= 0 else _selected_hotbar)
		_drop_inventory_slot(target_slot, drop_all)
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
	if not _pause_open:
		_ui_anim_time += delta

	# Tick 0.45s forge queue even if Menu E is closed mid-strike (freezes only while paused).
	if bool(_forge_state.active) and not _pause_open:
		_forge_state.elapsed = float(_forge_state.elapsed) + delta
		var f_ratio: float = clampf(float(_forge_state.elapsed) / maxf(0.01, float(_forge_state.duration)), 0.0, 1.0)
		var strikes: int = int(_forge_state.get("strikes_played", 0))
		if strikes < 1 and f_ratio >= 0.25:
			_forge_state.strikes_played = 1
			if audio_manager != null and audio_manager.has_method("play_mine_hit"):
				audio_manager.play_mine_hit()
		if int(_forge_state.get("strikes_played", 0)) < 2 and f_ratio >= 0.75:
			_forge_state.strikes_played = 2
			if audio_manager != null and audio_manager.has_method("play_mine_hit"):
				audio_manager.play_mine_hit()
		_update_forge_progress_ui()
		if float(_forge_state.elapsed) >= float(_forge_state.duration):
			_complete_active_forge()

	# Animate Hasil Tempa Card slide-up + pop + rarity shimmer + fade-out.
	if _forge_result_card != null and _forge_card_timer > 0.0:
		if not _pause_open:
			_forge_card_timer = maxf(0.0, _forge_card_timer - delta)
			_forge_card_age += delta
		if _forge_card_timer <= 0.0:
			_forge_result_card.visible = false
			_forge_result_card.scale = Vector2.ONE
		else:
			_forge_result_card.visible = true
			var slide_t: float = clampf(_forge_card_age / 0.16, 0.0, 1.0)
			var slide_ease: float = 1.0 - pow(1.0 - slide_t, 3.0)
			var top_y: float = lerpf(-238.0, -256.0, slide_ease)
			_forge_result_card.offset_top = top_y
			_forge_result_card.offset_bottom = top_y + 72.0
			var card_sz: Vector2 = _forge_result_card.size if _forge_result_card.size.x > 1.0 else Vector2(330.0, 72.0)
			_forge_result_card.pivot_offset = card_sz * 0.5
			if _forge_card_age < 0.11:
				var s_up: float = lerpf(1.0, 1.08, _forge_card_age / 0.11)
				_forge_result_card.scale = Vector2(s_up, s_up)
			elif _forge_card_age < 0.24:
				var s_dn: float = lerpf(1.08, 1.0, (_forge_card_age - 0.11) / 0.13)
				_forge_result_card.scale = Vector2(s_dn, s_dn)
			else:
				_forge_result_card.scale = Vector2.ONE
			if _forge_card_style != null and _forge_card_rarity >= _Items.RARITY_LANGKA:
				var base_col: Color = _Items.get_rarity_color(_forge_card_rarity)
				var pulse: float = 0.5 + 0.5 * sin(_forge_card_age * 10.0)
				_forge_card_style.border_color = base_col.lerp(Color(1.0, 0.98, 0.88, 1.0), pulse * 0.55)
			_forge_result_card.modulate.a = clampf(_forge_card_timer / 0.4, 0.0, 1.0) if _forge_card_timer < 0.4 else 1.0

	# Animate lightweight sine scale-pop tweens (safe off-tree/headless, never stacks).
	if not _control_pop_tweens.is_empty():
		var done_cids: Array[int] = []
		for cid in _control_pop_tweens.keys():
			var entry: Dictionary = _control_pop_tweens[cid]
			var c: Control = entry.ctrl as Control
			if not is_instance_valid(c):
				done_cids.append(int(cid))
				continue
			var d_rem: float = float(entry.delay)
			var step_dt: float = delta
			if d_rem > 0.0:
				if step_dt <= d_rem:
					entry.delay = d_rem - step_dt
					continue
				step_dt -= d_rem
				entry.delay = 0.0
			var el: float = float(entry.elapsed) + step_dt
			entry.elapsed = el
			var dur_s: float = float(entry.dur)
			if el >= dur_s:
				c.scale = Vector2.ONE
				done_cids.append(int(cid))
			else:
				var t: float = clampf(el / dur_s, 0.0, 1.0)
				var sc: float = 1.0 + (float(entry.peak) - 1.0) * sin(t * PI)
				c.scale = Vector2(sc, sc)
		for cid in done_cids:
			_control_pop_tweens.erase(cid)

	# Decay 0.18s slot transfer flashes + pop scale.
	if not _slot_flashes.is_empty() and not _pause_open:
		var flash_expired: bool = false
		var fi: int = _slot_flashes.size() - 1
		while fi >= 0:
			var fl: Dictionary = _slot_flashes[fi]
			var fbtn: Button = fl.btn
			if not is_instance_valid(fbtn):
				_slot_flashes.remove_at(fi)
				fi -= 1
				continue
			var rem: float = float(fl.remaining) - delta
			fl.remaining = rem
			if rem <= 0.0:
				if fbtn == _sort_btn:
					_apply_button_theme(_sort_btn, true)
				elif fbtn == _drop_zone_btn:
					_apply_drop_zone_theme(_drop_zone_btn)
				_slot_flashes.remove_at(fi)
				flash_expired = true
			fi -= 1
		if flash_expired:
			if _bag_open:
				_refresh_slots()
			if _chest_open:
				_refresh_chest_panel()
			if _furnace_open:
				_refresh_furnace_panel()

	if _furnace_open and not _pause_open:
		_update_furnace_live_ui(false)

	var any_modal_open: bool = _bag_open or _chest_open or _furnace_open or _death_open
	if _tooltip_panel != null and _tooltip_panel.visible and DisplayServer.get_name() != "headless":
		var vp := get_viewport()
		if vp != null:
			_position_tooltip(vp.get_mouse_position())

	if _hint_label != null:
		_hint_label.visible = (not any_modal_open) and (not _pause_open) and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED

	if _mining_bar != null and interactor != null and interactor.has_method("get_mining_progress"):
		var mp: float = float(interactor.get_mining_progress())
		_mining_bar.visible = (mp > 0.001) and (not any_modal_open) and (not _pause_open)
		_mining_bar.value = mp

	if _interact_prompt_panel != null and _interact_prompt_label != null:
		var prompt_txt: String = ""
		if interactor != null and interactor.has_method("get_interact_prompt"):
			prompt_txt = str(interactor.get_interact_prompt())
		var show_prompt: bool = should_show_interact_prompt(any_modal_open, _pause_open, _get_effective_mouse_mode(), prompt_txt)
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
		var next_age: float = float(_toasts[ti].get("age", 0.16)) + delta
		_toasts[ti].ttl = next_ttl
		_toasts[ti].age = next_age
		var pnl: Control = _toasts[ti].get("panel", null)
		if next_ttl <= 0.0:
			if is_instance_valid(pnl):
				pnl.queue_free()
			_toasts.remove_at(ti)
		elif is_instance_valid(pnl):
			var fade_in: float = clampf(next_age / 0.14, 0.0, 1.0)
			var fade_out: float = clampf(next_ttl / 0.4, 0.0, 1.0) if next_ttl < 0.4 else 1.0
			pnl.modulate.a = minf(fade_in, fade_out)
			if next_age < 0.16:
				var st_slide: float = 1.0 - pow(1.0 - clampf(next_age / 0.16, 0.0, 1.0), 3.0)
				pnl.position.x = lerpf(22.0, 0.0, st_slide)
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
	_on_save_button_pressed()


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


func get_active_forge_progress_for_test() -> float:
	if not bool(_forge_state.active):
		return 0.0
	return clampf(float(_forge_state.elapsed) / maxf(0.01, float(_forge_state.duration)), 0.0, 1.0)


func get_chest_panel_offset_bottom_for_test() -> float:
	return _chest_panel.offset_bottom if _chest_panel != null else 999.0


func get_furnace_panel_offset_bottom_for_test() -> float:
	return _furnace_panel.offset_bottom if _furnace_panel != null else 999.0


func is_forge_result_card_visible_for_test() -> bool:
	return _forge_result_card != null and _forge_result_card.visible


func get_forge_result_card_text_for_test() -> String:
	if _forge_result_card == null or not _forge_result_card.visible:
		return ""
	return "%s\n%s" % [
		_forge_card_title.text if _forge_card_title != null else "",
		_forge_card_detail.text if _forge_card_detail != null else "",
	]


func get_furnace_fuel_ratio_for_test() -> float:
	return _furnace_fuel_bar.value if _furnace_fuel_bar != null else 0.0


func get_furnace_progress_ratio_for_test() -> float:
	return _furnace_progress_bar.value if _furnace_progress_bar != null else 0.0


func get_furnace_progress_text_for_test() -> String:
	return _furnace_progress_label.text if _furnace_progress_label != null else ""


func has_equip_slot_for_test(equip_key: String) -> bool:
	return _equip_buttons.has(equip_key) and _equip_buttons[equip_key] != null


func get_creative_catalog_count_for_test() -> int:
	return _creative_catalog_count


func get_forge_status_text_for_test() -> String:
	return _forge_status_label.text if _forge_status_label != null else ""


func get_dock_bag_badge_text_for_test() -> String:
	return _dock_bag_count_label.text if _dock_bag_count_label != null else ""


func get_hotbar_dock_offset_top_for_test() -> float:
	return _hotbar_dock.offset_top if _hotbar_dock != null else 999.0


func trigger_dock_button_for_test(key: String) -> void:
	if key == "medallion":
		if _dock_bag_medallion != null:
			_dock_bag_medallion.pressed.emit()
	elif _dock_menu_buttons.has(key) and _dock_menu_buttons[key] != null:
		(_dock_menu_buttons[key] as Button).pressed.emit()


func get_bag_panel_width_for_test() -> float:
	return (_bag_panel.offset_right - _bag_panel.offset_left) if _bag_panel != null else 0.0


func trigger_sort_button_for_test() -> void:
	if _sort_btn != null:
		_sort_btn.pressed.emit()


func get_passive_socket_count_for_test() -> int:
	var n: int = 0
	for i in range(_passive_socket_buttons.size()):
		var meta: Dictionary = _passive_socket_meta[i] if i < _passive_socket_meta.size() else {}
		if int(meta.get("passive_id", 0)) != _Items.PASSIVE_NONE and _passive_socket_buttons[i].icon != null:
			n += 1
	return n


func are_craft_buttons_inside_panel_for_test() -> bool:
	if _bag_panel == null or _craft_scroll == null or _recipe_rows.is_empty():
		return false
	var right_inner_limit: float = _craft_scroll.custom_minimum_size.x - 16.0
	var panel_limit_w: float = get_bag_panel_width_for_test()
	if _bag_panel.get_combined_minimum_size().x > panel_limit_w:
		return false
	for entry in _recipe_rows:
		var rn: Control = entry.get("row_node", null)
		var btn: Button = entry.get("btn", null)
		if rn == null or btn == null:
			return false
		if rn.get_combined_minimum_size().x > right_inner_limit:
			return false
		if btn.get_combined_minimum_size().x > 70.0:
			return false
		if btn.size.x > 0.0 and _bag_panel.size.x > 0.0:
			if btn.get_global_rect().end.x > _bag_panel.get_global_rect().end.x:
				return false
	return true


func _apply_drop_zone_theme(btn: Button) -> void:
	if btn == null:
		return
	btn.add_theme_stylebox_override("normal", _style_drop_normal)
	btn.add_theme_stylebox_override("hover", _style_drop_hover)
	btn.add_theme_stylebox_override("pressed", _style_drop_hover)
	btn.add_theme_color_override("font_color", Color(1.0, 0.88, 0.82, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.92, 1.0))


func _make_drag_preview(item_id: int, count: int) -> Control:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ico := TextureRect.new()
	ico.texture = _Assets.get_item_icon(item_id)
	ico.position = Vector2(-18, -18)
	ico.size = Vector2(36, 36)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(ico)
	if count > 1:
		var lbl := Label.new()
		lbl.text = str(count)
		lbl.position = Vector2(-2, 4)
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", _UiTheme.COLOR_TEXT_WARM)
		lbl.add_theme_color_override("font_outline_color", _UiTheme.COLOR_OUTLINE)
		lbl.add_theme_constant_override("outline_size", 3)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(lbl)
	return holder


func _get_drag_data_for(_at_position: Vector2, kind: String, src_id: Variant, source_ctrl: Control) -> Variant:
	if _pause_open:
		return null
	var item_id: int = _Blocks.UDARA
	var cnt: int = 0
	if kind == "inv":
		if inventory == null:
			return null
		var s: Dictionary = inventory.get_slot(int(src_id))
		item_id = int(s.get("block_id", _Blocks.UDARA))
		cnt = int(s.get("count", 0))
	elif kind == "equip":
		if inventory == null:
			return null
		var eq: Dictionary = inventory.get_equipment(str(src_id))
		item_id = int(eq.get("block_id", _Blocks.UDARA))
		cnt = int(eq.get("count", 0))
	elif kind == "chest":
		if not _chest_open or station_store == null:
			return null
		var slots: Array[Dictionary] = station_store.get_chest_slots(_chest_pos)
		var c_idx: int = int(src_id)
		if c_idx < 0 or c_idx >= slots.size():
			return null
		item_id = int(slots[c_idx].get("id", 0))
		cnt = int(slots[c_idx].get("count", 0))
	elif kind == "furnace_input" or kind == "furnace_fuel" or kind == "furnace_output":
		if not _furnace_open or station_store == null:
			return null
		var f: Dictionary = station_store.get_furnace(_furnace_pos)
		if kind == "furnace_input":
			item_id = int(f.get("input_id", 0)); cnt = int(f.get("input_cnt", 0))
		elif kind == "furnace_fuel":
			item_id = int(f.get("fuel_id", 0)); cnt = int(f.get("fuel_cnt", 0))
		else:
			item_id = int(f.get("output_id", 0)); cnt = int(f.get("output_cnt", 0))
	if item_id == _Blocks.UDARA or cnt <= 0:
		return null
	_hide_tooltip()
	_swap_source = -1
	if source_ctrl != null and source_ctrl.is_inside_tree():
		source_ctrl.set_drag_preview(_make_drag_preview(item_id, cnt))
	if kind == "equip":
		return {"kind": "equip", "key": str(src_id)}
	return {"kind": kind, "slot": int(src_id)}


func _can_drop_item_data(_at_position: Vector2, data: Variant, target_kind: String, target_id: Variant) -> bool:
	if _pause_open or not (data is Dictionary):
		return false
	var d: Dictionary = data
	var src_kind: String = str(d.get("kind", ""))
	if src_kind == "":
		return false
	if target_kind == "drop_zone" or target_kind == "backdrop":
		return src_kind == "inv" or src_kind == "equip" or src_kind == "chest"
	if target_kind == "inv":
		var dst_slot: int = int(target_id)
		if dst_slot < 0 or dst_slot >= 32:
			return false
		if src_kind == "inv":
			return int(d.get("slot", -1)) != dst_slot
		return src_kind == "equip" or src_kind == "chest" or src_kind == "furnace_input" or src_kind == "furnace_fuel" or src_kind == "furnace_output"
	if target_kind == "equip":
		if src_kind != "inv" or inventory == null:
			return false
		var s: Dictionary = inventory.get_slot(int(d.get("slot", -1)))
		var bid: int = int(s.get("block_id", _Blocks.UDARA))
		return _Items.is_gear(bid) and _Items.get_equip_slot(bid) == str(target_id)
	if target_kind == "chest":
		if not _chest_open:
			return false
		if src_kind == "chest":
			return int(d.get("slot", -1)) != int(target_id)
		return src_kind == "inv"
	if target_kind == "furnace_input" or target_kind == "furnace_fuel":
		return _furnace_open and src_kind == "inv"
	return false


func _drop_item_data(_at_position: Vector2, data: Variant, target_kind: String, target_id: Variant) -> void:
	_execute_drag_drop(data, target_kind, target_id)


func _execute_drag_drop(data: Variant, target_kind: String, target_id: Variant) -> bool:
	if not _can_drop_item_data(Vector2.ZERO, data, target_kind, target_id):
		return false
	var d: Dictionary = data
	var src_kind: String = str(d.get("kind", ""))
	_hide_tooltip()
	_swap_source = -1

	if target_kind == "drop_zone" or target_kind == "backdrop":
		if src_kind == "inv":
			return _drop_inventory_slot(int(d.get("slot", -1)), true)
		if src_kind == "equip" and inventory != null and inventory.has_method("take_from_equipment"):
			var eq_taken: Dictionary = inventory.take_from_equipment(str(d.get("key", "")))
			if eq_taken.is_empty():
				return false
			_emit_item_drop_feedback(eq_taken)
			_refresh_all_panels()
			return true
		if src_kind == "chest" and _chest_open and station_store != null and station_store.has_method("take_from_chest_slot"):
			var ch_taken: Dictionary = station_store.take_from_chest_slot(_chest_pos, int(d.get("slot", -1)))
			if ch_taken.is_empty():
				return false
			_emit_item_drop_feedback(ch_taken)
			_refresh_chest_panel()
			return true
		return false

	if target_kind == "inv" and inventory != null:
		var dst_slot: int = int(target_id)
		if src_kind == "inv":
			var moved: bool = inventory.move_or_swap_slots(int(d.get("slot", -1)), dst_slot)
			if moved:
				_refresh_all_panels()
				if _bag_open and dst_slot < _bag_buttons.size():
					_flash_button(_bag_buttons[dst_slot])
				elif _chest_open and dst_slot < _chest_inv_buttons.size():
					_flash_button(_chest_inv_buttons[dst_slot])
				elif _furnace_open and dst_slot < _furnace_inv_buttons.size():
					_flash_button(_furnace_inv_buttons[dst_slot])
			return moved
		if src_kind == "equip":
			var eq_key: String = str(d.get("key", ""))
			var dst_empty: bool = int(inventory.get_slot(dst_slot).block_id) == _Blocks.UDARA
			if not inventory.unequip_slot(eq_key):
				return false
			if dst_empty:
				for i in range(32):
					var si: Dictionary = inventory.get_slot(i)
					if _Items.is_gear(int(si.block_id)) and _Items.get_equip_slot(int(si.block_id)) == eq_key and i != dst_slot:
						inventory.swap_slots(i, dst_slot)
						break
			_refresh_all_panels()
			if dst_slot < _bag_buttons.size():
				_flash_button(_bag_buttons[dst_slot])
			return true
		if src_kind == "chest" and _chest_open and station_store != null:
			var ok_ch: bool = station_store.transfer_chest_to_inv(_chest_pos, int(d.get("slot", -1)), inventory)
			if ok_ch:
				_refresh_chest_panel()
				if dst_slot < _chest_inv_buttons.size():
					_flash_button(_chest_inv_buttons[dst_slot])
			return ok_ch
		if src_kind == "furnace_input" and _furnace_open and station_store != null:
			var n_in: int = station_store.take_furnace_input(_furnace_pos, inventory)
			if n_in > 0:
				_refresh_furnace_panel()
			return n_in > 0
		if src_kind == "furnace_fuel" and _furnace_open and station_store != null:
			var n_fu: int = station_store.take_furnace_fuel(_furnace_pos, inventory)
			if n_fu > 0:
				_refresh_furnace_panel()
			return n_fu > 0
		if src_kind == "furnace_output" and _furnace_open and station_store != null:
			var n_out: int = station_store.take_furnace_output(_furnace_pos, inventory)
			if n_out > 0:
				_refresh_furnace_panel()
			return n_out > 0
		return false

	if target_kind == "equip" and src_kind == "inv" and inventory != null:
		var src_slot: int = int(d.get("slot", -1))
		var s: Dictionary = inventory.get_slot(src_slot)
		if inventory.equip_from_slot(src_slot):
			var eq_key: String = str(target_id)
			_push_text_toast("equip", "Dipasang: %s" % _Items.get_display_name(int(s.block_id), int(s.rarity)))
			_refresh_all_panels()
			if _equip_buttons.has(eq_key):
				_pop_control(_equip_buttons[eq_key] as Control, 1.14, 0.16)
			_pop_active_passive_sockets()
			return true
		return false

	if target_kind == "chest" and _chest_open and station_store != null:
		var dst_c: int = int(target_id)
		if src_kind == "chest":
			var ok_swap: bool = station_store.move_or_swap_chest_slots(_chest_pos, int(d.get("slot", -1)), dst_c)
			if ok_swap:
				_refresh_chest_panel()
				if dst_c < _chest_slot_buttons.size():
					_flash_button(_chest_slot_buttons[dst_c])
			return ok_swap
		if src_kind == "inv" and inventory != null:
			var ok_put: bool = station_store.transfer_inv_to_chest(_chest_pos, inventory, int(d.get("slot", -1)))
			if ok_put:
				_refresh_chest_panel()
				if dst_c < _chest_slot_buttons.size():
					_flash_button(_chest_slot_buttons[dst_c])
			return ok_put
		return false

	if (target_kind == "furnace_input" or target_kind == "furnace_fuel") and _furnace_open and station_store != null and inventory != null:
		var s_idx: int = int(d.get("slot", -1))
		var ok_f: bool = false
		if target_kind == "furnace_input":
			ok_f = station_store.insert_furnace_input(_furnace_pos, inventory, s_idx)
			if ok_f:
				_flash_button(_furnace_input_btn)
		else:
			ok_f = station_store.insert_furnace_fuel(_furnace_pos, inventory, s_idx)
			if ok_f:
				_flash_button(_furnace_fuel_btn)
		if ok_f:
			_refresh_furnace_panel()
		return ok_f

	return false


func _emit_item_drop_feedback(taken: Dictionary) -> void:
	var bid: int = int(taken.get("block_id", _Blocks.UDARA))
	var cnt: int = int(taken.get("count", 0))
	var rar: int = int(taken.get("rarity", 0))
	var pas: int = int(taken.get("passive_id", 0))
	if bid == _Blocks.UDARA or cnt <= 0:
		return
	item_drop_requested.emit(bid, cnt, rar, pas)
	var nm: String = _Items.get_display_name(bid, rar) if _Items.is_gear(bid) else _Items.get_item_name(bid)
	var qty_str: String = " x%d" % cnt if cnt > 1 else ""
	_push_text_toast("drop", "Dibuang: %s%s" % [nm, qty_str])
	if _drop_zone_btn != null:
		_flash_button(_drop_zone_btn)


func _drop_inventory_slot(slot_idx: int, drop_all: bool = true) -> bool:
	if inventory == null or not inventory.has_method("take_from_slot"):
		return false
	if slot_idx < 0 or slot_idx >= 32:
		return false
	var taken: Dictionary = inventory.take_from_slot(slot_idx, -1 if drop_all else 1)
	if taken.is_empty():
		return false
	_hide_tooltip()
	if int(inventory.get_slot(slot_idx).block_id) == _Blocks.UDARA and _swap_source == slot_idx:
		_swap_source = -1
	_emit_item_drop_feedback(taken)
	_refresh_all_panels()
	return true


func _on_drop_zone_pressed() -> void:
	var target_slot: int = _swap_source if _swap_source >= 0 else _selected_hotbar
	if not _drop_inventory_slot(target_slot, true):
		_push_text_toast("drop", "Pilih atau seret item ke sini untuk membuang.")


func drop_slot_via_button_for_test(slot_idx: int = -1, drop_all: bool = true) -> bool:
	if slot_idx >= 0:
		return _drop_inventory_slot(slot_idx, drop_all)
	var target_slot: int = _swap_source if _swap_source >= 0 else _selected_hotbar
	return _drop_inventory_slot(target_slot, drop_all)


func simulate_drag_drop_for_test(payload: Dictionary, target_kind: String, target_id: Variant = -1) -> bool:
	return _execute_drag_drop(payload, target_kind, target_id)
