class_name ItemCatalog
extends RefCounted

const _Blocks := preload("res://scripts/core/block_registry.gd")

# Non-block gear IDs (100..145), weapon/shield IDs (150..154), and material/meat IDs (201..212) never collide with voxel PackedByteArray IDs (0..46).
const BELIUNG_KASAR: int = 100
const BELIUNG_BAMBU: int = 101
const BELIUNG_BATU: int = 102
const BELIUNG_TEMBAGA: int = 103
const BELIUNG_BESI: int = 104
const BELIUNG_PUSAKA: int = 105
const BELIUNG_KAYU: int = 106

const KAPAK_KASAR: int = 110
const KAPAK_BAMBU: int = 111
const KAPAK_BATU: int = 112
const KAPAK_TEMBAGA: int = 113
const KAPAK_BESI: int = 114
const KAPAK_PUSAKA: int = 115
const KAPAK_KAYU: int = 116

const CAPING: int = 121
const TOPI_VULKANIK: int = 122

const BAJU_TENUN: int = 131
const ZIRAH_VULKANIK: int = 132

const SEKOP_KAYU: int = 140
const SEKOP_BAMBU: int = 141
const SEKOP_BATU: int = 142
const SEKOP_TEMBAGA: int = 143
const SEKOP_BESI: int = 144
const SEKOP_PUSAKA: int = 145

const TOMBAK_KAYU: int = 150
const TOMBAK_BATU: int = 151
const TOMBAK_BESI: int = 152
const KERIS_PUSAKA: int = 153
const PERISAI_KAYU: int = 154

const CANGKUL_KAYU: int = 165
const CANGKUL_BATU: int = 166
const CANGKUL_TEMBAGA: int = 167
const CANGKUL_BESI: int = 168

const TONGKAT: int = 201
const SERAT_ALAM: int = 202
const TALI_SERAT: int = 203
const BATANGAN_TEMBAGA: int = 204
const BATANGAN_BESI: int = 205
const TABUNG_AIR: int = 206
const TABUNG_AIR_ISI: int = 207
const DAGING_MENTAH: int = 208
const DAGING_PANGGANG: int = 209
const KULIT_HEWAN: int = 210
const BULU_UNGGAS: int = 211
const ESENSI_BARA: int = 212
const BIBIT_PADI: int = 214
const EMBER_BESI: int = 215
const EMBER_AIR: int = 216
const EMBER_LAVA: int = 217

const RARITY_BIASA: int = 0
const RARITY_LANGKA: int = 1
const RARITY_PUSAKA: int = 2

const PASSIVE_NONE: int = 0
const PASSIVE_KAPAK_RIMBA: int = 1
const PASSIVE_BELIUNG_BARA: int = 2
const PASSIVE_RINGAN_TANGAN: int = 3
const PASSIVE_SENTOSA: int = 4


static func is_gear(item_id: int) -> bool:
	return get_equip_slot(item_id) != ""


static func is_weapon(item_id: int) -> bool:
	return item_id >= TOMBAK_KAYU and item_id <= KERIS_PUSAKA


static func is_shield(item_id: int) -> bool:
	return item_id == PERISAI_KAYU


static func is_hoe(item_id: int) -> bool:
	return item_id >= CANGKUL_KAYU and item_id <= CANGKUL_BESI


static func is_bucket(item_id: int) -> bool:
	return item_id >= EMBER_BESI and item_id <= EMBER_LAVA


static func get_weapon_damage(item_id: int) -> float:
	match item_id:
		TOMBAK_KAYU: return 9.0
		TOMBAK_BATU: return 13.0
		TOMBAK_BESI: return 19.0
		KERIS_PUSAKA: return 26.0
		KAPAK_KASAR: return 6.0
		KAPAK_KAYU: return 7.0
		KAPAK_BAMBU: return 7.5
		KAPAK_BATU: return 9.0
		KAPAK_TEMBAGA: return 11.0
		KAPAK_BESI: return 13.0
		KAPAK_PUSAKA: return 15.0
		_: return 4.0


