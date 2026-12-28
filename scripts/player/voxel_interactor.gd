class_name VoxelInteractor
extends Node3D

signal slot_changed(slot_index: int, block_id: int)

const _Blocks := preload("res://scripts/core/block_registry.gd")
const _Math := preload("res://scripts/core/voxel_math.gd")

const PLAYER_HALF_W: float = 0.35
const PLAYER_HEIGHT: float = 1.75

@export var reach: float = 6.0
@export var chunk_manager: Node3D
@export var player_body: CharacterBody3D
@export var camera: Camera3D
@export var inventory: Node
@export var block_physics: Node

var _fallback_hotbar: Array[int] = []
var _selected_slot: int = 0
var _current_hit: Dictionary = {"hit": false}
var _highlight_mesh: MeshInstance3D


static func overlaps_player(block_pos: Vector3i, player_feet_pos: Vector3) -> bool:
	var bmin := Vector3(float(block_pos.x), float(block_pos.y), float(block_pos.z))
	var bmax := bmin + Vector3.ONE
	var pmin := Vector3(player_feet_pos.x - PLAYER_HALF_W, player_feet_pos.y, player_feet_pos.z - PLAYER_HALF_W)
	var pmax := Vector3(player_feet_pos.x + PLAYER_HALF_W, player_feet_pos.y + PLAYER_HEIGHT, player_feet_pos.z + PLAYER_HALF_W)
	return (
		bmin.x < pmax.x and bmax.x > pmin.x
		and bmin.y < pmax.y and bmax.y > pmin.y
		and bmin.z < pmax.z and bmax.z > pmin.z
	)


func _ready() -> void:
	_fallback_hotbar = _Blocks.hotbar_blocks()
	_create_highlight_box()
	if inventory != null and inventory.has_signal("inventory_changed"):
		inventory.inventory_changed.connect(_on_inventory_changed)
	slot_changed.emit(_selected_slot, get_selected_block())


func _on_inventory_changed() -> void:
	slot_changed.emit(_selected_slot, get_selected_block())


func _create_highlight_box() -> void:
	_highlight_mesh = MeshInstance3D.new()
	_highlight_mesh.name = "TargetHighlight"
	_highlight_mesh.top_level = true
	_highlight_mesh.visible = false

	var mesh := ArrayMesh.new()
	var s: float = 0.004
	var lo: float = -s
	var hi: float = 1.0 + s
	var c := [
		Vector3(lo, lo, lo), Vector3(hi, lo, lo), Vector3(hi, lo, hi), Vector3(lo, lo, hi),
		Vector3(lo, hi, lo), Vector3(hi, hi, lo), Vector3(hi, hi, hi), Vector3(lo, hi, hi),
	]
	var edges: Array[int] = [
		0, 1, 1, 2, 2, 3, 3, 0,
		4, 5, 5, 6, 6, 7, 7, 4,
		0, 4, 1, 5, 2, 6, 3, 7,
	]
	var verts := PackedVector3Array()
	for idx in edges:
		verts.append(c[idx])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.1, 0.08, 0.05, 0.9)
	mesh.surface_set_material(0, mat)

	_highlight_mesh.mesh = mesh
	add_child(_highlight_mesh)


func get_selected_block() -> int:
	if inventory != null and inventory.has_method("get_slot"):
		var slot: Dictionary = inventory.get_slot(_selected_slot)
		return int(slot.get("block_id", _Blocks.UDARA))
	if _fallback_hotbar.is_empty():
		return _Blocks.BATU
	return _fallback_hotbar[_selected_slot]


func get_selected_slot() -> int:
	return _selected_slot


func _select_slot(idx: int) -> void:
	_selected_slot = posmod(idx, 8)
	slot_changed.emit(_selected_slot, get_selected_block())


func _process(_delta: float) -> void:
	if camera == null or chunk_manager == null or not chunk_manager.has_method("get_block_world"):
		return
	var origin: Vector3 = camera.global_position
	var dir: Vector3 = -camera.global_transform.basis.z
	_current_hit = _Math.raycast_dda(origin, dir, reach, chunk_manager.get_block_world)

	if _highlight_mesh != null:
		if _current_hit.get("hit", false):
			var b: Vector3i = _current_hit.block
			_highlight_mesh.global_position = Vector3(float(b.x), float(b.y), float(b.z))
			_highlight_mesh.visible = true
		else:
			_highlight_mesh.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		return

	for i in range(1, 9):
		if event.is_action_pressed("slot_%d" % i):
			_select_slot(i - 1)
			return

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_select_slot(_selected_slot - 1)
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_select_slot(_selected_slot + 1)
			return

	if event.is_action_pressed("break_block"):
		_try_break()
	elif event.is_action_pressed("place_block"):
		_try_place()


func _try_break() -> void:
	if not _current_hit.get("hit", false) or chunk_manager == null:
		return
	var bid: int = int(_current_hit.get("block_id", _Blocks.UDARA))
	if not _Blocks.is_breakable(bid):
		return
	var pos: Vector3i = _current_hit.block
	if chunk_manager.set_block_world(pos, _Blocks.UDARA):
		if inventory != null and inventory.has_method("add_item"):
			inventory.add_item(bid, 1)
		if block_physics != null and block_physics.has_method("on_block_broken"):
			block_physics.on_block_broken(pos, bid)


func _try_place() -> void:
	if not _current_hit.get("hit", false) or chunk_manager == null:
		return
	var normal: Vector3i = _current_hit.get("normal", Vector3i.ZERO)
	if normal == Vector3i.ZERO:
		return
	var place_pos: Vector3i = _current_hit.block + normal
	if place_pos.y <= 0 or place_pos.y >= _Math.CHUNK_H:
		return
	var existing: int = int(chunk_manager.get_block_world(place_pos))
	if existing != _Blocks.UDARA and not _Blocks.is_liquid(existing):
		return
	var bid: int = get_selected_block()
	if bid == _Blocks.UDARA:
		return
	if _Blocks.is_solid(bid) and player_body != null:
		if overlaps_player(place_pos, player_body.global_position):
			return
	if chunk_manager.set_block_world(place_pos, bid):
		if inventory != null and inventory.has_method("consume_slot"):
			inventory.consume_slot(_selected_slot, 1)
		if block_physics != null and block_physics.has_method("on_block_placed"):
			block_physics.on_block_placed(place_pos, bid)
