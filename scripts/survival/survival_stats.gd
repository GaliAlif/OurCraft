class_name SurvivalStats
extends Node

signal stats_changed()
signal player_fainted()
signal status_warning_changed(warning_text: String)

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Biomes := preload("res://scripts/world/biome_registry.gd")

const COLD_EXTREME: float = 25.0
const HOT_EXTREME: float = 78.0
const EXHAUSTED_BREAK_COOLDOWN: float = 0.35
const FALL_SAFE_DIST: float = 3.5
const FALL_DMG_PER_M: float = 9.0
const OXYGEN_DRAIN_PER_S: float = 12.5
const OXYGEN_REGEN_PER_S: float = 40.0
const DROWN_DMG_PER_S: float = 8.0
const DAMAGE_INVULN_SEC: float = 0.45
const SHIELD_DMG_MULT: float = 0.35

var hp: float = 100.0
var hunger: float = 100.0
var thirst: float = 100.0
var temperature: float = 52.0
var stamina: float = 100.0
var oxygen: float = 100.0
var last_death_cause: String = ""
var invuln_timer: float = 0.0
var creative_mode: bool = false

var _fainted: bool = false
var _last_warning: String = ""


func set_creative_mode(enabled: bool) -> void:
	creative_mode = enabled
	if creative_mode:
		hp = 100.0
		hunger = 100.0
		thirst = 100.0
		stamina = 100.0
		temperature = 52.0
		oxygen = 100.0
		invuln_timer = 0.0
		last_death_cause = ""
		_fainted = false
		_set_warning("")
	stats_changed.emit()


func reset_after_respawn() -> void:
	hp = 100.0
	hunger = 100.0
	thirst = 100.0
	temperature = 52.0
	stamina = 100.0
	oxygen = 100.0
	invuln_timer = 0.0
	last_death_cause = ""
	_fainted = false
	_set_warning("")
	stats_changed.emit()


static func compute_fall_damage(fall_distance: float, armor_dmg_mult: float = 1.0) -> float:
	if fall_distance <= FALL_SAFE_DIST or armor_dmg_mult <= 0.0:
		return 0.0
	return (fall_distance - FALL_SAFE_DIST) * FALL_DMG_PER_M * clampf(armor_dmg_mult, 0.0, 1.0)


func apply_damage(amount: float, cause: String, bypass_invuln: bool = false, is_blocking: bool = false) -> float:
	if creative_mode or _fainted or amount <= 0.0:
		return 0.0
	if not bypass_invuln and invuln_timer > 0.0:
		return 0.0
	var eff_dmg: float = amount * (SHIELD_DMG_MULT if is_blocking else 1.0)
	hp = maxf(0.0, hp - eff_dmg)
	if not bypass_invuln:
		invuln_timer = DAMAGE_INVULN_SEC
	if hp <= 0.0:
		last_death_cause = cause
		_fainted = true
		stats_changed.emit()
		player_fainted.emit()
	else:
		stats_changed.emit()
	return eff_dmg


func can_sprint() -> bool:
	return creative_mode or stamina > 5.0


func get_break_cooldown() -> float:
	if creative_mode or stamina >= 8.0:
		return 0.0
	return EXHAUSTED_BREAK_COOLDOWN


func consume_stamina(amount: float) -> void:
	if creative_mode or amount <= 0.0:
		return
	stamina = maxf(0.0, stamina - amount)
	stats_changed.emit()


func consume_food(item_id: int) -> bool:
	var h_add: float = 0.0
	var t_add: float = 0.0
	if _Blocks.is_edible(item_id):
		h_add = _Blocks.get_food_hunger(item_id)
		t_add = _Blocks.get_food_thirst(item_id)
	elif _Items.is_edible_item(item_id):
		h_add = _Items.get_item_hunger(item_id)
		t_add = _Items.get_item_thirst(item_id)
	else:
		return false
	hunger = minf(100.0, hunger + h_add)
	thirst = minf(100.0, thirst + t_add)
	stats_changed.emit()
	return true


func drink_water() -> void:
	thirst = minf(100.0, thirst + 35.0)
	stats_changed.emit()


