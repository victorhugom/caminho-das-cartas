class_name TouchLayout
extends RefCounted
## Android playtest V0.1, stage C: where every touch control sits, as a PURE function of the viewport size and the
## safe-area insets (notches, rounded corners, gesture bars). Units are viewport units (the game's 1152x648 canvas,
## expanded on screens that are not 16:9). Nothing here touches a scene, so the layout is testable on every ratio.
##
## Thumb zones: the left thumb owns the movement stick (any free spot of the left half), the right thumb owns the
## three hand cards, which are also the aim controls (press, drag, release). Pause / table / dodge are small round
## buttons next to the cards; the ultimate card and the contextual "interact" button sit above them.

const CARD_SCALE := 1.25
const CARD_SIZE := Vector2(88.0, 132.0) * CARD_SCALE
const CARD_GAP := 12.0
const MARGIN := 18.0
const BUTTON_RADIUS := 30.0
const STICK_RADIUS := 78.0
const AIM_RADIUS := 84.0  # drag distance of a card that means "full strength"


## Safe-area insets (left, top, right, bottom) in viewport units. `safe` and `screen` are in physical pixels
## (DisplayServer.get_display_safe_area / screen_get_size); `view` is the visible viewport size in units.
static func insets(safe: Rect2i, screen: Vector2i, view: Vector2) -> Vector4:
	if screen.x <= 0 or screen.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return Vector4.ZERO
	var sx := view.x / float(screen.x)
	var sy := view.y / float(screen.y)
	var left := maxf(float(safe.position.x) * sx, 0.0)
	var top := maxf(float(safe.position.y) * sy, 0.0)
	var right := maxf(float(screen.x - safe.end.x) * sx, 0.0)
	var bottom := maxf(float(screen.y - safe.end.y) * sy, 0.0)
	return Vector4(left, top, right, bottom)


## Every rectangle the touch HUD needs. Keys: area (safe rect), cards (3 Rect2), stick_zone, stick_home, pause, table,
## dodge, interact, ultimate (Rect2), mana_origin.
static func compute(view: Vector2, inset: Vector4 = Vector4.ZERO) -> Dictionary:
	var area := Rect2(inset.x, inset.y, view.x - inset.x - inset.z, view.y - inset.y - inset.w)
	var bottom := area.end.y - MARGIN
	var row_width := CARD_SIZE.x * 3.0 + CARD_GAP * 2.0
	var row_left := area.end.x - MARGIN - row_width
	var cards: Array[Rect2] = []
	for i in 3:
		cards.append(Rect2(row_left + (CARD_SIZE.x + CARD_GAP) * i, bottom - CARD_SIZE.y, CARD_SIZE.x, CARD_SIZE.y))
	var d := BUTTON_RADIUS * 2.0
	var out := {"area": area, "cards": cards}
	out["pause"] = Rect2(area.end.x - MARGIN - d, area.position.y + MARGIN, d, d)
	out["dodge"] = Rect2(row_left - MARGIN - d, bottom - d, d, d)
	out["table"] = Rect2(row_left - MARGIN - d, bottom - d * 2.0 - 14.0, d, d)
	out["ultimate"] = Rect2(area.end.x - MARGIN - 88.0, cards[0].position.y - 30.0 - 132.0, 88.0, 132.0)
	out["interact"] = Rect2(row_left - MARGIN - d * 2.0 - 16.0, bottom - d * 1.6, d * 1.2, d * 1.2)
	var zone_right := (out["interact"] as Rect2).position.x - 12.0
	var zone_top := area.position.y + area.size.y * 0.32
	out["stick_zone"] = Rect2(area.position.x, zone_top, zone_right - area.position.x, area.size.y * 0.68)
	out["stick_home"] = Vector2(area.position.x + MARGIN + STICK_RADIUS + 24.0, bottom - STICK_RADIUS - 12.0)
	out["mana_origin"] = area.position + Vector2(22.0, 72.0)
	return out


## Controls that must never overlap each other (used by the layout test).
static func solid_rects(layout: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = []
	out.append_array(layout["cards"])
	for key in ["pause", "dodge", "table", "ultimate", "interact"]:
		out.append(layout[key])
	return out
