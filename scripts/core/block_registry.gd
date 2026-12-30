class_name BlockRegistry
extends RefCounted

# Empty space is UDARA (0); water is AIR (6). Never confuse the two.
const UDARA: int = 0
const BATU_DASAR: int = 1
const BATU: int = 2
const TANAH: int = 3
const RUMPUT: int = 4
const PASIR: int = 5
const AIR: int = 6
const KAYU_TROPIS: int = 7
const DAUN_TROPIS: int = 8
const PAPAN_KAYU: int = 9
const KERIKIL: int = 10
const KAYU_KELAPA: int = 11
const DAUN_KELAPA: int = 12
const BUAH_KELAPA: int = 13
const RUMPUT_RAWA: int = 14
const LUMPUR: int = 15
const TANAH_LIAT: int = 16
const BAMBU: int = 17
const BATU_VULKANIK: int = 18
const ABU_VULKANIK: int = 19
const OBSIDIAN: int = 20
const LAVA: int = 21
const BATU_BARA: int = 22
const BIJIH_TEMBAGA: int = 23
const BIJIH_BESI: int = 24
const BATU_PUSAKA: int = 25
const RUMPUT_KERING: int = 26
const TANAH_SUBUR: int = 27
const PADI_LIAR: int = 28
const KAYU_AKASIA: int = 29
const DAUN_AKASIA: int = 30
const API_UNGGUN: int = 31
const NASI_PANGGANG: int = 32
const MEJA_TEMPA: int = 33
const OBOR_BAMBU: int = 34
const PETI_KAYU: int = 35
const TUNGKU: int = 36
const BATA_TANAH_LIAT: int = 37
const BATU_CANDI: int = 38
const DINDING_BILIK: int = 39
const ATAP_RUMBIA: int = 40
const KACA: int = 41
const PAPAN_KELAPA: int = 42
const PAPAN_AKASIA: int = 43
const SEMAK_KERING: int = 44
const TIKAR_TIDUR: int = 45
const BLOK_TULANG: int = 46
const PINTU_KAYU: int = 47
const TANGGA_BAMBU: int = 48
const PAGAR_KAYU: int = 49
const LEMPENG_KAYU: int = 50
const LEMPENG_BATU: int = 51
const TANGGA_BLOK: int = 52
const TANAH_GARAPAN: int = 53
const TANAH_GARAPAN_BASAH: int = 54
const PADI_1: int = 55
const PADI_2: int = 56
const PADI_3: int = 57
const BIBIT_POHON: int = 58
const MAX_BLOCK_ID: int = 58

const TOOL_NONE: int = 0
const TOOL_PICKAXE: int = 1
const TOOL_AXE: int = 2
const TOOL_SHOVEL: int = 3

const GRID_COLS: int = 8
const GRID_ROWS: int = 16
const TILE_INNER: int = 16
const TILE_PAD: int = 1
const SLOT_SIZE: int = 18
const ATLAS_W: int = 144
const ATLAS_H: int = 288


