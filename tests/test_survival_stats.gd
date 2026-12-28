extends Node

const BlockRegistryScript := preload("res://scripts/core/block_registry.gd")
const BiomeRegistryScript := preload("res://scripts/world/biome_registry.gd")
const SurvivalScript := preload("res://scripts/survival/survival_stats.gd")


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
