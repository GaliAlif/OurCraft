extends RefCounted

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")


func test_meja_tempa_registry_and_tiles() -> String:
	if _Blocks.MEJA_TEMPA != 33:
		return "Expected MEJA_TEMPA == 33, got %d" % _Blocks.MEJA_TEMPA
	if _Blocks.MAX_BLOCK_ID != 58:
		return "Expected MAX_BLOCK_ID == 58, got %d" % _Blocks.MAX_BLOCK_ID
	if _Blocks.GRID_COLS != 8 or _Blocks.GRID_ROWS != 16 or _Blocks.ATLAS_W != 144 or _Blocks.ATLAS_H != 288:
		return "Expected 8x16 atlas 144x288"
	if _Blocks.TOOL_SHOVEL != 3:
		return "Expected TOOL_SHOVEL == 3, got %d" % _Blocks.TOOL_SHOVEL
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


func test_v11_blocks_categories_and_faces() -> String:
	var ids: Array[int] = [
		_Blocks.OBOR_BAMBU, _Blocks.PETI_KAYU, _Blocks.TUNGKU, _Blocks.BATA_TANAH_LIAT,
		_Blocks.BATU_CANDI, _Blocks.DINDING_BILIK, _Blocks.ATAP_RUMBIA, _Blocks.KACA,
		_Blocks.PAPAN_KELAPA, _Blocks.PAPAN_AKASIA, _Blocks.SEMAK_KERING,
	]
	for idx in range(ids.size()):
		var expected_id: int = 34 + idx
		if ids[idx] != expected_id:
			return "Expected block ID %d, got %d" % [expected_id, ids[idx]]
		if _Blocks.get_name_id(expected_id) == "Tidak Dikenal":
			return "Missing Indonesian name for block %d" % expected_id
		if not _Blocks.is_placeable(expected_id):
			return "Block %d must be placeable" % expected_id

	# KACA: solid + glass + translucent_surface + non-opaque
	if not _Blocks.is_solid(_Blocks.KACA) or not _Blocks.is_glass(_Blocks.KACA):
		return "KACA must be solid and glass"
	if not _Blocks.is_translucent_surface(_Blocks.KACA) or not _Blocks.is_translucent_surface(_Blocks.AIR):
		return "AIR and KACA must be translucent_surface"
	if _Blocks.is_translucent_surface(_Blocks.BATU):
		return "BATU must not be translucent_surface"
	if _Blocks.is_opaque(_Blocks.KACA):
		return "KACA must not be opaque"

	# OBOR_BAMBU: emissive_cutout + non-solid + targetable + non-opaque
	if not _Blocks.is_emissive_cutout(_Blocks.OBOR_BAMBU):
		return "OBOR_BAMBU must be emissive_cutout"
	if _Blocks.is_solid(_Blocks.OBOR_BAMBU) or not _Blocks.is_targetable(_Blocks.OBOR_BAMBU):
		return "OBOR_BAMBU must be non-solid and targetable"
	if _Blocks.is_opaque(_Blocks.OBOR_BAMBU):
		return "OBOR_BAMBU must not be opaque"

	# SEMAK_KERING: cross_plant + cutout + non-solid + targetable
	if not _Blocks.is_cross_plant(_Blocks.SEMAK_KERING) or not _Blocks.is_cutout(_Blocks.SEMAK_KERING):
		return "SEMAK_KERING must be cross_plant and cutout"
	if _Blocks.is_solid(_Blocks.SEMAK_KERING) or not _Blocks.is_targetable(_Blocks.SEMAK_KERING):
		return "SEMAK_KERING must be non-solid and targetable"

	# Natural planks
	for p in [_Blocks.PAPAN_KAYU, _Blocks.PAPAN_KELAPA, _Blocks.PAPAN_AKASIA]:
		if not _Blocks.is_natural_plank(p):
			return "Expected block %d to be natural plank" % p
	if _Blocks.is_natural_plank(_Blocks.KAYU_TROPIS):
		return "KAYU_TROPIS must not be natural plank"

	# Atlas tile indices 40..54
	if _Blocks.get_face_tile(_Blocks.OBOR_BAMBU, Vector3i.RIGHT) != 40:
		return "OBOR_BAMBU tile must be 40"
	if _Blocks.get_face_tile(_Blocks.PETI_KAYU, Vector3i.BACK) != 41:
		return "PETI_KAYU front (+Z) tile must be 41"
	if _Blocks.get_face_tile(_Blocks.PETI_KAYU, Vector3i.RIGHT) != 42:
		return "PETI_KAYU side tile must be 42"
	if _Blocks.get_face_tile(_Blocks.TUNGKU, Vector3i.BACK, false) != 43:
		return "TUNGKU unlit front (+Z) tile must be 43"
	if _Blocks.get_face_tile(_Blocks.TUNGKU, Vector3i.BACK, true) != 44:
		return "TUNGKU lit front (+Z) tile must be 44"
	if _Blocks.get_face_tile(_Blocks.TUNGKU, Vector3i.RIGHT, true) != 45:
		return "TUNGKU side tile must remain 45 when lit"
	if _Blocks.get_face_tile(_Blocks.TUNGKU, Vector3i.UP, true) != 46:
		return "TUNGKU top tile must remain 46 when lit"
	if _Blocks.get_face_tile(_Blocks.BATA_TANAH_LIAT, Vector3i.UP) != 47:
		return "BATA_TANAH_LIAT tile must be 47"
	if _Blocks.get_face_tile(_Blocks.BATU_CANDI, Vector3i.UP) != 48:
		return "BATU_CANDI tile must be 48"
	if _Blocks.get_face_tile(_Blocks.DINDING_BILIK, Vector3i.RIGHT) != 49:
		return "DINDING_BILIK tile must be 49"
	if _Blocks.get_face_tile(_Blocks.ATAP_RUMBIA, Vector3i.UP) != 50:
		return "ATAP_RUMBIA tile must be 50"
	if _Blocks.get_face_tile(_Blocks.KACA, Vector3i.UP) != 51:
		return "KACA tile must be 51"
	if _Blocks.get_face_tile(_Blocks.PAPAN_KELAPA, Vector3i.UP) != 52:
		return "PAPAN_KELAPA tile must be 52"
	if _Blocks.get_face_tile(_Blocks.PAPAN_AKASIA, Vector3i.UP) != 53:
		return "PAPAN_AKASIA tile must be 53"
	if _Blocks.get_face_tile(_Blocks.SEMAK_KERING, Vector3i.RIGHT) != 54:
		return "SEMAK_KERING tile must be 54"
	return "OK"


