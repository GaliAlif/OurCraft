class_name SkillSystem
extends Node

signal skills_changed()
signal skill_leveled_up(skill_id: int, new_level: int)

const SKILL_MENAMBANG: int = 0
const SKILL_MENEBANG: int = 1
const SKILL_BERTARUNG: int = 2
const MAX_LEVEL: int = 10

var _levels: Dictionary = {
	SKILL_MENAMBANG: 1,
	SKILL_MENEBANG: 1,
	SKILL_BERTARUNG: 1,
}
var _xp: Dictionary = {
	SKILL_MENAMBANG: 0,
	SKILL_MENEBANG: 0,
	SKILL_BERTARUNG: 0,
}


static func get_skill_name(skill_id: int) -> String:
	match skill_id:
		SKILL_MENAMBANG: return "Menambang"
		SKILL_MENEBANG: return "Menebang"
		SKILL_BERTARUNG: return "Bertarung"
		_: return "Tidak Dikenal"


static func is_stub_skill(skill_id: int) -> bool:
	return skill_id == SKILL_BERTARUNG


static func get_xp_for_next(level: int) -> int:
	var lv: int = clampi(level, 1, MAX_LEVEL)
	return 40 * lv + 20 * (lv - 1)


func get_level(skill_id: int) -> int:
	return int(_levels.get(skill_id, 1))


func get_xp(skill_id: int) -> int:
	return int(_xp.get(skill_id, 0))


func add_xp(skill_id: int, amount: int) -> bool:
	if amount <= 0 or is_stub_skill(skill_id):
		return false
	if not _levels.has(skill_id):
		return false
	var lv: int = int(_levels[skill_id])
	if lv >= MAX_LEVEL:
		return false

	var cur_xp: int = int(_xp[skill_id]) + amount
	var leveled: bool = false
	while lv < MAX_LEVEL:
		var need: int = get_xp_for_next(lv)
		if cur_xp < need:
			break
		cur_xp -= need
		lv += 1
		leveled = true
	if lv >= MAX_LEVEL:
		cur_xp = 0

	_levels[skill_id] = lv
	_xp[skill_id] = cur_xp
	if leveled:
		skill_leveled_up.emit(skill_id, lv)
	skills_changed.emit()
	return leveled


func get_speed_mult(skill_id: int) -> float:
	if is_stub_skill(skill_id):
		return 1.0
	var lv: int = get_level(skill_id)
	return 1.0 + 0.05 * float(lv - 1)


func get_stamina_mult(skill_id: int) -> float:
	if is_stub_skill(skill_id):
		return 1.0
	var lv: int = get_level(skill_id)
	return maxf(0.65, 1.0 - 0.03 * float(lv - 1))


func get_bonus_drop_chance(skill_id: int) -> float:
	if is_stub_skill(skill_id):
		return 0.0
	var lv: int = get_level(skill_id)
	return float(int((lv - 1) / 3)) * 0.10


func reset_all() -> void:
	for sid in [SKILL_MENAMBANG, SKILL_MENEBANG, SKILL_BERTARUNG]:
		_levels[sid] = 1
		_xp[sid] = 0
	skills_changed.emit()


func to_dict() -> Dictionary:
	return {
		"menambang": {"level": get_level(SKILL_MENAMBANG), "xp": get_xp(SKILL_MENAMBANG)},
		"menebang": {"level": get_level(SKILL_MENEBANG), "xp": get_xp(SKILL_MENEBANG)},
	}


func from_dict(data: Dictionary) -> void:
	reset_all()
	if data.has("menambang") and data["menambang"] is Dictionary:
		var d: Dictionary = data["menambang"]
		_levels[SKILL_MENAMBANG] = clampi(int(d.get("level", 1)), 1, MAX_LEVEL)
		_xp[SKILL_MENAMBANG] = maxi(0, int(d.get("xp", 0)))
		if int(_levels[SKILL_MENAMBANG]) >= MAX_LEVEL:
			_xp[SKILL_MENAMBANG] = 0
	if data.has("menebang") and data["menebang"] is Dictionary:
		var d2: Dictionary = data["menebang"]
		_levels[SKILL_MENEBANG] = clampi(int(d2.get("level", 1)), 1, MAX_LEVEL)
		_xp[SKILL_MENEBANG] = maxi(0, int(d2.get("xp", 0)))
		if int(_levels[SKILL_MENEBANG]) >= MAX_LEVEL:
			_xp[SKILL_MENEBANG] = 0
	skills_changed.emit()
