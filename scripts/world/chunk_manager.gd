class_name ChunkManager
extends Node3D

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")
const _ChunkData := preload("res://scripts/world/chunk_data.gd")
const _WorldGen := preload("res://scripts/world/world_gen.gd")
const _Mesher := preload("res://scripts/world/chunk_mesher.gd")
const _ItemMeshBuilder := preload("res://scripts/core/item_mesh_builder.gd")

const CARDINAL_DIRS: Array[Vector2i] = [
	Vector2i(-1, 0),
	Vector2i(1, 0),
	Vector2i(0, -1),
	Vector2i(0, 1),
]
const MAX_CAMPFIRE_LIGHTS: int = 6
const MAX_STATION_LIGHTS: int = 8
const CAMPFIRE_LIGHT_RANGE: float = 24.0
const STATION_LIGHT_OMNI_RANGE: float = 12.0
const PROXY_POP_IN_DURATION: float = 0.10
const PROXY_POP_IN_START_SCALE: float = 0.85
const PRIORITY_EXTRA_UPLOADS: int = 4
const PRIORITY_EXTRA_INFLIGHT: int = 1

@export var world_seed: int = 1337
@export_range(3, 8) var render_distance: int = 5
@export var collision_radius: int = 2
@export var max_uploads_per_frame: int = 2
@export var max_inflight_gen: int = 4
@export var max_inflight_mesh: int = 4
@export var opaque_material: Material
@export var cutout_material: Material
@export var translucent_material: Material
@export var emissive_material: Material
@export var emissive_cutout_material: Material
@export var station_store: Node
@export var block_meta_store: Node
@export var viewer: Node3D

var _world_gen: RefCounted
var _chunks: Dictionary = {} # Vector2i -> ChunkData
var _chunk_nodes: Dictionary = {} # Vector2i -> MeshInstance3D
var _chunk_bodies: Dictionary = {} # Vector2i -> StaticBody3D
var _deltas: Dictionary = {} # Vector2i -> Dictionary[int, int]
var _placement_proxies: Dictionary = {} # Vector3i -> {"node": Node3D, "coord": Vector2i, "version": int}
var _proxy_mesh_cache: Dictionary = {} # int -> ArrayMesh

var _dirty_mesh: Dictionary = {} # Vector2i -> bool
var _priority_dirty: Dictionary = {} # Vector2i -> bool
var _inflight_gen: Dictionary = {} # Vector2i -> bool
var _inflight_mesh: Dictionary = {} # Vector2i -> bool
var _chunk_version: Dictionary = {} # Vector2i -> int

var _mutex: Mutex = Mutex.new()
var _completed_gen: Array[Dictionary] = []
var _completed_mesh: Array[Dictionary] = []
var _active_task_ids: Array[int] = []
var _shutting_down: bool = false

var _viewer_chunk: Vector2i = Vector2i.ZERO
var _last_stream_chunk: Vector2i = Vector2i(999999, 999999)
var _desired_coords: Array[Vector2i] = []

var _campfires: Dictionary = {} # Vector3i -> bool
var _torches: Dictionary = {} # Vector3i -> bool
var _last_campfire_pos: Vector3i = Vector3i.ZERO
var _has_last_campfire: bool = false
var _bed_spawn_pos: Vector3i = Vector3i.ZERO
var _has_bed_spawn: bool = false
var _station_light_pool: Array[OmniLight3D] = []
var _active_station_lights: int = 0
var _active_campfire_lights: int = 0
var _flicker_time: float = 0.0


func _ready() -> void:
	_ensure_world_gen()


func _exit_tree() -> void:
	_mutex.lock()
	_shutting_down = true
	_mutex.unlock()
	for tid in _active_task_ids:
		WorkerThreadPool.wait_for_task_completion(tid)
	_active_task_ids.clear()


func _ensure_world_gen() -> void:
	if _world_gen == null:
		_world_gen = _WorldGen.new(world_seed)


static func _find_top_solid_y(chunk: RefCounted, lx: int, lz: int) -> int:
	var y: int = mini(chunk.max_non_air_y, _Math.CHUNK_H - 1)
	while y >= 0:
		if _Blocks.is_solid(chunk.get_block(lx, y, lz)):
			return y
		y -= 1
	return -1


static func _is_headspace_safe(chunk: RefCounted, lx: int, top_y: int, lz: int) -> bool:
	if top_y + 2 >= _Math.CHUNK_H:
		return false
	var b1: int = chunk.get_block(lx, top_y + 1, lz)
	var b2: int = chunk.get_block(lx, top_y + 2, lz)
	return (b1 == _Blocks.UDARA or _Blocks.is_cross_plant(b1)) and (b2 == _Blocks.UDARA or _Blocks.is_cross_plant(b2))


static func find_safe_spawn_column(chunk: RefCounted) -> Vector3i:
	var best_ground := Vector3i(-1, -1, -1)
	var best_ground_dist: int = 999999
	var best_any := Vector3i(-1, -1, -1)
	var best_any_dist: int = 999999

	for lz in range(2, _Math.CHUNK_D - 2):
		for lx in range(2, _Math.CHUNK_W - 2):
			var top_y: int = _find_top_solid_y(chunk, lx, lz)
			if top_y <= _Math.SEA_LEVEL:
				continue
			if not _is_headspace_safe(chunk, lx, top_y, lz):
				continue
			var top_bid: int = chunk.get_block(lx, top_y, lz)
			var dist: int = absi(lx - 8) + absi(lz - 8)
			var is_tree_part: bool = _Blocks.is_tree_foliage(top_bid) or _Blocks.is_natural_log(top_bid)
			if not is_tree_part and dist < best_ground_dist:
				best_ground_dist = dist
				best_ground = Vector3i(lx, top_y, lz)
			if dist < best_any_dist:
				best_any_dist = dist
				best_any = Vector3i(lx, top_y, lz)

	return best_ground if best_ground.y >= 0 else best_any


