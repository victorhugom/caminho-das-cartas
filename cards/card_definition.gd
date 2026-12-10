class_name CardDefinition
extends Resource
## THE source of truth of one new card (Sprint 03, D-113): one `.tres` per card in `res://cards/defs/`, named
## `<id>.tres`.
## The CardCatalog finds it, validates it and registers it; `to_ability_def()` builds the AbilityDef that HUD, deck,
## ritual and Player already consume (AbilityDef stays the runtime interface). Since Sprint 06 (F5) the six original
## cards (basic, fire, water, wind, earth, life) are CardDefinitions too: there is NO other table of card attributes.
## Ids are persistent identifiers used by saves.
## Create cards with `.\tools\new-card.ps1`, change them with `.\tools\edit-card.ps1` (docs/card-creation.md): both
## write this resource through ResourceSaver.

enum Rarity { COMMON, UNCOMMON, RARE, EPIC }

@export_group("Identity")
## unique and STABLE (it is the id stored in saves): lower_snake_case, 2-32 chars, same as the file name
@export var id: StringName = &""
@export var display_name := ""
## shown on the card face when the name is too long for it (<= ~10 characters); "" = `display_name`
@export var short_name := ""
@export_multiline var description := ""
@export var element: Enums.ELEMENTS = Enums.ELEMENTS.Neutral
@export var rarity: Rarity = Rarity.COMMON
## SHOT = selected by its key and fired with the attack button (needs a `delivery`); INSTANT = the key uses it at once
## (needs an `effect`, e.g. a heal)
@export var kind: AbilityDef.Kind = AbilityDef.Kind.SHOT
## position in the collection / UI lists (the six originals are 0..5; new cards come after, by id)
@export var sort_order := 100

@export_group("Numbers")
## total damage of one cast in multiples of AbilityTuning.BASE_DAMAGE (split across the projectiles of a volley)
@export_range(0.0, 20.0, 0.1) var damage_mult := 1.0
@export_range(0.0, 100.0, 0.5) var mana_cost := 0.0
@export_range(0.05, 60.0, 0.05) var cooldown := 0.5
## uses granted by ONE mana payment (Android playtest V0.1): the first use pays `mana_cost`, the next
## `charges_per_activation - 1` are free. 1 = classic behaviour (one payment per use). The REMAINING charges are
## runtime state of the card unit (RunCardState), never stored here.
@export_range(1, 20, 1) var charges_per_activation := 1
## aiming range from the card in px (0 = the default of the module); ground-point cards use both
@export_range(0.0, 1000.0, 1.0) var range_min := 0.0
@export_range(0.0, 1000.0, 1.0) var range_max := 0.0
## radius of the affected area in px (meteor, area burst, last hit of a sequence)
@export_range(0.0, 256.0, 1.0) var area_radius := 32.0
## copies/uses per the current rules: 0 = no per-card limit (units owned in the run define availability). Reserved.
@export var uses := 0

@export_group("Delivery")
## how the card reaches its targets, with THIS card's parameters (ProjectileDelivery, SequentialDelivery,
## MeteorDelivery, AreaBurstDelivery)
@export var delivery: DeliveryModule
## what an INSTANT card does (HealEffect...), with its own parameters; null for shots
@export var effect: AbilityEffect

@export_group("Art")
## card face (background + icon). null = the generic card of the element, ONLY allowed with `placeholder`
@export var card_bg: Texture2D
@export var card_icon: Texture2D
## 76x76 art of the V03 card face shown in the HUD / ritual (assets/cards/face_v03/art). null = the HUD falls back to
## the legacy `card_bg` + `card_icon` scaled into the same frame, so a new card always shows something correct.
@export var face_art: Texture2D
## folder with the cast/travel/impact sheets the delivery needs ("" = the module's default art)
@export_dir var sheet_dir := ""
## orbiting card of the V03 pack ("basico" "rajada" "pesado" "fogo" "agua" "terra" "ar"); "" = follows the element.
## `rarity` (above) picks its border and aura.
@export var orbit_key: StringName = &""

@export_group("Sound")
## references for the audio stage (nothing plays them yet)
@export var sfx_cast: AudioStream
@export var sfx_travel: AudioStream
@export var sfx_impact: AudioStream

@export_group("Availability")
## experimental cards exist only in debug builds and can never be in the permanent collection
@export var experimental := false
## temporary art / sheets (requires `experimental`)
@export var placeholder := false
## numbers are provisional until the mana economy exists (informational; the catalog lists them)
@export var provisional := true
## joins the permanent profile collection (progression). Default OFF: a card in the catalog is NOT in progression/loot
@export var in_collection := false
## is in the reserve of the playtest builds (playtest.ps1 / Globals.playtest_reserve). Default OFF
@export var playtest_reserve := false


## Builds the runtime AbilityDef (the data the rest of the game reads).
func to_ability_def() -> AbilityDef:
	var def := AbilityDef.new()
	def.id = id
	def.display_name = display_name
	def.short_name = short_name
	def.uses = uses
	def.face_art = face_art
	def.description = description
	def.element = element
	def.kind = kind
	def.effect = effect
	def.damage_mult = damage_mult
	def.mana_cost = mana_cost
	def.cooldown = cooldown
	def.charges_per_activation = maxi(charges_per_activation, 1)
	def.area_radius = area_radius
	if range_max > 0.0:
		def.target_range = range_max
	def.target_range_min = range_min
	def.sheet_dir = sheet_dir
	def.sfx_cast = sfx_cast
	def.sfx_travel = sfx_travel
	def.sfx_impact = sfx_impact
	def.experimental = experimental
	def.orbit_key = orbit_key
	def.rarity = int(rarity)
	def.placeholder = placeholder
	def.card_art = card_bg if card_bg != null else _element_art("cardbg")
	def.card_icon = card_icon if card_icon != null else _element_art("shooticon")
	if delivery != null:
		delivery.apply_to(def)
		def.module = delivery
		def.delivery = delivery.legacy_delivery()
	return def


func _element_art(suffix: String) -> Texture2D:
	var dir := (
		(
			{
				Enums.ELEMENTS.Water: "water",
				Enums.ELEMENTS.Earth: "earth",
				Enums.ELEMENTS.Fire: "fire",
				Enums.ELEMENTS.Air: "air",
			}
			. get(element, "neutral")
		)
		as String
	)
	return load("res://assets/cards/%s/%s%s.png" % [dir, dir, suffix]) as Texture2D
