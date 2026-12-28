extends RefCounted

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Skills := preload("res://scripts/player/skill_system.gd")
const _Inventory := preload("res://scripts/player/inventory.gd")
const _Recipes := preload("res://scripts/core/recipe_registry.gd")


func test_hand_vs_forge_gating() -> String:
	var inv = _Inventory.new()
	var sk = _Skills.new()
	inv.add_item(_Blocks.KAYU_TROPIS, 2)
	inv.add_item(_Blocks.PAPAN_KAYU, 6)
	inv.add_item(_Blocks.BATU, 6)
	inv.add_item(_Blocks.BIJIH_BESI, 4)
	inv.add_item(_Blocks.BATU_BARA, 3)

	# Hand recipes succeed with at_forge = false
	var r1: Dictionary = _Recipes.craft("papan_kayu", inv, sk, false, false)
	if not bool(r1.ok) or inv.count_item(_Blocks.PAPAN_KAYU) != 10:
		return "Expected papan_kayu craft to add 4 planks, got %s" % str(r1)
	var r2: Dictionary = _Recipes.craft("meja_tempa", inv, sk, false, false)
	if not bool(r2.ok) or inv.count_item(_Blocks.MEJA_TEMPA) != 1:
		return "Expected meja_tempa craft to succeed by hand, got %s" % str(r2)

	# Forge recipe must fail when at_forge = false
	var r_fail: Dictionary = _Recipes.craft("beliung_besi", inv, sk, false, false)
	if bool(r_fail.ok):
		return "Forge-only recipe beliung_besi must fail when at_forge == false"
	if inv.count_item(_Blocks.BIJIH_BESI) != 4:
		return "Failed forge craft must not consume iron"

	# Forge recipe succeeds when at_forge = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var r_ok: Dictionary = _Recipes.craft("beliung_besi", inv, sk, true, false, rng)
	if not bool(r_ok.ok) or inv.count_item(_Items.BELIUNG_BESI) != 1:
		return "Expected beliung_besi craft to succeed at forge, got %s" % str(r_ok)
	if inv.count_item(_Blocks.BIJIH_BESI) != 1 or inv.count_item(_Blocks.BATU_BARA) != 1:
		return "Expected exact iron/coal consumption"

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
	inv.add_item(_Blocks.PAPAN_KAYU, 2)
	inv.add_item(_Blocks.BIJIH_BESI, 3)
	inv.add_item(_Blocks.BATU_BARA, 2)
	inv.add_item(_Blocks.BATU_PUSAKA, 2)
	var cr: Dictionary = _Recipes.craft("beliung_besi", inv, sk, true, true, rng_p)
	if not bool(cr.ok) or inv.count_item(_Blocks.BATU_PUSAKA) != 1:
		return "Catalyst craft must consume 1 BATU_PUSAKA, got %s" % str(cr)

	inv.free()
	sk.free()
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
