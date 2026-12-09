class_name ManaOrbs
extends Control
## Mana as a row of blue spheres (M4.5; Sprint 05, D-115): each sphere is ONE unit of mana, and there are exactly as
## many
## spheres as UNLOCKED units (3 at the start ... 10 at most): no locked slots, no placeholders. A sphere is empty,
## full or
## filling RADIALLY, from the centre outwards, with an area proportional to the real fraction (the core radius grows
## with sqrt(fraction)); they fill one after the other, so the row is always the true balance.
##
## Pixel art drawn in code on a coarse grid (CELL px per cell), placeholder look: the final art is M8. The displayed
## value (`shown`) chases the real one (`pool.current`) fast, so the picture is always the true mana within a
## fraction of a second; the juice (pulses, new sphere) only decorates it. Animation runs on the game
## clock (_process delta), so the ritual's slow motion slows it too and a paused game freezes it.

const MP_PER_ORB := 1.0
## cell grid of the geometry probes (the area law); the drawing itself is the approved 24 px orb (UiTokens.ORB)
const CELL := 1.0
## outline radius / interior radius in cells; the halo extends HALO cells beyond the outline
const R_OUT := 8.0
const R_IN := 7.0
const HALO := 1.2
const GRID := 9  # cells from the centre to the edge of the grid (covers R_OUT + HALO)
const GAP := 4.0
## units per second the displayed value moves: up (an orb pickup fills quickly, the 0.5 unit/s regeneration is
## followed 1:1) and down (a cast contracts quickly)
const RATE_UP := 16.0
const RATE_DOWN := 28.0
const PULSE_SECONDS := 0.4
const SPEND_SECONDS := 0.18
const DENIED_SECONDS := 0.4
const APPEAR_SECONDS := 0.45

const COL_EDGE := Color(0.30, 0.52, 0.95)
const COL_EDGE_FULL := Color(0.55, 0.78, 1.0)
const COL_EMPTY := Color(0.03, 0.05, 0.13)
const COL_MID := Color(0.25, 0.48, 0.96)
const COL_BRIGHT := Color(0.62, 0.84, 1.0)
const COL_CORE := Color(0.92, 0.97, 1.0)
const COL_PULSE := Color(0.88, 0.97, 1.0)
const COL_DENIED := Color(1.0, 0.25, 0.3)
const COL_SPEND := Color(0.75, 0.82, 1.0)

## the pool whose value is drawn
var pool: ManaPool
## the value on screen (MP); converges to pool.current
var shown := 0.0
## how many spheres exist on screen (a new one materialises when the maximum grows)
var count := 0
## probes (tests and scenarios read them)
var kill_pulses := 0
var spend_flashes := 0
var materialized := 0
var denied_flashes := 0

var _appear: Array[float] = []  # 0..1 per sphere (1 = fully materialised)
var _pulse: Array[float] = []  # seconds left of the kill pulse per sphere
var _spend: Array[float] = []  # seconds left of the spend flash per sphere
var _denied := 0.0
static var _cells: Array[Vector3] = []  # (x, y, distance of the cell centre to the sphere centre)


## Number of spheres for a maximum (rounded up: a 35 MP maximum still shows the partial 4th sphere).
static func orb_count(maximum: float) -> int:
	return maxi(ceili(maximum / MP_PER_ORB - 1e-6), 0)


## Fill of sphere `index` (0-based) for a mana value: 0 empty .. 1 full. Spheres fill one after the other.
static func orb_fraction(value: float, index: int) -> float:
	return clampf((value - MP_PER_ORB * index) / MP_PER_ORB, 0.0, 1.0)


## Radius (in cells) of the lit core of a sphere with this fraction: area proportional to the fraction.
static func core_radius(fraction: float) -> float:
	return R_IN * sqrt(clampf(fraction, 0.0, 1.0))


## Number of interior cells lit for a fraction (what the drawing does, exposed so a test can check the area law).
static func lit_cells(fraction: float) -> int:
	var radius := core_radius(fraction)
	var n := 0
	for cell in _grid():
		if cell.z <= R_IN and fraction > 0.0 and cell.z <= radius:
			n += 1
	return n


static func interior_cells() -> int:
	var n := 0
	for cell in _grid():
		if cell.z <= R_IN:
			n += 1
	return n


static func _grid() -> Array[Vector3]:
	if _cells.is_empty():
		for y in range(-GRID, GRID):
			for x in range(-GRID, GRID):
				var d := Vector2(x + 0.5, y + 0.5).length()
				if d <= R_OUT + HALO:
					_cells.append(Vector3(x, y, d))
	return _cells


func bind(new_pool: ManaPool) -> void:
	pool = new_pool
	shown = pool.current
	_resize(orb_count(pool.maximum), false)
	if not pool.gained.is_connected(_on_gained):
		pool.gained.connect(_on_gained)
		pool.spent.connect(_on_spent)


## Real fill of sphere `index` (from the pool) and fill on screen (from `shown`): probes.
func real_fraction(index: int) -> float:
	return orb_fraction(pool.current, index) if pool else 0.0


func shown_fraction(index: int) -> float:
	return orb_fraction(shown, index)


