class_name AreaBurstDelivery
extends MeteorDelivery
## Area damage on a ground point, with no falling object: after `delay` seconds (a short telegraph, 0 = instant) the
## impact art plays at the aimed point and everything inside the card's area_radius that no wall protects is hurt, once.
## Same targeting, protection and cleanup as the meteor (it IS the meteor without the fall).


func _init() -> void:
	conjure = 0.0
	fall = 0.0


func kind_name() -> StringName:
	return &"area_burst"


func shows_conjure() -> bool:
	return false


func legacy_delivery() -> int:
	return AbilityDef.Delivery.AREA_BURST


func required_sheets() -> PackedStringArray:
	return PackedStringArray(["impacto"])
