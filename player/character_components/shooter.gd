class_name Shooter extends Area2D

const PROJECTILE = preload("res://player/projectile.tscn")

@export var left_marker: Marker2D
@export var right_marker: Marker2D
@export var up_marker: Marker2D
@export var down_marker: Marker2D

## speed wich the projectile goes forward
@export var projectile_speed:= 36 * 5
## size of the projectile
@export var projectile_scale:= 1
## delay between shoots, only works if projectile count > 1
@export var shoot_interval:= 0.01

## Physics layers of the player's and the enemies' projectiles ("player_projectile" 7, "enemy_projectile" 10).
const PLAYER_PROJECTILE_LAYER := 64
const ENEMY_PROJECTILE_LAYER := 512
## Ordinary projectiles ignore each other (D-32): shots from the player and from enemies pass through one another.
## A future special card that intercepts / destroys projectiles sets this to true: its projectiles keep the opposing
## projectile layer in their mask (and the interceptor reacts through the Projectile area signals).
@export var intercepts_projectiles := false

## spark burst when this shooter's projectiles hit something (the player's shooter turns it on; enemies keep their look)
@export var spawn_impact_fx := false

var projectile_config: ProjectileConfig
## damage of each projectile spawned (negative = the config's own) and who fired it (set by the Player)
var damage_override := -1.0
var source: Node
## behaviour of the spawned projectiles on contact (Projectile.Behavior) and the radius of an AREA burst
var projectile_behavior := Projectile.Behavior.CONVENTIONAL
## Sprint 09A: teleguiado dos inimigos (ver Projectile). Sem `homing_target` (padrao) os projeteis sao os de sempre.
var homing_target: Node2D
var homing_turn_rate := 0.0  # rad/s
var homing_delay := 0.0
var homing_offset := Vector2.ZERO
var projectile_lifetime := 0.0
var projectile_glow := Color(0, 0, 0, 0)
var area_radius := 32.0
## where / which way the last projectile of the vector API was really spawned (state probes for scenarios and tests)
var last_spawn_position := Vector2.ZERO
var last_spawn_direction := Vector2.ZERO
var last_projectile: Projectile
var _has_spawned := false
## the conjuration strip is a muzzle flash here: a little faster than the pack's 12 FPS, so it ends within the cadence
const MUZZLE_FPS := 16.0
var _last_hit_kind := ""
## what ended the last projectile of the vector API: "enemy", "wall", "expired" or "" (state probe)
var last_hit_kind: String:
	get:
		if is_instance_valid(last_projectile) and last_projectile.hit_kind != "":
			_last_hit_kind = last_projectile.hit_kind
		return _last_hit_kind
## true once the last projectile hit something or is gone (a freed object equals null, hence the flag)
var last_projectile_hit: bool:
	get:
		return _has_spawned and (not is_instance_valid(last_projectile) or last_projectile.hit)


## Combat 2.0 API: any direction, any origin (world space). `origin_resolver` (optional) is called for every projectile
## after the first and returns the origin for it (Vector2) or null to skip it: it lets a volley follow the moving
## muzzle while the direction stays the one chosen when the volley started.
func shoot_vector(origin: Vector2, direction: Vector2, projectile_count: int, origin_resolver := Callable()) -> void:
	var dir := direction.normalized()
	_spawn_vector(origin, dir)
	if projectile_count > 1:
		var tween := create_tween()
		tween.set_loops(projectile_count - 1)
		tween.tween_callback(_follow_up.bind(origin, dir, origin_resolver)).set_delay(shoot_interval)


## The mask a projectile gets: the shooter's own, minus the projectile layers unless this shooter intercepts them.
func projectile_mask() -> int:
	if intercepts_projectiles:
		return collision_mask
	return collision_mask & ~(PLAYER_PROJECTILE_LAYER | ENEMY_PROJECTILE_LAYER)


func _follow_up(first_origin: Vector2, dir: Vector2, origin_resolver: Callable) -> void:
	var origin := first_origin
	if origin_resolver.is_valid():
		var resolved: Variant = origin_resolver.call(dir)
		if resolved == null:
			return
		origin = resolved
	_spawn_vector(origin, dir)


func _spawn_vector(origin: Vector2, dir: Vector2) -> void:
	var projectile := PROJECTILE.instantiate()
	projectile.set_config(projectile_config)
	projectile.collision_layer = collision_layer
	projectile.collision_mask = projectile_mask()
	projectile.scale = Vector2(projectile_scale, projectile_scale)
	projectile.speed = projectile_speed
	projectile.impact_fx = spawn_impact_fx
	projectile.damage_override = damage_override
	projectile.source = source
	projectile.behavior = projectile_behavior
	projectile.area_radius = area_radius
	projectile.homing_target = homing_target
	projectile.homing_turn_rate = homing_turn_rate
	projectile.homing_delay = homing_delay
	projectile.homing_offset = homing_offset
	projectile.lifetime = projectile_lifetime
	projectile.glow_color = projectile_glow
	var first_node := get_tree().current_scene.get_child(0)
	(first_node as Node2D).add_sibling(projectile)
	projectile.global_position = origin
	projectile.launch(dir)
	if spawn_impact_fx:
		# muzzle flash of the card's own art (V2.2 conjuration strip); purely visual, the shot leaves at once
		var flash := projectile_config.sheet("conjuracao")
		SheetFx.play(first_node.get_parent(), flash, origin, MUZZLE_FPS, 0.0, projectile_scale)
	last_spawn_position = projectile.global_position
	last_spawn_direction = projectile.direction
	last_projectile = projectile
	_has_spawned = true


func shoot(direction: String, projectile_count: int, target_location: Vector2 = Vector2(0, 0)):
	
	# Determine the position based on the direction at the time of shooting
	var shoot_position: Vector2
	match direction:
		"left":
			shoot_position = left_marker.global_position
		"right":
			shoot_position = right_marker.global_position
		"up":
			shoot_position = up_marker.global_position
		"down":
			shoot_position = down_marker.global_position
			
	_shoot(shoot_position, direction, target_location)
	
	if projectile_count > 1:
		var tween = get_tree().create_tween()
		tween.set_loops(projectile_count - 1)
		
		var shoot_callback = Callable(_shoot).bind(shoot_position, direction, target_location)
		tween.tween_callback(shoot_callback).set_delay(shoot_interval)

func _shoot(shoot_position: Vector2, direction: String, target_location:= Vector2(0, 0)):
	
	var projectile = PROJECTILE.instantiate()
	
	projectile.set_config(projectile_config)
	projectile.collision_layer = collision_layer
	projectile.collision_mask = projectile_mask()
	projectile.position = shoot_position  # Use the lock the position
	projectile.scale = Vector2(projectile_scale, projectile_scale)
	projectile.speed = projectile_speed
	
	var first_node = get_tree().current_scene.get_child(0)
	(first_node as Node2D).add_sibling(projectile)
	
	projectile.shoot(direction, target_location)
