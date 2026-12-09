class_name EnemyXama
extends CharacterBody2D
## Sprint 09B: Xama, inimigo especialista de SUPORTE. Nao causa dano: encanta aliados proximos (EnemyBuffs) para
## o jogador
## priorizar alvos. Todos os numeros vem do EnemyDefinition (`enemies/defs/xama_t1.tres`): raio, bonus, duracao,
## cooldown,
## distancia que tenta manter, tempo maximo de recuo... A IA e simples e sem fuga infinita: recua no maximo
## `retreat_seconds`, depois PARA (`hold_seconds`) e fica acessivel; encurralado, tambem para.
## Arte: atlas V02.2 (o orbe ja esta no atlas: nada de orbe em runtime). Liberacao no quadro `support_cast_frame`.

signal cast_started(targets: Array)
## reservado para audio/efeitos futuros: o encantamento acabou de ser aplicado em `targets`
signal cast_released(targets: Array)
signal died

enum State { IDLE, MOVE, CAST, HIT, HOLD, DYING }

const DEFINITION_ID := &"xama_t1"
const THINK_SECONDS := 0.3
const INITIAL_DELAY := 1.2
## so reconjura num aliado cujo efeito esta acabando (nao desperdiça a espera de 8 s)
const RENEW_THRESHOLD := 1.5
const WALL_MASK := 8
const STUCK_SECONDS := 1.0
const STUCK_PIXELS := 3.0
const ARRIVE_DISTANCE := 6.0

@export var target: Node
@export var speed := 32
## o Xama so age (move/conjura) com o jogador a esta distancia (px), como os outros inimigos
@export var tracking_distance := 400
@export var definition: EnemyDefinition

var is_dying := false
var direction := "down"
var state := State.IDLE
var cooldown_left := INITIAL_DELAY
var cast_count := 0
var last_cast_targets: Array[Node] = []
var hold_left := 0.0

var _released := false
var _think_left := 0.0
var _goal := Vector2.ZERO
var _has_goal := false
var _fleeing := false
var _retreat_time := 0.0
var _anchor := Vector2.ZERO
var _stuck_clock := 0.0
var _stuck_from := Vector2.ZERO
var _debug_freeze := false
var _light_energy := 0.35
var _ring: SupportRing

@onready var animated: AnimatedSprite2D = $AnimatedSprite2D
@onready var hurt_box: HurtBox = $HurtBox
@onready var hit_box: CollisionShape2D = $HitBox
@onready var health: Health = $Health
@onready var health_bar: HBoxContainer = $HealthBar
@onready var navigation_agent: NavigationAgent2D = $NavigationAgent2D
@onready var light: PointLight2D = $PointLight2D


func _ready() -> void:
	if definition == null:
		definition = EnemyCatalog.get_def(DEFINITION_ID)
	definition.apply(self)
	health.health_empty.connect(_on_health_empty)
	health_bar.health = health
	hurt_box.health = health
	hurt_box.damaged.connect(_on_damaged)
	hurt_box.can_be_hurt = true
	animated.frame_changed.connect(_on_frame_changed)
	animated.animation_finished.connect(_on_animation_finished)
	_light_energy = light.energy
	_ring = SupportRing.new()
	_ring.name = "SupportRing"
	_ring.radius = definition.support_radius
	_ring.color = definition.support_color
	add_child(_ring)
	_anchor = global_position
	_stuck_from = global_position
	add_to_group("enemies")
	add_to_group("xama")
	_play("idle")


# ---- IA --------------------------------------------------------------------------------------------------------------


func _physics_process(delta: float) -> void:
	if is_dying or _debug_freeze:
		return
	if target == null:
		target = Globals.player
	cooldown_left = maxf(cooldown_left - delta, 0.0)
	if state == State.CAST or state == State.HIT:
		velocity = Vector2.ZERO
		return
	if state == State.HOLD:
		hold_left -= delta
		if hold_left <= 0.0:
			state = State.IDLE
	_think_left -= delta
	if _think_left <= 0.0:
		_think_left = THINK_SECONDS
		_think()
	if state == State.CAST:
		return  # _think acabou de iniciar a conjuracao: nao deixar o "idle" abaixo sobrescrever a animacao de ataque
	if state == State.MOVE:
		_move(delta)
	else:
		velocity = Vector2.ZERO
		_face_player()
		_play("idle")


