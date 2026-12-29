class_name UiTheme
extends RefCounted

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")

# Jati-Rimba & Kuningan Antik color palette (v1.2)
const COLOR_RIMBA := Color(0x1B / 255.0, 0x31 / 255.0, 0x20 / 255.0, 0.97)
const COLOR_RIMBA_HI := Color(0x2B / 255.0, 0x4B / 255.0, 0x30 / 255.0, 1.0)
const COLOR_CHARCOAL := Color(0x0D / 255.0, 0x11 / 255.0, 0x10 / 255.0, 0.96)
const COLOR_SLOT_SLATE := Color(0x2D / 255.0, 0x32 / 255.0, 0x33 / 255.0, 1.0)
const COLOR_SLOT_SLATE_HI := Color(0x44 / 255.0, 0x4B / 255.0, 0x4D / 255.0, 1.0)
const COLOR_KUNINGAN := Color(0xD4 / 255.0, 0xAF / 255.0, 0x52 / 255.0, 1.0)
const COLOR_KUNINGAN_DIM := Color(0x92 / 255.0, 0x74 / 255.0, 0x33 / 255.0, 1.0)
const COLOR_OUTLINE := Color(0x05 / 255.0, 0x07 / 255.0, 0x08 / 255.0, 1.0)

# Aligned legacy aliases so existing callers adopt the Jati-Rimba palette seamlessly
const COLOR_JATI := COLOR_CHARCOAL
const COLOR_JATI_MID := COLOR_RIMBA
const COLOR_CANDI := COLOR_SLOT_SLATE
const COLOR_EMAS := COLOR_KUNINGAN
const COLOR_EMAS_DIM := COLOR_KUNINGAN_DIM
const COLOR_BAMBU := Color(0.37, 0.61, 0.28, 1.0)
const COLOR_TEXT_WARM := Color(0xF5 / 255.0, 0xEA / 255.0, 0xCC / 255.0, 1.0)
const COLOR_TEXT_MUTED := Color(0xAB / 255.0, 0xA8 / 255.0, 0x9D / 255.0, 1.0)
const COLOR_TEXT_OK := Color(0.56, 0.85, 0.44, 1.0)
const COLOR_TEXT_MISSING := Color(0.94, 0.54, 0.50, 1.0)
const COLOR_BAR_BG := COLOR_CHARCOAL
const COLOR_BORDER_DARK := COLOR_OUTLINE

const UI_ASSETS: Array[String] = [
	"panel_frame",
	"slot_idle",
	"slot_active",
	"slot_hover",
	"pill_dark",
	"hp",
	"lapar",
	"haus",
	"suhu",
	"stamina",
	"pagi",
	"siang",
	"senja",
	"malam",
	"hujan",
	"header_bar",
	"slot_socket",
	"dock_frame",
	"dock_divider",
	"dock_medallion",
	"tab_tas",
	"tab_craft",
	"tab_equip",
	"tab_skill",
	"tab_pause",
]

const PAPERDOLL_ASSET_PATH := "res://assets/textures/ui/player_paperdoll.png"

# Main-thread only cache (never touch from WorkerThreadPool).
static var _tex_cache: Dictionary = {} # String -> Texture2D


static func _load_png_image(res_path: String) -> Image:
	var img := Image.new()
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path) and img.load(abs_path) == OK:
		return img
	if ResourceLoader.exists(res_path):
		var res := load(res_path)
		if res is Texture2D:
			return res.get_image()
	return null


static func get_texture(asset_name: String) -> Texture2D:
	if asset_name.is_empty():
		return null
	if _tex_cache.has(asset_name):
		return _tex_cache[asset_name]
	var res_path: String = "res://assets/textures/ui/%s.png" % asset_name
	var img: Image = _load_png_image(res_path)
	if img == null:
		return null
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[asset_name] = tex
	return tex


static func get_paperdoll_texture() -> Texture2D:
	const CACHE_KEY := "__player_paperdoll__"
	if _tex_cache.has(CACHE_KEY):
		return _tex_cache[CACHE_KEY]
	var img: Image = _load_png_image(PAPERDOLL_ASSET_PATH)
	if img == null:
		return null
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[CACHE_KEY] = tex
	return tex


static func make_nine_patch_style(asset_name: String, tex_margin: int = 4, content_margin: int = 6) -> StyleBox:
	var tex: Texture2D = get_texture(asset_name)
	if tex == null:
		return make_flat_style(COLOR_JATI, COLOR_EMAS, 2, content_margin)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = float(tex_margin)
	sb.texture_margin_right = float(tex_margin)
	sb.texture_margin_top = float(tex_margin)
	sb.texture_margin_bottom = float(tex_margin)
	sb.content_margin_left = float(content_margin)
	sb.content_margin_right = float(content_margin)
	sb.content_margin_top = float(content_margin)
	sb.content_margin_bottom = float(content_margin)
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	return sb


