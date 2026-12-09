## ScenarioDriver - deterministic scenario runner for visual/behaviour validation.
##
## TEST-ONLY. tools/visual/run_scenario.ps1 injects this script as an autoload into the throw-away
## TESTBED copy of the project; it is never registered in the real project.godot and never ships
## (tests/ is excluded from exports).
##
## It: seeds the RNG, prepares isolated user data, runs a JSON scenario frame by frame (inputs,
## spawns, property sets, calls), captures REAL viewport images, hashes every rendered frame,
## samples game state, captures engine errors/messages with the frame they happened in, and writes
## <out>/report.json. See docs/ai-dev-environment/visual-validation.md for the scenario format.
##
## Determinism requires the runner's flags: --fixed-fps N (fixed time step) and a seeded RNG.
extends Node

const DRIVER_VERSION := 1
const MAX_FRAMES := 3600
const MAX_SNAPSHOTS := 60
const MAX_MESSAGES := 400
const MAX_ERRORS := 200
const MESSAGE_MAX_LEN := 300


## Captures engine errors/warnings and printed messages together with the current frame.
class DriverLogger:
	extends Logger
	var mutex := Mutex.new()
	var frame := 0
	var errors: Array[Dictionary] = []
	var messages: Array[Dictionary] = []
	var dropped_errors := 0
	var dropped_messages := 0

	func _log_error(
		function: String,
		file: String,
		line: int,
		code: String,
		rationale: String,
		_editor_notify: bool,
		error_type: int,
		_script_backtraces: Array
	) -> void:
		mutex.lock()
		if errors.size() < MAX_ERRORS:
			(
				errors
				. append(
					{
						"frame": frame,
						"type": ["error", "warning", "script", "shader"][clampi(error_type, 0, 3)],
						"text": (rationale if rationale != "" else code).left(MESSAGE_MAX_LEN),
						"where": "%s:%d (%s)" % [file.get_file(), line, function],
					}
				)
			)
		else:
			dropped_errors += 1
		mutex.unlock()

	func _log_message(message: String, error: bool) -> void:
		mutex.lock()
		if messages.size() < MAX_MESSAGES:
			messages.append({"frame": frame, "stderr": error, "text": message.strip_edges().left(MESSAGE_MAX_LEN)})
		else:
			dropped_messages += 1
		mutex.unlock()


var _scenario: Dictionary = {}
var _out_dir := ""
var _frame := 0
var _total_frames := 0
var _ops_by_frame := {}
var _snapshot_frames := {}
var _logger := DriverLogger.new()
var _frame_hashes := PackedStringArray()
var _hash_every_frame := true
var _probes: Array = []
var _probe_trail: Array = []
var _snapshots: Array[Dictionary] = []
var _op_log: Array[Dictionary] = []
var _held_actions := {}
var _finished := false
var _started_msec := 0
# Event anchor: scenarios whose timing depends on async work (threaded scene loading) wait for a scene to
# become current and then count frames from there ("rel": true ops/snapshots). Only frames at/after the
# anchor feed the determinism digests; the anchor frame itself is reported as timing-variable.
var _anchor_scene := ""
var _anchor_frame := -1
var _anchor_after := 0
var _rel_ops := {}
var _rel_snapshot_frames := {}
# Scene-event snapshots ("when_scene": path, "frames_after": n): taken n frames after that scene FIRST became the
# current one, whatever the absolute frame is. For transient screens (the loading screen) whose absolute frame
# depends on the speed of threaded loading and the machine load.
var _scene_first_frame := {}  # scene path -> first frame seen as current
var _event_snapshots: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keep running even if the game pauses the tree
	CardAim.deterministic_input = true  # a real mouse over the window must not change a scripted run
	var args := _parse_user_args()
	if not args.has("scenario"):
		push_error("ScenarioDriver: missing --scenario=<path>")
		get_tree().quit(2)
		return
	_out_dir = args.get("out", "user://scenario_out").simplify_path()
	DirAccess.make_dir_recursive_absolute(_out_dir.path_join("snapshots"))
	_scenario = _load_json(args["scenario"])
	if _scenario.is_empty():
		push_error("ScenarioDriver: invalid scenario file %s" % args["scenario"])
		get_tree().quit(2)
		return

	_total_frames = mini(int(_scenario.get("frames", 60)), MAX_FRAMES)
	_hash_every_frame = bool(_scenario.get("hash_every_frame", true))
	_probes = _scenario.get("probes", [])
	_started_msec = Time.get_ticks_msec()
	OS.add_logger(_logger)

	# Deterministic initial conditions.
	seed(int(_scenario.get("seed", 1234)))
	_prepare_user_data(_scenario.get("user_data", {}))
	_index_ops(_scenario.get("inputs", []))
	for s in _scenario.get("snapshots", []):
		if s.has("when_scene"):
			_event_snapshots.append(
				{"scene": str(s["when_scene"]), "after": int(s.get("frames_after", 1)), "name": str(s["name"])}
			)
		elif bool(s.get("rel", false)):
			_rel_snapshot_frames[int(s["frame"])] = str(s["name"])
		else:
			_snapshot_frames[int(s["frame"])] = str(s["name"])
	var anchor: Dictionary = _scenario.get("anchor", {})
	_anchor_scene = str(anchor.get("scene", ""))
	_anchor_after = int(anchor.get("frames_after", 30))
	RenderingServer.frame_post_draw.connect(_on_frame_post_draw)


