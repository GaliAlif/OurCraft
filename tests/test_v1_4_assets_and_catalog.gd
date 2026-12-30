extends Node

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Assets := preload("res://scripts/core/item_asset_registry.gd")
const _Recipes := preload("res://scripts/core/recipe_registry.gd")
const _Audio := preload("res://scripts/core/audio_manager.gd")
const _Inventory := preload("res://scripts/player/inventory.gd")
const _Skills := preload("res://scripts/player/skill_system.gd")


func test_v14_blocks_classifications_and_face_tiles() -> String:
	var expected_ids := {
		"PINTU_KAYU": [_Blocks.PINTU_KAYU, 47, "Pintu Kayu", 0.42, _Blocks.TOOL_AXE],
		"TANGGA_BAMBU": [_Blocks.TANGGA_BAMBU, 48, "Tangga Bambu", 0.18, _Blocks.TOOL_AXE],
		"PAGAR_KAYU": [_Blocks.PAGAR_KAYU, 49, "Pagar Kayu", 0.40, _Blocks.TOOL_AXE],
		"LEMPENG_KAYU": [_Blocks.LEMPENG_KAYU, 50, "Lempeng Kayu", 0.32, _Blocks.TOOL_AXE],
		"LEMPENG_BATU": [_Blocks.LEMPENG_BATU, 51, "Lempeng Batu", 0.48, _Blocks.TOOL_PICKAXE],
		"TANGGA_BLOK": [_Blocks.TANGGA_BLOK, 52, "Tangga Blok", 0.50, _Blocks.TOOL_PICKAXE],
		"TANAH_GARAPAN": [_Blocks.TANAH_GARAPAN, 53, "Tanah Garapan", 0.14, _Blocks.TOOL_SHOVEL],
		"TANAH_GARAPAN_BASAH": [_Blocks.TANAH_GARAPAN_BASAH, 54, "Tanah Garapan Basah", 0.14, _Blocks.TOOL_SHOVEL],
		"PADI_1": [_Blocks.PADI_1, 55, "Padi Muda", 0.05, _Blocks.TOOL_NONE],
		"PADI_2": [_Blocks.PADI_2, 56, "Padi Tumbuh", 0.05, _Blocks.TOOL_NONE],
		"PADI_3": [_Blocks.PADI_3, 57, "Padi Matang", 0.05, _Blocks.TOOL_NONE],
		"BIBIT_POHON": [_Blocks.BIBIT_POHON, 58, "Bibit Pohon", 0.05, _Blocks.TOOL_NONE],
	}
	if _Blocks.MAX_BLOCK_ID != 58:
		return "Expected MAX_BLOCK_ID == 58, got %d" % _Blocks.MAX_BLOCK_ID

	for k in expected_ids.keys():
		var row: Array = expected_ids[k]
		var bid: int = int(row[0])
		var want_id: int = int(row[1])
		var want_name: String = str(row[2])
		var want_hard: float = float(row[3])
		var want_tool: int = int(row[4])
		if bid != want_id:
			return "Expected %s == %d, got %d" % [k, want_id, bid]
		if _Blocks.get_name_id(bid) != want_name:
			return "Expected name '%s' for %s, got '%s'" % [want_name, k, _Blocks.get_name_id(bid)]
		if not is_equal_approx(_Blocks.get_hardness(bid), want_hard):
			return "Expected hardness %.2f for %s, got %.2f" % [want_hard, k, _Blocks.get_hardness(bid)]
		if _Blocks.get_preferred_tool_kind(bid) != want_tool:
			return "Expected tool %d for %s, got %d" % [want_tool, k, _Blocks.get_preferred_tool_kind(bid)]
		if _Blocks.is_opaque(bid):
			return "All v1.4 blocks (%s=%d) must have is_opaque == false" % [k, bid]
		if not _Blocks.is_targetable(bid):
			return "All v1.4 blocks (%s=%d) must be targetable" % [k, bid]
		if _Assets.get_item_icon(bid) == null:
			return "Expected non-null icon for block %s (%d)" % [k, bid]

	var non_cube_solids: Array[int] = [
		_Blocks.PINTU_KAYU, _Blocks.PAGAR_KAYU, _Blocks.LEMPENG_KAYU, _Blocks.LEMPENG_BATU, _Blocks.TANGGA_BLOK,
	]
	for bid in non_cube_solids:
		if not _Blocks.is_non_cube_solid(bid):
			return "Expected is_non_cube_solid(%d) == true" % bid
		if not _Blocks.is_solid(bid):
			return "Expected is_solid(%d) == true" % bid
	for bid in [_Blocks.BATU, _Blocks.TANGGA_BAMBU, _Blocks.TANAH_GARAPAN, _Blocks.TANAH_GARAPAN_BASAH, _Blocks.PADI_1, _Blocks.BIBIT_POHON]:
		if _Blocks.is_non_cube_solid(bid):
			return "Expected is_non_cube_solid(%d) == false" % bid

	if not _Blocks.is_climbable(_Blocks.TANGGA_BAMBU):
		return "TANGGA_BAMBU must be climbable"
	if _Blocks.is_solid(_Blocks.TANGGA_BAMBU) or not _Blocks.is_cutout(_Blocks.TANGGA_BAMBU):
		return "TANGGA_BAMBU must be non-solid and cutout"
	if _Blocks.is_climbable(_Blocks.PINTU_KAYU) or _Blocks.is_climbable(_Blocks.BAMBU):
		return "Only TANGGA_BAMBU should be climbable"

	for bid in [_Blocks.TANAH_GARAPAN, _Blocks.TANAH_GARAPAN_BASAH]:
		if not _Blocks.is_farmland(bid) or not _Blocks.is_solid(bid):
			return "Farmland %d must be farmland and solid" % bid
	if _Blocks.is_farmland(_Blocks.TANAH) or _Blocks.is_farmland(_Blocks.TANAH_SUBUR):
		return "TANAH/TANAH_SUBUR must not be farmland"

	for bid in [_Blocks.PADI_1, _Blocks.PADI_2, _Blocks.PADI_3, _Blocks.BIBIT_POHON]:
		if not _Blocks.is_crop(bid):
			return "Expected is_crop(%d) == true" % bid
		if not _Blocks.is_cross_plant(bid) or not _Blocks.is_cutout(bid):
			return "Crop %d must be cross_plant and cutout" % bid
		if _Blocks.is_solid(bid):
			return "Crop %d must be non-solid" % bid
	if _Blocks.is_crop(_Blocks.PADI_LIAR) or _Blocks.is_crop(_Blocks.TANAH_GARAPAN):
		return "PADI_LIAR/TANAH_GARAPAN must not be is_crop"

	var washable: Array[int] = [
		_Blocks.BAMBU, _Blocks.PADI_LIAR, _Blocks.SEMAK_KERING, _Blocks.OBOR_BAMBU,
		_Blocks.PADI_1, _Blocks.PADI_2, _Blocks.PADI_3, _Blocks.BIBIT_POHON,
	]
	for bid in washable:
		if not _Blocks.is_washable_plant(bid):
			return "Expected is_washable_plant(%d) == true" % bid
	for bid in [_Blocks.BATU, _Blocks.PINTU_KAYU, _Blocks.TANGGA_BAMBU, _Blocks.TANAH_GARAPAN]:
		if _Blocks.is_washable_plant(bid):
			return "Expected is_washable_plant(%d) == false" % bid

	var placeable_v14: Array[int] = [
		_Blocks.PINTU_KAYU, _Blocks.TANGGA_BAMBU, _Blocks.PAGAR_KAYU,
		_Blocks.LEMPENG_KAYU, _Blocks.LEMPENG_BATU, _Blocks.TANGGA_BLOK, _Blocks.BIBIT_POHON,
	]
	var non_placeable_v14: Array[int] = [
		_Blocks.TANAH_GARAPAN, _Blocks.TANAH_GARAPAN_BASAH, _Blocks.PADI_1, _Blocks.PADI_2, _Blocks.PADI_3,
	]
	var all_pl: Array[int] = _Blocks.all_placeable_blocks()
	for bid in placeable_v14:
		if not _Blocks.is_placeable(bid) or not all_pl.has(bid):
			return "Block %d must be placeable and in all_placeable_blocks()" % bid
	for bid in non_placeable_v14:
		if _Blocks.is_placeable(bid) or all_pl.has(bid):
			return "Block %d must NOT be placeable or in all_placeable_blocks()" % bid

	# Face tiles 58..71
	if _Blocks.get_face_tile(_Blocks.PINTU_KAYU, Vector3i.UP) != 10 or _Blocks.get_face_tile(_Blocks.PINTU_KAYU, Vector3i.DOWN) != 10:
		return "PINTU_KAYU UP/DOWN must be tile 10"
	if _Blocks.get_face_tile(_Blocks.PINTU_KAYU, Vector3i.RIGHT) != 59:
		return "PINTU_KAYU default side must be tile 59, got %d" % _Blocks.get_face_tile(_Blocks.PINTU_KAYU, Vector3i.RIGHT)
	if _Blocks.get_face_tile(_Blocks.PINTU_KAYU, Vector3i.RIGHT, true) != 58:
		return "PINTU_KAYU top-half side must be tile 58, got %d" % _Blocks.get_face_tile(_Blocks.PINTU_KAYU, Vector3i.RIGHT, true)
	if _Blocks.get_face_tile(_Blocks.TANGGA_BAMBU, Vector3i.RIGHT) != 60:
		return "TANGGA_BAMBU tile must be 60"
	if _Blocks.get_face_tile(_Blocks.PAGAR_KAYU, Vector3i.RIGHT) != 61:
		return "PAGAR_KAYU tile must be 61"
	if _Blocks.get_face_tile(_Blocks.LEMPENG_KAYU, Vector3i.UP) != 10 or _Blocks.get_face_tile(_Blocks.LEMPENG_KAYU, Vector3i.DOWN) != 10 or _Blocks.get_face_tile(_Blocks.LEMPENG_KAYU, Vector3i.RIGHT) != 62:
		return "LEMPENG_KAYU tiles must be UP/DOWN=10, sides=62"
	if _Blocks.get_face_tile(_Blocks.LEMPENG_BATU, Vector3i.UP) != 63 or _Blocks.get_face_tile(_Blocks.LEMPENG_BATU, Vector3i.DOWN) != 63 or _Blocks.get_face_tile(_Blocks.LEMPENG_BATU, Vector3i.RIGHT) != 64:
		return "LEMPENG_BATU tiles must be UP/DOWN=63, sides=64"
	if _Blocks.get_face_tile(_Blocks.TANGGA_BLOK, Vector3i.RIGHT) != 65:
		return "TANGGA_BLOK tile must be 65"
	if _Blocks.get_face_tile(_Blocks.TANAH_GARAPAN, Vector3i.UP) != 66 or _Blocks.get_face_tile(_Blocks.TANAH_GARAPAN, Vector3i.DOWN) != 2 or _Blocks.get_face_tile(_Blocks.TANAH_GARAPAN, Vector3i.RIGHT) != 2:
		return "TANAH_GARAPAN tiles must be UP=66, DOWN/sides=2"
	if _Blocks.get_face_tile(_Blocks.TANAH_GARAPAN_BASAH, Vector3i.UP) != 67 or _Blocks.get_face_tile(_Blocks.TANAH_GARAPAN_BASAH, Vector3i.DOWN) != 2 or _Blocks.get_face_tile(_Blocks.TANAH_GARAPAN_BASAH, Vector3i.RIGHT) != 2:
		return "TANAH_GARAPAN_BASAH tiles must be UP=67, DOWN/sides=2"
	if _Blocks.get_face_tile(_Blocks.PADI_1, Vector3i.UP) != 68:
		return "PADI_1 tile must be 68"
	if _Blocks.get_face_tile(_Blocks.PADI_2, Vector3i.UP) != 69:
		return "PADI_2 tile must be 69"
	if _Blocks.get_face_tile(_Blocks.PADI_3, Vector3i.UP) != 70:
		return "PADI_3 tile must be 70"
	if _Blocks.get_face_tile(_Blocks.BIBIT_POHON, Vector3i.UP) != 71:
		return "BIBIT_POHON tile must be 71"

	return "OK"


