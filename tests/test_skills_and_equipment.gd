extends RefCounted

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Skills := preload("res://scripts/player/skill_system.gd")
const _Inventory := preload("res://scripts/player/inventory.gd")


func test_skill_xp_levelup_and_bonuses() -> String:
	var sk = _Skills.new()
	var leveled := {"hit": false, "lvl": 0}
	sk.skill_leveled_up.connect(func(_sid: int, new_lvl: int) -> void:
		leveled.hit = true
		leveled.lvl = new_lvl
	)
	if sk.get_level(_Skills.SKILL_MENAMBANG) != 1:
		return "Expected initial level 1"
	var did_up: bool = sk.add_xp(_Skills.SKILL_MENAMBANG, 40)
	if not did_up or not leveled.hit or sk.get_level(_Skills.SKILL_MENAMBANG) != 2:
		return "Expected level up to 2 at 40 XP"

	# Push to level 4 (Lv2->3 = 100, Lv3->4 = 160 -> +260 XP)
	sk.add_xp(_Skills.SKILL_MENAMBANG, 260)
	if sk.get_level(_Skills.SKILL_MENAMBANG) != 4:
		return "Expected level 4, got %d" % sk.get_level(_Skills.SKILL_MENAMBANG)
	if not is_equal_approx(sk.get_speed_mult(_Skills.SKILL_MENAMBANG), 1.15):
		return "Expected Lv4 speed mult 1.15"
	if not is_equal_approx(sk.get_stamina_mult(_Skills.SKILL_MENAMBANG), 0.91):
		return "Expected Lv4 stamina mult 0.91"
	if not is_equal_approx(sk.get_bonus_drop_chance(_Skills.SKILL_MENAMBANG), 0.10):
		return "Expected Lv4 bonus drop chance 0.10"

	# Cap at MAX_LEVEL (10)
	sk.add_xp(_Skills.SKILL_MENAMBANG, 999999)
	if sk.get_level(_Skills.SKILL_MENAMBANG) != _Skills.MAX_LEVEL:
		return "Expected level capped at 10"

	# Bertarung stub must ignore XP
	sk.add_xp(_Skills.SKILL_BERTARUNG, 500)
	if sk.get_level(_Skills.SKILL_BERTARUNG) != 1 or sk.get_xp(_Skills.SKILL_BERTARUNG) != 0:
		return "Bertarung stub must remain Lv 1 / 0 XP"
	sk.free()
	return "OK"


func test_gear_max_stack_one_and_rarity_preserved() -> String:
	var inv = _Inventory.new()
	inv.add_item(_Items.BELIUNG_BESI, 1, _Items.RARITY_BIASA, _Items.PASSIVE_NONE)
	inv.add_item(_Items.BELIUNG_BESI, 1, _Items.RARITY_PUSAKA, _Items.PASSIVE_BELIUNG_BARA)
	var s0: Dictionary = inv.get_slot(0)
	var s1: Dictionary = inv.get_slot(1)
	if int(s0.block_id) != _Items.BELIUNG_BESI or int(s0.count) != 1 or int(s0.rarity) != _Items.RARITY_BIASA:
		return "Slot 0 mismatch: %s" % str(s0)
	if int(s1.block_id) != _Items.BELIUNG_BESI or int(s1.count) != 1 or int(s1.rarity) != _Items.RARITY_PUSAKA or int(s1.passive_id) != _Items.PASSIVE_BELIUNG_BARA:
		return "Slot 1 mismatch: %s" % str(s1)
	inv.free()
	return "OK"


func test_equip_swap_on_full_bag_never_loses_gear() -> String:
	var inv = _Inventory.new()
	inv.add_item(_Items.BELIUNG_BATU, 1, _Items.RARITY_BIASA, _Items.PASSIVE_NONE)
	inv.add_item(_Items.BELIUNG_BESI, 1, _Items.RARITY_LANGKA, _Items.PASSIVE_RINGAN_TANGAN)
	for i in range(2, _Inventory.TOTAL_SLOTS):
		inv.add_item(_Blocks.BATU, _Inventory.MAX_STACK)

	# Equip slot 0 (frees slot 0), refill slot 0 so bag is 100% full again
	if not inv.equip_from_slot(0):
		return "Failed to equip slot 0"
	inv.add_item(_Blocks.TANAH, _Inventory.MAX_STACK)

	# Now all 32 bag slots are occupied; swapping slot 1 must put BELIUNG_BATU into slot 1
	if not inv.equip_from_slot(1):
		return "Equip swap on full bag must succeed"
	var eq: Dictionary = inv.get_equipment("pickaxe")
	if int(eq.block_id) != _Items.BELIUNG_BESI or int(eq.rarity) != _Items.RARITY_LANGKA:
		return "Expected BELIUNG_BESI equipped"
	var swapped: Dictionary = inv.get_slot(1)
	if int(swapped.block_id) != _Items.BELIUNG_BATU or int(swapped.count) != 1:
		return "Expected BELIUNG_BATU swapped back into slot 1, got %s" % str(swapped)

	# Unequipping on full bag must refuse and preserve equipped gear
	if inv.unequip_slot("pickaxe"):
		return "Unequip on full bag should return false"
	if int(inv.get_equipment("pickaxe").block_id) != _Items.BELIUNG_BESI:
		return "Failed unequip must never delete equipped gear"
	inv.free()
	return "OK"


