class_name UpgradeActivation
extends RefCounted
## Using a single-use upgrade card (M4.4). ONE transaction, in this order:
##   1 validate (known card, found, not consumed yet)      -> ALREADY_CONSUMED / NOT_FOUND / UNKNOWN, nothing changes
##   2 record in the profile (found -> consumed: `consumed` IS the achievement; levels derive from it)
##   3 save the profile (atomic: ProfileStore writes a temp file, verifies it, keeps a .bak, then replaces)
##        if the save FAILS the profile is restored to what it was: the card is NOT consumed, no benefit exists
##   4 apply the benefit to the run's current attributes (derived from the profile, never added twice)
##   5 take the card out of the run's deck (frees its slot / space)
## The profile is saved BEFORE the benefit is applied, so closing the game at any point is consistent: either the
## save happened (the next run derives the benefit from the profile; the card is consumed) or it did not (the card is
## still found and nothing was granted). Idempotent: a second call finds the card consumed and changes nothing.
## Compatible with the future Salsicha card: a new catalog entry with its own effect, same transaction.

enum Result { DONE, ALREADY_CONSUMED, NOT_FOUND, UNKNOWN, SAVE_FAILED }


## RC11: finding AND using in one step, for the upgrades that apply on collection (the mana capacity). `find` records the
## discovery (the first-discovery reveal still plays); a failed save leaves nothing found and nothing granted. Idempotent:
## a card already found/consumed is not granted again (the spot is then the alternative orb, decided by the caller).
static func collect(card: StringName, spot: String, run: RunState, profile: PlayerProfile, save: Callable) -> Result:
	if not UpgradeCatalog.has(card):
		return Result.UNKNOWN
	if profile.is_consumed(card):
		return Result.ALREADY_CONSUMED
	var found_before := profile.found.duplicate()
	var spots_before := profile.claimed_spots.duplicate()
	if not profile.is_found(card):
		CardReward.find_single_use(card, spot)
	var result := activate(card, run, profile, save)
	if result == Result.SAVE_FAILED:
		profile.found = found_before
		profile.claimed_spots = spots_before
	return result


## `save` = Callable returning an Error (Globals.save_profile in the game, a fake in tests).
static func activate(card: StringName, run: RunState, profile: PlayerProfile, save: Callable) -> Result:
	if not UpgradeCatalog.has(card):
		return Result.UNKNOWN
	if profile.is_consumed(card):
		return Result.ALREADY_CONSUMED
	if not profile.is_found(card):
		return Result.NOT_FOUND
	var found_before := profile.found.duplicate()
	var consumed_before := profile.consumed.duplicate()
	profile.consume(card)
	var error: Error = save.call()
	if error != OK:
		profile.found = found_before  # nothing was consumed, nothing was granted
		profile.consumed = consumed_before
		return Result.SAVE_FAILED
	run.apply_profile_stats(PlayerStats.derive(profile))
	var unit := run.cards.owned.find(card)
	if unit >= 0:
		run.cards.remove_unit(unit)
	return Result.DONE
