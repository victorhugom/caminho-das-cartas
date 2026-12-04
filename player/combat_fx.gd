class_name CombatFx extends RefCounted
## Small, cheap, deterministic spark bursts and the PLACEHOLDER element colours used by Combat 2.0 feedback.
## The colours are NOT the final identity (Visual Identity 2.0 replaces them); they only keep elements distinguishable.

const ELEMENT_COLORS := {
	Enums.ELEMENTS.Neutral: Color(1.0, 0.93, 0.55),
	Enums.ELEMENTS.Water: Color(0.45, 0.9, 1.0),
	Enums.ELEMENTS.Earth: Color(0.62, 0.82, 0.38),
	Enums.ELEMENTS.Fire: Color(1.0, 0.55, 0.2),
	Enums.ELEMENTS.Air: Color(0.92, 0.95, 1.0),
	Enums.ELEMENTS.SUPER: Color(0.95, 0.5, 1.0),
}


static func element_color(element: Enums.ELEMENTS) -> Color:
	return ELEMENT_COLORS.get(element, Color.WHITE)


## Contact with an enemy: a punchy burst in the element colour plus a few bright white sparks.
static func impact_enemy(parent: Node, world_pos: Vector2, color: Color, direction: Vector2) -> void:
	burst(parent, world_pos, color, -direction, 8, 95.0, 0.28, 80.0)
	burst(parent, world_pos, Color(1, 1, 1), -direction, 3, 55.0, 0.16, 110.0)


## Contact with a wall / furniture: a smaller, duller, shorter puff of grey dust, clearly different from an enemy hit.
static func impact_wall(parent: Node, world_pos: Vector2, direction: Vector2) -> void:
	burst(parent, world_pos, Color(0.72, 0.7, 0.78), -direction, 4, 42.0, 0.2, 95.0)


## Short brightening of a sprite (a hit flash). Safe to call again while one is running.
static func hit_flash(item: CanvasItem, strength := 2.2, duration := 0.12) -> void:
	if item == null or not item.is_inside_tree():
		return
	if item.has_meta("_hit_flash_tween"):
		var running: Variant = item.get_meta("_hit_flash_tween")
		if running is Tween and (running as Tween).is_valid():
			(running as Tween).kill()
	item.modulate = Color(strength, strength, strength, item.modulate.a)
	var tween := item.create_tween()
	item.set_meta("_hit_flash_tween", tween)
	tween.tween_property(item, "modulate", Color(1, 1, 1, item.modulate.a), duration)


## One-shot burst of square pixels at a world position. `direction` is the main emission direction (world space).
static func burst(
	parent: Node, world_pos: Vector2, color: Color, direction: Vector2, amount := 6, speed := 70.0, life := 0.25, spread := 40.0
) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = life
	p.direction = direction
	p.spread = spread
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	p.color = color
	p.use_fixed_seed = true
	p.seed = 7
	p.emitting = true
	p.finished.connect(p.queue_free)
	parent.add_child(p)
	p.global_position = world_pos
	return p
