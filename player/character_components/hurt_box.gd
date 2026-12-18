class_name HurtBox extends Area2D

signal damaged

@export var health: Health
@export var can_be_hurt: bool = true
## the node that dealt the last hit (the player shoves away from it)
var last_source: Object

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.

#TRACE HIT AREA ON PLAYER, cada frame do bracinho um frame de hut
func _on_area_entered(area: Area2D) -> void:
	
	if can_be_hurt == false:
		return
	
	if area is Projectile:
		# the projectile decides whether THIS box is hit (one target per conventional shot, D-85)
		if (area as Projectile).claim_hit(self):
			take_projectile(area as Projectile)
			
	if area is MeleeCollisionBox:
		var melee = area as MeleeCollisionBox
		if melee.damage_amount >= 0.0 or melee.damage_multiplier != 1.0:
			# variante de inimigo (Sprint 09A): dano fracionario pelo mesmo caminho de Health.apply_damage das cartas
			take_hit(melee.effective_damage(), melee.owner if melee.owner != null else melee)
			return
		var damage = melee.damage
		
		print_debug("HurtBox: Melee: Take Damage %s" %damage )
		last_source = melee.owner if melee.owner != null else melee
		health.decrease_health(damage)
		_observe(float(damage), melee.owner if melee.owner != null else melee)
		damaged.emit()


## Applies the damage of one projectile (called once the projectile claimed this box, or by an area burst).
func take_projectile(projectile: Projectile) -> void:
	if can_be_hurt == false:
		return
	var damage := projectile.effective_damage()
	print_debug("HurtBox: Projectile: Take Damage %s, %s" % [damage, projectile.projectile_config.element])
	take_hit(damage, projectile.source)


## Applies one hit that is not a flying projectile (e.g. the Earth spikes): same health, kill reward and telemetry path.
func take_hit(damage: float, source: Node) -> void:
	if can_be_hurt == false:
		return
	last_source = source
	health.apply_damage(damage, source)
	_observe(damage, source)
	damaged.emit()


## Dev-only telemetry (observes, never changes anything): damage the player took (HP) / hits the player landed.
func _observe(amount: float, source: Object) -> void:
	if not RunTelemetry.enabled:
		return
	if owner is Player:
		var source_name := "unknown"
		if source is Node:
			source_name = String((source as Node).name).rstrip("0123456789@_")
		RunTelemetry.damage_taken(amount, source_name)
	elif source is Player:
		RunTelemetry.hit(owner)
