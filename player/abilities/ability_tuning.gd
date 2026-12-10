class_name AbilityTuning
extends RefCounted
## Global tuning of the run: mana economy, rewards, loadouts and timings (balance happens later).
## The attributes of the CARDS (damage, cost, cooldown, range, art, module parameters) are NOT here: since Sprint 06 each
## card is a CardDefinition in res://cards/defs/ (see CardCatalog); `get_def` returns its runtime AbilityDef.

## Mana in UNITS (Sprint 05, D-115; the old scale was 30 MP, 1 MP/s, 20 per kill). A card costs a whole number of units.
## Provisional values for the playtest; the definitive balance comes later.
const MANA_START_CAPACITY := 3.0
## legacy name of the capacity every run starts with
const MAX_MANA := MANA_START_CAPACITY
const MANA_MAX_CAPACITY := 10.0
## 1 unit every 2 seconds
const MANA_REGEN_PER_SECOND := 0.5
## cost range a card may have
const MANA_COST_MIN := 1
const MANA_COST_MAX := 10
## kills no longer feed mana (no mandatory mana farming); the numbers stay configurable
const MANA_PER_COMMON_KILL := 0.0
## The boss pays no mana at first (balance decision still open); there is no elite category.
const MANA_PER_BOSS_KILL := 0.0
## Ultimate (Sprint 10, provisorio p/ Sprint 12): abates para carregar e duracao da forma.
const ULTIMATE_KILLS_TO_CHARGE := 12.0
const ULTIMATE_DURATION := 14.0
## Mana orb (alternative reward of a spot whose permanent upgrade is already taken): MP restored, never the maximum.
const MANA_ORB_AMOUNT := 3.0
## Damage of one basic shot (1x). Abilities are multiples of it.
const BASE_DAMAGE := 1.0
const EQUIPPED_SLOTS := 3
## World time scale while the draw ritual is open (D-52, experimental). 1.0 = no slow motion.
const RITUAL_SLOW_MOTION := 0.2
## Ritual timings in seconds (UI real time, NOT scaled by the slow motion): shuffle / deal / reveal.
const RITUAL_SHUFFLE := 0.30
const RITUAL_DEAL := 0.35
const RITUAL_REVEAL := 0.15
const INVENTORY_CAPACITY := 12

const BASIC := &"basic"
const FIRE := &"fire"
const WATER := &"water"
const WIND := &"wind"
const EARTH := &"earth"
const LIFE := &"life"

## Abilities a run can hold (loot / progression; the basic attack is not a card). Catalog cards are NOT here.
const CARD_IDS: Array[StringName] = [&"fire", &"water", &"wind", &"earth", &"life"]
## What the first slice equips (the initial-build choice arrives with the deck, M3.3).
const DEFAULT_LOADOUT: Array[StringName] = [&"fire", &"water", &"wind"]
## First journey of a PRODUCTION run: only the free basic card, equipped; the other two slots start empty.
const PRODUCTION_LOADOUT: Array[StringName] = [&"basic", &"", &""]
## Playtest builds: the basic card plus Fire and Water equipped, and the existing cards waiting in the reserve.
const PLAYTEST_LOADOUT: Array[StringName] = [&"basic", &"fire", &"water"]
## The playtest reserve keeps every existing card available (real, separate card units, never duplicated by the UI).
const PLAYTEST_DECK: Array[StringName] = [&"wind", &"earth", &"life", &"fire", &"water"]
## Cards that start in the reserve of a PRODUCTION run: none (cards come from exploration).
const STARTING_RESERVE: Array[StringName] = []
## Playtest builds only (Globals.playtest_reserve): one extra of each ability, so the draw has something to show.
const PLAYTEST_RESERVE: Array[StringName] = [&"fire", &"water", &"wind"]
## Legacy projectile CardConfig (the pickups of the dungeons) -> ability id. Unmapped legacy cards are ignored.
const LEGACY_CARD_TO_ABILITY := {
	"res://cards/configs/card_config_fire_shoot.tres": &"fire",
	"res://cards/configs/card_config_water_shoot.tres": &"water",
	"res://cards/configs/card_config_air_shoot.tres": &"wind",
	"res://cards/configs/card_config_earth_shoot.tres": &"earth",
	"res://cards/configs/card_config_health_potion.tres": &"life",
}

static var _extra := {}  # id -> AbilityDef registered from outside (tests)


## The runtime AbilityDef of a card: a test double, a CardDefinition of the catalog (the six originals included) or an
## upgrade card. null for an unknown id.
static func get_def(id: StringName) -> AbilityDef:
	if _extra.has(id):
		return _extra[id]
	if CardCatalog.has(id):
		return CardCatalog.ability_def(id)
	return UpgradeCatalog.ability_def(id)


## true for the cards a run can hold (the basic card is one of them: a free, infinite, pinned deck card, D-84)
static func is_card(id: StringName) -> bool:
	return _extra.has(id) or UpgradeCatalog.has(id) or CardCatalog.has(id)


## ids reserved by the progression (upgrade cards and single-use unlocks): a CardDefinition can never take them. The ids
## of the cards themselves are protected by the catalog (a second card with the same id is refused).
static func is_legacy_id(id: StringName) -> bool:
	return UpgradeCatalog.has(id) or ProfileCatalog.SINGLE_USE_IDS.has(id)


## Playtest reserve: the original cards plus the catalog cards that ask for it (flag, default off).
static func playtest_deck() -> Array[StringName]:
	var deck := PLAYTEST_DECK.duplicate()
	for id in CardCatalog.playtest_ids():
		if not deck.has(id):
			deck.append(id)
	return deck


## The default module of a legacy `AbilityDef.delivery` (test doubles that set only the enum). Real cards carry their
## own module instance, with their own parameters, in their CardDefinition.
static func legacy_module(delivery: int) -> DeliveryModule:
	match delivery:
		AbilityDef.Delivery.GROUND_SPIKES:
			return SequentialDelivery.new()
		AbilityDef.Delivery.METEOR:
			return MeteorDelivery.new()
		AbilityDef.Delivery.AREA_BURST:
			return AreaBurstDelivery.new()
	return ProjectileDelivery.new()


## Adds a card from outside the catalog (a test double). The player needs no change for it.
static func register(def: AbilityDef) -> void:
	_extra[def.id] = def


static func unregister(id: StringName) -> void:
	_extra.erase(id)
