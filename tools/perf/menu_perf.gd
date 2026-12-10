## Medicao de performance REAL do menu V0.2 (janela real, tempo real, sem --fixed-fps).
## Uso (via tools/perf/run_menu_perf.ps1), parametros apos `--`:
##   --mode=normal|reduced --seconds=60 --warmup=5 --vsync=on|off --cap=<fps, 0 = sem limite>
##   --workload=idle|active|transition --out=<arquivo.json>
extends SceneTree

const BUDGET_MS := 1000.0 / 60.0

var _args := {}
var _menu: Control
var _t_start := 0
var _t_last := 0
var _t_measure := 0
var _frames := 0
var _warm_frames := 0
var _confirmed := false
var _deltas: Array[float] = []
var _draws: Array[float] = []
var _gpu: Array[float] = []
var _cpu: Array[float] = []
var _per_second: Array[float] = []
var _sec_frames := 0
var _sec_mark := 0
var _mem_start := {}
var _mem_peak := {}
var _next_key := 0.0
var _mem_series: Array = []
var _series_mark := 0
var _bg_start := Vector2.ZERO
var _bg_extreme := 0.0
var _transition_frames_left := -1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var vsync_on: bool = _args.get("vsync", "on") != "off"
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync_on else DisplayServer.VSYNC_DISABLED)
	if _args.get("mode", "normal") == "reduced":
		MenuSettings.set_reduce_motion(true)  # grava no user:// ISOLADO do testbed; o menu relê ao abrir
	else:
		MenuSettings.set_reduce_motion(false)
	Engine.max_fps = int(_args.get("cap", "0"))
	_menu = (load("res://gui/menu/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(_menu)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	_t_start = Time.get_ticks_usec()
	_t_last = _t_start


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_usec()
	var dt_ms := (now - _t_last) / 1000.0
	_t_last = now
	var elapsed := (now - _t_start) / 1e6
	var warm := float(_args.get("warmup", "5"))
	var seconds := float(_args.get("seconds", "60"))
	var workload: String = _args.get("workload", "active")
	if not _confirmed and elapsed > 0.5:
		_confirmed = true
		_confirm_splash()  # sai do splash como o jogador (Enter)
	_drive(elapsed, workload)
	if elapsed < warm:
		_warm_frames += 1
		return false
	if _t_measure == 0:
		_t_measure = now
		_sec_mark = now
		_mem_start = _memory()
		_mem_peak = _mem_start.duplicate()
		_bg_start = _menu.backdrop.bg.position if _menu.get("backdrop") else Vector2.ZERO
	_frames += 1
	_deltas.append(dt_ms)
	_draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var rid := root.get_viewport_rid()
	_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
	_sec_frames += 1
	if now - _sec_mark >= 1000000:
		_per_second.append(_sec_frames * 1e6 / float(now - _sec_mark))
		_sec_frames = 0
		_sec_mark = now
		var m := _memory()
		if (now - _t_measure) / 1000000 >= _series_mark:
			_series_mark += 10
			_mem_series.append([(now - _t_measure) / 1e6, m["static_mem_mb"], m["vram_mb"], m["objects"]])
		for k in m:
			_mem_peak[k] = maxf(float(_mem_peak[k]), float(m[k]))
	if _menu.get("backdrop"):
		_bg_extreme = maxf(_bg_extreme, (_menu.backdrop.bg.position - _bg_start).length())
	if (now - _t_measure) / 1e6 >= seconds:
		_finish()
		return true
	return false


func _confirm_splash() -> void:
	var ev := InputEventAction.new()
	ev.action = &"ui_accept"
	ev.pressed = true
	Input.parse_input_event(ev)
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)


## Carga de trabalho: "active" = entrada de parallax varrendo -1..1 + navegacao por teclado a cada 1,5 s + painel
## de opcoes aberto/fechado a cada ~12 s; "idle" = parado; "transition" = aperta Novo jogo e mede a transicao
## (a cena nao e trocada).
func _drive(elapsed: float, workload: String) -> void:
	if workload == "idle" or _menu.get("phase") == 0:
		return
	if workload == "transition":
		if _transition_frames_left < 0 and elapsed > 1.5:
			_menu.enter_override = func() -> void: pass
			_menu._activate(1)
			_transition_frames_left = 1
		return
	var t := elapsed * 0.7
	# o mouse sintetico nao atualiza a posicao lida pelo menu; usa o gancho de entrada do parallax (mesmo caminho)
	_menu.parallax_debug = Vector2(cos(t), sin(t * 1.3))
	if elapsed >= _next_key and _menu.get("phase") == 1:
		_next_key = elapsed + 1.5
		var key := InputEventAction.new()
		key.action = &"ui_down"
		key.pressed = true
		Input.parse_input_event(key)
		key = key.duplicate()
		key.pressed = false
		Input.parse_input_event(key)
	var cycle := fmod(elapsed, 12.0)
	if cycle > 9.0 and _menu.get("phase") == 1:
		_menu._activate(4)  # Opcoes
	elif cycle < 1.0 and _menu.get("phase") == 2:
		_menu._close_panel()


func _memory() -> Dictionary:
	return {
		"static_mem_mb": OS.get_static_memory_usage() / 1048576.0,
		"vram_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		"texture_mem_mb": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
		"buffer_mem_mb": Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0,
		"objects": Performance.get_monitor(Performance.OBJECT_COUNT),
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
	}


func _pct(sorted: Array[float], p: float) -> float:
	if sorted.is_empty():
		return 0.0
	return sorted[clampi(int(ceil(p * sorted.size())) - 1, 0, sorted.size() - 1)]


func _avg(a: Array[float]) -> float:
	var s := 0.0
	for v in a:
		s += v
	return s / maxf(a.size(), 1)


func _finish() -> void:
	var sorted := _deltas.duplicate()
	sorted.sort()
	var over25 := 0
	var over33 := 0
	var over_budget := 0
	for d in _deltas:
		over_budget += 1 if d > BUDGET_MS * 1.05 else 0
		over25 += 1 if d > 25.0 else 0
		over33 += 1 if d > 33.4 else 0
	var gpu_sorted := _gpu.duplicate()
	gpu_sorted.sort()
	var cpu_sorted := _cpu.duplicate()
	cpu_sorted.sort()
	var draws_sorted := _draws.duplicate()
	draws_sorted.sort()
	var mean := _avg(_deltas)
	var res := {
		"config":
		{
			"mode": _args.get("mode", "normal"),
			"vsync": _args.get("vsync", "on"),
			"cap_fps": int(_args.get("cap", "0")),
			"workload": _args.get("workload", "active"),
			"window": [root.size.x, root.size.y],
			"seconds_measured": (Time.get_ticks_usec() - _t_measure) / 1e6,
			"warmup_s": float(_args.get("warmup", "5")),
			"frames": _frames,
			"phase_end": _menu.get("phase"),
		},
		"env":
		{
			"renderer": RenderingServer.get_current_rendering_method(),
			"driver": RenderingServer.get_current_rendering_driver_name(),
			"gpu": RenderingServer.get_video_adapter_name(),
			"gpu_driver": RenderingServer.get_video_adapter_api_version(),
			"cpu": OS.get_processor_name(),
			"cpu_threads": OS.get_processor_count(),
			"os": OS.get_name() + " " + OS.get_version(),
			"refresh_hz": DisplayServer.screen_get_refresh_rate(),
			"screen": [DisplayServer.screen_get_size().x, DisplayServer.screen_get_size().y],
			"godot": Engine.get_version_info().string,
			"vsync_mode": DisplayServer.window_get_vsync_mode(),
		},
		"frame_ms":
		{
			"mean": mean,
			"p50": _pct(sorted, 0.50),
			"p95": _pct(sorted, 0.95),
			"p99": _pct(sorted, 0.99),
			"max": sorted.back() if not sorted.is_empty() else 0.0,
			"stdev": _stdev(_deltas, mean),
			"over_budget_5pct": over_budget,
			"over_25ms": over25,
			"over_33ms": over33,
		},
		"fps": {"mean": 1000.0 / maxf(mean, 0.001), "min_second": _min(_per_second), "max_second": _max(_per_second)},
		"render_ms":
		{
			"cpu_mean": _avg(_cpu),
			"cpu_p95": _pct(cpu_sorted, 0.95),
			"gpu_mean": _avg(_gpu),
			"gpu_p95": _pct(gpu_sorted, 0.95),
		},
		"draw_calls":
		{
			"mean": _avg(_draws),
			"p95": _pct(draws_sorted, 0.95),
			"max": draws_sorted.back() if not draws_sorted.is_empty() else 0.0,
		},
		"memory_start": _mem_start,
		"memory_end": _memory(),
		"memory_peak": _mem_peak,
		"memory_series_t_static_vram_objects": _mem_series,
		"parallax_bg_max_shift_px": _bg_extreme,
	}
	var f := FileAccess.open(str(_args.get("out", "user://menu_perf.json")), FileAccess.WRITE)
	f.store_string(JSON.stringify(res, "  "))
	f.close()
	print(
		"MENU_PERF_DONE ",
		_args.get("mode"),
		" ",
		_args.get("vsync"),
		" frames=",
		_frames,
		" mean_ms=",
		snappedf(mean, 0.01)
	)


func _stdev(a: Array[float], mean: float) -> float:
	var s := 0.0
	for v in a:
		s += (v - mean) * (v - mean)
	return sqrt(s / maxf(a.size(), 1))


func _min(a: Array[float]) -> float:
	return a.min() if not a.is_empty() else 0.0


func _max(a: Array[float]) -> float:
	return a.max() if not a.is_empty() else 0.0