func test_v14_hoes_seeds_buckets_catalog_and_icons() -> String:
	var expected := {
		"CANGKUL_KAYU": [_Items.CANGKUL_KAYU, 165, "Cangkul Kayu", 1],
		"CANGKUL_BATU": [_Items.CANGKUL_BATU, 166, "Cangkul Batu", 1],
		"CANGKUL_TEMBAGA": [_Items.CANGKUL_TEMBAGA, 167, "Cangkul Tembaga", 1],
		"CANGKUL_BESI": [_Items.CANGKUL_BESI, 168, "Cangkul Besi", 1],
		"BIBIT_PADI": [_Items.BIBIT_PADI, 214, "Bibit Padi", 64],
		"EMBER_BESI": [_Items.EMBER_BESI, 215, "Ember Besi", 1],
		"EMBER_AIR": [_Items.EMBER_AIR, 216, "Ember Air", 1],
		"EMBER_LAVA": [_Items.EMBER_LAVA, 217, "Ember Lava", 1],
	}
	var non_blocks: Array[int] = _Items.all_non_block_items()
	for k in expected.keys():
		var row: Array = expected[k]
		var iid: int = int(row[0])
		if iid != int(row[1]):
			return "Expected %s == %d, got %d" % [k, int(row[1]), iid]
		if _Items.get_item_name(iid) != str(row[2]):
			return "Expected name '%s' for %s, got '%s'" % [str(row[2]), k, _Items.get_item_name(iid)]
		if _Items.get_max_stack(iid) != int(row[3]):
			return "Expected max stack %d for %s, got %d" % [int(row[3]), k, _Items.get_max_stack(iid)]
		if not _Items.is_valid_item_id(iid):
			return "Expected %s (%d) to be valid item ID" % [k, iid]
		if _Items.is_gear(iid):
			return "%s must NOT be equip-slot gear" % k
		if _Blocks.is_placeable(iid):
			return "%s must NOT be placeable block" % k
		if not non_blocks.has(iid):
			return "%s must be in all_non_block_items()" % k
		if not _Assets.is_sprite_item(iid):
			return "%s must be a sprite item" % k
		var img: Image = _Assets.get_sprite_image(iid)
		if img == null or img.get_width() != 16 or img.get_height() != 16:
			return "%s missing valid 16x16 sprite PNG" % k
		if _Assets.get_item_icon(iid) == null:
			return "%s missing non-null icon" % k

	for hid in [_Items.CANGKUL_KAYU, _Items.CANGKUL_BATU, _Items.CANGKUL_TEMBAGA, _Items.CANGKUL_BESI]:
		if not _Items.is_hoe(hid) or _Items.is_bucket(hid):
			return "Expected %d to be hoe and not bucket" % hid
	for bid in [_Items.EMBER_BESI, _Items.EMBER_AIR, _Items.EMBER_LAVA]:
		if not _Items.is_bucket(bid) or _Items.is_hoe(bid):
			return "Expected %d to be bucket and not hoe" % bid
	if _Items.is_hoe(_Items.BIBIT_PADI) or _Items.is_bucket(_Items.BIBIT_PADI):
		return "BIBIT_PADI must be neither hoe nor bucket"
	if _Items.is_hoe(_Items.BELIUNG_KAYU) or _Items.is_bucket(_Items.TABUNG_AIR):
		return "Existing tools/tubes must not match is_hoe/is_bucket"
	if _Inventory.EQUIP_KEYS.size() != 5:
		return "Inventory.EQUIP_KEYS must remain 5 slots, got %d" % _Inventory.EQUIP_KEYS.size()
	for bad_id in [59, 164, 169, 213, 218]:
		if _Items.is_valid_item_id(bad_id):
			return "Expected %d to be invalid item ID" % bad_id
	return "OK"


