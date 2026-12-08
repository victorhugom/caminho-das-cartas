class_name SequentialDelivery
extends DeliveryModule
## Sequential attack along the aim (the EarthSpikes behaviour): `count` hits one every `spacing` px, each `interval`
## seconds after the previous, the line stopped by the first wall; the last one also bursts over the card's
## area_radius. A target is hurt at most once per cast. Art: the six sheets of `sheet_dir`.

@export_range(1, 16) var count := 5
@export_range(8.0, 128.0) var spacing := 32.0
@export_range(0.0, 1.0) var interval := 0.08
## radius of the hit area of each spike
@export_range(4.0, 64.0) var hit_radius := 14.0


func kind_name() -> StringName:
	return &"sequential"


func legacy_delivery() -> int:
	return AbilityDef.Delivery.GROUND_SPIKES


func required_sheets() -> PackedStringArray:
	return PackedStringArray(EarthSpikes.SHEET_NAMES)


func default_sheet_dir() -> String:
	return EarthSpikes.SHEET_DIR


func validate(def: AbilityDef) -> PackedStringArray:
	return _sheets_error(def)


func cast(ctx: CastContext) -> Node:
	return EarthSpikes.cast(
		ctx.parent(), ctx.shot.origin, ctx.shot.direction, ctx.def, ctx.player, ctx.mask, ctx.feet.y, self
	)
