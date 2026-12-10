class_name RunTelemetry
extends RefCounted
## DEV-ONLY playtest telemetry (M4.1). Measures a run so balance decisions come from data, not from the simulator's
## assumptions. It only OBSERVES: no gameplay value is read back from it, nothing here changes a result.
##
##  * Local only: one JSON file per run in `user://telemetry/`. No network, no external service.
##  * Active only in debug builds with a window (`OS.is_debug_build()` and not headless, so the automated tests never
##    write records); a release/production export has `enabled == false` and every entry point returns immediately
##    (no file, no allocation). Tests of this class force it with `enabled = true` and their own `directory`.
##  * Units are explicit: health is in HP (1 heart = 3 HP), mana in MP, time in seconds of wall clock
##    (`Time.get_ticks_msec`, so a paused game still counts).
##  * "Combat time" = the union of windows [t, t + COMBAT_WINDOW] opened by each damage dealt or taken; everything
##    else is "non-combat time".

const COMBAT_WINDOW := 5.0
const DIR := "user://telemetry"

static var enabled := OS.is_debug_build() and DisplayServer.get_name() != "headless"
static var directory := DIR
## the last finished run's record (tests and the playtest instructions read it)
static var last_record := {}

static var _active := false
static var _run_id := 0
static var _start_msec := 0
static var _areas: Array[String] = []
static var _counts := {}
static var _faced := {}
static var _defeated := {}
static var _defeated_types := {}
static var _damage_by_source := {}
static var _cards_used := {}
static var _combat_times: Array[float] = []
static var _last_damage_source := ""
static var _context := {}
static var _journey := {}
## Sprint 12A: segmentos por regiao e o combate com o chefe (so observacao; nada aqui altera o jogo)
static var _regions: Array[Dictionary] = []
static var _boss := {}


## `context` = how the run started (Globals.run_context: start_mode, profile_state, collection_at_start); it is only
## copied into the record so reports can tell the dev deck from the real collection and a new profile from one with
## progression.
static func begin(run: RunState, context := {}) -> void:
	if not enabled:
		return
	_active = true
	_run_id = run.id
	_start_msec = Time.get_ticks_msec()
	_areas = []
	_counts = {}
	_faced = {}
	_defeated = {}
	_defeated_types = {}
	_damage_by_source = {}
	_cards_used = {}
	_combat_times = []
	_last_damage_source = ""
	_context = context.duplicate()
	_journey = {}
	_regions = []
	_boss = {}


static func set_context(context: Dictionary) -> void:
	if _active:
		_context = context.duplicate()


## The deck and hand the player took on the journey (called when the preparation screen is confirmed).
static func journey(deck: Array[StringName], hand: Array[StringName]) -> void:
	if _active:
		_journey = {"deck": deck.duplicate(), "hand": hand.duplicate()}


static func area(scene_path: String) -> void:
	if _active and (_areas.is_empty() or _areas[-1] != scene_path):
		_areas.append(scene_path)


## Entrou na regiao `id` (Mundo do Vazio): fecha o segmento anterior e abre outro com o estado dos contadores e da mana.
static func region(id: String, mana_pool: ManaPool = null) -> void:
	if not _active:
		return
	_close_region()
	_regions.append(
		{
			"id": id,
			"t0": _elapsed(),
			"base": _counters(),
			"mana_in": snappedf(mana_pool.current, 0.01) if mana_pool != null else -1.0,
			"mana_cap": snappedf(mana_pool.maximum, 0.01) if mana_pool != null else -1.0,
		}
	)


static func _counters() -> Dictionary:
	var kills := 0
	for t: String in _defeated_types:
		kills += int(_defeated_types[t])
	return {
		"damage": float(_counts.get(&"damage_taken_hp", 0.0)),
		"shots": float(_counts.get(&"shots", 0.0)),
		"mana": float(_counts.get(&"mana_spent", 0.0)),
		"shuffles": float(_counts.get(&"shuffles", 0.0)),
		"rewards": float(_counts.get(&"rewards", 0.0)),
		"kills": kills,
	}


