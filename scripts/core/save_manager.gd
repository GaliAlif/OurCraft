class_name SaveManager
extends RefCounted

const SAVE_VERSION: int = 1
const DEFAULT_SAVE_PATH: String = "user://worlds/slot_1.json"


static func has_save(path: String = DEFAULT_SAVE_PATH) -> bool:
	return FileAccess.file_exists(path)


static func _is_num(v: Variant) -> bool:
	if v is int:
		return true
	if v is float:
		return not is_nan(v) and not is_inf(v)
	return false


static func _safe_int(v: Variant, fallback: int) -> int:
	return int(v) if _is_num(v) else fallback


static func _safe_float(v: Variant, fallback: float) -> float:
	return float(v) if _is_num(v) else fallback


static func save_world(state: Dictionary, path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	var target_path: String = path if path != "" else DEFAULT_SAVE_PATH
	var dir_path: String = target_path.get_base_dir()
	var dir_abs: String = ProjectSettings.globalize_path(dir_path)
	var mk_err: Error = DirAccess.make_dir_recursive_absolute(dir_abs)
	if mk_err != OK and mk_err != ERR_ALREADY_EXISTS:
		return {"ok": false, "error": "Gagal membuat folder save (%d)" % mk_err}

	var tmp_path: String = target_path + ".tmp"
	var tmp_abs: String = ProjectSettings.globalize_path(tmp_path)
	var target_abs: String = ProjectSettings.globalize_path(target_path)
	var bak_abs: String = target_abs + ".bak"

	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "Gagal membuka file sementara"}
	var payload: String = JSON.stringify(state)
	f.store_string(payload)
	f.flush()
	var write_err: Error = f.get_error()
	f.close()
	if write_err != OK:
		DirAccess.remove_absolute(tmp_abs)
		return {"ok": false, "error": "Gagal menulis file sementara (%d)" % write_err}

	var ren_err: Error = DirAccess.rename_absolute(tmp_abs, target_abs)
	if ren_err != OK and FileAccess.file_exists(target_path):
		# Safe Windows replace: move existing save to .bak, promote .tmp, then delete .bak (or restore on error).
		if FileAccess.file_exists(target_path + ".bak"):
			DirAccess.remove_absolute(bak_abs)
		var bak_err: Error = DirAccess.rename_absolute(target_abs, bak_abs)
		if bak_err == OK:
			ren_err = DirAccess.rename_absolute(tmp_abs, target_abs)
			if ren_err == OK:
				DirAccess.remove_absolute(bak_abs)
			else:
				DirAccess.rename_absolute(bak_abs, target_abs)
	if ren_err != OK:
		return {"ok": false, "error": "Gagal mengganti file save (%d)" % ren_err}
	return {"ok": true, "error": ""}


