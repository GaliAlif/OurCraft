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

const GRID_COLS: int = 8
const TILE_INNER: int = 16
const TILE_PAD: int = 1
const SLOT_SIZE: int = 18
const ATLAS_PX: int = 144

const NAMES_ID: Dictionary = {
	UDARA: "Udara",
	BATU_DASAR: "Batu Dasar",
	BATU: "Batu",
	TANAH: "Tanah",
	RUMPUT: "Rumput",
	PASIR: "Pasir",
	AIR: "Air",
	KAYU_TROPIS: "Kayu Tropis",
	DAUN_TROPIS: "Daun Tropis",
	PAPAN_KAYU: "Papan Kayu",
}


static func get_name_id(block_id: int) -> String:
	return NAMES_ID.get(block_id, "Tidak Dikenal")


static func is_solid(block_id: int) -> bool:
	return block_id != UDARA and block_id != AIR


static func is_opaque(block_id: int) -> bool:
	return block_id != UDARA and block_id != AIR and block_id != DAUN_TROPIS


static func is_translucent(block_id: int) -> bool:
	return block_id == AIR or block_id == DAUN_TROPIS


static func is_breakable(block_id: int) -> bool:
	return block_id != UDARA and block_id != BATU_DASAR and block_id != AIR


static func get_face_tile(block_id: int, face_dir: Vector3i) -> int:
	match block_id:
		BATU_DASAR:
			return 0
		BATU:
			return 1
		TANAH:
			return 2
		RUMPUT:
			if face_dir == Vector3i.UP:
				return 3
			if face_dir == Vector3i.DOWN:
				return 2
			return 4
		PASIR:
			return 5
		AIR:
			return 6
		KAYU_TROPIS:
			if face_dir == Vector3i.UP or face_dir == Vector3i.DOWN:
				return 8
			return 7
		DAUN_TROPIS:
			return 9
		PAPAN_KAYU:
			return 10
		_:
			return 1


static func tile_uv_rect(tile_idx: int) -> Rect2:
	var col: int = tile_idx % GRID_COLS
	var row: int = int(tile_idx / GRID_COLS)
	var px_x: float = float(col * SLOT_SIZE + TILE_PAD)
	var px_y: float = float(row * SLOT_SIZE + TILE_PAD)
	var inv: float = 1.0 / float(ATLAS_PX)
	return Rect2(px_x * inv, px_y * inv, float(TILE_INNER) * inv, float(TILE_INNER) * inv)


static func hotbar_blocks() -> Array[int]:
	return [BATU, TANAH, RUMPUT, PASIR, KAYU_TROPIS, DAUN_TROPIS, PAPAN_KAYU, AIR]
