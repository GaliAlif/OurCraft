extends Node

const BlockRegistryScript := preload("res://scripts/core/block_registry.gd")
const BiomeRegistryScript := preload("res://scripts/world/biome_registry.gd")
const SurvivalScript := preload("res://scripts/survival/survival_stats.gd")
const WeatherScript := preload("res://scripts/survival/weather_system.gd")
const ItemsScript := preload("res://scripts/core/item_catalog.gd")
const InventoryScript := preload("res://scripts/player/inventory.gd")


func test_campfire_warms_without_overheating() -> String:
	var st: Node = SurvivalScript.new()
	add_child(st)
	st.temperature = 18.0
	var env := {
		"biome_id": BiomeRegistryScript.RAWA_BAMBU,
		"day_temp_offset": -14.0,
		"weather_temp_offset": -12.0,
		"near_campfire": true,
		"near_lava": false,
		"in_lava": false,
		"is_sprinting": false,
	}
	for _i in range(30):
		st.tick(1.0, env)
	var temp_after: float = st.temperature
	st.queue_free()
	if temp_after < 55.0 or temp_after > 68.0:
		return "campfire temperature expected in [55..68], got %.2f" % temp_after
	return "OK"


func test_creative_mode_freezes_survival_stats() -> String:
	var st: Node = SurvivalScript.new()
	add_child(st)
	var fainted: Array = [false]
	st.player_fainted.connect(func() -> void: fainted[0] = true)

	st.set_creative_mode(true)
	st.hunger = 0.0
	st.thirst = 0.0
	var hostile := {
		"biome_id": BiomeRegistryScript.GUNUNG_BERAPI,
		"day_temp_offset": 4.0,
		"weather_temp_offset": 0.0,
		"near_campfire": false,
		"near_lava": true,
		"in_lava": true,
		"is_sprinting": true,
	}
	for _i in range(10):
		st.tick(1.0, hostile)

	var ok_frozen: bool = (
		is_equal_approx(st.hp, 100.0)
		and is_equal_approx(st.hunger, 100.0)
		and is_equal_approx(st.thirst, 100.0)
		and is_equal_approx(st.stamina, 100.0)
		and is_equal_approx(st.temperature, 52.0)
		and not fainted[0]
	)

	# Disabling creative resumes lava damage cleanly.
	st.set_creative_mode(false)
	st.tick(1.0, hostile)
	var hp_after_resume: float = st.hp
	st.queue_free()

	if not ok_frozen:
		return "creative mode failed to freeze survival stats"
	if hp_after_resume >= 100.0:
		return "expected HP drain after leaving creative mode in lava, got %.2f" % hp_after_resume
	return "OK"


func test_zero_stamina_blocks_sprint_but_allows_walk_and_cooldown_break() -> String:
	var st: Node = SurvivalScript.new()
	add_child(st)
	st.consume_stamina(100.0)
	var can_sprint_zero: bool = st.can_sprint()
	var cd_zero: float = st.get_break_cooldown()

	var calm := {
		"biome_id": BiomeRegistryScript.HUTAN_TROPIS,
		"day_temp_offset": 0.0,
		"weather_temp_offset": 0.0,
		"near_campfire": false,
		"near_lava": false,
		"in_lava": false,
		"is_sprinting": false,
	}
	st.tick(2.0, calm)
	var can_sprint_after: bool = st.can_sprint()
	var cd_after: float = st.get_break_cooldown()
	st.queue_free()

	if can_sprint_zero:
		return "zero stamina must block sprint"
	if not is_equal_approx(cd_zero, 0.35):
		return "expected 0.35s break cooldown at zero stamina, got %.2f" % cd_zero
	if not can_sprint_after or not is_equal_approx(cd_after, 0.0):
		return "stamina did not recover after resting"
	return "OK"


