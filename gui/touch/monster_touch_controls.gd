class_name MonsterTouchControls
extends CanvasLayer
## Twin-stick controls of the Ultimate's monster form (RC3). The Maguinho (and his TouchControls) leaves the tree
## while the monster is alive, and the monster only reads the keyboard actions; this small layer, owned by the monster
## and freed with it, gives the same two sticks: the left one moves, the right one punches toward its direction while
## held, and the round button throws the monster's special attack (key Q). Everything goes through the keyboard's own
## input actions, so the monster needs no touch code of its own. When the monster returns to Maguinho this layer is
## freed and every action it held is released.

const MOVE_ACTIONS := ["ui_left", "ui_right", "ui_up", "ui_down"]

var monster: SausageMonster
var router := TouchAimRouter.new()
var layout := {}
var _canvas: Control
var _move_vector := Vector2.ZERO
var _aim_direction := Vector2.ZERO
var _aim_active := false
var _special_finger := -1
var _origins := {"move": Vector2.ZERO, "aim": Vector2.ZERO}


func _ready() -> void:
	layer = 3
	router.moved.connect(_on_moved)
	router.aimed.connect(_on_aimed)
	_canvas = _Canvas.new()
	(_canvas as _Canvas).controls = self
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_canvas)
	get_viewport().size_changed.connect(relayout)
	relayout()


func _exit_tree() -> void:
	if Player.reparenting:
		return
	_release_all()


func relayout() -> void:
	var view := get_viewport().get_visible_rect().size
	var inset := Vector4.ZERO
	if DisplayServer.get_name() != "headless":
		inset = TouchLayout.insets(DisplayServer.get_display_safe_area(), DisplayServer.screen_get_size(), view)
	var prefs := TouchLayoutPrefs.current()
	layout = TouchLayout.compute(view, inset, prefs)
	router.move_dead_zone = prefs.move_dead_zone
	router.aim_dead_zone = prefs.aim_dead_zone
	_canvas.modulate.a = prefs.opacity
	_canvas.queue_redraw()


func _physics_process(_delta: float) -> void:
	if monster == null or not is_instance_valid(monster):
		return
	if _aim_active and not monster.is_atatcking and not monster.is_transforming:
		monster.last_anim_direction = _four_way(_aim_direction)
		_tap("ui_attack")  # the monster's own attack input: same punch, same animation, same hit box
	_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if layout.is_empty():
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.canceled:
			router.touch_cancelled(touch.index)
			_lift_special(touch.index)
		elif touch.pressed:
			if _press(touch.index, touch.position):
				get_viewport().set_input_as_handled()
		elif _special_finger == touch.index:
			_lift_special(touch.index)
			get_viewport().set_input_as_handled()
		elif router.finger_known(touch.index):
			router.release(touch.index)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if router.finger_known(drag.index):
			router.drag(drag.index, drag.position)
			get_viewport().set_input_as_handled()
		elif drag.index == _special_finger:
			get_viewport().set_input_as_handled()


func _press(finger: int, at: Vector2) -> bool:
	if router.finger_known(finger) or finger == _special_finger:
		return false
	if (layout["ultimate"] as Rect2).grow(10.0).has_point(at) and _special_finger < 0:
		_special_finger = finger
		if monster != null and not monster.is_transforming:
			if _aim_direction != Vector2.ZERO:
				monster.last_anim_direction = _four_way(_aim_direction)
			_tap("ui_special_attack")
		return true
	if (layout["move_zone"] as Rect2).has_point(at):
		_origins["move"] = at
		return router.press(finger, TouchAimRouter.Pad.MOVE, at, float(layout["move_radius"]))
	if (layout["aim_zone"] as Rect2).has_point(at):
		_origins["aim"] = at
		return router.press(finger, TouchAimRouter.Pad.AIM, at, float(layout["aim_radius"]))
	return false


func _lift_special(finger: int) -> void:
	if finger == _special_finger:
		_special_finger = -1


func _on_moved(vector: Vector2) -> void:
	_move_vector = vector
	Input.action_press("ui_right", maxf(vector.x, 0.0))
	Input.action_press("ui_left", maxf(-vector.x, 0.0))
	Input.action_press("ui_down", maxf(vector.y, 0.0))
	Input.action_press("ui_up", maxf(-vector.y, 0.0))


func _on_aimed(direction: Vector2, _strength: float, active: bool) -> void:
	_aim_active = active
	if active:
		_aim_direction = direction


func _release_all() -> void:
	for action: String in MOVE_ACTIONS:
		Input.action_release(action)
	_aim_active = false
	_special_finger = -1
	router.cancel_all()


func _tap(action: String) -> void:
	var down := InputEventAction.new()
	down.action = action
	down.pressed = true
	Input.parse_input_event(down)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)


## The monster has four facings: the aim direction snapped to the nearest (the same names its animations use).
static func _four_way(direction: Vector2) -> String:
	if absf(direction.x) >= absf(direction.y):
		return "right" if direction.x >= 0.0 else "left"
	return "down" if direction.y >= 0.0 else "up"


class _Canvas:
	extends Control

	var controls: MonsterTouchControls

	func _draw() -> void:
		if controls == null or controls.layout.is_empty():
			return
		_stick("move", TouchAimRouter.Pad.MOVE, controls.layout["move_home"], controls.layout["move_radius"])
		_stick("aim", TouchAimRouter.Pad.AIM, controls.layout["aim_home"], controls.layout["aim_radius"])
		var rect: Rect2 = controls.layout["ultimate"]
		var c := rect.get_center()
		var held := controls._special_finger >= 0
		draw_circle(c, rect.size.x * 0.5, Color(UiTokens.INK, 0.9 if held else 0.62))
		draw_arc(c, rect.size.x * 0.5, 0.0, TAU, 32, UiTokens.GOLD if held else UiTokens.LINE, 2.0)
		var font := UiTokens.font()
		draw_string(font, c + Vector2(-5.0, 5.0), "Q", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiTokens.PAPER)

	func _stick(key: String, pad: int, home: Vector2, radius: float) -> void:
		var live := controls.router.is_held(pad)
		var base: Vector2 = controls._origins[key] if live else home
		var alpha := 0.55 if live else 0.28
		draw_circle(base, radius, Color(UiTokens.INK, alpha * 0.7))
		draw_arc(base, radius, 0.0, TAU, 40, Color(UiTokens.LINE, alpha + 0.2), 2.0)
		var vector := (
			controls._move_vector
			if key == "move"
			else (controls._aim_direction if controls._aim_active else Vector2.ZERO)
		)
		draw_circle(base + vector * radius, 26.0, Color(UiTokens.GOLD, alpha + 0.2))
