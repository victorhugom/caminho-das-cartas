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
## Default centre of every control as a fraction of the safe area (x, y), measured on the director's tablet layout.
const DEFAULT_AT := {
	"move": Vector2(0.104, 0.789),
	"aim": Vector2(0.869, 0.800),
	"action": Vector2(0.8185, 0.948),
	"ultimate": Vector2(0.9445, 0.675),
	"dodge": Vector2(0.951, 0.928),
	"interact": Vector2(0.971, 0.786),
	"inventory": Vector2(0.9575, 0.068),
}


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
static func compute(view: Vector2, inset: Vector4 = Vector4.ZERO, prefs: TouchLayoutPrefs = null) -> Dictionary:
	var area := Rect2(inset.x, inset.y, view.x - inset.x - inset.z, view.y - inset.y - inset.w)
	var out := {"area": area}
	var centre_x := area.position.x + area.size.x * 0.5
	var keep_half := minf(HAND_HALF_WIDTH, area.size.x * 0.17)
	out["hand_keepout"] = Rect2(centre_x - keep_half, area.position.y, keep_half * 2.0, area.size.y)
	var zone_top := area.position.y + area.size.y * ZONE_TOP
	var zone_h := area.end.y - zone_top
	out["move_zone"] = Rect2(area.position.x, zone_top, centre_x - keep_half - area.position.x, zone_h)
	out["aim_zone"] = Rect2(centre_x + keep_half, zone_top, area.end.x - centre_x - keep_half, zone_h)
	# Playtest RC12: the default is the arrangement the director set on the Galaxy Tab S9 FE (the layout editor's screen):
	# each control sits at a FRACTION of the safe area, so it keeps the same relative place on every screen. Sizes are the
	# factory ones. Everything stays editable (TouchLayoutPrefs) and "Restaurar padrão" returns here.
	out["move_home"] = _at(area, DEFAULT_AT["move"], STICK_RADIUS)
	var aim_home := _at(area, DEFAULT_AT["aim"], AIM_RADIUS)
	out["aim_home"] = aim_home
	# on a screen whose ratio differs from the tablet's, a button may land on the aim stick: it slides out along the line
	for key in ["action", "ultimate", "dodge", "interact"]:
		var r := {"action": ACTION_RADIUS, "ultimate": ULTIMATE_RADIUS}.get(key, BUTTON_RADIUS) as float
		var centre := _at(area, DEFAULT_AT[key], r)
		var gap := centre.distance_to(aim_home)
		if gap < AIM_RADIUS + r + 2.0:
			centre = _ring_point(area, aim_home, AIM_RADIUS + r + 2.0, centre, r)
		out[key] = _circle(centre, r)
	out["inventory"] = _circle(_at(area, DEFAULT_AT["inventory"], BUTTON_RADIUS), BUTTON_RADIUS)
	out["move_radius"] = STICK_RADIUS
	out["aim_radius"] = AIM_RADIUS
	if prefs != null and not prefs.is_default():
		_apply_prefs(out, prefs)
	return out


## Personalised layout (V02): each id with a stored centre moves there (normalised to the safe area), each id with a
## stored scale is resized around its centre, everything is clamped inside the safe area. Ids without preferences keep
## the factory values untouched, so the approved default is exactly what `compute` returned without prefs.
static func _apply_prefs(layout: Dictionary, prefs: TouchLayoutPrefs) -> void:
	var area: Rect2 = layout["area"]
	for id in TouchLayoutPrefs.IDS:
		if not prefs.has_position(id) and not prefs.scales.has(id):
			continue
		var centre := center_of(layout, id)
		var radius := radius_of(layout, id) * prefs.scale_of(id)
		if prefs.has_position(id):
			centre = area.position + (prefs.positions[id] as Vector2) * area.size
		centre = clamp_centre(area, centre, radius)
		_place(layout, id, centre, radius)
	_assign_zones(layout)


## Where a stick or button is, as its centre (sticks: the rest position).
static func center_of(layout: Dictionary, id: String) -> Vector2:
	if id == "move" or id == "aim":
		return layout[id + "_home"]
	return (layout[id] as Rect2).get_center()


static func radius_of(layout: Dictionary, id: String) -> float:
	if id == "move" or id == "aim":
		return float(layout[id + "_radius"])
	return (layout[id] as Rect2).size.x * 0.5


## Keeps a circle of `radius` fully inside the safe `area`.
static func clamp_centre(area: Rect2, centre: Vector2, radius: float) -> Vector2:
	var low := area.position + Vector2(radius, radius)
	var high := area.end - Vector2(radius, radius)
	return Vector2(clampf(centre.x, low.x, maxf(low.x, high.x)), clampf(centre.y, low.y, maxf(low.y, high.y)))


