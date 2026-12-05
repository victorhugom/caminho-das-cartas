class_name AbilityDef
extends RefCounted
## Static data of one ability (M3.1): what a card IS. Run state (cooldown, ownership) lives elsewhere
## (AbilityCooldowns, RunCardState) so swapping a card never touches the numbers here.

var id: StringName
var display_name := ""
var element: Enums.ELEMENTS = Enums.ELEMENTS.Neutral
## Total damage of one cast, in multiples of AbilityTuning.BASE_DAMAGE (split across the projectiles of the cast).
var damage_mult := 1.0
var mana_cost := 0.0
## Seconds before THIS ability can be used again.
var cooldown := 0.5
## Visual / flight data (reused from the legacy projectile cards: same sprites and feel).
var projectile_config: ProjectileConfig
var projectile_speed := 36.0 * 5.0
var projectile_scale := 1
var projectiles := 1
var shoot_interval := 0.1


## Damage each projectile carries: the cast total split evenly.
func damage_per_projectile() -> float:
	return damage_mult * AbilityTuning.BASE_DAMAGE / float(maxi(projectiles, 1))
