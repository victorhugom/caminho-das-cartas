class_name PlayerProfile
extends RefCounted
## The PERMANENT profile (M4.1): what the player has achieved across runs. Pure logic, no file access (see
## ProfileStore). It never holds run state (keys, doors, current HP/mana, cooldowns, loaded cards) and does not
## change any gameplay attribute yet: it only records ids. Format and rules: docs/.../metaprogression.md section 3.
##
## Every operation is idempotent: repeating it returns ALREADY and changes nothing, so reloading a scene, dying or
## interrupting an animation can never duplicate or lose an achievement.

const CURRENT_VERSION := 1
## RC12: the balance rules the derived attributes follow. "m4.1" profiles (base 9 PV, Vitalidade +3) are recomputed
## under "rc12" (base 6, +1 per life card, 6 life and 4 mana cards in the demo). Only the NUMBERS change: every record
## of what the player acquired (collection, found, consumed, claimed_spots, keys) is kept untouched.
const BALANCE_VERSION := "rc12"

enum Result { DONE, ALREADY, INVALID, NOT_FOUND }

## the one card every profile owns from the start (D-105); everything else is unlocked by playing
const BASELINE_CARD := &"basic"
## cards the player can take on one journey (the permanent collection itself has no limit)
const JOURNEY_CAPACITY := 12
const HAND_SLOTS := 3

var version := CURRENT_VERSION
## random id created once; only meant for the future ranking (M7)
var profile_id := ""
var balance_version := BALANCE_VERSION
## the balance version the file was written with (!= balance_version when the file is older: a migration happened)
var loaded_balance_version := BALANCE_VERSION
## card id -> copies unlocked (the permanent collection)
var collection := {}
## single-use cards found and not yet consumed
var found: Array[String] = []
## single-use cards already consumed: unlocks/levels are DERIVED from this set (no separate counter to diverge)
var consumed: Array[String] = []
## world spots whose one-time reward was already claimed (spot id is NOT the card id)
var claimed_spots: Array[String] = []
## RC11: golden keys the player has ACQUIRED, by the stable id of the key's world spot (`item_id`: "maingoldkey1",
## "DUENGON_01_GOLD_KEY"...). Permanent across runs: dying, a new run or restarting the app does not take a key away;
## only a new campaign (a new profile) does. Using a key to satisfy a door requirement never removes it here. A key is
## recorded once per id (duplicate callbacks, re-entering an area or a new run cannot duplicate it) and one key never
## stands for another. The run's inventory (what the HUD counts) is rebuilt FROM this at the start of every run.
var keys: Array[String] = []
## cards already seen (silhouettes in the future collection screen)
var seen: Array[String] = []
var stats := {"runs": 0, "victories": 0}
## the last journey the player prepared (M4.3): card ids of the journey deck (<= JOURNEY_CAPACITY, subset of the
## collection) and of the 3-slot hand ("" = empty slot, subset of the deck). Empty = nothing prepared yet.
## cards of the collection the player already examined (hover/click in the collection panel). A collection card that is
## NOT in here is "new" and shows a discreet marker until it is examined (M4.3b). The baseline card starts examined.
var examined: Array[String] = []
var journey_deck: Array[String] = []
var journey_hand: Array[String] = []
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
	profile.ensure_baseline()
	return profile


## A profile always owns the baseline card (D-105): a new one starts with only it, a loaded one is repaired. Nothing
## else is ever granted by this (legacy data unlocks nothing).
func ensure_baseline() -> void:
	var key := String(BASELINE_CARD)
	if int(collection.get(key, 0)) < 1:
		collection[key] = 1
	_see(key)
	if not examined.has(key):
		examined.append(key)


## true for a collection card the player has not examined yet (the "new" marker)
func is_new_card(card: StringName) -> bool:
	return has_card(card) and not examined.has(String(card))


func new_cards() -> Array[StringName]:
	var out: Array[StringName] = []
	for id in collection_ids():
		if is_new_card(id):
			out.append(id)
	return out


## The player looked at the card: the marker goes away for good. ALREADY = nothing new; INVALID = not in the collection.
func mark_examined(card: StringName) -> Result:
	var key := String(card)
	if not has_card(card):
		return Result.INVALID
	if examined.has(key):
		return Result.ALREADY
	examined.append(key)
	return Result.DONE


## Unlocked card ids in the catalog order (stable for the UI).
func collection_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id in ProfileCatalog.collection_ids():
		if has_card(id):
			out.append(id)
	for id in ProfileCatalog._extra_collection:
		if has_card(id):
			out.append(id)
	return out


