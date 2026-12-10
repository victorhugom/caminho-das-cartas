class_name VoidBoss extends CharacterBody2D

const VOID_TENTACLES = preload("res://enemies/voidTentacles.tscn")

#GAMBIARRA (legado: so a main.tscn antiga tem esses nos; nas regioes do mundo o BossEncounter conduz a derrota)
@onready var pickable_card_2: PickableCard = get_node_or_null("../../PickableCard2") as PickableCard
@onready var lilia_message: Node2D = get_node_or_null("../../LiliaMessage") as Node2D

@onready var sprite_2d: Sprite2D = $Sprite2D
@onready var animation_player: AnimationPlayer = $AnimationPlayer

@onready var tracking_timer: Timer = $NavigationAgent2D/TrackingTimer
@onready var attack_timer: Timer = $AttackTimer

@onready var hurt_box: HurtBox = $HurtBox
@onready var health: Health = $Health

@onready var navigation_agent_2d: NavigationAgent2D = $NavigationAgent2D

@export var target: Node
@export var speed = 16*3
## Sprint 10: null = o chefe original, intacto (main.tscn). Com um BossDefinition ele usa o cerebro novo (fases,
## antecipacoes, tentaculos com aviso, derrota conduzida pelo BossEncounter); todos os numeros vem do recurso.
@export var definition: BossDefinition

signal phase_changed(phase: int)
signal defeat_started
signal defeated
signal telegraph(kind: StringName, seconds: float)

const CORAL_SHEET := preload("res://assets/enemies/boss/salchichaboss_coral_energia.png")
const SHOOTER_SCENE := preload("res://player/character_components/shooter.tscn")
const ENEMY_PROJECTILE := preload("res://player/projectile/enemyProjectile/enemy_eye_projectile.tres")

enum Brain { INACTIVE, CHASE, WINDUP, ACT, RECOVER, TRANSITION, DEAD }

var is_dying = false
var direction = "left"
var target_position: Vector2

func _ready() -> void:
	health.health_empty.connect(_on_health_empty)
	if definition != null:
		_brain_setup()
	
	hurt_box.health = health
	hurt_box.damaged.connect(_on_damaged)
	hurt_box.can_be_hurt = definition == null  # com definicao o chefe so leva dano depois de activate()
	
	tracking_timer.connect("timeout", _on_tracking_timer_timeout)
	attack_timer.connect("timeout", _on_attack_timer_timeout)
	add_to_group("enemies")
	_audio_setup()
	
	#gambiarra
	if lilia_message != null:
		lilia_message.visible = false
	if pickable_card_2 != null:
		pickable_card_2.visible = false
	
func can_update_char() -> bool:
	
	if target == null:
		return false
		
	if global_position.distance_to(target.global_position) > 300:
		return false
		
	if is_dying || animation_player.current_animation.begins_with("attack") || animation_player.current_animation.begins_with("hit"): 
		return false
	
	if animation_player.current_animation.begins_with("super_attack"): 
		return false
		
	return true

func _physics_process(_delta: float) -> void:
	
	if definition != null:
		_brain_physics(_delta)
		return
	if target == null:
		target = Globals.player
		
	if animation_player.current_animation.begins_with("spin_attack") or animation_player.current_animation.begins_with("super_attack"):
		hurt_box.can_be_hurt = false
	else:
		hurt_box.can_be_hurt = true
	
	if can_update_char() == false:
		return	
	
	var angle = atan2(velocity.y, velocity.x) # angle in [-PI, PI]
	if velocity.length() > 0:
		if abs(angle) < 0.25 * PI:
			direction = "right"
		elif abs(angle) > 0.75 * PI:
			direction = "left"
			
	if global_position.distance_to(target.global_position) > 24 || animation_player.current_animation.begins_with("spin_attack"):
		#too far from player, keep walking
		var next_path_position = navigation_agent_2d.get_next_path_position()
		var current_position = global_position
		velocity = current_position.direction_to(next_path_position) * speed
		move_and_slide()
	else:
		#close enough to attack
		_on_attack_timer_timeout() #run first attack as soon is close
		velocity = Vector2(0,0)
		
	var animation_type = "walk_"
	if velocity.length() <= 0:
		animation_type = "idle_"

	if not animation_player.current_animation.begins_with("spin_attack"):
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

