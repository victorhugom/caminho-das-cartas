class_name UpgradeCatalog
extends RefCounted
## The permanent upgrade cards (M4.4, batch 1 of the 17-card catalog). Each card is SINGLE-USE: found once, kept in
## the collection until used, consumed exactly once, its benefit recorded in the PlayerProfile (`consumed`). The levels
## and bonuses are DERIVED from what was consumed (PlayerStats), never stored as separate counters.
##
## Units: HEALTH in PV (1 heart = 3 PV), MANA in units (1 sphere = 1 unit; 3 at the start, 10 at most), SPEED as a
## fraction of the base walk speed.
## Every bonus is ADDITIVE over the base and capped by BONUS_CAP (the ceilings of the whole catalog; batch 1 only
## reaches a third of them). The card ids are permanent: they are written in save files.

enum Stat { HEALTH, MANA, SPEED }

const VITALITY := &"upg_vitality_1"
const ARCANE := &"upg_arcane_1"
const AGILITY := &"upg_agility_1"

## id -> [name, stat, amount, effect line, rules text, art background, art icon, art is a placeholder]
## Art: ORIGINAL textures only. The special-card frame marks the power cards; Vitalidade reuses `hpicon` (approved
## prototype); the other two icons are placeholders until the final illustrations (see the art briefing).
const _ROWS := {
	VITALITY:
	[
		"Vitalidade",
		Stat.HEALTH,
		3.0,
		"+3 PV máximos (1 coração)",
		"Carta de poder: segure a tecla 0,5 s. Uso único, permanente. Recupera só o coração novo.",
		"especial/specialcardbg",
		"neutral/hpicon",
		false,
	],
	ARCANE:
	[
		"Expansão Arcana",
		Stat.MANA,
		1.0,
		"+1 unidade de mana máxima",
		"Carta de poder: segure a tecla 0,5 s. Uso único, permanente. [arte provisória]",
		"especial/specialcardbg",
		"neutral/neutralshooticon",
		true,
	],
	AGILITY:
	[
		"Agilidade",
		Stat.SPEED,
		0.05,
		"+5% de velocidade de movimento (experimental)",
		"Carta de poder: segure a tecla 0,5 s. Uso único, permanente. A esquiva não muda. [arte provisória]",
		"especial/specialcardbg",
		"neutral/neutralshooticon",
		true,
	],
}
## Highest total bonus per stat once the whole catalog exists: 4 hearts, 5 orbs, 2 speed levels.
const BONUS_CAP := {Stat.HEALTH: 12.0, Stat.MANA: 7.0, Stat.SPEED: 0.10}

static var _defs := {}


static func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in _ROWS:
		out.append(id)
	return out


static func has(id: StringName) -> bool:
	return _ROWS.has(id)


static func stat_of(id: StringName) -> Stat:
	return _ROWS[id][1]


static func amount_of(id: StringName) -> float:
	return _ROWS[id][2]


static func display_name(id: StringName) -> String:
	return _ROWS[id][0]


## Tint of the world pickup / the awakening fx per card (placeholder identity until the final art).
static func tint(id: StringName) -> Color:
	match _ROWS[id][1] if has(id) else -1:
		Stat.HEALTH:
			return Color(1.0, 0.45, 0.5)
		Stat.MANA:
			return Color(0.5, 0.65, 1.0)
		Stat.SPEED:
			return Color(0.6, 1.0, 0.6)
	return Color.WHITE


static func is_placeholder_art(id: StringName) -> bool:
	return _ROWS[id][7]


## The card as the deck, the HUD and the ritual see it: a UNLOCK-kind AbilityDef (single use, no mana, no cooldown).
static func ability_def(id: StringName) -> AbilityDef:
	if not has(id):
		return null
	if _defs.has(id):
		return _defs[id]
	var row: Array = _ROWS[id]
	var def := AbilityDef.new()
	def.id = id
	def.kind = AbilityDef.Kind.UNLOCK
	def.display_name = row[0]
	def.description = row[4]
	def.mana_cost = 0.0
	def.cooldown = 0.0
	def.card_art = load("res://assets/cards/%s.png" % row[5])
	def.card_icon = load("res://assets/cards/%s.png" % row[6])
	var line := UpgradeLine.new()
	line.text = row[3]
	def.effect = line
	_defs[id] = def
	return def


## The one-line description a card tooltip shows (an AbilityEffect that only describes; the benefit itself is applied
## by UpgradeActivation through the profile, never by the card).
class UpgradeLine:
	extends AbilityEffect
	var text := ""

	func describe() -> String:
		return text
