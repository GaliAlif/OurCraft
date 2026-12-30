class_name RecipeRegistry
extends RefCounted

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Skills := preload("res://scripts/player/skill_system.gd")


static func _make_recipe(
	id: String,
	rname: String,
	output_id: int,
	output_count: int,
	requires_forge: bool,
	skill_id: int,
	ingredients: Array,
	min_rarity: int = 0
) -> Dictionary:
	return {
		"id": id,
		"name": rname,
		"output_id": output_id,
		"output_count": output_count,
		"requires_forge": requires_forge,
		"skill_id": skill_id,
		"is_gear": _Items.is_gear(output_id),
		"min_rarity": min_rarity,
		"ingredients": ingredients,
	}


static func get_all_recipes() -> Array[Dictionary]:
	return [
		# --- Hand-craft (29 recipes) ---
		_make_recipe("tali_serat", "Tali Serat", _Items.TALI_SERAT, 1, false, _Skills.SKILL_MENEBANG, [
			{"block_id": _Items.SERAT_ALAM, "count": 2},
		]),
		_make_recipe("tongkat_papan", "Tongkat (Papan) x4", _Items.TONGKAT, 4, false, _Skills.SKILL_MENEBANG, [
			{"group": "plank", "count": 2},
		]),
		_make_recipe("tongkat_bambu", "Tongkat (Bambu) x2", _Items.TONGKAT, 2, false, _Skills.SKILL_MENEBANG, [
			{"block_id": _Blocks.BAMBU, "count": 1},
		]),
		_make_recipe("beliung_kasar", "Beliung Batu Kasar", _Items.BELIUNG_KASAR, 1, false, _Skills.SKILL_MENAMBANG, [
			{"block_id": _Blocks.KERIKIL, "count": 2},
			{"block_id": _Items.TONGKAT, "count": 1},
			{"block_id": _Items.TALI_SERAT, "count": 1},
		]),
		_make_recipe("kapak_kasar", "Kapak Batu Kasar", _Items.KAPAK_KASAR, 1, false, _Skills.SKILL_MENEBANG, [
			{"block_id": _Blocks.KERIKIL, "count": 2},
			{"block_id": _Items.TONGKAT, "count": 1},
			{"block_id": _Items.TALI_SERAT, "count": 1},
		]),
		_make_recipe("papan_kayu", "Papan Kayu x4", _Blocks.PAPAN_KAYU, 4, false, _Skills.SKILL_MENEBANG, [
			{"block_id": _Blocks.KAYU_TROPIS, "count": 1},
		]),
		_make_recipe("papan_kelapa", "Papan Kelapa x4", _Blocks.PAPAN_KELAPA, 4, false, _Skills.SKILL_MENEBANG, [
			{"block_id": _Blocks.KAYU_KELAPA, "count": 1},
		]),
		_make_recipe("papan_akasia", "Papan Akasia x4", _Blocks.PAPAN_AKASIA, 4, false, _Skills.SKILL_MENEBANG, [
			{"block_id": _Blocks.KAYU_AKASIA, "count": 1},
		]),
		_make_recipe("meja_tempa", "Meja Tempa", _Blocks.MEJA_TEMPA, 1, false, _Skills.SKILL_MENEBANG, [
			{"group": "plank", "count": 4},
			{"block_id": _Items.TALI_SERAT, "count": 2},
		]),
		_make_recipe("api_unggun", "Api Unggun", _Blocks.API_UNGGUN, 1, false, _Skills.SKILL_MENEBANG, [
			{"group": "log", "count": 3},
			{"group": "stone", "count": 2},
		]),
		_make_recipe("obor_bambu", "Obor Bambu x4", _Blocks.OBOR_BAMBU, 4, false, _Skills.SKILL_MENAMBANG, [
			{"group": "stick_or_bamboo", "count": 1},
			{"block_id": _Blocks.BATU_BARA, "count": 1},
		]),
		_make_recipe("tabung_air_bambu", "Tabung Air (Bambu)", _Items.TABUNG_AIR, 1, false, _Skills.SKILL_MENEBANG, [
			{"block_id": _Blocks.BAMBU, "count": 2},
			{"block_id": _Items.TALI_SERAT, "count": 1},
		]),
		_make_recipe("tabung_air_papan", "Tabung Air (Papan)", _Items.TABUNG_AIR, 1, false, _Skills.SKILL_MENEBANG, [
			{"group": "plank", "count": 2},
			{"block_id": _Items.TALI_SERAT, "count": 1},
		]),
		_make_recipe("beliung_kayu", "Beliung Kayu", _Items.BELIUNG_KAYU, 1, false, _Skills.SKILL_MENAMBANG, [
			{"group": "plank", "count": 3},
			{"block_id": _Items.TONGKAT, "count": 2},
		]),
		_make_recipe("kapak_kayu", "Kapak Kayu", _Items.KAPAK_KAYU, 1, false, _Skills.SKILL_MENEBANG, [
			{"group": "plank", "count": 3},
			{"block_id": _Items.TONGKAT, "count": 2},
		]),
		_make_recipe("sekop_kayu", "Sekop Kayu", _Items.SEKOP_KAYU, 1, false, _Skills.SKILL_MENAMBANG, [
			{"group": "plank", "count": 1},
			{"block_id": _Items.TONGKAT, "count": 2},
		]),
		_make_recipe("beliung_bambu", "Beliung Bambu", _Items.BELIUNG_BAMBU, 1, false, _Skills.SKILL_MENAMBANG, [
			{"block_id": _Blocks.BAMBU, "count": 3},
			{"block_id": _Items.TONGKAT, "count": 2},
		]),
		_make_recipe("kapak_bambu", "Kapak Bambu", _Items.KAPAK_BAMBU, 1, false, _Skills.SKILL_MENEBANG, [
			{"block_id": _Blocks.BAMBU, "count": 3},
			{"block_id": _Items.TONGKAT, "count": 2},
		]),
		_make_recipe("sekop_bambu", "Sekop Bambu", _Items.SEKOP_BAMBU, 1, false, _Skills.SKILL_MENAMBANG, [
			{"block_id": _Blocks.BAMBU, "count": 1},
			{"block_id": _Items.TONGKAT, "count": 2},
		]),
		_make_recipe("caping", "Caping", _Items.CAPING, 1, false, _Skills.SKILL_MENEBANG, [
			{"block_id": _Blocks.BAMBU, "count": 3},
			{"block_id": _Blocks.PADI_LIAR, "count": 2},
		]),
		_make_recipe("tikar_tidur", "Tikar Tidur", _Blocks.TIKAR_TIDUR, 1, false, _Skills.SKILL_MENEBANG, [
			{"block_id": _Items.TALI_SERAT, "count": 2},
			{"group": "leaves", "count": 3},
		]),
		_make_recipe("tombak_kayu", "Tombak Kayu", _Items.TOMBAK_KAYU, 1, false, _Skills.SKILL_MENEBANG, [
			{"block_id": _Items.TONGKAT, "count": 2},
			{"group": "plank", "count": 1},
		]),
		_make_recipe("perisai_kayu", "Perisai Kayu", _Items.PERISAI_KAYU, 1, false, _Skills.SKILL_MENEBANG, [
			{"group": "plank", "count": 4},
			{"block_id": _Items.TALI_SERAT, "count": 2},
		]),
		_make_recipe("pintu_kayu", "Pintu Kayu", _Blocks.PINTU_KAYU, 1, false, _Skills.SKILL_MENEBANG, [
			{"group": "plank", "count": 4},
			{"block_id": _Items.TALI_SERAT, "count": 1},
		]),
		_make_recipe("tangga_bambu", "Tangga Bambu x3", _Blocks.TANGGA_BAMBU, 3, false, _Skills.SKILL_MENEBANG, [
			{"block_id": _Blocks.BAMBU, "count": 4},
			{"block_id": _Items.TONGKAT, "count": 2},
		]),
		_make_recipe("pagar_kayu", "Pagar Kayu x3", _Blocks.PAGAR_KAYU, 3, false, _Skills.SKILL_MENEBANG, [
			{"group": "plank", "count": 4},
			{"block_id": _Items.TONGKAT, "count": 2},
		]),
		_make_recipe("lempeng_kayu", "Lempeng Kayu x6", _Blocks.LEMPENG_KAYU, 6, false, _Skills.SKILL_MENEBANG, [
			{"group": "plank", "count": 3},
		]),
		_make_recipe("cangkul_kayu", "Cangkul Kayu", _Items.CANGKUL_KAYU, 1, false, _Skills.SKILL_MENEBANG, [
			{"group": "plank", "count": 2},
			{"block_id": _Items.TONGKAT, "count": 2},
		]),
		_make_recipe("bibit_padi_dari_padi", "Bibit Padi x2", _Items.BIBIT_PADI, 2, false, _Skills.SKILL_MENEBANG, [
			{"block_id": _Blocks.PADI_LIAR, "count": 1},
		]),

		# --- Meja Tempa forge recipes (29 recipes) ---
		_make_recipe("tungku", "Tungku", _Blocks.TUNGKU, 1, true, _Skills.SKILL_MENAMBANG, [
			{"group": "stone", "count": 8},
		]),
		_make_recipe("peti_kayu", "Peti Kayu", _Blocks.PETI_KAYU, 1, true, _Skills.SKILL_MENEBANG, [
			{"group": "plank", "count": 6},
			{"block_id": _Items.TALI_SERAT, "count": 2},
		]),
		_make_recipe("batu_candi", "Batu Candi x4", _Blocks.BATU_CANDI, 4, true, _Skills.SKILL_MENAMBANG, [
			{"group": "stone", "count": 4},
		]),
		_make_recipe("dinding_bilik", "Dinding Bilik x4", _Blocks.DINDING_BILIK, 4, true, _Skills.SKILL_MENEBANG, [
			{"block_id": _Blocks.BAMBU, "count": 4},
			{"block_id": _Items.TALI_SERAT, "count": 1},
		]),
		_make_recipe("atap_rumbia", "Atap Rumbia x4", _Blocks.ATAP_RUMBIA, 4, true, _Skills.SKILL_MENEBANG, [
			{"group": "leaves", "count": 3},
			{"block_id": _Items.TALI_SERAT, "count": 1},
		]),
		_make_recipe("beliung_batu", "Beliung Batu", _Items.BELIUNG_BATU, 1, true, _Skills.SKILL_MENAMBANG, [
			{"group": "stone", "count": 3},
			{"block_id": _Items.TONGKAT, "count": 2},
		]),
		_make_recipe("kapak_batu", "Kapak Batu", _Items.KAPAK_BATU, 1, true, _Skills.SKILL_MENEBANG, [
			{"group": "stone", "count": 3},
			{"block_id": _Items.TONGKAT, "count": 2},
		]),
		_make_recipe("sekop_batu", "Sekop Batu", _Items.SEKOP_BATU, 1, true, _Skills.SKILL_MENAMBANG, [
			{"group": "stone", "count": 1},
			{"block_id": _Items.TONGKAT, "count": 2},
		]),
		_make_recipe("beliung_tembaga", "Beliung Tembaga", _Items.BELIUNG_TEMBAGA, 1, true, _Skills.SKILL_MENAMBANG, [
			{"block_id": _Items.BATANGAN_TEMBAGA, "count": 3},
			{"block_id": _Items.TONGKAT, "count": 2},
		]),
		_make_recipe("kapak_tembaga", "Kapak Tembaga", _Items.KAPAK_TEMBAGA, 1, true, _Skills.SKILL_MENEBANG, [
			{"block_id": _Items.BATANGAN_TEMBAGA, "count": 3},
			{"block_id": _Items.TONGKAT, "count": 2},
		]),
		_make_recipe("sekop_tembaga", "Sekop Tembaga", _Items.SEKOP_TEMBAGA, 1, true, _Skills.SKILL_MENAMBANG, [
			{"block_id": _Items.BATANGAN_TEMBAGA, "count": 1},
			{"block_id": _Items.TONGKAT, "count": 2},
		]),
		_make_recipe("beliung_besi", "Beliung Besi", _Items.BELIUNG_BESI, 1, true, _Skills.SKILL_MENAMBANG, [
			{"block_id": _Items.BATANGAN_BESI, "count": 3},
			{"block_id": _Items.TONGKAT, "count": 2},
		]),
		_make_recipe("kapak_besi", "Kapak Besi", _Items.KAPAK_BESI, 1, true, _Skills.SKILL_MENEBANG, [
			{"block_id": _Items.BATANGAN_BESI, "count": 3},
			{"block_id": _Items.TONGKAT, "count": 2},
		]),
		_make_recipe("sekop_besi", "Sekop Besi", _Items.SEKOP_BESI, 1, true, _Skills.SKILL_MENAMBANG, [
			{"block_id": _Items.BATANGAN_BESI, "count": 1},
			{"block_id": _Items.TONGKAT, "count": 2},
		]),
		_make_recipe("beliung_pusaka", "Beliung Pusaka", _Items.BELIUNG_PUSAKA, 1, true, _Skills.SKILL_MENAMBANG, [
			{"block_id": _Items.BATANGAN_BESI, "count": 2},
			{"block_id": _Blocks.BATU_PUSAKA, "count": 2},
			{"block_id": _Items.TONGKAT, "count": 2},
		], _Items.RARITY_LANGKA),
		_make_recipe("kapak_pusaka", "Kapak Pusaka", _Items.KAPAK_PUSAKA, 1, true, _Skills.SKILL_MENEBANG, [
			{"block_id": _Items.BATANGAN_BESI, "count": 2},
			{"block_id": _Blocks.BATU_PUSAKA, "count": 2},
			{"block_id": _Items.TONGKAT, "count": 2},
		], _Items.RARITY_LANGKA),
		_make_recipe("sekop_pusaka", "Sekop Pusaka", _Items.SEKOP_PUSAKA, 1, true, _Skills.SKILL_MENAMBANG, [
			{"block_id": _Items.BATANGAN_BESI, "count": 1},
			{"block_id": _Blocks.BATU_PUSAKA, "count": 2},
			{"block_id": _Items.TONGKAT, "count": 2},
		], _Items.RARITY_LANGKA),
		_make_recipe("baju_tenun", "Baju Tenun", _Items.BAJU_TENUN, 1, true, _Skills.SKILL_MENEBANG, [
			{"group": "fiber", "count": 4},
			{"block_id": _Items.TALI_SERAT, "count": 2},
		]),
		_make_recipe("topi_vulkanik", "Topi Vulkanik", _Items.TOPI_VULKANIK, 1, true, _Skills.SKILL_MENAMBANG, [
			{"block_id": _Items.BATANGAN_BESI, "count": 3},
			{"block_id": _Blocks.BATU_VULKANIK, "count": 2},
		]),
		_make_recipe("zirah_vulkanik", "Zirah Vulkanik", _Items.ZIRAH_VULKANIK, 1, true, _Skills.SKILL_MENAMBANG, [
			{"block_id": _Items.BATANGAN_BESI, "count": 4},
			{"block_id": _Blocks.OBSIDIAN, "count": 2},
		]),
		_make_recipe("tombak_batu", "Tombak Batu", _Items.TOMBAK_BATU, 1, true, _Skills.SKILL_MENAMBANG, [
			{"block_id": _Items.TONGKAT, "count": 2},
			{"group": "stone", "count": 2},
		]),
		_make_recipe("tombak_besi", "Tombak Besi", _Items.TOMBAK_BESI, 1, true, _Skills.SKILL_MENAMBANG, [
			{"block_id": _Items.TONGKAT, "count": 2},
			{"block_id": _Items.BATANGAN_BESI, "count": 2},
		]),
		_make_recipe("keris_pusaka", "Keris Pusaka", _Items.KERIS_PUSAKA, 1, true, _Skills.SKILL_MENAMBANG, [
			{"block_id": _Items.TONGKAT, "count": 1},
			{"block_id": _Items.BATANGAN_BESI, "count": 2},
			{"block_id": _Blocks.BATU_PUSAKA, "count": 2},
			{"block_id": _Items.ESENSI_BARA, "count": 1},
		]),
		_make_recipe("lempeng_batu", "Lempeng Batu x6", _Blocks.LEMPENG_BATU, 6, true, _Skills.SKILL_MENAMBANG, [
			{"group": "stone", "count": 3},
		]),
		_make_recipe("tangga_blok", "Tangga Blok x4", _Blocks.TANGGA_BLOK, 4, true, _Skills.SKILL_MENAMBANG, [
			{"group": "stone", "count": 4},
		]),
		_make_recipe("cangkul_batu", "Cangkul Batu", _Items.CANGKUL_BATU, 1, true, _Skills.SKILL_MENAMBANG, [
			{"group": "stone", "count": 2},
			{"block_id": _Items.TONGKAT, "count": 2},
		]),
		_make_recipe("cangkul_tembaga", "Cangkul Tembaga", _Items.CANGKUL_TEMBAGA, 1, true, _Skills.SKILL_MENAMBANG, [
			{"block_id": _Items.BATANGAN_TEMBAGA, "count": 2},
			{"block_id": _Items.TONGKAT, "count": 2},
		]),
		_make_recipe("cangkul_besi", "Cangkul Besi", _Items.CANGKUL_BESI, 1, true, _Skills.SKILL_MENAMBANG, [
			{"block_id": _Items.BATANGAN_BESI, "count": 2},
			{"block_id": _Items.TONGKAT, "count": 2},
		]),
		_make_recipe("ember_besi", "Ember Besi", _Items.EMBER_BESI, 1, true, _Skills.SKILL_MENAMBANG, [
			{"block_id": _Items.BATANGAN_BESI, "count": 3},
		]),
	]