static func is_edible_item(item_id: int) -> bool:
	return item_id == DAGING_MENTAH or item_id == DAGING_PANGGANG


static func get_item_hunger(item_id: int) -> float:
	match item_id:
		DAGING_MENTAH: return 14.0
		DAGING_PANGGANG: return 48.0
		_: return 0.0


static func get_item_thirst(item_id: int) -> float:
	if item_id == DAGING_PANGGANG:
		return 4.0
	return 0.0


static func get_equip_slot(item_id: int) -> String:
	match item_id:
		BELIUNG_KASAR, BELIUNG_KAYU, BELIUNG_BAMBU, BELIUNG_BATU, BELIUNG_TEMBAGA, BELIUNG_BESI, BELIUNG_PUSAKA:
			return "pickaxe"
		KAPAK_KASAR, KAPAK_KAYU, KAPAK_BAMBU, KAPAK_BATU, KAPAK_TEMBAGA, KAPAK_BESI, KAPAK_PUSAKA:
			return "axe"
		SEKOP_KAYU, SEKOP_BAMBU, SEKOP_BATU, SEKOP_TEMBAGA, SEKOP_BESI, SEKOP_PUSAKA:
			return "shovel"
		CAPING, TOPI_VULKANIK:
			return "head"
		BAJU_TENUN, ZIRAH_VULKANIK:
			return "body"
		_:
			return ""


static func get_tier(item_id: int) -> int:
	match item_id:
		BELIUNG_KASAR, BELIUNG_KAYU, BELIUNG_BAMBU, KAPAK_KASAR, KAPAK_KAYU, KAPAK_BAMBU, SEKOP_KAYU, SEKOP_BAMBU, CAPING, BAJU_TENUN:
			return 1
		BELIUNG_BATU, KAPAK_BATU, SEKOP_BATU:
			return 2
		BELIUNG_TEMBAGA, KAPAK_TEMBAGA, SEKOP_TEMBAGA, TOPI_VULKANIK:
			return 3
		BELIUNG_BESI, KAPAK_BESI, SEKOP_BESI, ZIRAH_VULKANIK:
			return 4
		BELIUNG_PUSAKA, KAPAK_PUSAKA, SEKOP_PUSAKA:
			return 5
		_:
			return 0


static func get_base_speed_mult(item_id: int) -> float:
	match item_id:
		BELIUNG_KASAR, KAPAK_KASAR: return 1.15
		BELIUNG_KAYU, KAPAK_KAYU, SEKOP_KAYU: return 1.35
		BELIUNG_BAMBU, KAPAK_BAMBU, SEKOP_BAMBU: return 1.45
		BELIUNG_BATU, KAPAK_BATU, SEKOP_BATU: return 1.95
		BELIUNG_TEMBAGA, KAPAK_TEMBAGA, SEKOP_TEMBAGA: return 2.55
		BELIUNG_BESI, KAPAK_BESI, SEKOP_BESI: return 3.35
		BELIUNG_PUSAKA, KAPAK_PUSAKA, SEKOP_PUSAKA: return 4.30
		_: return 1.0


static func get_max_stack(item_id: int) -> int:
	if is_gear(item_id) or is_weapon(item_id) or is_shield(item_id) or is_hoe(item_id) or is_bucket(item_id) or item_id == TABUNG_AIR or item_id == TABUNG_AIR_ISI:
		return 1
	return 64


static func is_valid_item_id(item_id: int) -> bool:
	return (
		(item_id > _Blocks.UDARA and item_id <= _Blocks.MAX_BLOCK_ID)
		or is_gear(item_id)
		or is_weapon(item_id)
		or is_shield(item_id)
		or is_hoe(item_id)
		or is_bucket(item_id)
		or item_id == BIBIT_PADI
		or (item_id >= TONGKAT and item_id <= ESENSI_BARA)
	)


