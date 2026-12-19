class_name PerfProbe
extends Node
## Open-world fase 0: cheap frame/scene probe for the tablet measurement (decision D4: measured later, with the device).
## OFF by default: `attach()` adds nothing unless the environment variable OMDC_PERF is set (or `force` is true), so a
## normal run pays nothing. When on, it samples every frame and `snapshot()` answers: frame time avg/max/p95 (ms), node
## count, 2D bodies, visible point lights, memory. `mark(label)` stores a snapshot and resets the window, so a bridge crossing
## or an island activation can be measured on its own; `report()` prints every mark.

const ENV_FLAG := "OMDC_PERF"
const WINDOW := 600  # frames kept for the statistics

var _frames := PackedFloat32Array()  # frame times in ms (ring)
var _next := 0
var marks: Array[Dictionary] = []


## The probe, or null when disabled. Safe to call from any scene; a second call returns the existing one.
static func attach(host: Node, force := false) -> PerfProbe:
	if not force and OS.get_environment(ENV_FLAG) == "":
		return null
	var existing := host.get_tree().root.get_node_or_null("PerfProbe") as PerfProbe
	if existing != null:
		return existing
	var probe := PerfProbe.new()
	probe.name = "PerfProbe"
	host.get_tree().root.add_child.call_deferred(probe)
	return probe


## Pure statistics of a list of frame times (testable without a scene tree).
static func stats(times_ms: PackedFloat32Array) -> Dictionary:
	if times_ms.is_empty():
		return {"frames": 0, "avg_ms": 0.0, "max_ms": 0.0, "p95_ms": 0.0}
	var sorted := times_ms.duplicate()
	sorted.sort()
	var total := 0.0
	for t in times_ms:
		total += t
	var index := clampi(int(ceil(0.95 * sorted.size())) - 1, 0, sorted.size() - 1)
	return {
		"frames": times_ms.size(),
		"avg_ms": total / times_ms.size(),
		"max_ms": sorted[sorted.size() - 1],
		"p95_ms": sorted[index],
	}


func _process(delta: float) -> void:
	var ms := delta * 1000.0
	if _frames.size() < WINDOW:
		_frames.append(ms)
	else:
		_frames[_next] = ms
		_next = (_next + 1) % WINDOW


## Frame statistics of the current window plus what the scene holds right now.
func snapshot(label := "") -> Dictionary:
	var out := stats(_frames)
	out["label"] = label
	out["nodes"] = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	out["bodies_2d"] = int(Performance.get_monitor(Performance.PHYSICS_2D_ACTIVE_OBJECTS))
	out["static_memory_mb"] = snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1)
	out["video_memory_mb"] = snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1)
	out["draw_calls"] = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	out["lights_visible"] = _visible_lights()
	return out


## Stores a snapshot under `label` and starts a fresh window (measure one event at a time).
func mark(label: String) -> Dictionary:
	var snap := snapshot(label)
	marks.append(snap)
	_frames = PackedFloat32Array()
	_next = 0
	return snap


func report() -> String:
	var lines: Array[String] = []
	for m in marks:
		lines.append(
			"%s: avg %.2f ms, p95 %.2f ms, max %.2f ms, nodes %d, bodies %d, lights %d, mem %.1f MB, vram %.1f MB"
			% [m["label"], m["avg_ms"], m["p95_ms"], m["max_ms"], m["nodes"], m["bodies_2d"], m["lights_visible"],
				m["static_memory_mb"], m["video_memory_mb"]]
		)
	return "\n".join(lines)


func _visible_lights() -> int:
	var count := 0
	for node in get_tree().get_nodes_in_group("point_lights_probe"):
		if node is PointLight2D and (node as PointLight2D).is_visible_in_tree():
			count += 1
	if count > 0:
		return count
	return _count_lights(get_tree().current_scene)


func _count_lights(node: Node) -> int:
	if node == null:
		return 0
	var count := 0
	if node is PointLight2D and (node as PointLight2D).is_visible_in_tree():
		count = 1
	for child in node.get_children():
		count += _count_lights(child)
	return count
