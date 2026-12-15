class_name TouchAimIndicator
extends Node2D
## Twin-stick aim feedback (RC3): drawn in the world, under the Player, only while the aim stick is held. It shows where
## the action button's card (the selected one) would go, tinted by the card's element:
##   projectile            dashed trajectory with an arrow head
##   sequential (Earth)    the line of spikes, one tick per spike, over its real length
##   ground point (Fire)   dashed line to the chosen point and a ring on it
## With the basic card selected (no ability of its own) nothing is drawn: the orbiting card already shows the basic aim.
## Everything starts at the orbit centre of the Player, never at a card of the interface.

const DEFAULT_REACH := 240.0

var combat: TouchCombat


func _ready() -> void:
	z_index = 40
	top_level = false


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if combat == null or combat.player == null or not combat.aim_active or not combat.action_available():
		return
	var def := combat.selected_def()
	if def == null or def.kind == AbilityDef.Kind.INSTANT or def.kind == AbilityDef.Kind.UNLOCK:
		return
	var aim := combat.player.card_aim
	var color := CombatFx.element_color(def.element)
	color.a = 0.8
	var origin := aim.orbit_center() - global_position
	var dir := aim.aim_direction
	var module := def.get_module()
	if module.ground_point() or def.kind == AbilityDef.Kind.TARGETED:
		var far := def.target_range
		var distance := lerpf(def.target_range_min, far, clampf(combat.aim_strength, 0.0, 1.0))
		var target := origin + dir * maxf(distance, 8.0)
		draw_dashed_line(origin, target, color, 1.5, 4.0)
		draw_arc(
			target, maxf(def.area_radius if module.ground_point() else def.target_radius, 6.0), 0.0, TAU, 24, color, 1.5
		)
		return
	var end := origin + dir * reach_of(def)
	if module.get("count") != null and module.get("spacing") != null:  # sequential: one tick per spike
		var count := int(module.get("count"))
		var spacing := float(module.get("spacing"))
		for i in count:
			var at := origin + dir * (spacing * (i + 1))
			var side := dir.orthogonal() * 5.0
			draw_line(at - side, at + side, color, 2.0)
		end = origin + dir * (spacing * count)
	draw_dashed_line(origin, end, color, 2.0, 5.0)
	var side := dir.orthogonal() * 6.0
	draw_colored_polygon(PackedVector2Array([end + dir * 8.0, end + side, end - side]), color)


## How far the indicator reaches for a card: its own aiming range when it has one, else a sensible default.
static func reach_of(def: AbilityDef) -> float:
	var module := def.get_module()
	if module.get("count") != null and module.get("spacing") != null:
		return float(module.get("spacing")) * float(module.get("count"))
	return maxf(def.target_range, DEFAULT_REACH)
