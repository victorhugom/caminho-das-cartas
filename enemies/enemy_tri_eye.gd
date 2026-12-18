class_name EnemyTriEye extends CharacterBody2D

var unstick := EnemyUnstick.new()  # RC11: recuperacao de travamento (obstaculo que a malha nao conhece)

@onready var sprite_2d: Sprite2D = $Sprite2D
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var tracking_timer: Timer = $NavigationAgent2D/TrackingTimer
@onready var hurt_box: HurtBox = $HurtBox
@onready var hit_box: CollisionShape2D = $HitBox
@onready var health: Health = $Health
@onready var health_bar: HBoxContainer = $HealthBar
@onready var navigation_agent_2d: NavigationAgent2D = $NavigationAgent2D

@export var target: Node
## Sprint 09A: variante de dados (null = o Porradeirinho original, intocado). Ver enemies/enemy_definition.gd.
@export var definition: EnemyDefinition
@export var speed: int
## Minimum distance where the enemy starts to track the player (in pixels), ie: only tracks the player if they are less than 200px far
@export var tracking_distance:= 250

## M4.1 technical fix. The chase called move_and_slide() TWICE per physics frame, so the enemy really moved at
## 2 x `speed` (measured: 128 px/s with speed = 64; tests/test_enemy_speed.gd). The duplicate call is gone and this
## factor keeps the MEASURED speed unchanged (128 px/s), so the fix does not rebalance anything. The M4 enemy balance
## replaces it by a real `speed` value in the scene (then this constant becomes 1.0 and disappears).
const LEGACY_SPEED_FACTOR := 2.0

var is_dying = false
var direction = "left"
var target_position: Vector2
## Sprint 09B: encantamentos temporarios (Xama); a velocidade da cena nunca muda, so se le o multiplicador ativo.
var buffs: EnemyBuffs

func _ready() -> void:
	if definition != null:
		definition.apply(self)
	buffs = EnemyBuffs.ensure(self)
	
	#health setup
	health.health_empty.connect(_on_health_empty)
	health_bar.health = health
	hurt_box.health = health
	hurt_box.damaged.connect(_on_damaged)
	hurt_box.can_be_hurt = true
	
	tracking_timer.connect("timeout", _on_tracking_timer_timeout)
	$MeleeCollisionBox.swing_started.connect(func() -> void: GlobalAudio.cue(&"enemy.swipe", self))
	add_to_group("enemies")
	
func can_update_char() -> bool:
	
	if target == null:
		return false
		
	if global_position.distance_to(target.global_position) > tracking_distance:
		return false
		
	if is_dying || animation_player.current_animation.begins_with("attack") || animation_player.current_animation.begins_with("hit"): 
		return false
		
	return true

## RC12 playtest 2: after a swing the Porradeirinho recovers before it can swing again, so a player who slid out of the
## first hit has time to dodge or walk away (the swing used to restart the instant the previous one ended).
const ATTACK_RECOVERY := 0.7
var _recover_left := 0.0


func _physics_process(_delta: float) -> void:
	_recover_left = maxf(_recover_left - _delta, 0.0)
	if target == null:
		target = Globals.player
	
	if can_update_char() == false:
		return	
	
	var animation_type = "walk_"
	
	var next_path_position = navigation_agent_2d.get_next_path_position()
	velocity = global_position.direction_to(next_path_position) * speed * LEGACY_SPEED_FACTOR * buffs.speed_multiplier()
	if global_position.distance_to(target.global_position) > 24:
		velocity = unstick.step(self, _delta, velocity, target.global_position)  # RC11: so se a intencao de andar nao vira deslocamento
	
	var angle = atan2(velocity.y, velocity.x) # angle in [-PI, PI]
	if abs(angle) < 0.25 * PI:
		direction = "right"
	else:
		direction = "left"
	
	if global_position.distance_to(target.global_position) <= 24:
		if _recover_left > 0.0:
			animation_player.play("idle_" + direction)  # recovering from the swing
		else:
			attack() #run first attack as soon is close
	else:
		#too far from player, keep walking
		move_and_slide()  # ONE slide per physics frame (M4.1: it used to be called twice)
		if velocity.length() > 0:
			animation_type = "walk_"
		else: #walking
			animation_type = "idle_"
			
		animation_player.play(animation_type +  direction)
		
func follow_player() -> void:
	
	var direction_to_player = target.global_position - global_position 
	var horizontal_target_pos = global_position 
	var side_offset = 24 # Distance to the left or right of the player
	if direction_to_player.x > 0: 
		# Move to the left side of the player 
		horizontal_target_pos = target.global_position - Vector2(side_offset, 0) 
	else: # Move to the right side of the player 
		horizontal_target_pos = target.global_position + Vector2(side_offset, 0) 
		
	navigation_agent_2d.set_target_position(horizontal_target_pos)

func update_target():
	target = Globals.player
	
func _on_damaged() -> void:
	if is_dying: return
	CombatFx.hit_flash(sprite_2d)
	animation_player.play("hit_" + direction)

func _on_health_empty():
	
	is_dying = true
	GlobalAudio.cue(&"enemy.death", self)
	hurt_box.set_deferred("monitoring", false)
	hurt_box.set_deferred("monitorable", false)
	
	hit_box.set_deferred("disabled", true)
	
	animation_player.play("death")

func _on_animation_player_animation_finished(anim_name: StringName) -> void:
	if anim_name == "death":
		queue_free()
	elif anim_name.begins_with("attack"):
		_recover_left = ATTACK_RECOVERY

func attack() -> void:
	
	if is_dying: 
		return
	
	if global_position.distance_to(target.global_position) > 24:
		return

	if _recover_left > 0.0:
		return  # still recovering from the last swing

	if animation_player.current_animation.begins_with("attack"):
		return
		
	velocity = global_position.direction_to(target.global_position) * speed
	var angle = atan2(velocity.y, velocity.x) # angle in [-PI, PI]
	if abs(angle) < 0.25 * PI:
		direction = "right"
	else:
		direction = "left"
	
	target_position = target.global_position
	animation_player.play("attack_" + direction)
		
func _on_tracking_timer_timeout() -> void:
	if target != null:
		follow_player()
