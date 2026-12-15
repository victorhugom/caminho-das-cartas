class_name HudBase
extends Control
## The bottom base of the fan HUD, in two parts so the hand can sit BETWEEN them: WINGS (the side pieces of the bar and
## the portrait + life frame; drawn behind the life orbs) and CENTER (the arched centre piece; drawn in front of the
## cards, which hides the lower part of the hand with no mask). Full-rect, purely decorative: it never takes the mouse.
## RC5 (UI Polish V01): every piece is the ornamental kit (`UiOrnament`), placed 1:1 so nothing is stretched. The
## portrait is the ORIGINAL sprite of the Maguinho (idle_down, frame 120), not a cutout.

enum Part { WINGS, CENTER }

const SHEET := preload("res://assets/player/littlemage-Sheet.png")
## idle_down frame 120 of the 64x64 grid (10 columns): the hood and face
const PORTRAIT_REGION := Rect2(22.0, 768.0 + 24.0, 20.0, 20.0)
const BAR_REL := "hud/hud_bar_base.png"
const CENTER_REL := "hud/hud_bar_front.png"
const RING_REL := "hud/portrait_ring.png"

@export var part: Part = Part.WINGS
## life groups the frame must hold (set by the Hud when the maximum life changes)
var life_groups := 3:
	set(value):
		if value != life_groups:
			life_groups = value
			queue_redraw()
## Lobby: the combat HUD (cards, mana, ammunition) is off, so the bar draws its own centre piece and the strip never
## shows a hole. In combat the AbilityHud draws the centre in front of the cards and this stays false.
var fill_center := false:
	set(value):
		if value != fill_center:
			fill_center = value
			queue_redraw()
var _portrait: AtlasTexture
var _center_image: Image


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_portrait = AtlasTexture.new()
	_portrait.atlas = SHEET
	_portrait.region = PORTRAIT_REGION


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


## true when the centre piece paints an opaque pixel at `view_point` (viewport units): that spot of the hand is hidden.
func covers(view_point: Vector2) -> bool:
	if _center_image == null:
		_center_image = UiOrnament.texture(CENTER_REL).get_image()
	var rect := HudGeometry.rect_to_view(Rect2(HudGeometry.BASE_CENTER_POS, HudGeometry.BASE_CENTER_SIZE), size)
	if not rect.has_point(view_point):
		return false
	var local := (view_point - rect.position) / HudGeometry.scale_for(size)
	var x := clampi(int(local.x), 0, _center_image.get_width() - 1)
	var y := clampi(int(local.y), 0, _center_image.get_height() - 1)
	return _center_image.get_pixel(x, y).a > 0.1


func _draw() -> void:
	var s := HudGeometry.scale_for(size)
	if part == Part.CENTER:
		_draw_center()
		return
	if fill_center:
		_draw_center()
	var bar := HudGeometry.rect_to_view(Rect2(HudGeometry.BAR_POS, HudGeometry.BAR_SIZE), size)
	draw_texture_rect(UiOrnament.texture(BAR_REL), bar, false)
	_draw_life_frame(s)
	var ring_pos := HudGeometry.to_view_tl(
		HudGeometry.PORTRAIT_CENTER - Vector2.ONE * HudGeometry.PORTRAIT_RING * 0.5, size
	)
	var ring := Rect2(ring_pos, Vector2.ONE * HudGeometry.PORTRAIT_RING * s)
	draw_texture_rect(UiOrnament.texture(RING_REL), ring, false)
	var face_side := roundf(HudGeometry.PORTRAIT_FACE * s)  # 20 px of sprite (hood + face) in the ring's opening
	var face_centre := ring.get_center()
	draw_texture_rect(
		_portrait, Rect2((face_centre - Vector2.ONE * face_side * 0.5).round(), Vector2.ONE * face_side), false
	)


func _draw_center() -> void:
	var rect := HudGeometry.rect_to_view(Rect2(HudGeometry.BASE_CENTER_POS, HudGeometry.BASE_CENTER_SIZE), size)
	draw_texture_rect(UiOrnament.texture(CENTER_REL), rect, false)


## The frame of the life: the kit's panel, at the HUD scale, around the portrait ring and the life groups.
func _draw_life_frame(s: float) -> void:
	var rect := HudGeometry.life_panel_rect(life_groups)
	var tl := HudGeometry.to_view_tl(rect.position, size).round()
	var br := HudGeometry.to_view_tl(rect.end, size).round()
	UiOrnament.draw_panel(self, Rect2(tl, br - tl), UiOrnament.Frame.PLAIN, s)
