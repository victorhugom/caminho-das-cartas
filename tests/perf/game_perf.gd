extends SceneTree
## Consolidation V0.3 / priority 1: the game's performance baseline. Real window, vsync OFF, same scenes and the same
## conditions before and after every optimisation. Each phase prints one line `PERF {json}`.
##
## Phases (in order):
##   load_<scene>   scene change: milliseconds until the scene is ready + nodes/objects/memory it brings
##   idle_<scene>   300 sampled frames standing in the scene (frame time p50/p95/p99, GPU, draw calls, nodes, memory)
##   combat_<scene> sustained fight: N enemies around the player, the player firing; sampled frames
##   transitions    lobby <-> regions repeated: load time per cycle and the memory/objects/nodes drift (leak check)
## Usage: tools/perf-game.ps1 (sets isolation, mirrors the project, prints a table, writes JSON).

const WARMUP := 90
const SAMPLES := 300
const SCENES := [
	["lobby", "res://levels/lobby.tscn"],
	["r01", "res://levels/world/region_01_despertar.tscn"],
	["r03", "res://levels/world/region_03_descoberta.tscn"],
	["r05", "res://levels/world/region_05_corrupcao.tscn"],
	["r06", "res://levels/world/region_06_encontro.tscn"],
]
const COMBAT_SCENE := ["r04", "res://levels/world/region_04_travessia.tscn"]
const COMBAT_ENEMIES := ["eye_t1", "eye_t2", "melee_t1", "melee_t2", "eye_t1", "melee_t1", "eye_t3", "melee_t3"]
const CYCLES := 8

var _smoke := OS.get_environment("OMDC_PERF_SMOKE") == "1"
var _plan: Array = []
var _step := 0
var _phase := "start"
var _wait := 0
var _frame := 0
var _t_change := 0
var _samples := PackedFloat64Array()
var _gpu: Array[float] = []
var _cpu: Array[float] = []
var _last_usec := 0
var _name := ""
var _kind := ""
var _combat := false
var _transitions: Array = []
var _cycle_scene := 0
var _baseline_mem := 0.0


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for s: Array in SCENES:
		_plan.append({"kind": "scene", "name": s[0], "path": s[1], "combat": false})
	_plan.append({"kind": "scene", "name": COMBAT_SCENE[0], "path": COMBAT_SCENE[1], "combat": true})
	_plan.append({"kind": "transitions"})


func _process(_delta: float) -> bool:
	_frame += 1
	match _phase:
		"start":
			if _frame > 5:
				_next_step()
		"loading":
			_wait += 1
			if current_scene != null and current_scene.is_node_ready() and _wait > 2:
				_report_load()
				_phase = "warm"
				_wait = 0
				if _combat:
					_spawn_combat()
		"warm":
			_drive()
			_wait += 1
			if _wait >= (10 if _smoke else WARMUP):
				_samples.clear()
				_gpu.clear()
				_cpu.clear()
				_last_usec = Time.get_ticks_usec()
				_phase = "measure"
		"measure":
			_drive()
			var now := Time.get_ticks_usec()
			_samples.append(float(now - _last_usec) / 1000.0)
			_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
			_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
			_last_usec = now
			if _samples.size() >= (30 if _smoke else SAMPLES):
				_report_frames()
				_next_step()
		"cycle_wait":
			_wait += 1
			if current_scene != null and current_scene.is_node_ready() and _wait > 4:
				_cycle_done()
	return false


func _next_step() -> void:
	if _step >= _plan.size():
		quit(0)
		return
	var item: Dictionary = _plan[_step]
	_step += 1
	if item["kind"] == "transitions":
		_start_transitions()
		return
	_name = item["name"]
	_combat = item["combat"]
	_kind = "combat" if _combat else "idle"
	_begin_load(item["path"])


func _begin_load(path: String) -> void:
	_wait = 0
	_t_change = Time.get_ticks_usec()
	change_scene_to_file(path)
	_phase = "loading"


func _report_load() -> void:
	var ms := float(Time.get_ticks_usec() - _t_change) / 1000.0
	_print({"phase": "load_" + _name, "load_ms": snappedf(ms, 0.1)}, true)


func _player() -> Node:
	var globals: Node = root.get_node_or_null("Globals")  # autoload, not an identifier in a `-s` script
	return globals.get("player") if globals != null else null


