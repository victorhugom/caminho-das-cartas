class_name EnemyPlaytest
extends Node
## DEBUG-ONLY arena de inimigos (Sprint 09A): tools/playtest.ps1 -Fresh -Enemy (ou --enemy-test / OMDC_ENEMY_TEST=1).
## Vale em qualquer cena com Player (lobby, mapa principal, dungeons); a mao e Fogo/Agua/Vento (teclas 1-3).
## Nao muda regra nem coloca nada em progressao: so invoca inimigos do EnemyCatalog perto do jogador.
##   F1  familia (Olhinho / Porradeirinho)      F2  tier 1 > 2 > 3
##   F3  invoca 1 da variante escolhida na direcao do mouse     F4  grupo de 4 da variante escolhida
##   F5  grupo misto (as 6 variantes em anel)    F6  corrida: os 3 Porradeirinhos a 300 px, lado a lado
##   F7  paredes/obstaculos de teste liga/desliga   F8  limpar e reiniciar (inimigos, projeteis, vida e mana)
##   F9  encher vida e mana   F10 / Shift+F10  perfil ambiental proximo / anterior (compara o contraste)
##   F11 painel liga/desliga   F12 relatorio no console
const WALL_LAYER := 8
const RACE_DISTANCE := 300.0
const CHASE_RANGE := 700  # a arena aumenta o alcance de perseguicao para os grupos distantes (so aqui)

var player: Player
var _family_index := 0
var _tier := 1
var _enemies: Array[Node] = []
var _walls: Array[Node] = []
var _walls_on := true
var _profile_index := 0
var _label: Label
var _arena: Node2D


static func enabled() -> bool:
	if not OS.is_debug_build():
		return false
	return OS.get_environment("OMDC_ENEMY_TEST") == "1" or OS.get_cmdline_user_args().has("--enemy-test")


static func setup(target: Player) -> void:
	_attach.call_deferred(target)


static func _attach(target: Player) -> void:
	if not is_instance_valid(target):
		return
	var probe := EnemyPlaytest.new()
	probe.name = "EnemyPlaytest"
	probe.player = target
	target.add_child(probe)
	if target.abilities_enabled():
		target.debug_equip([&"fire", &"water", &"wind"])


func _ready() -> void:
	_arena = Node2D.new()
	_arena.name = "EnemyArena"
	_arena.y_sort_enabled = true
	player.get_parent().add_child(_arena)
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(8, 470)
	_label.add_theme_font_size_override("font_size", 13)
	_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	_label.add_theme_constant_override("shadow_offset_x", 1)
	_label.add_theme_constant_override("shadow_offset_y", 1)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_label)
	_build_walls.call_deferred()


func _family() -> StringName:
	return EnemyDefinition.FAMILIES[_family_index]


func _selected_id() -> StringName:
	return StringName("%s_t%d" % [_family(), _tier])


func _process(_delta: float) -> void:
	_enemies = _enemies.filter(func(e: Node) -> bool: return is_instance_valid(e))
	var def := EnemyCatalog.get_def(_selected_id())
	var text := (
		"[ARENA] F1 familia | F2 tier | F3 1 | F4 x4 | F5 misto | F6 corrida | F7 paredes %s | F8 limpar | F9 encher\n"
		% ("on" if _walls_on else "off")
	)
	if def != null:
		text += (
			"Selecionado: %s (%s) | vida %d | velocidade %s | dano %.1f PV | ataque %s | rajada x%d\n"
			% [
				def.display_name,
				def.id,
				def.max_health,
				_speed_text(def),
				def.damage,
				EnemyDefinition.Attack.keys()[def.attack_behavior],
				def.projectile_count,
			]
		)
	text += (
		"Vivos: %d | projeteis em voo: %d | vida do jogador %d/%d"
		% [_enemies.size(), _projectiles().size(), player.health.current_health, player.health.max_health]
	)
	var env := _env()
	if env != null:
		text += " | ambiente: %s" % env.live.display_name
	_label.text = text


func _speed_text(def: EnemyDefinition) -> String:
	var scene := load(def.scene_path) as PackedScene
	var state := scene.get_state()
	var base := 0.0
	for i in state.get_node_property_count(0):
		if state.get_node_property_name(0, i) == &"speed":
			base = float(state.get_node_property_value(0, i))
	var legacy := 2.0 if def.family == &"melee" else 1.0  # EnemyTriEye.LEGACY_SPEED_FACTOR
	return "%.0f px/s (x%.1f)" % [base * def.speed_scale * legacy, def.speed_scale]


