class_name PickupResolver
extends RefCounted
## Decides what happens when the player interacts with a world pickup (M4.1). No pickup is ever lost silently:
## every case has a named outcome, a message and a defined consequence.
##
##   GRANTED          valid; taken now (card goes to the deck/reserve, key to the run's items)
##   ALREADY_UNLOCKED a one-time reward the permanent profile already has: the spot gives nothing and is hidden
##   DECK_FULL        valid but the 12-card deck is full: the player replaces a card or refuses; refusing leaves the
##                    pickup in the world (nothing is lost or consumed)
##   NOT_IMPLEMENTED  a known card whose ability does not exist yet (Tiro Duplo): stays in the world, says so
##   RESERVED         belongs to a later milestone (Salsicha, M5): recorded in the profile as FOUND, not used
##   UPGRADE_FOUND    a single-use upgrade card (M4.4): recorded as FOUND in the profile and kept in the deck until used
##   NO_ROOM          an upgrade card with the 12-card deck full: it stays in the world (nothing is lost)
##   MANA_ORB         the spot of an upgrade the profile already has (found, consumed or its spot claimed) pays a mana
##                    orb instead: +10 MP once per run, no maximum change (M4.5)
##   MANA_ORB_FULL    the same orb with full mana: nothing is taken or consumed, it waits in the world
##   CONFIG_ERROR     broken data (no card resource, unmapped path, unknown item type): stays, warns in the log

enum Outcome {
	GRANTED,
	ALREADY_UNLOCKED,
	DECK_FULL,
	NOT_IMPLEMENTED,
	RESERVED,
	CONFIG_ERROR,
	UPGRADE_FOUND,
	NO_ROOM,
	MANA_ORB,
	MANA_ORB_FULL,
}

## legacy CardConfig path -> single-use card id of the profile (the behaviour is M5)
const RESERVED_UNLOCKS := {"res://cards/configs/card_config_transform_sausage.tres": &"unlock_monster"}
## known legacy cards without a M3 ability yet
const NOT_IMPLEMENTED_CARDS: Array[String] = ["res://cards/configs/card_config_basic_shoot_double.tres"]


static func classify(item: InventoryItem, spot: String, run: RunState, profile: PlayerProfile) -> Outcome:
	if item == null:
		return Outcome.CONFIG_ERROR
	match item.item_type:
		Enums.ITEM_TYPE.Key_Gold:
			# RC11: a key already acquired (permanent in the profile) gives nothing again: it is only hidden
			return Outcome.ALREADY_UNLOCKED if profile != null and profile.has_key(spot) else Outcome.GRANTED
		Enums.ITEM_TYPE.Card:
			if item.single_use_id != &"":
				return _classify_upgrade(item, spot, run, profile)
			return _classify_card(item, spot, run, profile)
	return Outcome.CONFIG_ERROR


static func _classify_upgrade(item: InventoryItem, spot: String, run: RunState, profile: PlayerProfile) -> Outcome:
	var card := item.single_use_id
	if not UpgradeCatalog.has(card):
		return Outcome.CONFIG_ERROR
	if is_orb_spot(item, spot, profile):
		return Outcome.MANA_ORB_FULL if run.mana.current >= run.mana.maximum - 1e-6 else Outcome.MANA_ORB
	if UpgradeCatalog.applies_on_collect(card):
		# RC12: applied on collection: it never needs a deck slot, so a full deck cannot refuse it
		return Outcome.UPGRADE_FOUND
	return Outcome.NO_ROOM if run.cards.is_full() else Outcome.UPGRADE_FOUND


