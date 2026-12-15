class_name TouchLayoutPrefs
extends RefCounted
## Player preferences of the touch controls (UI Polish V02): where each control sits, how big it is, how opaque the
## overlay is and the stick dead zones. Stored in its OWN file (`user://touch_layout.cfg`), never in the run save, so a
## new game or a reset keeps them. Positions are the control CENTRE normalised to the safe area (0..1 on both axes), so
## the same file works on any ratio and resolution. An id with no entry keeps the approved factory position: the
## default layout is the absence of preferences, never a copy of it. Invalid files / values fall back to the default.

const PATH := "user://touch_layout.cfg"
const IDS: Array[String] = ["move", "aim", "action", "dodge", "ultimate", "interact", "inventory"]
const LABELS := {
	"move": "Analógico de movimento",
	"aim": "Analógico de mira",
	"action": "Botão de ação",
	"dodge": "Esquiva",
	"ultimate": "Ultimate",
	"interact": "Agir",
	"inventory": "Inventário",
}
const SCALE_MIN := 0.6
const SCALE_MAX := 1.6
const OPACITY_MIN := 0.3
const MOVE_DEAD_RANGE := Vector2(0.05, 0.30)
const AIM_DEAD_RANGE := Vector2(0.10, 0.40)

static var _current: TouchLayoutPrefs

var positions := {}  # id -> Vector2 (normalised centre); absent = factory position
var scales := {}  # id -> float; absent = 1.0
var opacity := 1.0
var move_dead_zone := TouchAimRouter.STICK_DEAD_ZONE
var aim_dead_zone := TouchAimRouter.AIM_DEAD_ZONE


## The preferences the game uses now (loaded once from disk; the editor replaces them on save).
static func current() -> TouchLayoutPrefs:
	if _current == null:
		_current = TouchLayoutPrefs.load_from(PATH)
	return _current


static func set_current(prefs: TouchLayoutPrefs) -> void:
	_current = prefs


## Reads `path`; a missing, corrupted or out-of-range file (or value) gives the factory default for that part.
static func load_from(path: String) -> TouchLayoutPrefs:
	var prefs := TouchLayoutPrefs.new()
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return prefs
	for id in IDS:
		var raw: Variant = cfg.get_value("positions", id, null)
		if raw is Vector2 and _finite(raw as Vector2):
			prefs.positions[id] = (raw as Vector2).clamp(Vector2.ZERO, Vector2.ONE)
		var scale_raw: Variant = cfg.get_value("scales", id, null)
		if (scale_raw is float or scale_raw is int) and is_finite(float(scale_raw)):
			prefs.scales[id] = clampf(float(scale_raw), SCALE_MIN, SCALE_MAX)
	prefs.opacity = _number(cfg.get_value("overlay", "opacity", 1.0), 1.0, OPACITY_MIN, 1.0)
	prefs.move_dead_zone = _number(
		cfg.get_value("overlay", "move_dead_zone", prefs.move_dead_zone),
		TouchAimRouter.STICK_DEAD_ZONE,
		MOVE_DEAD_RANGE.x,
		MOVE_DEAD_RANGE.y
	)
	prefs.aim_dead_zone = _number(
		cfg.get_value("overlay", "aim_dead_zone", prefs.aim_dead_zone),
		TouchAimRouter.AIM_DEAD_ZONE,
		AIM_DEAD_RANGE.x,
		AIM_DEAD_RANGE.y
	)
	return prefs


func save(path := PATH) -> Error:
	var cfg := ConfigFile.new()
	for id: String in positions:
		cfg.set_value("positions", id, positions[id])
	for id: String in scales:
		cfg.set_value("scales", id, scales[id])
	cfg.set_value("overlay", "opacity", opacity)
	cfg.set_value("overlay", "move_dead_zone", move_dead_zone)
	cfg.set_value("overlay", "aim_dead_zone", aim_dead_zone)
	return cfg.save(path)


func duplicate_prefs() -> TouchLayoutPrefs:
	var copy := TouchLayoutPrefs.new()
	copy.positions = positions.duplicate()
	copy.scales = scales.duplicate()
	copy.opacity = opacity
	copy.move_dead_zone = move_dead_zone
	copy.aim_dead_zone = aim_dead_zone
	return copy


## Back to the factory layout (everything, including opacity and dead zones).
func reset() -> void:
	positions.clear()
	scales.clear()
	opacity = 1.0
	move_dead_zone = TouchAimRouter.STICK_DEAD_ZONE
	aim_dead_zone = TouchAimRouter.AIM_DEAD_ZONE


func is_default() -> bool:
	return (
		positions.is_empty()
		and scales.is_empty()
		and is_equal_approx(opacity, 1.0)
		and is_equal_approx(move_dead_zone, TouchAimRouter.STICK_DEAD_ZONE)
		and is_equal_approx(aim_dead_zone, TouchAimRouter.AIM_DEAD_ZONE)
	)


func same_as(other: TouchLayoutPrefs) -> bool:
	return (
		positions == other.positions
		and scales == other.scales
		and is_equal_approx(opacity, other.opacity)
		and is_equal_approx(move_dead_zone, other.move_dead_zone)
		and is_equal_approx(aim_dead_zone, other.aim_dead_zone)
	)


func set_position_of(id: String, normalized: Vector2) -> void:
	if IDS.has(id) and _finite(normalized):
		positions[id] = normalized.clamp(Vector2.ZERO, Vector2.ONE)


func set_scale_of(id: String, value: float) -> void:
	if IDS.has(id) and is_finite(value):
		scales[id] = clampf(value, SCALE_MIN, SCALE_MAX)


func scale_of(id: String) -> float:
	return float(scales.get(id, 1.0))


func has_position(id: String) -> bool:
	return positions.has(id)


static func _finite(v: Vector2) -> bool:
	return is_finite(v.x) and is_finite(v.y)


static func _number(raw: Variant, fallback: float, low: float, high: float) -> float:
	if not (raw is float or raw is int) or not is_finite(float(raw)):
		return fallback
	return clampf(float(raw), low, high)
