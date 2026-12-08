class_name DeliveryModule
extends Resource
## How a SHOT card reaches its targets (Sprint 03, D-113). A module is a Resource: its exported fields are the PER-CARD
## parameters of the behaviour (a card owns its own module instance), the code is shared by every card that uses it.
## Player._cast only talks to this interface, so a new card made of existing modules needs no Player change, and a new
## behaviour is one new script (`class_name XDelivery extends DeliveryModule`) plus one line in `DeliveryModule.KINDS`.
## Modules never read card-specific constants: the numbers come from the module's own fields or from the AbilityDef.

## key used by tools\new-card.ps1 / JSON configs -> script (a new module registers itself here)
const KINDS := {
	&"projectile": "res://player/abilities/delivery/projectile_delivery.gd",
	&"sequential": "res://player/abilities/delivery/sequential_delivery.gd",
	&"meteor": "res://player/abilities/delivery/meteor_delivery.gd",
	&"area_burst": "res://player/abilities/delivery/area_burst_delivery.gd",
}


static func create(kind: StringName) -> DeliveryModule:
	if not KINDS.has(kind):
		return null
	return (load(KINDS[kind]) as GDScript).new() as DeliveryModule


## the key of this module in KINDS
func kind_name() -> StringName:
	return &""


## AbilityDef.Delivery this module corresponds to (kept for the legacy probes and tests)
func legacy_delivery() -> int:
	return AbilityDef.Delivery.PROJECTILE


## true when the card is aimed at a GROUND POINT (cursor, clamped to the range): the aim shows a ring and an illegal
## point is refused. false = aimed along a direction.
func ground_point() -> bool:
	return false


## copies the module's parameters into the AbilityDef a CardDefinition builds (legacy cards skip this)
func apply_to(_def: AbilityDef) -> void:
	pass


## names of the sprite sheets (PNG, without extension) the module needs inside the card's `sheet_dir`; [] = none
func required_sheets() -> PackedStringArray:
	return PackedStringArray()


## the default `sheet_dir` of the module ("" = it needs no art folder)
func default_sheet_dir() -> String:
	return ""


## data errors of this module for this card (empty = valid)
func validate(_def: AbilityDef) -> PackedStringArray:
	return PackedStringArray()


## can the cast go ahead? Directional modules accept what the muzzle solver accepted; ground-point ones also need a
## legal point.
func target_ok(ctx: CastContext) -> bool:
	return ctx.shot.ok


## carries out the cast; returns the node of the effect (null for a projectile) so the player can expose it to probes
func cast(_ctx: CastContext) -> Node:
	return null


## Keeps the aim preview of the selected card honest: a ring at the aimed point for ground-point cards (red when the
## click would be refused: no mana or an illegal point); anything else (or `def` null) shows nothing.
static func sync_preview(aim: CardAim, def: AbilityDef, feet: Vector2, affordable: bool) -> void:
	if def == null or not def.get_module().ground_point():
		if aim.preview_active:
			aim.clear_preview()
		return
	if not aim.preview_active:
		aim.show_preview(def.target_range, def.area_radius, true, CardAim.PreviewStyle.METEOR, def.target_range_min)
	aim.preview_valid = affordable and FireMeteor.target_ok(aim.get_world_2d(), feet, aim.target_point())


func _sheets_error(def: AbilityDef) -> PackedStringArray:
	var errors := PackedStringArray()
	var dir := def.sheet_dir if def.sheet_dir != "" else default_sheet_dir()
	for sheet in required_sheets():
		if not ResourceLoader.exists("%s/%s.png" % [dir.trim_suffix("/"), sheet]):
			errors.append("missing sprite sheet %s/%s.png" % [dir.trim_suffix("/"), sheet])
	return errors
