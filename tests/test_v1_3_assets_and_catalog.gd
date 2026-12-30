extends Node

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Assets := preload("res://scripts/core/item_asset_registry.gd")
const _Recipes := preload("res://scripts/core/recipe_registry.gd")
const _Stations := preload("res://scripts/world/station_store.gd")
const _Audio := preload("res://scripts/core/audio_manager.gd")
const _Inventory := preload("res://scripts/player/inventory.gd")
const _Skills := preload("res://scripts/player/skill_system.gd")


func test_v13_blocks_and_atlas_tiles() -> String:
	if _Blocks.TIKAR_TIDUR != 45:
		return "Expected TIKAR_TIDUR == 45, got %d" % _Blocks.TIKAR_TIDUR
	if _Blocks.BLOK_TULANG != 46:
		return "Expected BLOK_TULANG == 46, got %d" % _Blocks.BLOK_TULANG
	if _Blocks.MAX_BLOCK_ID < 46:
		return "Expected MAX_BLOCK_ID >= 46, got %d" % _Blocks.MAX_BLOCK_ID
	if not _Blocks.is_placeable(_Blocks.TIKAR_TIDUR):
		return "TIKAR_TIDUR must be placeable"
	if not _Blocks.is_placeable(_Blocks.BLOK_TULANG):
		return "BLOK_TULANG must be placeable"
	if _Blocks.get_name_id(_Blocks.TIKAR_TIDUR) == "Tidak Dikenal":
		return "TIKAR_TIDUR missing Indonesian name"
	if _Blocks.get_name_id(_Blocks.BLOK_TULANG) == "Tidak Dikenal":
		return "BLOK_TULANG missing Indonesian name"
	if not is_equal_approx(_Blocks.get_hardness(_Blocks.TIKAR_TIDUR), 0.22):
		return "Expected TIKAR_TIDUR hardness 0.22, got %.2f" % _Blocks.get_hardness(_Blocks.TIKAR_TIDUR)
	if _Blocks.get_preferred_tool_kind(_Blocks.TIKAR_TIDUR) != _Blocks.TOOL_AXE:
		return "TIKAR_TIDUR must prefer TOOL_AXE"
	if not is_equal_approx(_Blocks.get_hardness(_Blocks.BLOK_TULANG), 0.55):
		return "Expected BLOK_TULANG hardness 0.55, got %.2f" % _Blocks.get_hardness(_Blocks.BLOK_TULANG)
	if _Blocks.get_preferred_tool_kind(_Blocks.BLOK_TULANG) != _Blocks.TOOL_PICKAXE:
		return "BLOK_TULANG must prefer TOOL_PICKAXE"
	if _Blocks.get_face_tile(_Blocks.TIKAR_TIDUR, Vector3i.UP) != 55:
		return "Expected TIKAR_TIDUR UP tile 55, got %d" % _Blocks.get_face_tile(_Blocks.TIKAR_TIDUR, Vector3i.UP)
	if _Blocks.get_face_tile(_Blocks.TIKAR_TIDUR, Vector3i.DOWN) != 10:
		return "Expected TIKAR_TIDUR DOWN tile 10, got %d" % _Blocks.get_face_tile(_Blocks.TIKAR_TIDUR, Vector3i.DOWN)
	if _Blocks.get_face_tile(_Blocks.TIKAR_TIDUR, Vector3i.RIGHT) != 56:
		return "Expected TIKAR_TIDUR RIGHT tile 56, got %d" % _Blocks.get_face_tile(_Blocks.TIKAR_TIDUR, Vector3i.RIGHT)
	if _Blocks.get_face_tile(_Blocks.BLOK_TULANG, Vector3i.UP) != 57:
		return "Expected BLOK_TULANG UP tile 57, got %d" % _Blocks.get_face_tile(_Blocks.BLOK_TULANG, Vector3i.UP)
	var placeable: Array[int] = _Blocks.all_placeable_blocks()
	if not placeable.has(_Blocks.TIKAR_TIDUR) or not placeable.has(_Blocks.BLOK_TULANG):
		return "TIKAR_TIDUR and BLOK_TULANG must be in all_placeable_blocks()"
	return "OK"


