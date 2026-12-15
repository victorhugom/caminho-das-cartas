class_name ManaOrbs
extends Control
## Mana as a row of orbs (M4.5; Sprint 05, D-115; art V02 in Sprint 09B): each orb is ONE unit of mana, and there are
## exactly as many orbs as UNLOCKED units (3 at the start ... 10 at most): no locked slots, no placeholders.
## The energy GROWS PHYSICALLY inside the orb, centre outwards, as one of 11 frames of the native atlas
## (`mana_carga_11frames.png`, 24x24 cells: 0 = empty ... 10 = full). The frame is read straight from the REAL balance
## (`pool.current`): f = clamp(mana - i, 0, 1); full (10) only when the unit is really spendable (the ManaPool rule),
## otherwise floor(f * 10) capped at 9. No shader, mask, dark overlay or independent timer: the rejected V01 fill
## (darkening + radial mask) must not come back. Juice (pulse ring, spend flash, red refusal ring, a new orb
## materialising) only decorates it and runs on the game clock, so the ritual's slow motion and the pause affect it.

const ATLAS := "res://assets/ui/mana_v02/mana_carga_11frames.png"
const FRAME_PX := 24
const FRAMES := 11
const FULL_FRAME := 10
const MP_PER_ORB := 1.0
const GAP := 4.0
const SOCKET_PAD := 10.0  # native px of cradle on each side of the first / last unit
const PULSE_SECONDS := 0.4
const SPEND_SECONDS := 0.18
const DENIED_SECONDS := 0.4
const APPEAR_SECONDS := 0.45

const COL_PULSE := Color(0.88, 0.97, 1.0)
const COL_DENIED := Color(1.0, 0.25, 0.3)
const COL_SPEND := Color(0.75, 0.82, 1.0)

## the pool whose value is drawn
var pool: ManaPool
## mirror of the real balance (MP) for probes: the drawing reads pool.current directly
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


## Number of spheres for a maximum (rounded up: a 35 MP maximum still shows the partial 4th sphere).
static func orb_count(maximum: float) -> int:
	return maxi(ceili(maximum / MP_PER_ORB - 1e-6), 0)


## Fill of sphere `index` (0-based) for a mana value: 0 empty .. 1 full. Spheres fill one after the other.
static func orb_fraction(value: float, index: int) -> float:
	return clampf((value - MP_PER_ORB * index) / MP_PER_ORB, 0.0, 1.0)


## Atlas frame (0..10) of an orb with this fraction of a unit (0..1): the last frame only when the unit is full.
static func frame_for_fraction(fraction: float) -> int:
	if fraction >= 1.0 - 1e-6:  # the ManaPool tolerance (can_spend): a unit that can be spent is a full orb
		return FULL_FRAME
	return clampi(floori(maxf(fraction, 0.0) * 10.0 + 1e-6), 0, FULL_FRAME - 1)  # +1e-6: 3.4 - 3 = 0.3999..


static func frame_for(value: float, index: int) -> int:
	return frame_for_fraction(orb_fraction(value, index))


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # native pixel art, no mipmaps


func bind(new_pool: ManaPool) -> void:
	pool = new_pool
	shown = pool.current
	_resize(orb_count(pool.maximum), false)
	if not pool.gained.is_connected(_on_gained):
		pool.gained.connect(_on_gained)
		pool.spent.connect(_on_spent)


## Real fill of orb `index` (from the pool) and the frame on screen: probes.
func real_fraction(index: int) -> float:
	return orb_fraction(pool.current, index) if pool else 0.0


func shown_fraction(index: int) -> float:
	return orb_fraction(pool.current, index) if pool else 0.0


## frame of the atlas that orb `index` shows right now
func frame_of(index: int) -> int:
	return frame_for(pool.current, index) if pool else 0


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
	shown = pool.current  # the screen IS the real balance: no chasing value, no timer
	for i in count:
		_appear[i] = minf(_appear[i] + delta / APPEAR_SECONDS, 1.0)
		_pulse[i] = maxf(_pulse[i] - delta, 0.0)
		_spend[i] = maxf(_spend[i] - delta, 0.0)
	_denied = maxf(_denied - delta, 0.0)
	queue_redraw()


func _draw() -> void:
	var side := float(UiTokens.ORB)
	var atlas := UiTokens.texture(ATLAS)
	if count > 0:  # V02-fb1: the units sit in a cradle of the bar that grows with them
		var width := float(count) * side + float(count - 1) * GAP
		UiOrnament.draw_socket(self, Rect2(-SOCKET_PAD, 0.0, width + 2.0 * SOCKET_PAD, side), 1.5)
	for i in count:
		var centre := Vector2(i * (side + GAP) + side / 2.0, side / 2.0)
		var grow := _appear[i]
		var scale_now := 1.0 if grow >= 1.0 else clampf(1.0 - pow(1.0 - grow, 3.0), 0.0, 1.0)
		draw_set_transform(centre, 0.0, Vector2(scale_now, scale_now))
		_draw_orb(atlas, frame_of(i), _pulse[i] / PULSE_SECONDS, _spend[i] / SPEND_SECONDS)
		if grow < 1.0:  # a new unit: a ring expands around it while it materialises
			draw_arc(Vector2.ZERO, side / 2.0 + 2.0 + grow * 9.0, 0.0, TAU, 28, Color(COL_PULSE, 1.0 - grow), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## One unit = one cell of the native atlas (24 px, nearest), drawn unscaled and untinted; rings decorate it.
func _draw_orb(atlas: Texture2D, frame: int, pulse: float, spend: float) -> void:
	var half := UiTokens.ORB / 2.0
	var box := Rect2(-half, -half, UiTokens.ORB, UiTokens.ORB)
	var denied := _denied / DENIED_SECONDS
	draw_texture_rect_region(atlas, box, Rect2(frame * FRAME_PX, 0, FRAME_PX, FRAME_PX))
	if pulse > 0.0:
		draw_arc(Vector2.ZERO, half + 1.0, 0.0, TAU, 28, Color(COL_PULSE, pulse), 2.0)
	if spend > 0.0:
		draw_arc(Vector2.ZERO, half, 0.0, TAU, 28, Color(COL_SPEND, spend), 2.0)
	if denied > 0.0:  # refused: a red ring (the cards shake and show how many units are missing)
		draw_arc(Vector2.ZERO, half, 0.0, TAU, 28, Color(COL_DENIED, minf(denied * 1.5, 1.0)), 3.0)
