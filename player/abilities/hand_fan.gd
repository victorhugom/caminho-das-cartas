class_name HandFan
extends Control
## The hand of 3 cards laid out as a fan (HUD em leque V01): the cards rest tilted and half hidden behind the foreground
## base, a pointed card rises straightened (hover, temporary) and the selected card stays raised (persistent). Hover is
## read by POLLING the mouse position: no control here takes input, so a click on the hand can never swallow an attack
## (the hand is picked with 1-3 / touch as before). The pointer hits the VISIBLE part of the card AT REST (stable: it
## does not move when a card rises, so the fan cannot flicker), and a raised card keeps the hover while it is under it.

const SMOOTH_SECONDS := 0.055  # ~170 ms to settle (exponential approach)

var slots: Array[Control] = []
var base: HudBase  # the foreground centre: the part of a card under it is not hittable
## Callable returning the pointer position in viewport units (empty = the viewport mouse)
var pointer_source := Callable()
var hover := -1
var selected := -1
var _current: Array[Dictionary] = []
var _targets: Array[int] = []  # HudGeometry.Pose per slot (probes)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true  # nothing of the hand is ever painted below the base
	set_anchors_preset(Control.PRESET_TOP_LEFT)  # its size is set by the HUD: the viewport width, down to the base bottom


func add_slot(slot: Control) -> void:
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE  # the hand is never a mouse target
	slot.size = HudGeometry.CARD_SIZE
	slot.custom_minimum_size = HudGeometry.CARD_SIZE
	slot.pivot_offset = HudGeometry.CARD_SIZE * 0.5
	add_child(slot)
	slots.append(slot)
	_targets.append(HudGeometry.Pose.REST)
	_current.append({})


func pose_of(slot: int) -> int:
	return _targets[slot]


## Topmost card whose visible rest area contains `point` (viewport units); -1 = none. Right-most card is on top.
func pick(point: Vector2) -> int:
	if base != null and base.covers(point):
		return -1
	for i in range(slots.size() - 1, -1, -1):
		if Geometry2D.is_point_in_polygon(point, HudGeometry.rest_polygon(i, size)):
			return i
	return -1


func _process(delta: float) -> void:
	if slots.is_empty() or size.x <= 0.0 or not is_visible_in_tree():
		return
	update_hover(_pointer())
	var k := 1.0 if not UiTokens.motion_on() else 1.0 - exp(-delta / SMOOTH_SECONDS)
	for i in slots.size():
		step_slot(i, k)


## Where the pointer is, in viewport units (the same space as the fan). `pointer_source` (set by the HUD) is the CardAim
## cursor: the real mouse in play, the scripted one in a deterministic scenario. Off-screen / unavailable = far away.
func _pointer() -> Vector2:
	var point := Vector2(-10000.0, -10000.0)
	if pointer_source.is_valid():
		point = pointer_source.call()
	else:
		point = get_viewport().get_mouse_position()
	return point if get_viewport().get_visible_rect().has_point(point) else Vector2(-10000.0, -10000.0)


## Hover rule: keep the card we already hold while the pointer is over its RAISED shape, else pick from the rest shapes.
func update_hover(point: Vector2) -> void:
	if hover >= 0:
		var raised := HudGeometry.pose_polygon(HudGeometry.hand_pose_view(hover, HudGeometry.Pose.HOVER, size))
		if Geometry2D.is_point_in_polygon(point, raised) and not (base != null and base.covers(point)):
			return
	hover = pick(point)


func step_slot(i: int, k: float) -> void:
	var pose := HudGeometry.Pose.REST
	if i == selected:
		pose = HudGeometry.Pose.SELECTED
	elif i == hover:
		pose = HudGeometry.Pose.HOVER
	_targets[i] = pose
	var target := HudGeometry.hand_pose_view(i, pose, size)
	var cur: Dictionary = _current[i]
	if cur.is_empty():
		cur = target
	else:
		cur = {
			"center": (cur["center"] as Vector2).lerp(target["center"], k),
			"scale": lerpf(float(cur["scale"]), float(target["scale"]), k),
			"rot": lerp_angle(float(cur["rot"]), float(target["rot"]), k)
		}
	_current[i] = cur
	var slot := slots[i]
	slot.scale = Vector2.ONE * float(cur["scale"])
	slot.rotation = float(cur["rot"])
	slot.position = (cur["center"] as Vector2) - slot.size * 0.5
	slot.z_index = 1 if pose != HudGeometry.Pose.REST else 0
	var card := slot.get_node_or_null("Card") as CardWidget
	if card != null:
		card.hovered = i == hover and i != selected
