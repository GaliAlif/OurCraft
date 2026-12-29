extends RefCounted

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Skills := preload("res://scripts/player/skill_system.gd")
const _Inventory := preload("res://scripts/player/inventory.gd")
const _Recipes := preload("res://scripts/core/recipe_registry.gd")


func test_hand_vs_forge_gating() -> String:
	var all_recs: Array[Dictionary] = _Recipes.get_all_recipes()
	var hand_cnt: int = 0
	var forge_cnt: int = 0
	for r in all_recs:
		if bool(r.requires_forge):
			forge_cnt += 1
		else:
			hand_cnt += 1
	if hand_cnt != 20 or forge_cnt != 20:
		return "Expected 20 hand + 20 forge recipes (40 total), got %d hand + %d forge" % [hand_cnt, forge_cnt]

	var inv = _Inventory.new()
	var sk = _Skills.new()
	inv.add_item(_Blocks.KAYU_TROPIS, 1)
	inv.add_item(_Blocks.PAPAN_KELAPA, 6)
	inv.add_item(_Blocks.KERIKIL, 2)
	inv.add_item(_Blocks.BAMBU, 1)
	inv.add_item(_Blocks.BATU_BARA, 1)
	inv.add_item(_Items.SERAT_ALAM, 10)
	inv.add_item(_Items.BATANGAN_BESI, 4)

	# Hand recipes succeed with at_forge = false
	var r_papan: Dictionary = _Recipes.craft("papan_kayu", inv, sk, false, false)
	if not bool(r_papan.ok) or inv.count_item(_Blocks.PAPAN_KAYU) != 4:
		inv.free(); sk.free()
		return "Expected papan_kayu craft to add 4 planks, got %s" % str(r_papan)

	var r_tali1: Dictionary = _Recipes.craft("tali_serat", inv, sk, false, false)
	var r_tali2: Dictionary = _Recipes.craft("tali_serat", inv, sk, false, false)
	var r_tali3: Dictionary = _Recipes.craft("tali_serat", inv, sk, false, false)
	if not (bool(r_tali1.ok) and bool(r_tali2.ok) and bool(r_tali3.ok)) or inv.count_item(_Items.TALI_SERAT) != 3:
		inv.free(); sk.free()
		return "Expected 3 tali_serat crafted from SERAT_ALAM"

	var r_tongkat: Dictionary = _Recipes.craft("tongkat_papan", inv, sk, false, false)
	if not bool(r_tongkat.ok) or inv.count_item(_Items.TONGKAT) != 4:
		inv.free(); sk.free()
		return "Expected tongkat_papan using plank group to add 4 TONGKAT, got %s" % str(r_tongkat)

	var r_kasar: Dictionary = _Recipes.craft("beliung_kasar", inv, sk, false, false)
	if not bool(r_kasar.ok) or inv.count_item(_Items.BELIUNG_KASAR) != 1:
		inv.free(); sk.free()
		return "Expected beliung_kasar hand-craftable from KERIKIL + TONGKAT + TALI_SERAT, got %s" % str(r_kasar)

	var r_meja: Dictionary = _Recipes.craft("meja_tempa", inv, sk, false, false)
	if not bool(r_meja.ok) or inv.count_item(_Blocks.MEJA_TEMPA) != 1:
		inv.free(); sk.free()
		return "Expected meja_tempa craft from 4 Plank + 2 Tali Serat (no stone), got %s" % str(r_meja)

	var r_obor: Dictionary = _Recipes.craft("obor_bambu", inv, sk, false, false)
	if not bool(r_obor.ok) or inv.count_item(_Blocks.OBOR_BAMBU) != 4:
		inv.free(); sk.free()
		return "Expected obor_bambu craft using stick_or_bamboo group, got %s" % str(r_obor)

	# Forge recipe must fail when at_forge = false
	var r_fail: Dictionary = _Recipes.craft("beliung_besi", inv, sk, false, false)
	if bool(r_fail.ok):
		inv.free(); sk.free()
		return "Forge-only recipe beliung_besi must fail when at_forge == false"
	if inv.count_item(_Items.BATANGAN_BESI) != 4:
		inv.free(); sk.free()
		return "Failed forge craft must not consume iron ingots"

	# Forge recipe succeeds when at_forge = true using BATANGAN_BESI + TONGKAT
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var r_ok: Dictionary = _Recipes.craft("beliung_besi", inv, sk, true, false, rng)
	if not bool(r_ok.ok) or inv.count_item(_Items.BELIUNG_BESI) != 1:
		inv.free(); sk.free()
		return "Expected beliung_besi craft to succeed at forge, got %s" % str(r_ok)
	if inv.count_item(_Items.BATANGAN_BESI) != 1 or inv.count_item(_Items.TONGKAT) != 1:
		inv.free(); sk.free()
		return "Expected exact ingot/stick consumption (left iron=%d stick=%d)" % [inv.count_item(_Items.BATANGAN_BESI), inv.count_item(_Items.TONGKAT)]

	# Verify fiber group works for baju_tenun at forge (4 remaining SERAT_ALAM + 2 TALI_SERAT)
	inv.add_item(_Items.TALI_SERAT, 2)
	var r_baju: Dictionary = _Recipes.craft("baju_tenun", inv, sk, true, false, rng)
	if not bool(r_baju.ok) or inv.count_item(_Items.BAJU_TENUN) != 1 or inv.count_item(_Items.SERAT_ALAM) != 0:
		inv.free(); sk.free()
		return "Expected baju_tenun craftable with SERAT_ALAM via fiber group, got %s" % str(r_baju)

	# Verify leaves group works for atap_rumbia and stone group for tungku at forge
	inv.add_item(_Blocks.DAUN_AKASIA, 3)
	inv.add_item(_Items.TALI_SERAT, 1)
	var r_atap: Dictionary = _Recipes.craft("atap_rumbia", inv, sk, true, false, rng)
	if not bool(r_atap.ok) or inv.count_item(_Blocks.ATAP_RUMBIA) != 4:
		inv.free(); sk.free()
		return "Expected atap_rumbia craftable via leaves group, got %s" % str(r_atap)
	inv.add_item(_Blocks.BATU_VULKANIK, 8)
	var r_tungku: Dictionary = _Recipes.craft("tungku", inv, sk, true, false, rng)
	if not bool(r_tungku.ok) or inv.count_item(_Blocks.TUNGKU) != 1:
		inv.free(); sk.free()
		return "Expected tungku craftable from BATU_VULKANIK, got %s" % str(r_tungku)

	inv.free()
	sk.free()
	return "OK"


