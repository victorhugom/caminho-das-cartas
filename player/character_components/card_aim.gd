class_name CardAim extends Node2D
## Reusable 360-degree aim: a magic card orbits its owner and points where the player aims; the card's tip is the
## MUZZLE from which projectiles are born. Owns ONLY aiming (direction, orbit, muzzle, wall-safe spawn, feedback);
## it never decides when to fire or which card is used (that stays in Player / CardHand), and it knows nothing about
## damage or cooldown.
##
## Aim sources: MOUSE (PC, default), MOVE_DIRECTION (mobile: aim where you walk, as before), STICK (reserved for the
## future right joystick: feed it with set_stick()). `aim_override` forces a direction (tests / scenarios).
## Everything is computed in WORLD coordinates through the viewport's canvas transform, so camera position, zoom
## and the canvas_items stretch are already accounted for.

signal aimed(direction: Vector2)

enum AimSource { MOUSE, MOVE_DIRECTION, STICK }
## LINE: dashed line + filled circle (targeted abilities). METEOR: pixel-art ring only (Fire V04).
enum PreviewStyle { LINE, METEOR }

## Device id carried by mouse events injected by the scenario driver (a real mouse is device 0).
const SCRIPTED_DEVICE := -3
## True while a visual scenario runs: only scripted mouse events count (a real mouse moving over the window must not
## change a deterministic run).
static var deterministic_input := false

@export var aim_source: AimSource = AimSource.MOUSE
@export var element: Enums.ELEMENTS = Enums.ELEMENTS.Neutral:
	set(value):
		element = value
		if _glyph:
			_glyph.color = CombatFx.element_color(value)
			_glyph.queue_redraw()
## Orbit of the card around the head, seen as a tilted circle (an ellipse): half-width, half-height and where its
## centre sits relative to this node. The card is always ON the aim ray, at the ellipse radius for that direction, so
## the aim origin, the card and the muzzle stay collinear. Defaults: the horizontal radius is the old circle (14 px);
## the vertical one is a conservative flattening (10 px) that sells the 3D orbit. Refine them in the Inspector.
@export var orbit_radius_x := 14.0
@export var orbit_radius_y := 10.0
@export var orbit_center_offset := Vector2.ZERO
## The muzzle is the card's tip: this far beyond the card centre (along the aim ray).
@export var muzzle_extra := 4.0
## Dead zone (in aim-y units, -1..1) around the horizontal extremes where the card keeps its front/behind state.
@export var depth_hysteresis := 0.05
## The body sprite the card is ordered against (behind it while aiming up, in front of it otherwise). Local ordering
## only: the Player keeps its place among enemies, walls and props.
var body_sprite: Node2D
## Inside this distance from the pivot the aim keeps its last direction (the cursor over the character must not jitter).
@export var min_aim_distance := 6.0
## How far (px) the card's sort y sits from the body sprite's: enough to never tie, too little to matter to the world.
const DEPTH_SORT_NUDGE := 0.1
## Safety gap (px) in front of/behind the hull when the card tip itself is tested: touching is not enough.
const TIP_MARGIN := 0.5
## Half the width of a player projectile (its box is ~6 px high): the wall check sweeps this much per side.
@export var projectile_half_width := 3.0
## Half the length of a player projectile (collision box 15.5 px long, centred on its origin).
@export var projectile_half_length := 7.75
## From this node to a point on the body never inside a wall (feet): ray origin when the pivot is in a collider.
@export var body_anchor_offset := Vector2(0, 18)
## Physics layers that stop a shot being born: furniture (3) + wall (4). Same layers projectiles collide with.
@export_flags_2d_physics var obstacle_mask := 12
## Gap kept between a wall and a muzzle that had to be pulled back.
@export var wall_margin := 1.5
## Closer than this to the pivot, a wall is "point blank": the shot is blocked (nothing spawns, nothing is consumed).
## A wall farther than this but inside the orbit only pulls the muzzle back in front of it (the shot still leaves).
@export var min_spawn_distance := 6.0
@export var recoil_px := 3.0

