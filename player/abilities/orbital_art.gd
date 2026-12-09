class_name OrbitalArt
extends RefCounted
## Art of the ORBITING card (Sprint 04, V2.2 orbital pack V03): three native 16x24 layers composed in this order: base,
## symbol, rarity border (+ an optional aura sheet behind it). Nearest filter, no scaling. A card picks its `orbit_key`
## ("basico", "rajada", "pesado", "fogo", "agua", "terra", "ar"); without one it follows its element. The rarity is
## configurable data of the card (AbilityDef.rarity): the final classification of rarities is not documented yet, so
## every card is COMMON until its definition says otherwise. Nothing here decides progression or distribution.

const DIR := "res://assets/cards/orbital_v03/"
## real card id -> orbital weapon of the pack (a CardDefinition sets its own `orbit_key`)
const KEY_OF_ID := {&"basic": &"basico", &"fire": &"fogo", &"water": &"agua", &"wind": &"ar", &"earth": &"terra"}
const KEY_OF_ELEMENT := {
	Enums.ELEMENTS.Neutral: &"basico",
	Enums.ELEMENTS.Water: &"agua",
	Enums.ELEMENTS.Earth: &"terra",
	Enums.ELEMENTS.Fire: &"fogo",
	Enums.ELEMENTS.Air: &"ar",
}
## index = AbilityDef.rarity (CardDefinition.Rarity + the pack's fifth border)
const RARITIES: Array[StringName] = [&"comum", &"incomum", &"rara", &"epica", &"lendaria"]
## aura tint per rarity (the sheets are grayscale: tinted with modulate); COMMON has no aura
const AURA_TINT: Array[Color] = [
	Color(1, 1, 1, 0),
	Color(0.55, 0.85, 1.0, 0.75),
	Color(0.8, 0.55, 1.0, 0.8),
	Color(1.0, 0.8, 0.4, 0.85),
	Color(1.0, 0.95, 0.7, 0.95),
]
const AURA_FRAME := Vector2i(40, 40)
const AURA_FRAMES := 12
const AURA_FPS := 12.0

static var _cache := {}


## The pack weapon of an ability ("" = no orbital art: the old glyph is drawn).
static func key_for(def: AbilityDef) -> StringName:
	if def.orbit_key != &"":
		return def.orbit_key
	if KEY_OF_ID.has(def.id):
		return KEY_OF_ID[def.id]
	if def.kind != AbilityDef.Kind.SHOT:
		return &""  # instant / targeted cards (healing...) keep their own art until they get a symbol
	return KEY_OF_ELEMENT.get(def.element, &"basico")


static func rarity_name(rarity: int) -> StringName:
	return RARITIES[clampi(rarity, 0, RARITIES.size() - 1)]


## [base, symbol, border] textures, or an empty array when the pack has no such weapon.
static func layers(key: StringName, rarity: int) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	var paths := [
		"%slayers/%s_base.png" % [DIR, key],
		"%slayers/%s_symbol.png" % [DIR, key],
		"%sborders/%s.png" % [DIR, rarity_name(rarity)],
	]
	for path: String in paths:
		var tex := _load(path)
		if tex == null:
			return [] as Array[Texture2D]
		out.append(tex)
	return out


## The aura strip of a rarity (null for COMMON, which has none).
static func aura(rarity: int) -> Texture2D:
	if rarity <= 0:
		return null
	return _load("%saura/%s.png" % [DIR, rarity_name(rarity)])


static func aura_tint(rarity: int) -> Color:
	return AURA_TINT[clampi(rarity, 0, AURA_TINT.size() - 1)]


static func _load(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]
