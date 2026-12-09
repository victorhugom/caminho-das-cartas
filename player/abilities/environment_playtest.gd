class_name EnvironmentPlaytest
extends Node
## DEBUG-ONLY playtest ambiental (Sprint 08): `.\tools\playtest.ps1 -Fresh -Environment` (ou --environment-test /
## OMDC_ENVIRONMENT_TEST=1 em build de debug). Vale em qualquer cena com atmosfera (lobby, mapa principal, dungeons):
## entre pela porta do lobby para o mapa externo. Mao = Fogo/Agua/Vento (teclas 1-3). Nao muda regra.
##   F1 / F2   perfil anterior / proximo (01 frio ... 06 boss, dungeon)
##   F3        nevoa liga/desliga            F4  luz: 0 > 0,5 > 1 > 1,5
##   F5        corrupcao (decoracao) liga/desliga      F6  particulas liga/desliga
##   F7        6 olhos vivos ao redor        F8  remove os olhos
##   F9        encher mana e vida            F10 alivio de nevoa em combate liga/desliga
##   F11       painel de informacoes liga/desliga      F12  grava um relatorio de desempenho no console
const EYE_SCENE := preload("res://enemies/enemyEye.tscn")
const LIGHT_STEPS: Array[float] = [0.0, 0.5, 1.0, 1.5]

var player: Player
var controller: EnvironmentController
var _index := 0
var _light_step := 2
var _label: Label
var _eyes: Array[Node] = []
var _frames: Array[float] = []


static func enabled() -> bool:
	if not OS.is_debug_build():
		return false
	return OS.get_environment("OMDC_ENVIRONMENT_TEST") == "1" or OS.get_cmdline_user_args().has("--environment-test")


static func setup(target: Player) -> void:
	_attach.call_deferred(target)  # o Level (e a atmosfera) nasce DEPOIS do Player no _ready


static func _attach(target: Player) -> void:
	if not is_instance_valid(target):
		return
	var level := target.get_parent()
	var env := level.get_node_or_null("EnvironmentController") as EnvironmentController
	if env == null:
		push_warning("[EnvironmentPlaytest] a cena %s nao tem atmosfera (EnvironmentRegistry)" % level.scene_file_path)
		return
	var probe := EnvironmentPlaytest.new()
	probe.name = "EnvironmentPlaytest"
	probe.player = target
	probe.controller = env
	target.add_child(probe)
	if target.abilities_enabled():
		target.debug_equip([&"fire", &"water", &"wind"])


func _ready() -> void:
	var current := EnvironmentRegistry.SEQUENCE.find(String(controller.profile.id))
	_index = maxi(current, 0)
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(8, 560)
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	_label.add_theme_constant_override("shadow_offset_x", 1)
	_label.add_theme_constant_override("shadow_offset_y", 1)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_label)


func _process(delta: float) -> void:
	_frames.append(delta)
	if _frames.size() > 600:
		_frames.pop_front()
	var p := controller.live
	var avg := 0.0
	for f in _frames:
		avg += f
	avg /= maxf(float(_frames.size()), 1.0)
	_label.text = (
		(
			"[%s] F1/F2 perfil | F3 nevoa %s | F4 luz %.1f | F5 corrupcao %s (%d props, %.0f%%) | F6 particulas %s"
			+ (
				" | F7/F8 olhos | F9 encher | F10 alivio %s | F11 painel\n"
				% [
					p.display_name,
					"on" if controller.fog_on else "off",
					controller.light_intensity,
					"on" if controller.decor_on else "off",
					controller._decor.count if controller._decor != null else 0,
					p.corruption * 100.0,
					"on" if controller.particles_on else "off",
					"on" if controller.combat_relief else "off",
				]
			)
		)
		+ (
			"%.0f fps (%.2f ms medio) | nevoa efetiva %.2f"
			% [1.0 / maxf(avg, 0.0001), avg * 1000.0, controller.fog_alpha_factor()]
		)
	)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match (event as InputEventKey).keycode:
		KEY_F1:
			_step(-1)
		KEY_F2:
			_step(1)
		KEY_F3:
			controller.fog_on = not controller.fog_on
		KEY_F4:
			_light_step = (_light_step + 1) % LIGHT_STEPS.size()
			controller.light_intensity = LIGHT_STEPS[_light_step]
		KEY_F5:
			controller.set_decor_enabled(not controller.decor_on)
		KEY_F6:
			controller.particles_on = not controller.particles_on
		KEY_F7:
			_spawn_eyes()
		KEY_F8:
			_clear_eyes()
		KEY_F9:
			player.debug_set_mana(player.mana.maximum)
			player.health.increase_health(99)
		KEY_F10:
			controller.combat_relief = not controller.combat_relief
		KEY_F11:
			_label.visible = not _label.visible
		KEY_F12:
			print("[EnvironmentPlaytest] ", _label.text.replace("\n", " | "))


func _step(direction: int) -> void:
	var count := EnvironmentRegistry.SEQUENCE.size()
	_index = (_index + direction + count) % count
	controller.set_profile(EnvironmentRegistry.load_profile(EnvironmentRegistry.SEQUENCE[_index]))


func _spawn_eyes() -> void:
	_clear_eyes()
	for i in 6:
		var eye := EYE_SCENE.instantiate() as Node2D
		var angle := TAU * float(i) / 6.0
		player.get_parent().add_child(eye)
		eye.global_position = player.global_position + Vector2.from_angle(angle) * 150.0
		_eyes.append(eye)


func _clear_eyes() -> void:
	for eye in _eyes:
		if is_instance_valid(eye):
			eye.queue_free()
	_eyes.clear()
