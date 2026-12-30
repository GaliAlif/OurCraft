class_name ItemAssetRegistry
extends RefCounted

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")

static var _atlas_texture: Texture2D = null
static var _sprite_images: Dictionary = {} # int -> Image
static var _icon_cache: Dictionary = {} # int -> Texture2D


static func get_sprite_path(item_id: int) -> String:
	match item_id:
		_Items.BELIUNG_KASAR: return "res://assets/textures/items/beliung_kasar.png"
		_Items.BELIUNG_KAYU: return "res://assets/textures/items/beliung_kayu.png"
		_Items.BELIUNG_BAMBU: return "res://assets/textures/items/beliung_bambu.png"
		_Items.BELIUNG_BATU: return "res://assets/textures/items/beliung_batu.png"
		_Items.BELIUNG_TEMBAGA: return "res://assets/textures/items/beliung_tembaga.png"
		_Items.BELIUNG_BESI: return "res://assets/textures/items/beliung_besi.png"
		_Items.BELIUNG_PUSAKA: return "res://assets/textures/items/beliung_pusaka.png"
		_Items.KAPAK_KASAR: return "res://assets/textures/items/kapak_kasar.png"
		_Items.KAPAK_KAYU: return "res://assets/textures/items/kapak_kayu.png"
		_Items.KAPAK_BAMBU: return "res://assets/textures/items/kapak_bambu.png"
		_Items.KAPAK_BATU: return "res://assets/textures/items/kapak_batu.png"
		_Items.KAPAK_TEMBAGA: return "res://assets/textures/items/kapak_tembaga.png"
		_Items.KAPAK_BESI: return "res://assets/textures/items/kapak_besi.png"
		_Items.KAPAK_PUSAKA: return "res://assets/textures/items/kapak_pusaka.png"
		_Items.SEKOP_KAYU: return "res://assets/textures/items/sekop_kayu.png"
		_Items.SEKOP_BAMBU: return "res://assets/textures/items/sekop_bambu.png"
		_Items.SEKOP_BATU: return "res://assets/textures/items/sekop_batu.png"
		_Items.SEKOP_TEMBAGA: return "res://assets/textures/items/sekop_tembaga.png"
		_Items.SEKOP_BESI: return "res://assets/textures/items/sekop_besi.png"
		_Items.SEKOP_PUSAKA: return "res://assets/textures/items/sekop_pusaka.png"
		_Items.CAPING: return "res://assets/textures/items/caping.png"
		_Items.TOPI_VULKANIK: return "res://assets/textures/items/topi_vulkanik.png"
		_Items.BAJU_TENUN: return "res://assets/textures/items/baju_tenun.png"
		_Items.ZIRAH_VULKANIK: return "res://assets/textures/items/zirah_vulkanik.png"
		_Items.TONGKAT: return "res://assets/textures/items/tongkat.png"
		_Items.SERAT_ALAM: return "res://assets/textures/items/serat_alam.png"
		_Items.TALI_SERAT: return "res://assets/textures/items/tali_serat.png"
		_Items.BATANGAN_TEMBAGA: return "res://assets/textures/items/batangan_tembaga.png"
		_Items.BATANGAN_BESI: return "res://assets/textures/items/batangan_besi.png"
		_Items.TABUNG_AIR: return "res://assets/textures/items/tabung_air.png"
		_Items.TABUNG_AIR_ISI: return "res://assets/textures/items/tabung_air_isi.png"
		_Items.TOMBAK_KAYU: return "res://assets/textures/items/tombak_kayu.png"
		_Items.TOMBAK_BATU: return "res://assets/textures/items/tombak_batu.png"
		_Items.TOMBAK_BESI: return "res://assets/textures/items/tombak_besi.png"
		_Items.KERIS_PUSAKA: return "res://assets/textures/items/keris_pusaka.png"
		_Items.PERISAI_KAYU: return "res://assets/textures/items/perisai_kayu.png"
		_Items.DAGING_MENTAH: return "res://assets/textures/items/daging_mentah.png"
		_Items.DAGING_PANGGANG: return "res://assets/textures/items/daging_panggang.png"
		_Items.KULIT_HEWAN: return "res://assets/textures/items/kulit_hewan.png"
		_Items.BULU_UNGGAS: return "res://assets/textures/items/bulu_unggas.png"
		_Items.ESENSI_BARA: return "res://assets/textures/items/esensi_bara.png"
		_Blocks.NASI_PANGGANG: return "res://assets/textures/items/nasi_panggang.png"
		_Blocks.BAMBU: return "res://assets/textures/items/bambu.png"
		_Blocks.PADI_LIAR: return "res://assets/textures/items/padi_liar.png"
		_Blocks.BUAH_KELAPA: return "res://assets/textures/items/buah_kelapa.png"
		_Items.CANGKUL_KAYU: return "res://assets/textures/items/cangkul_kayu.png"
		_Items.CANGKUL_BATU: return "res://assets/textures/items/cangkul_batu.png"
		_Items.CANGKUL_TEMBAGA: return "res://assets/textures/items/cangkul_tembaga.png"
		_Items.CANGKUL_BESI: return "res://assets/textures/items/cangkul_besi.png"
		_Items.BIBIT_PADI: return "res://assets/textures/items/bibit_padi.png"
		_Items.EMBER_BESI: return "res://assets/textures/items/ember_besi.png"
		_Items.EMBER_AIR: return "res://assets/textures/items/ember_air.png"
		_Items.EMBER_LAVA: return "res://assets/textures/items/ember_lava.png"
		_: return ""


