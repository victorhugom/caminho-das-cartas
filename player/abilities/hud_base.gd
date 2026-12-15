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
const PLATE_TOP_REL := "hud/life_plate_top.png"
const PLATE_BOTTOM_REL := "hud/life_plate_bottom.png"
const CURL_REL := "ornaments/curl_right.png"
const BODY := Color(0.137, 0.114, 0.204)  # the bar body colour of the kit (35, 29, 52)
const CAP := 9.0  # width of the slanted end of the plates, in sprite pixels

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
	_draw_bar()
	_draw_sockets(s)
	_draw_life_frame(s)
	var ring_pos := HudGeometry.to_view_tl(
		HudGeometry.PORTRAIT_CENTER - Vector2.ONE * HudGeometry.PORTRAIT_RING * 0.5, size
	)
	var ring := Rect2(ring_pos, Vector2.ONE * HudGeometry.PORTRAIT_RING * s)
	draw_circle(ring.get_center(), ring.size.x * 0.5 - s, BODY)
	draw_texture_rect(UiOrnament.texture(RING_REL), ring, false)
	var face_side := roundf(HudGeometry.PORTRAIT_FACE * s)  # 20 px of sprite (hood + face) in the ring's opening
	var face_centre := ring.get_center()
	draw_texture_rect(
		_portrait, Rect2((face_centre - Vector2.ONE * face_side * 0.5).round(), Vector2.ONE * face_side), false
	)


## The compact bar: terminals and the arch untouched, the plain straight line shortened (see `HudGeometry.BAR_TRIM`).
func _draw_bar() -> void:
	var tex := UiOrnament.texture(BAR_REL)
	var h := HudGeometry.BAR_SIZE.y
	var cap := HudGeometry.BAR_CAP
	var trim := HudGeometry.BAR_TRIM
	var mid := 301.0  # first source column of the right half
	var src_w := HudGeometry.BAR_SRC_W
	var x := HudGeometry.BAR_POS.x
	# [source x, source width] in drawing order, placed contiguously
	var runs: Array[Vector2] = [
		Vector2(0.0, cap),
		Vector2(cap + trim, mid - cap - trim),
		Vector2(mid, src_w - cap - trim - mid),
		Vector2(src_w - cap, cap)
	]
	for run in runs:
		var dest := HudGeometry.rect_to_view(Rect2(Vector2(x, HudGeometry.BAR_POS.y), Vector2(run.y, h)), size)
		draw_texture_rect_region(tex, dest, Rect2(run.x, 0.0, run.y, h))
		x += run.y


## The cradles that belong to the bar itself: the key counter (left segment) and the ammunition (right segment). The
## mana cradle is drawn by the mana row, because it grows with the unlocked units.
func _draw_sockets(k: float) -> void:
	UiOrnament.draw_socket(self, HudGeometry.socket_rect(HudGeometry.KEYS_CENTER, HudGeometry.KEYS_SOCKET_W, size), k)
	UiOrnament.draw_socket(self, HudGeometry.socket_rect(HudGeometry.AMMO_CENTER, HudGeometry.AMMO_SOCKET_W, size), k)


func _draw_center() -> void:
	var rect := HudGeometry.rect_to_view(Rect2(HudGeometry.BASE_CENTER_POS, HudGeometry.BASE_CENTER_SIZE), size)
	draw_texture_rect(UiOrnament.texture(CENTER_REL), rect, false)


## The life piece: a body band that follows the life groups (kit top and bottom plates, their middle column stretched
## horizontally only), the medallion on its left end and an ornamental curl closing the right end.
func _draw_life_frame(_s: float) -> void:
	var groups := life_groups
	var band := HudGeometry.life_band_rect(groups)
	var tl := HudGeometry.to_view_tl(band.position, size).round()
	var br := HudGeometry.to_view_tl(band.end, size).round()
	var k := HudGeometry.scale_for(size)
	var top_tex := UiOrnament.texture(PLATE_TOP_REL)
	var bottom_tex := UiOrnament.texture(PLATE_BOTTOM_REL)
	var top_h := roundf(float(top_tex.get_height()) * k)
	var bottom_h := roundf(float(bottom_tex.get_height()) * k)
	# the plates' gold line is at row 3 (top) and the body edge at row 10 (bottom): align them to the band's edges
	var top_y := tl.y - roundf(3.0 * k)
	var bottom_y := br.y - roundf(10.0 * k)
	draw_rect(Rect2(tl.x, top_y + roundf(8.0 * k), br.x - tl.x, bottom_y + roundf(5.0 * k) - top_y - roundf(8.0 * k)), BODY)
	_hslice(top_tex, tl.x, br.x, top_y, top_h, k)
	_hslice(bottom_tex, tl.x, br.x, bottom_y, bottom_h, k)
	var curl := UiOrnament.texture(CURL_REL)
	var curl_size := curl.get_size() * k
	var mid_y := (tl.y + br.y) * 0.5
	draw_texture_rect(curl, Rect2((Vector2(br.x - roundf(5.0 * k), mid_y - curl_size.y * 0.5)).round(), curl_size), false)


## Draws `tex` between x0 and x1: its first/last CAP columns at their own scale, the single column between them
## stretched (it is a flat line, so stretching it only lengthens it).
func _hslice(tex: Texture2D, x0: float, x1: float, y: float, h: float, k: float) -> void:
	var w := float(tex.get_width())
	var cap_px := roundf(CAP * k)
	draw_texture_rect_region(tex, Rect2(x0 - cap_px, y, cap_px, h), Rect2(0.0, 0.0, CAP, tex.get_height()))
	draw_texture_rect_region(tex, Rect2(x0, y, x1 - x0, h), Rect2(CAP, 0.0, w - 2.0 * CAP, tex.get_height()))
	draw_texture_rect_region(tex, Rect2(x1, y, cap_px, h), Rect2(w - CAP, 0.0, CAP, tex.get_height()))
