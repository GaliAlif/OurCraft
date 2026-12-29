class_name MobRegistry
extends RefCounted

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Items := preload("res://scripts/core/item_catalog.gd")
const _Biomes := preload("res://scripts/world/biome_registry.gd")

const AYAM_HUTAN: int = 1
const BABI_HUTAN: int = 2
const HANTU_RIMBA: int = 3
const BARA_API: int = 4


static func is_valid_kind(kind: int) -> bool:
	return kind >= AYAM_HUTAN and kind <= BARA_API


static func all_kinds() -> Array[int]:
	return [AYAM_HUTAN, BABI_HUTAN, HANTU_RIMBA, BARA_API]


static func get_spec(kind: int) -> Dictionary:
	match kind:
		AYAM_HUTAN:
			return {
				"kind": AYAM_HUTAN,
				"name": "Ayam Hutan",
				"hp": 12.0,
				"speed": 2.4,
				"flee_speed": 4.2,
				"damage": 0.0,
				"attack_range": 0.0,
				"aggro_range": 0.0,
				"hostile": false,
				"burns_in_daylight": false,
				"fire_immune": false,
				"half_extents": Vector3(0.32, 0.42, 0.32),
				"biomes": [_Biomes.HUTAN_TROPIS, _Biomes.SAVANA_SAWAH, _Biomes.RAWA_BAMBU],
				"drops": [
					{"item_id": _Items.DAGING_MENTAH, "min": 1, "max": 1},
					{"item_id": _Items.BULU_UNGGAS, "min": 1, "max": 2},
				],
				"body_color": Color(0.84, 0.46, 0.16),
				"accent_color": Color(0.88, 0.18, 0.14),
			}
		BABI_HUTAN:
			return {
				"kind": BABI_HUTAN,
				"name": "Babi Hutan",
				"hp": 24.0,
				"speed": 2.2,
				"flee_speed": 4.0,
				"damage": 0.0,
				"attack_range": 0.0,
				"aggro_range": 0.0,
				"hostile": false,
				"burns_in_daylight": false,
				"fire_immune": false,
				"half_extents": Vector3(0.45, 0.50, 0.45),
				"biomes": [_Biomes.HUTAN_TROPIS, _Biomes.SAVANA_SAWAH, _Biomes.RAWA_BAMBU],
				"drops": [
					{"item_id": _Items.DAGING_MENTAH, "min": 1, "max": 2},
					{"item_id": _Items.KULIT_HEWAN, "min": 1, "max": 1},
				],
				"body_color": Color(0.42, 0.30, 0.22),
				"accent_color": Color(0.76, 0.68, 0.56),
			}
		HANTU_RIMBA:
			return {
				"kind": HANTU_RIMBA,
				"name": "Hantu Rimba",
				"hp": 36.0,
				"speed": 3.1,
				"flee_speed": 3.1,
				"damage": 12.0,
				"attack_range": 1.8,
				"aggro_range": 14.0,
				"hostile": true,
				"burns_in_daylight": true,
				"fire_immune": false,
				"half_extents": Vector3(0.38, 0.90, 0.38),
				"biomes": [_Biomes.HUTAN_TROPIS, _Biomes.RAWA_BAMBU, _Biomes.SAVANA_SAWAH],
				"drops": [
					{"item_id": _Blocks.BLOK_TULANG, "min": 1, "max": 1},
					{"item_id": _Items.SERAT_ALAM, "min": 1, "max": 1},
				],
				"body_color": Color(0.18, 0.36, 0.26),
				"accent_color": Color(0.68, 0.94, 0.54),
			}
		BARA_API:
			return {
				"kind": BARA_API,
				"name": "Bara Api",
				"hp": 48.0,
				"speed": 3.4,
				"flee_speed": 3.4,
				"damage": 16.0,
				"attack_range": 2.0,
				"aggro_range": 16.0,
				"hostile": true,
				"burns_in_daylight": false,
				"fire_immune": true,
				"half_extents": Vector3(0.42, 0.95, 0.42),
				"biomes": [_Biomes.GUNUNG_BERAPI, _Biomes.HUTAN_TROPIS, _Biomes.RAWA_BAMBU, _Biomes.SAVANA_SAWAH],
				"drops": [
					{"item_id": _Items.ESENSI_BARA, "min": 1, "max": 1},
					{"item_id": _Blocks.BATU_BARA, "min": 1, "max": 2},
				],
				"body_color": Color(0.24, 0.14, 0.12),
				"accent_color": Color(0.98, 0.44, 0.10),
			}
		_:
			return {}