func _think() -> void:
	if target == null:
		return
	var player_pos := (target as Node2D).global_position
	if global_position.distance_to(player_pos) > tracking_distance:
		_stop()
		return
	var allies := _allies()
	if cooldown_left <= 0.0:
		var eligible := _eligible(allies, true)
		if not eligible.is_empty():
			_start_cast(eligible)
			return
	_fleeing = global_position.distance_to(player_pos) < definition.keep_distance
	if state == State.HOLD:
		return
	var ally_points: Array[Vector2] = []
	for ally in allies:
		ally_points.append(ally.global_position)
	var candidates := candidates_around(global_position, _anchor, [24.0, 56.0, 96.0], 12)
	var best := pick_position(candidates, global_position, ally_points, player_pos, _params(), _reachable)
	var gain := (
		score_position(best, global_position, ally_points, player_pos, _params())
		- score_position(global_position, global_position, ally_points, player_pos, _params())
	)
	if gain > 2.0 and best.distance_to(global_position) > ARRIVE_DISTANCE:
		_set_goal(best)
	else:
		_stop()


func _params() -> Dictionary:
	return {
		"radius": definition.support_radius,
		"keep": definition.keep_distance,
		"anchor": _anchor,
		"leash": definition.leash_radius,
	}


func _set_goal(point: Vector2) -> void:
	_goal = point
	_has_goal = true
	navigation_agent.target_position = point
	state = State.MOVE


func _stop() -> void:
	_has_goal = false
	_fleeing = false
	_retreat_time = 0.0
	if state == State.MOVE:
		state = State.IDLE


func _enter_hold() -> void:
	_stop()
	state = State.HOLD
	hold_left = definition.hold_seconds


func _move(delta: float) -> void:
	if not _has_goal or global_position.distance_to(_goal) <= ARRIVE_DISTANCE:
		_stop()
		return
	var next := _goal if _map_is_empty() else navigation_agent.get_next_path_position()
	velocity = global_position.direction_to(next) * float(speed)
	_face(velocity)
	_play("walk")
	move_and_slide()
	# sem fuga infinita: recuo limitado e deteccao de "preso" -> para e fica acessivel
	if _fleeing:
		_retreat_time += delta
		if _retreat_time >= definition.retreat_seconds:
			_enter_hold()
			return
	_stuck_clock += delta
	if _stuck_clock >= STUCK_SECONDS:
		if global_position.distance_to(_stuck_from) < STUCK_PIXELS:
			_enter_hold()
		_stuck_clock = 0.0
		_stuck_from = global_position


func _map_is_empty() -> bool:
	return NavigationServer2D.map_get_regions(get_world_2d().navigation_map).is_empty()


## ponto utilizavel: sem parede no caminho reto e (se o mapa tem malha) sobre a malha navegavel
func _reachable(point: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position, point, WALL_MASK)
	if not get_world_2d().direct_space_state.intersect_ray(query).is_empty():
		return false
	if _map_is_empty():
		return true
	var map := get_world_2d().navigation_map
	return NavigationServer2D.map_get_closest_point(map, point).distance_to(point) < 10.0


## inimigos que podem ser encantados: do grupo "enemies", vivos, que nao sao Xamas (nao se fortalecem entre si)
func _allies() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for node in get_tree().get_nodes_in_group("enemies"):
		if node == self or node.is_in_group("xama") or not (node is Node2D) or not is_instance_valid(node):
			continue
		if bool(node.get("is_dying")):
			continue
		out.append(node as Node2D)
	return out


## aliados dentro do raio; com `needs_renewal`, so os que ainda nao tem o efeito ou o tem acabando
func _eligible(allies: Array[Node2D], needs_renewal: bool) -> Array[Node2D]:
	var out: Array[Node2D] = []
	var effect := definition.make_buff_spec().id
	for ally in allies:
		if ally.global_position.distance_to(global_position) > definition.support_radius:
			continue
		if needs_renewal:
			var buffs := EnemyBuffs.of(ally)
			if buffs != null and buffs.remaining(effect) > RENEW_THRESHOLD:
				continue
		out.append(ally)
	return out


# ---- escolha de posicao (funcoes puras, testaveis) -------------------------------------------------------------------