## Direction forced from outside (tests, scenarios). Vector2.ZERO = not forced.
var aim_override := Vector2.ZERO
## Last aim direction (unit vector, world space). Updated every frame and again whenever a shot is solved.
var aim_direction := Vector2.DOWN
var aim_angle_deg: float:
	get:
		return rad_to_deg(aim_direction.angle())
## aim angle rounded to 0.001 degree (stable text for scenario probes; 0 = right, 90 = down on screen)
var aim_angle_rounded: float:
	get:
		return snappedf(aim_angle_deg, 0.001)
var mouse_active := false
## Touch aim: a distance (px) forced from outside for ground-point abilities; negative = not forced (use the cursor).
var aim_distance_override := -1.0

var _hint := Vector2.DOWN
var _stick := Vector2.ZERO
var _mouse_view_pos := Vector2.ZERO
var _pivot: Node2D
var _glyph: _CardGlyph
## what the orbiting card currently shows (card art, orbital key, rarity): a change plays the swap
var _look: Array = []
## the def whose art `_look` describes: lets _process repair a glyph that a killed swap tween left stale
var _def: AbilityDef
var _muzzle: Marker2D
var _sparks_anchor: Node2D
## how far _update_depth has moved position.y away from where the node was put (and the y it left it at)
var _sort_shift := 0.0
var _sort_applied_y := 0.0
var _recoil_tween: Tween
var _swap_tween: Tween
var _preview: Node2D
## the card shown on the orbit (an AbilityDef id)
var card_id: StringName = &""
var preview_active := false
var preview_range := 0.0
var preview_radius := 0.0
var preview_valid := true
## nearest distance the preview/target point keeps from the orbit centre (Fire meteor: 48 px); 0 = only min_aim_distance
var preview_range_min := 0.0
var preview_style := PreviewStyle.LINE
var _recoil_amount := 0.0
var _behind := false
## true while the card is drawn behind the body (aiming away from the camera)
var is_behind: bool:
	get:
		return _behind
## The camera/character pair of the LAST processed frame, i.e. what the player is looking at. Physics ticks and input
## run between frames: the character may already have moved while the (smoothed) camera has not caught up yet, so the
## shot direction is taken from this pair - "from the card you see to the cursor you see" - never from a mix.
var _shown_valid := false
var _shown_canvas := Transform2D.IDENTITY
var _shown_pivot := Vector2.ZERO
## Debug/evidence: angle (degrees) between the direction of the last shot and what a live (mixed) read would have given.
var last_shot_live_error_deg := 0.0


## The unit-length world-space result of solving a shot at this instant.
class AimShot:
	extends RefCounted
	var ok := true
	var origin := Vector2.ZERO
	var direction := Vector2.RIGHT
	## true when the muzzle had to be pulled back from a wall (the card tip would have been inside it)
	var pulled_back := false


func _ready() -> void:
	_pivot = Node2D.new()
	_pivot.name = "Pivot"
	add_child(_pivot)
	_glyph = _CardGlyph.new()
	_glyph.name = "OrbitCard"
	_glyph.color = CombatFx.element_color(element)
	_pivot.add_child(_glyph)
	_muzzle = Marker2D.new()
	_muzzle.name = "Muzzle"
	_pivot.add_child(_muzzle)
	_apply(_current_direction())


func _init() -> void:
	process_priority = 100  # after the Camera2D has smoothed this frame, so the captured pair is the rendered one


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		if Helper.is_touch_emulated_mouse(event):
			return  # a finger is not a cursor: touch aims through aim_override, never through the emulated mouse
		if deterministic_input and event.device != SCRIPTED_DEVICE:
			return
		set_mouse_view_position((event as InputEventMouse).position)


func _process(_delta: float) -> void:
	_heal_stale_glyph()
	_capture_shown()
	_apply(_current_direction())


