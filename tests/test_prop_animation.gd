# gdlint: disable=max-public-methods
## RC12: the props of the playable world move (plants: 4 frames at 5 fps; braziers: flickering light), through the
## real region composition, without duplicating a sprite, a light or a collision and without moving a foot/pivot.
extends GdUnitTestSuite

var _root: Node2D
var _previous_scene: Node
var _extra: Array[Node] = []
var _saved_reduce: bool


func before_test() -> void:
	_saved_reduce = UiTokens.reduce_motion
	UiTokens.reduce_motion = false
	_previous_scene = get_tree().current_scene
	_root = Node2D.new()
	_root.add_child(Node2D.new())
	get_tree().root.add_child(_root)
	get_tree().current_scene = _root
	Globals.player = null


func after_test() -> void:
	UiTokens.reduce_motion = _saved_reduce
	get_tree().paused = false
	for node in _extra:
		if is_instance_valid(node):
			node.free()
	_extra.clear()
	get_tree().current_scene = _previous_scene
	_root.free()
	Globals.player = null


func _sprite(frames := 4) -> Sprite2D:
	var sprite: Sprite2D = auto_free(Sprite2D.new())
	sprite.texture = load("res://assets/environment/corruption/01/planta_original_4frames.png")
	sprite.hframes = frames
	return sprite


func test_a_plant_cycles_its_four_frames_at_five_fps_and_wraps() -> void:
	var animator: PropAnimator = auto_free(PropAnimator.new())
	var sprite := _sprite()
	animator.add_hframes(sprite, 4, 0.0)
	assert_int(sprite.frame).is_equal(0)
	var seen := [sprite.frame]
	for i in 8:
		animator.advance(0.2)  # one frame at 5 fps
		animator.step()
		seen.append(sprite.frame)
	assert_array(seen).is_equal([0, 1, 2, 3, 0, 1, 2, 3, 0])


func test_plants_do_not_all_move_in_step() -> void:
	var animator: PropAnimator = auto_free(PropAnimator.new())
	var a := _sprite()
	var b := _sprite()
	animator.add_hframes(a, 4, 0.0)
	animator.add_hframes(b, 4, 2.0)
	animator.advance(0.1)
	animator.step()
	assert_int(a.frame).is_not_equal(b.frame)


func test_reduced_motion_keeps_every_prop_at_rest() -> void:
	var animator: PropAnimator = auto_free(PropAnimator.new())
	var sprite := _sprite()
	var light: PointLight2D = auto_free(PointLight2D.new())
	light.energy = 0.7
	animator.add_hframes(sprite, 4, 2.0)
	animator.add_flicker(light, 1.0)
	UiTokens.reduce_motion = true
	animator.advance(3.0)
	animator._process(0.5)
	assert_int(sprite.frame).is_equal(2)
	assert_float(light.energy).is_equal_approx(0.7, 0.0001)


func test_the_flicker_stays_around_the_base_energy_and_never_goes_dark() -> void:
	var animator: PropAnimator = auto_free(PropAnimator.new())
	var light: PointLight2D = auto_free(PointLight2D.new())
	light.energy = 0.5
	animator.add_flicker(light, 0.0)
	var low := 99.0
	var high := 0.0
	for i in 200:
		animator.advance(0.05)
		animator.step()
		low = minf(low, light.energy)
		high = maxf(high, light.energy)
	assert_float(low).is_greater(0.5 * (1.0 - PropAnimator.FLICKER_AMOUNT) - 0.001)
	assert_float(high).is_less(0.5 * (1.0 + PropAnimator.FLICKER_AMOUNT) + 0.001)
	assert_float(high - low).is_greater(0.02)  # it really moves


func test_far_props_are_not_stepped() -> void:
	var animator: PropAnimator = auto_free(PropAnimator.new())
	_root.add_child(animator)
	var player := Node2D.new()
	player.position = Vector2.ZERO
	_root.add_child(player)
	Globals.player = player
	var near := _sprite()
	var far := _sprite()
	_root.add_child(near)
	_root.add_child(far)
	far.position = Vector2(PropAnimator.ACTIVE_RADIUS + 400.0, 0.0)
	animator.add_hframes(near, 4, 0.0)
	animator.add_hframes(far, 4, 0.0)
	animator._process(0.45)  # a scan + a step: 2.25 frames
	assert_int(near.frame).is_not_equal(0)
	assert_int(far.frame).is_equal(0)
	Globals.player = null


func test_the_animator_stops_with_the_pause() -> void:
	var animator := PropAnimator.new()
	_root.add_child(animator)
	get_tree().paused = true
	assert_bool(animator.can_process()).is_false()  # pausable: the pause/inventory screens freeze the props
	get_tree().paused = false
	assert_bool(animator.can_process()).is_true()


# ---- the real regions ----------------------------------------------------------------------


