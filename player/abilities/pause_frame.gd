class_name PauseFrame
extends Control
## A decorative panel of the pause menu, drawn with the HUD's own frame (`HudBase.draw_frame`) so the pause menu and the
## bar look like one piece. It never takes input and holds nothing: other nodes are laid out on top of it.

## size of one art pixel, in view units
var px := 2.0:
	set(value):
		px = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	HudBase.draw_frame(self, Rect2(Vector2.ZERO, size), px)
