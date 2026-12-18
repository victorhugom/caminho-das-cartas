class_name HudGeometry
extends RefCounted
## Geometry of the fan HUD (HUD em leque V01, approved by the director on 2026-12-14). Pure functions, no nodes: every
## number is a "design" coordinate of the 640x360 study composition and is mapped to the real viewport by
## `to_view` (bottom-centre anchored: the centre follows the viewport, never the camera). The hierarchy and the
## relations matter, not the absolute pixels (the package's plan, section 3): `scale_for` keeps them on any viewport.

const DESIGN := Vector2(640.0, 360.0)
const CENTER_X := 320.0

## RC5 (UI Polish): the bottom bar is ONE continuous piece of the ornamental kit (601x46, placed 1:1, never stretched),
## drawn behind the cards; its arched CENTRE (a 175 px crop, in front of the hand) hides the lower part of the cards.
## The arch is 159 px wide (the old one was 176) and both images are cleaned of the five decorative rings, because the
## real ammunition is dynamic. The straight part carries two gold lines: between the upper one and the lower ornament
## line sits the mana.
## V02: the bar is COMPACT: BAR_TRIM columns of the plain straight line are cut from each side (the line is uniform, so
## nothing is stretched), which leaves 531 px between the two terminals instead of 601.
const BAR_SRC_W := 601.0
const BAR_TRIM := 35.0
const BAR_CAP := 40.0  # source columns of each terminal that are never cut
const BAR_SIZE := Vector2(BAR_SRC_W - 2.0 * BAR_TRIM, 46.0)
const BAR_POS := Vector2(54.5, 318.0)  # centred; art rows 0..42 are opaque: the rim sits on the edge
const BASE_CENTER_POS := Vector2(233.5, 318.0)  # the arch crop: source x 214 .. 388 of the bar
const BASE_CENTER_SIZE := Vector2(175.0, 46.0)
## the clear space between the upper gold line and the lower ornament line of the straight bar (rows 23..33)
const BAR_INNER_H := 12.0
const BAR_INNER_CENTER_Y := BAR_POS.y + 31.0  # art rows 25..36: the clear strip between the two gold lines

## RC5: portrait and life live in the TOP-LEFT corner (design units measured from the top-left of the viewport)
const PORTRAIT_CENTER := Vector2(34.0, 34.0)
const PORTRAIT_RING := 48.0  # the kit's ring (the Maguinho's face window inside it is 36)
const PORTRAIT_FACE := 36.0

## life: first group centre, spacing between groups, rows of three, and the triangle (top, bottom-left, bottom-right)
const LIFE_FIRST := Vector2(90.0, 34.0)
const LIFE_STEP := 30.0
const LIFE_ROW_STEP := 27.0
const LIFE_PER_ROW := 3
const LIFE_UNIT := 14.0
const LIFE_OFFSETS: Array[Vector2] = [Vector2(0.0, -6.0), Vector2(-6.0, 5.0), Vector2(6.0, 5.0)]

## mana row (only the UNLOCKED units exist) and the ammunition row above the hand
## V02: the mana is CENTRED under the three cards (the strip of the bar under the arch) and grows symmetrically
## RC5: the mana sits INSIDE the bar, between its upper gold line and the lower ornament line
const MANA_CENTER := Vector2(164.0, BAR_INNER_CENTER_Y - 1.0)  # one up: clear of the arch's foot diamonds
## Playtest RC12: the mana moved to the LEFT segment of the bar (cards in the middle, mana left, ammunition right: the
## balance the director asked for). Its row never reaches the arch (x 240.5): wider rows shrink to this width.
const MANA_MAX_WIDTH := 124.0
## RC11: the key counter moved from the bottom bar to the TOP-LEFT, directly below the life piece (medallion + band),
## left-aligned with the portrait. Top-left anchored like the life, so a phone's safe area moves both together.
const KEYS_CENTER_X := 30.0
const KEYS_GAP := 4.0  # design units between the bottom of the life piece and the counter
const KEYS_HEIGHT := 20.0  # design units of the whole counter (icon + "x N"), padding included
const MANA_STEP := 15.0
## V02: the ammunition lives in the RIGHT segment of the bar, between the arch's foot and the Ultimate
const AMMO_CENTER := Vector2(452.0, BAR_INNER_CENTER_Y)
const AMMO_MAX_WIDTH := 72.0  # design units: the segment between the arch and the Ultimate
const AMMO_STEP := 12.0
const AMMO_DOT := 9.0