func initialize_spawn() -> Vector3:
	_ensure_world_gen()
	var origin_coord := Vector2i.ZERO
	_viewer_chunk = origin_coord
	_last_stream_chunk = Vector2i(999999, 999999)

	ensure_chunk_sync(origin_coord)
	var chunk = _chunks[origin_coord]
	var safe_col: Vector3i = find_safe_spawn_column(chunk)

	var best_lx: int = safe_col.x
	var best_y: int = safe_col.y
	var best_lz: int = safe_col.z

	if best_y < _Math.SEA_LEVEL:
		# Safe fallback raft above highest liquid/surface at center (8,8).
		var deck_y: int = maxi(_Math.SEA_LEVEL, mini(chunk.max_non_air_y, _Math.CHUNK_H - 4))
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				set_block_world(Vector3i(8 + dx, deck_y, 8 + dz), _Blocks.PAPAN_KAYU)
				set_block_world(Vector3i(8 + dx, deck_y + 1, 8 + dz), _Blocks.UDARA)
				set_block_world(Vector3i(8 + dx, deck_y + 2, 8 + dz), _Blocks.UDARA)
		best_lx = 8
		best_lz = 8
		best_y = deck_y

	_remesh_chunk_sync(origin_coord, true)
	_rebuild_desired_list()
	return Vector3(float(best_lx) + 0.5, float(best_y) + 1.05, float(best_lz) + 0.5)


func ensure_chunk_sync(coord: Vector2i) -> void:
	_ensure_world_gen()
	if not _chunks.has(coord):
		var delta_map: Dictionary = _deltas.get(coord, {})
		_chunks[coord] = _world_gen.generate_chunk(coord, delta_map)
	_mark_dirty(coord, false)
	for d in CARDINAL_DIRS:
		var nb: Vector2i = coord + d
		if _chunks.has(nb):
			_mark_dirty(nb, false)


func ensure_chunk_collision_at(world_pos: Vector3) -> void:
	var coord := _Math.world_to_chunk(floori(world_pos.x), floori(world_pos.z))
	ensure_chunk_sync(coord)
	_remesh_chunk_sync(coord, true)


func _remesh_chunk_sync(coord: Vector2i, with_collision: bool) -> void:
	if not _chunks.has(coord):
		return
	# Bump version so any older in-flight async mesh for this chunk is discarded as stale.
	var ver: int = int(_chunk_version.get(coord, 0)) + 1
	_chunk_version[coord] = ver
	var slices: Dictionary = _collect_neighbor_slices(coord)
	var lit_map: Dictionary = _get_lit_furnaces_snapshot(coord)
	var meta_snap: Dictionary = _get_block_meta_snapshot(coord)
	var mesh_data: Dictionary = _Mesher.build_mesh_data(_chunks[coord], slices, lit_map, meta_snap)
	_upload_chunk_mesh(coord, mesh_data, with_collision, ver)
	_dirty_mesh.erase(coord)
	_priority_dirty.erase(coord)


func update_viewer_position(world_pos: Vector3) -> void:
	var c := _Math.world_to_chunk(floori(world_pos.x), floori(world_pos.z))
	if c != _viewer_chunk:
		_viewer_chunk = c


func _process(delta: float) -> void:
	_flicker_time += delta
	if not _placement_proxies.is_empty():
		_update_proxy_pop_ins(delta)
	if viewer != null and is_instance_valid(viewer):
		update_viewer_position(viewer.global_position)
		if not _campfires.is_empty() or not _torches.is_empty() or _has_lit_furnaces() or _active_station_lights > 0:
			refresh_station_lights(viewer.global_position)

	_cleanup_completed_task_ids()
	_drain_completed_gen()
	drain_completed_mesh_now()

	if _viewer_chunk != _last_stream_chunk:
		_last_stream_chunk = _viewer_chunk
		_rebuild_desired_list()
		unload_far_chunks_now()
		_refresh_collision_ring()

	_schedule_gen_tasks()
	_schedule_mesh_tasks()


func _cleanup_completed_task_ids() -> void:
	var i: int = _active_task_ids.size() - 1
	while i >= 0:
		var tid: int = _active_task_ids[i]
		if WorkerThreadPool.is_task_completed(tid):
			WorkerThreadPool.wait_for_task_completion(tid)
			_active_task_ids.remove_at(i)
		i -= 1


func _rebuild_desired_list() -> void:
	_desired_coords.clear()
	var r: int = clampi(render_distance, 3, 8)
	var r_sq: int = r * r
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dz * dz <= r_sq:
				_desired_coords.append(Vector2i(_viewer_chunk.x + dx, _viewer_chunk.y + dz))
	var center := _viewer_chunk
	_desired_coords.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.distance_squared_to(center) < b.distance_squared_to(center)
	)


func unload_far_chunks_now() -> void:
	var keep_r: int = clampi(render_distance, 3, 8) + 1
	var keep_sq: int = keep_r * keep_r
	var to_remove: Array[Vector2i] = []
	for coord in _chunks.keys():
		if coord.distance_squared_to(_viewer_chunk) > keep_sq:
			to_remove.append(coord)

	for coord in to_remove:
		_clear_proxies_for_chunk(coord, 2147483647)
		_chunks.erase(coord)
		_dirty_mesh.erase(coord)
		_priority_dirty.erase(coord)
		if _chunk_nodes.has(coord):
			var node: Node = _chunk_nodes[coord]
			if is_instance_valid(node):
				node.queue_free()
			_chunk_nodes.erase(coord)
		_chunk_bodies.erase(coord)


func _refresh_collision_ring() -> void:
	var col_sq: int = collision_radius * collision_radius
	for coord in _chunks.keys():
		var dist_sq: int = coord.distance_squared_to(_viewer_chunk)
		var has_body: bool = _chunk_bodies.has(coord) and is_instance_valid(_chunk_bodies[coord])
		if dist_sq <= col_sq and not has_body:
			if dist_sq <= 1:
				_remesh_chunk_sync(coord, true)
			else:
				_mark_dirty(coord, true)
		elif dist_sq > col_sq and has_body:
			var body: Node = _chunk_bodies[coord]
			body.queue_free()
			_chunk_bodies.erase(coord)