static func _close_region() -> void:
	if _regions.is_empty() or _regions[-1].has("seconds"):
		return
	var seg: Dictionary = _regions[-1]
	var now := _counters()
	var base: Dictionary = seg["base"]
	seg["seconds"] = snappedf(_elapsed() - float(seg["t0"]), 0.01)
	for key: String in now:
		seg[key] = snappedf(float(now[key]) - float(base[key]), 0.01)
	seg.erase("base")
	seg.erase("t0")


## O combate com o chefe comecou / terminou (`outcome` = defeated | player_died | left).
static func boss_started() -> void:
	if _active and not _boss.has("t0"):
		_boss = {"t0": _elapsed(), "damage0": float(_counts.get(&"damage_taken_hp", 0.0))}


static func boss_ended(outcome: String) -> void:
	if not _active or not _boss.has("t0") or _boss.has("seconds"):
		return
	_boss["seconds"] = snappedf(_elapsed() - float(_boss["t0"]), 0.01)
	_boss["damage_taken_hp"] = snappedf(float(_counts.get(&"damage_taken_hp", 0.0)) - float(_boss["damage0"]), 0.01)
	_boss["outcome"] = outcome
	_boss.erase("t0")
	_boss.erase("damage0")


static func count(key: StringName, amount := 1.0) -> void:
	if _active:
		_counts[key] = float(_counts.get(key, 0.0)) + amount


## A shot left the player (`card` = ability id, `mana` = MP paid).
static func shot(card: StringName, mana: float) -> void:
	if not _active:
		return
	count(&"shots")
	_use(card, mana)


## An instant/targeted ability was used.
static func ability(card: StringName, mana: float) -> void:
	if _active:
		_use(card, mana)


static func _use(card: StringName, mana: float) -> void:
	_cards_used[card] = int(_cards_used.get(card, 0)) + 1
	count(&"mana_spent", mana)


## A player projectile damaged `target` (a hit). Marks the combat window and the enemy as faced.
static func hit(target: Node) -> void:
	if not _active:
		return
	count(&"hits")
	_touch_combat()
	if target != null:
		_faced[target.get_instance_id()] = true


static func enemy_defeated(enemy: Node) -> void:
	if not _active or enemy == null:
		return
	if not _defeated.has(enemy.get_instance_id()):
		var kind: String = String(enemy.name)
		if enemy.scene_file_path != "":
			kind = enemy.scene_file_path.get_file().get_basename()
		_defeated_types[kind] = int(_defeated_types.get(kind, 0)) + 1
	_defeated[enemy.get_instance_id()] = true
	_faced[enemy.get_instance_id()] = true


## Damage the PLAYER took, in HP, and who caused it.
static func damage_taken(hp: float, source: String) -> void:
	if not _active:
		return
	_damage_by_source[source] = float(_damage_by_source.get(source, 0.0)) + hp
	count(&"damage_taken_hp", hp)
	_last_damage_source = source
	_touch_combat()


## `healed_hp` health points restored by a card (HP, not hearts).
static func healed(healed_hp: float) -> void:
	if _active:
		count(&"heals")
		count(&"healed_hp", healed_hp)


static func shuffled() -> void:
	count(&"shuffles")


static func _touch_combat() -> void:
	_combat_times.append(_elapsed())


static func _elapsed() -> float:
	return (Time.get_ticks_msec() - _start_msec) / 1000.0


static func _combat_seconds(total: float) -> float:
	var covered := 0.0
	var window_end := -1.0
	for t in _combat_times:  # appended in time order
		var start := maxf(t, window_end)
		var finish := minf(t + COMBAT_WINDOW, total)
		if finish > start:
			covered += finish - start
		window_end = maxf(window_end, finish)
	return covered


