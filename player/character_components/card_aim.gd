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
## Distance from this node to the card centre.
@export var orbit_radius := 14.0
## The muzzle is the card's tip: this far beyond the card centre.
@export var muzzle_extra := 4.0
## Inside this distance from the pivot the aim keeps its last direction (the cursor over the character must not jitter).
@export var min_aim_distance := 6.0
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
@export var use_custom_cursor := true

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

var _hint := Vector2.DOWN
var _stick := Vector2.ZERO
var _mouse_view_pos := Vector2.ZERO
var _pivot: Node2D
var _glyph: _CardGlyph
var _muzzle: Marker2D
var _sparks_anchor: Node2D
var _recoil_tween: Tween
var _behind := false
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
	_glyph.position = Vector2(orbit_radius, 0)
	_pivot.add_child(_glyph)
	_muzzle = Marker2D.new()
	_muzzle.name = "Muzzle"
	_muzzle.position = Vector2(orbit_radius + muzzle_extra, 0)
	_pivot.add_child(_muzzle)
	_apply(_current_direction())


func _init() -> void:
	process_priority = 100  # after the Camera2D has smoothed this frame, so the captured pair is the rendered one


func _enter_tree() -> void:
	if use_custom_cursor and aim_source == AimSource.MOUSE and not deterministic_input:
		_set_crosshair_cursor()


func _exit_tree() -> void:
	if use_custom_cursor and aim_source == AimSource.MOUSE and not deterministic_input:
		Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		if deterministic_input and event.device != SCRIPTED_DEVICE:
			return
		set_mouse_view_position((event as InputEventMouse).position)


func _process(_delta: float) -> void:
	_capture_shown()
	_apply(_current_direction())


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


## Where the cursor points in WORLD coordinates (camera, zoom and stretch included).
func mouse_world_position() -> Vector2:
	var view := _mouse_view_pos if deterministic_input else get_viewport().get_mouse_position()
	return get_viewport().get_canvas_transform().affine_inverse() * view


## Unit direction of the aim right now, from the live mouse/camera/character state (used for the card visuals).
func current_direction() -> Vector2:
	return _current_direction()


## Unit direction as the player SEES it: the cursor against the card/character of the last rendered frame. This is
## what a shot uses: the camera smoothing moves the character on screen, and the shot must go where the cursor is
## on screen at that moment, even if a physics tick has already moved the character.
func shown_direction() -> Vector2:
	return _current_direction(true)


func get_muzzle_position() -> Vector2:
	return global_position + aim_direction * (orbit_radius + muzzle_extra)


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
	var tip := global_position + shot.direction * (orbit_radius + muzzle_extra)
	shot.origin = tip
	var world := get_world_2d()
	if world == null or obstacle_mask == 0:
		return shot
	var space := world.direct_space_state
	# Where do the sweep rays start? Normally at the pivot. A tall wall collider can contain the pivot itself
	# (standing right below it): then the rays start at the body anchor (the feet), so shooting AWAY from the wall
	# still works.
	var anchor := global_position
	var point := PhysicsPointQueryParameters2D.new()
	point.position = global_position
	point.collision_mask = obstacle_mask
	if not space.intersect_point(point, 1).is_empty():
		anchor += body_anchor_offset
	# sweep the path the projectile would really take: its width (three parallel rays) and its length (it extends
	# projectile_half_length beyond its origin, so a wall just past the card tip would already overlap it at birth)
	var reach := orbit_radius + muzzle_extra + projectile_half_length
	var side := Vector2(-shot.direction.y, shot.direction.x)
	var nearest := INF
	for lateral in [-projectile_half_width, 0.0, projectile_half_width]:
		var query := PhysicsRayQueryParameters2D.create(
			anchor + side * lateral, global_position + shot.direction * reach + side * lateral, obstacle_mask
		)
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			nearest = minf(nearest, ((hit.position as Vector2) - global_position).dot(shot.direction))
	if nearest == INF:
		return shot
	var safe_distance := nearest - projectile_half_length - wall_margin
	if safe_distance >= orbit_radius + muzzle_extra:
		return shot  # the wall is far enough: the tip is safe
	if safe_distance < min_spawn_distance:
		shot.ok = false
		return shot
	shot.origin = global_position + shot.direction * safe_distance
	shot.pulled_back = true
	return shot