func _schedule_gen_tasks() -> void:
	if _inflight_gen.size() >= max_inflight_gen:
		return
	for coord in _desired_coords:
		if _inflight_gen.size() >= max_inflight_gen:
			break
		if _chunks.has(coord) or _inflight_gen.has(coord):
			continue
		_inflight_gen[coord] = true
		var delta_copy: Dictionary = _deltas.get(coord, {}).duplicate()
		var gen_ref: RefCounted = _world_gen
		var tid: int = WorkerThreadPool.add_task(func() -> void:
			var c = gen_ref.generate_chunk(coord, delta_copy)
			_mutex.lock()
			if not _shutting_down:
				_completed_gen.append({"coord": coord, "chunk": c})
			_mutex.unlock()
		)
		_active_task_ids.append(tid)


func _drain_completed_gen() -> void:
	var ready: Array[Dictionary] = []
	_mutex.lock()
	if not _completed_gen.is_empty():
		ready = _completed_gen.duplicate()
		_completed_gen.clear()
	_mutex.unlock()

	var keep_r: int = clampi(render_distance, 3, 8) + 1
	var keep_sq: int = keep_r * keep_r

	for item in ready:
		var coord: Vector2i = item.coord
		_inflight_gen.erase(coord)
		if _chunks.has(coord):
			continue
		if coord.distance_squared_to(_viewer_chunk) > keep_sq:
			continue
		var chunk = item.chunk
		if _deltas.has(coord):
			chunk.apply_deltas(_deltas[coord])
		_chunks[coord] = chunk
		var near_col: bool = coord.distance_squared_to(_viewer_chunk) <= collision_radius * collision_radius
		_mark_dirty(coord, near_col)
		for d in CARDINAL_DIRS:
			var nb: Vector2i = coord + d
			if _chunks.has(nb):
				_mark_dirty(nb, false)


func _schedule_mesh_tasks() -> void:
	var prio_cap: int = max_inflight_mesh + PRIORITY_EXTRA_INFLIGHT
	if _inflight_mesh.size() >= prio_cap:
		return
	if _priority_dirty.is_empty() and _inflight_mesh.size() >= max_inflight_mesh:
		return
	var candidates: Array[Vector2i] = []
	for coord in _priority_dirty.keys():
		if _chunks.has(coord) and not _inflight_mesh.has(coord):
			candidates.append(coord)
	for coord in _dirty_mesh.keys():
		if not _priority_dirty.has(coord) and _chunks.has(coord) and not _inflight_mesh.has(coord):
			candidates.append(coord)

	var center := _viewer_chunk
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var pa: bool = _priority_dirty.has(a)
		var pb: bool = _priority_dirty.has(b)
		if pa != pb:
			return pa
		return a.distance_squared_to(center) < b.distance_squared_to(center)
	)

	for coord in candidates:
		var is_prio: bool = _priority_dirty.has(coord)
		if is_prio:
			if _inflight_mesh.size() >= prio_cap:
				break
		else:
			if _inflight_mesh.size() >= max_inflight_mesh:
				break
		_dirty_mesh.erase(coord)
		_priority_dirty.erase(coord)
		_inflight_mesh[coord] = true

		var snap = _chunks[coord].duplicate_data()
		var slices: Dictionary = _collect_neighbor_slices(coord)
		var lit_map: Dictionary = _get_lit_furnaces_snapshot(coord)
		var meta_snap: Dictionary = _get_block_meta_snapshot(coord)
		var ver: int = int(_chunk_version.get(coord, 0))

		var tid: int = WorkerThreadPool.add_task(func() -> void:
			var mesh_data: Dictionary = _Mesher.build_mesh_data(snap, slices, lit_map, meta_snap)
			_mutex.lock()
			if not _shutting_down:
				_completed_mesh.append({"coord": coord, "mesh": mesh_data, "version": ver, "priority": is_prio})
			_mutex.unlock()
		)
		_active_task_ids.append(tid)


func drain_completed_mesh_now() -> void:
	var pending: Array[Dictionary] = []
	_mutex.lock()
	if not _completed_mesh.is_empty():
		pending = _completed_mesh.duplicate()
		_completed_mesh.clear()
	_mutex.unlock()

	if pending.is_empty():
		return

	var center := _viewer_chunk
	pending.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa: bool = bool(a.get("priority", false))
		var pb: bool = bool(b.get("priority", false))
		if pa != pb:
			return pa
		return Vector2i(a.coord).distance_squared_to(center) < Vector2i(b.coord).distance_squared_to(center)
	)

	var normal_budget: int = maxi(1, max_uploads_per_frame)
	var normal_uploaded: int = 0
	var prio_uploaded: int = 0
	var col_sq: int = collision_radius * collision_radius
	var leftover: Array[Dictionary] = []

	for item in pending:
		var coord: Vector2i = item.coord
		_inflight_mesh.erase(coord)
		if not _chunks.has(coord):
			continue
		var cur_ver: int = int(_chunk_version.get(coord, 0))
		if int(item.version) < cur_ver:
			# Discard stale async mesh without overwriting fresh sync/newer mesh or spending budget.
			continue
		var is_prio: bool = bool(item.get("priority", false))
		if is_prio:
			if prio_uploaded >= PRIORITY_EXTRA_UPLOADS:
				leftover.append(item)
				continue
			prio_uploaded += 1
		else:
			if normal_uploaded >= normal_budget:
				leftover.append(item)
				continue
			normal_uploaded += 1
		var need_col: bool = coord.distance_squared_to(_viewer_chunk) <= col_sq
		_upload_chunk_mesh(coord, item.mesh, need_col, int(item.version))

	if not leftover.is_empty():
		_mutex.lock()
		for item in leftover:
			_completed_mesh.append(item)
		_mutex.unlock()