static func get_item_name(item_id: int) -> String:
	match item_id:
		BELIUNG_KASAR: return "Beliung Batu Kasar"
		BELIUNG_KAYU: return "Beliung Kayu"
		BELIUNG_BAMBU: return "Beliung Bambu"
		BELIUNG_BATU: return "Beliung Batu"
		BELIUNG_TEMBAGA: return "Beliung Tembaga"
		BELIUNG_BESI: return "Beliung Besi"
		BELIUNG_PUSAKA: return "Beliung Pusaka"
		KAPAK_KASAR: return "Kapak Batu Kasar"
		KAPAK_KAYU: return "Kapak Kayu"
		KAPAK_BAMBU: return "Kapak Bambu"
		KAPAK_BATU: return "Kapak Batu"
		KAPAK_TEMBAGA: return "Kapak Tembaga"
		KAPAK_BESI: return "Kapak Besi"
		KAPAK_PUSAKA: return "Kapak Pusaka"
		SEKOP_KAYU: return "Sekop Kayu"
		SEKOP_BAMBU: return "Sekop Bambu"
		SEKOP_BATU: return "Sekop Batu"
		SEKOP_TEMBAGA: return "Sekop Tembaga"
		SEKOP_BESI: return "Sekop Besi"
		SEKOP_PUSAKA: return "Sekop Pusaka"
		CAPING: return "Caping"
		TOPI_VULKANIK: return "Topi Vulkanik"
		BAJU_TENUN: return "Baju Tenun"
		ZIRAH_VULKANIK: return "Zirah Vulkanik"
		TONGKAT: return "Tongkat"
		SERAT_ALAM: return "Serat Alam"
		TALI_SERAT: return "Tali Serat"
		BATANGAN_TEMBAGA: return "Batangan Tembaga"
		BATANGAN_BESI: return "Batangan Besi"
		TABUNG_AIR: return "Tabung Air"
		TABUNG_AIR_ISI: return "Tabung Air (Isi)"
		TOMBAK_KAYU: return "Tombak Kayu"
		TOMBAK_BATU: return "Tombak Batu"
		TOMBAK_BESI: return "Tombak Besi"
		KERIS_PUSAKA: return "Keris Pusaka"
		PERISAI_KAYU: return "Perisai Kayu"
		DAGING_MENTAH: return "Daging Mentah"
		DAGING_PANGGANG: return "Daging Panggang"
		KULIT_HEWAN: return "Kulit Hewan"
		BULU_UNGGAS: return "Bulu Unggas"
		ESENSI_BARA: return "Esensi Bara"
		CANGKUL_KAYU: return "Cangkul Kayu"
		CANGKUL_BATU: return "Cangkul Batu"
		CANGKUL_TEMBAGA: return "Cangkul Tembaga"
		CANGKUL_BESI: return "Cangkul Besi"
		BIBIT_PADI: return "Bibit Padi"
		EMBER_BESI: return "Ember Besi"
		EMBER_AIR: return "Ember Air"
		EMBER_LAVA: return "Ember Lava"
		_: return _Blocks.get_name_id(item_id)


static func get_rarity_name(rarity: int) -> String:
	match rarity:
		RARITY_LANGKA: return "Langka"
		RARITY_PUSAKA: return "Pusaka"
		_: return "Biasa"


static func get_rarity_badge(rarity: int) -> String:
	match rarity:
		RARITY_LANGKA: return "[L]"
		RARITY_PUSAKA: return "[P]"
		_: return "[B]"


static func get_rarity_color(rarity: int) -> Color:
	match rarity:
		RARITY_LANGKA: return Color(0.36, 0.78, 1.0, 1.0)
		RARITY_PUSAKA: return Color(1.0, 0.78, 0.24, 1.0)
		_: return Color(0.88, 0.88, 0.84, 1.0)


