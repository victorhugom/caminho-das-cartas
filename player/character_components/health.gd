class_name Health extends Node2D

signal health_empty
signal health_changed(health: int)

@export_range(1, 999) var max_health: int
## Why the LAST life was lost: &"damage" (a hit) or &"sacrifice" (the draw-table shuffle pays 1 HP). Only audio/feedback
## read it, so a paid shuffle never sounds like being hit. The caller resets it right after the loss.
var loss_reason: StringName = &"damage"
var current_health: int

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	current_health = max_health

func decrease_health(value: int = 1) -> bool:
	
	if current_health <= 0:
		health_empty.emit()
		print_debug("Health: Try Descreased Health: No health to loose")
		return false
		
	current_health -= value
	print_debug("Health: Descreased Health by %s: current health: %s" % [value, current_health])
	health_changed.emit(current_health)
	
	if current_health <= 0:
		health_empty.emit()
		print_debug("Health: Empty")
		
	return true

## Fractional damage (M3 abilities: 2.5x, 1.5x ...). The remainder is carried on this Health, so two 2.5 hits
## remove 5 whole points. Whole numbers behave exactly like decrease_health. If this blow empties the health,
## `source.on_enemy_killed(owner)` is told (mana reward), once.
var _damage_carry := 0.0


func apply_damage(amount: float, source: Object = null) -> bool:
	var was_alive := current_health > 0
	_damage_carry += amount
	var whole := int(floor(_damage_carry + 1e-6))
	_damage_carry -= whole
	if whole <= 0:
		return true
	var result := decrease_health(whole)
	if was_alive and current_health <= 0 and is_instance_valid(source) and source.has_method("on_enemy_killed"):
		source.on_enemy_killed(get_parent())
	return result


## Changes the maximum (permanent upgrade). `heal` = points of current health granted (never above the new maximum).
func set_max_health(new_max: int, heal := 0) -> void:
	max_health = new_max
	current_health = clampi(current_health + maxi(heal, 0), 0, new_max)
	health_changed.emit(current_health)


func increase_health(value: int = 1) -> bool:
	
	if current_health >= max_health: 
		print_debug("Health: Try increased Health: Max health")
		return false
	
	current_health += value
	health_changed.emit(current_health)
	print_debug("Health: Increase Health by %s: current health: %s" % [value, current_health])
	
	return true
