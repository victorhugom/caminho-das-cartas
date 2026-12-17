class_name EnemyUnstick
extends RefCounted
## Recuperacao de travamento (RC11), ultimo recurso para obstaculos que a malha de navegacao NAO conhece (corpo dinamico,
## aglomeracao). A causa dos travamentos medidos (props e colisoes de tile fora da malha) esta corrigida na `Region`; isto
## so age quando a INTENCAO de andar nao vira deslocamento: compara a distancia pedida (velocidade x tempo, so enquanto o
## inimigo tenta andar) com o deslocamento real numa janela. Pausa de ataque/dano nao conta (nao chama `step`); a distancia
## ao jogador, sozinha, nunca define travamento.
## Reacao: desvio lateral de duracao crescente, SEMPRE para o mesmo lado enquanto as tentativas se encadeiam (sem
## alternar de lado a cada quadro); so troca de lado se o desvio maior ainda nao liberou.

const WINDOW := 0.8  # s de tentativa de movimento avaliados juntos
const MIN_PROGRESS := 0.2  # fracao da distancia pedida que precisa virar deslocamento
const DETOUR_BASE := 0.6  # s do primeiro desvio; cresce a cada tentativa encadeada
const DETOUR_MAX := 1.8
const CHAIN_WINDOW := 3.0  # s: um novo travamento dentro disso conta como a mesma situacao
const SWITCH_SIDE_AFTER := 3  # tentativas no mesmo lado antes de tentar o outro

## RC11.2: rota local fisica. O desvio lateral sozinho nao basta quando a malha (que nao conhece o obstaculo) manda o
## inimigo de volta contra ele assim que o desvio acaba: o ciclo se repete. Ao travar, e SE o alvo e conhecido, o inimigo
## planeja (busca em largura em grade, com o CORPO REAL e a mascara real de colisao, poucas consultas por quadro) uma rota
## livre ate o alvo, ou ate o ponto livre mais proximo dele, e a SEGUE ate o fim ou ate uma condicao de abandono; so
## depois a navegacao volta a decidir. Nada atravessa obstaculo: so celulas onde o corpo cabe e que ficam a ate
## NAV_FLOOR_TOLERANCE da malha (piso). Sem teleporte, sem desligar colisao, sem aumentar velocidade.
const CELL := 8.0
const PLAN_BUDGET := 120  # consultas de forma por quadro de fisica
const PLAN_RADIUS := 128.0  # px ao redor do inimigo (cresce se o travamento se repete no mesmo lugar)
const PLAN_MAX_QUERIES := 2400
const NAV_FLOOR_TOLERANCE := 14.0  # centro da celula a ate isto da malha (a malha ja esta 14 px longe de parede/borda)
const GOAL_REACH := 40.0
const WAYPOINT_EVERY := 3  # celulas entre pontos de passagem
const WAYPOINT_RADIUS := 10.0
const MIN_GAIN := 16.0  # a rota so vale se chega pelo menos isto mais perto do alvo
const REPEAT_RADIUS := 48.0
const REPEAT_WINDOW := 20.0
const FOLLOW_STALL_WINDOW := 0.5  # s sem deslocamento minimo => abandona a rota (corpo dinamico no caminho)
const FOLLOW_STALL_MIN := 0.2  # fracao da distancia pedida

var enabled := true  # interruptor (diagnostico/teste: medir sem a recuperacao)
var recoveries := 0  # total (sonda de teste/telemetria)
var _elapsed := 0.0
var _intended := 0.0
var _anchor := Vector2.ZERO
var _anchored := false
var _detour_left := 0.0
var _detour_dir := Vector2.ZERO
var _side := 1.0
var _chain := 0
var _since_last := 99.0
var plans := 0  # rotas locais planejadas (sonda de teste/telemetria)
var plan_failures := 0  # planejamentos sem rota util (cai no desvio lateral)
var _clock := 0.0
var _last_stuck_pos := Vector2.INF
var _last_stuck_at := -99.0
var _repeats := 0
var _planning := false
var _plan_goal := Vector2.ZERO
var _plan_origin := Vector2.ZERO
var _plan_bounds := Rect2()
var _plan_queue: Array[Vector2i] = []
var _plan_head := 0
var _plan_parent := {}
var _plan_queries := 0
var _plan_best := Vector2i.ZERO
var _plan_best_d := 1e9
var _plan_found := false
var _plan_wanted := Vector2.ZERO
var _route: Array[Vector2] = []
var _route_i := 0
var _route_left := 0.0
var _follow_anchor := Vector2.ZERO
var _follow_t := 0.0
var _follow_intended := 0.0