func test_gear_ids_never_placeable_or_block_colliding() -> String:
	var all_gear: Array[int] = [
		_Items.BELIUNG_KASAR, _Items.BELIUNG_KAYU,
		_Items.BELIUNG_BAMBU, _Items.BELIUNG_BATU, _Items.BELIUNG_TEMBAGA,
		_Items.BELIUNG_BESI, _Items.BELIUNG_PUSAKA,
		_Items.KAPAK_KASAR, _Items.KAPAK_KAYU,
		_Items.KAPAK_BAMBU, _Items.KAPAK_BATU, _Items.KAPAK_TEMBAGA,
		_Items.KAPAK_BESI, _Items.KAPAK_PUSAKA,
		_Items.SEKOP_KAYU, _Items.SEKOP_BAMBU, _Items.SEKOP_BATU,
		_Items.SEKOP_TEMBAGA, _Items.SEKOP_BESI, _Items.SEKOP_PUSAKA,
		_Items.CAPING, _Items.TOPI_VULKANIK,
		_Items.BAJU_TENUN, _Items.ZIRAH_VULKANIK,
	]
	if _Items.all_gear_ids().size() != 24:
		return "Expected 24 gear IDs, got %d" % _Items.all_gear_ids().size()
	for gid in all_gear:
		if not _Items.is_gear(gid):
			return "Expected gear id %d to be recognized" % gid
		if _Blocks.is_placeable(gid):
			return "Gear id %d must NEVER be placeable as a block" % gid
		if gid <= _Blocks.MAX_BLOCK_ID:
			return "Gear id %d collides with block IDs" % gid
		if _Items.get_equip_slot(gid) == "":
			return "Gear id %d missing equip slot" % gid
	if _Items.get_equip_slot(_Items.SEKOP_BESI) != "shovel":
		return "SEKOP_BESI equip slot must be shovel"
	if _Items.is_gear(_Blocks.BATU) or _Items.is_gear(_Blocks.MEJA_TEMPA):
		return "Blocks must not be recognized as gear"
	return "OK"


