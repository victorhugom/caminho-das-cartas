class_name PerfProfile
extends RefCounted
## Graphics quality for weak / high-resolution screens (PERF-01). Two profiles, chosen in Configurações > Vídeo:
##   ALTA          the game as authored (canvas_items stretch: every pixel of a 2304x1440 tablet is shaded and lit)
##   DESEMPENHO    renders the 2D world at the design resolution (viewport stretch: ~4x fewer pixels to shade and
##                 to light on a Galaxy Tab class screen, scaled up by an exact factor, so the pixel art stays crisp),
##                 turns shadows off on every light and drops the glow lights of projectiles
## The default on Android is DESEMPENHO, on desktop ALTA. UI units do not change (the design canvas stays 1152x648).
## The profile is a player preference (its own file), never part of a save. A FPS / draw-call overlay can be shown to
## measure the effect on the device.

enum Quality { HIGH, PERFORMANCE }

const PATH := "user://performance.cfg"
const NAMES: Array[String] = ["Alta", "Desempenho"]

static var quality := Quality.HIGH
static var show_fps := false
static var _loaded := false
static var _hooked := false


static func default_quality() -> Quality:
	return Quality.PERFORMANCE if MenuSettings.is_mobile() else Quality.HIGH


## Loads the preference (once), applies it and hooks the light tuning for every node that enters the tree.
static func install(tree: SceneTree) -> void:
	if not _loaded:
		load_settings()
	apply(tree)
	if not _hooked:
		_hooked = true
		tree.node_added.connect(func(node: Node) -> void: tune_node(node))


static func load_settings(path := PATH) -> void:
	_loaded = true
	var cfg := ConfigFile.new()
	var ok := cfg.load(path) == OK
	var raw: Variant = cfg.get_value("video", "quality", int(default_quality())) if ok else int(default_quality())
	quality = Quality.PERFORMANCE if raw is int and int(raw) == int(Quality.PERFORMANCE) else Quality.HIGH
	if ok and not (raw is int):
		quality = default_quality()
	show_fps = bool(cfg.get_value("video", "show_fps", false)) if ok else false


static func save_settings(path := PATH) -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("video", "quality", int(quality))
	cfg.set_value("video", "show_fps", show_fps)
	return cfg.save(path)


static func set_quality(value: Quality, tree: SceneTree) -> void:
	quality = value
	save_settings()
	apply(tree)


static func set_show_fps(on: bool) -> void:
	show_fps = on
	save_settings()


## Stretch mode and the lights already in the tree. (Switching back to ALTA restores lights on the next scene.)
static func apply(tree: SceneTree) -> void:
	var root := tree.root
	root.content_scale_mode = (
		Window.CONTENT_SCALE_MODE_VIEWPORT if quality == Quality.PERFORMANCE else Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	)
	if quality == Quality.PERFORMANCE:
		for light in root.find_children("*", "Light2D", true, false):
			tune_node(light)


## DESEMPENHO: no light casts shadows; the small glow lights of projectiles (many alive at once) are switched off.
static func tune_node(node: Node) -> void:
	if quality != Quality.PERFORMANCE or not (node is Light2D):
		return
	var light := node as Light2D
	light.shadow_enabled = false
	var parent := light.get_parent()
	if parent != null and parent is Area2D and String(parent.scene_file_path).containsn("projectile"):
		light.enabled = false