func _collect_neighbor_slices(coord: Vector2i) -> Dictionary:
	var slices: Dictionary = {}
	for d in CARDINAL_DIRS:
		var nb: Vector2i = coord + d
		if _chunks.has(nb):
			slices[d] = _chunks[nb].extract_edge_slice(-d)
	return slices


func _append_surface(arr_mesh: ArrayMesh, surf: Dictionary, mat: Material) -> void:
	if surf.is_empty() or surf.verts.size() == 0:
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = surf.verts
	arrays[Mesh.ARRAY_NORMAL] = surf.normals
	arrays[Mesh.ARRAY_TEX_UV] = surf.uvs
	arrays[Mesh.ARRAY_COLOR] = surf.colors
	arrays[Mesh.ARRAY_INDEX] = surf.indices
	var surf_idx: int = arr_mesh.get_surface_count()
	arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if mat != null:
		arr_mesh.surface_set_material(surf_idx, mat)


func _upload_chunk_mesh(coord: Vector2i, mesh_data: Dictionary, with_collision: bool, uploaded_ver: int = 2147483647) -> void:
	var mi: MeshInstance3D
	if _chunk_nodes.has(coord) and is_instance_valid(_chunk_nodes[coord]):
		mi = _chunk_nodes[coord]
	else:
		mi = MeshInstance3D.new()
		mi.name = "Chunk_%d_%d" % [coord.x, coord.y]
		mi.position = Vector3(float(coord.x * _Math.CHUNK_W), 0.0, float(coord.y * _Math.CHUNK_D))
		add_child(mi)
		_chunk_nodes[coord] = mi

	var arr_mesh := ArrayMesh.new()
	_append_surface(arr_mesh, mesh_data.get("opaque", {}), opaque_material)
	_append_surface(arr_mesh, mesh_data.get("cutout", {}), cutout_material)
	_append_surface(arr_mesh, mesh_data.get("translucent", {}), translucent_material)
	_append_surface(arr_mesh, mesh_data.get("emissive", {}), emissive_material)
	_append_surface(arr_mesh, mesh_data.get("emissive_cutout", {}), emissive_cutout_material)
	mi.mesh = arr_mesh

	var col_faces: PackedVector3Array = mesh_data.get("collision_faces", PackedVector3Array())
	if with_collision and col_faces.size() > 0:
		var body: StaticBody3D
		var col_shape: CollisionShape3D
		if _chunk_bodies.has(coord) and is_instance_valid(_chunk_bodies[coord]):
			body = _chunk_bodies[coord]
			col_shape = body.get_child(0) as CollisionShape3D
		else:
			body = StaticBody3D.new()
			body.name = "Body"
			col_shape = CollisionShape3D.new()
			col_shape.name = "Shape"
			body.add_child(col_shape)
			mi.add_child(body)
			_chunk_bodies[coord] = body
		var poly := ConcavePolygonShape3D.new()
		poly.set_faces(col_faces)
		col_shape.shape = poly
	elif _chunk_bodies.has(coord):
		var old_body: Node = _chunk_bodies[coord]
		if is_instance_valid(old_body):
			old_body.queue_free()
		_chunk_bodies.erase(coord)

	_clear_proxies_for_chunk(coord, uploaded_ver)


func _material_for_proxy(block_id: int) -> Material:
	if _Blocks.is_emissive_cutout(block_id):
		return emissive_cutout_material
	if _Blocks.is_emissive(block_id):
		return emissive_material
	if _Blocks.is_translucent_surface(block_id):
		return translucent_material
	if _Blocks.is_cutout(block_id):
		return cutout_material
	return opaque_material


func _spawn_placement_proxy(wpos: Vector3i, block_id: int, coord: Vector2i, ver: int) -> void:
	_remove_placement_proxy(wpos)
	if (
		block_id == _Blocks.UDARA
		or _Blocks.is_cross_plant(block_id)
		or _Blocks.is_liquid(block_id)
		or _Blocks.is_non_cube_solid(block_id)
		or _Blocks.is_climbable(block_id)
		or _Blocks.is_crop(block_id)
	):
		return
	var mesh: ArrayMesh
	if _proxy_mesh_cache.has(block_id):
		mesh = _proxy_mesh_cache[block_id]
	else:
		mesh = _ItemMeshBuilder.build_block_mesh(block_id, 1.0)
		_proxy_mesh_cache[block_id] = mesh

	var mi := MeshInstance3D.new()
	mi.name = "Proxy_%d_%d_%d" % [wpos.x, wpos.y, wpos.z]
	mi.position = Vector3(float(wpos.x) + 0.5, float(wpos.y) + 0.5, float(wpos.z) + 0.5)
	mi.scale = Vector3.ONE * PROXY_POP_IN_START_SCALE
	mi.mesh = mesh
	mi.material_override = _material_for_proxy(block_id)

	if _Blocks.is_solid(block_id) and not _Blocks.is_cutout(block_id):
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3.ONE
		cs.shape = box
		body.add_child(cs)
		mi.add_child(body)

	add_child(mi)
	_placement_proxies[wpos] = {"node": mi, "coord": coord, "version": ver, "age": 0.0}


func _update_proxy_pop_ins(delta: float) -> void:
	for entry in _placement_proxies.values():
		var age: float = float(entry.get("age", PROXY_POP_IN_DURATION))
		if age >= PROXY_POP_IN_DURATION:
			continue
		age = minf(PROXY_POP_IN_DURATION, age + maxf(0.0, delta))
		entry["age"] = age
		var node: Node3D = entry.get("node", null) as Node3D
		if node != null and is_instance_valid(node):
			var t: float = clampf(age / PROXY_POP_IN_DURATION, 0.0, 1.0)
			var eased: float = 1.0 - (1.0 - t) * (1.0 - t)
			var s: float = lerpf(PROXY_POP_IN_START_SCALE, 1.0, eased)
			node.scale = Vector3(s, s, s)


