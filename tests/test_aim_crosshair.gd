## M1 Final Polish: the aiming crosshair (position, hotspot, one cursor system, pause/dialog/touch behaviour).
## Logic and geometry only: whether the cross LOOKS right is for a human (playtest.md).
extends GdUnitTestSuite

const FAR := Vector2(5000, 5000)
const BASIC_PROJECTILE := "res://player/projectile/playerProjectile/basic_projectile.tres"
const SHOOTER_SCENE := "res://player/character_components/shooter.tscn"

var _root: Node2D
var _previous_scene: Node


func before_test() -> void:
	CardAim.deterministic_input = true
	_previous_scene = get_tree().current_scene
	_root = Node2D.new()
	_root.add_child(Node2D.new())
	get_tree().root.add_child(_root)
	get_tree().current_scene = _root


func after_test() -> void:
	CardAim.deterministic_input = false
	get_tree().paused = false
	get_tree().current_scene = _previous_scene
	_root.queue_free()


## A body stand-in like the Player: [Back, Sprite, Front] siblings and the aim added last.
func _body() -> Dictionary:
	var body := Node2D.new()
	body.position = FAR
	_root.add_child(body)
	var back := Node2D.new()
	back.name = "Back"
	body.add_child(back)
	var sprite := Node2D.new()
	sprite.name = "Sprite"
	body.add_child(sprite)
	var front := Node2D.new()
	front.name = "Front"
	body.add_child(front)
	var aim := CardAim.new()
	aim.position = Vector2(0, -16)
	aim.body_sprite = sprite
	body.add_child(aim)
	return {"body": body, "sprite": sprite, "aim": aim}


func _aim_at(aim: CardAim, deg: float) -> void:
	aim.aim_override = Vector2.from_angle(deg_to_rad(deg))
	await get_tree().process_frame


func _wall(center: Vector2, size: Vector2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = 8
	body.position = FAR + center
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)
	_root.add_child(body)
	return body


# ---- crosshair ---------------------------------------------------------------------------------------------------


class Subject:
	extends Node2D
	var is_dying := false


func _crosshair() -> Dictionary:
	var subject := Subject.new()
	_root.add_child(subject)
	var aim := CardAim.new()
	subject.add_child(aim)
	var cross := AimCrosshair.new()
	cross.card_aim = aim
	cross.subject = subject
	_root.add_child(cross)
	aim.set_mouse_view_position(Vector2(123.5, 77.25))
	return {"subject": subject, "aim": aim, "cross": cross}


func test_crosshair_is_visible_at_the_real_mouse_position_during_gameplay() -> void:
	var parts := _crosshair()
	var cross := parts.cross as AimCrosshair
	await get_tree().process_frame
	assert_bool(cross.crosshair_visible).is_true()
	assert_vector(cross.draw_position).is_equal(Vector2(123.5, 77.25))
	assert_int(cross.wanted_mouse_mode).is_equal(Input.MOUSE_MODE_HIDDEN)  # one cursor system: the OS one is hidden
	(parts.aim as CardAim).set_mouse_view_position(Vector2(10.0, 20.0))
	await get_tree().process_frame
	assert_vector(cross.draw_position).is_equal(Vector2(10.0, 20.0))  # it follows the mouse every frame


func test_crosshair_does_not_depend_on_the_orbit_card_or_the_camera() -> void:
	var parts := _crosshair()
	var cross := parts.cross as AimCrosshair
	var aim := parts.aim as CardAim
	await get_tree().process_frame
	var before := cross.draw_position
	aim.orbit_center_offset = Vector2(40, 40)  # move the card orbit around: the crosshair does not care
	aim.aim_override = Vector2.UP
	(parts.subject as Node2D).position = Vector2(300, 300)
	await get_tree().process_frame
	assert_vector(cross.draw_position).is_equal(before)


func test_crosshair_hotspot_is_the_exact_centre_and_the_cross_is_symmetric() -> void:
	var rects := AimCrosshair.ink_rects()
	assert_vector(rects[0].get_center()).is_equal(Vector2.ZERO)  # centre pixel centred on the hotspot
	assert_vector(rects[0].size).is_equal(Vector2.ONE)
	for r in rects:
		var mirrored_x := Rect2(-r.end.x, r.position.y, r.size.x, r.size.y)
		var mirrored_y := Rect2(r.position.x, -r.end.y, r.size.x, r.size.y)
		assert_bool(rects.has(mirrored_x)).override_failure_message("x mirror of %s" % r).is_true()
		assert_bool(rects.has(mirrored_y)).override_failure_message("y mirror of %s" % r).is_true()
	# small and minimal: 1 px lines, total reach under 8 px, so it never hides the target it points at
	var reach := 0.0
	for r in rects:
		reach = maxf(reach, maxf(absf(r.position.x), maxf(absf(r.end.x), maxf(absf(r.position.y), absf(r.end.y)))))
	assert_float(reach).is_less(8.0)