func test_equipment_modifiers_aggregate_armor_and_passives() -> String:
	var inv = _Inventory.new()
	inv.add_item(_Items.BELIUNG_PUSAKA, 1, _Items.RARITY_PUSAKA, _Items.PASSIVE_BELIUNG_BARA)
	inv.add_item(_Items.CAPING, 1, _Items.RARITY_BIASA, _Items.PASSIVE_NONE)
	inv.add_item(_Items.ZIRAH_VULKANIK, 1, _Items.RARITY_LANGKA, _Items.PASSIVE_SENTOSA)
	inv.equip_from_slot(0)
	inv.equip_from_slot(1)
	inv.equip_from_slot(2)

	var mods: Dictionary = inv.get_equipment_modifiers()
	if int(mods.pickaxe_tier) != 5:
		return "Expected pickaxe_tier 5, got %d" % int(mods.pickaxe_tier)
	if float(mods.bonus_ore_chance) < 0.20:
		return "Expected bonus_ore_chance >= 0.20"
	if float(mods.rain_protect) < 0.70:
		return "Expected rain_protect >= 0.70"
	if float(mods.lava_dmg_mult) > 0.65:
		return "Expected lava_dmg_mult <= 0.65"
	if float(mods.hunger_thirst_mult) > 0.91:
		return "Expected PASSIVE_SENTOSA hunger_thirst_mult <= 0.91"
	inv.free()
	return "OK"


func test_inventory_and_skill_dict_roundtrip() -> String:
	var inv = _Inventory.new()
	inv.add_item(_Blocks.PAPAN_KAYU, 12)
	inv.add_item(_Items.KAPAK_BESI, 1, _Items.RARITY_PUSAKA, _Items.PASSIVE_KAPAK_RIMBA)
	inv.equip_from_slot(1)
	inv.set_creative_mode(true)
	var saved_inv: Dictionary = inv.to_dict()

	var inv2 = _Inventory.new()
	inv2.from_dict(saved_inv)
	if inv2.count_item(_Blocks.PAPAN_KAYU) != 12:
		return "Expected 12 PAPAN_KAYU restored"
	var eq2: Dictionary = inv2.get_equipment("axe")
	if int(eq2.block_id) != _Items.KAPAK_BESI or int(eq2.rarity) != _Items.RARITY_PUSAKA or int(eq2.passive_id) != _Items.PASSIVE_KAPAK_RIMBA:
		return "Equipment metadata not restored: %s" % str(eq2)
	if not inv2.creative_mode:
		return "Creative mode not restored"

	var sk = _Skills.new()
	sk.add_xp(_Skills.SKILL_MENEBANG, 155)
	var sk_dict: Dictionary = sk.to_dict()
	var sk2 = _Skills.new()
	sk2.from_dict(sk_dict)
	if sk2.get_level(_Skills.SKILL_MENEBANG) != sk.get_level(_Skills.SKILL_MENEBANG) or sk2.get_xp(_Skills.SKILL_MENEBANG) != sk.get_xp(_Skills.SKILL_MENEBANG):
		return "Skill state not restored"

	inv.free()
	inv2.free()
	sk.free()
	sk2.free()
	return "OK"


