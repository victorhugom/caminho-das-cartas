class_name UpgradeCatalog
extends RefCounted
## The permanent upgrade cards (M4.4, batch 1 of the 17-card catalog). Each card is SINGLE-USE: found once, kept in
## the collection until used, consumed exactly once, its benefit recorded in the PlayerProfile (`consumed`). The levels
## and bonuses are DERIVED from what was consumed (PlayerStats), never stored as separate counters.
##
## Units: HEALTH in PV (1 PV = 1 life sphere; the HUD groups three per triangle), MANA in units (1 sphere = 1 unit;
## 3 at the start, 10 at most), SPEED as a
## fraction of the base walk speed.
## Every bonus is ADDITIVE over the base and capped by BONUS_CAP (the ceilings of the whole catalog; batch 1 only
## reaches a third of them). The card ids are permanent: they are written in save files.

enum Stat { HEALTH, MANA, SPEED }

## RC12: every ACQUISITION of the demo is its own card id (the id is what the save records, so one pickup never blocks
## the next of the same family): 6 life cards (+1 sphere each, 6 -> 12) and 4 mana cards (+1 sphere each, 3 -> 7).
const VITALITY := &"upg_vitality_1"
const VITALITY_2 := &"upg_vitality_2"
const VITALITY_3 := &"upg_vitality_3"
const VITALITY_4 := &"upg_vitality_4"
const VITALITY_5 := &"upg_vitality_5"
const VITALITY_6 := &"upg_vitality_6"
const ARCANE := &"upg_arcane_1"
const ARCANE_2 := &"upg_arcane_2"
const ARCANE_3 := &"upg_arcane_3"
const ARCANE_4 := &"upg_arcane_4"
const AGILITY := &"upg_agility_1"
## the demo's acquisitions in the order of the route (mana ids / life ids)
const DEMO_MANA: Array[StringName] = [ARCANE, ARCANE_2, ARCANE_3, ARCANE_4]
const DEMO_LIFE: Array[StringName] = [VITALITY, VITALITY_2, VITALITY_3, VITALITY_4, VITALITY_5, VITALITY_6]