func test_crosshair_hides_and_restores_the_cursor_when_paused() -> void:
	var parts := _crosshair()
	var cross := parts.cross as AimCrosshair
	await get_tree().process_frame
	assert_bool(cross.crosshair_visible).is_true()
	get_tree().paused = true  # the pause screen: the subject stops processing, the crosshair (ALWAYS) keeps watching
	await get_tree().process_frame
	await get_tree().process_frame
	assert_bool(cross.crosshair_visible).is_false()
	assert_int(cross.wanted_mouse_mode).is_equal(Input.MOUSE_MODE_VISIBLE)  # conventional cursor
	get_tree().paused = false
	await get_tree().process_frame
	assert_bool(cross.crosshair_visible).is_true()
	assert_int(cross.wanted_mouse_mode).is_equal(Input.MOUSE_MODE_HIDDEN)


func test_crosshair_hides_during_a_dialog() -> void:
	# a dialog disables the player exactly like this (props/lilia.gd)
	var parts := _crosshair()
	var cross := parts.cross as AimCrosshair
	var subject := parts.subject as Node
	await get_tree().process_frame
	subject.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().process_frame
	assert_bool(cross.crosshair_visible).is_false()
	assert_int(cross.wanted_mouse_mode).is_equal(Input.MOUSE_MODE_VISIBLE)
	subject.process_mode = Node.PROCESS_MODE_INHERIT
	await get_tree().process_frame
	assert_bool(cross.crosshair_visible).is_true()


func test_crosshair_hides_while_dying_and_when_the_mouse_is_outside_the_view() -> void:
	var parts := _crosshair()
	var cross := parts.cross as AimCrosshair
	await get_tree().process_frame
	(parts.subject as Subject).is_dying = true  # death screen
	await get_tree().process_frame
	assert_bool(cross.crosshair_visible).is_false()
	(parts.subject as Subject).is_dying = false
	(parts.aim as CardAim).set_mouse_view_position(Vector2(-50.0, 10.0))  # outside the window
	await get_tree().process_frame
	assert_bool(cross.crosshair_visible).is_false()


func test_crosshair_is_not_shown_on_touch_and_a_real_mouse_brings_it_back() -> void:
	var parts := _crosshair()
	var cross := parts.cross as AimCrosshair
	await get_tree().process_frame
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	cross._input(touch)
	await get_tree().process_frame
	assert_bool(cross.touch_mode).is_true()
	assert_bool(cross.crosshair_visible).is_false()
	# a mouse event synthesised from touch must not bring it back
	var emulated := InputEventMouseMotion.new()
	emulated.device = InputEvent.DEVICE_ID_EMULATION
	cross._input(emulated)
	assert_bool(cross.touch_mode).is_true()
	# a real (scripted-device) mouse does
	var mouse := InputEventMouseMotion.new()
	mouse.device = CardAim.SCRIPTED_DEVICE
	cross._input(mouse)
	await get_tree().process_frame
	assert_bool(cross.touch_mode).is_false()
	assert_bool(cross.crosshair_visible).is_true()


func test_crosshair_is_off_for_non_mouse_aim_sources() -> void:
	var parts := _crosshair()
	var cross := parts.cross as AimCrosshair
	(parts.aim as CardAim).aim_source = CardAim.AimSource.MOVE_DIRECTION  # what mobile uses
	await get_tree().process_frame
	assert_bool(cross.crosshair_visible).is_false()


func test_a_scripted_run_never_touches_the_real_os_cursor() -> void:
	assert_bool(AimCrosshair.deterministic_run()).is_true()  # before_test turned it on
	var before := Input.mouse_mode
	var parts := _crosshair()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_int(Input.mouse_mode).is_equal(before)
	assert_bool((parts.cross as AimCrosshair).crosshair_visible).is_true()


func test_no_second_cursor_system_remains() -> void:
	var src := FileAccess.get_file_as_string("res://player/character_components/card_aim.gd")
	assert_bool(src.contains("set_custom_mouse_cursor")).is_false()
	assert_bool(src.contains("use_custom_cursor")).is_false()