func test_food_drink_and_faint_respawn() -> String:
	var st: Node = SurvivalScript.new()
	add_child(st)
	var faint_count: Array = [0]
	st.player_fainted.connect(func() -> void: faint_count[0] += 1)

	st.hunger = 40.0
	st.thirst = 30.0
	var ate_coconut: bool = st.consume_food(BlockRegistryScript.BUAH_KELAPA)
	var h1: float = st.hunger
	var t1: float = st.thirst
	var ate_rice: bool = st.consume_food(BlockRegistryScript.NASI_PANGGANG)
	var h2: float = st.hunger
	st.drink_water()
	var t2: float = st.thirst
	var ate_stone: bool = st.consume_food(BlockRegistryScript.BATU)

	var lava_env := {
		"biome_id": BiomeRegistryScript.GUNUNG_BERAPI,
		"day_temp_offset": 0.0,
		"weather_temp_offset": 0.0,
		"near_campfire": false,
		"near_lava": true,
		"in_lava": true,
		"is_sprinting": false,
	}
	for _i in range(10):
		st.tick(1.0, lava_env)

	var faints_before_reset: int = faint_count[0]
	st.reset_after_respawn()
	var restored_hp: float = st.hp
	st.queue_free()

	if not ate_coconut or not is_equal_approx(h1, 58.0) or not is_equal_approx(t1, 55.0):
		return "BUAH_KELAPA restore mismatch: h=%.1f t=%.1f" % [h1, t1]
	if not ate_rice or not is_equal_approx(h2, 96.0):
		return "NASI_PANGGANG restore mismatch: h=%.1f" % h2
	if not is_equal_approx(t2, 94.0):
		return "drink_water restore mismatch: t=%.1f" % t2
	if ate_stone:
		return "BATU must not be edible"
	if faints_before_reset != 1:
		return "expected exactly 1 player_fainted signal, got %d" % faints_before_reset
	if not is_equal_approx(restored_hp, 100.0):
		return "reset_after_respawn did not restore HP"
	return "OK"


func test_equipment_protects_cold_heat_and_lava() -> String:
	var inv = InventoryScript.new()
	inv.add_item(ItemsScript.ZIRAH_VULKANIK, 1, ItemsScript.RARITY_BIASA, ItemsScript.PASSIVE_NONE)
	inv.add_item(ItemsScript.CAPING, 1, ItemsScript.RARITY_BIASA, ItemsScript.PASSIVE_NONE)
	inv.equip_from_slot(0)
	inv.equip_from_slot(1)
	var mods: Dictionary = inv.get_equipment_modifiers()

	var st_bare = SurvivalScript.new()
	var st_gear = SurvivalScript.new()
	add_child(st_bare)
	add_child(st_gear)

	var lava_bare := {
		"biome_id": BiomeRegistryScript.GUNUNG_BERAPI,
		"day_temp_offset": 0.0,
		"weather_temp_offset": 0.0,
		"near_campfire": false,
		"near_lava": true,
		"in_lava": true,
		"is_sprinting": false,
	}
	var lava_gear := lava_bare.duplicate()
	lava_gear["equip_mods"] = mods
	st_bare.tick(2.0, lava_bare)
	st_gear.tick(2.0, lava_gear)
	var hp_bare: float = st_bare.hp
	var hp_gear: float = st_gear.hp

	# Test cold night protection with Baju Tenun
	var inv_cold = InventoryScript.new()
	inv_cold.add_item(ItemsScript.BAJU_TENUN, 1, ItemsScript.RARITY_BIASA, ItemsScript.PASSIVE_NONE)
	inv_cold.equip_from_slot(0)
	var cold_bare := {
		"biome_id": BiomeRegistryScript.RAWA_BAMBU,
		"day_temp_offset": -14.0,
		"weather_temp_offset": -12.0,
		"near_campfire": false,
		"near_lava": false,
		"in_lava": false,
		"is_sprinting": false,
	}
	var cold_gear := cold_bare.duplicate()
	cold_gear["equip_mods"] = inv_cold.get_equipment_modifiers()
	st_bare.temperature = 45.0
	st_gear.temperature = 45.0
	for _i in range(25):
		st_bare.tick(1.0, cold_bare)
		st_gear.tick(1.0, cold_gear)
	var t_bare: float = st_bare.temperature
	var t_gear: float = st_gear.temperature

	st_bare.queue_free(); st_gear.queue_free(); inv.free(); inv_cold.free()

	if hp_gear <= hp_bare + 5.0:
		return "Zirah Vulkanik must reduce lava HP damage (bare=%.1f, gear=%.1f)" % [hp_bare, hp_gear]
	if t_gear <= t_bare + 8.0:
		return "Baju Tenun must keep player warmer in cold rain (bare=%.1f, gear=%.1f)" % [t_bare, t_gear]
	return "OK"


