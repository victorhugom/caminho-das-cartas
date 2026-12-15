class_name DropFrame
extends Control
## A hand space on the table (tarot draw): the kit's square panel; `hot` (a card is about to land here) adds a dashed
## gold outline, a SHAPE cue so the state never depends on colour alone.

var hot := false:
	set(value):
		if value != hot:
			hot = value
			queue_redraw()


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	UiOrnament.draw_panel(self, rect, UiOrnament.Frame.SQUARE)
	if not hot:
		return
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for k in 4:
		draw_dashed_line(corners[k], corners[(k + 1) % 4], UiTokens.GOLD, 3.0, 8.0)