func _region(id: String) -> Region:
	Globals.start_new_run()
	Globals.current_run().world.arrival = ""
	var region := (load(WorldMap.REGIONS[id]["scene"]) as PackedScene).instantiate() as Region
	add_child(region)
	_extra.append(region)
	return region


func test_the_composition_of_every_region_animates_its_plants_and_braziers_without_duplicating_anything() -> void:
	var animated_total := 0
	for id in ["01_despertar", "03_descoberta", "05_corrupcao"]:
		var spec := RegionComposition.data_for(id)
		var objects: Array = spec["objects"]
		var plants := objects.filter(func(o: Dictionary) -> bool: return o.has("anim"))
		var lights := objects.filter(func(o: Dictionary) -> bool: return o.has("light"))
		var blocks := objects.filter(func(o: Dictionary) -> bool: return o.has("block"))
		var region := _region(id)
		var composition := region.composition
		assert_object(composition).is_not_null()
		# plants with frames + braziers' light + (playtest RC12) every single-drawing prop that gets generated frames
		var singles := objects.filter(
			func(o: Dictionary) -> bool:
				var file := str(o["tex"]).get_file()
				return (
					not o.has("anim")
					and (o.has("light") or file in ["tocha.png", "flor_grande.png", "vegetation.png"] or file.begins_with("arvore_"))
				)
		)
		assert_int(composition.animator.animated_count()).is_equal(plants.size() + lights.size() + singles.size())
		animated_total += composition.animator.animated_count()
		# nothing is duplicated: one root, one sprite per object; one light per brazier; one body per blocking object
		assert_int(composition.count).is_equal(objects.size())
		var sprites := 0
		var point_lights := 0
		var bodies := 0
		for root in composition.get_children():
			if root is PropAnimator:
				continue
			sprites += root.get_children().filter(func(n: Node) -> bool: return n is Sprite2D).size()
			point_lights += root.get_children().filter(func(n: Node) -> bool: return n is PointLight2D).size()
			bodies += root.get_children().filter(func(n: Node) -> bool: return n is StaticBody2D).size()
		assert_int(sprites).is_equal(objects.size())
		assert_int(point_lights).is_equal(lights.size())
		assert_int(bodies).is_equal(blocks.size())
	assert_int(animated_total).is_greater(10)


func test_the_plants_move_in_the_running_region_and_keep_their_pivot_position_and_order() -> void:
	var region := _region("03_descoberta")
	var composition := region.composition
	var animated: Array[Dictionary] = []
	for entry: Dictionary in composition.animator._sprites:
		if entry.has("rects"):  # the plants cut from a sheet (the generated single-drawing frames have their own tests)
			animated.append(entry)
	assert_int(animated.size()).is_greater(3)
	var starts := {}
	var before: Array[Vector2] = []
	for entry in animated:
		var sprite := entry["node"] as Sprite2D
		before.append(sprite.offset)
		starts[entry["index"]] = true
		assert_bool(sprite.get_parent().y_sort_enabled or composition.y_sort_enabled).is_true()
	assert_int(starts.size()).is_greater(1)  # not synchronized
	var first_rects := animated.map(func(e: Dictionary) -> Rect2: return (e["node"] as Sprite2D).region_rect)
	composition.animator.advance(0.2)
	composition.animator.step()
	var moved := 0
	for i in animated.size():
		var sprite := animated[i]["node"] as Sprite2D
		if sprite.region_rect != first_rects[i]:
			moved += 1
		assert_vector(sprite.offset).is_equal(before[i])  # the pivot (foot) never changes, only the cut
		assert_vector(sprite.region_rect.size).is_equal(Vector2(31, 62))
	assert_int(moved).is_equal(animated.size())


func test_every_frame_of_the_plant_has_the_same_foot() -> void:
	# the 4 cuts are centred on the plant and end on the same bottom row, so a constant sprite offset is the foot of all
	for n in range(1, 7):
		var texture := load("res://assets/world/regions/0%d/vegetation.png" % n) as Texture2D
		var image := texture.get_image()
		var spec := RegionComposition.data_for(WorldMap.MAIN[n - 1])
		var seen := false
		for entry: Dictionary in spec["objects"]:
			if not entry.has("anim"):
				continue
			seen = true
			for r: Array in entry["anim"]["rects"]:
				var bottom := -1
				var left := 9999
				var right := -1
				for y in range(int(r[1]), int(r[1]) + int(r[3])):
					for x in range(int(r[0]), int(r[0]) + int(r[2])):
						if image.get_pixel(x, y).a > 0.0:
							bottom = maxi(bottom, y)
							left = mini(left, x)
							right = maxi(right, x)
				assert_int(bottom).is_equal(222)  # same bottom row in the 4 frames
				assert_float(float(left + right) * 0.5 - float(int(r[0]) + 15)).is_between(-1.5, 1.5)  # centred
			break
		if n <= 6:
			assert_bool(seen).is_true()
