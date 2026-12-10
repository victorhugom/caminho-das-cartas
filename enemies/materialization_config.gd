class_name MaterializationConfig
extends Resource
## Tuning of the enemy materialization (Polish V0.3: ARCHITECTURE only). It ships DISABLED, so no enemy changes timing
## until the real art exists and the art direction approves it. When the artists deliver the animation, enable it here
## (or save `res://enemies/materialization_config.tres`) and, per enemy scene, add an AnimationPlayer animation named
## `animation_name`; the component then waits for that animation instead of using the neutral fade.

## Master switch. false = enemies are active the instant they spawn (the current game).
@export var enabled := false
## Seconds the creature is inert while it emerges from the corrupted ground (also the fallback fade length).
@export_range(0.1, 3.0, 0.05) var duration := 0.7
## Name of an animation on the enemy's AnimationPlayer. When present it drives the emergence and ends it.
@export var animation_name := &"materialize"
## true = while no art exists, fade the existing sprite in (no new sprite is created). false = just wait.
@export var neutral_fade := true
## Sound event requested when the emergence starts (silent until audio/events/enemy.materialize.tres exists).
@export var audio_event := &"enemy.materialize"
## Where in the emergence the second cue (the "impact"/settle) is emitted, 0..1, for audio/vfx sync.
@export_range(0.0, 1.0, 0.05) var impact_at := 0.8

const OVERRIDE_PATH := "res://enemies/materialization_config.tres"


static func load_current() -> MaterializationConfig:
	if ResourceLoader.exists(OVERRIDE_PATH):
		var saved := load(OVERRIDE_PATH) as MaterializationConfig
		if saved != null:
			return saved
	return MaterializationConfig.new()
