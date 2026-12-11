extends Node
## Diagnostic only (overlaid into the TESTBED copy by export_probe.ps1 -Probe perf). Loads the game's scenes one after the
## other on the device and prints `ANDROID_PERF {json}` lines (logcat tag godot): load time, frame time mean/p50/p95/p99/max,
## draw calls, nodes, memory. NOT comparable with the desktop numbers: different GPU/CPU (emulator = PC GPU, not a phone).

const SCENES := [
	["lobby", "res://levels/lobby.tscn"],
	["r01", "res://levels/world/region_01_despertar.tscn"],
	["r03", "res://levels/world/region_03_descoberta.tscn"],
	["r05", "res://levels/world/region_05_corrupcao.tscn"],
	["r06", "res://levels/world/region_06_encontro.tscn"],
]
const WARMUP_SEC := 2.0
const SAMPLE_SEC := 6.0

var _cur: Node


func _ready() -> void:
	_run.call_deferred()


func _detach() -> void:
	# the probe must outlive scene changes: move it to the root and leave a placeholder as the current scene
	var root := get_tree().root
	var placeholder := Node.new()
	root.add_child(placeholder)
	get_tree().current_scene = placeholder
	reparent(root)


func _pct(sorted: PackedFloat64Array, q: float) -> float:
	return sorted[mini(sorted.size() - 1, int(q * sorted.size()))] if sorted.size() > 0 else 0.0


func _run() -> void:
	print(
		"ANDROID_PERF_START gpu=",
		RenderingServer.get_video_adapter_name(),
		" api=",
		RenderingServer.get_video_adapter_api_version(),
		" cpu=",
		OS.get_processor_name(),
		" cores=",
		OS.get_processor_count(),
		" screen=",
		DisplayServer.screen_get_size()
	)
	await get_tree().create_timer(1.5).timeout
	_detach()
	for entry: Array in SCENES:
		await _measure(entry[0], entry[1])
	print("ANDROID_PERF_DONE")


func _measure(label: String, path: String) -> void:
	var t0 := Time.get_ticks_msec()
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	while get_tree().current_scene == null or not get_tree().current_scene.is_node_ready():
		await get_tree().process_frame
	_cur = get_tree().current_scene
	var load_ms := Time.get_ticks_msec() - t0
	var warm_end := Time.get_ticks_msec() + int(WARMUP_SEC * 1000.0)
	while Time.get_ticks_msec() < warm_end:
		await get_tree().process_frame
	var vp := get_tree().root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var proc := 0.0
	var phys := 0.0
	var nav := 0.0
	var rcpu := 0.0
	var rgpu := 0.0
	var samples := PackedFloat64Array()
	var end := Time.get_ticks_msec() + int(SAMPLE_SEC * 1000.0)
	var last := Time.get_ticks_usec()
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		samples.append((now - last) / 1000.0)
		last = now
		proc += Performance.get_monitor(Performance.TIME_PROCESS)
		phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		nav += Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS)
		rcpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		rgpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	var sorted := samples.duplicate()
	sorted.sort()
	var sum := 0.0
	for v in samples:
		sum += v
	var mean := sum / maxf(1.0, samples.size())
	var row := {
		"scene": label,
		"load_ms": load_ms,
		"frames": samples.size(),
		"mean_ms": snappedf(mean, 0.01),
		"fps": snappedf(1000.0 / maxf(mean, 0.001), 0.1),
		"p50_ms": snappedf(_pct(sorted, 0.5), 0.01),
		"p95_ms": snappedf(_pct(sorted, 0.95), 0.01),
		"p99_ms": snappedf(_pct(sorted, 0.99), 0.01),
		"max_ms": snappedf(sorted[sorted.size() - 1], 0.01),
		"script_ms": snappedf(proc * 1000.0 / maxf(1.0, samples.size()), 0.01),
		"physics_ms": snappedf(phys * 1000.0 / maxf(1.0, samples.size()), 0.01),
		"nav_ms": snappedf(nav * 1000.0 / maxf(1.0, samples.size()), 0.01),
		"render_cpu_ms": snappedf(rcpu / maxf(1.0, samples.size()), 0.01),
		"gpu_ms": snappedf(rgpu / maxf(1.0, samples.size()), 0.01),
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"static_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
		"video_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
	}
	print("ANDROID_PERF ", JSON.stringify(row))
	await get_tree().create_timer(0.5).timeout