func create_void_tectacles():
	if definition != null:
		_brain_tentacle_pulse()  # chamado pelos 13 pulsos da animacao super_attack: o cerebro decide e avisa
		return
	var radius = 500
	var angle = randf_range(0, PI * 2)
	var distance = randf_range(0, radius)
	var offset = Vector2(cos(angle), sin(angle)) * distance
	var tentacle_position =  global_position + offset
	
	var new_void_tentacles = VOID_TENTACLES.instantiate()
	new_void_tentacles.global_position = tentacle_position
	get_parent().add_child(new_void_tentacles)

func super_attack():
	pass

func update_target():
	target = Globals.player

func _on_damaged() -> void:
	if is_dying: return
	if definition != null:
		_brain_hit_flash()
		return
	animation_player.play("hit_" + direction)

func _on_health_empty():
	if definition != null:
		_brain_defeat()
		return
	is_dying = true
	GlobalAudio.cue(&"boss.death", self)
	
	attack_timer.stop()
	animation_player.play("death")
	
	if lilia_message != null:
		lilia_message.visible = true
	if pickable_card_2 != null:
		pickable_card_2.visible = true

func _on_animation_player_animation_finished(anim_name: StringName) -> void:
	if definition != null:
		_brain_animation_finished(anim_name)
		return
	if anim_name == "death":
		queue_free()

func _on_attack_timer_timeout() -> void:
	
	if definition != null: return
	if is_dying: 
		return
	
	if animation_player.current_animation.contains("attack"):
		return
	
	var attack_dice = randi_range(1, 10)
	
	if attack_dice >= 1 and attack_dice <= 3: #has 30% of change to run the spin attack
		animation_player.play("spin_attack")
	elif attack_dice >= 4 and attack_dice <= 5:  #has 20% of change to run the super attack
		animation_player.play("super_attack")
	elif global_position.distance_to(target.global_position) <= 24:
		target_position = target.global_position
		animation_player.play("attack_" + direction)
		
func _on_tracking_timer_timeout() -> void:
	if definition != null: return
	if target != null:
		follow_player()


# ==== Sprint 11: audio do chefe (eventos em audio/events; aqui so os gatilhos) ==========================
## Golpes (janela das hitboxes), passos graves e morte do legado. O som do cerebro novo esta nos proprios pontos
## (_begin_windup, _fire_fan, _brain_defeat).
func _audio_setup() -> void:
	($MeleeCollisionBox as MeleeCollisionBox).swing_started.connect(
		func() -> void: GlobalAudio.cue(&"boss.slam", self)
	)
	($SpinMeleeCollisionBox as MeleeCollisionBox).swing_started.connect(
		func() -> void: GlobalAudio.cue(&"boss.slam", self, {"pitch": 1.08})
	)
	var steps := PlayerAudio.new()
	steps.name = "BossAudio"
	steps.body = self
	steps.footstep_event = &"monster.footstep"
	steps.footstep_opts = {"pitch": 0.78, "volume_db": 4.0}
	add_child(steps)


# ==== Sprint 10: cerebro do confronto (so com `definition`) =====================================================
# Maquina de estados: INACTIVE (ate o BossEncounter chamar activate) -> CHASE -> WINDUP (antecipacao legivel) -> ACT ->
# RECOVER, com TRANSITION nos limiares de vida e DEAD. Nenhum numero esta aqui: tudo vem do BossDefinition.

var brain := Brain.INACTIVE
var phase := 1
var attack_id: StringName = &""
var attack_counts := {}
var tentacles_spawned := 0
var windups_started := 0
var last_windup_seconds := 0.0
var _clock := 0.0
var _gap := 0.0
var _pulse := 0
var _charge_dir := Vector2.RIGHT
var _charge_left := 0.0
var _fan_left := 0
var _fan_timer := 0.0
var _telegraph_line: Line2D
var _shooter: Shooter
var _rng := RandomNumberGenerator.new()
var _flash_tween: Tween
var _invulnerable := false


