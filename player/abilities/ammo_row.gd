class_name AmmoRow
extends Control
## The ONE ammunition indicator of the fan HUD: a single row of yellow dots above the hand, bound to the SELECTED card
## (never to the hover). One dot per use granted by one mana payment; a dot goes dark as the use is consumed. Hidden
## when there is no selection or the card has no per-activation charges (the infinite basic shot never shows it).
## The numbers come from the real state (`CardCharges`); nothing here spends or grants anything.

const FULL := preload("res://assets/gui/hud_leque_v01/municao/cheia_9x9.png")
const EMPTY := preload("res://assets/gui/hud_leque_v01/municao/vazia_9x9.png")

var total := 0
var left := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


## total <= 1 or no selection (`total` 0): hidden.
func set_state(new_total: int, new_left: int) -> void:
	new_left = clampi(new_left, 0, maxi(new_total, 0))
	if new_total == total and new_left == left:
		return
	total = new_total
	left = new_left
	visible = total > 1
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	if total <= 1:
		return
	var side := roundf(HudGeometry.AMMO_DOT * HudGeometry.scale_for(size))
	var centres := HudGeometry.ammo_centers(total, size)
	for i in total:
		var texture: Texture2D = FULL if i < left else EMPTY
		draw_texture_rect(texture, Rect2((centres[i] - Vector2(side, side) * 0.5).round(), Vector2(side, side)), false)