func test_v14_12_recipes_gating_and_crafting() -> String:
	var expected_recipes := {
		"pintu_kayu": {"out": _Blocks.PINTU_KAYU, "cnt": 1, "forge": false, "skill": _Skills.SKILL_MENEBANG},
		"tangga_bambu": {"out": _Blocks.TANGGA_BAMBU, "cnt": 3, "forge": false, "skill": _Skills.SKILL_MENEBANG},
		"pagar_kayu": {"out": _Blocks.PAGAR_KAYU, "cnt": 3, "forge": false, "skill": _Skills.SKILL_MENEBANG},
		"lempeng_kayu": {"out": _Blocks.LEMPENG_KAYU, "cnt": 6, "forge": false, "skill": _Skills.SKILL_MENEBANG},
		"cangkul_kayu": {"out": _Items.CANGKUL_KAYU, "cnt": 1, "forge": false, "skill": _Skills.SKILL_MENEBANG},
		"bibit_padi_dari_padi": {"out": _Items.BIBIT_PADI, "cnt": 2, "forge": false, "skill": _Skills.SKILL_MENEBANG},
		"lempeng_batu": {"out": _Blocks.LEMPENG_BATU, "cnt": 6, "forge": true, "skill": _Skills.SKILL_MENAMBANG},
		"tangga_blok": {"out": _Blocks.TANGGA_BLOK, "cnt": 4, "forge": true, "skill": _Skills.SKILL_MENAMBANG},
		"cangkul_batu": {"out": _Items.CANGKUL_BATU, "cnt": 1, "forge": true, "skill": _Skills.SKILL_MENAMBANG},
		"cangkul_tembaga": {"out": _Items.CANGKUL_TEMBAGA, "cnt": 1, "forge": true, "skill": _Skills.SKILL_MENAMBANG},
		"cangkul_besi": {"out": _Items.CANGKUL_BESI, "cnt": 1, "forge": true, "skill": _Skills.SKILL_MENAMBANG},
		"ember_besi": {"out": _Items.EMBER_BESI, "cnt": 1, "forge": true, "skill": _Skills.SKILL_MENAMBANG},
	}
	for rid in expected_recipes.keys():
		var rec: Dictionary = _Recipes.get_recipe(rid)
		if rec.is_empty():
			return "Missing recipe: %s" % rid
		var want: Dictionary = expected_recipes[rid]
		if int(rec.output_id) != int(want.out) or int(rec.output_count) != int(want.cnt):
			return "Recipe %s output mismatch: got %d x%d" % [rid, int(rec.output_id), int(rec.output_count)]
		if bool(rec.requires_forge) != bool(want.forge):
			return "Recipe %s requires_forge mismatch: got %s" % [rid, str(rec.requires_forge)]
		if int(rec.skill_id) != int(want.skill):
			return "Recipe %s skill_id mismatch: got %d" % [rid, int(rec.skill_id)]

	# Verify hand-craft and forge execution with real Inventory
	var inv = _Inventory.new()
	var sk = _Skills.new()
	inv.add_item(_Blocks.PAPAN_KAYU, 13)
	inv.add_item(_Items.TALI_SERAT, 1)
	inv.add_item(_Blocks.BAMBU, 4)
	inv.add_item(_Items.TONGKAT, 12)
	inv.add_item(_Blocks.PADI_LIAR, 1)
	inv.add_item(_Blocks.BATU, 9)
	inv.add_item(_Items.BATANGAN_TEMBAGA, 2)
	inv.add_item(_Items.BATANGAN_BESI, 5)

	for rid in ["pintu_kayu", "tangga_bambu", "pagar_kayu", "lempeng_kayu", "cangkul_kayu", "bibit_padi_dari_padi"]:
		var res: Dictionary = _Recipes.craft(rid, inv, sk, false, false)
		if not bool(res.ok):
			inv.free(); sk.free()
			return "Hand-craft recipe %s failed: %s" % [rid, str(res)]

	# Forge recipes must fail when at_forge == false
	for rid in ["lempeng_batu", "tangga_blok", "cangkul_batu", "cangkul_tembaga", "cangkul_besi", "ember_besi"]:
		var fail_res: Dictionary = _Recipes.craft(rid, inv, sk, false, false)
		if bool(fail_res.ok):
			inv.free(); sk.free()
			return "Forge recipe %s must fail when at_forge == false" % rid
		var ok_res: Dictionary = _Recipes.craft(rid, inv, sk, true, false)
		if not bool(ok_res.ok):
			inv.free(); sk.free()
			return "Forge recipe %s failed at forge: %s" % [rid, str(ok_res)]

	var expected_counts := {
		_Blocks.PINTU_KAYU: 1,
		_Blocks.TANGGA_BAMBU: 3,
		_Blocks.PAGAR_KAYU: 3,
		_Blocks.LEMPENG_KAYU: 6,
		_Items.CANGKUL_KAYU: 1,
		_Items.BIBIT_PADI: 2,
		_Blocks.LEMPENG_BATU: 6,
		_Blocks.TANGGA_BLOK: 4,
		_Items.CANGKUL_BATU: 1,
		_Items.CANGKUL_TEMBAGA: 1,
		_Items.CANGKUL_BESI: 1,
		_Items.EMBER_BESI: 1,
	}
	for oid in expected_counts.keys():
		var got: int = inv.count_item(int(oid))
		var want_c: int = int(expected_counts[oid])
		if got != want_c:
			inv.free(); sk.free()
			return "Crafted output %d expected count %d, got %d" % [int(oid), want_c, got]

	inv.free()
	sk.free()
	return "OK"


func test_v14_sfx_loaded_and_playable() -> String:
	var am = _Audio.new()
	add_child(am)
	var ok_streams: bool = (
		am.has_stream("door_toggle")
		and am.has_stream("till_soil")
		and am.has_stream("bucket_fluid")
	)
	var cnt: int = am.get_loaded_sfx_count()
	am.play_door_toggle()
	am.play_till_soil()
	am.play_bucket_fluid()
	am.queue_free()
	if not ok_streams:
		return "Missing one or more v1.4 SFX streams (door_toggle/till_soil/bucket_fluid)"
	if cnt != 20:
		return "Expected 20 loaded SFX streams, got %d" % cnt
	return "OK"
