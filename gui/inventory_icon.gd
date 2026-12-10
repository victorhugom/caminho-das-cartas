class_name InventoryIcon
extends Control
## The inventory shortcut of the HUD: a small fan of three tarot backs (the approved verso, no new art) and, on a
## keyboard, a discreet "Tab" keycap. No permanent explanatory text. On touch the same fan is drawn inside the round
## inventory button (TouchControls) and the key hint is left out. Purely decorative: input is handled elsewhere.

const CARD_PX := Vector2(26, 39)  # the 88x132 back, ~0.3 scale
const FAN_DEG := [-14.0, 0.0, 14.0]
const FAN_SHIFT := [Vector2(-9, 2), Vector2(0, 0), Vector2(9, 2)]

## false on touch devices: the button itself is the shortcut, a key name would be noise
var show_key := true


func _init() -> void:
	custom_minimum_size = Vector2(56, 58)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_fan(self, Vector2(size.x * 0.5, size.y * 0.5 - 2.0), 1.0, 0.92)
	if show_key:
		draw_keycap(self, Vector2(size.x - 22.0, size.y - 14.0), "Tab")


## The three fanned backs centred on `center`; `unit` scales the whole drawing, `alpha` fades it.
static func draw_fan(canvas: CanvasItem, center: Vector2, unit: float, alpha: float) -> void:
	var tex := UiTokens.face_back()
	if tex == null:
		return
	var tint := Color(1, 1, 1, alpha)
	for i in 3:
		canvas.draw_set_transform(center + (FAN_SHIFT[i] as Vector2) * unit, deg_to_rad(FAN_DEG[i]), Vector2.ONE)
		var rect := Rect2(-CARD_PX * unit * 0.5, CARD_PX * unit)
		canvas.draw_texture_rect(tex, rect, false, tint)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A tiny keycap: dark plate, thin line, muted letters. Meant to be noticed only when looked for.
static func draw_keycap(canvas: CanvasItem, at: Vector2, text: String) -> void:
	var font := UiTokens.font()
	var size := 9
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 8.0
	var plate := Rect2(at, Vector2(width, 14.0))
	canvas.draw_rect(plate, Color(UiTokens.INK, 0.8))
	canvas.draw_rect(plate, Color(UiTokens.LINE, 0.9), false, 1.0)
	canvas.draw_string(font, at + Vector2(4.0, 10.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, UiTokens.MUTED)
