class_name AbilityTuning
extends RefCounted
## THE tuning point of M3 (balance happens in M4): every number of mana, regeneration, rewards and abilities.
## Experimental values from the M3 spec; edit them here only.

const MAX_MANA := 100.0
const MANA_REGEN_PER_SECOND := 8.0
const MANA_PER_COMMON_KILL := 5.0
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

const _CARD_FOR := {
	&"basic": "res://cards/configs/card_config_basic_shoot.tres",
	&"fire": "res://cards/configs/card_config_fire_shoot.tres",
	&"water": "res://cards/configs/card_config_water_shoot.tres",
	&"wind": "res://cards/configs/card_config_air_shoot.tres",
}
## id -> [name, damage_mult, mana_cost, cooldown_seconds]
const _TABLE := {
	&"basic": ["Ataque Básico", 1.0, 0.0, 0.5],
	&"fire": ["Fogo", 2.5, 12.0, 0.55],
	&"water": ["Água", 1.5, 8.0, 0.40],
	&"wind": ["Vento", 2.0, 15.0, 0.85],
}
## Abilities a run can hold (the basic attack is not a card).
const CARD_IDS: Array[StringName] = [&"fire", &"water", &"wind"]
## What the first slice equips (the initial-build choice arrives with the deck, M3.3).
const DEFAULT_LOADOUT: Array[StringName] = [&"fire", &"water", &"wind"]
## Cards that start in the reserve (playtest value: one extra of each ability, so the first draw has something to show).
const STARTING_RESERVE: Array[StringName] = [&"fire", &"water", &"wind"]
## Legacy projectile CardConfig (the pickups of the dungeons) -> ability id. Unmapped legacy cards are ignored.
const LEGACY_CARD_TO_ABILITY := {
	"res://cards/configs/card_config_fire_shoot.tres": &"fire",
	"res://cards/configs/card_config_water_shoot.tres": &"water",
	"res://cards/configs/card_config_air_shoot.tres": &"wind",
}

static var _cache := {}


static func get_def(id: StringName) -> AbilityDef:
	if not _TABLE.has(id):
		return null
	if _cache.has(id):
		return _cache[id]
	var row: Array = _TABLE[id]
	var def := AbilityDef.new()
	def.id = id
	def.display_name = row[0]
	def.damage_mult = row[1]
	def.mana_cost = row[2]
	def.cooldown = row[3]
	var card := load(_CARD_FOR[id]) as CardConfig
	var data := card.CardData as CardDataProjectile
	def.projectile_config = data.projectile_config
	def.element = data.projectile_config.element
	def.projectile_speed = data.projectile_speed
	def.projectile_scale = data.projectile_scale
	_cache[id] = def
	return def


## true for the abilities a run can hold (the basic attack is not a card)
static func is_card(id: StringName) -> bool:
	return CARD_IDS.has(id)


static func clear_cache() -> void:
	_cache.clear()