func _process(_delta: float) -> void:
	if _finished:
		return
	_logger.frame = _frame
	var current := get_tree().current_scene
	if current != null and not _scene_first_frame.has(current.scene_file_path):
		_scene_first_frame[current.scene_file_path] = _frame
	if _anchor_scene != "" and _anchor_frame < 0:
		var cs := get_tree().current_scene
		if cs != null and cs.scene_file_path == _anchor_scene:
			_anchor_frame = _frame
	for op in _ops_by_frame.get(_frame, []):
		_apply_op(op)
	if _anchor_frame >= 0:
		for op in _rel_ops.get(_frame - _anchor_frame, []):
			_apply_op(op)
	if _anchor_scene != "":
		if _anchor_frame >= 0 and _frame - _anchor_frame >= _anchor_after:
			_finish()
		elif _frame >= _total_frames:
			_finish("anchor_timeout")
	elif _frame >= _total_frames:
		_finish()


## Runs after the frame's image is on the viewport texture: this is where we hash/capture it.
func _on_frame_post_draw() -> void:
	if _finished:
		return
	var f := _frame
	var snap_name := ""
	if _snapshot_frames.has(f):
		snap_name = _snapshot_frames[f]
	elif _anchor_frame >= 0 and _rel_snapshot_frames.has(f - _anchor_frame):
		snap_name = _rel_snapshot_frames[f - _anchor_frame]
	for event in _event_snapshots:
		if _scene_first_frame.has(event["scene"]) and f - int(_scene_first_frame[event["scene"]]) == event["after"]:
			snap_name = event["name"]
	var need_snapshot := snap_name != ""
	if _hash_every_frame or need_snapshot:
		var img := get_viewport().get_texture().get_image()
		if img != null and not img.is_empty():
			if _hash_every_frame:
				_frame_hashes.append(_sha256_hex(img.get_data()).left(16))
			if need_snapshot and _snapshots.size() < MAX_SNAPSHOTS:
				_save_snapshot(f, snap_name, img)
		elif need_snapshot:
			push_error("ScenarioDriver: viewport image unavailable (headless?) at frame %d" % f)
	if _probes.size() > 0:
		_probe_trail.append(_sample_probes(f))
	_frame += 1


# ---- scenario operations -----------------------------------------------------------------------


func _index_ops(ops: Array) -> void:
	for op in ops:
		var f := int(op.get("frame", 0))
		var rel := bool(op.get("rel", false))  # frame counted from the anchor instead of from the start
		match str(op.get("op", "")):
			"hold":  # sugar: press at frame, release at "until"
				_add_op(
					f,
					{"op": "action", "action": op["action"], "pressed": true, "strength": op.get("strength", 1.0)},
					rel
				)
				_add_op(int(op["until"]), {"op": "action", "action": op["action"], "pressed": false}, rel)
			_:
				_add_op(f, op, rel)


func _add_op(frame: int, op: Dictionary, rel := false) -> void:
	var table := _rel_ops if rel else _ops_by_frame
	if not table.has(frame):
		table[frame] = []
	table[frame].append(op)