func _remove_placement_proxy(wpos: Vector3i) -> void:
	if not _placement_proxies.has(wpos):
		return
	var entry: Dictionary = _placement_proxies[wpos]
	var node: Node = entry.get("node", null)
	if is_instance_valid(node):
		node.queue_free()
	_placement_proxies.erase(wpos)


func _clear_proxies_for_chunk(coord: Vector2i, up_to_version: int) -> void:
	if _placement_proxies.is_empty():
		return
	var to_drop: Array[Vector3i] = []
	for wpos in _placement_proxies.keys():
		var entry: Dictionary = _placement_proxies[wpos]
		if Vector2i(entry.coord) == coord and int(entry.version) <= up_to_version:
			to_drop.append(wpos)
	for wpos in to_drop:
		_remove_placement_proxy(wpos)


func _clear_all_proxies() -> void:
	for entry in _placement_proxies.values():
		var node: Node = entry.get("node", null)
		if is_instance_valid(node):
			node.queue_free()
	_placement_proxies.clear()


func has_placement_proxy_for_test(wpos: Vector3i) -> bool:
	return _placement_proxies.has(wpos)


func _mark_dirty(coord: Vector2i, priority: bool) -> void:
	_chunk_version[coord] = int(_chunk_version.get(coord, 0)) + 1
	_dirty_mesh[coord] = true
	if priority:
		_priority_dirty[coord] = true


func is_chunk_loaded_at(wpos: Vector3i) -> bool:
	var coord := _Math.world_to_chunk(wpos.x, wpos.z)
	return _chunks.has(coord)


func get_block_world(wpos: Vector3i) -> int:
	if wpos.y < 0 or wpos.y >= _Math.CHUNK_H:
		return _Blocks.UDARA
	var coord := _Math.world_to_chunk(wpos.x, wpos.z)
	if not _chunks.has(coord):
		return _Blocks.UDARA
	var local := _Math.world_to_local(wpos.x, wpos.y, wpos.z)
	return _chunks[coord].get_block(local.x, local.y, local.z)


func get_biome_at_world(world_pos: Vector3) -> int:
	_ensure_world_gen()
	return _world_gen.get_biome_at(floori(world_pos.x), floori(world_pos.z))


func _get_lit_furnaces_snapshot(coord: Vector2i) -> Dictionary:
	if station_store != null and station_store.has_method("get_lit_furnaces_in_chunk"):
		return station_store.get_lit_furnaces_in_chunk(coord)
	return {}


func _get_block_meta_snapshot(coord: Vector2i) -> Dictionary:
	if block_meta_store != null and block_meta_store.has_method("get_chunk_render_meta"):
		return block_meta_store.get_chunk_render_meta(coord)
	return {}


func _has_lit_furnaces() -> bool:
	if station_store != null and station_store.has_method("get_all_lit_furnace_positions"):
		return not station_store.get_all_lit_furnace_positions().is_empty()
	return false


func mark_furnace_visual_dirty(wpos: Vector3i) -> void:
	var coord := _Math.world_to_chunk(wpos.x, wpos.z)
	if _chunks.has(coord):
		_mark_dirty(coord, true)


func _mark_local_and_border_neighbors_dirty(coord: Vector2i, local: Vector3i) -> void:
	_mark_dirty(coord, true)
	if local.x == 0 and _chunks.has(coord + Vector2i(-1, 0)):
		_mark_dirty(coord + Vector2i(-1, 0), true)
	elif local.x == _Math.CHUNK_W - 1 and _chunks.has(coord + Vector2i(1, 0)):
		_mark_dirty(coord + Vector2i(1, 0), true)
	if local.z == 0 and _chunks.has(coord + Vector2i(0, -1)):
		_mark_dirty(coord + Vector2i(0, -1), true)
	elif local.z == _Math.CHUNK_D - 1 and _chunks.has(coord + Vector2i(0, 1)):
		_mark_dirty(coord + Vector2i(0, 1), true)


func mark_block_visual_dirty(wpos: Vector3i, immediate: bool = true) -> void:
	if wpos.y < 0 or wpos.y >= _Math.CHUNK_H:
		return
	var coord := _Math.world_to_chunk(wpos.x, wpos.z)
	if not _chunks.has(coord):
		return
	var local := _Math.world_to_local(wpos.x, wpos.y, wpos.z)
	_mark_local_and_border_neighbors_dirty(coord, local)
	if immediate:
		_schedule_mesh_tasks()


func is_block_solid_for_entity(wpos: Vector3i) -> bool:
	var bid: int = get_block_world(wpos)
	if not _Blocks.is_solid(bid):
		return false
	if bid == _Blocks.PINTU_KAYU and block_meta_store != null and block_meta_store.has_method("is_door_open") and bool(block_meta_store.is_door_open(wpos)):
		return false
	return true


func _get_nearby_positions(pos_dict: Dictionary, pos: Vector3, max_count: int) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	if max_count <= 0 or pos_dict.is_empty():
		return out
	var max_dist_sq: float = CAMPFIRE_LIGHT_RANGE * CAMPFIRE_LIGHT_RANGE
	var candidates: Array[Dictionary] = []
	for raw_pos in pos_dict.keys():
		var wp: Vector3i = raw_pos
		var p := Vector3(float(wp.x) + 0.5, float(wp.y) + 0.5, float(wp.z) + 0.5)
		var dsq: float = p.distance_squared_to(pos)
		if dsq <= max_dist_sq:
			candidates.append({"wpos": wp, "dsq": dsq})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.dsq) < float(b.dsq))
	for i in range(mini(max_count, candidates.size())):
		out.append(candidates[i].wpos)
	return out


func get_nearby_torch_positions(pos: Vector3, max_count: int = 8) -> Array[Vector3i]:
	return _get_nearby_positions(_torches, pos, max_count)


func get_nearby_campfire_positions(pos: Vector3, max_count: int = 8) -> Array[Vector3i]:
	return _get_nearby_positions(_campfires, pos, max_count)


