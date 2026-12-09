class_name SheetFx
extends Sprite2D
## One-shot effect from a V2.2 sprite strip (8 frames of 32x32 in one row, 12 FPS, nearest filter, centre pivot).
## Plays once and frees itself. Pure visual: it never decides damage or timing of anything (Sprint 04).

const FRAMES := 8


## Plays `texture` at `at` (world space) under `parent`. `fps` <= 0 = 12 (the pack's speed).
static func play(parent: Node, texture: Texture2D, at: Vector2, fps := 12.0, rot := 0.0, fx_scale := 1.0) -> SheetFx:
	if parent == null or texture == null:
		return null
	var fx := SheetFx.new()
	fx.texture = texture
	fx.hframes = FRAMES
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx.rotation = rot
	fx.scale = Vector2(fx_scale, fx_scale)
	fx._fps = fps if fps > 0.0 else 12.0
	parent.add_child(fx)
	fx.global_position = at
	return fx


var _fps := 12.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta
	var index := int(_clock * _fps)
	if index >= FRAMES:
		queue_free()
		return
	frame = index