func test_v13_weapons_shield_and_meat_catalog() -> String:
	if _Items.TOMBAK_KAYU != 150 or _Items.TOMBAK_BATU != 151 or _Items.TOMBAK_BESI != 152 or _Items.KERIS_PUSAKA != 153 or _Items.PERISAI_KAYU != 154:
		return "Unexpected weapon/shield IDs"
	if _Items.DAGING_MENTAH != 208 or _Items.DAGING_PANGGANG != 209 or _Items.KULIT_HEWAN != 210 or _Items.BULU_UNGGAS != 211 or _Items.ESENSI_BARA != 212:
		return "Unexpected meat/mob drop IDs"

	for wid in [_Items.TOMBAK_KAYU, _Items.TOMBAK_BATU, _Items.TOMBAK_BESI, _Items.KERIS_PUSAKA]:
		if not _Items.is_weapon(wid):
			return "Expected %d to be weapon" % wid
		if _Items.is_shield(wid):
			return "Weapon %d must not be shield" % wid
		if _Items.is_gear(wid):
			return "Weapon %d must not be equip-slot gear" % wid
		if _Items.get_max_stack(wid) != 1:
			return "Weapon %d must have max stack 1" % wid

	if not _Items.is_shield(_Items.PERISAI_KAYU) or _Items.is_weapon(_Items.PERISAI_KAYU):
		return "PERISAI_KAYU must be shield and not weapon"
	if _Items.is_gear(_Items.PERISAI_KAYU) or _Items.get_max_stack(_Items.PERISAI_KAYU) != 1:
		return "PERISAI_KAYU must have max stack 1 and not be equip-slot gear"

	var dmg_checks := {
		_Items.TOMBAK_KAYU: 9.0,
		_Items.TOMBAK_BATU: 13.0,
		_Items.TOMBAK_BESI: 19.0,
		_Items.KERIS_PUSAKA: 26.0,
		_Items.KAPAK_KASAR: 6.0,
		_Items.KAPAK_KAYU: 7.0,
		_Items.KAPAK_BAMBU: 7.5,
		_Items.KAPAK_BATU: 9.0,
		_Items.KAPAK_TEMBAGA: 11.0,
		_Items.KAPAK_BESI: 13.0,
		_Items.KAPAK_PUSAKA: 15.0,
		_Items.PERISAI_KAYU: 4.0,
		_Blocks.BATU: 4.0,
		0: 4.0,
	}
	for k in dmg_checks.keys():
		var got: float = _Items.get_weapon_damage(int(k))
		var want: float = float(dmg_checks[k])
		if not is_equal_approx(got, want):
			return "Expected weapon damage %.1f for %d, got %.1f" % [want, int(k), got]

	if not _Items.is_edible_item(_Items.DAGING_MENTAH) or not _Items.is_edible_item(_Items.DAGING_PANGGANG):
		return "DAGING_MENTAH and DAGING_PANGGANG must be edible items"
	if _Items.is_edible_item(_Items.KULIT_HEWAN):
		return "KULIT_HEWAN must not be edible"
	if not is_equal_approx(_Items.get_item_hunger(_Items.DAGING_PANGGANG), 48.0):
		return "Expected DAGING_PANGGANG hunger 48.0"
	if not is_equal_approx(_Items.get_item_hunger(_Items.DAGING_MENTAH), 14.0):
		return "Expected DAGING_MENTAH hunger 14.0"
	if not is_equal_approx(_Items.get_item_thirst(_Items.DAGING_PANGGANG), 4.0):
		return "Expected DAGING_PANGGANG thirst 4.0"
	if not is_equal_approx(_Items.get_item_thirst(_Items.DAGING_MENTAH), 0.0):
		return "Expected DAGING_MENTAH thirst 0.0"

	for iid in [150, 151, 152, 153, 154, 208, 209, 210, 211, 212]:
		if not _Items.is_valid_item_id(iid):
			return "Expected item ID %d to be valid" % iid
		if _Items.get_item_name(iid) == "Tidak Dikenal":
			return "Missing name for item ID %d" % iid
		if not _Assets.is_sprite_item(iid):
			return "Expected item ID %d to be sprite item" % iid
		if _Assets.get_item_icon(iid) == null:
			return "Expected non-null icon for item ID %d" % iid
	return "OK"


