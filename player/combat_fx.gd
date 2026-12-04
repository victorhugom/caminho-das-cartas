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