static func get_name_id(block_id: int) -> String:
	match block_id:
		UDARA: return "Udara"
		BATU_DASAR: return "Batu Dasar"
		BATU: return "Batu"
		TANAH: return "Tanah"
		RUMPUT: return "Rumput"
		PASIR: return "Pasir"
		AIR: return "Air"
		KAYU_TROPIS: return "Kayu Tropis"
		DAUN_TROPIS: return "Daun Tropis"
		PAPAN_KAYU: return "Papan Kayu"
		KERIKIL: return "Kerikil"
		KAYU_KELAPA: return "Kayu Kelapa"
		DAUN_KELAPA: return "Daun Kelapa"
		BUAH_KELAPA: return "Buah Kelapa"
		RUMPUT_RAWA: return "Rumput Rawa"
		LUMPUR: return "Lumpur"
		TANAH_LIAT: return "Tanah Liat"
		BAMBU: return "Bambu"
		BATU_VULKANIK: return "Batu Vulkanik"
		ABU_VULKANIK: return "Abu Vulkanik"
		OBSIDIAN: return "Obsidian"
		LAVA: return "Lava"
		BATU_BARA: return "Batu Bara"
		BIJIH_TEMBAGA: return "Bijih Tembaga"
		BIJIH_BESI: return "Bijih Besi"
		BATU_PUSAKA: return "Batu Pusaka"
		RUMPUT_KERING: return "Rumput Kering"
		TANAH_SUBUR: return "Tanah Subur"
		PADI_LIAR: return "Padi Liar"
		KAYU_AKASIA: return "Kayu Akasia"
		DAUN_AKASIA: return "Daun Akasia"
		API_UNGGUN: return "Api Unggun"
		NASI_PANGGANG: return "Nasi Panggang"
		MEJA_TEMPA: return "Meja Tempa"
		OBOR_BAMBU: return "Obor Bambu"
		PETI_KAYU: return "Peti Kayu"
		TUNGKU: return "Tungku"
		BATA_TANAH_LIAT: return "Bata Tanah Liat"
		BATU_CANDI: return "Batu Candi"
		DINDING_BILIK: return "Dinding Bilik"
		ATAP_RUMBIA: return "Atap Rumbia"
		KACA: return "Kaca"
		PAPAN_KELAPA: return "Papan Kelapa"
		PAPAN_AKASIA: return "Papan Akasia"
		SEMAK_KERING: return "Semak Kering"
		TIKAR_TIDUR: return "Tikar Tidur"
		BLOK_TULANG: return "Blok Tulang"
		PINTU_KAYU: return "Pintu Kayu"
		TANGGA_BAMBU: return "Tangga Bambu"
		PAGAR_KAYU: return "Pagar Kayu"
		LEMPENG_KAYU: return "Lempeng Kayu"
		LEMPENG_BATU: return "Lempeng Batu"
		TANGGA_BLOK: return "Tangga Blok"
		TANAH_GARAPAN: return "Tanah Garapan"
		TANAH_GARAPAN_BASAH: return "Tanah Garapan Basah"
		PADI_1: return "Padi Muda"
		PADI_2: return "Padi Tumbuh"
		PADI_3: return "Padi Matang"
		BIBIT_POHON: return "Bibit Pohon"
		_: return "Tidak Dikenal"


static func is_cross_plant(block_id: int) -> bool:
	return (
		block_id == BAMBU
		or block_id == PADI_LIAR
		or block_id == SEMAK_KERING
		or block_id == OBOR_BAMBU
		or block_id == PADI_1
		or block_id == PADI_2
		or block_id == PADI_3
		or block_id == BIBIT_POHON
	)


static func is_non_cube_solid(block_id: int) -> bool:
	return (
		block_id == PINTU_KAYU
		or block_id == PAGAR_KAYU
		or block_id == LEMPENG_KAYU
		or block_id == LEMPENG_BATU
		or block_id == TANGGA_BLOK
	)


static func is_climbable(block_id: int) -> bool:
	return block_id == TANGGA_BAMBU


static func is_crop(block_id: int) -> bool:
	return block_id == PADI_1 or block_id == PADI_2 or block_id == PADI_3 or block_id == BIBIT_POHON


static func is_farmland(block_id: int) -> bool:
	return block_id == TANAH_GARAPAN or block_id == TANAH_GARAPAN_BASAH


static func is_washable_plant(block_id: int) -> bool:
	return (
		block_id == BAMBU
		or block_id == PADI_LIAR
		or block_id == SEMAK_KERING
		or block_id == OBOR_BAMBU
		or is_crop(block_id)
	)


static func is_liquid(block_id: int) -> bool:
	return block_id == AIR or block_id == LAVA


static func is_emissive(block_id: int) -> bool:
	return block_id == LAVA or block_id == API_UNGGUN


static func is_emissive_cutout(block_id: int) -> bool:
	return block_id == OBOR_BAMBU


static func is_glass(block_id: int) -> bool:
	return block_id == KACA


static func is_translucent_surface(block_id: int) -> bool:
	return block_id == AIR or block_id == KACA


static func is_natural_plank(block_id: int) -> bool:
	return block_id == PAPAN_KAYU or block_id == PAPAN_KELAPA or block_id == PAPAN_AKASIA


static func is_cutout(block_id: int) -> bool:
	return (
		block_id == DAUN_TROPIS
		or block_id == DAUN_KELAPA
		or block_id == DAUN_AKASIA
		or block_id == BAMBU
		or block_id == PADI_LIAR
		or block_id == SEMAK_KERING
		or block_id == PINTU_KAYU
		or block_id == TANGGA_BAMBU
		or block_id == PADI_1
		or block_id == PADI_2
		or block_id == PADI_3
		or block_id == BIBIT_POHON
	)