static func _place(layout: Dictionary, id: String, centre: Vector2, radius: float) -> void:
	if id == "move" or id == "aim":
		layout[id + "_home"] = centre
		layout[id + "_radius"] = radius
	else:
		layout[id] = _circle(centre, radius)


## Touch zones follow the sticks: each stick owns the side of the hand strip its home is on; two sticks on the same
## side split that side between them (along the axis where they are further apart), so a finger is never ambiguous.
static func _assign_zones(layout: Dictionary) -> void:
	var area: Rect2 = layout["area"]
	var keep: Rect2 = layout["hand_keepout"]
	var left := Rect2(area.position, Vector2(keep.position.x - area.position.x, area.size.y))
	var right := Rect2(keep.end.x, area.position.y, area.end.x - keep.end.x, area.size.y)
	var zone_top := area.position.y + area.size.y * ZONE_TOP
	left = left.intersection(Rect2(area.position.x, zone_top, left.size.x, area.end.y - zone_top))
	right = right.intersection(Rect2(right.position.x, zone_top, right.size.x, area.end.y - zone_top))
	var move_home: Vector2 = layout["move_home"]
	var aim_home: Vector2 = layout["aim_home"]
	var move_zone := left if move_home.x < keep.get_center().x else right
	var aim_zone := left if aim_home.x < keep.get_center().x else right
	if move_zone == aim_zone:
		var horizontal := absf(move_home.x - aim_home.x) >= absf(move_home.y - aim_home.y)
		var cut := (move_home + aim_home) * 0.5
		var first_is_move := move_home.x < aim_home.x if horizontal else move_home.y < aim_home.y
		var a := Rect2()
		var b := Rect2()
		if horizontal:
			a = Rect2(move_zone.position, Vector2(cut.x - move_zone.position.x, move_zone.size.y))
			b = Rect2(cut.x, move_zone.position.y, move_zone.end.x - cut.x, move_zone.size.y)
		else:
			a = Rect2(move_zone.position, Vector2(move_zone.size.x, cut.y - move_zone.position.y))
			b = Rect2(move_zone.position.x, cut.y, move_zone.size.x, move_zone.end.y - cut.y)
		move_zone = a if first_is_move else b
		aim_zone = b if first_is_move else a
	layout["move_zone"] = move_zone
	layout["aim_zone"] = aim_zone


## The point of the circle (centre `around`, radius `ring`) that is nearest to `want` and lets a control of radius `r`
## stay inside `area`.
static func _ring_point(area: Rect2, around: Vector2, ring: float, want: Vector2, r: float) -> Vector2:
	var best := clamp_centre(area, want, r)
	var best_d := INF
	var base := (want - around).angle()
	for i in 72:
		var angle := base + TAU * float(i) / 72.0
		var p := around + Vector2.RIGHT.rotated(angle) * ring
		if clamp_centre(area, p, r).distance_to(p) > 0.5:
			continue  # would leave the safe area
		var d := p.distance_to(want)
		if d < best_d:
			best_d = d
			best = p
	return clamp_centre(area, best, r)


static func _at(area: Rect2, fraction: Vector2, radius: float) -> Vector2:
	return clamp_centre(area, area.position + fraction * area.size, radius)


static func _circle(center: Vector2, radius: float) -> Rect2:
	return Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0)


## Controls that must never overlap each other (used by the layout test).
static func solid_rects(layout: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for key in ["inventory", "dodge", "ultimate", "interact", "action"]:
		out.append(layout[key])
	return out


## Pairs of controls whose circles overlap (editor warning): the buttons, the two sticks (at rest) and the hand strip.
## Returns an Array of [id_a, id_b] with id "hand" for the strip of the card fan.
static func overlaps(layout: Dictionary) -> Array:
	var found := []
	var ids := TouchLayoutPrefs.IDS
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var d := center_of(layout, ids[i]).distance_to(center_of(layout, ids[j]))
			if d < radius_of(layout, ids[i]) + radius_of(layout, ids[j]):
				found.append([ids[i], ids[j]])
		var keep: Rect2 = layout["hand_keepout"]
		var area: Rect2 = layout["area"]
		keep = Rect2(keep.position.x, area.end.y - area.size.y * 0.35, keep.size.x, area.size.y * 0.35)  # the fan is low
		var c := center_of(layout, ids[i])
		var r := radius_of(layout, ids[i])
		if Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0).intersects(keep):
			found.append([ids[i], "hand"])
	return found