func test_v13_smelting_and_recipes() -> String:
	var sm: Dictionary = _Stations.get_smelt_recipe(_Items.DAGING_MENTAH)
	if sm.is_empty() or int(sm.get("out_id", 0)) != _Items.DAGING_PANGGANG or int(sm.get("out_qty", 0)) != 1 or not is_equal_approx(float(sm.get("time", 0.0)), 4.0):
		return "Unexpected DAGING_MENTAH smelt recipe: %s" % str(sm)

	var expected_recipes := {
		"tikar_tidur": {"out": _Blocks.TIKAR_TIDUR, "forge": false},
		"tombak_kayu": {"out": _Items.TOMBAK_KAYU, "forge": false},
		"perisai_kayu": {"out": _Items.PERISAI_KAYU, "forge": false},
		"tombak_batu": {"out": _Items.TOMBAK_BATU, "forge": true},
		"tombak_besi": {"out": _Items.TOMBAK_BESI, "forge": true},
		"keris_pusaka": {"out": _Items.KERIS_PUSAKA, "forge": true},
	}
	for rid in expected_recipes.keys():
		var rec: Dictionary = _Recipes.get_recipe(rid)
		if rec.is_empty():
			return "Missing recipe: %s" % rid
		if int(rec.output_id) != int(expected_recipes[rid].out):
			return "Recipe %s unexpected output_id %d" % [rid, int(rec.output_id)]
		if bool(rec.requires_forge) != bool(expected_recipes[rid].forge):
			return "Recipe %s unexpected requires_forge %s" % [rid, str(rec.requires_forge)]

	# Verify hand-craft + forge craft execution
	var inv = _Inventory.new()
	var sk = _Skills.new()
	inv.add_item(_Items.TALI_SERAT, 4)
	inv.add_item(_Blocks.DAUN_TROPIS, 3)
	inv.add_item(_Items.TONGKAT, 7)
	inv.add_item(_Blocks.PAPAN_KAYU, 5)
	inv.add_item(_Blocks.BATU, 2)
	inv.add_item(_Items.BATANGAN_BESI, 4)
	inv.add_item(_Blocks.BATU_PUSAKA, 2)
	inv.add_item(_Items.ESENSI_BARA, 1)

	var r1: Dictionary = _Recipes.craft("tikar_tidur", inv, sk, false, false)
	var r2: Dictionary = _Recipes.craft("tombak_kayu", inv, sk, false, false)
	var r3: Dictionary = _Recipes.craft("perisai_kayu", inv, sk, false, false)
	var r4_fail: Dictionary = _Recipes.craft("keris_pusaka", inv, sk, false, false)
	var r4: Dictionary = _Recipes.craft("tombak_batu", inv, sk, true, false)
	var r5: Dictionary = _Recipes.craft("tombak_besi", inv, sk, true, false)
	var r6: Dictionary = _Recipes.craft("keris_pusaka", inv, sk, true, false)
	inv.free()
	sk.free()

	if not (bool(r1.ok) and bool(r2.ok) and bool(r3.ok)):
		return "Hand-craft v1.3 recipes failed: %s / %s / %s" % [str(r1), str(r2), str(r3)]
	if bool(r4_fail.ok):
		return "keris_pusaka must require forge"
	if not (bool(r4.ok) and bool(r5.ok) and bool(r6.ok)):
		return "Forge v1.3 recipes failed: %s / %s / %s" % [str(r4), str(r5), str(r6)]
	return "OK"


func test_v13_combat_sfx_loaded() -> String:
	var am = _Audio.new()
	add_child(am)
	var ok_streams: bool = (
		am.has_stream("hit_mob")
		and am.has_stream("player_hurt")
		and am.has_stream("shield_block")
		and am.has_stream("mob_death")
	)
	var cnt: int = am.get_loaded_sfx_count()
	am.play_hit_mob()
	am.play_player_hurt()
	am.play_shield_block()
	am.play_mob_death()
	am.queue_free()
	if not ok_streams:
		return "Missing one or more v1.3 combat SFX streams"
	if cnt < 17:
		return "Expected >= 17 loaded SFX streams, got %d" % cnt
	return "OK"