static func is_falling_block(block_id: int) -> bool:
	return block_id == PASIR or block_id == KERIKIL or block_id == ABU_VULKANIK


static func is_natural_log(block_id: int) -> bool:
	return block_id == KAYU_TROPIS or block_id == KAYU_KELAPA or block_id == KAYU_AKASIA


static func is_tree_foliage(block_id: int) -> bool:
	return (
		block_id == DAUN_TROPIS
		or block_id == DAUN_KELAPA
		or block_id == DAUN_AKASIA
		or block_id == BUAH_KELAPA
	)


static func is_solid(block_id: int) -> bool:
	return block_id != UDARA and block_id != NASI_PANGGANG and not is_liquid(block_id) and not is_cross_plant(block_id) and not is_climbable(block_id)


static func is_opaque(block_id: int) -> bool:
	return (
		block_id != UDARA
		and block_id != NASI_PANGGANG
		and not is_liquid(block_id)
		and not is_cutout(block_id)
		and not is_emissive(block_id)
		and not is_emissive_cutout(block_id)
		and not is_glass(block_id)
		and not is_non_cube_solid(block_id)
		and not is_climbable(block_id)
		and not is_farmland(block_id)
		and not is_crop(block_id)
	)


static func is_placeable(block_id: int) -> bool:
	return (
		block_id > UDARA
		and block_id <= MAX_BLOCK_ID
		and block_id != BATU_DASAR
		and block_id != NASI_PANGGANG
		and not is_farmland(block_id)
		and block_id != PADI_1
		and block_id != PADI_2
		and block_id != PADI_3
	)


static func get_hardness(block_id: int) -> float:
	match block_id:
		UDARA, AIR, LAVA:
			return 0.0
		BATU_DASAR:
			return 999.0
		OBOR_BAMBU, SEMAK_KERING, PADI_1, PADI_2, PADI_3, BIBIT_POHON:
			return 0.05
		TANAH, RUMPUT, PASIR, KERIKIL, RUMPUT_RAWA, LUMPUR, TANAH_LIAT, ABU_VULKANIK, RUMPUT_KERING, TANAH_SUBUR, DAUN_TROPIS, DAUN_KELAPA, DAUN_AKASIA, BUAH_KELAPA, BAMBU, PADI_LIAR:
			return 0.11
		TANAH_GARAPAN, TANAH_GARAPAN_BASAH:
			return 0.14
		TANGGA_BAMBU:
			return 0.18
		KACA:
			return 0.20
		TIKAR_TIDUR:
			return 0.22
		DINDING_BILIK, ATAP_RUMBIA:
			return 0.28
		LEMPENG_KAYU:
			return 0.32
		PAGAR_KAYU:
			return 0.40
		KAYU_TROPIS, KAYU_KELAPA, KAYU_AKASIA, PAPAN_KAYU, PAPAN_KELAPA, PAPAN_AKASIA, API_UNGGUN, MEJA_TEMPA, PETI_KAYU, PINTU_KAYU:
			return 0.42
		LEMPENG_BATU:
			return 0.48
		TANGGA_BLOK:
			return 0.50
		BLOK_TULANG:
			return 0.55
		BATU, BATU_VULKANIK, TUNGKU, BATA_TANAH_LIAT, BATU_CANDI:
			return 0.58
		BATU_BARA, BIJIH_TEMBAGA, BIJIH_BESI:
			return 0.78
		OBSIDIAN, BATU_PUSAKA:
			return 1.45
		_:
			return 0.50