## Stores the journey the player prepared. INVALID (nothing changes) when a card is not in the collection, the deck
## has more than JOURNEY_CAPACITY cards or repeats one, the hand is not 3 slots or holds a card outside the deck.
func set_journey(deck: Array[String], hand: Array[String]) -> Result:
	if not journey_is_valid(deck, hand):
		return Result.INVALID
	if deck == journey_deck and hand == journey_hand:
		return Result.ALREADY
	journey_deck = deck.duplicate()
	journey_hand = hand.duplicate()
	return Result.DONE


## What the next real-collection run starts with: the saved journey, or (none / no longer valid) the collection in
## catalog order up to the capacity with its first 3 cards in hand. Always a valid pair for `journey_is_valid`.
func journey_plan() -> Dictionary:
	if not journey_deck.is_empty() and journey_is_valid(journey_deck, journey_hand):
		return {"deck": journey_deck.duplicate(), "hand": journey_hand.duplicate()}
	var deck: Array[String] = []
	for id in collection_ids():
		if deck.size() < JOURNEY_CAPACITY:
			deck.append(String(id))
	var hand: Array[String] = []
	for i in HAND_SLOTS:
		hand.append(deck[i] if i < deck.size() else "")
	return {"deck": deck, "hand": hand}


func journey_is_valid(deck: Array[String], hand: Array[String]) -> bool:
	if deck.size() > JOURNEY_CAPACITY or hand.size() != HAND_SLOTS:
		return false
	for i in deck.size():
		if not has_card(StringName(deck[i])) or deck.find(deck[i]) != i:
			return false
	for i in hand.size():
		if hand[i] != "" and (not deck.has(hand[i]) or hand.find(hand[i]) != i):
			return false
	return true


## true once the player owns anything beyond the starting card (an unlocked card, a found/consumed single-use one)
func has_progression() -> bool:
	return collection.size() > 1 or not found.is_empty() or not consumed.is_empty() or int(stats["runs"]) > 0


func has_card(card: StringName) -> bool:
	return int(collection.get(String(card), 0)) > 0


func is_found(card: StringName) -> bool:
	return found.has(String(card))


func is_consumed(card: StringName) -> bool:
	return consumed.has(String(card))


func has_key(id: String) -> bool:
	return id != "" and keys.has(id)


## Records the acquisition of a key. ALREADY = it was already acquired (nothing changes); INVALID = no id.
func acquire_key(id: String) -> Result:
	if id == "":
		return Result.INVALID
	if keys.has(id):
		return Result.ALREADY
	keys.append(id)
	return Result.DONE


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
	# A common card's world spot is RECURRING (it comes back every run, D-106): the idempotency of the unlock is the
	# collection's copy limit, never the spot. The spot is still recorded, as the place where the card was found.
	var before := int(collection.get(key, 0))
	var after := mini(before + 1, ProfileCatalog.max_copies(key))
	_claim(spot)
	if after == before:
		return Result.ALREADY
	collection[key] = after
	_see(key)
	# a prepared journey with room left takes the newcomer along; with a full one it waits in the collection
	if not journey_deck.is_empty() and journey_deck.size() < JOURNEY_CAPACITY and not journey_deck.has(key):
		journey_deck.append(key)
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
		"journey": {"deck": journey_deck.duplicate(), "hand": journey_hand.duplicate()},
		"examined": examined.duplicate(),
		"keys": keys.duplicate(),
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
	profile.loaded_balance_version = str(data.get("balance_version", "m4.1"))
	profile.balance_version = BALANCE_VERSION  # re-stamped on the next save: attributes are derived, never stored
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
	profile._load_journey(data.get("journey", {}))
	if data.has("examined"):
		for id in _strings(data["examined"]):
			if profile.has_card(StringName(id)) and not profile.examined.has(id):
				profile.examined.append(id)
	else:
		# a profile saved before the marker existed: its cards are not "new"
		for id in profile.collection_ids():
			profile.examined.append(String(id))
	# RC11: optional field. A profile saved before it existed simply has no keys (nothing is invented or lost); a malformed
	# value is ignored without failing the whole profile.
	var raw_keys: Variant = data.get("keys", [])
	if raw_keys is Array:
		profile.keys = _clean_ids(raw_keys, func(id: String) -> bool: return id != "", "key", profile.dropped)
	profile.ensure_baseline()
	return profile


## Optional field: a malformed or inconsistent journey is dropped (the player just prepares a new one).
func _load_journey(raw: Variant) -> void:
	if not raw is Dictionary:
		return
	var deck := _strings((raw as Dictionary).get("deck", []))
	var hand := _strings((raw as Dictionary).get("hand", []))
	if journey_is_valid(deck, hand):
		journey_deck = deck
		journey_hand = hand
	elif not deck.is_empty() or not hand.is_empty():
		dropped.append("journey")


static func _strings(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw is Array:
		for item: Variant in raw:
			out.append(item if item is String else "")
	return out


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
