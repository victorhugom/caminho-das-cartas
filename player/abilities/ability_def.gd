class_name AbilityDef
extends RefCounted
## Static data of one ability (M3.1): what a card IS. Run state (cooldown, ownership) lives elsewhere
## (AbilityCooldowns, RunCardState) so swapping a card never touches the numbers here.

## How the key of a card behaves (the classification of the M3 revision, D-80):
##  SHOT     - the key SELECTS it; the left button fires it (mana per shot, own cooldown as cadence).
##  INSTANT  - the key executes it at once (no aiming): mana, cooldown and `effect.can_use` are checked.
##  TARGETED - the key opens a preparation mode with a preview; left click confirms, Esc / the key / right click cancel.
##  UNLOCK   - one-time unlock (D-89). RESERVED for M5, nothing is implemented yet: the first card is the original
##             Sausage (transformation): receive it, use it ONCE, an awakening animation plays, the card is consumed
##             after a successful unlock, the transformation ultimate becomes available and the HUD shows its energy
##             bar (refilled by defeating enemies). The Player ignores this kind today (no card of it exists).
enum Kind { SHOT, INSTANT, TARGETED, UNLOCK }
## How a SHOT reaches its targets (V22, D-110):
##  PROJECTILE    - a flying projectile from the card (every shot card so far).
##  GROUND_SPIKES - Earth V04: spikes emerge one after another in a line along the aim (EarthSpikes), no projectile.
##  METEOR        - Fire V04 (D-112): the click confirms a ground point; a meteor falls on it after a delay.
##  AREA_BURST    - Sprint 03: an area hit on a ground point with no falling object (AreaBurstDelivery).
## The behaviour itself lives in a DeliveryModule (`module`); this enum is the legacy classification kept for probes.
enum Delivery { PROJECTILE, GROUND_SPIKES, METEOR, AREA_BURST }

var id: StringName
var kind := Kind.SHOT
var delivery := Delivery.PROJECTILE
## The delivery module with this card's own parameters (null = the default one for `delivery`, see get_module)
var module: DeliveryModule
## folder with the card's sprite sheets ("" = the module's default); art conventions in docs/card-creation.md
var sheet_dir := ""
## experimental / placeholder cards (Sprint 03): never in the normal progression; placeholder = temporary art
var experimental := false
var placeholder := false
## orbiting card art (OrbitalArt): the pack weapon ("" = by id / element) and the rarity border/aura (0 = common)
var orbit_key: StringName = &""
var rarity := 0
## sound references (stored for the audio stage; nothing plays them yet)
var sfx_cast: AudioStream
var sfx_travel: AudioStream
var sfx_impact: AudioStream
var display_name := ""
## short label for the card face (""= display_name); see label()
var short_name := ""
## per-card use limit shown on the card (0 = unlimited; reserved, see CardDefinition.uses)
var uses := 0
## 76x76 art of the V03 card face (null = the HUD scales card_art + card_icon into the frame)
var face_art: Texture2D
var element: Enums.ELEMENTS = Enums.ELEMENTS.Neutral
## Total damage of one cast, in multiples of AbilityTuning.BASE_DAMAGE (split across the projectiles of the cast).
var damage_mult := 1.0
var mana_cost := 0.0
## Seconds before THIS ability can be used again.
var cooldown := 0.5
## uses granted by one mana payment (1 = one payment per use); the remaining charges live in RunCardState
var charges_per_activation := 1
## Visual / flight data (reused from the legacy projectile cards: same sprites and feel).
var projectile_config: ProjectileConfig
## ORIGINAL art of the card (the same textures the legacy Card widget shows): background + the shoot / hp icon.
var card_art: Texture2D
var card_icon: Texture2D
## What an INSTANT / TARGETED card does (null for shots).
var effect: AbilityEffect
## TARGETED preview: how far the target may be from the player and the radius of the affected area (pixels).
var target_range := 120.0
## nearest distance (from the card) a METEOR may be aimed at; 0 = no minimum
var target_range_min := 0.0
var target_radius := 24.0
## What the projectile of a SHOT does on contact (Projectile.Behavior). CONVENTIONAL unless the card says otherwise.
var behavior := Projectile.Behavior.CONVENTIONAL
## AREA behaviour: radius of the burst (pixels)
var area_radius := 32.0
## Short rules text of the card for the deck tooltip (what it does besides the numbers)
var description := ""
var projectile_speed := 36.0 * 5.0
var projectile_scale := 1
var projectiles := 1
var shoot_interval := 0.1


## Damage each projectile carries: the cast total split evenly.
## The name for a card face: the short one when the card defines it.
func label() -> String:
	return short_name if short_name != "" else display_name


func damage_per_projectile() -> float:
	return damage_mult * AbilityTuning.BASE_DAMAGE / float(maxi(projectiles, 1))


## The module that carries the cast out: the card's own, or the default one of its legacy `delivery`.
func get_module() -> DeliveryModule:
	if module == null:
		module = AbilityTuning.legacy_module(delivery)
	return module


func is_shot() -> bool:
	return kind == Kind.SHOT


func needs_aim() -> bool:
	return kind == Kind.SHOT or kind == Kind.TARGETED


## The effect line of the deck tooltip: damage of a shot, or what the card's effect does.
func effect_text() -> String:
	if effect != null:
		return effect.describe()
	return "Dano %s" % ("%.1f" % (damage_mult * AbilityTuning.BASE_DAMAGE)).trim_suffix(".0")