static func get_preferred_tool_kind(block_id: int) -> int:
	match block_id:
		BATU, BATU_VULKANIK, BATU_BARA, BIJIH_TEMBAGA, BIJIH_BESI, OBSIDIAN, BATU_PUSAKA, TUNGKU, BATA_TANAH_LIAT, BATU_CANDI, BLOK_TULANG, LEMPENG_BATU, TANGGA_BLOK:
			return TOOL_PICKAXE
		KAYU_TROPIS, KAYU_KELAPA, KAYU_AKASIA, PAPAN_KAYU, PAPAN_KELAPA, PAPAN_AKASIA, BAMBU, API_UNGGUN, MEJA_TEMPA, PETI_KAYU, DINDING_BILIK, ATAP_RUMBIA, TIKAR_TIDUR, PINTU_KAYU, TANGGA_BAMBU, PAGAR_KAYU, LEMPENG_KAYU:
			return TOOL_AXE
		TANAH, RUMPUT, RUMPUT_RAWA, RUMPUT_KERING, TANAH_SUBUR, PASIR, KERIKIL, LUMPUR, TANAH_LIAT, ABU_VULKANIK, TANAH_GARAPAN, TANAH_GARAPAN_BASAH:
			return TOOL_SHOVEL
		_:
			return TOOL_NONE


static func get_min_tool_tier(block_id: int) -> int:
	match block_id:
		KAYU_TROPIS, KAYU_KELAPA, KAYU_AKASIA, BATU, BATU_VULKANIK, BATU_BARA:
			return 1
		BIJIH_TEMBAGA:
			return 2
		BIJIH_BESI:
			return 3
		OBSIDIAN, BATU_PUSAKA:
			return 4
		_:
			return 0


# Kept at pre-v1.1 behavior until Task 5 switches VoxelInteractor to get_min_tool_tier().
static func get_min_pickaxe_tier(block_id: int) -> int:
	if block_id == OBSIDIAN or block_id == BATU_PUSAKA:
		return 4
	return 0


static func is_edible(block_id: int) -> bool:
	return block_id == BUAH_KELAPA or block_id == PADI_LIAR or block_id == NASI_PANGGANG


static func get_food_hunger(block_id: int) -> float:
	match block_id:
		BUAH_KELAPA: return 18.0
		PADI_LIAR: return 8.0
		NASI_PANGGANG: return 38.0
		_: return 0.0


static func get_food_thirst(block_id: int) -> float:
	match block_id:
		BUAH_KELAPA: return 25.0
		NASI_PANGGANG: return 4.0
		_: return 0.0


static func is_translucent(block_id: int) -> bool:
	return block_id == AIR or block_id == KACA or is_cutout(block_id) or is_emissive_cutout(block_id)


static func is_targetable(block_id: int) -> bool:
	return is_solid(block_id) or is_cross_plant(block_id) or is_climbable(block_id)


static func is_breakable(block_id: int) -> bool:
	return block_id != UDARA and block_id != BATU_DASAR and not is_liquid(block_id)


