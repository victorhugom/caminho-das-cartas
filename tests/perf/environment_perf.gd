extends SceneTree
## Sprint 08: custo da atmosfera. Janela real, vsync desligado, mesma cena/posicao/inimigos em todas as variantes.
## Uso: tools/perf-environment.ps1. Cada variante imprime "PERF {json}" (ms por quadro, chamadas de desenho, objetos).
## O programa e rodado duas vezes: com a atmosfera (variantes) e com OMDC_NO_ENVIRONMENT=1 (linha de base "antes").

const WARMUP := 240
const SAMPLES := 900
const SPAWN := Vector2(1000.0, 1700.0)
## nome -> [nevoa, luz (intensidade), corrupcao, particulas]
const VARIANTS := {
	"completo": [true, 1.0, true, true],
	"sem_nevoa": [false, 1.0, true, true],
	"sem_luz": [true, 0.0, true, true],
	"sem_corrupcao": [true, 1.0, false, true],
	"sem_particulas": [true, 1.0, true, false],
	"tudo_desligado": [false, 0.0, false, false],
}

var _frame := 0
var _phase := "boot"
var _variants: Array = []
var _index := 0
var _samples: PackedFloat64Array = PackedFloat64Array()
var _last_usec := 0
var _player: Node2D
var _controller: Node
var _baseline := false
var _warm := 0
var _gpu: Array[float] = []
var _cpu: Array[float] = []


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)  # tempo de GPU/CPU de render
	_baseline = OS.get_environment("OMDC_NO_ENVIRONMENT") == "1"
	_variants = ["linha_de_base"] if _baseline else VARIANTS.keys()
	if OS.get_environment("OMDC_PERF_SMOKE") == "1":  # so prova que sobe sem erro (playtest -Environment incluso)
		_variants = _variants.slice(0, 1)


func _process(_delta: float) -> bool:
	_frame += 1
	match _phase:
		"boot":
			if _frame == 3:
				change_scene_to_file("res://levels/main.tscn")
				_phase = "scene"
		"scene":
			if _frame > 12 and current_scene != null:
				var player := (load("res://player/player.tscn") as PackedScene).instantiate() as Node2D
				player.name = "Player"
				current_scene.add_child(player)
				player.global_position = SPAWN
				_player = player
				for i in 6:
					var eye := (load("res://enemies/enemyEye.tscn") as PackedScene).instantiate() as Node2D
					current_scene.add_child(eye)
					eye.global_position = SPAWN + Vector2.from_angle(TAU * float(i) / 6.0) * 170.0
				_controller = current_scene.get_node_or_null("EnvironmentController")
				_phase = "warm"
				_begin_variant()
		"warm":
			_keep_alive()
			_warm += 1
			if _warm >= (10 if OS.get_environment("OMDC_PERF_SMOKE") == "1" else WARMUP):
				_samples.clear()
				_gpu.clear()
				_cpu.clear()
				_last_usec = Time.get_ticks_usec()
				_phase = "measure"
		"measure":
			_keep_alive()
			var now := Time.get_ticks_usec()
			_samples.append(float(now - _last_usec) / 1000.0)
			_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
			_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
			_last_usec = now
			if _samples.size() >= (30 if OS.get_environment("OMDC_PERF_SMOKE") == "1" else SAMPLES):
				_report()
				_index += 1
				if _index >= _variants.size():
					quit(0)
				else:
					_begin_variant()
	return false


func _keep_alive() -> void:
	if _frame % 20 == 0 and _player != null and is_instance_valid(_player) and _player.get("health") != null:
		_player.health.increase_health(99)  # o combate nao pode matar o jogador no meio da medicao


func _begin_variant() -> void:
	_warm = 0
	_phase = "warm"
	if _controller != null and not _baseline:
		var spec: Array = VARIANTS[_variants[_index]]
		_controller.call("debug_profile", 5, true)  # perfil 06: o mais pesado (mais decoracao, mais particulas)
		_controller.call("debug_switches", spec[0], spec[1], spec[2], spec[3])


func _avg(values: Array[float]) -> float:
	var total := 0.0
	for v in values:
		total += v
	return total / maxf(float(values.size()), 1.0)


func _report() -> void:
	var sorted := _samples.duplicate()
	sorted.sort()
	var total := 0.0
	for s in _samples:
		total += s
	var mean := total / float(_samples.size())
	var out := {
		"variant": _variants[_index],
		"mean_ms": snappedf(mean, 0.001),
		"p50_ms": snappedf(sorted[sorted.size() / 2], 0.001),
		"p95_ms": snappedf(sorted[int(sorted.size() * 0.95)], 0.001),
		"p99_ms": snappedf(sorted[int(sorted.size() * 0.99)], 0.001),
		"max_ms": snappedf(sorted[sorted.size() - 1], 0.001),
		"fps": snappedf(1000.0 / mean, 0.1),
		"gpu_ms": snappedf(_avg(_gpu), 0.001),
		"render_cpu_ms": snappedf(_avg(_cpu), 0.001),
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"objects": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"video_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"decor": int(_controller.get("decor_count")) if _controller != null else 0,
	}
	print("PERF ", JSON.stringify(out))
