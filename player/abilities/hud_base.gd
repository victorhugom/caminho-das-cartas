class_name HudBase
extends Control
## The bottom base of the fan HUD, in two parts so the hand can sit BETWEEN them: WINGS (side wings, terminals and the
## portrait; drawn behind the life orbs) and CENTER (the arched centre piece; drawn in front of the cards, which hides
## the lower part of the hand with no mask). Full-rect, purely decorative: it never takes the mouse.
## Art: `assets/gui/hud_leque_v01` (V01). The portrait is the ORIGINAL sprite of the Maguinho (idle_down, frame 120),
## not the delivered cutout.

enum Part { WINGS, CENTER }

const DIR := "res://assets/gui/hud_leque_v01/"
const CENTER_TEX := preload(DIR + "base/centro_leque_176x40.png")
const TILE_TEX := preload(DIR + "base/ala_tile_16x15.png")
const TERM_L := preload(DIR + "base/terminal_esq_30x20.png")
const TERM_R := preload(DIR + "base/terminal_dir_30x20.png")
const RING := preload(DIR + "retrato/aro_38x38.png")
const SHEET := preload("res://assets/player/littlemage-Sheet.png")
## idle_down frame 120 of the 64x64 grid (10 columns): the hood and face
const PORTRAIT_REGION := Rect2(22.0, 768.0 + 24.0, 20.0, 20.0)

@export var part: Part = Part.WINGS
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
		_center_image = CENTER_TEX.get_image()
	var rect := HudGeometry.rect_to_view(Rect2(HudGeometry.BASE_CENTER_POS, HudGeometry.BASE_CENTER_SIZE), size)
	if not rect.has_point(view_point):
		return false
	var local := (view_point - rect.position) / HudGeometry.scale_for(size)
	return (
		(
			_center_image
			. get_pixel(
				clampi(int(local.x), 0, _center_image.get_width() - 1),
				clampi(int(local.y), 0, _center_image.get_height() - 1)
			)
			. a
		)
		> 0.1
	)


func _draw() -> void:
	var s := HudGeometry.scale_for(size)
	if part == Part.CENTER:
		draw_texture_rect(
			CENTER_TEX,
			HudGeometry.rect_to_view(Rect2(HudGeometry.BASE_CENTER_POS, HudGeometry.BASE_CENTER_SIZE), size),
			false
		)
		return
	_draw_wing(HudGeometry.TERMINAL_LEFT_X + HudGeometry.TERMINAL_SIZE.x, HudGeometry.BASE_CENTER_POS.x, s)
	_draw_wing(HudGeometry.BASE_CENTER_POS.x + HudGeometry.BASE_CENTER_SIZE.x, HudGeometry.TERMINAL_RIGHT_X, s)
	draw_texture_rect(
		TERM_L, _rect(Vector2(HudGeometry.TERMINAL_LEFT_X, HudGeometry.TERMINAL_Y), HudGeometry.TERMINAL_SIZE), false
	)
	draw_texture_rect(
		TERM_R, _rect(Vector2(HudGeometry.TERMINAL_RIGHT_X, HudGeometry.TERMINAL_Y), HudGeometry.TERMINAL_SIZE), false
	)
	var ring_pos := HudGeometry.to_view_tl(
		HudGeometry.PORTRAIT_CENTER - Vector2.ONE * HudGeometry.PORTRAIT_RING * 0.5, size
	)
	var ring := Rect2(ring_pos, Vector2.ONE * HudGeometry.PORTRAIT_RING * s)
	draw_texture_rect(RING, ring, false)
	var face_side := roundf(30.0 * s)  # 20 px of sprite (hood + face) in a 30 design px window
	var face_centre := ring.get_center()
	draw_texture_rect(
		_portrait, Rect2((face_centre - Vector2.ONE * face_side * 0.5).round(), Vector2.ONE * face_side), false
	)


## repeats the 16x15 tile between two design x (the last tile is cropped, never stretched)
func _draw_wing(from_x: float, to_x: float, _s: float) -> void:
	var x := from_x
	while x < to_x - 0.001:
		var w := minf(HudGeometry.WING_TILE_W, to_x - x)
		var src := Rect2(0.0, 0.0, w, HudGeometry.WING_H)
		draw_texture_rect_region(TILE_TEX, _rect(Vector2(x, HudGeometry.WING_Y), Vector2(w, HudGeometry.WING_H)), src)
		x += w


func _rect(design_pos: Vector2, design_size: Vector2) -> Rect2:
	return HudGeometry.rect_to_view(Rect2(design_pos, design_size), size)