func test_full_bag_craft_never_consumes_materials() -> String:
	var inv = _Inventory.new()
	var sk = _Skills.new()
	inv.add_item(_Blocks.KAYU_TROPIS, 5)
	for i in range(1, _Inventory.TOTAL_SLOTS):
		inv.add_item(_Blocks.BATU, _Inventory.MAX_STACK)

	# Consuming 1 of 5 logs leaves slot 0 occupied -> no room for PAPAN_KAYU!
	var res_fail: Dictionary = _Recipes.craft("papan_kayu", inv, sk, false, false)
	if bool(res_fail.ok):
		return "Expected full-bag craft to fail when no slot is freed"
	if inv.count_item(_Blocks.KAYU_TROPIS) != 5:
		return "Full-bag craft failure must NOT consume logs! Count=%d" % inv.count_item(_Blocks.KAYU_TROPIS)

	# Now reduce slot 0 to exactly 1 log -> consuming it frees slot 0 -> craft succeeds!
	inv.consume_slot(0, 4)
	var res_ok: Dictionary = _Recipes.craft("papan_kayu", inv, sk, false, false)
	if not bool(res_ok.ok) or inv.count_item(_Blocks.PAPAN_KAYU) != 4:
		return "Expected craft to succeed when consumed stack frees a slot, got %s" % str(res_ok)

	inv.free()
	sk.free()
	return "OK"