## Probes: 1 while the kill pulse / spend flash of a sphere is running, and its materialisation progress (0..1).
func pulse_left(index: int) -> int:
	return 1 if _pulse[index] > 0.0 else 0


func spend_left(index: int) -> int:
	return 1 if _spend[index] > 0.0 else 0


func appear_of(index: int) -> float:
	return _appear[index]


func is_settled() -> bool:
	return pool != null and absf(shown - pool.current) < 0.01


## The cast was refused for lack of mana: every sphere blinks red.
func flash_denied() -> void:
	_denied = DENIED_SECONDS
	denied_flashes += 1


func _on_gained(amount: float, source: StringName) -> void:
	if source != &"kill" and source != &"orb":
		return  # natural regeneration needs no pulse: the slow growth of the core is its feedback
	var to := pool.current
	var from := to - amount
	for i in count:
		var lo := MP_PER_ORB * i
		if to > lo and from < lo + MP_PER_ORB:
			_pulse[i] = PULSE_SECONDS
	kill_pulses += 1


func _on_spent(amount: float) -> void:
	var to := pool.current
	var from := to + amount
	for i in count:
		var lo := MP_PER_ORB * i
		if from > lo and to < lo + MP_PER_ORB:
			_spend[i] = SPEND_SECONDS
	spend_flashes += 1


func _resize(total: int, animate: bool) -> void:
	while _appear.size() < total:
		_appear.append(0.0 if animate else 1.0)
		_pulse.append(0.0)
		_spend.append(0.0)
		if animate:
			materialized += 1
	while _appear.size() > total:
		_appear.pop_back()
		_pulse.pop_back()
		_spend.pop_back()
	count = total
	var width := maxf(total * float(UiTokens.ORB) + maxf(total - 1.0, 0.0) * GAP, 0.0)
	custom_minimum_size = Vector2(width, float(UiTokens.ORB))
	queue_redraw()


func _process(delta: float) -> void:
	if pool == null:
		return
	var total := orb_count(pool.maximum)
	if total != count:
		_resize(total, total > count)
	var target := pool.current
	if shown < target:
		shown = minf(shown + RATE_UP * delta, target)
	elif shown > target:
		shown = maxf(shown - RATE_DOWN * delta, target)
	for i in count:
		_appear[i] = minf(_appear[i] + delta / APPEAR_SECONDS, 1.0)
		_pulse[i] = maxf(_pulse[i] - delta, 0.0)
		_spend[i] = maxf(_spend[i] - delta, 0.0)
	_denied = maxf(_denied - delta, 0.0)
	queue_redraw()


func _draw() -> void:
	var side := float(UiTokens.ORB)
	var tex := UiTokens.icon("mana", UiTokens.ORB)
	for i in count:
		var centre := Vector2(i * (side + GAP) + side / 2.0, side / 2.0)
		var grow := _appear[i]
		var scale_now := 1.0 if grow >= 1.0 else clampf(1.0 - pow(1.0 - grow, 3.0), 0.0, 1.0)
		draw_set_transform(centre, 0.0, Vector2(scale_now, scale_now))
		_draw_orb(tex, shown_fraction(i), _pulse[i] / PULSE_SECONDS, _spend[i] / SPEND_SECONDS)
		if grow < 1.0:  # a new unit: a ring expands around it while it materialises
			draw_arc(Vector2.ZERO, side / 2.0 + 2.0 + grow * 9.0, 0.0, TAU, 28, Color(COL_PULSE, 1.0 - grow), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## One unit = the approved mana orb art (24 px, nearest). Empty = the dark orb; the lit orb is revealed through a disc
## from the centre outwards whose AREA is proportional to the fraction (the same law as before, now textured).
func _draw_orb(tex: Texture2D, fraction: float, pulse: float, spend: float) -> void:
	var half := UiTokens.ORB / 2.0
	var box := Rect2(-half, -half, UiTokens.ORB, UiTokens.ORB)
	var denied := _denied / DENIED_SECONDS
	draw_texture_rect(tex, box, false, Color(0.2, 0.22, 0.3).lerp(Color(0.5, 0.2, 0.25), denied * 0.6))
	if fraction >= 0.999:
		draw_texture_rect(tex, box, false, Color.WHITE)
	elif fraction > 0.0:
		var r := maxf(half * sqrt(fraction), 1.0)
		var points := PackedVector2Array()
		var uvs := PackedVector2Array()
		for k in 24:
			var a := TAU * k / 24.0
			var pt := Vector2(cos(a), sin(a)) * r
			points.append(pt)
			uvs.append((pt + Vector2(half, half)) / UiTokens.ORB)
		draw_polygon(points, PackedColorArray([Color.WHITE]), uvs, tex)
	if pulse > 0.0:
		draw_arc(Vector2.ZERO, half + 1.0, 0.0, TAU, 28, Color(COL_PULSE, pulse), 2.0)
	if spend > 0.0:
		draw_arc(Vector2.ZERO, half, 0.0, TAU, 28, Color(COL_SPEND, spend), 2.0)
	if denied > 0.0:  # refused: a red ring (the cards shake and show how many units are missing)
		draw_arc(Vector2.ZERO, half, 0.0, TAU, 28, Color(COL_DENIED, minf(denied * 1.5, 1.0)), 3.0)
