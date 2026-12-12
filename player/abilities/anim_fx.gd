class_name AnimFx
extends AnimatedSprite2D
## One-shot effect driven by a SpriteFrames of the art packs (V03: cura, brasa, telegrafia...). It plays ONE animation,
## frees itself when it ends and never decides damage, timing or resources: pure presentation (art V03).
## Nearest filter, centred (the frames of the packs have their pivot at the centre of the canvas). `speed` rescales the
## playback only (1.0 = the FPS stored in the resource), so an effect can be matched to the real timing of a mechanic.

signal finished_fx


## Plays `animation` of `frames` at `at` (world space) under `parent`; null when there is nothing to play.
static func spawn(
	parent: Node, frames: SpriteFrames, animation: StringName, at: Vector2, speed := 1.0, fx_z := 2
) -> AnimFx:
	if parent == null or frames == null or not frames.has_animation(animation):
		return null
	var fx := AnimFx.new()
	fx.sprite_frames = frames
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx.centered = true
	fx.z_index = fx_z
	fx.speed_scale = speed
	parent.add_child(fx)
	fx.global_position = at
	fx.animation_finished.connect(fx._on_finished)
	fx.play(animation)
	return fx


func _on_finished() -> void:
	finished_fx.emit()
	queue_free()
