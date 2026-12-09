class_name AbilityTuning
extends RefCounted
## THE tuning point of M3 (balance happens in M4): every number of mana, regeneration, rewards and abilities.
## Experimental values from the M3 spec; edit them here only.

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

const _CARD_FOR := {
	&"basic": "res://cards/configs/card_config_basic_shoot.tres",
	&"fire": "res://cards/configs/card_config_fire_shoot.tres",
	&"water": "res://cards/configs/card_config_water_shoot.tres",
	&"wind": "res://cards/configs/card_config_air_shoot.tres",
	&"earth": "res://cards/configs/card_config_earth_shoot.tres",
	&"life": "res://cards/configs/card_config_health_potion.tres",
}
## id -> [card background, icon]: the ORIGINAL textures of the legacy Card (cards/card.gd), never new art.
const _ART := {
	&"basic": ["neutral/neutralcardbg", "neutral/neutralshooticon"],
	&"fire": ["fire/firecardbg", "fire/fireshooticon"],
	&"water": ["water/watercardbg", "water/watershooticon"],
	&"wind": ["air/aircardbg", "air/airshooticon"],
	&"earth": ["earth/earthcardbg", "earth/earthshooticon"],
	&"life": ["neutral/neutralcardbg", "neutral/hpicon"],
}
## id -> [name, damage_mult, mana_cost, cooldown_seconds]. Experimental (M3 final refinement, D-84); balance = M4.
## mana_cost: WHOLE units 1..10 (Sprint 05), PROVISIONAL: the old MP order is kept.
## For the INSTANT card (Vidinha) the damage column is unused: its effect is HEAL_AMOUNT.
const _TABLE := {
	&"basic": ["Ataque Básico", 1.0, 1.0, 0.45],
	&"fire": ["Fogo", 2.5, 4.0, 0.90],
	&"water": ["Água", 1.5, 2.0, 0.35],
	&"wind": ["Vento", 2.0, 5.0, 0.75],
	&"earth": ["Terra", 3.0, 3.0, 1.10],
	&"life": ["Vidinha", 0.0, 6.0, 8.0],
}
## id -> rules text of the deck tooltip
const _TEXT := {
	&"basic": "Tiro mágico gratuito e infinito. Fica sempre na mão.",
	&"fire": "Meteoro no ponto marcado: cai em 0,6 s e explode em área. Paredes protegem.",
	&"water": "Tiro de água: dano baixo, cadência rápida.",
	&"wind": "Tiro de vento: veloz, cadência lenta.",
	&"earth": "Espigões de terra em linha na direção da mira; o último explode em área.",
	&"life": "Recupera vida na hora. Não age com a vida cheia.",
}
## Flight speed of the projectiles of the player's shot cards: +15% over the legacy card speeds (experimental).
## The cadence is the cooldown column above: speed and cadence are independent. Earth keeps its own, lower base
## speed (150 against 180-300), so it stays the slowest, heaviest shot.
const PROJECTILE_SPEED_FACTOR := 1.15
## Health restored by one Vidinha (never above the maximum).
const HEAL_AMOUNT := 3
## Card ids whose projectile is NOT the default CONVENTIONAL one (D-85). Nothing pierces or explodes yet.
const _BEHAVIOR := {}
## Shot cards that do not fire a projectile (AbilityDef.Delivery). Earth = ground spikes (V22 Terra V04, D-110).
const _DELIVERY := {&"earth": AbilityDef.Delivery.GROUND_SPIKES, &"fire": AbilityDef.Delivery.METEOR}
## Earth spikes (numbers approved by Mateos 2026-12-08; review in playtest): spikes in a line along the aim, one every
## SPACING px, the next one INTERVAL s later, stopped by the first wall. Each target is hurt at most once per cast,
## by the card's damage; the last spike also bursts over AbilityDef.area_radius (the existing AREA default, 32 px).
const EARTH_SPIKE_COUNT := 5
const EARTH_SPIKE_SPACING := 32.0
const EARTH_SPIKE_INTERVAL := 0.08
## Radius of the hit area of each spike (the 32x32 art, centred on its base).
const EARTH_SPIKE_HIT_RADIUS := 14.0
## Fire meteor (V22 Fogo V04, D-112; numbers authorised by Mateos 2026-12-08, to be revisited in the global balance):
## the click confirms a ground point 48-192 px from the card; the card conjures FIRE_METEOR_CONJURE s, the meteor falls
## FIRE_METEOR_FALL s from FIRE_METEOR_FALL_HEIGHT px above, and the damage (the card's, once per enemy) happens only at the
## impact, inside FIRE_METEOR_RADIUS. Walls protect. Damage, mana, cooldown and uses are the card's own (table above).
const FIRE_METEOR_RANGE_MIN := 48.0
const FIRE_METEOR_RANGE_MAX := 192.0
const FIRE_METEOR_RADIUS := 32.0
const FIRE_METEOR_CONJURE := 0.33
const FIRE_METEOR_FALL := 0.25
const FIRE_METEOR_FALL_HEIGHT := 160.0
const FIRE_METEOR_IMPACT_SCALE := 2.0
## Cards whose key is not "select a shot" (everything else is a SHOT). Experimental, balance = M4.
const _KIND := {&"life": AbilityDef.Kind.INSTANT}
## Abilities a run can hold (the basic attack is not a card).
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

