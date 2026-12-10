class_name EnemyMaterialization
extends Node
## One reusable "emerges from the corrupted ground" state for ANY enemy (Polish V0.3, architecture; no art yet).
##
##   TELEGRAPH  the warning ring on the ground (EncounterController, `telegraph_seconds`; already existed)
##   EMERGING   this component: the enemy exists but is INERT: no AI, no attacks, no timers, no collisions, no
##              hurt/contact areas, so it cannot hurt, be hurt, block anyone or count as a threat
##   ACTIVE     everything is restored exactly as it was and the normal behaviour starts
##
## It touches no enemy script and no scene: it freezes the node with `process_mode = DISABLED` (this child keeps
## running) and restores what it saved. Sync points for art/audio: `started`, `impact` (config.impact_at), `finished`.

signal started(enemy: Node2D)
signal impact(enemy: Node2D)
signal finished(enemy: Node2D)

enum State { EMERGING, ACTIVE }

var state := State.EMERGING
var enemy: Node2D
var config: MaterializationConfig

var _saved_process_mode := Node.PROCESS_MODE_INHERIT
var _saved_layer := 0
var _saved_mask := 0
var _saved_areas: Array[Dictionary] = []
var _saved_modulate := Color.WHITE
var _player: AnimationPlayer
var _tween: Tween


## Starts the emergence of `target` and returns the component, or null when materialization is disabled (the enemy is
## then left completely untouched) or already running.
static func begin(target: Node2D, with_config: MaterializationConfig = null) -> EnemyMaterialization:
	var cfg := with_config if with_config != null else MaterializationConfig.load_current()
	if target == null or not cfg.enabled or target.has_node("Materialization"):
		return null
	var part := EnemyMaterialization.new()
	part.name = "Materialization"
	part.enemy = target
	part.config = cfg
	target.add_child(part)  # _ready freezes the enemy
	return part


func _ready() -> void:
	# pausable but NOT inherited: it keeps running while its enemy is DISABLED, yet it stops with the game's own pause
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_freeze()
	GlobalAudio.cue_if_defined(config.audio_event, enemy)
	started.emit(enemy)
	get_tree().create_timer(config.duration * config.impact_at, false).timeout.connect(_on_impact_time)
	_player = _find_player()
	if _player != null:  # the delivered art drives the emergence and ends it
		_player.process_mode = Node.PROCESS_MODE_PAUSABLE
		_player.animation_finished.connect(_on_animation_finished)
		_player.play(config.animation_name)
		return
	_tween = create_tween()
	var visual := _visual()
	if config.neutral_fade and visual != null:
		_saved_modulate = visual.modulate
		visual.modulate.a = 0.0
		_tween.tween_property(visual, "modulate:a", _saved_modulate.a, config.duration)
	else:
		_tween.tween_interval(config.duration)
	_tween.tween_callback(_finish)


func _on_impact_time() -> void:
	if state == State.EMERGING and is_instance_valid(enemy):
		impact.emit(enemy)


func _freeze() -> void:
	_saved_process_mode = enemy.process_mode
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	if enemy is CollisionObject2D:
		_saved_layer = (enemy as CollisionObject2D).collision_layer
		_saved_mask = (enemy as CollisionObject2D).collision_mask
		(enemy as CollisionObject2D).collision_layer = 0
		(enemy as CollisionObject2D).collision_mask = 0
	for node in enemy.find_children("*", "Area2D", true, false):
		var area := node as Area2D
		_saved_areas.append({"area": area, "monitoring": area.monitoring, "monitorable": area.monitorable})
		area.set_deferred("monitoring", false)
		area.set_deferred("monitorable", false)


func _unfreeze() -> void:
	if enemy is CollisionObject2D:
		(enemy as CollisionObject2D).collision_layer = _saved_layer
		(enemy as CollisionObject2D).collision_mask = _saved_mask
	for saved in _saved_areas:
		var area: Area2D = saved["area"]
		if is_instance_valid(area):
			area.set_deferred("monitoring", saved["monitoring"])
			area.set_deferred("monitorable", saved["monitorable"])
	enemy.process_mode = _saved_process_mode


func _finish() -> void:
	if state == State.ACTIVE or not is_instance_valid(enemy):
		return
	state = State.ACTIVE
	var visual := _visual()
	if visual != null and _player == null and config.neutral_fade:
		visual.modulate = _saved_modulate
	_unfreeze()
	finished.emit(enemy)
	queue_free()


func _on_animation_finished(animation: StringName) -> void:
	if animation == config.animation_name:
		_finish()


func _find_player() -> AnimationPlayer:
	for node in enemy.find_children("*", "AnimationPlayer", true, false):
		if (node as AnimationPlayer).has_animation(config.animation_name):
			return node as AnimationPlayer
	return null


## The enemy's drawn body, when it has one (a plain Sprite2D / AnimatedSprite2D): only used for the neutral fade.
func _visual() -> CanvasItem:
	for node in enemy.find_children("*", "Sprite2D", false, false):
		return node as CanvasItem
	for node in enemy.find_children("*", "AnimatedSprite2D", false, false):
		return node as CanvasItem
	return null