func _brain_setup() -> void:
	sprite_2d.texture = CORAL_SHEET  # arte aprovada: mesmos indices, alfa identico ao sheet original
	health.max_health = definition.max_health
	health.current_health = definition.max_health
	speed = definition.walk_speed
	$MeleeCollisionBox.damage_amount = definition.melee_damage
	$SpinMeleeCollisionBox.damage_amount = definition.charge_damage
	_rng.seed = 1010
	_invulnerable = true  # apresentacao: ate activate()
	tracking_timer.stop()
	attack_timer.stop()
	_shooter = SHOOTER_SCENE.instantiate() as Shooter
	_shooter.collision_layer = 512
	_shooter.collision_mask = 108
	_shooter.projectile_config = ENEMY_PROJECTILE
	_shooter.projectile_speed = definition.fan_speed
	_shooter.projectile_scale = 1
	_shooter.damage_override = definition.fan_damage
	_shooter.source = self
	add_child(_shooter)
	_telegraph_line = Line2D.new()
	_telegraph_line.width = 42.0
	_telegraph_line.default_color = Color(1.0, 0.25, 0.2, 0.0)
	_telegraph_line.top_level = true
	_telegraph_line.z_index = -1
	add_child(_telegraph_line)


## O BossEncounter liga o chefe depois da apresentacao.
func activate() -> void:
	if definition == null or brain != Brain.INACTIVE:
		return
	if target == null or not is_instance_valid(target):
		target = Globals.player
	_invulnerable = false
	hurt_box.can_be_hurt = true
	brain = Brain.CHASE
	_gap = 1.0


## posicao do alvo (Node2D); o alvo e tipado Node por heranca do chefe legado
func _tp() -> Vector2:
	return (target as Node2D).global_position if target is Node2D else global_position


func brain_name() -> String:
	return String(Brain.keys()[brain]).to_lower()


func health_fraction() -> float:
	return float(health.current_health) / maxf(float(health.max_health), 1.0)


func _face_target() -> void:
	if target != null and is_instance_valid(target):
		direction = "right" if _tp().x >= global_position.x else "left"


func _set_vulnerable(value: bool) -> void:
	hurt_box.can_be_hurt = value and not _invulnerable


func _brain_physics(delta: float) -> void:
	_clock += delta
	if target == null or not is_instance_valid(target):
		target = Globals.player
	if brain == Brain.INACTIVE or brain == Brain.DEAD or target == null:
		return
	_set_vulnerable(not animation_player.current_animation.begins_with("super_attack"))
	match brain:
		Brain.CHASE:
			_brain_chase(delta)
		Brain.WINDUP:
			_brain_windup(delta)
		Brain.ACT:
			_brain_act(delta)
		Brain.RECOVER:
			_gap -= delta
			velocity = Vector2.ZERO
			animation_player.play("idle_" + direction)
			if _gap <= 0.0:
				_check_phase_then(Brain.CHASE, definition.gap_for(phase))
		Brain.TRANSITION:
			_gap -= delta
			velocity = Vector2.ZERO
			if _gap <= 0.0:
				_invulnerable = false
				brain = Brain.CHASE
				_gap = 0.8


func _check_phase_then(next: Brain, gap: float) -> void:
	var wanted := definition.phase_for(health_fraction())
	if wanted > phase:
		phase = wanted
		_start_transition()
		return
	brain = next
	_gap = gap


func _start_transition() -> void:
	brain = Brain.TRANSITION
	_gap = definition.transition_seconds
	_invulnerable = true  # o rugido nao leva dano: sem "queimar" a fase seguinte
	velocity = Vector2.ZERO
	_face_target()
	animation_player.play("idle_" + direction)
	telegraph.emit(&"phase", _gap)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.7, 1.7), _gap * 0.35)
	tween.tween_property(self, "scale", Vector2(1.5, 1.5), _gap * 0.65)
	_flash(Color(1.0, 0.5, 0.35), _gap)
	phase_changed.emit(phase)


func _brain_chase(delta: float) -> void:
	_face_target()
	var to_target := _tp() - global_position
	if to_target.length() > definition.melee_range * 0.8:
		velocity = to_target.normalized() * definition.walk_speed
		move_and_slide()
		animation_player.play("walk_" + direction)
	else:
		velocity = Vector2.ZERO
		animation_player.play("idle_" + direction)
	_gap -= delta
	if _gap <= 0.0:
		var wanted := definition.phase_for(health_fraction())
		if wanted > phase:
			phase = wanted
			_start_transition()
			return
		_pick_attack(to_target.length())


func _pick_attack(distance: float) -> void:
	var pool := definition.attacks_for(phase)
	var options: Array[StringName] = []
	for id in pool:
		if id == &"melee" and distance > definition.melee_range * 1.6:
			continue  # golpe fisico so de perto
		options.append(id)
	if options.is_empty():
		_gap = 0.3
		return
	attack_id = options[_rng.randi() % options.size()]
	attack_counts[attack_id] = int(attack_counts.get(attack_id, 0)) + 1
	_begin_windup()