static func is_sprite_item(item_id: int) -> bool:
	return get_sprite_path(item_id) != ""


static func _load_png_image(res_path: String) -> Image:
	if res_path == "":
		return null
	var img := Image.new()
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path) and img.load(abs_path) == OK:
		return img
	if ResourceLoader.exists(res_path):
		var res := load(res_path)
		if res is Texture2D:
			return res.get_image()
	return null


static func get_sprite_image(item_id: int) -> Image:
	if _sprite_images.has(item_id):
		return _sprite_images[item_id]
	var path: String = get_sprite_path(item_id)
	if path == "":
		return null
	var img: Image = _load_png_image(path)
	if img != null:
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		_sprite_images[item_id] = img
	return img


static func get_atlas_texture() -> Texture2D:
	if _atlas_texture != null:
		return _atlas_texture
	var img: Image = _load_png_image("res://assets/textures/atlas_padded.png")
	if img != null:
		_atlas_texture = ImageTexture.create_from_image(img)
		return _atlas_texture
	if ResourceLoader.exists("res://assets/textures/atlas_padded.png"):
		var res := load("res://assets/textures/atlas_padded.png")
		if res is Texture2D:
			_atlas_texture = res
			return _atlas_texture
	return null


static func get_item_icon(item_id: int) -> Texture2D:
	if item_id == _Blocks.UDARA:
		return null
	if _icon_cache.has(item_id):
		return _icon_cache[item_id]

	if is_sprite_item(item_id):
		var img: Image = get_sprite_image(item_id)
		if img == null:
			return null
		var tex := ImageTexture.create_from_image(img)
		_icon_cache[item_id] = tex
		return tex

	if item_id > _Blocks.UDARA and item_id <= _Blocks.MAX_BLOCK_ID:
		var atlas: Texture2D = get_atlas_texture()
		if atlas == null:
			return null
		var tile_idx: int = _Blocks.get_face_tile(item_id, Vector3i.RIGHT)
		if item_id == _Blocks.PETI_KAYU or item_id == _Blocks.TUNGKU:
			tile_idx = _Blocks.get_face_tile(item_id, Vector3i.BACK)
		var col: int = tile_idx % _Blocks.GRID_COLS
		var row: int = int(tile_idx / _Blocks.GRID_COLS)
		var region := Rect2(
			float(col * _Blocks.SLOT_SIZE + _Blocks.TILE_PAD),
			float(row * _Blocks.SLOT_SIZE + _Blocks.TILE_PAD),
			float(_Blocks.TILE_INNER),
			float(_Blocks.TILE_INNER)
		)
		var at := AtlasTexture.new()
		at.atlas = atlas
		at.region = region
		_icon_cache[item_id] = at
		return at
	return null