## Velocidade a usar neste quadro: a pedida, ou o desvio lateral em curso. Chamar so quando o inimigo vai andar.
func step(enemy: Node2D, delta: float, wanted: Vector2, goal := Vector2.INF) -> Vector2:
	if not enabled:
		return wanted
	_since_last += delta
	_clock += delta
	if _planning:
		return _plan_step(enemy, delta)
	if not _route.is_empty():
		return _follow_step(enemy, delta, wanted)
	if _detour_left > 0.0:
		_detour_left -= delta
		return _detour_dir * wanted.length()
	if wanted.length_squared() < 1.0:
		return wanted
	if not _anchored:
		_anchor = enemy.global_position
		_anchored = true
	_elapsed += delta
	_intended += wanted.length() * delta
	if _elapsed >= WINDOW:
		var moved := enemy.global_position.distance_to(_anchor)
		var stuck := moved < _intended * MIN_PROGRESS
		reset_window()
		if stuck:
			if goal != Vector2.INF and _begin_plan(enemy, goal, wanted):
				return Vector2.ZERO  # planejando (poucos quadros): o inimigo fica parado, sem empurrar o obstaculo
			_begin_detour(wanted)
			return _detour_dir * wanted.length()
	return wanted


func is_following_route() -> bool:
	return not _route.is_empty()


func is_planning() -> bool:
	return _planning


## Rota local planejada (diagnostico/teste): pontos de passagem restantes.
func route() -> Array[Vector2]:
	return _route.duplicate()


func _begin_plan(enemy: Node2D, goal: Vector2, wanted: Vector2) -> bool:
	var body := enemy as CharacterBody2D
	if body == null or body.get_node_or_null("HitBox") == null or not enemy.is_inside_tree():
		return false
	var pos := enemy.global_position
	if pos.distance_to(_last_stuck_pos) <= REPEAT_RADIUS and _clock - _last_stuck_at <= REPEAT_WINDOW:
		_repeats += 1
	else:
		_repeats = 0
	_last_stuck_pos = pos
	_last_stuck_at = _clock
	var radius := PLAN_RADIUS * (1.0 + 0.5 * minf(float(_repeats), 2.0))
	_plan_goal = goal
	_plan_origin = pos
	_plan_bounds = Rect2(pos, Vector2.ZERO).grow(radius)
	if pos.distance_to(goal) <= radius * 1.6:
		_plan_bounds = _plan_bounds.expand(goal).grow(GOAL_REACH)
	_plan_queue = [Vector2i.ZERO]
	_plan_head = 0
	_plan_parent = {Vector2i.ZERO: Vector2i.ZERO}
	_plan_queries = 0
	_plan_best = Vector2i.ZERO
	_plan_best_d = pos.distance_to(goal)
	_plan_found = false
	_plan_wanted = wanted
	_planning = true
	_chain = 0
	return true


func _cell_pos(c: Vector2i) -> Vector2:
	return _plan_origin + Vector2(c) * CELL


