class_name EncounterController
extends Node2D
## Controla UM encontro finito de uma regiao (Sprint 09C): READY -> ACTIVE -> CLEARED, por id e por run.
## Orcamento e limite simultaneo vem do EncounterDefinition; a contabilidade e do EncounterPlan (testado sem cena).
## Nunca ha spawn infinito: concluido = orcamento esgotado + zero vivos + zero pendentes. Depois de limpo, nada
## reaparece
## nesta run (o estado vive em RunState.world). O controlador NAO cria inimigos legados nem mexe nos que a cena ja
## tinha.

signal state_changed(state: int)
signal enemy_spawned(enemy: Node, enemy_id: String)
signal enemy_defeated(enemy_id: String)
signal cleared
signal reward_granted(text: String)

const WALL_MASK := 28 | 4096  # camadas fisicas dos tiles de parede/borda (mainTileAsset)
const CONVERGE_DISTANCE := 2400  # alcance de perseguicao dentro da arena: ninguem fica parado sem ver o jogador
const NAV_TOLERANCE := 24.0
const PLAYER_CLEARANCE := 40.0
const SUPPORT_STUCK_SECONDS := 6.0

var definition: EncounterDefinition
var plan: EncounterPlan
var state: WorldState.Encounter = WorldState.Encounter.READY
var spawn_points: Array[Vector2] = []
var player: Node2D
var enemies_parent: Node
var world: WorldState
## Mundo/limites da arena em coordenadas globais (inimigos fora dela voltam ao ponto de spawn mais proximo)
var arena_rect := Rect2()
var enemies: Array[Node] = []
var reward_text := ""

var _clock := 0.0
var _next_spawn_at := 0.0
var _reservations: Array[Dictionary] = []  # {"id", "position", "left", "ring"}
var _rng := RandomNumberGenerator.new()
var _support_alone := 0.0
var _activation_left := -1.0
## RC2 ambient mode: standing population + seeded extra waves instead of a trigger
var ambient := false
var _ambient_wait := -1  # physics frames until the navigation map is ready and the initial population is placed
var _next_wave_at := 0.0
var _initial_left := 0
## > 0: the standing population never exceeds this many (open world: the rest arrives in waves)
var standing_cap := 0


## Liga o encontro a cena. Devolve false (e nao faz nada) se a definicao nao existe ou e invalida.
func setup(def: EncounterDefinition, run_world: WorldState, points: Array[Vector2], who: Node2D, parent: Node) -> bool:
	if def == null or not def.problems().is_empty():
		push_warning("EncounterController: definicao invalida (%s)" % (def.id if def != null else "null"))
		return false
	definition = def
	world = run_world
	spawn_points = points
	player = who
	enemies_parent = parent
	plan = EncounterPlan.new(def)
	_rng.seed = def.seed_value
	state = world.state_of(def.id)
	if state == WorldState.Encounter.ACTIVE:
		# saiu no meio (morte, debug ou, desde a RC2, simplesmente foi explorar outro lugar): volta a READY; o que ja foi
		# abatido continua abatido (orcamento restante), nunca duplica orcamento nem recompensa
		state = WorldState.Encounter.READY
		world.set_state(def.id, state)
	var progress: Variant = world.entry(def.id).get("killed_by_id", {})
	if progress is Dictionary and not (progress as Dictionary).is_empty() and state != WorldState.Encounter.CLEARED:
		plan.apply_progress(progress)
	return true


func is_cleared() -> bool:
	return state == WorldState.Encounter.CLEARED


## Ativa o encontro (gatilho da regiao ou manual). So age uma vez e so em READY.
func activate() -> bool:
	if state != WorldState.Encounter.READY or plan == null:
		return false
	_activation_left = definition.activation_delay
	_set_state(WorldState.Encounter.ACTIVE)
	return true


## RC2: the region is populated from the start. Same finite budget, same rewards, but nothing to cross or clear to move
## on: the standing share appears once the navigation is ready, the rest arrives in seeded waves.
func start_ambient() -> bool:
	if state != WorldState.Encounter.READY or plan == null:
		return false
	ambient = true
	_activation_left = 0.0
	_ambient_wait = 3
	_set_state(WorldState.Encounter.ACTIVE)
	return true


func _ambient_tick() -> void:
	if _ambient_wait > 0:
		_ambient_wait -= 1
		if _ambient_wait > 0:
			return
		var want := clampi(
			ceili(definition.total() * definition.initial_share), definition.first_wave, definition.max_alive
		)
		if standing_cap > 0:
			want = mini(want, standing_cap)
		_initial_left = mini(want, plan.left_to_reserve())
	if _initial_left > 0:  # the standing population: retried every tick until placed (the navigation may still be syncing)
		for i in mini(_initial_left, 2):
			if _spawn_standing():
				_initial_left -= 1
		if _initial_left <= 0:
			_next_wave_at = _clock + _wave_interval()
		return
	if _clock >= _next_wave_at and plan.has_room():
		var size := mini(_rng.randi_range(1, 2), definition.max_alive - plan.alive - plan.pending)
		for i in maxi(size, 1):
			_reserve_one()
		_next_wave_at = _clock + _wave_interval()


