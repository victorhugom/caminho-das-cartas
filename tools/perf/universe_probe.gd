extends Node
## Diagnostico (RC10): mede tempo de quadro e GPU do fundo do Mundo do Vazio em cenas reais, jogador em patrulha para a camera
## rolar. Roda no testbed (tools/perf/run_universe_perf.ps1). Vsync desligado: o objetivo e o CUSTO, nao o limite do monitor.
## Argumentos (apos "--"): scenes=r01,r04 modes=current|legacy|off|0|1|2 seconds=8 out=<json> size=1152x648
## "current" = o que o jogo faz (sem forcar nada). Os numeros de PC NAO valem para o Galaxy Tab S9 FE.

const SCENES := {
	"lobby": "res://levels/lobby.tscn",
	"r01": "res://levels/world/region_01_despertar.tscn",
	"r02": "res://levels/world/region_02_primeiro_contato.tscn",
	"r03": "res://levels/world/region_03_descoberta.tscn",
	"r04": "res://levels/world/region_04_travessia.tscn",
	"r05": "res://levels/world/region_05_corrupcao.tscn",
	"r06": "res://levels/world/region_06_encontro.tscn",
	"s": "res://levels/world/region_s_santuario.tscn",
	"d": "res://levels/world/region_d_desafio.tscn",
	"x": "res://levels/world/region_x_segredo.tscn",
}
const WARMUP_SEC := 2.0

var args := {}
var rows: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_run.call_deferred()


func _detach() -> void:
	var root := get_tree().root
	var placeholder := Node.new()
	root.add_child(placeholder)
	get_tree().current_scene = placeholder
	reparent(root)


func _run() -> void:
	await get_tree().create_timer(1.0).timeout
	_detach()
	var seconds := float(args.get("seconds", "8"))
	var modes: PackedStringArray = str(args.get("modes", "current")).split(",")
	for id in str(args.get("scenes", "r01")).split(","):
		await _load(SCENES[id])
		for mode in modes:
			await _measure(id, mode, seconds)
	if args.has("out"):
		var f := FileAccess.open(args["out"], FileAccess.WRITE)
		f.store_string(JSON.stringify({"godot": Engine.get_version_info()["string"], "gpu": RenderingServer.get_video_adapter_name(), "method": RenderingServer.get_current_rendering_method(), "rows": rows}, "  "))
	print("UNIVERSE_PERF_DONE")
	get_tree().quit()


func _load(path: String) -> void:
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	while get_tree().current_scene == null or not get_tree().current_scene.is_node_ready():
		await get_tree().process_frame
	for i in 30:
		await get_tree().process_frame


func _apply_mode(mode: String) -> void:
	if mode == "current":
		return
	var script: GDScript = load("res://environment/void_universe.gd")
	var target := {"legacy": 3, "off": 4}.get(mode, int(mode)) as int
	script.call("set_mode", target, get_tree(), false)


func _measure(label: String, mode: String, seconds: float) -> void:
	_apply_mode(mode)
	var player := Globals.player as Node2D
	var start := player.global_position if player != null else Vector2.ZERO
	var t := 0.0
	var vp := get_tree().root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var warm_end := Time.get_ticks_msec() + int(WARMUP_SEC * 1000.0)
	while Time.get_ticks_msec() < warm_end:
		await get_tree().process_frame
		t += get_process_delta_time()
		_patrol(player, start, t)
	var wall := PackedFloat64Array()
	var cpu := PackedFloat64Array()
	var gpu := PackedFloat64Array()
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	var last := Time.get_ticks_usec()
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		t += get_process_delta_time()
		_patrol(player, start, t)
		var now := Time.get_ticks_usec()
		wall.append((now - last) / 1000.0)
		last = now
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp))
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	var row := {
		"scene": label,
		"mode": mode,
		"frames": wall.size(),
		"wall_ms": _stats(wall),
		"render_cpu_ms": _stats(cpu),
		"render_gpu_ms": _stats(gpu),
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"texture_mb": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.01),
		"video_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.01),
	}
	rows.append(row)
	print("UNIVERSE_PERF ", JSON.stringify(row))


## Vai e volta de ~640 px na horizontal e ~240 na vertical: a camera acompanha, entao o fundo rola de verdade.
func _patrol(player: Node2D, start: Vector2, t: float) -> void:
	if is_instance_valid(player) and player.is_inside_tree():
		player.global_position = start + Vector2(320.0 * sin(t * 0.7), 120.0 * sin(t * 1.1))


func _stats(a: PackedFloat64Array) -> Dictionary:
	if a.is_empty():
		return {}
	var s := a.duplicate()
	s.sort()
	var sum := 0.0
	for v in a:
		sum += v
	return {
		"mean": snappedf(sum / a.size(), 0.001),
		"p50": snappedf(s[s.size() / 2], 0.001),
		"p95": snappedf(s[mini(s.size() - 1, int(s.size() * 0.95))], 0.001),
		"p99": snappedf(s[mini(s.size() - 1, int(s.size() * 0.99))], 0.001),
		"max": snappedf(s[s.size() - 1], 0.001),
	}
