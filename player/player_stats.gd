class_name PlayerStats
extends RefCounted
## The player's effective maximum attributes, DERIVED from the base values (PlayerBaseStats) plus the permanent
## upgrades recorded in the PlayerProfile (M4.4). A pure function of the profile: deriving twice gives the same
## numbers, so nothing can accumulate by loading scenes, profiles or starting runs. The current (temporary) values
## of a run - health, mana - live in the RunState, never here.
##
## Units: max_health in PV (1 heart = 3 PV); max_mana in MP; speed_multiplier scales the BASE walk speed (the dash is
## never scaled).

var max_health := PlayerBaseStats.MAX_HEALTH
var max_mana := PlayerBaseStats.max_mana()
var speed_multiplier := 1.0


static func base() -> PlayerStats:
	var stats := PlayerStats.new()
	stats.max_health = PlayerBaseStats.max_health()
	stats.max_mana = PlayerBaseStats.max_mana()
	return stats


## Base + the bonus of every consumed upgrade (each counted once, each stat capped). The base values are parameters
## so a future economy (30 MP base) is a change of PlayerBaseStats, not of the upgrades: a profile with Expansão
## Arcana then has 40 MP, not the 110 of today's base.
static func derive(
	profile: PlayerProfile, base_health := PlayerBaseStats.max_health(), base_mana := PlayerBaseStats.max_mana()
) -> PlayerStats:
	var bonus := {UpgradeCatalog.Stat.HEALTH: 0.0, UpgradeCatalog.Stat.MANA: 0.0, UpgradeCatalog.Stat.SPEED: 0.0}
	var counted := {}
	for key in profile.consumed:
		var id := StringName(key)
		if counted.has(id) or not UpgradeCatalog.has(id):
			continue
		counted[id] = true
		bonus[UpgradeCatalog.stat_of(id)] += UpgradeCatalog.amount_of(id)
	var stats := PlayerStats.new()
	stats.max_health = (
		base_health + int(minf(bonus[UpgradeCatalog.Stat.HEALTH], UpgradeCatalog.BONUS_CAP[UpgradeCatalog.Stat.HEALTH]))
	)
	stats.max_mana = (
		base_mana + minf(bonus[UpgradeCatalog.Stat.MANA], UpgradeCatalog.BONUS_CAP[UpgradeCatalog.Stat.MANA])
	)
	stats.speed_multiplier = (
		1.0 + minf(bonus[UpgradeCatalog.Stat.SPEED], UpgradeCatalog.BONUS_CAP[UpgradeCatalog.Stat.SPEED])
	)
	return stats
