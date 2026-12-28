extends RefCounted

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")


func test_meja_tempa_registry_and_tiles() -> String:
	if _Blocks.MEJA_TEMPA != 33:
		return "Expected MEJA_TEMPA == 33, got %d" % _Blocks.MEJA_TEMPA
	if _Blocks.MAX_BLOCK_ID != 33:
		return "Expected MAX_BLOCK_ID == 33, got %d" % _Blocks.MAX_BLOCK_ID
	if _Blocks.get_name_id(_Blocks.MEJA_TEMPA) != "Meja Tempa":
		return "Unexpected name: %s" % _Blocks.get_name_id(_Blocks.MEJA_TEMPA)
	if not _Blocks.is_solid(_Blocks.MEJA_TEMPA):
		return "MEJA_TEMPA must be solid"
	if not _Blocks.is_placeable(_Blocks.MEJA_TEMPA):
		return "MEJA_TEMPA must be placeable"
	if _Blocks.get_face_tile(_Blocks.MEJA_TEMPA, Vector3i.UP) != 38:
		return "Expected MEJA_TEMPA top tile 38"
	if _Blocks.get_face_tile(_Blocks.MEJA_TEMPA, Vector3i.RIGHT) != 39:
		return "Expected MEJA_TEMPA side tile 39"
	return "OK"


func test_gear_ids_never_placeable_or_block_colliding() -> String:
	var all_gear: Array[int] = [
		_Items.BELIUNG_BAMBU, _Items.BELIUNG_BATU, _Items.BELIUNG_TEMBAGA,
		_Items.BELIUNG_BESI, _Items.BELIUNG_PUSAKA,
		_Items.KAPAK_BAMBU, _Items.KAPAK_BATU, _Items.KAPAK_TEMBAGA,
		_Items.KAPAK_BESI, _Items.KAPAK_PUSAKA,
		_Items.CAPING, _Items.TOPI_VULKANIK,
		_Items.BAJU_TENUN, _Items.ZIRAH_VULKANIK,
	]
	for gid in all_gear:
		if not _Items.is_gear(gid):
			return "Expected gear id %d to be recognized" % gid
		if _Blocks.is_placeable(gid):
			return "Gear id %d must NEVER be placeable as a block" % gid
		if gid <= _Blocks.MAX_BLOCK_ID:
			return "Gear id %d collides with block IDs" % gid
		if _Items.get_equip_slot(gid) == "":
			return "Gear id %d missing equip slot" % gid
	if _Items.is_gear(_Blocks.BATU) or _Items.is_gear(_Blocks.MEJA_TEMPA):
		return "Blocks must not be recognized as gear"
	return "OK"


func test_hardness_and_tier_gates() -> String:
	if _Blocks.get_min_pickaxe_tier(_Blocks.OBSIDIAN) != 4:
		return "Obsidian must require tier 4 (Beliung Besi)"
	if _Blocks.get_min_pickaxe_tier(_Blocks.BATU_PUSAKA) != 4:
		return "Batu Pusaka must require tier 4 (Beliung Besi)"
	if _Blocks.get_min_pickaxe_tier(_Blocks.BATU) != 0:
		return "Batu should have min pickaxe tier 0"
	if _Blocks.get_preferred_tool_kind(_Blocks.BATU) != _Blocks.TOOL_PICKAXE:
		return "Batu should prefer pickaxe"
	if _Blocks.get_preferred_tool_kind(_Blocks.KAYU_TROPIS) != _Blocks.TOOL_AXE:
		return "Kayu Tropis should prefer axe"
	var h_obs: float = _Blocks.get_hardness(_Blocks.OBSIDIAN)
	var h_stone: float = _Blocks.get_hardness(_Blocks.BATU)
	var h_dirt: float = _Blocks.get_hardness(_Blocks.TANAH)
	if not (h_obs > h_stone and h_stone > h_dirt and h_dirt > 0.0):
		return "Expected hardness ordering obsidian > stone > dirt > 0"
	return "OK"


func test_rarity_and_armor_metadata() -> String:
	var m_biasa: float = _Items.get_rarity_mult(_Items.RARITY_BIASA)
	var m_langka: float = _Items.get_rarity_mult(_Items.RARITY_LANGKA)
	var m_pusaka: float = _Items.get_rarity_mult(_Items.RARITY_PUSAKA)
	if not (m_pusaka > m_langka and m_langka > m_biasa and is_equal_approx(m_biasa, 1.0)):
		return "Unexpected rarity multipliers"
	var zirah: Dictionary = _Items.get_armor_stats(_Items.ZIRAH_VULKANIK)
	if float(zirah.get("lava_dmg_mult", 1.0)) >= 0.7:
		return "Zirah Vulkanik must significantly reduce lava damage"
	var caping: Dictionary = _Items.get_armor_stats(_Items.CAPING)
	if float(caping.get("rain_protect", 0.0)) < 0.7:
		return "Caping must protect against rain >= 0.7"
	if _Items.get_display_name(_Items.BELIUNG_PUSAKA, _Items.RARITY_PUSAKA).find("Pusaka") < 0:
		return "Display name should include rarity label"
	return "OK"