## Playtest RC12: the orbit card must ALWAYS show the active card. The swap draws the new art from a tween callback; if that
## tween never finishes (killed mid-swap, bound to a paused node) the art stayed on the previous card while `card_id`
## already named the new one. With no swap running, a glyph that differs from the active card is redrawn at once.
func _heal_stale_glyph() -> void:
	if _glyph == null or _def == null or _glyph.shown == _def:
		return
	if _swap_tween != null and _swap_tween.is_valid():
		return
	_glyph.show_def(_def)
	_glyph.scale = Vector2.ONE


# ---- public API -------------------------------------------------------------------------------------------------


## Mouse position in VIEWPORT coordinates (what mouse events carry). Marks the mouse as the active aim device.
func set_mouse_view_position(view_pos: Vector2) -> void:
	_mouse_view_pos = view_pos
	mouse_active = true


## Facing / movement direction: used while the mouse has not been used yet and by MOVE_DIRECTION (mobile).
func set_hint(direction: Vector2) -> void:
	if direction.length_squared() > 0.0001:
		_hint = direction.normalized()


## Future right joystick / gamepad stick. Only used when aim_source == STICK.
func set_stick(vector: Vector2) -> void:
	_stick = vector


## Cursor position in VIEWPORT coordinates (a scripted run reports the scripted mouse, never the real one).
func cursor_view_position() -> Vector2:
	return _mouse_view_pos if deterministic_input else get_viewport().get_mouse_position()


## False only in a scripted run where the script has not moved the mouse yet.
func cursor_available() -> bool:
	return mouse_active or not deterministic_input


## The centre of the orbit and the origin of every aim ray (world space). The depth ordering moves position.y to a sort
## key (see _update_depth); that shift is taken back out here, so it never moves the aim.
func orbit_center() -> Vector2:
	return global_position - Vector2(0.0, _sort_shift) + orbit_center_offset


## Distance from the orbit centre to the card centre along `direction` (the ellipse radius in that direction).
func orbit_distance(direction: Vector2) -> float:
	var d := direction.normalized()
	var denom := sqrt(pow(orbit_radius_y * d.x, 2.0) + pow(orbit_radius_x * d.y, 2.0))
	return orbit_radius_x if denom < 0.0001 else orbit_radius_x * orbit_radius_y / denom


## Distance from the orbit centre to the muzzle (where projectiles are born) along `direction`. It does NOT follow the
## flattened orbit: it is the same in every direction (horizontal radius + muzzle_extra, 18 px by default, exactly the
## approved shot origin). A muzzle that came closer when aiming up/down would be born inside the wall the player is
## standing against; the card simply sits a little nearer the head than the muzzle in those directions.
func muzzle_distance(_direction := Vector2.ZERO) -> float:
	return maxf(orbit_radius_x, orbit_radius_y) + muzzle_extra


## Where the cursor points in WORLD coordinates (camera, zoom and stretch included).
func mouse_world_position() -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * cursor_view_position()


## Unit direction of the aim right now, from the live mouse/camera/character state (used for the card visuals).
func current_direction() -> Vector2:
	return _current_direction()


## Unit direction as the player SEES it: the cursor against the card/character of the last rendered frame. This is
## what a shot uses: the camera smoothing moves the character on screen, and the shot must go where the cursor is
## on screen at that moment, even if a physics tick has already moved the character.
func shown_direction() -> Vector2:
	return _current_direction(true)


func get_muzzle_position() -> Vector2:
	return orbit_center() + aim_direction * muzzle_distance(aim_direction)


