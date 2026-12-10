class_name CardDropView
extends Node2D
## Every card drop in the world looks the same: the approved tarot BACK (assets/cards/face_v03/verso.png) lying on the
## ground. Nothing here depends on which card it is, so the identity (name, element, art) is only revealed AFTER it
## is collected. A slow float and a few motes of light are decoration only: both are skipped on reduced motion.

const SCALE := 0.3  # 88x132 -> ~26x40 world px: about the size of the player
const FLOAT_PX := 2.5
const FLOAT_SECONDS := 1.7
const MOTES := 5  # deliberately few: cheap on phones

var sprite: Sprite2D
var motes: CPUParticles2D
var _tween: Tween


## Adds the view to `parent` at `at` and returns it.
static func attach(parent: Node, at := Vector2.ZERO) -> CardDropView:
	var view := CardDropView.new()
	view.name = "CardDropView"
	view.position = at
	parent.add_child(view)
	return view


func _ready() -> void:
	z_index = 1
	sprite = Sprite2D.new()
	sprite.name = "Back"
	sprite.texture = UiTokens.face_back()
	sprite.scale = Vector2(SCALE, SCALE)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(sprite)
	if not UiTokens.motion_on():
		return
	motes = CPUParticles2D.new()
	motes.name = "Motes"
	motes.amount = MOTES
	motes.lifetime = 1.6
	motes.local_coords = true
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(10, 14)
	motes.direction = Vector2.UP
	motes.spread = 25.0
	motes.gravity = Vector2.ZERO
	motes.initial_velocity_min = 4.0
	motes.initial_velocity_max = 9.0
	motes.scale_amount_min = 1.0
	motes.scale_amount_max = 1.6
	motes.color = Color(0.94, 0.83, 0.51, 0.8)
	add_child(motes)
	_tween = create_tween().set_loops()
	_tween.tween_property(sprite, "position:y", -FLOAT_PX, FLOAT_SECONDS * 0.5).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(sprite, "position:y", FLOAT_PX, FLOAT_SECONDS * 0.5).set_trans(Tween.TRANS_SINE)
