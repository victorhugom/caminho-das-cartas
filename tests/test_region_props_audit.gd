## RC2 (playtest): objective prop-placement errors in the generated Void World decor. Measured on the real regions:
## standing decor must not sit on the arrival point, a key, a pedestal, a dungeon facade, a bridge head, nor on the void
## (unless it is a rim piece, which is deliberately on the edge); two standing props must not be stacked on each other.
extends GdUnitTestSuite

var _previous_scene: Node


func before_test() -> void:
	_previous_scene = get_tree().current_scene
	get_tree().current_scene = self


func after_test() -> void:
	get_tree().current_scene = _previous_scene
	Globals.player = null


func _standing(region: Region) -> Array[Sprite2D]:
	var out: Array[Sprite2D] = []
	for child in region.get_children():
		if child is Sprite2D and child.has_meta(&"decor_kind"):
			out.append(child)
	return out


func _violations(region: Region) -> Dictionary:
	var v := {"void": 0, "keep_out": 0, "stacked": 0, "total": 0}
	var floor_cells := {}
	for cell in region.ground.get_used_cells():
		floor_cells[cell] = true
	var no_decor: Dictionary = region.get_meta("no_decor_cells", {})
	var keep_out: Array[Vector2] = [region.get_meta(&"arrival_point", region.player.global_position)]
	for node in region.get_children():
		if node is RegionPedestal or node is PickableGoldKey:
			keep_out.append((node as Node2D).global_position)
	var facades: Array[Rect2] = []
	for e in region.entrances:
		facades.append(e.facade_rect().grow(4.0))
	var sprites := _standing(region)
	v["total"] = sprites.size()
	for i in sprites.size():
		var s := sprites[i]
		var base := s.global_position  # origin = the feet (offset lifts the art)
		var cell := region.ground.local_to_map(region.ground.to_local(base))
		if not bool(s.get_meta(&"decor_rim", false)) and not floor_cells.has(cell):
			v["void"] += 1
		if no_decor.has(cell):
			v["keep_out"] += 1
		for p in keep_out:
			if base.distance_to(p) < 24.0:
				v["keep_out"] += 1
		for f in facades:
			if f.has_point(base):
				v["keep_out"] += 1
		for j in range(i + 1, sprites.size()):
			if base.distance_to(sprites[j].global_position) < 6.0:
				v["stacked"] += 1
	return v


func test_generated_props_have_no_objective_placement_errors_in_any_region() -> void:
	var report := {}
	for id: String in WorldMap.REGIONS:
		Globals.start_new_run()
		var region := (load(WorldMap.REGIONS[id]["scene"]) as PackedScene).instantiate() as Region
		add_child(region)
		for i in 6:
			await get_tree().process_frame
		var v := _violations(region)
		report[id] = v
		prints("PROPS", id, v)
		region.free()
		await get_tree().process_frame
	for id: String in report:
		var v: Dictionary = report[id]
		(
			assert_int(int(v["void"]) + int(v["keep_out"]) + int(v["stacked"]))
			. override_failure_message("%s: %s" % [id, str(v)])
			. is_equal(0)
		)