## Solves where a shot born now would appear. `forced_direction` keeps the direction of a volley already under way.
## Never lets a projectile be born on the far side of an obstacle: the muzzle is pulled back in front of it, and a
## point-blank wall blocks the shot (ok = false) so no card is wasted.
func solve_shot(forced_direction := Vector2.ZERO) -> AimShot:
	var shot := AimShot.new()
	if forced_direction != Vector2.ZERO:
		shot.direction = forced_direction.normalized()
	else:
		shot.direction = _current_direction(true)
	if forced_direction == Vector2.ZERO:
		last_shot_live_error_deg = rad_to_deg(absf(shot.direction.angle_to(_current_direction())))
	var center := orbit_center()
	var tip_distance := muzzle_distance(shot.direction)
	var tip := center + shot.direction * tip_distance
	shot.origin = tip
	var world := get_world_2d()
	if world == null or obstacle_mask == 0:
		return shot
	var space := world.direct_space_state
	# Where does the path start? Normally at the orbit centre. A wall collider can contain the centre itself (the
	# player stands flush under a wall whose collider reaches chest height, RC2 playtest): then the WHOLE shot is
	# solved from the body anchor (the feet side), not just its ray, so shooting AWAY from the wall still works.
	var anchor := center
	var point := PhysicsPointQueryParameters2D.new()
	point.position = center
	point.collision_mask = obstacle_mask
	if not space.intersect_point(point, 1).is_empty():
		anchor = _first_clear_below(space, center) + Vector2(0.0, projectile_half_width + wall_margin + 0.5)
		center = anchor
		tip = center + shot.direction * tip_distance
		shot.origin = tip
	if _spawn_clear(space, anchor, center, shot.direction, tip_distance, TIP_MARGIN):
		return shot
	# The tip is not a legal birth place. Look for the largest distance (card tip first, then closer) at which the
	# WHOLE projectile hull fits, then refine it so the projectile front stops just short of the obstacle.
	var near := min_spawn_distance
	var found := -1.0
	var distance := tip_distance - 1.0
	while distance >= near:
		if _spawn_clear(space, anchor, center, shot.direction, distance, wall_margin):
			found = distance
			break
		distance -= 1.0
	if found < 0.0:
		shot.ok = false  # point blank: nothing spawns, nothing is consumed
		return shot
	var low := found
	var high := minf(found + 1.0, tip_distance)
	for _i in range(12):
		var mid := (low + high) * 0.5
		if _spawn_clear(space, anchor, center, shot.direction, mid, wall_margin):
			low = mid
		else:
			high = mid
	shot.origin = center + shot.direction * low
	shot.pulled_back = true
	return shot


## The first point straight below `from` that is outside every obstacle (the face of the wall the player is flush
## under), at most `body_anchor_offset.y + 10` px down; the full offset when none is found.
func _first_clear_below(space: PhysicsDirectSpaceState2D, from: Vector2) -> Vector2:
	var limit := int(body_anchor_offset.y) + 10
	var query := PhysicsPointQueryParameters2D.new()
	query.collision_mask = obstacle_mask
	for step in range(1, limit + 1):
		query.position = from + Vector2(0.0, step)
		if space.intersect_point(query, 1).is_empty():
			return query.position
	return from + body_anchor_offset


## Can a projectile be born `distance` along `direction` from the orbit centre? Two conditions, both against the real
## physics: its whole hull (length, width and `margin` in front and behind) overlaps nothing, and the path from the
## anchor to that point crosses nothing (three parallel rays, so a thin wall between card and character is not skipped).
## The hull test is what a ray cannot do: a thin pole or a corner beside the line still kills a projectile at birth.
func _spawn_clear(
	space: PhysicsDirectSpaceState2D,
	anchor: Vector2,
	center: Vector2,
	direction: Vector2,
	distance: float,
	margin: float
) -> bool:
	var at := center + direction * distance
	var rect := RectangleShape2D.new()
	rect.size = Vector2((projectile_half_length + margin) * 2.0, projectile_half_width * 2.0)
	var overlap := PhysicsShapeQueryParameters2D.new()
	overlap.shape = rect
	overlap.transform = Transform2D(direction.angle(), at)
	overlap.collision_mask = obstacle_mask
	if not space.intersect_shape(overlap, 1).is_empty():
		return false
	var side := Vector2(-direction.y, direction.x)
	for lateral in [-projectile_half_width + 0.1, 0.0, projectile_half_width - 0.1]:
		var ray := PhysicsRayQueryParameters2D.create(anchor + side * lateral, at + side * lateral, obstacle_mask)
		if not space.intersect_ray(ray).is_empty():
			return false
	return true


