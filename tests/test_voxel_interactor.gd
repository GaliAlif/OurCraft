extends RefCounted

const InteractorScript := preload("res://scripts/player/voxel_interactor.gd")


func test_place_rejects_player_overlap() -> String:
	var feet := Vector3(5.5, 25.0, 5.5)
	if not InteractorScript.overlaps_player(Vector3i(5, 25, 5), feet):
		return "block at feet (5,25,5) must overlap player"
	if not InteractorScript.overlaps_player(Vector3i(5, 26, 5), feet):
		return "block at head (5,26,5) must overlap player"
	if InteractorScript.overlaps_player(Vector3i(5, 27, 5), feet):
		return "block above head (5,27,5) must not overlap player"
	if InteractorScript.overlaps_player(Vector3i(6, 25, 5), feet):
		return "adjacent block (6,25,5) must not overlap centered player"
	# Edge-straddling case: player standing near x=5.8 overlaps (6,25,5) because 5.8 + 0.35 > 6.0
	if not InteractorScript.overlaps_player(Vector3i(6, 25, 5), Vector3(5.8, 25.0, 5.5)):
		return "straddling player capsule must overlap (6,25,5)"
	return "OK"