## Gancho de playtest/cenarios/testes (DEBUG): comeca um ataque ja (so entre ataques). false = ocupado ou inativo.
func force_attack(id: StringName) -> bool:
	if definition == null or (brain != Brain.CHASE and brain != Brain.RECOVER):
		return false
	attack_id = id
	attack_counts[id] = int(attack_counts.get(id, 0)) + 1
	_begin_windup()
	return true


func _begin_windup() -> void:
	brain = Brain.WINDUP
	windups_started += 1
	var heavy := attack_id == &"charge" or attack_id == &"tentacles"
	GlobalAudio.cue(&"boss.charge", self, {"volume_db": 0.0 if heavy else -3.0})
	velocity = Vector2.ZERO
	_face_target()
	animation_player.play("idle_" + direction)
	match attack_id:
		&"melee":
			_gap = definition.melee_windup
			_flash(Color(1.0, 0.45, 0.3), _gap)
		&"charge":
			_gap = definition.charge_windup
			_charge_dir = (_tp() - global_position).normalized()
			_show_charge_line(_gap)
			_flash(Color(1.0, 0.35, 0.25), _gap)
		&"fan":
			_gap = definition.fan_windup
			_flash(Color(1.0, 0.8, 0.4), _gap)
		&"tentacles":
			_gap = 0.7  # reunir energia; as maos aparecem na animacao e cada tentaculo ainda tem o seu aviso de chao
			_flash(Color(0.9, 0.6, 1.0), _gap)
	last_windup_seconds = _gap
	telegraph.emit(attack_id, _gap)


func _brain_windup(delta: float) -> void:
	_gap -= delta
	if attack_id == &"charge":
		_charge_dir = _charge_dir  # a direcao fica TRAVADA no inicio: o jogador sai da linha e a investida erra
	if _gap > 0.0:
		return
	_begin_act()


func _begin_act() -> void:
	brain = Brain.ACT
	match attack_id:
		&"melee":
			_gap = 0.45
			animation_player.play("attack_" + direction)
		&"charge":
			_charge_left = definition.charge_distance / definition.charge_speed
			_gap = _charge_left
			$SpinMeleeCollisionBox.monitoring = true
			$SpinMeleeCollisionBox.monitorable = true
			_hide_charge_line()
		&"fan":
			_fan_left = definition.fan_volleys
			_fan_timer = 0.0
		&"tentacles":
			_pulse = 0
			var hands := BossHands.new()
			hands.setup(sprite_2d)
			sprite_2d.add_child(hands)
			animation_player.play("super_attack")  # 3 s; os pulsos chamam create_void_tectacles


func _brain_act(delta: float) -> void:
	match attack_id:
		&"melee":
			_gap -= delta
			if _gap <= 0.0:
				_end_attack(0.5)
		&"charge":
			_charge_left -= delta
			velocity = _charge_dir * definition.charge_speed
			move_and_slide()
			animation_player.play("walk_" + ("right" if _charge_dir.x >= 0.0 else "left"), -1, 2.0)
			if _charge_left <= 0.0:
				$SpinMeleeCollisionBox.set_deferred("monitoring", false)
				$SpinMeleeCollisionBox.set_deferred("monitorable", false)
				velocity = Vector2.ZERO
				_end_attack(definition.charge_recover)
		&"fan":
			_fan_timer -= delta
			if _fan_timer <= 0.0:
				if _fan_left <= 0:
					_end_attack(0.5)
					return
				_fire_fan()
				_fan_left -= 1
				_fan_timer = definition.fan_volley_gap
		&"tentacles":
			velocity = Vector2.ZERO  # termina em _brain_animation_finished


func _end_attack(recover: float) -> void:
	attack_id = &""
	brain = Brain.RECOVER
	_gap = recover


func _brain_animation_finished(anim_name: StringName) -> void:
	if anim_name == "super_attack" and brain == Brain.ACT:
		_end_attack(0.6)
	elif anim_name == "death" and brain == Brain.DEAD:
		defeated.emit()  # o corpo fica; o BossEncounter conduz purificacao e integracao