static func candidates_around(origin: Vector2, anchor: Vector2, radii: Array, count: int) -> Array[Vector2]:
	var out: Array[Vector2] = [origin, anchor]
	for radius: float in radii:
		for i in count:
			out.append(origin + Vector2.from_angle(TAU * float(i) / float(count)) * radius)
	return out


## Pontuacao de uma posicao: cobrir aliados no raio, chegar perto de aliados, manter distancia do jogador, nao sair da
## coleira quando esta sozinho e nao andar a toa. `p`: radius, keep, anchor, leash.
static func score_position(
	point: Vector2, from: Vector2, allies: Array[Vector2], player: Vector2, p: Dictionary
) -> float:
	var score := 0.0
	var nearest := INF
	for ally in allies:
		var d := point.distance_to(ally)
		nearest = minf(nearest, d)
		if d <= float(p["radius"]) * 0.85:
			score += 10.0
	if allies.is_empty():
		score -= maxf(point.distance_to(p["anchor"]) - float(p["leash"]), 0.0) / 4.0
	else:
		score -= nearest / 40.0
	var keep := float(p["keep"])
	var d_player := point.distance_to(player)
	if keep > 0.0:
		score += clampf(d_player / keep, 0.0, 1.0) * 8.0
		if d_player < keep * 0.5:
			score -= 20.0
	score -= point.distance_to(from) / 60.0
	return score


static func pick_position(
	candidates: Array[Vector2], from: Vector2, allies: Array[Vector2], player: Vector2, p: Dictionary, is_ok: Callable
) -> Vector2:
	var best := from
	var best_score := score_position(from, from, allies, player, p)
	for point in candidates:
		if point != from and not is_ok.call(point):
			continue
		var s := score_position(point, from, allies, player, p)
		if s > best_score:
			best_score = s
			best = point
	return best


# ---- conjuracao ------------------------------------------------------------------------------------------------------


func _start_cast(eligible: Array[Node2D]) -> void:
	state = State.CAST
	_released = false
	_has_goal = false
	velocity = Vector2.ZERO
	var nearest := eligible[0]
	for ally in eligible:
		if ally.global_position.distance_to(global_position) < nearest.global_position.distance_to(global_position):
			nearest = ally
	_face(nearest.global_position - global_position)
	animated.play("attack_" + direction)
	_ring.begin()
	var tween := create_tween()
	tween.tween_property(light, "energy", _light_energy * 2.5, 0.4)
	cast_started.emit(eligible)


func _on_frame_changed() -> void:
	if state != State.CAST or not String(animated.animation).begins_with("attack"):
		return
	_ring.progress = clampf(float(animated.frame) / float(maxi(definition.support_cast_frame, 1)), 0.0, 1.0)
	if animated.frame >= definition.support_cast_frame and not _released:
		_release()


## Libera o encantamento UMA vez por conjuracao, em todos os aliados que ainda estao no raio e vivos.
func _release() -> void:
	_released = true
	var spec := definition.make_buff_spec()
	var targets := _eligible(_allies(), false)
	for ally in targets:
		EnemyBuffs.ensure(ally).apply(spec, self)
		_spawn_link(ally, spec.color)
	last_cast_targets = []
	for ally in targets:
		last_cast_targets.append(ally)
	cast_count += 1
	cooldown_left = definition.support_cooldown if not targets.is_empty() else 1.0
	_ring.release()
	CombatFx.burst(get_parent(), global_position + Vector2(0, -26), spec.color, Vector2.UP, 8, 55.0, 0.3, 80.0)
	var tween := create_tween()
	tween.tween_property(light, "energy", _light_energy, 0.3)
	cast_released.emit(targets)


## clarao curto do orbe ate cada aliado encantado (0.25 s): mostra QUEM recebeu sem deixar linhas na tela
func _spawn_link(ally: Node2D, color: Color) -> void:
	var line := Line2D.new()
	line.width = 1.0
	line.default_color = color
	line.z_index = 10
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	line.material = unshaded
	line.add_point(Vector2.ZERO)
	line.add_point(ally.global_position - (global_position + Vector2(0, -26)))
	get_parent().add_child(line)
	line.global_position = global_position + Vector2(0, -26)
	var tween := line.create_tween()
	tween.tween_property(line, "modulate:a", 0.0, 0.25)
	tween.tween_callback(line.queue_free)


