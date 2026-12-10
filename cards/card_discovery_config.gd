class_name CardDiscoveryConfig
extends Resource
## Tuning of the "new card" reveal and of the known-card notification, all in one place for the art review. A
## designer can save a `res://cards/discovery_config.tres` (picked up automatically) or edit the defaults below.

## Total length of the reveal in seconds (about two seconds is the initial proposal).
@export_range(0.8, 5.0, 0.1) var duration := 2.0
## Pause the combat while the reveal plays (the world freezes, the reveal itself keeps animating).
@export var pause_combat := true
## Share of `duration` spent on each beat (the rest is the hold on the finished card).
@export_range(0.0, 0.5, 0.01) var intro_share := 0.10
@export_range(0.0, 0.5, 0.01) var anticipation_share := 0.22
@export_range(0.0, 0.5, 0.01) var flip_share := 0.14
@export_range(0.0, 0.5, 0.01) var outro_share := 0.10
## Size of the revealed card relative to the 88x132 face (3 = 264x396 view pixels); capped to ~half of the screen.
@export_range(1.0, 5.0, 0.25) var card_scale := 3.0
## Particles of the impact burst (skipped on reduced motion).
@export_range(0, 80, 1) var burst_particles := 28
## Known-card notification: how long it stays and how many can be stacked.
@export_range(0.5, 6.0, 0.1) var toast_seconds := 1.8
@export_range(1, 6, 1) var max_toasts := 3

const OVERRIDE_PATH := "res://cards/discovery_config.tres"


## The saved override when it exists, else the defaults.
static func load_current() -> CardDiscoveryConfig:
	if ResourceLoader.exists(OVERRIDE_PATH):
		var saved := load(OVERRIDE_PATH) as CardDiscoveryConfig
		if saved != null:
			return saved
	return CardDiscoveryConfig.new()


## Seconds of the beats [intro, anticipation, flip, impact, hold, outro]; they always add up to `duration`.
func beats() -> Array[float]:
	var intro := duration * intro_share
	var anticipation := duration * anticipation_share
	var flip := duration * flip_share
	var outro := duration * outro_share
	var impact := duration * 0.18
	var hold := maxf(duration - intro - anticipation - flip - outro - impact, 0.0)
	return [intro, anticipation, flip, impact, hold, outro]
