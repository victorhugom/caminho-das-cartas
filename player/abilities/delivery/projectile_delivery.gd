class_name ProjectileDelivery
extends DeliveryModule
## Simple and multiple projectiles: `count` projectiles per cast, `interval` seconds apart (the existing Shooter
## volley).
## The cast total damage is split across the projectiles. Legacy cards (basic, water, wind) run through the default
## instance with the numbers their AbilityDef already has; a CardDefinition copies these fields into its AbilityDef.

@export_range(1, 8) var count := 1
@export_range(0.02, 1.0) var interval := 0.1
@export_range(20.0, 800.0) var speed := 180.0
@export_range(0.25, 4.0) var scale := 1.0
@export var behavior: Projectile.Behavior = Projectile.Behavior.CONVENTIONAL
## look of the projectile (an existing ProjectileConfig resource: sprite, element); required for a CardDefinition
@export var projectile_config: ProjectileConfig


func kind_name() -> StringName:
	return &"projectile"


func apply_to(def: AbilityDef) -> void:
	def.projectiles = count
	def.shoot_interval = interval
	def.projectile_speed = speed
	def.projectile_scale = scale
	def.behavior = behavior
	def.projectile_config = projectile_config


func validate(def: AbilityDef) -> PackedStringArray:
	var errors := PackedStringArray()
	if def.projectile_config == null:
		errors.append("projectile delivery needs a projectile_config (an existing ProjectileConfig resource)")
	return errors


func cast(ctx: CastContext) -> Node:
	var def := ctx.def
	var shooter := ctx.shooter
	shooter.projectile_config = def.projectile_config
	shooter.shoot_interval = def.shoot_interval
	shooter.projectile_speed = def.projectile_speed
	shooter.projectile_scale = def.projectile_scale
	shooter.damage_override = def.damage_per_projectile()
	shooter.projectile_behavior = def.behavior
	shooter.area_radius = def.area_radius
	shooter.shoot_vector(ctx.shot.origin, ctx.shot.direction, def.projectiles, ctx.follow_up)
	return null
