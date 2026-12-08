class_name MeteorDelivery
extends DeliveryModule
## Meteor on a ground point (the FireMeteor behaviour): the click confirms a point 48-192 px (the card's range) from
## the card and it stays fixed; the card conjures `conjure` s, the meteor falls `fall` s from `height` px above and the
## damage lands only at the impact, over the card's area_radius, once per enemy. Walls protect; an illegal point is
## refused for free. Art: conjuracao / percurso / impacto sheets of `sheet_dir`.

@export_range(0.0, 3.0) var conjure := 0.33
@export_range(0.0, 3.0) var fall := 0.25
@export_range(16.0, 480.0) var height := 160.0
@export_range(0.5, 4.0) var impact_scale := 2.0


func kind_name() -> StringName:
	return &"meteor"


func legacy_delivery() -> int:
	return AbilityDef.Delivery.METEOR


func ground_point() -> bool:
	return true


## true: the card's conjuration sprite plays at the orbit while the marker counts down
func shows_conjure() -> bool:
	return true


func required_sheets() -> PackedStringArray:
	return PackedStringArray(FireMeteor.SHEET_NAMES)


func default_sheet_dir() -> String:
	return FireMeteor.SHEET_DIR


func validate(def: AbilityDef) -> PackedStringArray:
	var errors := _sheets_error(def)
	if def.area_radius <= 0.0:
		errors.append("meteor needs area_radius > 0")
	if def.target_range <= def.target_range_min:
		errors.append("meteor needs range_max > range_min")
	return errors


func target_ok(ctx: CastContext) -> bool:
	return FireMeteor.target_ok(ctx.player.get_world_2d(), ctx.feet, ctx.point)


func cast(ctx: CastContext) -> Node:
	return FireMeteor.cast(ctx.parent(), ctx.aim, ctx.point, ctx.def, ctx.player, ctx.mask, self)
