extends RefCounted

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Assets := preload("res://scripts/core/item_asset_registry.gd")


func test_all_53_sprite_items_have_valid_16x16_images() -> String:
	var sprite_ids: Array[int] = _Items.all_gear_ids()
	sprite_ids.append(_Blocks.NASI_PANGGANG)
	sprite_ids.append(_Blocks.BAMBU)
	sprite_ids.append(_Blocks.PADI_LIAR)
	sprite_ids.append(_Blocks.BUAH_KELAPA)
	for iid in _Items.all_non_block_items():
		sprite_ids.append(iid)
	if sprite_ids.size() != 53:
		return "Expected 53 sprite items, got %d" % sprite_ids.size()

	for item_id in sprite_ids:
		if not _Assets.is_sprite_item(item_id):
			return "Expected item %d to be sprite item" % item_id
		var img: Image = _Assets.get_sprite_image(item_id)
		if img == null:
			return "Missing sprite Image for item %d (%s)" % [item_id, _Assets.get_sprite_path(item_id)]
		if img.get_width() != 16 or img.get_height() != 16:
			return "Expected 16x16 sprite for %d, got %dx%d" % [item_id, img.get_width(), img.get_height()]
		var opaque_cnt: int = 0
		for y in range(16):
			for x in range(16):
				if img.get_pixel(x, y).a >= 0.5:
					opaque_cnt += 1
		if opaque_cnt < 20:
			return "Sprite %d has too few opaque pixels (%d)" % [item_id, opaque_cnt]
	return "OK"


func test_all_blocks_and_gear_return_valid_icons() -> String:
	if _Assets.get_item_icon(_Blocks.UDARA) != null:
		return "UDARA must return null icon"
	if _Assets.get_atlas_texture() == null:
		return "Atlas texture must load in headless mode"

	var all_ids: Array[int] = _Blocks.all_creative_items()
	for gid in _Items.all_gear_ids():
		all_ids.append(gid)
	for iid in _Items.all_non_block_items():
		all_ids.append(iid)
	all_ids.append(_Blocks.BATU_DASAR)

	for id in all_ids:
		var tex: Texture2D = _Assets.get_item_icon(id)
		if tex == null:
			return "Missing icon texture for item/block id %d" % id
		if tex.get_width() <= 0 or tex.get_height() <= 0:
			return "Invalid icon dimensions for id %d" % id

	var peti_tex: Texture2D = _Assets.get_item_icon(_Blocks.PETI_KAYU)
	var tungku_tex: Texture2D = _Assets.get_item_icon(_Blocks.TUNGKU)
	if not (peti_tex is AtlasTexture) or (peti_tex as AtlasTexture).region != Rect2(19, 91, 16, 16):
		return "PETI_KAYU icon must use front-face tile 41 (19,91,16,16)"
	if not (tungku_tex is AtlasTexture) or (tungku_tex as AtlasTexture).region != Rect2(55, 91, 16, 16):
		return "TUNGKU icon must use front-face unlit tile 43 (55,91,16,16)"
	return "OK"
