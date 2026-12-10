class_name TouchAimIndicator
extends Node2D
## Android playtest V0.1: what the player sees while a card is being aimed with a finger. Lives in the world, under the
## Player. One shape per way a card reaches its target, tinted by the card's element:
##   projectile            dashed trajectory with an arrow head
##   sequential (Earth)    the line of spikes, one tick per spike, over its real length
##   ground point (Fire)   dashed line to the chosen point (the ring itself is the existing CardAim preview)
## The shape turns red-ish and thin when releasing now would cancel (inside the neutral zone).

const DEFAULT_REACH := 240.0

var combat: TouchCombat
var router: TouchAimRouter


func _ready() -> void:
	z_index = 40
	top_level = false


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if combat == null or not combat.is_preparing() or combat.player == null:
		return
	var slot := combat.prepared_slot()
	var id := combat.player.loadout.ability_at(slot)
	var def := AbilityTuning.get_def(id) if id != &"" else null
	if def == null or def.kind == AbilityDef.Kind.INSTANT:
		return
	var aim := combat.player.card_aim
	var armed := router != null and router.would_fire(slot)
	var color := CombatFx.element_color(def.element)
	color.a = 0.85 if armed else 0.35
	var origin := aim.orbit_center() - global_position
	var dir := aim.aim_direction
	var module := def.get_module()
	if module.ground_point():
		var target := aim.target_point() - global_position
		draw_dashed_line(origin, target, color, 1.5, 4.0)
		return
	var reach := reach_of(def)
	var end := origin + dir * reach
	if module.get("count") != null and module.get("spacing") != null:  # sequential: one tick per spike
		var count := int(module.get("count"))
		var spacing := float(module.get("spacing"))
		for i in count:
			var at := origin + dir * (spacing * (i + 1))
			var side := dir.orthogonal() * 5.0
			draw_line(at - side, at + side, color, 2.0)
		end = origin + dir * (spacing * count)
	draw_dashed_line(origin, end, color, 2.0 if armed else 1.0, 5.0)
	if armed:
		var side := dir.orthogonal() * 6.0
		draw_colored_polygon(PackedVector2Array([end + dir * 8.0, end + side, end - side]), color)


## How far the indicator reaches for a card: its own aiming range when it has one, else a sensible default.
static func reach_of(def: AbilityDef) -> float:
	var module := def.get_module()
	if module.get("count") != null and module.get("spacing") != null:
		return float(module.get("spacing")) * float(module.get("count"))
	return maxf(def.target_range, DEFAULT_REACH)
