class_name Projectile extends Area2D

@onready var animation_player: AnimationPlayer = $BasicProjectile/AnimationPlayer
@onready var basic_projectile: Sprite2D = $BasicProjectile

var direction: Vector2
var speed = 36 * 5
var projectile_config: ProjectileConfig
var hit: bool
## Damage override (M3 abilities): negative = use the config's damage. `source` = who fired it (kill reward).
var damage_override := -1.0
var source: Node


func effective_damage() -> float:
	return damage_override if damage_override >= 0.0 else float(projectile_config.damage)


## What ended this projectile: "enemy" (a hurt box), "wall" (a body: wall/furniture), "expired" (lifetime) or "other".
## State probe, and what picks the impact feedback.
var hit_kind := ""
## spark burst on impact (set by Shooter.spawn_impact_fx; off for enemy projectiles)
var impact_fx := false
var _impact_fx_done := false

## Combat 2.0: fly toward ANY world-space direction. The sprite art points right: a leftward shot mirrors it (as the old
## "left" did) and rotates the mirrored sprite, so the art is never upside down.
func launch(dir: Vector2) -> void:
	direction = dir.normalized()
	if direction.x < 0.0:
		basic_projectile.flip_h = true
		rotation = (-direction).angle()
	else:
		basic_projectile.flip_h = false
		rotation = direction.angle()


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	animation_player.play("projectile_anim")
	basic_projectile.set_texture(projectile_config.projectileTexture)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if hit: 
		return
	
	position += direction.normalized() * speed * delta

func set_config(config: ProjectileConfig):
	projectile_config = config

func shoot(player_direction: String, target_location: Vector2 = Vector2(0,0)) -> void:
	
	if player_direction == "left":
		direction = Vector2(-1,0)
		basic_projectile.flip_h = true
	elif player_direction == "right":
		direction = Vector2(1,0)
	elif player_direction == "up":
		direction = Vector2(0,-1)
		rotation_degrees = -90
	elif player_direction == "down":
		direction = Vector2(0,1)
		rotation_degrees = 90
	
	if(target_location.length() > 0):
		look_at(target_location)
		basic_projectile.flip_h = false
		direction = (target_location + Vector2(16,0) - global_position).normalized()
			
func _on_destruction_timer_timeout() -> void:
	show_hit("expired")

## Only areas that are meant to be hit stop a projectile: hurt boxes, melee boxes and other projectiles (the interceptor
## door, see Shooter.intercepts_projectiles). A plain trigger area (e.g. the lobby's CheckDeckArea, which sits on the
## "furniture" layer that the projectile mask contains) must never destroy a shot: it killed it in its first frame.
static func stops_projectile(area: Area2D) -> bool:
	return area is HurtBox or area is MeleeCollisionBox or area is Projectile

func _on_area_entered(area: Area2D) -> void:
	if stops_projectile(area):
		show_hit("enemy" if area is HurtBox else "other")

func _on_area_shape_entered(_area_rid: RID, area: Area2D, _area_shape_index: int, _local_shape_index: int) -> void:
	if stops_projectile(area):
		show_hit("enemy" if area is HurtBox else "other")

func _on_body_shape_entered(_body_rid: RID, _body: Node2D, _body_shape_index: int, _local_shape_index: int) -> void:
	show_hit("wall")

func _on_animation_player_animation_finished(anim_name: StringName) -> void:
	if anim_name == "projectile_dismiss":
		queue_free()
		
func show_hit(kind := "other"):
	if hit_kind == "":
		hit_kind = kind
	# contact feedback (the player's projectiles only; an expired projectile touched nothing, so it just fades)
	if impact_fx and not _impact_fx_done and projectile_config and kind != "expired":
		_impact_fx_done = true
		if kind == "wall":
			CombatFx.impact_wall(get_parent(), global_position, direction)
		else:
			CombatFx.impact_enemy(get_parent(), global_position, CombatFx.element_color(projectile_config.element), direction)
	hit = true
	animation_player.play("projectile_dismiss")
