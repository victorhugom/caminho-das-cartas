class_name HurtBox extends Area2D

signal damaged

@export var health: Health
@export var can_be_hurt: bool = true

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
		var damage = melee.damage
		
		print_debug("HurtBox: Melee: Take Damage %s" %damage )
		health.decrease_health(damage)
		damaged.emit()


## Applies the damage of one projectile (called once the projectile claimed this box, or by an area burst).
func take_projectile(projectile: Projectile) -> void:
	if can_be_hurt == false:
		return
	var damage := projectile.effective_damage()
	print_debug("HurtBox: Projectile: Take Damage %s, %s" % [damage, projectile.projectile_config.element])
	health.apply_damage(damage, projectile.source)
	damaged.emit()
