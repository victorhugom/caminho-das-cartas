class_name PlayerProfile
extends RefCounted
## The PERMANENT profile (M4.1): what the player has achieved across runs. Pure logic, no file access (see
## ProfileStore). It never holds run state (keys, doors, current HP/mana, cooldowns, loaded cards) and does not
## change any gameplay attribute yet: it only records ids. Format and rules: docs/.../metaprogression.md section 3.
##
## Every operation is idempotent: repeating it returns ALREADY and changes nothing, so reloading a scene, dying or
## interrupting an animation can never duplicate or lose an achievement.

const CURRENT_VERSION := 1

enum Result { DONE, ALREADY, INVALID, NOT_FOUND }

var version := CURRENT_VERSION
## random id created once; only meant for the future ranking (M7)
var profile_id := ""
var balance_version := "m4.1"
## card id -> copies unlocked (the permanent collection)
var collection := {}
## single-use cards found and not yet consumed
var found: Array[String] = []
## single-use cards already consumed: unlocks/levels are DERIVED from this set (no separate counter to diverge)
var consumed: Array[String] = []
## world spots whose one-time reward was already claimed (spot id is NOT the card id)
var claimed_spots: Array[String] = []
## cards already seen (silhouettes in the future collection screen)
var seen: Array[String] = []
var stats := {"runs": 0, "victories": 0}
## ids dropped by the last `from_dict` (unknown/invalid), for the log and the tests
var dropped: Array[String] = []


static func create_new(id_seed := 0) -> PlayerProfile:
	var profile := PlayerProfile.new()
	var rng := RandomNumberGenerator.new()
	if id_seed != 0:
		rng.seed = id_seed
	else:
		rng.randomize()
	profile.profile_id = "%08x%08x" % [rng.randi(), rng.randi()]
	return profile


func has_card(card: StringName) -> bool:
	return int(collection.get(String(card), 0)) > 0


func is_found(card: StringName) -> bool:
	return found.has(String(card))


func is_consumed(card: StringName) -> bool:
	return consumed.has(String(card))


func is_spot_claimed(spot: String) -> bool:
	return spot != "" and claimed_spots.has(spot)


## Salsicha-style unlock: true once the single-use card `unlock_monster` was consumed.
func is_unlocked(card: StringName) -> bool:
	return is_consumed(card)


## Adds a card to the permanent collection. `spot` = the world spot that granted it (&"" = no spot).
## ALREADY: the spot was claimed before, or the collection already holds the maximum copies.
func unlock_card(card: StringName, spot := "") -> Result:
	var key := String(card)
	if not ProfileCatalog.is_collection_card(key):
		return Result.INVALID
	if is_spot_claimed(spot):
		return Result.ALREADY
	var before := int(collection.get(key, 0))
	var after := mini(before + 1, ProfileCatalog.max_copies(key))
	_claim(spot)
	if after == before:
		return Result.ALREADY
	collection[key] = after
	_see(key)
	return Result.DONE


## A single-use card (unlock/upgrade) was picked up: it is kept until used. Saved at pickup time by the caller.
func find_single_use(card: StringName, spot := "") -> Result:
	var key := String(card)
	if not ProfileCatalog.is_single_use(key):
		return Result.INVALID
	if is_spot_claimed(spot) or found.has(key) or consumed.has(key):
		return Result.ALREADY
	found.append(key)
	_claim(spot)
	_see(key)
	return Result.DONE


## Uses a found single-use card. NOT_FOUND = never found; ALREADY = already consumed.
func consume(card: StringName) -> Result:
	var key := String(card)
	if consumed.has(key):
		return Result.ALREADY
	if not found.has(key):
		return Result.NOT_FOUND
	found.erase(key)
	consumed.append(key)
	return Result.DONE


func mark_seen(card: StringName) -> Result:
	var key := String(card)
	if not (ProfileCatalog.is_collection_card(key) or ProfileCatalog.is_single_use(key)):
		return Result.INVALID
	if seen.has(key):
		return Result.ALREADY
	seen.append(key)
	return Result.DONE


