class_name PlayerBaseStats
extends RefCounted
## The BASE attributes of a new player, before any permanent improvement (M4.4). This is the single source of truth
## that replaced the legacy `SavedGame.max_health` (which always held the same 9; RC12 rebalanced it to 6).
##
## Units: health in PV (1 heart = 3 PV, so 9 PV = 3 hearts); mana in MP; walk speed in px/s.
## The base walk speed is the one of the Player scene (`speed` / `walk_speed`, 160 px/s): the scene stays the owner of
## that number, `PlayerStats` only scales it. Permanent improvements live in the PlayerProfile and are DERIVED on
## top of these values (see PlayerStats), never accumulated into them.

## RC12: a new profile starts with 6 spheres (it was 9); each life card adds one, up to 12.
const MAX_HEALTH := 6

## Scenario/test hook: a base max health other than MAX_HEALTH (the visual scenarios' "user_data.max_health" key).
## -1 = off. Never set by the game itself.
static var max_health_override := -1


static func max_health() -> int:
	return max_health_override if max_health_override > 0 else MAX_HEALTH


static func max_mana() -> float:
	return AbilityTuning.MAX_MANA
