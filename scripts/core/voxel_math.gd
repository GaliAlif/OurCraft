class_name VoxelMath
extends RefCounted

const _Blocks := preload("res://scripts/core/block_registry.gd")

const CHUNK_W: int = 16
const CHUNK_H: int = 80
const CHUNK_D: int = 16
const CHUNK_AREA: int = CHUNK_W * CHUNK_D
const CHUNK_VOLUME: int = CHUNK_W * CHUNK_H * CHUNK_D
const SEA_LEVEL: int = 22


static func world_to_chunk(wx: int, wz: int) -> Vector2i:
	return Vector2i(floori(float(wx) / float(CHUNK_W)), floori(float(wz) / float(CHUNK_D)))


static func world_to_local(wx: int, wy: int, wz: int) -> Vector3i:
	return Vector3i(posmod(wx, CHUNK_W), wy, posmod(wz, CHUNK_D))


static func local_to_index(lx: int, ly: int, lz: int) -> int:
	return lx + lz * CHUNK_W + ly * CHUNK_AREA


static func index_to_local(idx: int) -> Vector3i:
	var ly: int = int(idx / CHUNK_AREA)
	var rem: int = idx - ly * CHUNK_AREA
	var lz: int = int(rem / CHUNK_W)
	var lx: int = rem - lz * CHUNK_W
	return Vector3i(lx, ly, lz)


static func in_local_bounds(lx: int, ly: int, lz: int) -> bool:
	return lx >= 0 and lx < CHUNK_W and ly >= 0 and ly < CHUNK_H and lz >= 0 and lz < CHUNK_D


static func raycast_dda(
	origin: Vector3,
	direction: Vector3,
	max_dist: float,
	get_block: Callable,
	hit_liquid: bool = false
) -> Dictionary:
	var dir_len: float = direction.length()
	if dir_len < 0.00001 or max_dist <= 0.0:
		return {"hit": false}
	var dir: Vector3 = direction / dir_len

	var bx: int = floori(origin.x)
	var by: int = floori(origin.y)
	var bz: int = floori(origin.z)

	var step_x: int = 1 if dir.x >= 0.0 else -1
	var step_y: int = 1 if dir.y >= 0.0 else -1
	var step_z: int = 1 if dir.z >= 0.0 else -1

	var t_delta_x: float = absf(1.0 / dir.x) if absf(dir.x) > 0.000001 else INF
	var t_delta_y: float = absf(1.0 / dir.y) if absf(dir.y) > 0.000001 else INF
	var t_delta_z: float = absf(1.0 / dir.z) if absf(dir.z) > 0.000001 else INF

	var next_x: float = float(bx + (1 if step_x > 0 else 0))
	var next_y: float = float(by + (1 if step_y > 0 else 0))
	var next_z: float = float(bz + (1 if step_z > 0 else 0))

	var t_max_x: float = ((next_x - origin.x) / dir.x) if absf(dir.x) > 0.000001 else INF
	var t_max_y: float = ((next_y - origin.y) / dir.y) if absf(dir.y) > 0.000001 else INF
	var t_max_z: float = ((next_z - origin.z) / dir.z) if absf(dir.z) > 0.000001 else INF

	var normal: Vector3i = Vector3i.ZERO
	var dist: float = 0.0

	while dist <= max_dist:
		var pos := Vector3i(bx, by, bz)
		var bid: int = int(get_block.call(pos))
		if bid != _Blocks.UDARA and (hit_liquid or _Blocks.is_targetable(bid)):
			return {
				"hit": true,
				"block": pos,
				"normal": normal,
				"block_id": bid,
			}

		if t_max_x <= t_max_y and t_max_x <= t_max_z:
			dist = t_max_x
			t_max_x += t_delta_x
			bx += step_x
			normal = Vector3i(-step_x, 0, 0)
		elif t_max_y <= t_max_z:
			dist = t_max_y
			t_max_y += t_delta_y
			by += step_y
			normal = Vector3i(0, -step_y, 0)
		else:
			dist = t_max_z
			t_max_z += t_delta_z
			bz += step_z
			normal = Vector3i(0, 0, -step_z)

	return {"hit": false}