static func load_world(path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	var target_path: String = path if path != "" else DEFAULT_SAVE_PATH
	if not FileAccess.file_exists(target_path):
		return {"ok": false, "data": {}, "error": "File save tidak ditemukan."}
	var f := FileAccess.open(target_path, FileAccess.READ)
	if f == null:
		return {"ok": false, "data": {}, "error": "Gagal membaca file save."}
	var raw: String = f.get_as_text()
	f.close()

	var parser := JSON.new()
	if parser.parse(raw) != OK:
		return {"ok": false, "data": {}, "error": "File save rusak (bukan JSON valid)."}
	var parsed: Variant = parser.data
	if not (parsed is Dictionary):
		return {"ok": false, "data": {}, "error": "File save rusak (format tidak valid)."}
	var data: Dictionary = parsed
	if _safe_int(data.get("version", -1), -1) != SAVE_VERSION:
		return {"ok": false, "data": {}, "error": "Versi save tidak didukung."}
	return {"ok": true, "data": data, "error": ""}


static func _vec3_to_arr(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


static func _arr_to_vec3(v: Variant, fallback: Vector3) -> Vector3:
	if v is Array and v.size() == 3 and _is_num(v[0]) and _is_num(v[1]) and _is_num(v[2]):
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	return fallback


static func build_state_dict(refs: Dictionary) -> Dictionary:
	var cm: Node = refs.get("chunk_manager", null)
	var inv: Node = refs.get("inventory", null)
	var sk: Node = refs.get("skill_system", null)
	var surv: Node = refs.get("survival_stats", null)
	var dn: Node = refs.get("day_night", null)
	var wx: Node = refs.get("weather_system", null)
	var player: Node = refs.get("player_body", null)
	var audio: Node = refs.get("audio_manager", null)
	var stations: Node = refs.get("station_store", null)
	var drops_mgr: Node = refs.get("dropped_item_manager", null)
	var mobs_mgr: Node = refs.get("mob_manager", null)
	var meta_store: Node = refs.get("block_meta_store", null)
	var crops_mgr: Node = refs.get("crop_manager", null)
	var station_data: Dictionary = stations.to_dict() if (stations != null and stations.has_method("to_dict")) else {"chests": {}, "furnaces": {}}

	var ppos: Vector3 = refs.get("player_pos", player.position if player != null else Vector3(8.5, 32.0, 8.5))
	var pyaw: float = float(refs.get("player_yaw", player.rotation.y if player != null else 0.0))
	var ppitch: float = float(refs.get("player_pitch", _safe_float(player.get("_pitch"), 0.0) if player != null else 0.0))
	var sp: Vector3 = refs.get("spawn_point", player.get("_spawn_point") if (player != null and player.get("_spawn_point") is Vector3) else Vector3(8.5, 32.0, 8.5))

	var audio_vol: float = float(refs.get("audio_volume", float(audio.master_volume) if audio != null else 0.8))
	var audio_muted: bool = bool(refs.get("audio_muted", bool(audio.muted) if audio != null else false))

	var state: Dictionary = {
		"version": SAVE_VERSION,
		"world_seed": int(cm.world_seed) if cm != null else 1337,
		"render_distance": int(cm.render_distance) if cm != null else 5,
		"time_of_day": float(dn.time_of_day) if dn != null else 0.28,
		"day_count": int(dn.day_count) if dn != null else 1,
		"weather": {
			"raining": bool(wx.is_raining()) if wx != null else false,
			"rain_intensity": float(wx.rain_intensity) if wx != null else 0.0,
		},
		"audio": {
			"volume": clampf(audio_vol, 0.0, 1.0),
			"muted": audio_muted,
		},
		"player": {
			"pos": _vec3_to_arr(ppos),
			"yaw": pyaw,
			"pitch": ppitch,
			"spawn_point": _vec3_to_arr(sp),
			"stats": surv.to_dict() if (surv != null and surv.has_method("to_dict")) else {},
			"inventory": inv.to_dict() if (inv != null and inv.has_method("to_dict")) else {},
			"skills": sk.to_dict() if (sk != null and sk.has_method("to_dict")) else {},
		},
		"deltas": cm.get_delta_snapshot() if (cm != null and cm.has_method("get_delta_snapshot")) else {},
		"campfires": cm.get_campfire_snapshot() if (cm != null and cm.has_method("get_campfire_snapshot")) else [],
		"chests": station_data.get("chests", {}),
		"furnaces": station_data.get("furnaces", {}),
	}
	if cm != null and cm.has_method("get_bed_spawn_snapshot"):
		state["bed_spawn"] = cm.get_bed_spawn_snapshot()
	if drops_mgr != null and drops_mgr.has_method("to_dict"):
		state["drops"] = drops_mgr.to_dict()
	if mobs_mgr != null and mobs_mgr.has_method("to_dict"):
		state["mobs"] = mobs_mgr.to_dict()
	if meta_store != null and meta_store.has_method("to_dict"):
		state["block_meta"] = meta_store.to_dict()
	if crops_mgr != null and crops_mgr.has_method("to_dict"):
		state["crops"] = crops_mgr.to_dict()
	return state


static func apply_state_dict(state: Dictionary, refs: Dictionary) -> bool:
	if _safe_int(state.get("version", -1), -1) != SAVE_VERSION:
		return false
	var cm: Node = refs.get("chunk_manager", null)
	var phys: Node = refs.get("block_physics", null)
	var inv: Node = refs.get("inventory", null)
	var sk: Node = refs.get("skill_system", null)
	var surv: Node = refs.get("survival_stats", null)
	var dn: Node = refs.get("day_night", null)
	var wx: Node = refs.get("weather_system", null)
	var player: Node = refs.get("player_body", null)
	var audio: Node = refs.get("audio_manager", null)
	var stations: Node = refs.get("station_store", null)
	var drops_mgr: Node = refs.get("dropped_item_manager", null)
	var mobs_mgr: Node = refs.get("mob_manager", null)
	var meta_store: Node = refs.get("block_meta_store", null)
	var crops_mgr: Node = refs.get("crop_manager", null)

	if phys != null and phys.has_method("clear_queues"):
		phys.clear_queues()

	var new_seed: int = _safe_int(state.get("world_seed", 1337), 1337)
	var deltas: Dictionary = state.get("deltas", {}) if state.get("deltas", {}) is Dictionary else {}
	var campfires: Array = state.get("campfires", []) if state.get("campfires", []) is Array else []
	if cm != null:
		if cm.has_method("reset_world"):
			cm.reset_world(new_seed, deltas, campfires)
		if cm.has_method("set_bed_spawn_from_snapshot"):
			cm.set_bed_spawn_from_snapshot(state.get("bed_spawn", []))
		if cm.has_method("set_render_distance"):
			cm.set_render_distance(_safe_int(state.get("render_distance", 5), 5))

	if meta_store != null:
		if state.has("block_meta") and meta_store.has_method("from_dict"):
			meta_store.from_dict(state.get("block_meta", {}))
		elif meta_store.has_method("clear_all"):
			meta_store.clear_all()
	if crops_mgr != null:
		if state.has("crops") and crops_mgr.has_method("from_dict"):
			crops_mgr.from_dict(state.get("crops", {}))
		elif crops_mgr.has_method("reset_all"):
			crops_mgr.reset_all()

	if stations != null:
		if stations.has_method("from_dict"):
			stations.from_dict({
				"chests": state.get("chests", {}) if state.get("chests", {}) is Dictionary else {},
				"furnaces": state.get("furnaces", {}) if state.get("furnaces", {}) is Dictionary else {},
			})
		elif stations.has_method("clear_all"):
			stations.clear_all()

	if dn != null:
		dn.time_of_day = fposmod(_safe_float(state.get("time_of_day", 0.28), 0.28), 1.0)
		dn.day_count = maxi(1, _safe_int(state.get("day_count", 1), 1))
		if dn.has_method("_apply_atmosphere"):
			dn._apply_atmosphere()

	if wx != null and state.get("weather", {}) is Dictionary:
		var wd: Dictionary = state["weather"]
		wx.set_raining(bool(wd.get("raining", false)))
		wx.rain_intensity = clampf(_safe_float(wd.get("rain_intensity", 0.0), 0.0), 0.0, 1.0)

	if audio != null and state.get("audio", {}) is Dictionary:
		var ad: Dictionary = state["audio"]
		if audio.has_method("set_volume"):
			audio.set_volume(_safe_float(ad.get("volume", 0.8), 0.8))
		if audio.has_method("set_muted"):
			audio.set_muted(bool(ad.get("muted", false)))

	var pdata: Dictionary = state.get("player", {}) if state.get("player", {}) is Dictionary else {}
	if inv != null and inv.has_method("from_dict") and pdata.get("inventory", {}) is Dictionary:
		inv.from_dict(pdata["inventory"])
	if sk != null and sk.has_method("from_dict") and pdata.get("skills", {}) is Dictionary:
		sk.from_dict(pdata["skills"])
	if surv != null and surv.has_method("from_dict") and pdata.get("stats", {}) is Dictionary:
		surv.from_dict(pdata["stats"])
		if inv != null:
			surv.set_creative_mode(bool(inv.creative_mode))

	if player != null:
		var sp: Vector3 = _arr_to_vec3(pdata.get("spawn_point", null), Vector3(8.5, 32.0, 8.5))
		var ppos: Vector3 = _arr_to_vec3(pdata.get("pos", null), sp)
		if cm != null and cm.has_method("ensure_chunk_collision_at"):
			cm.ensure_chunk_collision_at(ppos)
			cm.viewer = player
		player.set("_spawn_point", sp)
		player.position = ppos
		player.velocity = Vector3.ZERO
		player.rotation.y = _safe_float(pdata.get("yaw", 0.0), 0.0)
		var pitch_val: float = clampf(_safe_float(pdata.get("pitch", 0.0), 0.0), deg_to_rad(-88.0), deg_to_rad(88.0))
		player.set("_pitch", pitch_val)
		if player.get("camera") != null:
			player.get("camera").rotation.x = pitch_val
		if "is_dead" in player:
			player.set("is_dead", false)
		if player.has_method("reset_env_cache"):
			player.reset_env_cache()
		player.set("_ready_for_physics", true)

	if drops_mgr != null:
		var drops_raw: Variant = state.get("drops", [])
		var drops_arr: Array = drops_raw if drops_raw is Array else []
		if drops_mgr.has_method("from_dict"):
			drops_mgr.from_dict(drops_arr)
		elif drops_mgr.has_method("reset_all"):
			drops_mgr.reset_all()
	if mobs_mgr != null:
		if state.has("mobs") and mobs_mgr.has_method("from_dict"):
			mobs_mgr.from_dict(state.get("mobs", []))
		elif mobs_mgr.has_method("reset_all"):
			mobs_mgr.reset_all()
	return true
