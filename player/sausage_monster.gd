class_name SausageMonster extends CharacterBody2D

const SCREEN_SHAKER = preload("res://utils/screen_shaker.tres")

const PROJECTILE = preload("res://player/projectile.tscn")
const PROJECTILE_BASIC_CONFIG = preload("res://player/projectile/playerProjectile/basic_projectile.tres")
const SAUSAGE_HUD = preload("res://player/character_components/sausageHUD.tscn")

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var animation_player_blink: AnimationPlayer = $AnimationPlayerBlink
@onready var follow_camera: FollowCamera = $FollowCamera
@onready var health: Health = $Health
@onready var hurt_box: HurtBox  = $HurtBox
@onready var shooter: Shooter = $Shooter
@onready var punch_collision_area: MeleeCollisionBox = $PunchCollisionArea

@export var ground_map_tile: TileMapLayer
@export var max_health = 6
## Sprint 10: segundos ate voltar a forma de Maguinho (0 = so quando a vida acabar)
var duration := 0.0

@export_group("Movement")
@export var speed = 32 * 5
@export var walk_speed = 32 * 5

var projectile_config: ProjectileConfig
var dps = 1

var is_being_hit = false
var is_blocking = false
var is_atatcking = false
var is_transforming = false
var last_anim_direction = "down"

var move_direction_vector = Vector2(0,0)
var previous_char: Node

func _ready() -> void:
	
	shooter.projectile_config = PROJECTILE_BASIC_CONFIG
	
	last_anim_direction = "down"
	animation_player.play("idle_down")
	
	#camera setup
	follow_camera.ground_map_tile = ground_map_tile
	follow_camera.set_camera_limit()
	
	#health setup
	health.health_empty.connect(_on_health_empty)
	health.max_health = max_health
	health.current_health = max_health
	Hud.health_bar.health = health
	hurt_box.damaged.connect(_on_hit)
	
	previous_char = Globals.player
	Globals.player =  self
	previous_char.get_parent().remove_child(previous_char)
	get_tree().call_group("enemies", "update_target")
	
	var sausage_hud = SAUSAGE_HUD.instantiate()
	add_child(sausage_hud)	
	
	punch_collision_area.monitorable = false
	punch_collision_area.monitoring = false
	punch_collision_area.swing_started.connect(func() -> void: GlobalAudio.cue(&"monster.swipe", self))
	var steps := PlayerAudio.new()
	steps.name = "MonsterAudio"
	steps.body = self
	steps.footstep_event = &"monster.footstep"
	add_child(steps)
	if duration > 0.0:
		get_tree().create_timer(duration).timeout.connect(_on_duration_over)
	if TouchControls.wanted():  # Android: the Maguinho's touch controls left the tree with him; this layer replaces them
		var touch := MonsterTouchControls.new()
		touch.name = "MonsterTouchControls"
		touch.monster = self
		add_child(touch)
	
func _on_duration_over() -> void:
	if is_inside_tree() and not is_transforming:
		_on_health_empty()  # o mesmo caminho de quando a vida acaba: anima e devolve o Maguinho


## Poe `node` na cena como irmao do primeiro Node2D (como sempre foi) ou, se a cena nao tem um (Region), nela mesma.
static func attach_to_scene(scene: Node, node: Node) -> void:
	var first := scene.get_child(0) if scene.get_child_count() > 0 else null
	if first is Node2D:
		(first as Node2D).add_sibling.call_deferred(node)
	else:
		scene.add_child.call_deferred(node)


func _physics_process(_delta: float) -> void:

	hurt_box.can_be_hurt = can_take_damage()
	
	if is_transforming || is_being_hit || is_atatcking: return
	
	handle_movement_input()
	
	if is_atatcking == false && is_blocking == false && is_transforming == false:
		update_animation()
		move_and_slide()

func _input(event):
	if is_transforming: return
	
	if event.is_action_pressed("ui_attack") and not Helper.is_touch_emulated_mouse(event):
		attack()
	if event.is_action_pressed("ui_special_attack"):
		trigger_special_attack()

func handle_movement_input():
	move_direction_vector = Input.get_vector( "ui_left", "ui_right", "ui_up","ui_down")
	velocity = move_direction_vector * speed

func update_animation():
	
	var direction = last_anim_direction
	var animation_type = "walk_"
	
	if velocity.length() > 0: #idle
		
		var angle = atan2(velocity.y, velocity.x) # angle in [-PI, PI]
		if abs(angle) < 0.25 * PI:
			direction = "right"
		elif abs(angle) > 0.75 * PI:
			direction = "left"
		elif angle > 0.0:
			direction = "down"
		else:
			direction = "up"

	else: #walking
		animation_type = "idle_"
		
	last_anim_direction = direction
	animation_player.play(animation_type + direction)
	
func attack() -> void:
	
	if is_atatcking: return
	is_atatcking = true
	
	animation_player.play("attack_" + last_anim_direction)

func trigger_special_attack():
	#trigger special attack to be shoot during the animation
	
	if is_atatcking: return
	is_atatcking = true
	
	animation_player.play("shoot_" + last_anim_direction)
	
func execute_special_attack():
	shooter.projectile_config = PROJECTILE_BASIC_CONFIG
	shooter.projectile_scale = 5
	shooter.shoot(last_anim_direction, 3)
	
func _on_animation_player_animation_finished(anim_name: StringName) -> void:
	if anim_name.begins_with("attack_"):
		is_atatcking = false
	if anim_name.begins_with("shoot_"):
		is_atatcking = false
	if anim_name.begins_with("hit"):
		is_being_hit = false
	if anim_name.begins_with("transform"):
		is_transforming = false
		
		var current_position = global_position
		
		SausageMonster.attach_to_scene(get_tree().current_scene, previous_char)
		previous_char.global_position = current_position
		
		Globals.player = previous_char  # the Maguinho is the player again (his _ready does not run twice)
		get_tree().call_group("enemies", "update_target")
		Hud.health_bar.health = previous_char.health
		get_parent().remove_child(self)
		queue_free()  # the form is single-use: the next transformation instantiates a new one
		
	if anim_name.begins_with("block_"):
		is_blocking = false

func _on_hit():
	if is_transforming: return
	
	is_being_hit = true
	animation_player_blink.play("hit_" + last_anim_direction)
	
func _on_finish_hit_blink():
	is_being_hit = false
	
func _on_health_empty():
	if not is_transforming:
		GlobalAudio.cue(&"monster.ultimate_end")  # retorno a forma normal (vida ou tempo acabaram)
	is_transforming = true
	animation_player.play("transform")
		
func can_take_damage():
	return is_transforming == false && health.current_health > 0 && is_blocking == false

func block() -> void:
	is_blocking = true
	animation_player.play("block_" + last_anim_direction)	

func shake():
	Shaker.shake_by_preset(SCREEN_SHAKER, follow_camera, 2, 5, 20)