func _wave_interval() -> float:
	return definition.spawn_interval * _rng.randf_range(3.0, 6.0)


## Standing population: no telegraph (they were always there), same safety rules as any spawn.
func _spawn_standing() -> bool:
	var enemy_id := plan.peek_next()
	if enemy_id == "":
		return false
	var point := _pick_spawn_point()
	if point == Vector2.INF:
		return false
	plan.reserve()
	_materialize(enemy_id, point)
	return true


func _set_state(value: WorldState.Encounter) -> void:
	state = value
	# Sprint 11: musica por estado real do encontro (so a intensidade; o tema nunca reinicia)
	if value == WorldState.Encounter.ACTIVE:
		GlobalAudio.music.request(_music_source(), &"COMBAT")
	else:
		GlobalAudio.music.release(_music_source())
	world.set_state(definition.id, value)
	state_changed.emit(int(value))


func _physics_process(delta: float) -> void:
	if state != WorldState.Encounter.ACTIVE or plan == null:
		return
	_clock += delta
	if ambient:
		_ambient_tick()
		_watch_enemies(delta)
		if _ambient_wait <= 0 and _initial_left <= 0 and plan.is_complete():
			_finish()
		_tick_reservations(delta)
		return
	if _activation_left > 0.0:
		_activation_left -= delta
		if _activation_left > 0.0:
			return
		_activation_left = 0.0
		_next_spawn_at = _clock
		for i in definition.first_wave:
			_reserve_one()
	_tick_reservations(delta)
	if _clock >= _next_spawn_at and plan.has_room():
		if _reserve_one():
			_next_spawn_at = _clock + definition.spawn_interval
	_watch_enemies(delta)
	if plan.is_complete():
		_finish()


## Reserva uma vaga e mostra o aviso no chao. false = nada a fazer agora (sem vaga, sem ponto valido ou fila bloqueada).
func _reserve_one() -> bool:
	var enemy_id := plan.peek_next()
	if enemy_id == "":
		return false
	var point := _pick_spawn_point()
	if point == Vector2.INF:
		return false  # nenhum ponto valido agora: tenta no proximo quadro; nada e gasto
	plan.reserve()
	var ring := _SpawnRing.new()
	ring.position = point
	ring.duration = definition.telegraph_seconds
	enemies_parent.add_child(ring)
	_reservations.append({"id": enemy_id, "position": point, "left": definition.telegraph_seconds, "ring": ring})
	return true


func _tick_reservations(delta: float) -> void:
	for reservation in _reservations.duplicate():
		reservation["left"] = float(reservation["left"]) - delta
		if float(reservation["left"]) > 0.0:
			continue
		_reservations.erase(reservation)
		var ring := reservation["ring"] as Node
		if is_instance_valid(ring):
			ring.queue_free()
		_materialize(String(reservation["id"]), reservation["position"])


func _materialize(enemy_id: String, point: Vector2) -> void:
	# o jogador pode ter andado ate o ponto durante o aviso: nunca nasce em cima dele
	if is_instance_valid(player) and player.global_position.distance_to(point) < PLAYER_CLEARANCE:
		var alt := _pick_spawn_point()
		if alt != Vector2.INF:
			point = alt
	var enemy := EnemyCatalog.spawn(StringName(enemy_id), enemies_parent, point)
	if enemy == null:
		plan.release(enemy_id)
		return
	enemy.set(&"tracking_distance", CONVERGE_DISTANCE)
	plan.confirm(enemy_id)
	enemies.append(enemy)
	enemy.tree_exiting.connect(_on_enemy_leaving.bind(enemy, enemy_id))
	enemy_spawned.emit(enemy, enemy_id)


func _on_enemy_leaving(enemy: Node, enemy_id: String) -> void:
	if not enemies.has(enemy):
		return
	enemies.erase(enemy)
	var died := bool(enemy.get(&"is_dying")) if enemy.get(&"is_dying") != null else false
	plan.remove(enemy_id, died)
	if died:
		world.count_kill(enemy_id)
		var entry := world.entry(definition.id)
		entry["killed"] = plan.killed
		var by_id: Dictionary = entry.get("killed_by_id", {})
		by_id[enemy_id] = int(by_id.get(enemy_id, 0)) + 1
		entry["killed_by_id"] = by_id
		enemy_defeated.emit(enemy_id)


## O ponto de spawn valido mais adequado: longe do jogador, fora de parede e sobre a malha. Vector2.INF = nenhum.
func _pick_spawn_point() -> Vector2:
	var valid: Array[Vector2] = []
	var fallback := Vector2.INF
	var fallback_distance := -1.0
	var from := player.global_position if is_instance_valid(player) else Vector2.INF
	for point in spawn_points:
		if not _is_clear(point) or _is_reserved(point) or _near_enemy(point):
			continue
		var distance := point.distance_to(from) if from != Vector2.INF else 99999.0
		if distance >= definition.min_spawn_distance:
			valid.append(point)
		elif distance > fallback_distance:
			fallback = point
			fallback_distance = distance
	if not valid.is_empty():
		return valid[_rng.randi_range(0, valid.size() - 1)]
	# todos perto do jogador: o mais distante serve se ainda nao esta em cima dele (nunca trava o encontro)
	return fallback if fallback_distance >= PLAYER_CLEARANCE * 2.0 else Vector2.INF