func _apply_op(op: Dictionary) -> void:
	var kind := str(op.get("op", ""))
	var ok := true
	match kind:
		"action":
			var e := InputEventAction.new()
			e.action = str(op["action"])
			e.pressed = bool(op.get("pressed", true))
			e.strength = float(op.get("strength", 1.0 if e.pressed else 0.0))
			Input.parse_input_event(e)
		"touch":
			var t := InputEventScreenTouch.new()
			t.index = int(op.get("index", 0))
			t.position = _to_window(_expr(op["pos"]))
			t.pressed = bool(op.get("pressed", true))
			Input.parse_input_event(t)
		"drag":
			var d := InputEventScreenDrag.new()
			d.index = int(op.get("index", 0))
			d.position = _to_window(_expr(op["pos"]))
			d.relative = get_viewport().get_final_transform().basis_xform(_expr(op.get("relative", "Vector2(0, 0)")))
			Input.parse_input_event(d)
		"mouse":  # a REAL mouse button event (device 0), as opposed to the mouse emulated from a touch
			var m := InputEventMouseButton.new()
			m.button_index = int(op.get("button", MOUSE_BUTTON_LEFT))
			m.pressed = bool(op.get("pressed", true))
			m.position = _to_window(_expr(op["pos"]))
			m.device = int(op.get("device", 0))
			m.global_position = m.position
			m.button_mask = (1 << (m.button_index - 1)) if m.pressed else 0
			Input.parse_input_event(m)
		"mouse_move":  # scripted mouse MOTION: "pos" = screen coords; "world" = world point
			var mm := InputEventMouseMotion.new()
			var canvas_pos: Vector2
			if op.has("world"):
				canvas_pos = get_viewport().get_canvas_transform() * (_expr(op["world"]) as Vector2)
			else:
				canvas_pos = _expr(op["pos"])
			mm.position = _to_window(canvas_pos)
			mm.global_position = mm.position
			mm.device = CardAim.SCRIPTED_DEVICE
			Input.parse_input_event(mm)
		"aim":  # forces the CardAim direction: "angle_deg" (0 = right, 90 = down), or "world" (a point), or "clear"
			var ca := _node(str(op.get("node", "Player/CardAim"))) as CardAim
			if ca == null:
				ok = false
			elif op.get("clear", false):
				ca.aim_override = Vector2.ZERO
			elif op.has("angle_deg"):
				ca.aim_override = Vector2.from_angle(deg_to_rad(float(op["angle_deg"])))
			elif op.has("world"):
				ca.aim_override = ((_expr(op["world"]) as Vector2) - ca.global_position).normalized()
			else:
				ok = false
		"key":
			var k := InputEventKey.new()
			k.keycode = int(op["keycode"])
			k.physical_keycode = int(op["keycode"])
			k.pressed = bool(op.get("pressed", true))
			Input.parse_input_event(k)
		"set":
			var n := _node(str(op["node"]))
			if n:
				n.set_indexed(NodePath(str(op["prop"])), _expr(op["value"]))
			else:
				ok = false
		"call":
			var n2 := _node(str(op["node"]))
			if n2 and n2.has_method(str(op["method"])):
				var argv: Array = []
				for a in op.get("args", []):
					argv.append(_expr(a))
				n2.callv(str(op["method"]), argv)
			else:
				ok = false
		"spawn":
			var parent := _node(str(op.get("parent", ".")))
			var packed := load(str(op["scene"])) as PackedScene
			if parent and packed:
				var inst := packed.instantiate()
				if op.has("name"):
					inst.name = str(op["name"])
				parent.add_child(inst)
				if op.has("pos") and inst is Node2D:
					(inst as Node2D).global_position = _expr(op["pos"])
			else:
				ok = false
		"clear_enemies":  # Sprint 09A: frees every node of the "enemies" group (an empty arena for variant scenarios)
			for old in get_tree().get_nodes_in_group("enemies"):
				old.queue_free()
		"spawn_enemy":  # Sprint 09A: {"id": "eye_t2", "pos": "Vector2(x, y)", "name": "...", "chase": 0 (optional range)}
			var enemy := EnemyCatalog.spawn(StringName(str(op["id"])), _node(str(op.get("parent", "."))), _expr(op["pos"]))
			if enemy == null:
				ok = false
			else:
				if op.has("name"):
					enemy.name = str(op["name"])
				if op.has("chase"):
					enemy.set(&"tracking_distance", int(op["chase"]))
		"spawn_wall":  # test-only wall obstacle (layer 4): {"pos": "Vector2(x, y)", "size": "Vector2(w, h)", "name": "..."}
			var wall := StaticBody2D.new()
			wall.collision_layer = 8
			wall.name = str(op.get("name", "TestWall"))
			var cs := CollisionShape2D.new()
			var rect := RectangleShape2D.new()
			rect.size = _expr(op["size"])
			cs.shape = rect
			wall.add_child(cs)
			var wall_parent := get_tree().current_scene
			if wall_parent:
				wall_parent.add_child(wall)
				wall.global_position = _expr(op["pos"])
			else:
				ok = false
		"change_scene":
			get_tree().change_scene_to_file(str(op["scene"]))
		"wait":
			pass
		"quit":
			_total_frames = _frame
		_:
			ok = false
	_op_log.append({"frame": _frame, "op": kind, "ok": ok})
	if not ok:
		push_error("ScenarioDriver: op '%s' failed at frame %d: %s" % [kind, _frame, JSON.stringify(op)])