## Recoil + flash + a few sparks at the muzzle. `color` defaults to the element colour.
func play_recoil(color := Color.TRANSPARENT) -> void:
	if _glyph == null:
		return
	var c := color if color.a > 0.0 else _glyph.color
	_glyph.flash = 1.0
	_glyph.queue_redraw()
	if _recoil_tween:
		_recoil_tween.kill()
	_recoil_amount = recoil_px
	_recoil_tween = create_tween().set_parallel(true)
	_recoil_tween.tween_property(self, "_recoil_amount", 0.0, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_recoil_tween.tween_property(_glyph, "flash", 0.0, 0.12)
	CombatFx.burst(_fx_parent(), _muzzle.global_position, c, aim_direction, 5, 80.0, 0.2, 35.0)


## The shot was blocked (wall at point blank): the card shudders, nothing is spawned or consumed.
func play_fizzle() -> void:
	if _glyph == null:
		return
	if _recoil_tween:
		_recoil_tween.kill()
	_recoil_amount = recoil_px * 0.5
	_recoil_tween = create_tween()
	_recoil_tween.tween_property(self, "_recoil_amount", 0.0, 0.06)
	CombatFx.burst(
		_fx_parent(),
		orbit_center() + aim_direction * (orbit_distance(aim_direction) * 0.5),
		Color(0.7, 0.7, 0.75),
		-aim_direction,
		3,
		30.0,
		0.15,
		60.0
	)


# ---- internals --------------------------------------------------------------------------------------------------


func _fx_parent() -> Node:
	return get_tree().current_scene if get_tree().current_scene else get_parent()


func _capture_shown() -> void:
	_shown_canvas = get_viewport().get_canvas_transform()
	_shown_pivot = orbit_center()
	_shown_valid = true


func _current_direction(shown := false) -> Vector2:
	if aim_override != Vector2.ZERO:
		return aim_override.normalized()
	match aim_source:
		AimSource.MOUSE:
			if mouse_active:
				var to_cursor := mouse_world_position() - orbit_center()
				if shown and _shown_valid:
					to_cursor = _shown_canvas.affine_inverse() * cursor_view_position() - _shown_pivot
				if to_cursor.length() >= min_aim_distance:
					return to_cursor.normalized()
				return aim_direction
			return _hint
		AimSource.STICK:
			if _stick.length() > 0.2:
				return _stick.normalized()
			return aim_direction
		_:
			return _hint
	return aim_direction


func _apply(direction: Vector2) -> void:
	aim_direction = direction
	_update_depth(direction)  # first: it may shift position.y, which the pivot below has to take back out
	if _pivot:
		_pivot.position = Vector2(0.0, -_sort_shift) + orbit_center_offset
		_pivot.rotation = direction.angle()
		if _glyph:
			_glyph.position.x = orbit_distance(direction) - _recoil_amount
			_glyph.rotation = -_pivot.rotation  # the card always stands upright while orbiting
		if _muzzle:
			_muzzle.position.x = muzzle_distance(direction)
	aimed.emit(direction)


## Simulated depth: aiming up the card is on the far side of the head (drawn behind the body), aiming down it is on the
## near side (in front). The switch sits at the horizontal extremes of the orbit, where the card is beside the body, so
## it never pops over the silhouette.
## HOW: the Player is a y-sorted node, so the tree order of its children is ignored: each child is drawn by its own y.
## The card therefore takes the body sprite's y, a hair below it (in front) or above it (behind): it sorts exactly like
## the character does against every enemy, wall and prop (the Player's place in the world is untouched; no z_index is
## used), and only against the body sprite does it flip. The tree order is also kept in step for parents that are not
## y-sorted. The aim does not move (see orbit_center).
func _update_depth(direction: Vector2) -> void:
	var behind := direction.y < (depth_hysteresis if _behind else -depth_hysteresis)
	_behind = behind
	var parent := get_parent()
	if parent == null:
		return
	if body_sprite != null and body_sprite.get_parent() == parent:
		if not is_equal_approx(position.y, _sort_applied_y):
			_sort_shift = 0.0  # somebody else moved the node since: its position is the logical one again
		var logical_y := position.y - _sort_shift
		var key_y := body_sprite.position.y + (-DEPTH_SORT_NUDGE if behind else DEPTH_SORT_NUDGE)
		_sort_shift = key_y - logical_y
		_sort_applied_y = key_y
		position.y = key_y
		var in_back := get_index() < body_sprite.get_index()
		if behind != in_back:
			parent.move_child(self, body_sprite.get_index())
	else:
		parent.move_child(self, 0 if behind else parent.get_child_count() - 1)


## The orbiting card: draws the ORIGINAL art of the active card (AbilityDef.card_art + icon), always upright (never
## rotates with the aim; it orbits the head and may overlap the body). Without art (never in the game) it falls back
## to a plain element-tinted card so a missing texture is visible, not invisible.
class _CardGlyph:
	extends Node2D
	## on-screen size of the card: the approved orbit card was 8x12; the original art keeps its 83:126 proportion
	const CARD_SIZE := Vector2(12, 18)
	const ICON_SIZE := Vector2(6, 6)
	## tamanho em tela da carta orbital V03 (arte nativa 16x24): CARD_SIZE / 16x24 = 0.75, como antes da V03
	const ORBIT_SCALE := Vector2(0.75, 0.75)
	var color := Color.WHITE
	var flash := 0.0
	var art: Texture2D
	var icon: Texture2D
	## Sprint 04: the orbital pack art (base, symbol, border: native 16x24, nearest) and the rarity aura behind it
	var layers: Array[Texture2D] = []
	var aura: Texture2D
	var aura_tint := Color.WHITE
	## the def whose art is drawn now (CardAim compares it with the active card)
	var shown: AbilityDef
	var _clock := 0.0

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	## Shows the orbital art of `def` (layers empty = the old glyph made of the original card art).
	func show_def(def: AbilityDef) -> void:
		shown = def
		art = def.card_art
		icon = def.card_icon
		layers = OrbitalArt.layers(OrbitalArt.key_for(def), def.rarity)
		aura = OrbitalArt.aura(def.rarity) if not layers.is_empty() else null
		aura_tint = OrbitalArt.aura_tint(def.rarity)
		texture_filter = (
			CanvasItem.TEXTURE_FILTER_NEAREST if not layers.is_empty() else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		)
		queue_redraw()

	func _draw() -> void:
		var tint := Color.WHITE.lerp(Color(2, 2, 2), flash * 0.5)
		if not layers.is_empty():
			if aura != null:
				var frame := int(_clock * OrbitalArt.AURA_FPS) % OrbitalArt.AURA_FRAMES
				var size := Vector2(OrbitalArt.AURA_FRAME)
				var src := Rect2(Vector2(frame * size.x, 0.0), size)
				var shown := size * ORBIT_SCALE  # a aura acompanha a escala da carta
				draw_texture_rect_region(aura, Rect2(-shown / 2.0, shown), src, aura_tint)
			# Sprint 09B: a arte V03 e 16x24, mas o tamanho em tela e o da carta aprovada (12x18): escala 0.75
			for layer in layers:
				draw_texture_rect(layer, Rect2(-CARD_SIZE / 2.0, CARD_SIZE), false, tint)
			return
		draw_circle(Vector2.ZERO, 9.0, Color(color.r, color.g, color.b, 0.16 + 0.2 * flash))
		if art == null:
			draw_rect(Rect2(-5, -8, 10, 16), color.lerp(Color.WHITE, flash))
			return
		draw_texture_rect(art, Rect2(-CARD_SIZE / 2.0, CARD_SIZE), false, tint)
		if icon:
			var at := Vector2(-ICON_SIZE.x / 2.0, CARD_SIZE.y / 2.0 - ICON_SIZE.y - 1.0)
			draw_texture_rect(icon, Rect2(at, ICON_SIZE), false, tint)

	func _process(delta: float) -> void:
		_clock += delta
		if flash > 0.0 or aura != null:
			queue_redraw()


## Shows the card of `def` (its original art) on the orbit. A different card plays a quick swap: the card turns
## edge-on, the art changes, it pops back with a small overshoot (~0.18 s real time, even in slow motion).
func set_card(def: AbilityDef, animate := true) -> void:
	if _glyph == null or def == null:
		return
	var look := [def.card_art, OrbitalArt.key_for(def), def.rarity]
	var changed := _look != look
	_look = look
	_def = def
	card_id = def.id
	element = def.element
	if not changed:
		return
	if _swap_tween:
		_swap_tween.kill()
	if not animate or not is_inside_tree():
		_glyph.show_def(def)
		_glyph.scale = Vector2.ONE
		return
	_swap_tween = create_tween().set_speed_scale(1.0 / maxf(Engine.time_scale, 0.05))
	_swap_tween.tween_property(_glyph, "scale:x", 0.0, 0.05)
	_swap_tween.tween_callback(
		func() -> void:
			_glyph.show_def(def)
	)
	_swap_tween.tween_property(_glyph, "scale", Vector2(1.25, 1.25), 0.08).set_trans(Tween.TRANS_BACK)
	_swap_tween.tween_property(_glyph, "scale", Vector2.ONE, 0.05)
	if is_inside_tree():
		var tint := CombatFx.element_color(def.element)
		CombatFx.burst(_fx_parent(), _glyph.global_position, tint, Vector2.UP, 4, 40.0, 0.2, 180.0)


## Texture currently on the orbit card (probe: the art must follow the active card).
func orbit_art() -> Texture2D:
	return _glyph.art if _glyph else null


## Preparation preview of a targeted ability: a line along the aim and a circle where it would land.
## `valid` tints it (red = cannot be confirmed). Cleared with clear_preview().
func show_preview(
	range_px: float, radius_px: float, valid := true, style := PreviewStyle.LINE, range_min_px := 0.0
) -> void:
	preview_active = true
	preview_range = range_px
	preview_radius = radius_px
	preview_valid = valid
	preview_style = style
	preview_range_min = range_min_px
	if _preview == null:
		_preview = _AimPreview.new()
		_preview.name = "Preview"
		_preview.z_index = 1
		add_child(_preview)
	_preview.owner_aim = self
	_preview.queue_redraw()


func clear_preview() -> void:
	preview_active = false
	if _preview:
		_preview.queue_free()
		_preview = null


## World point a targeted ability would hit: along the aim, at the cursor distance clamped to the preview range.
func target_point() -> Vector2:
	var center := orbit_center()
	var cursor_distance := (mouse_world_position() - center).length() if mouse_active else preview_range
	if aim_distance_override >= 0.0:
		cursor_distance = aim_distance_override
	return center + aim_direction * clampf(cursor_distance, maxf(min_aim_distance, preview_range_min), preview_range)


class _AimPreview:
	extends Node2D
	var owner_aim: CardAim

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if owner_aim == null:
			return
		var origin := owner_aim.orbit_center() - global_position
		var target := owner_aim.target_point() - global_position
		if owner_aim.preview_style == PreviewStyle.METEOR:
			var heat := Color(1.0, 0.5, 0.12, 0.75) if owner_aim.preview_valid else Color(1.0, 0.25, 0.3, 0.8)
			FireMeteor.draw_ring(self, target, owner_aim.preview_radius, heat, 3)
			draw_rect(Rect2(target - Vector2.ONE, Vector2(2, 2)), heat)
			return
		var col := Color(0.55, 1.0, 0.8, 0.9) if owner_aim.preview_valid else Color(1.0, 0.3, 0.35, 0.9)
		draw_dashed_line(origin, target, col, 1.0, 3.0)
		draw_circle(target, owner_aim.preview_radius, Color(col.r, col.g, col.b, 0.18))
		draw_arc(target, owner_aim.preview_radius, 0.0, TAU, 32, col, 1.0)
