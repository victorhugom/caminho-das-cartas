class_name OrnateDivider
extends Control
## A kit divider (`UiOrnament`) centred in its rect, drawn at its own pixel size and never stretched. Decorative only.

@export var rel := "dividers/divider_01.png":
	set(value):
		rel = value
		_fit()
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fit()


func _fit() -> void:
	var tex := UiOrnament.texture(rel)
	if tex != null:
		custom_minimum_size = tex.get_size()
		size = tex.get_size()


func _draw() -> void:
	UiOrnament.draw_centered(self, rel, size * 0.5)