func _projectiles() -> Array[Node]:
	return player.get_parent().find_children("*", "Projectile", true, false)


func _env() -> EnvironmentController:
	return player.get_parent().get_node_or_null("EnvironmentController") as EnvironmentController


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match (event as InputEventKey).keycode:
		KEY_F1:
			_family_index = (_family_index + 1) % EnemyDefinition.FAMILIES.size()
		KEY_F2:
			_tier = _tier % 3 + 1
		KEY_F3:
			_spawn(_selected_id(), player.global_position + _aim() * 180.0)
		KEY_F4:
			for i in 4:
				_spawn(_selected_id(), player.global_position + _aim().rotated(deg_to_rad(-60 + 40 * i)) * 200.0)
		KEY_F5:
			_spawn_mixed()
		KEY_F6:
			_spawn_race()
		KEY_F7:
			_toggle_walls()
		KEY_F8:
			_reset()
		KEY_F9:
			_refill()
		KEY_F10:
			_step_profile(-1 if (event as InputEventKey).shift_pressed else 1)
		KEY_F11:
			_label.visible = not _label.visible
		KEY_F12:
			print("[EnemyPlaytest] ", _label.text.replace("\n", " | "))


func _aim() -> Vector2:
	var dir := player.get_global_mouse_position() - player.global_position
	return dir.normalized() if dir.length() > 8.0 else Vector2.RIGHT


func _spawn(id: StringName, at: Vector2) -> Node2D:
	var enemy := EnemyCatalog.spawn(id, _arena, at)
	if enemy != null:
		enemy.set(&"tracking_distance", CHASE_RANGE)
		_enemies.append(enemy)
	return enemy


func _spawn_mixed() -> void:
	var ids := EnemyCatalog.ids()
	for i in ids.size():
		var angle := TAU * float(i) / float(ids.size()) + _aim().angle()
		_spawn(ids[i], player.global_position + Vector2.from_angle(angle) * 230.0)


## Os 3 Porradeirinhos na mesma distancia: quem chega primeiro mostra a diferenca de velocidade (120% e 140%).
func _spawn_race() -> void:
	var dir := _aim()
	var side := dir.orthogonal()
	for i in 3:
		_spawn(StringName("melee_t%d" % (i + 1)), player.global_position + dir * RACE_DISTANCE + side * (i - 1) * 42.0)


func _refill() -> void:
	player.health.increase_health(99)
	if player.abilities_enabled():
		player.debug_set_mana(player.mana.maximum)


func _reset() -> void:
	for enemy in _enemies:
		if is_instance_valid(enemy):
			enemy.queue_free()
	_enemies.clear()
	for projectile in _projectiles():
		projectile.queue_free()
	_refill()


func _build_walls() -> void:
	for spec: Array in [
		[Vector2(260, -10), Vector2(10, 150)],
		[Vector2(-180, 150), Vector2(120, 10)],
		[Vector2(80, -170), Vector2(24, 24)]
	]:
		var body := StaticBody2D.new()
		body.name = "Wall"  # os Olhinhos nao veem o jogador atras de um corpo chamado "Wall"
		body.collision_layer = WALL_LAYER
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = spec[1]
		shape.shape = rect
		body.add_child(shape)
		var mark := ColorRect.new()
		mark.color = Color(0.75, 0.75, 0.9, 0.85)
		mark.size = spec[1]
		mark.position = -spec[1] * 0.5
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(mark)
		body.position = player.global_position + spec[0]
		_arena.add_child(body)
		_walls.append(body)


func _toggle_walls() -> void:
	_walls_on = not _walls_on
	for wall in _walls:
		wall.visible = _walls_on
		(wall as StaticBody2D).collision_layer = WALL_LAYER if _walls_on else 0


func _step_profile(direction: int) -> void:
	var env := _env()
	if env == null:
		return
	var count := EnvironmentRegistry.SEQUENCE.size()
	_profile_index = (_profile_index + direction + count) % count
	env.set_profile(EnvironmentRegistry.load_profile(EnvironmentRegistry.SEQUENCE[_profile_index]))
