extends Node

const _UiTheme := preload("res://scripts/core/ui_theme.gd")
const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")


func test_ui_theme_loads_all_15_textures() -> String:
	if _UiTheme.UI_ASSETS.size() != 15:
		return "Expected 15 UI_ASSETS entries, got %d" % _UiTheme.UI_ASSETS.size()
	for key in _UiTheme.UI_ASSETS:
		var tex: Texture2D = _UiTheme.get_texture(key)
		if tex == null:
			return "Missing UI texture for key: %s" % key
		if tex.get_width() != 16 or tex.get_height() != 16:
			return "Expected 16x16 UI texture for %s, got %dx%d" % [key, tex.get_width(), tex.get_height()]
	return "OK"


func test_phase_icon_mapping_matches_day_night_cycle() -> String:
	var cases: Array = [
		["Pagi", false, "pagi"],
		["Siang", false, "siang"],
		["Fajar", false, "senja"],
		["Senja", false, "senja"],
		["Malam", false, "malam"],
		["Siang", true, "hujan"],
		["Malam", true, "hujan"],
	]
	for c in cases:
		var got: String = _UiTheme.get_phase_icon_name(str(c[0]), bool(c[1]))
		if got != str(c[2]):
			return "Phase (%s, rain=%s) expected %s, got %s" % [str(c[0]), str(c[1]), str(c[2]), got]
	return "OK"


func test_tooltip_formatter_for_block_food_gear_and_armor() -> String:
	var t_block: String = _UiTheme.build_item_tooltip_text(_Blocks.BATU, 0, 0, 12, false)
	if not t_block.contains("Batu") or not t_block.contains("x12"):
		return "Block tooltip missing name/count: %s" % t_block

	var t_creative: String = _UiTheme.build_item_tooltip_text(_Blocks.BATU, 0, 0, 1, true)
	if not t_creative.contains("∞"):
		return "Creative tooltip missing infinity symbol: %s" % t_creative

	var t_food: String = _UiTheme.build_item_tooltip_text(_Blocks.NASI_PANGGANG, 0, 0, 2, false)
	if not t_food.contains("Lapar"):
		return "Food tooltip missing Lapar info: %s" % t_food

	var t_gear: String = _UiTheme.build_item_tooltip_text(
		_Items.BELIUNG_PUSAKA, _Items.RARITY_PUSAKA, _Items.PASSIVE_BELIUNG_BARA, 1, false
	)
	if not t_gear.contains("Beliung Pusaka") or not t_gear.contains("Pusaka") or not t_gear.contains("Beliung Bara") or not t_gear.contains("Tier 5"):
		return "Gear tooltip incomplete: %s" % t_gear

	var t_armor: String = _UiTheme.build_item_tooltip_text(_Items.ZIRAH_VULKANIK, _Items.RARITY_BIASA, 0, 1, false)
	if not t_armor.contains("Tahan Panas") or not t_armor.contains("Lava"):
		return "Armor tooltip missing protection stats: %s" % t_armor

	return "OK"


func test_nine_patch_and_flat_styles_are_crisp() -> String:
	var flat: StyleBoxFlat = _UiTheme.make_flat_style(_UiTheme.COLOR_JATI, _UiTheme.COLOR_EMAS, 2, 6)
	if flat.corner_radius_top_left != 0 or flat.corner_radius_bottom_right != 0:
		return "Flat Nusantara style must use crisp 0px corner radius"
	var np: StyleBox = _UiTheme.make_nine_patch_style("panel_frame", 4, 8)
	if not (np is StyleBoxTexture):
		return "Expected StyleBoxTexture for panel_frame 9-slice"
	return "OK"