## Resolves a node path relative to the current scene ("Player/Health"), "/root/..." absolute, or ".".
func _node(path: String) -> Node:
	var scene := get_tree().current_scene
	if path.begins_with("/root"):
		return get_node_or_null(path)
	if scene == null:
		return null
	return scene if path == "." else scene.get_node_or_null(path)


## Scenario positions are CANVAS coordinates (what Controls see). Events injected with Input.parse_input_event
## are interpreted as WINDOW coordinates and mapped back through the stretch transform, so convert first.
func _to_window(canvas_pos: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * canvas_pos


## Decodes a value expression: strings are parsed with str_to_var ("Vector2(10, 20)"), others pass through.
func _expr(v: Variant) -> Variant:
	if v is Dictionary and v.has("node_center"):
		# {"node_center": "/root/Hud/.../Base", "offset": "Vector2(40, 0)"} -> centre of a Control's rect + offset
		var target := _node(str(v["node_center"]))
		var offset := _expr(v.get("offset", "Vector2(0, 0)")) as Vector2
		if target is Control:
			return (target as Control).get_global_rect().get_center() + offset
		if target is TouchScreenButton:
			var b := target as TouchScreenButton
			var btn_size := b.texture_normal.get_size() * b.global_scale if b.texture_normal else Vector2.ZERO
			return b.global_position + btn_size / 2.0 + offset
		if target is Node2D:
			return (target as Node2D).global_position + offset
		push_error("ScenarioDriver: node_center target not found/unsupported: %s" % v["node_center"])
		return Vector2.ZERO
	if v is String:
		var parsed: Variant = str_to_var(v)
		return parsed if parsed != null else v
	return v


# ---- user data (the scenario's base attributes) ------------------------------------------------


## Scenario "user_data": {"max_health": 9}. Sets the base max health of the scenario (PlayerBaseStats); nothing is
## written to disk any more (the legacy user_data.tres is retired, M4.4).
func _prepare_user_data(spec: Dictionary) -> void:
	# the max health of the scenario now comes from PlayerBaseStats (the legacy save no longer owns it)
	# (the legacy "deck" entries of old scenarios fed the retired consumable-card hand: ignored)
	PlayerBaseStats.max_health_override = int(spec.get("max_health", -1)) if not spec.is_empty() else -1
	_isolate_profile()


## A scenario NEVER reads or writes the player's real profile: it gets a throw-away store and a fresh profile, so an
## upgrade used inside a scenario cannot change the player's progress (and the scenario cannot depend on it).
func _isolate_profile() -> void:
	var folder := "user://_scenario"
	DirAccess.make_dir_recursive_absolute(folder)
	for f in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder + "/" + f)
	Globals.profile_store = ProfileStore.new(folder + "/profile.json")
	Globals.profile_store.legacy_dir = folder + "/legacy"
	Globals.profile = PlayerProfile.create_new(4242)


# ---- probes / snapshots / report -----------------------------------------------------------------