func record_run_end(victory: bool) -> void:
	stats["runs"] = int(stats["runs"]) + 1
	if victory:
		stats["victories"] = int(stats["victories"]) + 1


func to_dict() -> Dictionary:
	return {
		"profile_version": version,
		"profile_id": profile_id,
		"balance_version": balance_version,
		"collection": collection.duplicate(),
		"found": found.duplicate(),
		"consumed": consumed.duplicate(),
		"claimed_spots": claimed_spots.duplicate(),
		"seen": seen.duplicate(),
		"stats": stats.duplicate(),
	}


## Version steps: `from_version -> Callable(data) -> data of from_version + 1`. Empty today (v1 is the first
## format); tests inject a table to prove the chain.
static func migrate(data: Dictionary, steps: Dictionary = {}, target := CURRENT_VERSION) -> Dictionary:
	var current := int(data.get("profile_version", -1))
	while current >= 0 and current < target:
		if not steps.has(current):
			return {}
		data = (steps[current] as Callable).call(data)
		current += 1
		data["profile_version"] = current
	return data


## Builds a validated profile from decoded JSON. Returns null when the structure is unusable (wrong types, no
## version). Unknown ids are dropped (listed in `dropped`); copies are clamped; consumed wins over found.
static func from_dict(data: Dictionary) -> PlayerProfile:
	if not (data.get("profile_version") is int or data.get("profile_version") is float):
		return null
	var profile := PlayerProfile.new()
	profile.version = int(data["profile_version"])
	profile.profile_id = str(data.get("profile_id", ""))
	profile.balance_version = str(data.get("balance_version", "m4.1"))
	var raw_collection: Variant = data.get("collection", {})
	if not raw_collection is Dictionary:
		return null
	for key: Variant in (raw_collection as Dictionary).keys():
		var copies: Variant = (raw_collection as Dictionary)[key]
		if not (copies is int or copies is float) or not ProfileCatalog.is_collection_card(str(key)):
			profile.dropped.append("collection:%s" % key)
			continue
		var clamped := clampi(int(copies), 0, ProfileCatalog.max_copies(str(key)))
		if clamped > 0:
			profile.collection[str(key)] = clamped
	for field: String in ["found", "consumed", "claimed_spots", "seen"]:
		if not data.get(field, []) is Array:
			return null
	profile.consumed = _clean_ids(data.get("consumed", []), ProfileCatalog.is_single_use, "consumed", profile.dropped)
	profile.found = _clean_ids(data.get("found", []), ProfileCatalog.is_single_use, "found", profile.dropped)
	for card: String in profile.consumed:
		profile.found.erase(card)
	profile.claimed_spots = _clean_ids(
		data.get("claimed_spots", []), func(id: String) -> bool: return id != "", "spot", profile.dropped
	)
	profile.seen = _clean_ids(data.get("seen", []), _is_known_card, "seen", profile.dropped)
	var raw_stats: Variant = data.get("stats", {})
	if raw_stats is Dictionary:
		for key: String in ["runs", "victories"]:
			var value: Variant = (raw_stats as Dictionary).get(key, 0)
			profile.stats[key] = maxi(int(value), 0) if (value is int or value is float) else 0
	return profile


static func _is_known_card(id: String) -> bool:
	return ProfileCatalog.is_collection_card(id) or ProfileCatalog.is_single_use(id)


static func _clean_ids(raw: Array, accept: Callable, label: String, dropped_out: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for item: Variant in raw:
		var id := str(item) if item is String else ""
		if id == "" or not accept.call(id):
			dropped_out.append("%s:%s" % [label, item])
		elif not out.has(id):
			out.append(id)
	return out


func _claim(spot: String) -> void:
	if spot != "" and not claimed_spots.has(spot):
		claimed_spots.append(spot)


func _see(key: String) -> void:
	if not seen.has(key):
		seen.append(key)