func test_non_block_items_stacks_and_validation() -> String:
	var non_blocks: Array[int] = _Items.all_non_block_items()
	if non_blocks.size() != 25:
		return "Expected 25 non-block items, got %d" % non_blocks.size()
	var expected: Array[int] = [
		_Items.TONGKAT, _Items.SERAT_ALAM, _Items.TALI_SERAT,
		_Items.BATANGAN_TEMBAGA, _Items.BATANGAN_BESI,
		_Items.TABUNG_AIR, _Items.TABUNG_AIR_ISI,
	]
	for idx in range(expected.size()):
		var iid: int = expected[idx]
		if iid != 201 + idx:
			return "Expected non-block item ID %d, got %d" % [201 + idx, iid]
		if _Blocks.is_placeable(iid) or _Items.is_gear(iid):
			return "Non-block item %d must be neither placeable nor gear" % iid
		if _Items.get_item_name(iid) == "Tidak Dikenal":
			return "Missing name for non-block item %d" % iid
		if not _Items.is_valid_item_id(iid):
			return "Expected non-block item %d to be valid" % iid
	if _Items.get_max_stack(_Items.TABUNG_AIR) != 1 or _Items.get_max_stack(_Items.TABUNG_AIR_ISI) != 1:
		return "Water tubes must have max stack 1"
	if _Items.get_max_stack(_Items.SEKOP_BESI) != 1:
		return "Shovel must have max stack 1"
	if _Items.get_max_stack(_Items.TONGKAT) != 64 or _Items.get_max_stack(_Items.SERAT_ALAM) != 64 or _Items.get_max_stack(_Blocks.BATU) != 64:
		return "Materials and blocks must have max stack 64"
	for valid_id in [1, 34, 46, 100, 106, 110, 116, 140, 145, 150, 154, 201, 212]:
		if not _Items.is_valid_item_id(valid_id):
			return "Expected %d to be valid item ID" % valid_id
	for invalid_id in [0, -1, 59, 99, 155, 200, 213, 218]:
		if _Items.is_valid_item_id(invalid_id):
			return "Expected %d to be invalid item ID" % invalid_id
	return "OK"


func test_ui_theme_v11_tooltips() -> String:
	var _UiTheme := preload("res://scripts/core/ui_theme.gd")
	var t_shovel: String = _UiTheme.build_item_tooltip_text(_Items.SEKOP_BESI, _Items.RARITY_LANGKA, _Items.PASSIVE_RINGAN_TANGAN, 1, false, false)
	if not t_shovel.contains("Sekop") or not t_shovel.contains("Klik di Tas untuk langsung pasang"):
		return "Unequipped shovel tooltip missing label/hint: %s" % t_shovel
	var t_equipped: String = _UiTheme.build_item_tooltip_text(_Items.SEKOP_BESI, _Items.RARITY_BIASA, 0, 1, false, true)
	if t_equipped.contains("Klik di Tas untuk langsung pasang"):
		return "Equipped tooltip must omit bag equip hint: %s" % t_equipped
	var t_tube: String = _UiTheme.build_item_tooltip_text(_Items.TABUNG_AIR_ISI, 0, 0, 1, false)
	if not t_tube.contains("Tabung Air") or not t_tube.contains("+35 Haus"):
		return "TABUNG_AIR_ISI tooltip missing name/thirst: %s" % t_tube
	var t_chest: String = _UiTheme.build_item_tooltip_text(_Blocks.PETI_KAYU, 0, 0, 1, false)
	if not t_chest.contains("Peti Kayu") or not t_chest.contains("16 slot"):
		return "PETI_KAYU tooltip incomplete: %s" % t_chest
	var t_furnace: String = _UiTheme.build_item_tooltip_text(_Blocks.TUNGKU, 0, 0, 1, false)
	if not t_furnace.contains("Tungku"):
		return "TUNGKU tooltip incomplete: %s" % t_furnace
	return "OK"