static func get_recipe(recipe_id: String) -> Dictionary:
	for r in get_all_recipes():
		if str(r.id) == recipe_id:
			return r
	return {}


static func _ingredient_pred(ing: Dictionary) -> Callable:
	if ing.has("group"):
		var g: String = str(ing.group)
		if g == "log":
			return func(bid: int) -> bool: return _Blocks.is_natural_log(bid)
		if g == "stone":
			return func(bid: int) -> bool: return bid == _Blocks.BATU or bid == _Blocks.BATU_VULKANIK
		if g == "plank":
			return func(bid: int) -> bool: return _Blocks.is_natural_plank(bid)
		if g == "leaves":
			return func(bid: int) -> bool: return bid == _Blocks.DAUN_TROPIS or bid == _Blocks.DAUN_KELAPA or bid == _Blocks.DAUN_AKASIA or bid == _Blocks.PADI_LIAR
		if g == "stick_or_bamboo":
			return func(bid: int) -> bool: return bid == _Items.TONGKAT or bid == _Blocks.BAMBU
		if g == "fiber":
			return func(bid: int) -> bool: return bid == _Blocks.PADI_LIAR or bid == _Items.SERAT_ALAM
	var target_bid: int = int(ing.get("block_id", _Blocks.UDARA))
	return func(bid: int) -> bool: return bid == target_bid