func test_sheltered_rain_particles_disabled() -> String:
	if WeatherScript.should_emit_rain(WeatherScript.HUJAN, BiomeRegistryScript.HUTAN_TROPIS, true):
		return "Rain particles must NOT emit while player is sheltered"
	if not WeatherScript.should_emit_rain(WeatherScript.HUJAN, BiomeRegistryScript.HUTAN_TROPIS, false):
		return "Rain particles must emit outdoors in tropical rain"
	if WeatherScript.should_emit_rain(WeatherScript.HUJAN, BiomeRegistryScript.GUNUNG_BERAPI, false):
		return "Rain particles must NOT emit in volcano biome"
	return "OK"


func test_heat_protect_not_double_counted_near_lava() -> String:
	var inv = InventoryScript.new()
	inv.add_item(ItemsScript.TOPI_VULKANIK, 1, ItemsScript.RARITY_BIASA, ItemsScript.PASSIVE_NONE)
	inv.add_item(ItemsScript.ZIRAH_VULKANIK, 1, ItemsScript.RARITY_BIASA, ItemsScript.PASSIVE_NONE)
	inv.equip_from_slot(0)
	inv.equip_from_slot(1)
	var st = SurvivalScript.new()
	add_child(st)
	var env := {
		"biome_id": BiomeRegistryScript.GUNUNG_BERAPI,
		"day_temp_offset": 0.0,
		"weather_temp_offset": 0.0,
		"near_campfire": false,
		"near_lava": true,
		"in_lava": false,
		"is_sprinting": false,
		"equip_mods": inv.get_equipment_modifiers(),
	}
	for _i in range(30):
		st.tick(1.0, env)
	var final_temp: float = st.temperature
	st.queue_free(); inv.free()
	# Volcano (72) + near_lava (26) - single heat_protect (30) = 68.0 (not 58.0 from double subtraction!)
	if final_temp < 64.0 or final_temp > 74.0:
		return "Expected single heat_protect near lava (~68), got %.1f" % final_temp
	return "OK"


func test_oxygen_drains_underwater_drowns_and_recovers() -> String:
	var st: Node = SurvivalScript.new()
	add_child(st)
	var warnings: Array[String] = []
	st.status_warning_changed.connect(func(w: String) -> void: warnings.append(w))

	var underwater := {
		"biome_id": BiomeRegistryScript.HUTAN_TROPIS,
		"day_temp_offset": 0.0,
		"weather_temp_offset": 0.0,
		"near_campfire": false,
		"near_lava": false,
		"in_lava": false,
		"is_sprinting": false,
		"head_underwater": true,
	}
	var surface := underwater.duplicate()
	surface["head_underwater"] = false

	# 8.0s underwater drains oxygen from 100.0 to 0.0.
	for _i in range(8):
		st.tick(1.0, underwater)
	var oxy_at_8s: float = st.oxygen
	var hp_at_8s: float = st.hp

	# Additional 2.0s underwater causes ~16.0 drowning damage and warns about breath.
	for _i in range(2):
		st.tick(1.0, underwater)
	var hp_after_drown: float = st.hp
	var last_warn: String = warnings[warnings.size() - 1] if not warnings.is_empty() else ""

	# 3.0s above water recovers oxygen to 100.0.
	for _i in range(3):
		st.tick(1.0, surface)
	var oxy_recovered: float = st.oxygen

	# Verify drowning to 0 HP sets last_death_cause to "Tenggelam".
	st.oxygen = 0.0
	st.hp = 5.0
	st.tick(1.0, underwater)
	var drown_cause: String = st.last_death_cause
	st.queue_free()

	if not is_equal_approx(oxy_at_8s, 0.0):
		return "expected oxygen == 0.0 after 8s underwater, got %.2f" % oxy_at_8s
	var hp_drop: float = hp_at_8s - hp_after_drown
	if absf(hp_drop - 16.0) > 0.25:
		return "expected ~16.0 drowning HP drop over 2s, got %.2f (from %.2f to %.2f)" % [hp_drop, hp_at_8s, hp_after_drown]
	if not last_warn.contains("Napas"):
		return "expected breath warning containing 'Napas', got '%s'" % last_warn
	if not is_equal_approx(oxy_recovered, 100.0):
		return "expected oxygen == 100.0 after 3s above water, got %.2f" % oxy_recovered
	if drown_cause != "Tenggelam":
		return "expected drown death cause 'Tenggelam', got '%s'" % drown_cause
	return "OK"