static var _cache := {}
static var _extra := {}  # id -> AbilityDef registered from outside (future cards, tests)


## Every shot card there is (the original ones + the catalog): what the debug playtest cycles through.
static func shot_ids() -> Array[StringName]:
	var ids: Array[StringName] = [BASIC, FIRE, WATER, WIND, EARTH]
	ids.append_array(CardCatalog.ids())
	return ids


static func get_def(id: StringName) -> AbilityDef:
	if _extra.has(id):
		return _extra[id]
	if not _TABLE.has(id) and CardCatalog.has(id):
		return CardCatalog.ability_def(id)  # a CardDefinition of res://cards/defs (Sprint 03)
	if not _TABLE.has(id):
		return UpgradeCatalog.ability_def(id)  # null for an unknown id
	if _cache.has(id):
		return _cache[id]
	var row: Array = _TABLE[id]
	var def := AbilityDef.new()
	def.id = id
	def.display_name = row[0]
	def.damage_mult = row[1]
	def.mana_cost = row[2]
	def.cooldown = row[3]
	def.kind = _KIND.get(id, AbilityDef.Kind.SHOT)
	def.delivery = _DELIVERY.get(id, AbilityDef.Delivery.PROJECTILE)
	def.description = _TEXT.get(id, "")
	if def.delivery == AbilityDef.Delivery.METEOR:
		def.target_range = FIRE_METEOR_RANGE_MAX
		def.target_range_min = FIRE_METEOR_RANGE_MIN
		def.area_radius = FIRE_METEOR_RADIUS
	def.behavior = _BEHAVIOR.get(id, Projectile.Behavior.CONVENTIONAL)
	def.card_art = load("res://assets/cards/%s.png" % _ART[id][0])
	def.card_icon = load("res://assets/cards/%s.png" % _ART[id][1])
	var card := load(_CARD_FOR[id]) as CardConfig
	if card.CardData is CardDataProjectile:
		var data := card.CardData as CardDataProjectile
		def.projectile_config = data.projectile_config
		def.element = data.projectile_config.element
		def.projectile_speed = data.projectile_speed * PROJECTILE_SPEED_FACTOR
		def.projectile_scale = data.projectile_scale
	elif card.CardData is CardDataHealth:
		var heal := HealEffect.new()
		heal.amount = HEAL_AMOUNT
		def.effect = heal
	_cache[id] = def
	return def


## true for the cards a run can hold (the basic card is one of them: a free, infinite, pinned deck card, D-84)
static func is_card(id: StringName) -> bool:
	return id == BASIC or CARD_IDS.has(id) or _extra.has(id) or UpgradeCatalog.has(id) or CardCatalog.has(id)


## ids that belong to the original six cards or to the upgrades: persistent, never reusable by a CardDefinition
static func is_legacy_id(id: StringName) -> bool:
	if _TABLE.has(id) or UpgradeCatalog.has(id):
		return true
	return ProfileCatalog.COLLECTION_IDS.has(id) or ProfileCatalog.SINGLE_USE_IDS.has(id)


## Playtest reserve: the original cards plus the catalog cards that ask for it (flag, default off).
static func playtest_deck() -> Array[StringName]:
	var deck := PLAYTEST_DECK.duplicate()
	for id in CardCatalog.playtest_ids():
		if not deck.has(id):
			deck.append(id)
	return deck


## The module a legacy card runs through: the Earth / Fire numbers live here (the shared modules read none).
static func legacy_module(delivery: int) -> DeliveryModule:
	match delivery:
		AbilityDef.Delivery.GROUND_SPIKES:
			var seq := SequentialDelivery.new()
			seq.count = EARTH_SPIKE_COUNT
			seq.spacing = EARTH_SPIKE_SPACING
			seq.interval = EARTH_SPIKE_INTERVAL
			seq.hit_radius = EARTH_SPIKE_HIT_RADIUS
			return seq
		AbilityDef.Delivery.METEOR:
			var meteor := MeteorDelivery.new()
			meteor.conjure = FIRE_METEOR_CONJURE
			meteor.fall = FIRE_METEOR_FALL
			meteor.height = FIRE_METEOR_FALL_HEIGHT
			meteor.impact_scale = FIRE_METEOR_IMPACT_SCALE
			return meteor
		AbilityDef.Delivery.AREA_BURST:
			return AreaBurstDelivery.new()
	return ProjectileDelivery.new()


## Adds a card from outside the table (a future card, or a test double). The player needs no change for it.
static func register(def: AbilityDef) -> void:
	_extra[def.id] = def


static func unregister(id: StringName) -> void:
	_extra.erase(id)


static func clear_cache() -> void:
	_cache.clear()