func test_pusaka_catalyst_and_skill_boost_rarity() -> String:
	var rec_besi: Dictionary = _Recipes.get_recipe("beliung_besi")
	var rec_pusaka: Dictionary = _Recipes.get_recipe("beliung_pusaka")
	var rng_base := RandomNumberGenerator.new()
	rng_base.seed = 9001
	var rng_boost := RandomNumberGenerator.new()
	rng_boost.seed = 9001

	var rare_base: int = 0
	var rare_boost: int = 0
	for _i in range(200):
		if _Recipes.roll_rarity(rec_besi, 1, false, rng_base) >= _Items.RARITY_LANGKA:
			rare_base += 1
		if _Recipes.roll_rarity(rec_besi, 10, true, rng_boost) >= _Items.RARITY_LANGKA:
			rare_boost += 1
	if rare_boost <= rare_base + 40:
		return "Expected catalyst + Lv10 skill to boost rare rate strongly (base=%d, boost=%d)" % [rare_base, rare_boost]

	# beliung_pusaka must NEVER roll RARITY_BIASA
	var rng_p := RandomNumberGenerator.new()
	rng_p.seed = 777
	for _j in range(50):
		var r: int = _Recipes.roll_rarity(rec_pusaka, 1, false, rng_p)
		if r < _Items.RARITY_LANGKA:
			return "beliung_pusaka must never roll RARITY_BIASA"

	# Crafting with catalyst consumes 1 BATU_PUSAKA
	var inv = _Inventory.new()
	var sk = _Skills.new()
	inv.add_item(_Items.BATANGAN_BESI, 3)
	inv.add_item(_Items.TONGKAT, 2)
	inv.add_item(_Blocks.BATU_PUSAKA, 2)
	var cr: Dictionary = _Recipes.craft("beliung_besi", inv, sk, true, true, rng_p)
	if not bool(cr.ok) or inv.count_item(_Blocks.BATU_PUSAKA) != 1:
		return "Catalyst craft must consume 1 BATU_PUSAKA, got %s" % str(cr)

	inv.free()
	sk.free()
	return "OK"


func test_shovel_passive_and_ingredient_labels() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	if _Recipes.roll_passive(_Items.SEKOP_BESI, _Items.RARITY_BIASA, rng) != _Items.PASSIVE_NONE:
		return "Biasa shovel must have PASSIVE_NONE"
	if _Recipes.roll_passive(_Items.SEKOP_BESI, _Items.RARITY_LANGKA, rng) != _Items.PASSIVE_RINGAN_TANGAN:
		return "Langka shovel must roll PASSIVE_RINGAN_TANGAN"
	if _Recipes.roll_passive(_Items.SEKOP_PUSAKA, _Items.RARITY_PUSAKA, rng) != _Items.PASSIVE_RINGAN_TANGAN:
		return "Pusaka shovel must roll PASSIVE_RINGAN_TANGAN"

	var checks := [
		[{"block_id": _Items.BATANGAN_BESI, "count": 1}, "Batangan Besi"],
		[{"block_id": _Items.TONGKAT, "count": 1}, "Tongkat"],
		[{"group": "plank", "count": 1}, "Papan"],
		[{"group": "leaves", "count": 1}, "Daun/Padi"],
		[{"group": "stick_or_bamboo", "count": 1}, "Tongkat/Bambu"],
		[{"group": "fiber", "count": 1}, "Serat/Padi"],
	]
	for pair in checks:
		var got: String = _Recipes.get_ingredient_label(pair[0])
		if got != pair[1]:
			return "Expected label '%s' for %s, got '%s'" % [pair[1], str(pair[0]), got]
	return "OK"


func test_creative_mode_craft_free() -> String:
	var inv = _Inventory.new()
	var sk = _Skills.new()
	inv.set_creative_mode(true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 123
	var res: Dictionary = _Recipes.craft("beliung_besi", inv, sk, true, false, rng)
	if not bool(res.ok) or inv.count_item(_Items.BELIUNG_BESI) != 1:
		return "Creative mode craft should succeed with empty inventory"
	inv.free()
	sk.free()
	return "OK"