func _near_enemy(point: Vector2) -> bool:
	for enemy in enemies:
		if is_instance_valid(enemy) and (enemy as Node2D).global_position.distance_to(point) < 40.0:
			return true
	return false


func _is_reserved(point: Vector2) -> bool:
	for reservation in _reservations:
		if (reservation["position"] as Vector2).distance_to(point) < 8.0:
			return true
	return false


func _is_clear(point: Vector2) -> bool:
	var space := get_world_2d().direct_space_state
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collision_mask = WALL_MASK
	if not space.intersect_point(query, 1).is_empty():
		return false  # dentro de parede
	var map := get_world_2d().navigation_map
	if NavigationServer2D.map_get_regions(map).is_empty():
		return true  # sem malha (teste/cena sem navegacao): so a parede conta
	return NavigationServer2D.map_get_closest_point(map, point).distance_to(point) < NAV_TOLERANCE


## Vigia inimigos invalidos (fora da arena) e Xamas que sobraram sozinhos: ninguem precisa ser cacado pelo mapa.
func _watch_enemies(delta: float) -> void:
	for enemy in enemies:
		var node := enemy as Node2D
		if node == null or arena_rect.size == Vector2.ZERO or arena_rect.grow(64.0).has_point(node.global_position):
			continue
		var nearest := _nearest_point(node.global_position)
		if nearest != Vector2.INF:
			node.global_position = nearest  # caiu/saiu da ilha: volta para dentro, sem premio nem duplicacao
	if plan.only_support_alive(EncounterRewards.SUPPORT_IDS) and is_instance_valid(player):
		_support_alone += delta
		if _support_alone >= SUPPORT_STUCK_SECONDS:
			_support_alone = 0.0
			for enemy in enemies:
				if is_instance_valid(enemy) and enemy.has_method(&"rally_to"):
					enemy.call(&"rally_to", player.global_position)  # vem ate onde o jogador alcanca
	else:
		_support_alone = 0.0


func _nearest_point(from: Vector2) -> Vector2:
	var best := Vector2.INF
	for point in spawn_points:
		if best == Vector2.INF or point.distance_to(from) < best.distance_to(from):
			best = point
	return best


func _music_source() -> StringName:
	return StringName("encounter:" + String(definition.id))


func _exit_tree() -> void:
	if definition != null and GlobalAudio != null and GlobalAudio.music != null:
		GlobalAudio.music.release(_music_source())


func _finish() -> void:
	_set_state(WorldState.Encounter.CLEARED)
	GlobalAudio.cue(&"world.area_clear")  # uma vez: _finish so roda na transicao ACTIVE -> CLEARED
	for reservation in _reservations:
		if is_instance_valid(reservation["ring"]):
			(reservation["ring"] as Node).queue_free()
	_reservations.clear()
	cleared.emit()


## Entrega a recompensa do encontro UMA vez por run (chamado pelo pedestal/pela regiao quando o jogador a pega).
func claim_reward() -> String:
	if state != WorldState.Encounter.CLEARED:
		return ""
	var text := EncounterRewards.grant(
		player, definition.reward, definition.reward_value, "encounter:%s" % definition.id, world
	)
	if text != "" and text != EncounterRewards.SAVE_FAILED_TEXT:
		world.entry(definition.id)["reward_claimed"] = true
		reward_text = text
		reward_granted.emit(text)
	return text


## Gancho de cenarios/playtest (DEBUG): mata todos os vivos pelo caminho normal de dano (morte e abate reais).
func debug_kill_all() -> int:
	var count := 0
	for enemy in enemies.duplicate():
		var health := enemy.get_node_or_null("Health") as Health
		if health != null and is_instance_valid(enemy):
			health.apply_damage(float(health.current_health), null)
			count += 1
	return count


## RC12: the reward exists and was not claimed yet, whether or not the encounter is already cleared (a card
## placed from the start waits sealed for the clear).
func reward_available_or_pending() -> bool:
	return definition.reward != EncounterDefinition.Reward.NONE and not world.is_claimed("encounter:%s" % definition.id)


func reward_available() -> bool:
	return (
		state == WorldState.Encounter.CLEARED
		and definition.reward != EncounterDefinition.Reward.NONE
		and not world.is_claimed("encounter:%s" % definition.id)
	)


## Aviso de aparecimento: um aro pulsante no chao (legibilidade: o jogador ve ONDE e QUANDO).
class _SpawnRing:
	extends Node2D
	var duration := 0.9
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		queue_redraw()

	func _draw() -> void:
		var t := clampf(_age / maxf(duration, 0.01), 0.0, 1.0)
		var radius := lerpf(26.0, 10.0, t)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, Color(0.78, 0.45, 1.0, 0.35 + 0.55 * t), 2.0)
		draw_circle(Vector2.ZERO, 3.0 * t, Color(0.9, 0.7, 1.0, 0.8))