static func count_ingredient(inventory: Node, ing: Dictionary) -> int:
	if inventory == null:
		return 0
	if ing.has("group"):
		return inventory.count_matching(_ingredient_pred(ing))
	return inventory.count_item(int(ing.get("block_id", _Blocks.UDARA)))


static func get_ingredient_label(ing: Dictionary) -> String:
	if ing.has("group"):
		var g: String = str(ing.group)
		if g == "log":
			return "Kayu"
		if g == "stone":
			return "Batu"
		if g == "plank":
			return "Papan"
		if g == "leaves":
			return "Daun/Padi"
		if g == "stick_or_bamboo":
			return "Tongkat/Bambu"
		if g == "fiber":
			return "Serat/Padi"
	return _Items.get_item_name(int(ing.get("block_id", _Blocks.UDARA)))


static func get_effective_ingredients(recipe: Dictionary, use_catalyst: bool) -> Array[Dictionary]:
	return _effective_ingredients(recipe, use_catalyst)


static func _effective_ingredients(recipe: Dictionary, use_catalyst: bool) -> Array[Dictionary]:
	var merged: Array[Dictionary] = []
	for raw in recipe.get("ingredients", []):
		merged.append(raw.duplicate())
	if use_catalyst and bool(recipe.get("requires_forge", false)) and bool(recipe.get("is_gear", false)):
		var found: bool = false
		for m in merged:
			if not m.has("group") and int(m.get("block_id", -1)) == _Blocks.BATU_PUSAKA:
				m.count = int(m.count) + 1
				found = true
				break
		if not found:
			merged.append({"block_id": _Blocks.BATU_PUSAKA, "count": 1})
	return merged