func _ensure_station_light_pool() -> void:
	if not _station_light_pool.is_empty():
		return
	for i in range(MAX_STATION_LIGHTS):
		var light := OmniLight3D.new()
		light.name = "StationLight_%d" % i
		light.light_color = Color(1.0, 0.62, 0.24)
		light.light_energy = 2.0
		light.omni_range = STATION_LIGHT_OMNI_RANGE
		light.omni_attenuation = 1.4
		light.shadow_enabled = false
		light.visible = false
		add_child(light)
		_station_light_pool.append(light)


func refresh_station_lights(viewer_pos: Vector3) -> void:
	_ensure_station_light_pool()
	var max_dist_sq: float = CAMPFIRE_LIGHT_RANGE * CAMPFIRE_LIGHT_RANGE
	var nearby: Array[Dictionary] = []

	var camp_candidates: Array[Dictionary] = []
	for cpos in _campfires.keys():
		var p := Vector3(float(cpos.x) + 0.5, float(cpos.y) + 1.15, float(cpos.z) + 0.5)
		var dsq: float = p.distance_squared_to(viewer_pos)
		if dsq <= max_dist_sq:
			camp_candidates.append({"kind": 0, "pos": p, "dsq": dsq})
	camp_candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.dsq) < float(b.dsq))
	for i in range(mini(MAX_CAMPFIRE_LIGHTS, camp_candidates.size())):
		nearby.append(camp_candidates[i])

	for tpos in _torches.keys():
		var tp := Vector3(float(tpos.x) + 0.5, float(tpos.y) + 0.78, float(tpos.z) + 0.5)
		var tdsq: float = tp.distance_squared_to(viewer_pos)
		if tdsq <= max_dist_sq:
			nearby.append({"kind": 1, "pos": tp, "dsq": tdsq})

	if station_store != null and station_store.has_method("get_all_lit_furnace_positions"):
		for fpos in station_store.get_all_lit_furnace_positions():
			var fp := Vector3(float(fpos.x) + 0.5, float(fpos.y) + 0.55, float(fpos.z) + 1.18)
			var fdsq: float = fp.distance_squared_to(viewer_pos)
			if fdsq <= max_dist_sq:
				nearby.append({"kind": 2, "pos": fp, "dsq": fdsq})

	nearby.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.dsq) < float(b.dsq))
	var count: int = mini(MAX_STATION_LIGHTS, nearby.size())
	var camp_count: int = 0
	_active_station_lights = count
	for i in range(MAX_STATION_LIGHTS):
		var light: OmniLight3D = _station_light_pool[i]
		if i < count:
			var entry: Dictionary = nearby[i]
			var kind: int = int(entry.kind)
			light.position = entry.pos
			if kind == 0:
				camp_count += 1
				light.light_color = Color(1.0, 0.62, 0.24)
				light.light_energy = 1.9 + sin(_flicker_time * 7.5 + float(i) * 1.7) * 0.22
			elif kind == 1:
				light.light_color = Color(1.0, 0.72, 0.34)
				light.light_energy = 1.55 + sin(_flicker_time * 8.2 + float(i) * 2.1) * 0.18
			else:
				light.light_color = Color(1.0, 0.56, 0.20)
				light.light_energy = 1.65 + sin(_flicker_time * 6.8 + float(i) * 1.4) * 0.16
			light.visible = true
		else:
			light.visible = false
	_active_campfire_lights = camp_count


func refresh_campfire_lights(viewer_pos: Vector3) -> void:
	refresh_station_lights(viewer_pos)


func get_active_station_light_count() -> int:
	return _active_station_lights


func get_active_campfire_light_count() -> int:
	return _active_campfire_lights


func is_near_campfire(world_pos: Vector3, radius: float = 7.0) -> bool:
	var r_sq: float = radius * radius
	for cpos in _campfires.keys():
		var p := Vector3(float(cpos.x) + 0.5, float(cpos.y) + 0.5, float(cpos.z) + 0.5)
		if p.distance_squared_to(world_pos) <= r_sq:
			return true
	return false


func is_near_lava(world_pos: Vector3, radius: int = 4) -> bool:
	var cx: int = floori(world_pos.x)
	var cy: int = floori(world_pos.y)
	var cz: int = floori(world_pos.z)
	for dy in range(-2, 3):
		var wy: int = cy + dy
		if wy <= 0 or wy >= _Math.CHUNK_H:
			continue
		for dz in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if get_block_world(Vector3i(cx + dx, wy, cz + dz)) == _Blocks.LAVA:
					return true
	return false


func set_bed_spawn(wpos: Vector3i) -> void:
	_bed_spawn_pos = wpos
	_has_bed_spawn = true


func clear_bed_spawn_if_at(wpos: Vector3i) -> void:
	if _has_bed_spawn and _bed_spawn_pos == wpos:
		_has_bed_spawn = false


func get_bed_spawn_snapshot() -> Array:
	if not _has_bed_spawn:
		return []
	return [_bed_spawn_pos.x, _bed_spawn_pos.y, _bed_spawn_pos.z]


func set_bed_spawn_from_snapshot(arr: Variant) -> void:
	_has_bed_spawn = false
	_bed_spawn_pos = Vector3i.ZERO
	if not (arr is Array) or arr.size() != 3:
		return
	if not ((arr[0] is int or arr[0] is float) and (arr[1] is int or arr[1] is float) and (arr[2] is int or arr[2] is float)):
		return
	var pos := Vector3i(int(arr[0]), int(arr[1]), int(arr[2]))
	if pos.y < 0 or pos.y >= _Math.CHUNK_H:
		return
	_bed_spawn_pos = pos
	_has_bed_spawn = true


