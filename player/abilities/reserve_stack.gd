class_name ReserveStack
extends Control
## The reserve as a physical pile of card backs (Sprint 07): the approved ornamental back (88x132, nearest), one layer
## per card up to MAX_LAYERS (so the thickness is proportional to the reserve and capped), tiny deterministic offsets
## between layers so the layers read, an empty-pile state, and a riffle animation for the shuffle.
## It never draws more than MAX_LAYERS textures, however large the reserve is. The exact number is shown by the caller.

const MAX_LAYERS := 16
const FACE := UiTokens.CARD

var count := 0:
	set(value):
		var clamped := maxi(value, 0)
		if clamped != count:
			count = clamped
			queue_redraw()
## 0..1 riffle amplitude while shuffling; `phase` is its oscillation
var agitation := 0.0
var phase := 0.0
var _tween: Tween


func _init() -> void:
	custom_minimum_size = FACE + Vector2(MAX_LAYERS, MAX_LAYERS)
	size = custom_minimum_size
	pivot_offset = Vector2(FACE.x / 2.0, FACE.y / 2.0 + MAX_LAYERS)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Layers drawn for the current reserve: proportional to it, 0 when empty, capped.
func layers() -> int:
	return mini(count, MAX_LAYERS)


func is_empty() -> bool:
	return count <= 0


## Where the top card sits (local): cards dealt from the pile start here.
func top_offset() -> Vector2:
	return Vector2(0, MAX_LAYERS - maxi(layers() - 1, 0))


## The small per-layer shift (-1, 0 or 1 px) that makes the layers visible; deterministic, never random per frame.
static func jitter(layer: int) -> int:
	return (layer * 7 + 3) % 3 - 1


## Riffle shuffle: odd and even layers slide apart and interleave again.
func agitate(seconds: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var length := UiTokens.dur(seconds)
	if length <= 0.0 or is_empty():
		return
	_tween = create_tween()
	_tween.tween_method(_set_riffle, 0.0, 1.0, length)
	_tween.tween_callback(_set_riffle.bind(0.0))


func _set_riffle(t: float) -> void:
	agitation = 0.0 if t <= 0.0 or t >= 1.0 else sin(PI * t)
	phase = t * TAU * 3.0
	queue_redraw()


func _draw() -> void:
	var back := UiTokens.face_back()
	if is_empty():
		_draw_empty()
		return
	var n := layers()
	for i in n:
		var side := 1.0 if i % 2 == 0 else -1.0
		var riffle := roundf(side * agitation * sin(phase) * 12.0) if agitation > 0.0 else 0.0
		var at := Vector2(roundf(MAX_LAYERS / 2.0) + jitter(i) + riffle, MAX_LAYERS - i)
		var shade := 0.5 + 0.5 * float(i + 1) / float(n)
		draw_texture(back, at, Color(shade, shade, shade))
		draw_rect(Rect2(at.x, at.y + FACE.y - 1.0, FACE.x, 1.0), UiTokens.OUTLINE)  # the edge of this layer


func _draw_empty() -> void:
	var box := Rect2(Vector2(roundf(MAX_LAYERS / 2.0), MAX_LAYERS), FACE)
	var color := UiTokens.MUTED
	draw_dashed_line(box.position, box.position + Vector2(FACE.x, 0), color, 2.0, 6.0)
	draw_dashed_line(box.position + Vector2(FACE.x, 0), box.end, color, 2.0, 6.0)
	draw_dashed_line(box.end, box.position + Vector2(0, FACE.y), color, 2.0, 6.0)
	draw_dashed_line(box.position + Vector2(0, FACE.y), box.position, color, 2.0, 6.0)
	var c := box.get_center()
	draw_line(c + Vector2(-12, -12), c + Vector2(12, 12), color, 3.0)
	draw_line(c + Vector2(-12, 12), c + Vector2(12, -12), color, 3.0)