func test_fall_damage_threshold_and_armor_scaling() -> String:
	var dmg_safe: float = SurvivalScript.compute_fall_damage(3.5, 1.0)
	var dmg_bare: float = SurvivalScript.compute_fall_damage(6.5, 1.0)
	var dmg_armor: float = SurvivalScript.compute_fall_damage(6.5, 0.7)
	var dmg_zero_mult: float = SurvivalScript.compute_fall_damage(10.0, 0.0)

	var inv = InventoryScript.new()
	inv.add_item(ItemsScript.TOPI_VULKANIK, 1, ItemsScript.RARITY_BIASA, ItemsScript.PASSIVE_NONE)
	inv.add_item(ItemsScript.ZIRAH_VULKANIK, 1, ItemsScript.RARITY_LANGKA, ItemsScript.PASSIVE_SENTOSA)
	inv.equip_from_slot(0)
	inv.equip_from_slot(1)
	inv.add_item(BlockRegistryScript.BATU, 12)
	var mods: Dictionary = inv.get_equipment_modifiers()
	var combat_mult: float = float(mods.get("combat_dmg_mult", -1.0))

	var dumped: Array[Dictionary] = inv.dump_all_items()
	var bag_after: int = inv.count_item(BlockRegistryScript.BATU)
	var head_after: int = int(inv.get_equipment("head").block_id)
	var body_after: int = int(inv.get_equipment("body").block_id)
	inv.free()

	if not is_equal_approx(dmg_safe, 0.0):
		return "compute_fall_damage(3.5, 1.0) expected 0.0, got %.2f" % dmg_safe
	if not is_equal_approx(dmg_bare, 27.0):
		return "compute_fall_damage(6.5, 1.0) expected 27.0, got %.2f" % dmg_bare
	if absf(dmg_armor - 18.9) > 0.01:
		return "compute_fall_damage(6.5, 0.7) expected 18.9, got %.3f" % dmg_armor
	if not is_equal_approx(dmg_zero_mult, 0.0):
		return "compute_fall_damage(10.0, 0.0) expected 0.0, got %.2f" % dmg_zero_mult
	if absf(combat_mult - 0.612) > 0.001:
		return "expected combat_dmg_mult == 0.612 (0.85 * 0.72), got %.4f" % combat_mult
	if dumped.size() != 3:
		return "expected dump_all_items to return 3 items (1 bag + 2 equip), got %d" % dumped.size()
	if bag_after != 0 or head_after != BlockRegistryScript.UDARA or body_after != BlockRegistryScript.UDARA:
		return "dump_all_items did not clear bag and equipment slots"
	var saw_batu := false
	var saw_zirah := false
	for item in dumped:
		if int(item.get("block_id", 0)) == BlockRegistryScript.BATU and int(item.get("count", 0)) == 12:
			saw_batu = true
		if int(item.get("block_id", 0)) == ItemsScript.ZIRAH_VULKANIK and int(item.get("rarity", 0)) == ItemsScript.RARITY_LANGKA and int(item.get("passive_id", 0)) == ItemsScript.PASSIVE_SENTOSA:
			saw_zirah = true
	if not saw_batu or not saw_zirah:
		return "dump_all_items missing expected item metadata (batu=%s, zirah=%s)" % [str(saw_batu), str(saw_zirah)]
	return "OK"


