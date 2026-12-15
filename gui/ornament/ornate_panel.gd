class_name OrnatePanel
extends Control
## A decorative panel of the ornamental kit as a node: draws the nine-patch of `kind` at uniform pixel scale `px` and
## NOTHING else (no input, no content). Other nodes are laid out on top of it. Replaces every hand-drawn box.

@export var kind: UiOrnament.Frame = UiOrnament.Frame.PLAIN:
	set(value):
		kind = value
		queue_redraw()
## size of one art pixel in view units (1 in the 1152x648 UI space)
@export var px := 1.0:
	set(value):
		px = maxf(value, 1.0)
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	UiOrnament.draw_panel(self, Rect2(Vector2.ZERO, size), kind, px)