func test_shovel_equip_slot_modifiers_and_legacy_load() -> String:
	var expected_keys: Array[String] = ["pickaxe", "axe", "shovel", "head", "body"]
	if _Inventory.EQUIP_KEYS != expected_keys:
		return "Expected EQUIP_KEYS %s, got %s" % [str(expected_keys), str(_Inventory.EQUIP_KEYS)]

	var inv = _Inventory.new()
	inv.add_item(_Items.SEKOP_BESI, 1, _Items.RARITY_LANGKA, _Items.PASSIVE_RINGAN_TANGAN)
	if not inv.equip_from_slot(0):
		inv.free()
		return "Failed to equip SEKOP_BESI into shovel slot"

	var eq: Dictionary = inv.get_equipment("shovel")
	if int(eq.block_id) != _Items.SEKOP_BESI or int(eq.rarity) != _Items.RARITY_LANGKA:
		inv.free()
		return "Shovel slot mismatch: %s" % str(eq)

	var mods: Dictionary = inv.get_equipment_modifiers()
	if not mods.has("shovel_tier") or not mods.has("shovel_speed") or not mods.has("shovel_stamina_mult"):
		inv.free()
		return "Missing shovel modifier keys in %s" % str(mods)
	if int(mods.shovel_tier) != 4:
		inv.free()
		return "Expected shovel_tier 4, got %d" % int(mods.shovel_tier)
	var expected_speed: float = _Items.get_base_speed_mult(_Items.SEKOP_BESI) * _Items.get_rarity_mult(_Items.RARITY_LANGKA) * 1.15
	if not is_equal_approx(float(mods.shovel_speed), expected_speed):
		inv.free()
		return "Expected shovel_speed %.4f, got %.4f" % [expected_speed, float(mods.shovel_speed)]
	if not is_equal_approx(float(mods.shovel_stamina_mult), 1.0):
		inv.free()
		return "Expected shovel_stamina_mult 1.0, got %.4f" % float(mods.shovel_stamina_mult)

	# Legacy save dictionary lacking "shovel" must load cleanly with empty shovel slot.
	var legacy := {
		"creative_mode": false,
		"slots": [],
		"equipment": {
			"pickaxe": {"block_id": _Items.BELIUNG_BATU, "count": 1, "rarity": 0, "passive_id": 0},
		},
	}
	var inv_legacy = _Inventory.new()
	inv_legacy.from_dict(legacy)
	var leg_pick: Dictionary = inv_legacy.get_equipment("pickaxe")
	var leg_shovel: Dictionary = inv_legacy.get_equipment("shovel")
	inv.free()
	inv_legacy.free()
	if int(leg_pick.block_id) != _Items.BELIUNG_BATU:
		return "Legacy pickaxe failed to restore"
	if int(leg_shovel.block_id) != _Blocks.UDARA or int(leg_shovel.count) != 0:
		return "Legacy missing shovel must default to empty slot, got %s" % str(leg_shovel)
	return "OK"


func test_non_block_stack_caps_and_roundtrip() -> String:
	var inv = _Inventory.new()
	inv.add_item(_Items.TABUNG_AIR, 3)
	inv.add_item(_Items.TABUNG_AIR_ISI, 2)
	inv.add_item(_Items.TONGKAT, 20)
	inv.add_item(999, 5)

	for i in range(3):
		var s: Dictionary = inv.get_slot(i)
		if int(s.block_id) != _Items.TABUNG_AIR or int(s.count) != 1:
			inv.free()
			return "Expected TABUNG_AIR max stack 1 in slot %d, got %s" % [i, str(s)]
	for i in range(3, 5):
		var s: Dictionary = inv.get_slot(i)
		if int(s.block_id) != _Items.TABUNG_AIR_ISI or int(s.count) != 1:
			inv.free()
			return "Expected TABUNG_AIR_ISI max stack 1 in slot %d, got %s" % [i, str(s)]
	if inv.count_item(999) != 0:
		inv.free()
		return "Invalid item ID 999 must be rejected by add_item"

	var saved: Dictionary = inv.to_dict()
	# Tamper one TABUNG_AIR count to 5 and append invalid ID 999 to verify from_dict clamping & filtering.
	saved["slots"][0]["count"] = 5
	saved["slots"][6] = {"block_id": 999, "count": 4, "rarity": 0, "passive_id": 0}

	var inv2 = _Inventory.new()
	inv2.from_dict(saved)
	var restored_tabung: Dictionary = inv2.get_slot(0)
	var restored_tongkat: int = inv2.count_item(_Items.TONGKAT)
	var restored_invalid: int = inv2.count_item(999)
	inv.free()
	inv2.free()
	if int(restored_tabung.block_id) != _Items.TABUNG_AIR or int(restored_tabung.count) != 1:
		return "from_dict must clamp TABUNG_AIR count to 1, got %s" % str(restored_tabung)
	if restored_tongkat != 20:
		return "Expected 20 TONGKAT restored, got %d" % restored_tongkat
	if restored_invalid != 0:
		return "from_dict must reject invalid ID 999"
	return "OK"