## probes: [{"name":"player_pos","node":"Player","prop":"global_position"}, ...]
func _sample_probes(f: int) -> Dictionary:
	var sample := {"frame": f}
	for p in _probes:
		var target: Object = get_tree() if str(p["node"]) == "@tree" else _node(str(p["node"]))
		if target == null:
			sample[str(p["name"])] = "<missing>"
		elif p.has("method"):  # zero-argument getter, e.g. get_child_count
			sample[str(p["name"])] = _probe_value(target.call(str(p["method"])))
		else:
			sample[str(p["name"])] = _probe_value(target.get_indexed(NodePath(str(p["prop"]))))
	return sample


## Probe values must be deterministic text: Objects print instance ids, so reduce them to a stable form.
func _probe_value(v: Variant) -> String:
	if v is Object:
		return "<null>" if v == null else "<%s>" % (v as Object).get_class()
	return var_to_str(v)


func _save_snapshot(f: int, snap_name: String, img: Image) -> void:
	var file := "snapshots/%s.png" % snap_name
	var full := _out_dir.path_join(file)
	var err := img.save_png(full)
	var entry := {
		"name": snap_name,
		"frame": f,
		"file": file,
		"save_error": err,
		"sha256": _sha256_hex(img.get_data()),
		"size": [img.get_width(), img.get_height()],
		"state": _strip_frames([_sample_probes(f)])[0] if _probes.size() > 0 else {},
		"errors_so_far": _logger.errors.size(),
	}
	_snapshots.append(entry)


func _finish(result := "completed") -> void:
	_finished = true
	var scene := get_tree().current_scene
	# With an anchor, only frames at/after it are deterministic: digests cover that part only.
	var from := maxi(_anchor_frame, 0)
	var digest_hashes := _frame_hashes.slice(from)
	var digest_probes := _probe_trail.slice(from)
	var report := {
		"driver_version": DRIVER_VERSION,
		"scenario": _scenario.get("name", "unnamed"),
		"description": _scenario.get("description", ""),
		"result": result,
		"expect": _scenario.get("expect", []),
		"image_determinism": bool(_scenario.get("image_determinism", true)),
		"image_determinism_reason": str(_scenario.get("image_determinism_reason", "")),
		"ssim_min": float(_scenario.get("ssim_min", 0.995)),
		"anchor_scene": _anchor_scene,
		"anchor_frame": _anchor_frame,  # timing-variable by design (async loading); informational
		"digest_from_frame": from,
		"godot": Engine.get_version_info().get("string", ""),
		"renderer":
		"%s/%s" % [RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_current_rendering_method()],
		"gpu": RenderingServer.get_video_adapter_name(),
		"viewport_size": [get_viewport().size.x, get_viewport().size.y],
		"fps": int(_scenario.get("fps", 30)),  # enforced by the runner's --fixed-fps flag
		"physics_ticks_per_second": Engine.physics_ticks_per_second,
		"seed": int(_scenario.get("seed", 1234)),
		"frames": _total_frames,
		"wall_ms": Time.get_ticks_msec() - _started_msec,
		"final_scene": scene.scene_file_path if scene else "",
		"node_count": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"snapshots": _snapshots,
		"frame_hash_count": _frame_hashes.size(),
		"frame_hash_trail": _frame_hashes,
		"trail_digest": _sha256_hex(",".join(digest_hashes).to_utf8_buffer()),
		"probe_trail": _probe_trail,
		"probe_digest": _sha256_hex(JSON.stringify(_strip_frames(digest_probes)).to_utf8_buffer()),
		"ops": _op_log,
		"errors": _logger.errors,
		"errors_dropped": _logger.dropped_errors,
		"messages": _logger.messages,
		"messages_dropped": _logger.dropped_messages,
	}
	var f := FileAccess.open(_out_dir.path_join("report.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(report, "\t"))
		f.close()
	get_tree().quit(0)


# ---- helpers ---------------------------------------------------------------------------------


## Probe samples carry absolute frame numbers; with an anchor those differ between runs, so the digest
## ignores them (the ORDER of samples is what matters).
func _strip_frames(samples: Array) -> Array:
	return samples.map(
		func(s: Dictionary) -> Dictionary:
			var c := s.duplicate()
			c.erase("frame")
			return c
	)


func _parse_user_args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			var kv := a.substr(2).split("=", true, 1)
			out[kv[0]] = kv[1]
	return out


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}


func _sha256_hex(bytes: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()