static func _classify_card(item: InventoryItem, spot: String, run: RunState, profile: PlayerProfile) -> Outcome:
	if not item.resouce is CardConfig or item.resouce.resource_path == "":
		return Outcome.CONFIG_ERROR
	var path := item.resouce.resource_path
	if RESERVED_UNLOCKS.has(path):
		var card: StringName = RESERVED_UNLOCKS[path]
		if profile.is_spot_claimed(spot) or profile.is_found(card) or profile.is_consumed(card):
			return Outcome.ALREADY_UNLOCKED
		return Outcome.RESERVED
	if AbilityTuning.LEGACY_CARD_TO_ABILITY.has(path):
		# a common card is a RECURRING reward (D-106): it is there in every run, also when already in the collection
		# (then it only joins the deck; the permanent unlock never duplicates)
		return Outcome.DECK_FULL if run.cards.is_full() else Outcome.GRANTED
	if NOT_IMPLEMENTED_CARDS.has(path):
		return Outcome.NOT_IMPLEMENTED
	return Outcome.CONFIG_ERROR


## true when an upgrade pickup no longer gives the card (the profile has it, or this spot was already claimed): the spot
## shows the alternative reward, a mana orb.
static func is_orb_spot(item: InventoryItem, spot: String, profile: PlayerProfile) -> bool:
	var card := item.single_use_id
	return card != &"" and (profile.is_spot_claimed(spot) or profile.is_found(card) or profile.is_consumed(card))


static func is_reserved_unlock(item: InventoryItem) -> bool:
	return item != null and item.resouce != null and RESERVED_UNLOCKS.has(item.resouce.resource_path)


## true for the pickups whose world spot is a ONE-TIME permanent reward (single-use cards: unlocks, later upgrades).
## Common collection cards are recurring: their spot is run-scoped like a key.
static func is_one_time_spot(item: InventoryItem) -> bool:
	return is_reserved_unlock(item) or (item != null and item.single_use_id != &"")


## Card id behind a legacy CardConfig resource ("" = none).
static func ability_id_of_config(config: Resource) -> StringName:
	if config == null:
		return &""
	return AbilityTuning.LEGACY_CARD_TO_ABILITY.get(config.resource_path, &"")


static func ability_id(item: InventoryItem) -> StringName:
	if item == null or item.resouce == null:
		return &""
	return AbilityTuning.LEGACY_CARD_TO_ABILITY.get(item.resouce.resource_path, &"")


## true when the "send to the collection" option makes sense: the card is NOT in the permanent collection yet
## (a repeated card has nothing to add: max 1 copy, no duplicate)
static func can_send_to_collection(card: StringName, profile: PlayerProfile) -> bool:
	if card == &"" or profile == null:
		return false
	return ProfileCatalog.is_collection_card(String(card)) and not profile.has_card(card)


static func reserved_card(item: InventoryItem) -> StringName:
	return RESERVED_UNLOCKS.get(item.resouce.resource_path, &"")


static func message(outcome: Outcome, item: InventoryItem) -> String:
	var shown := item.display_name if item != null else "?"
	match outcome:
		Outcome.GRANTED:
			return "%s guardada" % shown
		Outcome.ALREADY_UNLOCKED:
			if item != null and item.item_type == Enums.ITEM_TYPE.Key_Gold:
				return "%s já adquirida" % shown
			return "%s já foi desbloqueada" % shown
		Outcome.DECK_FULL:
			return "Baralho cheio: escolha o que fazer com a carta"  # not collected yet: no name
		Outcome.NOT_IMPLEMENTED:
			return "Carta ainda indisponível (em breve)"
		Outcome.RESERVED:
			return "%s guardada para a transformação (em breve)" % shown
		Outcome.UPGRADE_FOUND:
			return "%s encontrada: equipe e segure a tecla para usar" % shown
		Outcome.NO_ROOM:
			return "Baralho cheio: libere espaço para pegar a carta"
		Outcome.MANA_ORB:
			return "+%d de mana" % roundi(AbilityTuning.MANA_ORB_AMOUNT)
		Outcome.MANA_ORB_FULL:
			return "Mana cheia: guarde o orbe para depois"
	return "%s: item mal configurado" % shown
