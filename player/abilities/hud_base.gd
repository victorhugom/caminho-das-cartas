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

## colours sampled from the bar's own pixel art (ala_tile_16x15 / centro_leque_176x40)
const FRAME_RIM := Color8(90, 66, 78)
const FRAME_LIGHT := Color8(159, 120, 105)
const FRAME_BODY := Color8(29, 27, 44, 235)
const FRAME_GOLD := Color8(189, 134, 62)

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
		_center_image = CENTER_TEX.get_image()
	var rect := HudGeometry.rect_to_view(Rect2(HudGeometry.BASE_CENTER_POS, HudGeometry.BASE_CENTER_SIZE), size)
	if not rect.has_point(view_point):
		return false
	var local := (view_point - rect.position) / HudGeometry.scale_for(size)
	var source_x := HudGeometry.center_source_x(local.x)
	if source_x < 0.0:
		return false
	return (
		(
			_center_image
			. get_pixel(
				clampi(int(source_x), 0, _center_image.get_width() - 1),
				clampi(int(local.y), 0, _center_image.get_height() - 1)
			)
			. a
		)
		> 0.1
	)


func _draw() -> void:
	var s := HudGeometry.scale_for(size)
	if part == Part.CENTER:
		for piece in HudGeometry.center_pieces(size):
			draw_texture_rect_region(CENTER_TEX, piece["dst"], piece["src"])
		return
	if fill_center:
		for piece in HudGeometry.center_pieces(size):
			draw_texture_rect_region(CENTER_TEX, piece["dst"], piece["src"])
	_draw_wing(HudGeometry.TERMINAL_LEFT_X + HudGeometry.TERMINAL_SIZE.x, HudGeometry.BASE_CENTER_POS.x, s)
	_draw_wing(HudGeometry.BASE_CENTER_POS.x + HudGeometry.BASE_CENTER_SIZE.x, HudGeometry.TERMINAL_RIGHT_X, s)
	draw_texture_rect(
		TERM_L, _rect(Vector2(HudGeometry.TERMINAL_LEFT_X, HudGeometry.TERMINAL_Y), HudGeometry.TERMINAL_SIZE), false
	)
	draw_texture_rect(
		TERM_R, _rect(Vector2(HudGeometry.TERMINAL_RIGHT_X, HudGeometry.TERMINAL_Y), HudGeometry.TERMINAL_SIZE), false
	)
	_draw_life_frame(s)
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


## The frame of the life: the bar's own frame (see `draw_frame`), around the portrait and the life groups.
func _draw_life_frame(s: float) -> void:
	var rect := HudGeometry.life_panel_rect(life_groups)
	var tl := HudGeometry.to_view_tl(rect.position, size).round()
	var br := HudGeometry.to_view_tl(rect.end, size).round()
	draw_frame(self, Rect2(tl, br - tl), maxf(roundf(s), 1.0))


## The HUD's frame, reusable by any menu so they all share one identity: outer rim, light edge, dark body, chamfered
## corners like the arch of the centre piece and the gold studs of its ornament line. Pure drawing, no new art.
## `px` is the size of one art pixel in view units; `canvas` must be inside its own _draw().
static func draw_frame(canvas: CanvasItem, r: Rect2, px: float) -> void:
	var cut := px * 3.0
	canvas.draw_colored_polygon(_chamfered(r, cut), FRAME_RIM)
	canvas.draw_colored_polygon(
		_chamfered(Rect2(r.position + Vector2.ONE * px, r.size - Vector2.ONE * px * 2.0), cut - px), FRAME_LIGHT
	)
	canvas.draw_colored_polygon(
		_chamfered(Rect2(r.position + Vector2.ONE * px * 2.0, r.size - Vector2.ONE * px * 4.0), cut - px * 2.0),
		FRAME_BODY
	)
	var stud := Vector2.ONE * px * 2.0
	for corner: Vector2 in [Vector2(r.position.x, r.end.y), r.end]:
		canvas.draw_rect(Rect2(corner - stud * 0.5, stud), FRAME_GOLD)


static func _chamfered(r: Rect2, c: float) -> PackedVector2Array:
	c = maxf(c, 0.0)
	return PackedVector2Array(
		[
			r.position + Vector2(c, 0.0),
			Vector2(r.end.x - c, r.position.y),
			Vector2(r.end.x, r.position.y + c),
			Vector2(r.end.x, r.end.y - c),
			Vector2(r.end.x - c, r.end.y),
			Vector2(r.position.x + c, r.end.y),
			Vector2(r.position.x, r.end.y - c),
			Vector2(r.position.x, r.position.y + c),
		]
	)