## hand: three cards in a fan. Poses give the CARD (88x132) centre/scale/tilt;
## the tops are those of the 96x140 overlay canvas
enum Pose { REST, HOVER, SELECTED }
const HAND_X: Array[float] = [278.0, 320.0, 362.0]
const REST_TOP: Array[float] = [286.0, 283.0, 286.0]
const REST_TILT_DEG: Array[float] = [-12.0, 0.0, 12.0]
const HOVER_TOP := 267.0
const SELECTED_TOP := 260.0
const REST_SCALE := 0.51
const HOVER_SCALE := 0.552
const SELECTED_SCALE := 0.583
const CARD_CANVAS := Vector2(96.0, 140.0)  # the overlay canvas: the 88x132 card sits at (4,4)
const CARD_SIZE := Vector2(88.0, 132.0)

## the Ultimate, independent of the hand (never a fourth slot)
const ULT_CENTER_X := 520.0
const ULT_TOP := 293.0
const ULT_FRAME := Vector2(44.0, 64.0)
const ULT_CARD := Vector2(40.0, 60.0)


## Design units -> real viewport units (the largest uniform scale that keeps the whole composition).
static func scale_for(view: Vector2) -> float:
	return maxf(minf(view.x / DESIGN.x, view.y / DESIGN.y), 0.01)


## Top-left anchored (portrait, life, keys): the corner follows the viewport corner.
static func to_view_tl(design: Vector2, view: Vector2) -> Vector2:
	return design * scale_for(view)


static func to_view(design: Vector2, view: Vector2) -> Vector2:
	return Vector2(
		view.x * 0.5 + (design.x - CENTER_X) * scale_for(view), view.y - (DESIGN.y - design.y) * scale_for(view)
	)


static func rect_to_view(design: Rect2, view: Vector2) -> Rect2:
	return Rect2(to_view(design.position, view), design.size * scale_for(view))


## Centre of the i-th icon (0-based) of a row of `count` icons centred on `cx` (the mana contract: cx + (i-(N-1)/2)*S).
static func row_x(index: int, count: int, cx: float, step: float) -> float:
	return cx + (float(index) - (float(count) - 1.0) * 0.5) * step


## Number of triangle groups for a maximum life (one group per 3 HP, rounded up: the last one may be incomplete).
static func life_groups(max_life: int) -> int:
	return ceili(maxi(max_life, 0) / 3.0)


## Units that exist in group `group` (3, except the last group of a maximum that is not a multiple of 3).
static func life_units_in_group(max_life: int, group: int) -> int:
	return clampi(max_life - group * 3, 0, 3)


## Lit units of group `group`: the unit order is top, bottom-left, bottom-right.
static func life_lit_in_group(current: int, max_life: int, group: int) -> int:
	return clampi(clampi(current, 0, maxi(max_life, 0)) - group * 3, 0, 3)


## Design-space centre of group `group` (rows of three, new rows stack downwards from the top-left corner).
static func life_group_center(group: int) -> Vector2:
	return LIFE_FIRST + Vector2(float(group % LIFE_PER_ROW) * LIFE_STEP, float(group / LIFE_PER_ROW) * LIFE_ROW_STEP)


## Pose of a card of the hand in design units: {"center": Vector2 (card centre), "scale": float, "rot": radians}.
static func hand_pose(slot: int, pose: int) -> Dictionary:
	var top := REST_TOP[slot]
	var card_scale := REST_SCALE
	var tilt := deg_to_rad(REST_TILT_DEG[slot])
	if pose == Pose.HOVER:
		top = HOVER_TOP
		card_scale = HOVER_SCALE
		tilt = 0.0
	elif pose == Pose.SELECTED:
		top = SELECTED_TOP
		card_scale = SELECTED_SCALE
		tilt = 0.0
	return {"center": Vector2(HAND_X[slot], top + CARD_CANVAS.y * card_scale * 0.5), "scale": card_scale, "rot": tilt}