## id -> [name, stat, amount, effect line, rules text, art background, art icon, art is a placeholder]
## Art: the V03 face (76x76, FACE_DIR) of each card is shown by the HUD/ritual; the legacy background + icon stay as the
## fallback of the views that still draw a small icon (Vitalidade reuses `hpicon`; the other two icons are the old
## stand-ins, flag `art is a placeholder` = true only while a card has NO V03 face).
const _ROWS := {
	VITALITY:
	[
		"Vitalidade",
		Stat.HEALTH,
		1.0,
		"+1 esfera de vida máxima",
		"Carta de poder: aplicada ao ser coletada. Uso único, permanente. Recupera só a esfera nova.",
		"especial/specialcardbg",
		"neutral/hpicon",
		false,
	],
	VITALITY_2:
	[
		"Vitalidade",
		Stat.HEALTH,
		1.0,
		"+1 esfera de vida máxima",
		"Carta de poder: aplicada ao ser coletada. Uso único, permanente. Recupera só a esfera nova.",
		"especial/specialcardbg",
		"neutral/hpicon",
		false,
	],
	VITALITY_3:
	[
		"Vitalidade",
		Stat.HEALTH,
		1.0,
		"+1 esfera de vida máxima",
		"Carta de poder: aplicada ao ser coletada. Uso único, permanente. Recupera só a esfera nova.",
		"especial/specialcardbg",
		"neutral/hpicon",
		false,
	],
	VITALITY_4:
	[
		"Vitalidade",
		Stat.HEALTH,
		1.0,
		"+1 esfera de vida máxima",
		"Carta de poder: aplicada ao ser coletada. Uso único, permanente. Recupera só a esfera nova.",
		"especial/specialcardbg",
		"neutral/hpicon",
		false,
	],
	VITALITY_5:
	[
		"Vitalidade",
		Stat.HEALTH,
		1.0,
		"+1 esfera de vida máxima",
		"Carta de poder: aplicada ao ser coletada. Uso único, permanente. Recupera só a esfera nova.",
		"especial/specialcardbg",
		"neutral/hpicon",
		false,
	],
	VITALITY_6:
	[
		"Vitalidade",
		Stat.HEALTH,
		1.0,
		"+1 esfera de vida máxima",
		"Carta de poder: aplicada ao ser coletada. Uso único, permanente. Recupera só a esfera nova.",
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
		"Carta de poder: aplicada ao ser coletada. Uso único, permanente.",
		"especial/specialcardbg",
		"neutral/neutralshooticon",
		false,
	],
	ARCANE_2:
	[
		"Expansão Arcana II",
		Stat.MANA,
		1.0,
		"+1 unidade de mana máxima",
		"Carta de poder: aplicada ao ser coletada. Uso único, permanente.",
		"especial/specialcardbg",
		"neutral/neutralshooticon",
		false,
	],
	ARCANE_3:
	[
		"Expansão Arcana III",
		Stat.MANA,
		1.0,
		"+1 unidade de mana máxima",
		"Carta de poder: aplicada ao ser coletada. Uso único, permanente.",
		"especial/specialcardbg",
		"neutral/neutralshooticon",
		false,
	],
	ARCANE_4:
	[
		"Expansão Arcana IV",
		Stat.MANA,
		1.0,
		"+1 unidade de mana máxima",
		"Carta de poder: aplicada ao ser coletada. Uso único, permanente.",
		"especial/specialcardbg",
		"neutral/neutralshooticon",
		false,
	],
	AGILITY:
	[
		"Agilidade",
		Stat.SPEED,
		0.05,
		"+5% de velocidade de movimento (experimental)",
		"Carta de poder: segure a tecla 0,5 s. Uso único, permanente. A esquiva não muda.",
		"especial/specialcardbg",
		"neutral/neutralshooticon",
		false,
	],
}
## id -> face of the V03 pack (assets/cards/face_v03/art/<name>.png, 76x76 opaque; no rarity is decided here)
const _FACE := {
	VITALITY: "vitalidade",
	VITALITY_2: "vitalidade",
	VITALITY_3: "vitalidade",
	VITALITY_4: "vitalidade",
	VITALITY_5: "vitalidade",
	VITALITY_6: "vitalidade",
	ARCANE: "expansao_arcana",
	ARCANE_2: "expansao_arcana",
	ARCANE_3: "expansao_arcana",
	ARCANE_4: "expansao_arcana",
	AGILITY: "agilidade",
}
const FACE_DIR := "res://assets/cards/face_v03/art/"
## Highest total bonus per stat. RC12: health 6 spheres on top of the base 6 = 12 (the demo's six life cards); mana 7
## on top of the base 3 = 10 (the full-game ceiling: the demo offers only four of them, 3 -> 7); 2 speed levels.
const BONUS_CAP := {Stat.HEALTH: 6.0, Stat.MANA: 7.0, Stat.SPEED: 0.10}

static var _defs := {}


## RC11/RC12: capacity upgrades (mana and life) are applied the moment they are collected: no hand slot, no equipping,
## no hold. A card of those families that an older save still holds as FOUND (not used) keeps the hold-to-use flow. The
## other upgrade cards (Agility) stay power cards kept in the reserve until the player holds their key.
static func applies_on_collect(id: StringName) -> bool:
	return has(id) and stat_of(id) != Stat.SPEED


## Granting text of a collected capacity card ("Capacidade de mana +1" / "Vida máxima +1").
static func gain_text(id: StringName) -> String:
	return "Vida máxima +1" if has(id) and stat_of(id) == Stat.HEALTH else "Capacidade de mana +1"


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
	def.face_art = load("%s%s.png" % [FACE_DIR, _FACE[id]]) as Texture2D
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
