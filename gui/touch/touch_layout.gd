class_name TouchLayout
extends RefCounted
## Twin-stick touch layout (RC3): where every touch control sits, as a PURE function of the viewport size and the
## safe-area insets (notches, rounded corners, gesture bars). Units are viewport units (the game's 1152x648 canvas,
## expanded on screens that are not 16:9). Nothing here touches a scene, so it is testable on every ratio.
##
## Thumb zones: the LEFT thumb owns the movement stick (floating: it appears where the finger lands inside
## `move_zone`), the RIGHT thumb owns the aim stick (`aim_zone`) and the round buttons around it (action = the selected
## card's ability, ultimate, dodge, interact). The hand itself is the approved fan HUD at the bottom centre: the
## cards are
## hit-tested by the HUD (HandFan.pick), not placed here; `hand_keepout` is only the centre strip the two zones leave
## to it. The inventory button sits in the top-right corner. Portrait + life stay top-left (Hud), mana left of the
## hand and the ammunition row under it (AbilityHud), exactly as on desktop.

const MARGIN := 18.0
const BUTTON_RADIUS := 30.0
const ACTION_RADIUS := 38.0
const ULTIMATE_RADIUS := 34.0
const STICK_RADIUS := 78.0  # drag distance of the movement stick that means "full speed"
const AIM_RADIUS := 78.0  # drag distance of the aim stick that means "full strength"
## half-width of the centre strip kept free for the card fan (viewport units, 1152 wide reference)
const HAND_HALF_WIDTH := 150.0
## fraction of the safe height, from the top, where the two stick zones begin
const ZONE_TOP := 0.30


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


## Every rectangle / point the touch controls need. Keys: area (safe rect), move_zone, aim_zone (Rect2), move_home,
## aim_home (Vector2, where each stick rests when idle), action, ultimate, dodge, interact, inventory (Rect2),
## hand_keepout (Rect2, the strip of the card fan).
static func compute(view: Vector2, inset: Vector4 = Vector4.ZERO) -> Dictionary:
	var area := Rect2(inset.x, inset.y, view.x - inset.x - inset.z, view.y - inset.y - inset.w)
	var bottom := area.end.y - MARGIN
	var out := {"area": area}
	var centre_x := area.position.x + area.size.x * 0.5
	var keep_half := minf(HAND_HALF_WIDTH, area.size.x * 0.17)
	out["hand_keepout"] = Rect2(centre_x - keep_half, area.position.y, keep_half * 2.0, area.size.y)
	var zone_top := area.position.y + area.size.y * ZONE_TOP
	var zone_h := area.end.y - zone_top
	out["move_zone"] = Rect2(area.position.x, zone_top, centre_x - keep_half - area.position.x, zone_h)
	out["aim_zone"] = Rect2(centre_x + keep_half, zone_top, area.end.x - centre_x - keep_half, zone_h)
	var rest_y := bottom - STICK_RADIUS - 56.0
	out["move_home"] = Vector2(area.position.x + MARGIN + STICK_RADIUS + 24.0, rest_y)
	var aim_home := Vector2(area.end.x - MARGIN - AIM_RADIUS - 24.0, rest_y)
	out["aim_home"] = aim_home
	# the buttons form an arc on the thumb side of the aim stick (never over it, never over the hand)
	out["action"] = _circle(aim_home + Vector2(-AIM_RADIUS - 62.0, 26.0), ACTION_RADIUS)
	out["ultimate"] = _circle(aim_home + Vector2(-34.0, -AIM_RADIUS - 62.0), ULTIMATE_RADIUS)
	out["dodge"] = _circle(aim_home + Vector2(-AIM_RADIUS - 96.0, -64.0), BUTTON_RADIUS)
	out["interact"] = _circle(aim_home + Vector2(-AIM_RADIUS - 160.0, 62.0), BUTTON_RADIUS)
	out["inventory"] = Rect2(
		area.end.x - MARGIN - BUTTON_RADIUS * 2.0, area.position.y + MARGIN, BUTTON_RADIUS * 2.0, BUTTON_RADIUS * 2.0
	)
	return out


static func _circle(center: Vector2, radius: float) -> Rect2:
	return Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0)


## Controls that must never overlap each other (used by the layout test).
static func solid_rects(layout: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for key in ["inventory", "dodge", "ultimate", "interact", "action"]:
		out.append(layout[key])
	return out
