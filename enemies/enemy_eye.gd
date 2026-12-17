class_name EnemyEye extends CharacterBody2D

const PROJECTILE_CONFIG = preload("res://player/projectile/enemyProjectile/enemy_eye_projectile.tres")

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var sprite_2d: Sprite2D = $Sprite2D
@onready var player_trace_shape: ShapeCast2D = $PlayerTraceShape
@onready var player_trace_ray: RayCast2D = $PlayerTraceRay
@onready var tracking_timer: Timer = $NavigationAgent2D/TrackingTimer
@onready var shooter: Shooter = $Shooter
@onready var health_bar: HBoxContainer = $HealthBar
@onready var hurt_box: HurtBox = $HurtBox
@onready var hit_box: CollisionShape2D = $HitBox
@onready var health: Health = $Health

@onready var navigation_agent_2d: NavigationAgent2D = $NavigationAgent2D

@export var target: Node
## Sprint 09A: variante de dados (null = o Olhinho original, comportamento intocado). Ver enemies/enemy_definition.gd.
@export var definition: EnemyDefinition
@export var speed: int
## Minimum distance where the enemy starts to track the player (in pixels), ie: only tracks the player if they are less than 200px far
@export var tracking_distance:= 250

var unstick := EnemyUnstick.new()  # RC11: recuperacao de travamento (obstaculo que a malha nao conhece)
var is_dying:= false
var is_attacking:= false
var _alerted := false  # Sprint 11: ja avisou que viu o jogador
var direction:= "left"
var target_position: Vector2
var _projectile_config: ProjectileConfig = PROJECTILE_CONFIG
var _telegraph_tween: Tween
var _light_energy := 0.5
## Sprint 09B: encantamentos temporarios (Xama). Os atributos da cena nunca mudam: so se le o multiplicador ativo.
var buffs: EnemyBuffs
const HOMING_AIM_OFFSET := Vector2(0, -16)  # mira no tronco do jogador, como o tiro comum
const ATTACK_COOLDOWN_DEFAULT := 0.3

func _ready() -> void:
	if definition != null:
		definition.apply(self)
		_projectile_config = definition.make_projectile_config(PROJECTILE_CONFIG)
	_light_energy = $PointLight2D.energy
	buffs = EnemyBuffs.ensure(self)
	
	#health setup
	health.health_empty.connect(_on_health_empty)
	health_bar.health = health
	hurt_box.damaged.connect(_on_damaged)
	hurt_box.can_be_hurt = true
	
	add_to_group("enemies")
	
func can_update_char() -> bool:
	
	if target == null:
		return false
		
	if global_position.distance_to(target.global_position) > tracking_distance:
		return false
	
	if is_dying || animation_player.current_animation.begins_with("attack") || animation_player.current_animation.begins_with("hit"): 
		return false
		
	return true

func _physics_process(_delta: float) -> void:
	
	if target == null:
		target = Globals.player
	
	if can_update_char() == false:
		return
		
	if is_attacking:
		return
	
	var animation_type = "walk_"
	
	var next_path_position = navigation_agent_2d.get_next_path_position()
	var current_position = global_position
	velocity = current_position.direction_to(next_path_position) * speed * buffs.speed_multiplier()
	
	var angle = atan2(velocity.y, velocity.x) # angle in [-PI, PI]
	if abs(angle) < 0.25 * PI:
		direction = "right"
		player_trace_shape.target_position = Vector2(0,300)
		player_trace_shape.rotation_degrees = -90
		player_trace_ray.target_position = Vector2(0,300)
		player_trace_ray.rotation_degrees = -90
	elif abs(angle) > 0.75 * PI:
		direction = "left"
		player_trace_shape.target_position = Vector2(0,-300)
		player_trace_shape.rotation_degrees = -90
		player_trace_ray.target_position = Vector2(0,-300)
		player_trace_ray.rotation_degrees = -90
	elif angle > 0.0:
		direction = "down"
		player_trace_shape.target_position = Vector2(0,300)
		player_trace_shape.rotation_degrees = 0
		player_trace_ray.target_position = Vector2(0,300)
		player_trace_ray.rotation_degrees = 0
	else:
		direction = "up"
		player_trace_shape.target_position = Vector2(0,-300)
		player_trace_shape.rotation_degrees = 0
		player_trace_ray.target_position = Vector2(0,-300)
		player_trace_ray.rotation_degrees = 0
		
	if is_seeing_player() and !is_attacking:
		# is already attacking don't need to start it
		if not _alerted:
			_alerted = true  # uma vez por transicao de "nao ve" -> "ve" (o cooldown do evento cobre o vai-e-vem)
			GlobalAudio.cue(&"enemy.alert", self)
			GlobalAudio.music_pulse(&"alert", &"ALERT", 6.0)
		prepare_attack()
	else:
		_alerted = _alerted and is_attacking
		if velocity.length() > 0:
			animation_type = "walk_"
		else: #walking
			animation_type = "idle_"
		
		velocity = unstick.step(self, _delta, velocity, (target as Node2D).global_position)  # RC11: so se a intencao de andar nao vira deslocamento
		move_and_slide()
		animation_player.play(animation_type +  direction)


func follow_player() -> void:
	navigation_agent_2d.target_position = target.global_position

func update_target():
	target = Globals.player

func is_seeing_player() -> bool:
	
	if player_trace_ray.is_colliding():
		var collider = player_trace_ray.get_collider()
		if collider:
			if collider.name == "Wall":
				return false
			else:
				return true
	
	if player_trace_shape.is_colliding():
		var collider = player_trace_shape.get_collider(0)
		if collider:
			if collider.name == "Wall":
				return false
			else:
				return true
				
	return false
	
