class_name HudGeometry
extends RefCounted
## Geometry of the fan HUD (HUD em leque V01, approved by the director on 2026-12-14). Pure functions, no nodes: every
## number is a "design" coordinate of the 640x360 study composition and is mapped to the real viewport by
## `to_view` (bottom-centre anchored: the centre follows the viewport, never the camera). The hierarchy and the
## relations matter, not the absolute pixels (the package's plan, section 3): `scale_for` keeps them on any viewport.

const DESIGN := Vector2(640.0, 360.0)
const CENTER_X := 320.0

## foreground base (centre piece, in front of the hand) and the wings behind the life/portrait
## RC3-P1: the centre piece is drawn NARROWER than its 176 px art: two flat-top columns beside the star ornament are cut
## out (source x 70..82 and 97..109), so the arch and the ornament are untouched and the empty middle shrinks by 24.
const BASE_CENTER_POS := Vector2(244.0, 315.0)
const BASE_CENTER_SIZE := Vector2(152.0, 40.0)
const BASE_CENTER_SLICES: Array[Rect2] = [Rect2(0, 0, 70, 40), Rect2(82, 0, 15, 40), Rect2(109, 0, 67, 40)]
const WING_Y := 340.0
const WING_H := 15.0
const WING_TILE_W := 16.0
const TERMINAL_SIZE := Vector2(30.0, 20.0)
const TERMINAL_LEFT_X := 48.0  # the left wing is long enough for 10 mana units, the bar stays symmetrical
const TERMINAL_RIGHT_X := 562.0
const TERMINAL_Y := 335.0

## RC2: portrait and life live in the TOP-LEFT corner (design units measured from the top-left of the viewport)
const PORTRAIT_CENTER := Vector2(30.0, 30.0)
const PORTRAIT_RING := 38.0

## life: first group centre, spacing between groups, rows of three, and the triangle (top, bottom-left, bottom-right)
const LIFE_FIRST := Vector2(70.0, 30.0)
const LIFE_STEP := 30.0
const LIFE_ROW_STEP := 27.0
const LIFE_PER_ROW := 3
const LIFE_UNIT := 14.0
const LIFE_OFFSETS: Array[Vector2] = [Vector2(0.0, -6.0), Vector2(-6.0, 5.0), Vector2(6.0, 5.0)]

## mana row (only the UNLOCKED units exist) and the ammunition row above the hand
## RC2: mana sits LEFT of the hand: the row's RIGHT edge is fixed and it grows to the left as units unlock
const MANA_RIGHT_X := 238.0
## RC3-P1: the mana sits INSIDE the bar: centred on the wing strip (WING_Y .. WING_Y + WING_H)
const MANA_CENTER := Vector2(320.0, 347.5)
const KEYS_POS := Vector2(8.0, 62.0)
const MANA_STEP := 15.0
const AMMO_CENTER := Vector2(320.0, 336.0)  # inside the arch of the centre piece, above its ornament line
const AMMO_MAX_WIDTH := 120.0  # design units: the narrower centre
const AMMO_STEP := 12.0
const AMMO_DOT := 9.0

## hand: three cards in a fan. Poses give the CARD (88x132) centre/scale/tilt;
## the tops are those of the 96x140 overlay canvas
enum Pose { REST, HOVER, SELECTED }
const HAND_X: Array[float] = [278.0, 320.0, 362.0]
const REST_TOP: Array[float] = [281.0, 278.0, 281.0]
const REST_TILT_DEG: Array[float] = [-12.0, 0.0, 12.0]
const HOVER_TOP := 262.0
const SELECTED_TOP := 255.0
const REST_SCALE := 0.51
const HOVER_SCALE := 0.552
const SELECTED_SCALE := 0.583
const CARD_CANVAS := Vector2(96.0, 140.0)  # the overlay canvas: the 88x132 card sits at (4,4)
const CARD_SIZE := Vector2(88.0, 132.0)

## the Ultimate, independent of the hand (never a fourth slot)
const ULT_CENTER_X := 520.0
const ULT_TOP := 288.0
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


## Design-space x of the narrowed centre piece -> x in the 176 px art (-1 = outside). Used by the hit test of the base.
static func center_source_x(local_x: float) -> float:
	var at := 0.0
	for slice in BASE_CENTER_SLICES:
		if local_x < at + slice.size.x:
			return slice.position.x + (local_x - at)
		at += slice.size.x
	return -1.0


## The pieces of the centre art in view space: [{src: Rect2 (art pixels), dst: Rect2 (view)}], left to right.
static func center_pieces(view: Vector2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var at := 0.0
	for slice in BASE_CENTER_SLICES:
		var dst := rect_to_view(Rect2(BASE_CENTER_POS + Vector2(at, 0.0), slice.size), view)
		out.append({"src": slice, "dst": dst})
		at += slice.size.x
	return out


## The life frame (portrait + life groups) in design units, top-left anchored, for `groups` triangle groups.
static func life_panel_rect(groups: int) -> Rect2:
	var columns := mini(maxi(groups, 1), LIFE_PER_ROW)
	var rows := ceili(float(maxi(groups, 1)) / float(LIFE_PER_ROW))
	var right := LIFE_FIRST.x + float(columns - 1) * LIFE_STEP + 17.0
	var bottom := maxf(PORTRAIT_CENTER.y + PORTRAIT_RING * 0.5, LIFE_FIRST.y + float(rows - 1) * LIFE_ROW_STEP + 17.0)
	return Rect2(3.0, 3.0, right + 6.0 - 3.0, bottom + 6.0 - 3.0)