func get_respawn_position(default_spawn: Vector3) -> Vector3:
	if _has_bed_spawn:
		var bpos: Vector3i = _bed_spawn_pos
		var bcoord := _Math.world_to_chunk(bpos.x, bpos.z)
		ensure_chunk_sync(bcoord)
		var b_id: int = get_block_world(bpos)
		var head1: int = get_block_world(bpos + Vector3i(0, 1, 0))
		var head2: int = get_block_world(bpos + Vector3i(0, 2, 0))
		if b_id == _Blocks.TIKAR_TIDUR and not _Blocks.is_solid(head1) and not _Blocks.is_solid(head2):
			return Vector3(float(bpos.x) + 0.5, float(bpos.y) + 1.05, float(bpos.z) + 0.5)
		_has_bed_spawn = false

	if not _has_last_campfire or not _campfires.has(_last_campfire_pos):
		return default_spawn
	var cpos: Vector3i = _last_campfire_pos
	var coord := _Math.world_to_chunk(cpos.x, cpos.z)
	ensure_chunk_sync(coord)
	if get_block_world(cpos) != _Blocks.API_UNGGUN:
		_campfires.erase(cpos)
		_has_last_campfire = false
		return default_spawn
	# Prefer adjacent safe spot beside campfire; otherwise stand right above it.
	for off in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		var stand: Vector3i = cpos + Vector3i(off)
		var floor_bid: int = get_block_world(stand + Vector3i(0, -1, 0))
		var b1: int = get_block_world(stand)
		var b2: int = get_block_world(stand + Vector3i(0, 1, 0))
		if _Blocks.is_solid(floor_bid) and (b1 == _Blocks.UDARA or _Blocks.is_cross_plant(b1)) and (b2 == _Blocks.UDARA or _Blocks.is_cross_plant(b2)):
			return Vector3(float(stand.x) + 0.5, float(stand.y) + 0.05, float(stand.z) + 0.5)
	return Vector3(float(cpos.x) + 0.5, float(cpos.y) + 1.05, float(cpos.z) + 0.5)


func set_block_world(wpos: Vector3i, block_id: int, immediate: bool = false) -> bool:
	if wpos.y < 0 or wpos.y >= _Math.CHUNK_H:
		return false
	var coord := _Math.world_to_chunk(wpos.x, wpos.z)
	if not _chunks.has(coord):
		return false
	var local := _Math.world_to_local(wpos.x, wpos.y, wpos.z)
	var chunk = _chunks[coord]
	var prev_id: int = chunk.get_block(local.x, local.y, local.z)
	if prev_id == block_id:
		return false
	chunk.set_block(local.x, local.y, local.z, block_id)

	if block_meta_store != null:
		if block_id == _Blocks.UDARA:
			if block_meta_store.has_method("clear_pos"):
				block_meta_store.clear_pos(wpos)
		else:
			if prev_id == _Blocks.PINTU_KAYU and block_id != _Blocks.PINTU_KAYU and block_meta_store.has_method("remove_door"):
				block_meta_store.remove_door(wpos)
			if _Blocks.is_liquid(prev_id) and not _Blocks.is_liquid(block_id) and block_meta_store.has_method("remove_fluid"):
				block_meta_store.remove_fluid(wpos)
			if prev_id == _Blocks.BIBIT_POHON and block_id != _Blocks.BIBIT_POHON and block_meta_store.has_method("remove_sapling"):
				block_meta_store.remove_sapling(wpos)

	if block_id == _Blocks.API_UNGGUN:
		_campfires[wpos] = true
		_last_campfire_pos = wpos
		_has_last_campfire = true
	elif prev_id == _Blocks.API_UNGGUN:
		_campfires.erase(wpos)
		if _has_last_campfire and _last_campfire_pos == wpos:
			_has_last_campfire = false

	if block_id == _Blocks.OBOR_BAMBU:
		_torches[wpos] = true
	elif prev_id == _Blocks.OBOR_BAMBU:
		_torches.erase(wpos)

	if prev_id == _Blocks.TIKAR_TIDUR and block_id != _Blocks.TIKAR_TIDUR:
		clear_bed_spawn_if_at(wpos)

	if not _deltas.has(coord):
		_deltas[coord] = {}
	_deltas[coord][_Math.local_to_index(local.x, local.y, local.z)] = block_id

	_remove_placement_proxy(wpos)
	_mark_local_and_border_neighbors_dirty(coord, local)

	if immediate:
		if block_id != _Blocks.UDARA:
			_spawn_placement_proxy(wpos, block_id, coord, int(_chunk_version.get(coord, 0)))
		# Immediately dispatch priority worker task without waiting for next _process tick.
		_schedule_mesh_tasks()

	return true


func get_loaded_chunk_count() -> int:
	return _chunks.size()


func get_dirty_queue_size() -> int:
	return _dirty_mesh.size() + _inflight_mesh.size() + get_completed_mesh_queue_size_for_test()


func has_dirty_chunk(coord: Vector2i) -> bool:
	return _dirty_mesh.has(coord)


func clear_dirty_for_test() -> void:
	_dirty_mesh.clear()
	_priority_dirty.clear()


func get_chunk_version_for_test(coord: Vector2i) -> int:
	return int(_chunk_version.get(coord, 0))


func remesh_chunk_sync_for_test(coord: Vector2i, with_collision: bool) -> void:
	_remesh_chunk_sync(coord, with_collision)


func inject_completed_mesh_for_test(coord: Vector2i, mesh_data: Dictionary, version: int, priority: bool) -> void:
	_mutex.lock()
	_completed_mesh.append({"coord": coord, "mesh": mesh_data, "version": version, "priority": priority})
	_mutex.unlock()


func get_completed_mesh_queue_size_for_test() -> int:
	_mutex.lock()
	var sz: int = _completed_mesh.size()
	_mutex.unlock()
	return sz


func get_chunk_node_for_test(coord: Vector2i) -> MeshInstance3D:
	return _chunk_nodes.get(coord, null)


func get_chunk_data_for_test(coord: Vector2i) -> RefCounted:
	return _chunks.get(coord, null)