## The pose in real viewport units (centre = card centre; `scale` multiplies the native 88x132 card).
static func hand_pose_view(slot: int, pose: int, view: Vector2) -> Dictionary:
	var p := hand_pose(slot, pose)
	return {"center": to_view(p["center"], view), "scale": float(p["scale"]) * scale_for(view), "rot": float(p["rot"])}


## The 4 corners (viewport units) of the card of `slot` AT REST: the stable hit area (it does not move when a card
## rises, so hover cannot flicker while the fan re-arranges itself).
static func rest_polygon(slot: int, view: Vector2) -> PackedVector2Array:
	return pose_polygon(hand_pose_view(slot, Pose.REST, view))


static func pose_polygon(pose_view: Dictionary) -> PackedVector2Array:
	var half := CARD_SIZE * 0.5 * float(pose_view["scale"])
	var out := PackedVector2Array()
	for corner: Vector2 in [
		Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)
	]:
		out.append((pose_view["center"] as Vector2) + corner.rotated(float(pose_view["rot"])))
	return out


## Ammunition dots: centres (viewport units) of `count` dots, one row above the hand. The step shrinks when the row
## would be wider than `max_width` (cards with many charges), never the dot count.
static func ammo_centers(count: int, view: Vector2, max_width := -1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var s := scale_for(view)
	if max_width <= 0.0:
		max_width = AMMO_MAX_WIDTH * s
	var step := AMMO_STEP * s
	if count > 1:
		step = minf(step, (max_width - AMMO_DOT * s) / float(count - 1))
	var centre := to_view(AMMO_CENTER, view)
	for i in count:
		out.append(Vector2(row_x(i, count, centre.x, step), centre.y))
	return out


## The Ultimate frame (44x64 design) in viewport units.
static func ultimate_rect(view: Vector2) -> Rect2:
	return rect_to_view(Rect2(Vector2(ULT_CENTER_X - ULT_FRAME.x * 0.5, ULT_TOP), ULT_FRAME), view)


## V02: the life frame is ONE organic piece, not a box: a medallion (the portrait ring, 48 px) and a narrow band that
## follows the life groups (its height is the three-orb triangle plus a little), closed on the right by an ornamental
## terminal. Rows of groups beyond the third make the band taller; more columns never exist (3 per row).
const LIFE_BAND_TOP := 17.0  # band outer top, relative to the first group centre (negative = above)
const LIFE_BAND_BOTTOM := 17.0
const LIFE_BAND_END_PAD := 10.0  # from the last group's right edge to the band end
const LIFE_TERMINAL_W := 29.0  # how far the terminal curl reaches beyond the band end


## The band (design units, top-left anchored) for `groups` groups: from the medallion centre to the band end.
static func life_band_rect(groups: int) -> Rect2:
	var columns := mini(maxi(groups, 1), LIFE_PER_ROW)
	var rows := ceili(float(maxi(groups, 1)) / float(LIFE_PER_ROW))
	var right := LIFE_FIRST.x + float(columns - 1) * LIFE_STEP + 17.0 + LIFE_BAND_END_PAD
	var top := LIFE_FIRST.y - LIFE_BAND_TOP
	var bottom := LIFE_FIRST.y + float(rows - 1) * LIFE_ROW_STEP + LIFE_BAND_BOTTOM
	return Rect2(PORTRAIT_CENTER.x, top, right - PORTRAIT_CENTER.x, bottom - top)


## Centre of the key counter (design units, top-left anchored) for a life of `groups` groups: right under the life piece.
static func keys_center(groups: int) -> Vector2:
	return Vector2(KEYS_CENTER_X, life_panel_rect(groups).end.y + KEYS_GAP + KEYS_HEIGHT * 0.5)


## The whole life piece (medallion + band + terminal) in design units, top-left anchored.
static func life_panel_rect(groups: int) -> Rect2:
	var band := life_band_rect(groups)
	var ring := Rect2(PORTRAIT_CENTER - Vector2.ONE * PORTRAIT_RING * 0.5, Vector2.ONE * PORTRAIT_RING)
	return ring.merge(Rect2(band.position, band.size + Vector2(LIFE_TERMINAL_W, 0.0)))

