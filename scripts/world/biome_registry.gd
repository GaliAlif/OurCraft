class_name BiomeRegistry
extends RefCounted

const HUTAN_TROPIS: int = 0
const RAWA_BAMBU: int = 1
const GUNUNG_BERAPI: int = 2
const SAVANA_SAWAH: int = 3


static func get_biome_name_id(biome_id: int) -> String:
	match biome_id:
		HUTAN_TROPIS: return "Hutan Tropis & Pantai"
		RAWA_BAMBU: return "Rawa / Hutan Bambu"
		GUNUNG_BERAPI: return "Pegunungan / Gunung Berapi"
		SAVANA_SAWAH: return "Savana / Dataran Sawah"
		_: return "Tidak Dikenal"