# ---- vida, animacao, morte -------------------------------------------------------------------------------------------


func _on_damaged() -> void:
	if is_dying:
		return
	CombatFx.hit_flash(animated)
	if state == State.CAST:
		return  # a conjuracao nao e cancelada por dano: so a morte a interrompe
	state = State.HIT
	_has_goal = false
	animated.play("hit_" + direction)


## Morte: a conjuracao em curso (se ainda nao liberou) nunca sai e os encantamentos que SO ele sustentava
## terminam agora.
func _on_health_empty() -> void:
	if is_dying:
		return
	is_dying = true
	state = State.DYING
	_released = true
	_ring.hide_now()
	hurt_box.set_deferred("monitoring", false)
	hurt_box.set_deferred("monitorable", false)
	hit_box.set_deferred("disabled", true)
	for node in get_tree().get_nodes_in_group("enemies"):
		var buffs := EnemyBuffs.of(node)
		if buffs != null:
			buffs.remove_source(self)
	light.energy = _light_energy
	animated.play("death")
	died.emit()


func _on_animation_finished() -> void:
	var anim := String(animated.animation)
	if anim == "death":
		queue_free()  # so depois de a animacao de morte terminar
	elif anim.begins_with("attack"):
		state = State.IDLE
	elif anim.begins_with("hit") and state == State.HIT:
		state = State.IDLE


func _face(vector: Vector2) -> void:
	if vector.length() < 0.01:
		return
	var angle := vector.angle()
	if absf(angle) < 0.25 * PI:
		direction = "right"
	elif absf(angle) > 0.75 * PI:
		direction = "left"
	elif angle > 0.0:
		direction = "down"
	else:
		direction = "up"


func _face_player() -> void:
	if target != null and state != State.CAST:
		_face((target as Node2D).global_position - global_position)


func _play(prefix: String) -> void:
	var anim := "%s_%s" % [prefix, direction]
	if animated.animation != anim or not animated.is_playing():
		animated.play(anim)


## Encontros (Sprint 09C): sobrou so o Xama (sem aliados nem ataque). Muda a ancora para perto do jogador e sai do
## recuo/espera, para ele ficar ao alcance em vez de obrigar uma cacada pelo mapa. Nao muda nenhum atributo.
func rally_to(point: Vector2) -> void:
	_anchor = point
	hold_left = 0.0
	if state == State.HOLD:
		state = State.IDLE


## cenarios/playtest: libera a recarga para a proxima conjuracao acontecer ja
func force_cast_ready() -> void:
	cooldown_left = 0.0


## cenarios/testes: congela a IA e toca "<estado>_<direcao>" (idle, walk, attack, hit) ou "death"
func debug_play(anim_name: String, face: String = "") -> void:
	_debug_freeze = true
	if face != "":
		direction = face
	animated.play(anim_name if anim_name == "death" else "%s_%s" % [anim_name, direction])


## Anel do raio de influencia: so aparece durante a conjuracao (cresce ate a liberacao e some), nunca fica na arena.
class SupportRing:
	extends Node2D

	var radius := 128.0
	var color := Color(0.45, 1.0, 0.55)
	var progress := 0.0
	var _alpha := 0.0

	func _ready() -> void:
		z_index = -1

	func begin() -> void:
		progress = 0.0
		_alpha = 1.0
		queue_redraw()

	func release() -> void:
		var tween := create_tween()
		tween.tween_property(self, "_alpha", 0.0, 0.25)
		tween.parallel().tween_property(self, "progress", 1.0, 0.0)

	func hide_now() -> void:
		_alpha = 0.0
		queue_redraw()

	func _process(_delta: float) -> void:
		if _alpha > 0.0:
			queue_redraw()

	func _draw() -> void:
		if _alpha <= 0.0:
			return
		# arco tracejado (1 px) cuja intensidade sobe com a carga: "preparando" sem poluir a arena
		var segments := 48
		var alpha := (0.15 + 0.4 * progress) * _alpha
		for i in segments:
			if i % 2 == 0:
				var a0 := TAU * float(i) / float(segments)
				draw_arc(Vector2.ZERO, radius, a0, a0 + TAU / float(segments), 3, Color(color, alpha), 1.0)