static func get_face_tile(block_id: int, face_dir: Vector3i, is_lit: bool = false) -> int:
	match block_id:
		BATU_DASAR: return 0
		BATU: return 1
		TANAH: return 2
		RUMPUT:
			if face_dir == Vector3i.UP: return 3
			if face_dir == Vector3i.DOWN: return 2
			return 4
		PASIR: return 5
		AIR: return 6
		KAYU_TROPIS:
			if face_dir == Vector3i.UP or face_dir == Vector3i.DOWN: return 8
			return 7
		DAUN_TROPIS: return 9
		PAPAN_KAYU: return 10
		KERIKIL: return 11
		KAYU_KELAPA:
			if face_dir == Vector3i.UP or face_dir == Vector3i.DOWN: return 13
			return 12
		DAUN_KELAPA: return 14
		BUAH_KELAPA: return 15
		RUMPUT_RAWA:
			if face_dir == Vector3i.UP: return 16
			if face_dir == Vector3i.DOWN: return 18
			return 17
		LUMPUR: return 18
		TANAH_LIAT: return 19
		BAMBU: return 20
		BATU_VULKANIK: return 21
		ABU_VULKANIK: return 22
		OBSIDIAN: return 23
		LAVA: return 24
		BATU_BARA: return 25
		BIJIH_TEMBAGA: return 26
		BIJIH_BESI: return 27
		BATU_PUSAKA: return 28
		RUMPUT_KERING:
			if face_dir == Vector3i.UP: return 29
			if face_dir == Vector3i.DOWN: return 2
			return 30
		TANAH_SUBUR: return 31
		PADI_LIAR: return 32
		KAYU_AKASIA:
			if face_dir == Vector3i.UP or face_dir == Vector3i.DOWN: return 35
			return 33
		DAUN_AKASIA: return 34
		API_UNGGUN:
			if face_dir == Vector3i.UP: return 36
			if face_dir == Vector3i.DOWN: return 1
			return 37
		MEJA_TEMPA:
			if face_dir == Vector3i.UP: return 38
			if face_dir == Vector3i.DOWN: return 10
			return 39
		OBOR_BAMBU: return 40
		PETI_KAYU:
			if face_dir == Vector3i.BACK: return 41
			return 42
		TUNGKU:
			if face_dir == Vector3i.BACK: return 44 if is_lit else 43
			if face_dir == Vector3i.UP or face_dir == Vector3i.DOWN: return 46
			return 45
		BATA_TANAH_LIAT: return 47
		BATU_CANDI: return 48
		DINDING_BILIK: return 49
		ATAP_RUMBIA: return 50
		KACA: return 51
		PAPAN_KELAPA: return 52
		PAPAN_AKASIA: return 53
		SEMAK_KERING: return 54
		TIKAR_TIDUR:
			if face_dir == Vector3i.UP: return 55
			if face_dir == Vector3i.DOWN: return 10
			return 56
		BLOK_TULANG: return 57
		PINTU_KAYU:
			if face_dir == Vector3i.UP or face_dir == Vector3i.DOWN: return 10
			return 58 if is_lit else 59
		TANGGA_BAMBU: return 60
		PAGAR_KAYU: return 61
		LEMPENG_KAYU:
			if face_dir == Vector3i.UP or face_dir == Vector3i.DOWN: return 10
			return 62
		LEMPENG_BATU:
			if face_dir == Vector3i.UP or face_dir == Vector3i.DOWN: return 63
			return 64
		TANGGA_BLOK: return 65
		TANAH_GARAPAN:
			if face_dir == Vector3i.UP: return 66
			return 2
		TANAH_GARAPAN_BASAH:
			if face_dir == Vector3i.UP: return 67
			return 2
		PADI_1: return 68
		PADI_2: return 69
		PADI_3: return 70
		BIBIT_POHON: return 71
		_: return 1


static func tile_uv_rect(tile_idx: int) -> Rect2:
	var col: int = tile_idx % GRID_COLS
	var row: int = int(tile_idx / GRID_COLS)
	var px_x: float = float(col * SLOT_SIZE + TILE_PAD)
	var px_y: float = float(row * SLOT_SIZE + TILE_PAD)
	var inv_x: float = 1.0 / float(ATLAS_W)
	var inv_y: float = 1.0 / float(ATLAS_H)
	return Rect2(px_x * inv_x, px_y * inv_y, float(TILE_INNER) * inv_x, float(TILE_INNER) * inv_y)


static func hotbar_blocks() -> Array[int]:
	return [BATU, TANAH, RUMPUT, PASIR, KAYU_TROPIS, DAUN_TROPIS, PAPAN_KAYU, AIR]


static func all_placeable_blocks() -> Array[int]:
	return [
		BATU, TANAH, RUMPUT, PASIR, KERIKIL,
		KAYU_TROPIS, DAUN_TROPIS, PAPAN_KAYU,
		KAYU_KELAPA, DAUN_KELAPA, BUAH_KELAPA,
		RUMPUT_RAWA, LUMPUR, TANAH_LIAT, BAMBU,
		BATU_VULKANIK, ABU_VULKANIK, OBSIDIAN, LAVA, AIR,
		BATU_BARA, BIJIH_TEMBAGA, BIJIH_BESI, BATU_PUSAKA,
		RUMPUT_KERING, TANAH_SUBUR, PADI_LIAR, KAYU_AKASIA, DAUN_AKASIA,
		API_UNGGUN, MEJA_TEMPA,
		OBOR_BAMBU, PETI_KAYU, TUNGKU, BATA_TANAH_LIAT, BATU_CANDI,
		DINDING_BILIK, ATAP_RUMBIA, KACA, PAPAN_KELAPA, PAPAN_AKASIA, SEMAK_KERING,
		TIKAR_TIDUR, BLOK_TULANG,
		PINTU_KAYU, TANGGA_BAMBU, PAGAR_KAYU, LEMPENG_KAYU, LEMPENG_BATU, TANGGA_BLOK, BIBIT_POHON,
	]


static func all_creative_items() -> Array[int]:
	var items: Array[int] = all_placeable_blocks()
	items.append(NASI_PANGGANG)
	return items