func _on_damaged() -> void:
	if is_dying: return
	if _telegraph_tween != null and _telegraph_tween.is_valid():
		_cancel_telegraph()  # um golpe interrompe a carga: o ataque nao sai
	CombatFx.hit_flash(sprite_2d)
	animation_player.play("hit")

func _on_health_empty():
	
	is_dying = true
	GlobalAudio.cue(&"enemy.death", self)
	_cancel_telegraph()
	hurt_box.set_deferred("monitoring", false)
	hurt_box.set_deferred("monitorable", false)
	
	hit_box.set_deferred("disabled", true)	

	animation_player.play("death")

func _on_animation_player_animation_finished(anim_name: StringName) -> void:
	if anim_name == "death":
		queue_free()
	if anim_name.begins_with("attack"):
		if is_seeing_player():
			var tween = get_tree().create_tween()
			var cooldown := ATTACK_COOLDOWN_DEFAULT if definition == null else definition.attack_cooldown
			tween.tween_callback(prepare_attack).set_delay(cooldown)
		else:
			is_attacking = false
	else:
		is_attacking = false

## attacks if creature is not dying and player trace is colliding
func prepare_attack() -> void:
	
	if is_dying: 
		return
		
	if is_seeing_player():
		is_attacking = true
		target_position = Vector2(target.global_position.x, target.global_position.y - 16)
		if definition != null and definition.telegraph_seconds > 0.0:
			_start_telegraph()
		else:
			animation_player.play("attack_" + direction)
	else:
		is_attacking = false
		
func _execute_attack():
	#execute attack during animation
	shooter.projectile_config = _projectile_config
	var boost := buffs.damage_multiplier()
	if definition != null:
		shooter.damage_override = definition.damage * boost
	elif boost != 1.0:
		shooter.damage_override = float(_projectile_config.damage) * boost
	else:
		shooter.damage_override = -1.0
	if definition != null:
		if definition.attack_behavior == EnemyDefinition.Attack.HOMING:
			_fire_homing_burst()
			return
	shooter.shoot(direction, 1, target_position)
	GlobalAudio.cue(&"enemy.cast", self)


## Antecipacao (variantes): o inimigo para e "carrega" com pulsos de brilho + luz, antes de atirar. A leitura vem do
## ritmo (numero de pulsos) e da intensidade, nao so da cor. Cancelada se o inimigo apanha ou morre.
func _start_telegraph() -> void:
	GlobalAudio.cue(&"enemy.charge", self)
	animation_player.play("idle_" + direction)
	_cancel_telegraph()
	_telegraph_tween = create_tween()
	_telegraph_tween.set_parallel(true)  # cada passo = brilho do sprite + luz juntos; chain() separa os passos
	var pulse := definition.telegraph_seconds / float(definition.telegraph_pulses)
	var light := $PointLight2D as PointLight2D
	for i in definition.telegraph_pulses:
		_telegraph_tween.tween_property(sprite_2d, "self_modulate", Color(1.9, 1.5, 1.1), pulse * 0.6)
		_telegraph_tween.tween_property(light, "energy", _light_energy * 3.0, pulse * 0.6)
		_telegraph_tween.chain().tween_property(sprite_2d, "self_modulate", Color.WHITE, pulse * 0.4)
		_telegraph_tween.tween_property(light, "energy", _light_energy, pulse * 0.4)
		_telegraph_tween.chain()
	_telegraph_tween.tween_callback(_finish_telegraph)


func _finish_telegraph() -> void:
	if is_dying:
		return
	animation_player.play("attack_" + direction)


func _cancel_telegraph() -> void:
	if _telegraph_tween != null and _telegraph_tween.is_valid():
		_telegraph_tween.kill()
	sprite_2d.self_modulate = Color.WHITE
	($PointLight2D as PointLight2D).energy = _light_energy


func _muzzle() -> Vector2:
	match direction:
		"left":
			return shooter.left_marker.global_position
		"right":
			return shooter.right_marker.global_position
		"up":
			return shooter.up_marker.global_position
	return shooter.down_marker.global_position


## Rajada de projeteis teleguiados: `projectile_count` tiros em leque, um a cada `burst_interval`. A origem e a direcao
## inicial sao as do instante do disparo; depois cada tiro curva com velocidade angular limitada (Projectile._steer).
func _fire_homing_burst() -> void:
	var count := definition.projectile_count
	var spread := definition.burst_spread_degrees
	var burst := create_tween()
	for i in count:
		var fan := 0.0
		if count > 1:
			fan = lerpf(-spread * 0.5, spread * 0.5, float(i) / float(count - 1))
		burst.tween_callback(_fire_one_homing.bind(deg_to_rad(fan)))
		if i < count - 1:
			burst.tween_interval(definition.burst_interval)


func _fire_one_homing(fan_radians: float) -> void:
	if is_dying or not is_instance_valid(target):
		return
	var origin := _muzzle()
	var aim := (target as Node2D).global_position + HOMING_AIM_OFFSET
	shooter.projectile_config = _projectile_config
	shooter.projectile_speed = definition.projectile_speed
	shooter.projectile_scale = definition.projectile_scale
	shooter.damage_override = definition.damage * buffs.damage_multiplier()
	shooter.homing_target = target as Node2D
	shooter.homing_turn_rate = deg_to_rad(definition.homing_turn_degrees)
	shooter.homing_delay = definition.homing_delay
	shooter.homing_offset = HOMING_AIM_OFFSET
	shooter.projectile_lifetime = definition.projectile_lifetime
	shooter.projectile_glow = definition.projectile_glow
	shooter.shoot_vector(origin, (aim - origin).rotated(fan_radians), 1)
	GlobalAudio.cue(&"enemy.cast", self)  # rajada: o limite de vozes do evento impede o empilhamento

func _on_tracking_timer_timeout() -> void:
	if target != null:
		follow_player()