func _spawn_combat() -> void:
	var player := _player() as Node2D
	if player == null:
		return
	var n := 0
	for id: String in COMBAT_ENEMIES:
		var angle := TAU * float(n) / float(COMBAT_ENEMIES.size())
		# loaded at run time: a `-s` script is compiled before the autoloads exist, and the catalog reaches GlobalAudio
		var catalog: GDScript = load("res://enemies/enemy_catalog.gd")
		catalog.call("spawn", StringName(id), current_scene, player.global_position + Vector2.from_angle(angle) * 260.0)
		n += 1


func _drive() -> void:
	var player := _player()
	if player == null or not is_instance_valid(player):
		return
	if player.get("health") != null and _frame % 20 == 0:
		player.health.increase_health(99)  # the fight must not kill the player mid-measurement
	if not _combat:
		return
	if player.get("mana") != null and _frame % 30 == 0:
		player.mana.current = 10.0
	if _frame % 6 == 0 and player.has_method("try_fire"):
		player.card_aim.aim_direction = Vector2.from_angle(float(_frame) * 0.05)
		player.try_fire()
	if _frame % 90 == 0 and player.has_method("cast_slot"):
		player.cast_slot((_frame / 90) % 3)
	if _frame % 240 == 0:  # keep the fight going: refill what died
		var alive := get_nodes_in_group("enemies").size() if has_group("enemies") else 0
		if alive < 4:
			_spawn_combat()


func _start_transitions() -> void:
	_name = "transitions"
	_cycle_scene = 0
	_transitions.clear()
	_baseline_mem = Performance.get_monitor(Performance.MEMORY_STATIC)
	_phase = "cycle_wait"
	_wait = 0
	_cycle_index = 0
	_cycle_t = Time.get_ticks_usec()
	change_scene_to_file(SCENES[0][1])


var _cycle_index := 0
var _cycle_t := 0


func _cycle_done() -> void:
	var ms := float(Time.get_ticks_usec() - _cycle_t) / 1000.0
	(
		_transitions
		. append(
			{
				"scene": SCENES[_cycle_index % SCENES.size()][0],
				"load_ms": snappedf(ms, 0.1),
				"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
				"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
				"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
				"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
				"static_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 2),
				"video_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 2),
			}
		)
	)
	_cycle_index += 1
	if _cycle_index >= (4 if _smoke else CYCLES * SCENES.size()):
		_print({"phase": "transitions", "cycles": _transitions}, false)
		quit(0)
		return
	_wait = 0
	_cycle_t = Time.get_ticks_usec()
	change_scene_to_file(SCENES[_cycle_index % SCENES.size()][1])


func _avg(values: Array[float]) -> float:
	var total := 0.0
	for v in values:
		total += v
	return total / maxf(float(values.size()), 1.0)


func _report_frames() -> void:
	var sorted := _samples.duplicate()
	sorted.sort()
	var total := 0.0
	for s in _samples:
		total += s
	var mean := total / float(_samples.size())
	_print(
		{
			"phase": "%s_%s" % [_kind, _name],
			"mean_ms": snappedf(mean, 0.001),
			"p50_ms": snappedf(sorted[sorted.size() / 2], 0.001),
			"p95_ms": snappedf(sorted[int(sorted.size() * 0.95)], 0.001),
			"p99_ms": snappedf(sorted[int(sorted.size() * 0.99)], 0.001),
			"max_ms": snappedf(sorted[sorted.size() - 1], 0.001),
			"fps": snappedf(1000.0 / mean, 0.1),
			"gpu_ms": snappedf(_avg(_gpu), 0.001),
			"render_cpu_ms": snappedf(_avg(_cpu), 0.001),
			"process_ms": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.001),
			"physics_ms": snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.001),
			"nav_ms": snappedf(Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0, 0.001),
			"enemies": get_nodes_in_group("enemies").size() if has_group("enemies") else -1,
			"bodies2d": int(Performance.get_monitor(Performance.PHYSICS_2D_ACTIVE_OBJECTS)),
		},
		true
	)


func _print(data: Dictionary, with_common: bool) -> void:
	if with_common:
		data["draw_calls"] = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		data["render_objects"] = int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		data["nodes"] = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		data["objects"] = int(Performance.get_monitor(Performance.OBJECT_COUNT))
		data["orphans"] = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
		data["static_mb"] = snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 2)
		data["video_mb"] = snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 2)
		data["texture_mb"] = snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 2)
	print("PERF ", JSON.stringify(data))
