class_name EarthPlaytest
extends RefCounted
## DEBUG-ONLY controlled environment for the Earth spikes (V22 Sprint 01-E): `tools\playtest.ps1 -Earth`
## (or `--earth-test` / OMDC_EARTH_TEST=1 in a debug build) builds, around the player in the first scene with
## abilities, stations to judge the card quickly: one target, an aligned group, a dispersed group, targets next to
## walls, the maximum reach (with a 32 px ruler) and a live group to fight while moving.
## Targets are dummy Eyes (tracking distance 0: they never chase or shoot) that come back 2 s after dying.
## Exists only in debug builds, spawns nothing in production scenes on disk and touches no .tscn.

const EYE_SCENE := preload("res://enemies/enemyEye.tscn")
const RESPAWN_SECONDS := 2.0
## station name -> dummy positions relative to the player
const DUMMIES := {
	"1 alvo": [Vector2(-100, 0)],
	"grupo alinhado": [Vector2(0, -70), Vector2(0, -102), Vector2(0, -134), Vector2(0, -166)],
	"grupo disperso": [Vector2(210, -110), Vector2(130, -210), Vector2(260, 40), Vector2(190, 130), Vector2(300, -30)],
	"alcance maximo": [Vector2(150, 0), Vector2(215, 0)],
}
## walls (centre, size) with a dummy hidden behind each
const WALLS := [[Vector2(-210, 110), Vector2(4, 120)], [Vector2(-100, -110), Vector2(120, 4)]]
const BEHIND := [Vector2(-262, 110), Vector2(-100, -158)]
const LIVE_EYES := [Vector2(-420, -300), Vector2(-380, -340), Vector2(-460, -340)]


static func enabled() -> bool:
	if not OS.is_debug_build():
		return false
	return OS.get_environment("OMDC_EARTH_TEST") == "1" or OS.get_cmdline_user_args().has("--earth-test")


## Builds the arena under the player's parent. Returns the arena node.
static func spawn(player: Node2D) -> Node2D:
	var arena := EarthArena.new()
	arena.name = "EarthPlaytestArena"
	player.get_parent().add_child.call_deferred(arena)
	arena.global_position = player.global_position
	arena.build.call_deferred()
	return arena


class EarthArena:
	extends Node2D

	var dummies_spawned := 0

	func build() -> void:
		for station in EarthPlaytest.DUMMIES:
			for offset: Vector2 in EarthPlaytest.DUMMIES[station]:
				_dummy(offset)
			_label(station, EarthPlaytest.DUMMIES[station][0] + Vector2(-40, 20))
		for i in EarthPlaytest.WALLS.size():
			_wall(EarthPlaytest.WALLS[i][0], EarthPlaytest.WALLS[i][1])
			_dummy(EarthPlaytest.BEHIND[i])
		_label("paredes: o alvo atras nao deve morrer", Vector2(-290, 40))
		for offset: Vector2 in EarthPlaytest.LIVE_EYES:
			_live_eye(offset)
		_label("Eyes vivos (cacar em movimento)", Vector2(-480, -270))
		queue_redraw()

	func _draw() -> void:
		# 32 px ruler up and to the right of the player, the 160 px mark brighter (the card's reach)
		for i in range(1, 7):
			var shade := 0.9 if i == 5 else 0.35
			var x := 32.0 * i
			draw_line(Vector2(x, -4), Vector2(x, 4), Color(1, 1, 1, shade), 1.0)
		draw_line(Vector2(0, 0), Vector2(192, 0), Color(1, 1, 1, 0.2), 1.0)

	func _dummy(offset: Vector2) -> void:
		var eye := EarthPlaytest.EYE_SCENE.instantiate() as EnemyEye
		eye.speed = 0
		eye.tracking_distance = 0
		eye.position = offset
		add_child(eye)
		dummies_spawned += 1
		eye.tree_exited.connect(_respawn.bind(offset))

	func _respawn(offset: Vector2) -> void:
		if not is_inside_tree():
			return
		get_tree().create_timer(EarthPlaytest.RESPAWN_SECONDS).timeout.connect(_dummy.bind(offset))

	func _live_eye(offset: Vector2) -> void:
		var eye := EarthPlaytest.EYE_SCENE.instantiate() as EnemyEye
		eye.speed = 32
		eye.position = offset
		add_child(eye)

	func _wall(centre: Vector2, size: Vector2) -> void:
		var body := StaticBody2D.new()
		body.collision_layer = 8
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = size
		shape.shape = rect
		body.add_child(shape)
		body.position = centre
		add_child(body)
		var mark := ColorRect.new()
		mark.color = Color(0.8, 0.8, 0.9, 0.8)
		mark.size = size
		mark.position = -size / 2.0
		body.add_child(mark)

	func _label(text: String, at: Vector2) -> Label:
		var label := Label.new()
		label.text = text
		label.position = at
		label.scale = Vector2(0.5, 0.5)
		label.modulate = Color(1, 1, 1, 0.7)
		add_child(label)
		return label