func get_temp_status_id() -> String:
	if temperature < COLD_EXTREME:
		return "Beku!"
	if temperature < 35.0:
		return "Dingin"
	if temperature <= 70.0:
		return "Nyaman"
	if temperature <= HOT_EXTREME:
		return "Hangat"
	return "Panas!"


static func _biome_base_temp(biome_id: int) -> float:
	match biome_id:
		_Biomes.RAWA_BAMBU: return 46.0
		_Biomes.HUTAN_TROPIS: return 54.0
		_Biomes.SAVANA_SAWAH: return 60.0
		_Biomes.GUNUNG_BERAPI: return 72.0
		_: return 52.0


func tick(delta: float, env: Dictionary) -> void:
	if delta <= 0.0:
		return
	if creative_mode:
		hp = 100.0
		hunger = 100.0
		thirst = 100.0
		stamina = 100.0
		temperature = 52.0
		oxygen = 100.0
		invuln_timer = 0.0
		last_death_cause = ""
		_fainted = false
		_set_warning("")
		stats_changed.emit()
		return
	if _fainted:
		return

	invuln_timer = maxf(0.0, invuln_timer - delta)

	var biome_id: int = int(env.get("biome_id", _Biomes.HUTAN_TROPIS))
	var day_off: float = float(env.get("day_temp_offset", 0.0))
	var weather_off: float = float(env.get("weather_temp_offset", 0.0))
	var near_campfire: bool = bool(env.get("near_campfire", false))
	var near_lava: bool = bool(env.get("near_lava", false))
	var in_lava: bool = bool(env.get("in_lava", false))
	var head_underwater: bool = bool(env.get("head_underwater", false))
	var is_sprinting: bool = bool(env.get("is_sprinting", false))
	var equip_mods: Dictionary = env.get("equip_mods", {})
	var cold_protect: float = float(equip_mods.get("cold_protect", 0.0))
	var heat_protect: float = float(equip_mods.get("heat_protect", 0.0))
	var rain_protect: float = clampf(float(equip_mods.get("rain_protect", 0.0)), 0.0, 0.95)
	var lava_dmg_mult: float = clampf(float(equip_mods.get("lava_dmg_mult", 1.0)), 0.35, 1.0)
	var ht_mult: float = clampf(float(equip_mods.get("hunger_thirst_mult", 1.0)), 0.75, 1.0)

	# 1. Temperature target & smooth convergence (with equipment thermal protection).
	var eff_weather: float = weather_off * (1.0 - rain_protect) if weather_off < 0.0 else weather_off
	var target_temp: float = _biome_base_temp(biome_id) + day_off + eff_weather
	if near_campfire and not near_lava and not in_lava:
		# Campfire warms cold air into the cozy band (~60-64) without overheating.
		target_temp = clampf(maxf(target_temp + 24.0, 60.0), target_temp, maxf(target_temp, 64.0))
	if near_lava:
		target_temp += 26.0
	if in_lava:
		target_temp = maxf(76.0, 98.0 - heat_protect * 0.6)
	if target_temp < 52.0 and cold_protect > 0.0:
		target_temp = minf(52.0, target_temp + cold_protect)
	elif target_temp > 58.0 and not in_lava and heat_protect > 0.0:
		target_temp = maxf(58.0, target_temp - heat_protect)
	target_temp = clampf(target_temp, 5.0, 100.0)
	temperature = move_toward(temperature, target_temp, delta * 4.5)

	# 2. Stamina drain & regen.
	if is_sprinting:
		stamina = maxf(0.0, stamina - 16.0 * delta)
	else:
		var regen_rate: float = 10.0 if (hunger < 20.0 or thirst < 20.0) else 20.0
		stamina = minf(100.0, stamina + regen_rate * delta)

	# 2b. Underwater oxygen drain & recovery.
	var prev_oxygen: float = oxygen
	if head_underwater:
		oxygen = maxf(0.0, oxygen - OXYGEN_DRAIN_PER_S * delta)
	else:
		oxygen = minf(100.0, oxygen + OXYGEN_REGEN_PER_S * delta)

	# 3. Hunger & thirst drain (tuned for 20-minute day).
	var sprint_mult: float = 1.6 if is_sprinting else 1.0
	var heat_mult: float = 1.5 if temperature > 70.0 else 1.0
	hunger = maxf(0.0, hunger - 0.14 * sprint_mult * ht_mult * delta)
	thirst = maxf(0.0, thirst - 0.20 * sprint_mult * heat_mult * ht_mult * delta)

	# 4. HP damage or natural regeneration.
	var dmg_rate: float = 0.0
	if in_lava:
		dmg_rate += 18.0 * lava_dmg_mult
	if head_underwater and oxygen <= 0.0:
		# Only charge drowning damage for the portion of delta spent at zero oxygen.
		var drown_time: float = delta if prev_oxygen <= 0.0 else maxf(0.0, delta - prev_oxygen / OXYGEN_DRAIN_PER_S)
		dmg_rate += DROWN_DMG_PER_S * (drown_time / delta)
	if hunger <= 0.0:
		dmg_rate += 2.5
	if thirst <= 0.0:
		dmg_rate += 3.5
	if temperature < COLD_EXTREME or temperature > HOT_EXTREME:
		dmg_rate += 2.0

	if dmg_rate > 0.0:
		hp = maxf(0.0, hp - dmg_rate * delta)
	elif not (head_underwater and oxygen <= 0.0) and hunger >= 60.0 and thirst >= 60.0 and temperature >= 30.0 and temperature <= 75.0:
		hp = minf(100.0, hp + 2.0 * delta)

	# 5. Status warning priority.
	var warn: String = ""
	if in_lava:
		warn = "AWAS! Terkena Lava Panas!"
	elif head_underwater and oxygen <= 35.0:
		warn = "Kehabisan Napas! Naik ke permukaan air!"
	elif temperature < COLD_EXTREME:
		warn = "Kedinginan! Nyalakan Api Unggun atau berteduh!"
	elif temperature > HOT_EXTREME:
		warn = "Kepanasan! Jauhi Lava & Gunung Berapi!"
	elif thirst <= 15.0:
		warn = "Haus! Tekan F di air atau makan Buah Kelapa!"
	elif hunger <= 15.0:
		warn = "Lapar! Makan Padi, Kelapa, atau Nasi Panggang!"
	_set_warning(warn)

	if hp <= 0.0 and not _fainted:
		if in_lava:
			last_death_cause = "Terbakar Lava"
		elif head_underwater and oxygen <= 0.0:
			last_death_cause = "Tenggelam"
		elif temperature < COLD_EXTREME:
			last_death_cause = "Hipotermia"
		elif temperature > HOT_EXTREME:
			last_death_cause = "Kepanasan"
		elif thirst <= 0.0:
			last_death_cause = "Dehidrasi"
		elif hunger <= 0.0:
			last_death_cause = "Kelaparan"
		else:
			last_death_cause = "Kehabisan Tenaga"
		_fainted = true
		stats_changed.emit()
		player_fainted.emit()
		return

	stats_changed.emit()


func _set_warning(text: String) -> void:
	if text == _last_warning:
		return
	_last_warning = text
	status_warning_changed.emit(text)


func to_dict() -> Dictionary:
	return {
		"hp": hp,
		"hunger": hunger,
		"thirst": thirst,
		"temperature": temperature,
		"stamina": stamina,
		"oxygen": oxygen,
	}


func from_dict(data: Dictionary) -> void:
	hp = clampf(float(data.get("hp", 100.0)), 1.0, 100.0)
	hunger = clampf(float(data.get("hunger", 100.0)), 0.0, 100.0)
	thirst = clampf(float(data.get("thirst", 100.0)), 0.0, 100.0)
	temperature = clampf(float(data.get("temperature", 52.0)), 5.0, 100.0)
	stamina = clampf(float(data.get("stamina", 100.0)), 0.0, 100.0)
	oxygen = clampf(float(data.get("oxygen", 100.0)), 0.0, 100.0)
	invuln_timer = 0.0
	last_death_cause = ""
	_fainted = false
	_set_warning("")
	stats_changed.emit()