static func make_flat_style(bg: Color, border: Color, border_w: int = 2, content_margin: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(0)
	sb.set_content_margin_all(content_margin)
	return sb


static func get_phase_icon_name(phase_name: String, is_raining: bool) -> String:
	if is_raining:
		return "hujan"
	match phase_name:
		"Malam":
			return "malam"
		"Fajar", "Senja":
			return "senja"
		"Siang":
			return "siang"
		_:
			return "pagi"


static func build_item_tooltip_text(
	item_id: int,
	rarity: int = 0,
	passive_id: int = 0,
	count: int = 1,
	is_creative: bool = false,
	is_equipped: bool = false
) -> String:
	if item_id == _Blocks.UDARA:
		return ""
	var lines: PackedStringArray = []
	if _Items.is_gear(item_id):
		lines.append(_Items.get_display_name(item_id, rarity))
		var eq_slot: String = _Items.get_equip_slot(item_id)
		var tier: int = _Items.get_tier(item_id)
		if eq_slot == "pickaxe" or eq_slot == "axe" or eq_slot == "shovel":
			var kind_lbl: String = "Beliung (Tambang)"
			if eq_slot == "axe":
				kind_lbl = "Kapak (Tebang)"
			elif eq_slot == "shovel":
				kind_lbl = "Sekop (Gali)"
			var eff_spd: float = _Items.get_base_speed_mult(item_id) * _Items.get_rarity_mult(rarity)
			lines.append("%s • Tier %d • %.2fx cepat" % [kind_lbl, tier, eff_spd])
		else:
			var slot_lbl: String = "Kepala" if eq_slot == "head" else "Badan"
			var st: Dictionary = _Items.get_armor_stats(item_id)
			var parts: PackedStringArray = []
			if float(st.heat_protect) > 0.0:
				parts.append("Tahan Panas +%d" % int(st.heat_protect))
			if float(st.cold_protect) > 0.0:
				parts.append("Tahan Dingin +%d" % int(st.cold_protect))
			if float(st.rain_protect) > 0.0:
				parts.append("Tahan Hujan %d%%" % int(round(float(st.rain_protect) * 100.0)))
			if float(st.lava_dmg_mult) < 0.99:
				parts.append("Redam Lava -%d%%" % int(round((1.0 - float(st.lava_dmg_mult)) * 100.0)))
			lines.append("Armor %s • Tier %d" % [slot_lbl, tier])
			if not parts.is_empty():
				lines.append(" • ".join(parts))
		if passive_id != _Items.PASSIVE_NONE:
			lines.append("Pasif: %s (%s)" % [_Items.get_passive_name(passive_id), _Items.get_passive_desc(passive_id)])
		if not is_equipped:
			lines.append("Klik di Tas untuk langsung pasang")
	else:
		var qty_suffix: String = " (∞)" if is_creative else (" x%d" % count if count > 1 else "")
		lines.append("%s%s" % [_Items.get_item_name(item_id), qty_suffix])
		if _Blocks.is_edible(item_id):
			var hun: int = int(_Blocks.get_food_hunger(item_id))
			var thi: int = int(_Blocks.get_food_thirst(item_id))
			var f_txt: String = "Makanan: +%d Lapar" % hun
			if thi > 0:
				f_txt += ", +%d Haus" % thi
			lines.append(f_txt)
		elif item_id == _Blocks.MEJA_TEMPA:
			lines.append("Meja Tempa: arahkan & tekan F untuk menempa gear")
		elif item_id == _Blocks.API_UNGGUN:
			lines.append("Api Unggun: hangat, panggang Padi Liar, titik respawn")
		elif item_id == _Blocks.PETI_KAYU:
			lines.append("Peti Kayu: 16 slot penyimpanan, tekan F untuk buka")
		elif item_id == _Blocks.TUNGKU:
			lines.append("Tungku: lebur bijih, pasir, tanah liat & masak (tekan F)")
		elif item_id == _Blocks.OBOR_BAMBU:
			lines.append("Obor Bambu: sumber cahaya hangat & penanda jalur")
		elif item_id == _Blocks.KACA:
			lines.append("Kaca: blok tembus pandang & solid")
		elif item_id == _Blocks.SEMAK_KERING:
			lines.append("Semak Kering: hancurkan untuk Tongkat & Serat Alam")
		elif item_id == _Items.TABUNG_AIR:
			lines.append("Tabung Air kosong: tekan F di air untuk mengisi")
		elif item_id == _Items.TABUNG_AIR_ISI:
			lines.append("Tabung Air isi: tekan F atau klik kanan untuk +35 Haus")
		elif item_id == _Items.BATANGAN_TEMBAGA or item_id == _Items.BATANGAN_BESI:
			lines.append("Hasil peleburan Tungku — bahan tempa")
		elif _Blocks.is_placeable(item_id):
			lines.append("Blok bangunan Nusantara")
		else:
			lines.append("Bahan kerajinan Nusantara")
	return "\n".join(lines)
