class_name CardDropView
extends Node2D
## Every card drop in the world looks the same: the approved tarot BACK (assets/cards/face_v03/verso.png) lying on the
## ground. Nothing here depends on which card it is, so the identity (name, element, art) is only revealed AFTER it
## is collected. A slow float and a few motes of light are decoration only: both are skipped on reduced motion.

const SCALE := 0.3  # 88x132 -> ~26x40 world px: about the size of the player
const FLOAT_PX := 2.5
const FLOAT_SECONDS := 1.7
const MOTES := 5  # deliberately few: cheap on phones

## RC11: the mana-capacity card carries the mana symbol (the approved orb art) over the tarot back, so it reads as "a mana
## card" before it is collected; it is the only drop that is not anonymous, because it is a capacity upgrade, not a card to play.
const MANA_MARK: Texture2D = preload("res://assets/props/pickups_v03/mana_estatico.png")
const MANA_MARK_SCALE := 0.3

var sprite: Sprite2D
var mana_mark: Sprite2D
var with_mana_mark := false
var motes: CPUParticles2D
var _tween: Tween


## Adds the view to `parent` at `at` and returns it.
static func attach(parent: Node, at := Vector2.ZERO, mana_symbol := false) -> CardDropView:
	var view := CardDropView.new()
	view.with_mana_mark = mana_symbol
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
	if with_mana_mark:
		mana_mark = Sprite2D.new()
		mana_mark.name = "ManaMark"
		mana_mark.texture = MANA_MARK
		mana_mark.scale = Vector2(MANA_MARK_SCALE, MANA_MARK_SCALE)
		mana_mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.add_child(mana_mark)  # follows the card's float
		mana_mark.scale = Vector2.ONE * (MANA_MARK_SCALE / SCALE)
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