func get_delta_snapshot() -> Dictionary:
	var out: Dictionary = {}
	for coord in _deltas.keys():
		var c_key: String = "%d,%d" % [coord.x, coord.y]
		var entries: Dictionary = {}
		var src: Dictionary = _deltas[coord]
		for idx in src.keys():
			entries[str(idx)] = int(src[idx])
		out[c_key] = entries
	return out


func set_render_distance(new_dist: int) -> void:
	var clamped: int = clampi(new_dist, 3, 8)
	if clamped == render_distance:
		return
	render_distance = clamped
	_rebuild_desired_list()
	unload_far_chunks_now()
	_refresh_collision_ring()


func has_block_near(world_pos: Vector3, block_id: int, radius: int = 4) -> bool:
	var cx: int = floori(world_pos.x)
	var cy: int = floori(world_pos.y)
	var cz: int = floori(world_pos.z)
	for dy in range(-2, 4):
		var wy: int = cy + dy
		if wy < 0 or wy >= _Math.CHUNK_H:
			continue
		for dz in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if get_block_world(Vector3i(cx + dx, wy, cz + dz)) == block_id:
					return true
	return false


func find_nearest_block_in_radius(center_world: Vector3, block_id: int, radius: float = 4.0) -> Dictionary:
	var r_int: int = maxi(0, ceili(radius))
	var cx: int = floori(center_world.x)
	var cy: int = floori(center_world.y)
	var cz: int = floori(center_world.z)
	var found: bool = false
	var best_pos := Vector3i.ZERO
	var best_dist_sq: float = INF
	for dy in range(-2, 4):
		var wy: int = cy + dy
		if wy < 0 or wy >= _Math.CHUNK_H:
			continue
		for dz in range(-r_int, r_int + 1):
			for dx in range(-r_int, r_int + 1):
				var p := Vector3i(cx + dx, wy, cz + dz)
				if get_block_world(p) != block_id:
					continue
				var block_center := Vector3(float(p.x) + 0.5, float(p.y) + 0.5, float(p.z) + 0.5)
				var d2: float = center_world.distance_squared_to(block_center)
				if d2 < best_dist_sq:
					best_dist_sq = d2
					best_pos = p
					found = true
	return {"found": found, "pos": best_pos}


func get_campfire_snapshot() -> Array:
	var out: Array = []
	for cpos in _campfires.keys():
		out.append([cpos.x, cpos.y, cpos.z])
	if _has_last_campfire and _campfires.has(_last_campfire_pos):
		# Place last active respawn campfire at the tail so reload preserves respawn priority.
		var target := [_last_campfire_pos.x, _last_campfire_pos.y, _last_campfire_pos.z]
		out.erase(target)
		out.append(target)
	return out


func reset_world(new_seed: int, delta_snapshot: Dictionary = {}, campfire_coords: Array = []) -> void:
	# Drain all inflight worker tasks before replacing _world_gen and chunk maps.
	_mutex.lock()
	_shutting_down = true
	_mutex.unlock()
	for tid in _active_task_ids:
		WorkerThreadPool.wait_for_task_completion(tid)
	_active_task_ids.clear()

	_mutex.lock()
	_completed_gen.clear()
	_completed_mesh.clear()
	_shutting_down = false
	_mutex.unlock()

	_inflight_gen.clear()
	_inflight_mesh.clear()
	_dirty_mesh.clear()
	_priority_dirty.clear()
	_chunk_version.clear()

	_clear_all_proxies()
	for node in _chunk_nodes.values():
		if is_instance_valid(node):
			node.queue_free()
	_chunk_nodes.clear()
	for body in _chunk_bodies.values():
		if is_instance_valid(body):
			body.queue_free()
	_chunk_bodies.clear()
	_chunks.clear()
	_deltas.clear()
	_campfires.clear()
	_torches.clear()
	_has_last_campfire = false
	_has_bed_spawn = false
	_bed_spawn_pos = Vector3i.ZERO
	if block_meta_store != null and block_meta_store.has_method("clear_all"):
		block_meta_store.clear_all()
	_active_station_lights = 0
	_active_campfire_lights = 0
	for light in _station_light_pool:
		if is_instance_valid(light):
			light.visible = false

	world_seed = new_seed
	_world_gen = _WorldGen.new(world_seed)
	_last_stream_chunk = Vector2i(999999, 999999)

	for raw_ck in delta_snapshot.keys():
		var parts: PackedStringArray = str(raw_ck).split(",")
		if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
			continue
		var coord := Vector2i(parts[0].to_int(), parts[1].to_int())
		var entries: Variant = delta_snapshot[raw_ck]
		if not (entries is Dictionary):
			continue
		var clean_map: Dictionary = {}
		for raw_idx in entries.keys():
			var idx_str: String = str(raw_idx)
			if not idx_str.is_valid_int():
				continue
			var idx: int = idx_str.to_int()
			if idx < 0 or idx >= _Math.CHUNK_VOLUME:
				continue
			var raw_val: Variant = entries[raw_idx]
			if not (raw_val is int or raw_val is float):
				continue
			var bid: int = int(raw_val)
			if bid < _Blocks.UDARA or bid > _Blocks.MAX_BLOCK_ID:
				continue
			clean_map[idx] = bid
			if bid == _Blocks.OBOR_BAMBU:
				var tl: Vector3i = _Math.index_to_local(idx)
				_torches[Vector3i(coord.x * _Math.CHUNK_W + tl.x, tl.y, coord.y * _Math.CHUNK_D + tl.z)] = true
		if not clean_map.is_empty():
			_deltas[coord] = clean_map

	for raw_c in campfire_coords:
		if raw_c is Array and raw_c.size() == 3:
			if not ((raw_c[0] is int or raw_c[0] is float) and (raw_c[1] is int or raw_c[1] is float) and (raw_c[2] is int or raw_c[2] is float)):
				continue
			var cp := Vector3i(int(raw_c[0]), int(raw_c[1]), int(raw_c[2]))
			if cp.y >= 0 and cp.y < _Math.CHUNK_H:
				_campfires[cp] = true
				_last_campfire_pos = cp
				_has_last_campfire = true
