class_name CardReward
extends RefCounted
## What accepting a reward card does to the PERMANENT profile (M4.3). Independent of the run deck and of its 12-card
## capacity: a card can be unlocked while the deck is full (the "send to the collection" answer), and a card put in the
## deck is unlocked too. Both paths end here, so the rules (idempotent, saved at once, never duplicated) live once.


## Unlocks `card` in the collection (`spot` = the world spot that granted it) and saves at once. Repeating it, or a
## repeated card, changes nothing (ALREADY); an unknown id is INVALID and writes nothing.
static func unlock(card: StringName, spot: String) -> PlayerProfile.Result:
	var profile := Globals.current_profile()
	var result := profile.unlock_card(card, spot)
	if result != PlayerProfile.Result.INVALID:
		Globals.save_profile()
	if result == PlayerProfile.Result.DONE:
		RunTelemetry.count(&"cards_unlocked")
	if result != PlayerProfile.Result.INVALID:
		# the profile decides what is a FIRST discovery (DONE = it was not in the permanent collection yet); a reload
		# finds it in the collection, so the reveal can never replay
		CardDiscoveryOverlay.announce(card, result == PlayerProfile.Result.DONE)
	return result


## A single-use card (unlock / upgrade) was found: records it in the permanent profile, saves, and announces the first
## discovery once the save went through. Same results as `PlayerProfile.find_single_use`.
static func find_single_use(card: StringName, spot: String) -> PlayerProfile.Result:
	var profile := Globals.current_profile()
	var result := profile.find_single_use(card, spot)
	if result == PlayerProfile.Result.DONE and Globals.save_profile() == OK:
		CardDiscoveryOverlay.announce(card, true)
	return result


## The full-deck answer "send to the collection": unlocks without touching any deck. false (nothing changes) when the
## card is already in the collection (no duplicate copies) or is not a collection card.
static func send_to_collection(card: StringName, spot: String) -> bool:
	if not PickupResolver.can_send_to_collection(card, Globals.current_profile()):
		return false
	return unlock(card, spot) == PlayerProfile.Result.DONE
