class_name RunState
extends RefCounted
## Everything that belongs to ONE run (a journey from the lobby to death/victory) and must survive scene changes
## (M3). Held by Globals.run; the Player only borrows these objects (same references), so a new Player instance
## in the next dungeon continues exactly where the previous one stopped. In memory only (no save to disk yet).
##
## A new run starts when the lobby loads (landing, death screen and the pause menu's restart all go through the
## lobby) and ends on death. Dungeon <-> dungeon / hub transitions never touch it.
##
## Reserved for later milestones (nothing reads or writes them yet): transformation energy (M5) and score (M6)
## will live in `extensions` ("transformation_energy", "score") and be reset by `new_run` like the rest.

enum Status { ACTIVE, ENDED }

static var _serial := 0

var id := 0
var status := Status.ACTIVE
var cards: RunCardState
var mana: ManaPool
var cooldowns: AbilityCooldowns
var health_max := -1  # -1 = not bound to a Player yet
var health_current := -1
## Effective maximum attributes of this run (base + profile upgrades), see PlayerStats. null = not derived yet.
var stats: PlayerStats
## walk-speed multiplier of the permanent Agility upgrades (the dash is never scaled)
var speed_multiplier := 1.0
var _health: Health
## true after the initial 3 cards were chosen (the journey may start)
var build_confirmed := false
## the shooting card the left button fires (&"" = the first shot card of the hand): kept between scenes
var selected_shot: StringName = &""
var starting_reserve: Array[StringName] = []
## upgrade id -> total amount acquired. Known ids: "capacity" (+cards), "max_health" (+HP)
var upgrades := {}
var extensions := {}
## Keys and other items picked up in THIS run (kept across scene changes, gone with the run). Memory only.
var items: Array[InventoryItem] = []
## World pickups already collected in THIS run (key = PickableItem.run_key). A new run starts empty, so the
## cards and keys of the dungeons are there again. One-time rewards live in the profile (claimed_spots), not here.
var collected_spots := {}
## Sprint 09C: o percurso do Mundo do Vazio (encontros, recompensas unicas, tempos); morre com a run
var world := WorldState.new()
## Sprint 10: a Ultimate (transformacao monstruosa), desbloqueada ao integrar a sombra; carrega por abates
var ultimate := UltimateState.new()


## `reserve` = cards that start in the reserve. Production: none (cards come from exploration); the playtest value
## is AbilityTuning.PLAYTEST_RESERVE.
static func new_run(
	chosen: Array[StringName] = AbilityTuning.DEFAULT_LOADOUT,
	reserve: Array[StringName] = AbilityTuning.STARTING_RESERVE,
	seed_value := 0
) -> RunState:
	var run := RunState.new()
	_serial += 1
	run.id = _serial
	run.starting_reserve = reserve.duplicate()
	run.cards = RunCardState.new_run(chosen, reserve, seed_value)
	run.mana = ManaPool.new()
	run.cooldowns = AbilityCooldowns.new()
	return run


## Closes the deck management before the journey (D-84): the deck as it stands (any number of cards, empty slots
## allowed) is the starting deck. Only once per run; false (nothing changes) afterwards.
func confirm_build() -> bool:
	if build_confirmed:
		return false
	build_confirmed = true
	return true


func is_spot_collected(key: String) -> bool:
	return collected_spots.has(key)


func collect_spot(key: String) -> void:
	collected_spots[key] = true


func is_active() -> bool:
	return status == Status.ACTIVE


## Death / victory: the run stops being the current one.
func end() -> void:
	status = Status.ENDED


## The first Player of the run sets health from its saved game; the next ones receive what the run remembers.
func bind_health(health: Health, base_max: int) -> void:
	_health = health
	if health_max < 0:
		health_max = (stats.max_health if stats != null else base_max) + int(upgrades.get("max_health", 0))
		health_current = health_max
	health.max_health = health_max
	health.current_health = clampi(health_current, 0, health_max)
	if not health.health_changed.is_connected(_on_health_changed):
		health.health_changed.connect(_on_health_changed)


func _on_health_changed(value: int) -> void:
	health_current = clampi(value, 0, maxi(health_max, 0))


## The run STARTS with the maximum attributes derived from the profile (full health and mana at the new maximum).
func init_stats(derived: PlayerStats) -> void:
	stats = derived
	mana.set_capacity(derived.max_mana)
	mana.current = mana.maximum  # the run starts with every unlocked unit full
	speed_multiplier = derived.speed_multiplier
	health_max = -1  # bind_health fills it from `stats`


## A permanent upgrade was just consumed MID-RUN: moves the maxima to the new derived values and grants ONLY the
## difference as current health (mana capacity grows empty). Idempotent (the deltas are measured against the current
## maxima, so applying the
## same stats twice grants nothing the second time).
func apply_profile_stats(derived: PlayerStats) -> void:
	stats = derived
	mana.set_capacity(derived.max_mana)  # a new unit starts EMPTY: natural regeneration fills it (Sprint 05)
	mana.changed.emit(mana.current, mana.maximum)
	speed_multiplier = derived.speed_multiplier
	if health_max < 0:
		return  # not bound yet: bind_health will read `stats`
	var heal := maxi(derived.max_health - health_max, 0)
	health_max = derived.max_health
	health_current = clampi(health_current + heal, 0, health_max)
	if is_instance_valid(_health):
		_health.set_max_health(health_max, heal)


## Permanent improvement for this run. Unknown ids are stored too (a future system reads them).
func add_upgrade(upgrade: StringName, amount: int) -> void:
	upgrades[upgrade] = int(upgrades.get(upgrade, 0)) + amount
	if upgrade == &"capacity":
		cards.capacity += amount
		cards.changed.emit()
	elif upgrade == &"max_health" and health_max >= 0:
		health_max += amount
		health_current += maxi(amount, 0)