func test_apply_damage_invuln_frames_shield_block_and_death_cause() -> String:
	var st: Node = SurvivalScript.new()
	add_child(st)
	var faint_count: Array = [0]
	st.player_fainted.connect(func() -> void: faint_count[0] += 1)

	var d1: float = st.apply_damage(20.0, "Hantu Rimba")
	var d2: float = st.apply_damage(20.0, "Hantu Rimba")
	var d3: float = st.apply_damage(20.0, "Hantu Rimba", true, true)
	var hp_mid: float = st.hp

	# Ticking past DAMAGE_INVULN_SEC (0.45s) re-enables normal damage.
	st.tick(0.5, {"biome_id": BiomeRegistryScript.HUTAN_TROPIS})
	var d_after_invuln: float = st.apply_damage(10.0, "Hantu Rimba")

	# Lethal bypass hit sets death cause and triggers player_fainted once.
	var d_lethal: float = st.apply_damage(100.0, "Hantu Rimba", true, false)
	var cause_after_death: String = st.last_death_cause
	var faints_after_death: int = faint_count[0]
	var d_while_fainted: float = st.apply_damage(10.0, "Hantu Rimba", true, false)

	# Creative mode resets state and blocks all damage.
	st.set_creative_mode(true)
	var cause_after_creative: String = st.last_death_cause
	var d_creative: float = st.apply_damage(50.0, "Hantu Rimba", true, false)
	st.queue_free()

	if not is_equal_approx(d1, 20.0):
		return "first apply_damage expected 20.0, got %.2f" % d1
	if not is_equal_approx(d2, 0.0):
		return "immediate 2nd apply_damage within invuln window expected 0.0, got %.2f" % d2
	if absf(d3 - 7.0) > 0.01:
		return "shield-blocked apply_damage expected 7.0, got %.2f" % d3
	if absf(hp_mid - 73.0) > 0.01:
		return "expected hp == 73.0 after 20 + 7 damage, got %.2f" % hp_mid
	if not is_equal_approx(d_after_invuln, 10.0):
		return "apply_damage after invuln expiry expected 10.0, got %.2f" % d_after_invuln
	if not is_equal_approx(d_lethal, 100.0) or cause_after_death != "Hantu Rimba" or faints_after_death != 1:
		return "lethal damage mismatch: dmg=%.1f cause='%s' faints=%d" % [d_lethal, cause_after_death, faints_after_death]
	if not is_equal_approx(d_while_fainted, 0.0):
		return "apply_damage while fainted expected 0.0, got %.2f" % d_while_fainted
	if cause_after_creative != "" or not is_equal_approx(d_creative, 0.0):
		return "creative mode did not reset cause or block damage (cause='%s', dmg=%.2f)" % [cause_after_creative, d_creative]
	return "OK"


func test_consume_food_supports_item_catalog_meat_and_oxygen_roundtrip() -> String:
	var st: Node = SurvivalScript.new()
	add_child(st)
	st.hunger = 20.0
	st.thirst = 50.0
	var ate_cooked: bool = st.consume_food(ItemsScript.DAGING_PANGGANG)
	var h_after_cooked: float = st.hunger
	var t_after_cooked: float = st.thirst

	var ate_raw: bool = st.consume_food(ItemsScript.DAGING_MENTAH)
	var h_after_raw: float = st.hunger

	st.oxygen = 42.5
	st.invuln_timer = 0.3
	st.last_death_cause = "Tenggelam"
	var saved: Dictionary = st.to_dict()

	var st2: Node = SurvivalScript.new()
	add_child(st2)
	st2.from_dict(saved)
	var oxy_loaded: float = st2.oxygen
	var invuln_loaded: float = st2.invuln_timer
	var cause_loaded: String = st2.last_death_cause

	# Legacy v1.2 save dict without "oxygen" key must default cleanly to 100.0.
	var legacy := {
		"hp": 80.0,
		"hunger": 70.0,
		"thirst": 65.0,
		"temperature": 50.0,
		"stamina": 90.0,
	}
	st2.from_dict(legacy)
	var oxy_legacy: float = st2.oxygen
	st.queue_free()
	st2.queue_free()

	if not ate_cooked or not is_equal_approx(h_after_cooked, 68.0) or not is_equal_approx(t_after_cooked, 54.0):
		return "DAGING_PANGGANG mismatch: ate=%s h=%.1f t=%.1f" % [str(ate_cooked), h_after_cooked, t_after_cooked]
	if not ate_raw or not is_equal_approx(h_after_raw, 82.0):
		return "DAGING_MENTAH mismatch: ate=%s h=%.1f" % [str(ate_raw), h_after_raw]
	if not saved.has("oxygen") or absf(oxy_loaded - 42.5) > 0.01:
		return "oxygen save/load roundtrip failed: saved_has=%s loaded=%.2f" % [str(saved.has("oxygen")), oxy_loaded]
	if not is_equal_approx(invuln_loaded, 0.0) or cause_loaded != "":
		return "from_dict must reset invuln_timer and last_death_cause"
	if not is_equal_approx(oxy_legacy, 100.0):
		return "legacy save without 'oxygen' must default to 100.0, got %.2f" % oxy_legacy
	return "OK"