## Ends the run, merges the mana counters of its pool and writes the record. Returns it ({} when inactive).
static func finish(cause: String, mana_pool: ManaPool = null) -> Dictionary:
	if not _active:
		return {}
	var total := _elapsed()
	var combat := _combat_seconds(total)
	_close_region()
	if _boss.has("t0"):
		boss_ended("player_died" if cause == "death" else "left")
	var record := {
		"run_id": _run_id,
		"balance": "s05 (mana in units: 3 start, 10 max, 0.5/s, no kill reward; provisional integer costs)",
		"units": {"health": "HP (1 heart = 3 HP)", "mana": "units (MP fields, since s05)", "time": "seconds (wall)"},
		"cause": cause,
		"death_cause": _last_damage_source if cause == "death" else "",
		"duration_s": snappedf(total, 0.01),
		"combat_s": snappedf(combat, 0.01),
		"non_combat_s": snappedf(total - combat, 0.01),
		"area_order": _areas.duplicate(),
		"keys": int(_counts.get(&"keys", 0.0)),
		"enemies_faced": _faced.size(),
		"enemies_defeated": _defeated.size(),
		"defeated_by_type": _defeated_types.duplicate(),
		"upgrades": int(_counts.get(&"upgrades", 0.0)),
		"orbs": int(_counts.get(&"orbs", 0.0)),
		"mana_denied": int(_counts.get(&"mana_denied", 0.0)),
		"damage_taken_hp": snappedf(float(_counts.get(&"damage_taken_hp", 0.0)), 0.01),
		"damage_by_source_hp": _damage_by_source.duplicate(),
		"shots": int(_counts.get(&"shots", 0.0)),
		"hits": int(_counts.get(&"hits", 0.0)),
		"cards_used": _cards_used.duplicate(),
		"mana_spent_mp": snappedf(float(_counts.get(&"mana_spent", 0.0)), 0.01),
		"heals": int(_counts.get(&"heals", 0.0)),
		"healed_hp": snappedf(float(_counts.get(&"healed_hp", 0.0)), 0.01),
		"shuffles": int(_counts.get(&"shuffles", 0.0)),
		"start_mode": _context.get("start_mode", "unknown"),
		"profile_state": _context.get("profile_state", "unknown"),
		"collection_at_start": int(_context.get("collection_at_start", 0)),
		"journey": _journey.duplicate(),
		"cards_unlocked": int(_counts.get(&"cards_unlocked", 0.0)),
		"deaths": 1 if cause == "death" else 0,
		"rewards": int(_counts.get(&"rewards", 0.0)),
		"ultimates": int(_counts.get(&"ultimates", 0.0)),
		"regions": _regions.duplicate(true),
		"boss": _boss.duplicate(),
		# o jogo nao limita os usos das cartas (CardDefinition.uses esta reservado): nada a esgotar
		"uses_remaining": "unlimited",
	}
	if mana_pool != null:
		record["mana_max_mp"] = snappedf(mana_pool.maximum, 0.01)
		record["mana_from_orbs_mp"] = snappedf(mana_pool.recovered_orbs, 0.01)
		record["mana_seconds_starved_s"] = snappedf(mana_pool.seconds_starved, 0.01)
		record["mana_seconds_full_s"] = snappedf(mana_pool.seconds_full, 0.01)
		record["mana_recovered_natural_mp"] = snappedf(mana_pool.recovered_natural, 0.01)
		record["mana_from_kills_mp"] = snappedf(mana_pool.recovered_kills, 0.01)
		record["mana_wasted_at_full_mp"] = snappedf(mana_pool.wasted_at_full, 0.01)
	_active = false
	last_record = record
	_write(record)
	return record


static func _write(record: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(directory):
		DirAccess.make_dir_recursive_absolute(directory)
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var file := FileAccess.open("%s/run_%d_%s.json" % [directory, _run_id, stamp], FileAccess.WRITE)
	if file == null:
		return  # telemetry must never break the game
	file.store_string(JSON.stringify(record, "\t"))
	file.close()
