class_name TouchAimIndicator
extends Node2D
## Twin-stick aim feedback: drawn in the world, under the Player, ONLY while the aim stick is dragged past its
## dead zone.
## It shows exactly where the shot will go if the stick is let go now: a line from the muzzle (the orbiting card of the
## Player, never a card of the interface) along the aim, ending where the first wall would stop it, with an arrow head.
## Same solver as the real shot (`CardAim.solve_shot`), so what the line shows near a wall is what happens:
##   normal     gold line, solid, arrow head
##   pulled back  the muzzle was moved in front of the wall: the line starts there
##   blocked    point-blank wall, nothing would leave: the line is red and short, with a cross
## Inside the dead zone nothing is drawn: that is the "let go to cancel" zone.

const REACH := 190.0
const SOLID_COLOR := Color(1.0, 0.85, 0.35, 0.9)
const BLOCKED_COLOR := Color(1.0, 0.25, 0.25, 0.9)
const TARGET_COLOR := Color(1.0, 0.5, 0.12, 0.75)

var combat: TouchCombat
var _was_drawn := false


func _ready() -> void:
	z_index = 40
	top_level = false


func _process(_delta: float) -> void:
	if combat != null and (combat.aim_active or _was_drawn):  # idle = no per-frame canvas redraw (mobile cost)
		queue_redraw()
	_was_drawn = combat != null and combat.aim_active


func _draw() -> void:
	if combat == null or combat.player == null or not combat.aim_active or combat.aim_direction == Vector2.ZERO:
		return
	var aim := combat.player.card_aim
	var dir := combat.aim_direction
	var shot := aim.solve_shot(dir)
	var origin := shot.origin - global_position
	if not shot.ok:
		var short := origin + dir * 14.0
		draw_line(origin, short, BLOCKED_COLOR, 2.0)
		var side := dir.orthogonal() * 5.0
		draw_line(short - side, short + side, BLOCKED_COLOR, 2.0)
		return
	var end := origin + dir * REACH
	var ray := PhysicsRayQueryParameters2D.create(shot.origin, shot.origin + dir * REACH, aim.obstacle_mask)
	var hit := aim.get_world_2d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		end = (hit["position"] as Vector2) - global_position
	draw_line(origin, end, SOLID_COLOR, 2.0)
	var side := dir.orthogonal() * 6.0
	draw_colored_polygon(PackedVector2Array([end + dir * 8.0, end + side, end - side]), SOLID_COLOR)
	draw_circle(origin, 2.5, SOLID_COLOR)
	_draw_target_marker()


## V02: the line is ALWAYS the stick's language (direction of the basic shot). A selected card that lands on a ground
## point (the meteor, targeted cards) adds ONE ring where its action button would hit: the same distance the stick
## strength sets. Cards that just shoot add nothing, so the stick never changes meaning with the selection.
func _draw_target_marker() -> void:
	var def := combat.selected_def()
	if def == null or def.kind == AbilityDef.Kind.INSTANT or not combat.ground_point(def):
		return
	var aim := combat.player.card_aim
	var target := aim.target_point() - global_position
	var radius := maxf(def.area_radius, 6.0)
	draw_arc(target, radius, 0.0, TAU, 28, TARGET_COLOR, 2.0)
	draw_circle(target, 2.0, TARGET_COLOR)