func test_hardness_and_tier_gates() -> String:
	if _Blocks.get_min_pickaxe_tier(_Blocks.OBSIDIAN) != 4:
		return "Obsidian must require tier 4 (Beliung Besi)"
	if _Blocks.get_min_pickaxe_tier(_Blocks.BATU_PUSAKA) != 4:
		return "Batu Pusaka must require tier 4 (Beliung Besi)"
	if _Blocks.get_min_pickaxe_tier(_Blocks.BATU) != 0:
		return "Batu should have min pickaxe tier 0"
	if _Blocks.get_min_tool_tier(_Blocks.KAYU_TROPIS) != 1:
		return "KAYU_TROPIS must require tool tier 1"
	if _Blocks.get_min_tool_tier(_Blocks.BATU) != 1:
		return "BATU must require tool tier 1"
	if _Blocks.get_min_tool_tier(_Blocks.BIJIH_TEMBAGA) != 2:
		return "BIJIH_TEMBAGA must require tool tier 2"
	if _Blocks.get_min_tool_tier(_Blocks.BIJIH_BESI) != 3:
		return "BIJIH_BESI must require tool tier 3"
	if _Blocks.get_min_tool_tier(_Blocks.OBSIDIAN) != 4:
		return "OBSIDIAN must require tool tier 4"
	if _Blocks.get_min_tool_tier(_Blocks.BATU_PUSAKA) != 4:
		return "BATU_PUSAKA must require tool tier 4"
	if _Blocks.get_min_tool_tier(_Blocks.PAPAN_KAYU) != 0 or _Blocks.get_min_tool_tier(_Blocks.TANAH) != 0:
		return "PAPAN_KAYU and TANAH must have min tool tier 0"
	if _Blocks.get_preferred_tool_kind(_Blocks.BATU) != _Blocks.TOOL_PICKAXE:
		return "Batu should prefer pickaxe"
	if _Blocks.get_preferred_tool_kind(_Blocks.KAYU_TROPIS) != _Blocks.TOOL_AXE:
		return "Kayu Tropis should prefer axe"
	if _Blocks.get_preferred_tool_kind(_Blocks.TANAH) != _Blocks.TOOL_SHOVEL:
		return "Tanah should prefer shovel"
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


func test_v12_tuned_hardness_values() -> String:
	var expected := {
		_Blocks.OBOR_BAMBU: 0.05,
		_Blocks.SEMAK_KERING: 0.05,
		_Blocks.TANAH: 0.11,
		_Blocks.RUMPUT: 0.11,
		_Blocks.PASIR: 0.11,
		_Blocks.DAUN_TROPIS: 0.11,
		_Blocks.BAMBU: 0.11,
		_Blocks.PADI_LIAR: 0.11,
		_Blocks.KACA: 0.20,
		_Blocks.DINDING_BILIK: 0.28,
		_Blocks.ATAP_RUMBIA: 0.28,
		_Blocks.KAYU_TROPIS: 0.42,
		_Blocks.PAPAN_KAYU: 0.42,
		_Blocks.API_UNGGUN: 0.42,
		_Blocks.MEJA_TEMPA: 0.42,
		_Blocks.PETI_KAYU: 0.42,
		_Blocks.BATU: 0.58,
		_Blocks.BATU_VULKANIK: 0.58,
		_Blocks.TUNGKU: 0.58,
		_Blocks.BATA_TANAH_LIAT: 0.58,
		_Blocks.BATU_CANDI: 0.58,
		_Blocks.BATU_BARA: 0.78,
		_Blocks.BIJIH_TEMBAGA: 0.78,
		_Blocks.BIJIH_BESI: 0.78,
		_Blocks.OBSIDIAN: 1.45,
		_Blocks.BATU_PUSAKA: 1.45,
	}
	for bid in expected.keys():
		var want: float = float(expected[bid])
		var got: float = _Blocks.get_hardness(int(bid))
		if not is_equal_approx(got, want):
			return "Hardness for block %d expected %.2f, got %.2f" % [int(bid), want, got]
	return "OK"