static func can_craft(recipe_id: String, inventory: Node, at_forge: bool, use_catalyst: bool = false) -> bool:
	if inventory == null:
		return false
	var recipe: Dictionary = get_recipe(recipe_id)
	if recipe.is_empty():
		return false
	if bool(recipe.requires_forge) and not at_forge:
		return false
	if bool(inventory.creative_mode):
		return true
	var reqs: Array[Dictionary] = _effective_ingredients(recipe, use_catalyst)
	for ing in reqs:
		if count_ingredient(inventory, ing) < int(ing.count):
			return false
	return true


static func roll_rarity(recipe: Dictionary, skill_level: int, use_catalyst: bool, rng: RandomNumberGenerator) -> int:
	if not bool(recipe.get("is_gear", false)):
		return _Items.RARITY_BIASA
	var lv: int = clampi(skill_level, 1, _Skills.MAX_LEVEL)
	var min_r: int = int(recipe.get("min_rarity", _Items.RARITY_BIASA))
	var use_cat: bool = use_catalyst and bool(recipe.get("requires_forge", false))

	var pusaka_p: float = 0.06 + 0.015 * float(lv - 1) + (0.28 if use_cat else 0.0)
	if min_r >= _Items.RARITY_LANGKA:
		pusaka_p += 0.25
	var langka_p: float = 0.24 + 0.025 * float(lv - 1) + (0.35 if use_cat else 0.0)

	var roll: float = rng.randf()
	var res: int = _Items.RARITY_BIASA
	if roll < pusaka_p:
		res = _Items.RARITY_PUSAKA
	elif roll < pusaka_p + langka_p:
		res = _Items.RARITY_LANGKA
	return maxi(res, min_r)