## Recoil + flash + a few sparks at the muzzle. `color` defaults to the element colour.
func play_recoil(color := Color.TRANSPARENT) -> void:
	if _glyph == null:
		return
	var c := color if color.a > 0.0 else _glyph.color
	_glyph.flash = 1.0
	_glyph.queue_redraw()
	if _recoil_tween:
		_recoil_tween.kill()
	_glyph.position.x = orbit_radius - recoil_px
	_recoil_tween = create_tween().set_parallel(true)
	_recoil_tween.tween_property(_glyph, "position:x", orbit_radius, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(
		Tween.EASE_OUT
	)
	_recoil_tween.tween_property(_glyph, "flash", 0.0, 0.12)
	CombatFx.burst(_fx_parent(), _muzzle.global_position, c, aim_direction, 5, 80.0, 0.2, 35.0)


## The shot was blocked (wall at point blank): the card shudders, nothing is spawned or consumed.
func play_fizzle() -> void:
	if _glyph == null:
		return
	if _recoil_tween:
		_recoil_tween.kill()
	_glyph.position.x = orbit_radius - recoil_px * 0.5
	_recoil_tween = create_tween()
	_recoil_tween.tween_property(_glyph, "position:x", orbit_radius, 0.06)
	CombatFx.burst(
		_fx_parent(),
		global_position + aim_direction * (orbit_radius * 0.5),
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
	_shown_pivot = global_position
	_shown_valid = true


func _current_direction(shown := false) -> Vector2:
	if aim_override != Vector2.ZERO:
		return aim_override.normalized()
	match aim_source:
		AimSource.MOUSE:
			if mouse_active:
				var to_cursor := mouse_world_position() - global_position
				if shown and _shown_valid:
					var view := _mouse_view_pos if deterministic_input else get_viewport().get_mouse_position()
					to_cursor = _shown_canvas.affine_inverse() * view - _shown_pivot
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
	if _pivot:
		_pivot.rotation = direction.angle()
		if _glyph:
			_glyph.rotation = -_pivot.rotation  # the card always stands upright while orbiting
	# draw the card behind the character while aiming away from the camera (up), in front otherwise
	var behind := direction.y < -0.35
	if behind != _behind and get_parent():
		_behind = behind
		get_parent().move_child(self, 0 if behind else get_parent().get_child_count() - 1)
	aimed.emit(direction)


func _set_crosshair_cursor() -> void:
	var img := Image.create(15, 15, false, Image.FORMAT_RGBA8)
	var ink := Color(1, 1, 1, 1)
	var edge := Color(0, 0, 0, 0.85)
	for i in range(15):
		if abs(i - 7) >= 3:
			for o in [-1, 0, 1]:
				var c := ink if o == 0 else edge
				img.set_pixel(i, 7 + o, c)
				img.set_pixel(7 + o, i, c)
	img.set_pixel(7, 7, ink)
	Input.set_custom_mouse_cursor(ImageTexture.create_from_image(img), Input.CURSOR_ARROW, Vector2(7, 7))


## PLACEHOLDER art for the orbiting card (drawn in code, no asset): a small gold-rimmed card tinted by element,
## always upright
## (never rotates with the aim; it orbits the head and may overlap the body). Replaced in Visual Identity 2.0.
class _CardGlyph:
	extends Node2D
	var color := Color.WHITE
	var flash := 0.0

	func _draw() -> void:
		var gold := Color(0.96, 0.78, 0.25)
		draw_circle(Vector2.ZERO, 8.0, Color(color.r, color.g, color.b, 0.16))
		draw_rect(Rect2(-4, -6, 8, 12), Color(0.12, 0.08, 0.2))
		draw_rect(Rect2(-4, -6, 8, 12), gold, false, 1.0)
		draw_rect(Rect2(-3, -5, 6, 10), color.lerp(Color.WHITE, flash))
		draw_rect(Rect2(-1, -1, 2, 2), Color.WHITE)

	func _process(_delta: float) -> void:
		if flash > 0.0:
			queue_redraw()