static func get_rarity_mult(rarity: int) -> float:
	match rarity:
		RARITY_LANGKA: return 1.18
		RARITY_PUSAKA: return 1.38
		_: return 1.0


static func get_passive_name(passive_id: int) -> String:
	match passive_id:
		PASSIVE_KAPAK_RIMBA: return "Kapak Rimba"
		PASSIVE_BELIUNG_BARA: return "Beliung Bara"
		PASSIVE_RINGAN_TANGAN: return "Ringan Tangan"
		PASSIVE_SENTOSA: return "Sentosa"
		_: return ""


static func get_passive_desc(passive_id: int) -> String:
	match passive_id:
		PASSIVE_KAPAK_RIMBA: return "-20% stamina tebang & +18% bonus kayu"
		PASSIVE_BELIUNG_BARA: return "Tahan panas +6 & +20% bonus bijih"
		PASSIVE_RINGAN_TANGAN: return "+15% kecepatan gali/tebang"
		PASSIVE_SENTOSA: return "-10% laju lapar & haus"
		_: return "-"


static func get_display_name(item_id: int, rarity: int = 0) -> String:
	var base: String = get_item_name(item_id)
	if not is_gear(item_id):
		return base
	return "%s (%s)" % [base, get_rarity_name(rarity)]


static func get_armor_stats(item_id: int) -> Dictionary:
	match item_id:
		CAPING:
			return {"cold_protect": 0.0, "heat_protect": 6.0, "rain_protect": 0.75, "lava_dmg_mult": 1.0, "combat_dmg_mult": 0.95}
		TOPI_VULKANIK:
			return {"cold_protect": 2.0, "heat_protect": 12.0, "rain_protect": 0.45, "lava_dmg_mult": 0.85, "combat_dmg_mult": 0.85}
		BAJU_TENUN:
			return {"cold_protect": 14.0, "heat_protect": 0.0, "rain_protect": 0.35, "lava_dmg_mult": 1.0, "combat_dmg_mult": 0.90}
		ZIRAH_VULKANIK:
			return {"cold_protect": 6.0, "heat_protect": 18.0, "rain_protect": 0.25, "lava_dmg_mult": 0.55, "combat_dmg_mult": 0.72}
		_:
			return {"cold_protect": 0.0, "heat_protect": 0.0, "rain_protect": 0.0, "lava_dmg_mult": 1.0, "combat_dmg_mult": 1.0}


static func all_gear_ids() -> Array[int]:
	return [
		BELIUNG_KASAR, BELIUNG_KAYU,
		BELIUNG_BAMBU, BELIUNG_BATU, BELIUNG_TEMBAGA, BELIUNG_BESI, BELIUNG_PUSAKA,
		KAPAK_KASAR, KAPAK_KAYU,
		KAPAK_BAMBU, KAPAK_BATU, KAPAK_TEMBAGA, KAPAK_BESI, KAPAK_PUSAKA,
		SEKOP_KAYU, SEKOP_BAMBU, SEKOP_BATU, SEKOP_TEMBAGA, SEKOP_BESI, SEKOP_PUSAKA,
		CAPING, TOPI_VULKANIK,
		BAJU_TENUN, ZIRAH_VULKANIK,
	]


static func all_non_block_items() -> Array[int]:
	return [
		TONGKAT, SERAT_ALAM, TALI_SERAT,
		BATANGAN_TEMBAGA, BATANGAN_BESI,
		TABUNG_AIR, TABUNG_AIR_ISI,
		DAGING_MENTAH, DAGING_PANGGANG, KULIT_HEWAN, BULU_UNGGAS, ESENSI_BARA,
		TOMBAK_KAYU, TOMBAK_BATU, TOMBAK_BESI, KERIS_PUSAKA, PERISAI_KAYU,
		CANGKUL_KAYU, CANGKUL_BATU, CANGKUL_TEMBAGA, CANGKUL_BESI,
		BIBIT_PADI, EMBER_BESI, EMBER_AIR, EMBER_LAVA,
	]
