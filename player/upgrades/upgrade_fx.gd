class_name UpgradeFx
extends Node2D
## PLACEHOLDER awakening animation of a single-use card (M4.4): expanding rings, sparks, a rising text and a sound,
## all procedural and made of original game sounds. The final animation (art direction) belongs to M6/M8; the Salsicha
## gets its own in M5. Frees itself after DURATION.

const DURATION := 1.2
const SOUND := preload("res://assets/sounds/powerupupgrade.mp3")

var color := Color(1.0, 0.85, 0.35)
var text := ""
var _t := 0.0


static func play(parent: Node, at: Vector2, tint: Color, line: String) -> UpgradeFx:
	var fx := UpgradeFx.new()
	fx.color = tint
	fx.text = line
	fx.position = at
	fx.z_index = 200
	fx.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(fx)
	return fx


func _ready() -> void:
	var sound := AudioStreamPlayer.new()
	sound.stream = SOUND
	sound.volume_db = -6.0
	sound.pitch_scale = 1.15
	add_child(sound)
	sound.play()
	var sparks := CPUParticles2D.new()
	sparks.emitting = true
	sparks.one_shot = true
	sparks.amount = 28
	sparks.lifetime = 0.9
	sparks.explosiveness = 1.0
	sparks.spread = 180.0
	sparks.gravity = Vector2(0, -40)
	sparks.initial_velocity_min = 40.0
	sparks.initial_velocity_max = 90.0
	sparks.scale_amount_min = 1.5
	sparks.scale_amount_max = 3.0
	sparks.color = color
	add_child(sparks)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", color.lightened(0.3))
	label.add_theme_color_override("font_outline_color", Color(0.1, 0.0, 0.2))
	label.add_theme_constant_override("outline_size", 4)
	label.position = Vector2(-70, -34)
	label.size = Vector2(140, 14)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.name = "Text"
	add_child(label)


func _process(delta: float) -> void:
	_t += delta
	var label := get_node_or_null("Text") as Label
	if label != null:
		label.position.y = -34.0 - 22.0 * (_t / DURATION)
		label.modulate.a = clampf(1.6 - _t / DURATION * 1.6, 0.0, 1.0)
	queue_redraw()
	if _t >= DURATION:
		queue_free()


func _draw() -> void:
	for ring in 3:
		var k := clampf(_t / DURATION - ring * 0.12, 0.0, 1.0)
		if k <= 0.0:
			continue
		var tint := Color(color.r, color.g, color.b, (1.0 - k) * 0.9)
		draw_arc(Vector2.ZERO, 8.0 + k * 52.0, 0.0, TAU, 40, tint, 2.0)