func _plan_step(enemy: Node2D, delta: float) -> Vector2:
	var body := enemy as CharacterBody2D
	var hit := body.get_node_or_null("HitBox") as CollisionShape2D
	if hit == null or not enemy.is_inside_tree():
		_planning = false
		return Vector2.ZERO
	var space := enemy.get_world_2d().direct_space_state
	var map := enemy.get_world_2d().navigation_map
	var has_mesh := not NavigationServer2D.map_get_regions(map).is_empty()
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = hit.shape
	query.collision_mask = body.collision_mask
	query.exclude = [body.get_rid()]
	var budget := PLAN_BUDGET
	while budget > 0 and _plan_head < _plan_queue.size() and not _plan_found and _plan_queries < PLAN_MAX_QUERIES:
		var cell := _plan_queue[_plan_head]
		_plan_head += 1
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := cell + d
			if _plan_parent.has(n):
				continue
			var np := _cell_pos(n)
			if not _plan_bounds.has_point(np):
				continue
			_plan_parent[n] = cell  # visitada (livre ou nao): nunca reavaliada
			if np.distance_to(_plan_goal) <= GOAL_REACH:
				_plan_best = n
				_plan_best_d = np.distance_to(_plan_goal)
				_plan_found = true
				break
			if has_mesh and NavigationServer2D.map_get_closest_point(map, np).distance_to(np) > NAV_FLOOR_TOLERANCE:
				continue  # sem piso (Vazio/fora da ilha); sem malha (cena de teste) so a fisica conta
			budget -= 1
			_plan_queries += 1
			query.transform = Transform2D(hit.rotation, np + hit.position)
			if not space.intersect_shape(query, 1).is_empty():
				continue  # o corpo nao cabe
			_plan_queue.append(n)
			var dist := np.distance_to(_plan_goal)
			if dist < _plan_best_d:
				_plan_best_d = dist
				_plan_best = n
	if _plan_found or _plan_head >= _plan_queue.size() or _plan_queries >= PLAN_MAX_QUERIES:
		_planning = false
		_finish_plan(enemy)
	return Vector2.ZERO


func _finish_plan(enemy: Node2D) -> void:
	var here := enemy.global_position.distance_to(_plan_goal)
	if _plan_best == Vector2i.ZERO or (not _plan_found and here - _plan_best_d < MIN_GAIN):
		plan_failures += 1
		_begin_detour(_plan_wanted)  # sem rota util: o desvio lateral de antes
		return
	var cells: Array[Vector2i] = []
	var c := _plan_best
	while c != Vector2i.ZERO:
		cells.push_front(c)
		c = _plan_parent[c]
	_route.clear()
	for i in cells.size():
		if (i + 1) % WAYPOINT_EVERY == 0 or i == cells.size() - 1:
			_route.append(_cell_pos(cells[i]))
	_route_i = 0
	_route_left = float(cells.size()) * CELL / maxf(_plan_wanted.length(), 1.0) * 2.5 + 0.6
	_follow_anchor = enemy.global_position
	_follow_t = 0.0
	_follow_intended = 0.0
	plans += 1
	recoveries += 1


func _follow_step(enemy: Node2D, delta: float, wanted: Vector2) -> Vector2:
	var speed := maxf(wanted.length(), 1.0)
	_route_left -= delta
	while _route_i < _route.size() and enemy.global_position.distance_to(_route[_route_i]) <= WAYPOINT_RADIUS:
		_route_i += 1
	if _route_i >= _route.size() or _route_left <= 0.0:
		_end_route()
		return wanted  # rota concluida: a navegacao volta a decidir
	var to_wp := _route[_route_i] - enemy.global_position
	if to_wp.length() > 64.0:  # foi empurrado/pausou e a rota ficou para tras
		_end_route()
		return wanted
	_follow_t += delta
	_follow_intended += speed * delta
	if _follow_t >= FOLLOW_STALL_WINDOW:
		var moved := enemy.global_position.distance_to(_follow_anchor)
		var stalled := moved < _follow_intended * FOLLOW_STALL_MIN
		_follow_anchor = enemy.global_position
		_follow_t = 0.0
		_follow_intended = 0.0
		if stalled:
			_end_route()
			_begin_detour(wanted)
			return _detour_dir * speed
	return to_wp.normalized() * speed


func _end_route() -> void:
	_route.clear()
	_route_i = 0
	reset_window()


func reset_window() -> void:
	_elapsed = 0.0
	_intended = 0.0
	_anchored = false


func _begin_detour(wanted: Vector2) -> void:
	_chain = _chain + 1 if _since_last <= CHAIN_WINDOW else 1
	_since_last = 0.0
	if _chain > 1 and (_chain - 1) % SWITCH_SIDE_AFTER == 0:
		_side = -_side
	recoveries += 1
	var forward := wanted.normalized()
	_detour_dir = (forward.orthogonal() * _side + forward * 0.25).normalized()
	_detour_left = minf(DETOUR_BASE * float(_chain), DETOUR_MAX)