func _fire_fan() -> void:
	_face_target()
	var base := (_tp() - global_position).angle()
	var count := definition.fan_count
	var spread := deg_to_rad(definition.fan_spread_degrees)
	var origin := global_position + Vector2(0, -34)
	for i in count:
		var t := 0.0 if count == 1 else float(i) / float(count - 1) - 0.5
		var dir := Vector2.from_angle(base + t * spread)
		_shooter.shoot_vector(origin, dir, 1)
		if i == 0:
			GlobalAudio.cue(&"enemy.cast", self, {"volume_db": 3.0, "pitch": 0.9})  # 1 som por salva
		if is_instance_valid(_shooter.last_projectile):
			_shooter.last_projectile.add_to_group("boss_hostile")


## Um dos 13 pulsos do super_attack. Cada tentaculo so existe depois do SEU aviso de chao (sem dano antes dele).
func _brain_tentacle_pulse() -> void:
	_pulse += 1
	if brain != Brain.ACT or _pulse % definition.nth_for(phase) != 0:
		return
	var where := global_position
	if _rng.randf() < definition.tentacle_aim_chance and target != null:
		where = _tp()
	else:
		var angle := _rng.randf_range(0.0, TAU)
		where = global_position + Vector2.from_angle(angle) * _rng.randf_range(60.0, definition.tentacle_radius)
	spawn_tentacle_at(where)


## Aviso de chao -> (tentaculo). Publico: os testes e o playtest o usam direto.
func spawn_tentacle_at(where: Vector2) -> BossWarning:
	var warning := BossWarning.new()
	warning.duration = definition.tentacle_warning
	warning.position = where
	warning.on_done = _emerge_tentacle.bind(where)
	get_parent().add_child(warning)
	return warning


func _emerge_tentacle(where: Vector2) -> void:
	if brain == Brain.DEAD or not is_inside_tree():
		return
	var tentacle := VOID_TENTACLES.instantiate()
	tentacle.damage_amount = definition.tentacle_damage
	tentacle.safe_start = true
	tentacle.position = where
	tentacle.add_to_group("boss_hostile")
	tentacles_spawned += 1
	get_parent().add_child(tentacle)


func _show_charge_line(seconds: float) -> void:
	_telegraph_line.clear_points()
	var start := global_position + Vector2(0, -20)
	_telegraph_line.add_point(start)
	_telegraph_line.add_point(start + _charge_dir * definition.charge_distance)
	var tween := create_tween()
	tween.tween_property(_telegraph_line, "default_color:a", 0.55, seconds)


func _hide_charge_line() -> void:
	_telegraph_line.default_color.a = 0.0
	_telegraph_line.clear_points()


func _flash(color: Color, seconds: float) -> void:
	if _flash_tween != null:
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.set_loops(maxi(int(seconds / 0.2), 1))
	_flash_tween.tween_property(sprite_2d, "modulate", color, 0.1)
	_flash_tween.tween_property(sprite_2d, "modulate", Color.WHITE, 0.1)
	_flash_tween.finished.connect(func() -> void: sprite_2d.modulate = Color.WHITE)


func _brain_hit_flash() -> void:
	var tween := create_tween()
	sprite_2d.modulate = Color(2.0, 2.0, 2.0)
	tween.tween_property(sprite_2d, "modulate", Color.WHITE, 0.12)


## Derrota: tudo hostil cessa (ataques, projeteis, avisos, tentaculos); o corpo toca `death` e avisa o encontro.
func _brain_defeat() -> void:
	if brain == Brain.DEAD:
		return
	brain = Brain.DEAD
	GlobalAudio.cue(&"boss.death", self)
	is_dying = true
	velocity = Vector2.ZERO
	attack_id = &""
	_invulnerable = true
	hurt_box.can_be_hurt = false
	if _flash_tween != null:
		_flash_tween.kill()
	sprite_2d.modulate = Color.WHITE
	_hide_charge_line()
	$SpinMeleeCollisionBox.set_deferred("monitoring", false)
	$MeleeCollisionBox.set_deferred("monitoring", false)
	clear_hostiles(get_tree())
	animation_player.play("death")
	defeat_started.emit()


## Remove avisos, tentaculos e projeteis do chefe (todos entram no grupo "boss_hostile").
static func clear_hostiles(tree: SceneTree) -> int:
	var count := 0
	for node in tree.get_nodes_in_group("boss_hostile"):
		node.queue_free()
		count += 1
	return count