static func roll_passive(output_id: int, rarity: int, rng: RandomNumberGenerator) -> int:
	if rarity <= _Items.RARITY_BIASA or not _Items.is_gear(output_id):
		return _Items.PASSIVE_NONE
	var eq_slot: String = _Items.get_equip_slot(output_id)
	if eq_slot == "pickaxe":
		return _Items.PASSIVE_BELIUNG_BARA if (rarity == _Items.RARITY_PUSAKA or rng.randf() < 0.6) else _Items.PASSIVE_RINGAN_TANGAN
	if eq_slot == "axe":
		return _Items.PASSIVE_KAPAK_RIMBA if (rarity == _Items.RARITY_PUSAKA or rng.randf() < 0.6) else _Items.PASSIVE_RINGAN_TANGAN
	if eq_slot == "shovel":
		return _Items.PASSIVE_RINGAN_TANGAN
	if eq_slot == "head" or eq_slot == "body":
		return _Items.PASSIVE_SENTOSA
	return _Items.PASSIVE_NONE


static func craft(
	recipe_id: String,
	inventory: Node,
	skill_system: Node,
	at_forge: bool,
	use_catalyst: bool = false,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	var recipe: Dictionary = get_recipe(recipe_id)
	if recipe.is_empty():
		return {"ok": false, "item_id": 0, "count": 0, "rarity": 0, "passive_id": 0, "message": "Resep tidak dikenal."}
	if inventory == null:
		return {"ok": false, "item_id": 0, "count": 0, "rarity": 0, "passive_id": 0, "message": "Tas tidak tersedia."}
	if bool(recipe.requires_forge) and not at_forge:
		return {"ok": false, "item_id": 0, "count": 0, "rarity": 0, "passive_id": 0, "message": "Butuh Meja Tempa!"}

	var out_id: int = int(recipe.output_id)
	var out_cnt: int = int(recipe.output_count)
	var is_creative: bool = bool(inventory.creative_mode)
	var reqs: Array[Dictionary] = _effective_ingredients(recipe, use_catalyst)

	if not is_creative:
		for ing in reqs:
			if count_ingredient(inventory, ing) < int(ing.count):
				return {"ok": false, "item_id": 0, "count": 0, "rarity": 0, "passive_id": 0, "message": "Bahan belum cukup."}

	# Atomic space check BEFORE consuming any ingredient.
	var has_space: bool = inventory.has_space_for_item(out_id, out_cnt)
	if not has_space and not is_creative:
		for ing in reqs:
			if inventory.will_consume_free_a_slot(_ingredient_pred(ing), int(ing.count)):
				has_space = true
				break
	if not has_space:
		inventory.inventory_full.emit(out_id, out_cnt)
		return {"ok": false, "item_id": 0, "count": 0, "rarity": 0, "passive_id": 0, "message": "Tas penuh!"}

	if not is_creative:
		for ing in reqs:
			inventory.consume_matching(_ingredient_pred(ing), int(ing.count))

	var local_rng: RandomNumberGenerator = rng
	if local_rng == null:
		local_rng = RandomNumberGenerator.new()
		local_rng.randomize()

	var skill_lv: int = 1
	if skill_system != null and skill_system.has_method("get_level"):
		skill_lv = int(skill_system.get_level(int(recipe.skill_id)))

	var rarity: int = roll_rarity(recipe, skill_lv, use_catalyst, local_rng)
	var passive_id: int = roll_passive(out_id, rarity, local_rng)
	inventory.add_item(out_id, out_cnt, rarity, passive_id)

	var msg: String = "Dibuat: %s" % _Items.get_display_name(out_id, rarity)
	if out_cnt > 1:
		msg = "Dibuat: %s x%d" % [_Items.get_item_name(out_id), out_cnt]
	elif passive_id != _Items.PASSIVE_NONE:
		msg += " [%s]" % _Items.get_passive_name(passive_id)

	return {
		"ok": true,
		"item_id": out_id,
		"count": out_cnt,
		"rarity": rarity,
		"passive_id": passive_id,
		"message": msg,
	}
