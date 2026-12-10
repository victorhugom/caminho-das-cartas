class_name Projectile extends Area2D

@onready var animation_player: AnimationPlayer = $BasicProjectile/AnimationPlayer
@onready var basic_projectile: Sprite2D = $BasicProjectile

## What a projectile does on contact with hurtable targets (D-85). Extensible: a card sets its behaviour, no more.
##  CONVENTIONAL - damages ONE valid target, once, then is spent (two overlapping enemies: only one is hit).
##  PIERCING     - flies through targets; each one is damaged at most once. Only cards that say so.
##  AREA         - the first contact bursts: EVERY valid target inside `area_radius` is damaged once.
enum Behavior { CONVENTIONAL, PIERCING, AREA }

var direction: Vector2
var speed = 36 * 5
var projectile_config: ProjectileConfig
var hit: bool
## Damage override (M3 abilities): negative = use the config's damage. `source` = who fired it (kill reward).
var damage_override := -1.0
var source: Node
var behavior := Behavior.CONVENTIONAL
var area_radius := 32.0
## state probes: how many targets this projectile damaged in total
var targets_damaged := 0
var _spent := false
## V2.2 strip art (ProjectileConfig.art_dir): travel loops, the impact strip plays once when the projectile ends
## Som do impacto no inimigo por elemento (Sprint 11); o basico usa o impacto do Vazio.
const HIT_EVENT := {Enums.ELEMENTS.Water: &"card.water_hit", Enums.ELEMENTS.Air: &"card.air_hit"}
const STRIP_FRAMES := 8
const STRIP_FPS := 12.0
var _strip := false
var _strip_clock := 0.0
var _impact_sheet: Texture2D
var _damaged: Array[Node] = []
## Sprint 09A: teleguiado (so projeteis de inimigos o ligam). Curva em direcao a `homing_target` com velocidade angular
## LIMITADA (nunca vira de uma vez), so depois de `homing_delay` s de voo reto, e para de curvar perto do alvo.
## O tempo de vida limitado vem de `lifetime` (DestructionTimer). Sem alvo = projetil comum.
var homing_target: Node2D
var homing_turn_rate := 0.0  # rad/s
var homing_delay := 0.0
var homing_offset := Vector2.ZERO
var lifetime := 0.0
var glow_color := Color(0, 0, 0, 0)
var _age := 0.0
const HOMING_RELEASE_DISTANCE := 28.0


## Called by a HurtBox the projectile touches BEFORE it takes damage. true = that box takes the damage now.
## This is the single gate of "who gets hurt": several collision signals in one frame, or a second enemy
## overlapping the first, can never add damage to a conventional projectile.
func claim_hit(target: HurtBox) -> bool:
	match behavior:
		Behavior.PIERCING:
			if _damaged.has(target):
				return false
			_damaged.append(target)
			targets_damaged += 1
			return true
		Behavior.AREA:
			if not _spent:
				_spent = true
				_burst(target)
			return false
	if _spent:
		return false
	_spent = true
	_damaged.append(target)
	targets_damaged += 1
	return true


## Area burst: damages every hurtable box inside the radius (each once), the touched one included.
func _burst(touched: HurtBox) -> void:
	var boxes: Array[HurtBox] = [touched]
	var query := PhysicsShapeQueryParameters2D.new()
	var circle := CircleShape2D.new()
	circle.radius = area_radius
	query.shape = circle
	query.transform = Transform2D(0.0, global_position)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	query.collision_mask = collision_mask
	for hit_info in get_world_2d().direct_space_state.intersect_shape(query, 32):
		var box := hit_info["collider"] as HurtBox
		if box != null and not boxes.has(box):
			boxes.append(box)
	for box in boxes:
		if box.can_be_hurt and not _damaged.has(box):
			_damaged.append(box)
			targets_damaged += 1
			box.take_projectile(self)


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
	_orient()


func _orient() -> void:
	if direction.x < 0.0:
		basic_projectile.flip_h = true
		rotation = (-direction).angle()
	else:
		basic_projectile.flip_h = false
		rotation = direction.angle()


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if lifetime > 0.0:
		($DestructionTimer as Timer).start(lifetime)
	if glow_color.a > 0.0:
		($PointLight2D as PointLight2D).color = Color(glow_color, 1.0)
	var travel := projectile_config.sheet("percurso")
	if travel != null:
		# V2.2 art (Sprint 04): an 8-frame strip drives the sprite from code; the scene's 6x2 animation stays for old cards
		_strip = true
		_impact_sheet = projectile_config.sheet("impacto")
		basic_projectile.set_texture(travel)
		basic_projectile.hframes = STRIP_FRAMES
		basic_projectile.vframes = 1
		basic_projectile.frame = 0
		return
	animation_player.play("projectile_anim")
	basic_projectile.set_texture(projectile_config.projectileTexture)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if _strip:
		_strip_clock += delta
		if hit:
			if _impact_sheet == null or int(_strip_clock * STRIP_FPS) >= STRIP_FRAMES:
				queue_free()
			else:
				basic_projectile.frame = int(_strip_clock * STRIP_FPS)
		else:
			basic_projectile.frame = int(_strip_clock * STRIP_FPS) % STRIP_FRAMES
	if hit:
		return
	_steer(delta)
	position += direction.normalized() * speed * delta

## Teleguiamento com curva limitada: gira `direction` no maximo `homing_turn_rate * delta` por quadro.
func _steer(delta: float) -> void:
	if homing_turn_rate <= 0.0 or not is_instance_valid(homing_target):
		return
	_age += delta
	if _age < homing_delay:
		return
	var to_target := homing_target.global_position + homing_offset - global_position
	if to_target.length() < HOMING_RELEASE_DISTANCE:
		return
	var limit := homing_turn_rate * delta
	direction = direction.rotated(clampf(direction.angle_to(to_target), -limit, limit))
	_orient()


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
	_touch(area)

func _on_area_shape_entered(_area_rid: RID, area: Area2D, _area_shape_index: int, _local_shape_index: int) -> void:
	_touch(area)

## A piercing projectile flies through hurt boxes (the damage gate is claim_hit); everything else that stops a
## projectile ends it as before.
func _touch(area: Area2D) -> void:
	if not stops_projectile(area):
		return
	if area is HurtBox and behavior == Behavior.PIERCING:
		return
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
			GlobalAudio.cue(&"combat.hit_wall", global_position)
		else:
			CombatFx.impact_enemy(get_parent(), global_position, CombatFx.element_color(projectile_config.element), direction)
			GlobalAudio.cue(HIT_EVENT.get(projectile_config.element, &"combat.hit_enemy"), global_position)
	hit = true
	if _strip:
		_strip_clock = 0.0
		if _impact_sheet != null:
			basic_projectile.set_texture(_impact_sheet)
			basic_projectile.frame = 0
		return
	animation_player.play("projectile_dismiss")
