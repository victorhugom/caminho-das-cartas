class_name EarthSpikes
extends Node2D
## Earth V04 (V22 handoff, D-110): the Earth card no longer fires a projectile. Spikes emerge one after another in a
## straight line along the aim, starting at the orbiting card, and the line stops at the first wall. Each spike hurts
## the enemy hurt boxes under it; the last one also bursts over an area. A target is hurt AT MOST ONCE per cast.
## Numbers: the defaults below are the module's own; each card sets its own through its SequentialDelivery (Sprint 03),
## the Earth card's numbers live in AbilityTuning (EARTH_SPIKE_*); damage, mana and cooldown are the card's own.
## Art: the six approved Terra V04 sheets (8 frames 32x32, 12 FPS, one-shot, pivot (16,25)).
## Ground plane (Sprint 01B): the card stays the visual origin of the cast (the "cast" sprite), but the line itself
## lies on the ground: it starts under the card at the caster's feet row (`ground_y`), so the spikes, their 14 px hit
## circles and the wall ray share the plane where feet and wall colliders live (an Eye's hurt box reaches 33 px up from
## its feet). Each spike is a node of its own under the cast's parent, so a y-sorting level orders it against the actors
## by its base.

signal finished

const SHEET_DIR := "res://assets/props/projectile/earth_v04/"
const SHEET_NAMES: Array[String] = ["cast", "dust", "small", "medium", "large", "aoe"]
const FRAMES := 8
const FPS := 12.0
const FRAME_SIZE := Vector2i(32, 32)
## base of the spike inside its 32x32 cell (the README's suggested local pivot)
const PIVOT := Vector2(16, 25)
## growing segments before the last spike (the last one always uses the "aoe" sheet)
const SEGMENT_SHEETS: Array[String] = ["small", "medium", "large"]

static var _frames_cache := {}

var damage := 0.0
var source: Node
## physics layers of the hurt boxes the spikes may hit (areas) and of what stops the line (bodies)
var hurt_mask := 256
var wall_mask := 12
var count := 5
var spacing := 32.0
var interval := 0.08
var hit_radius := 14.0
var sheet_dir := SHEET_DIR
var aoe_radius := 32.0

## state probes (tests and scenarios)
var direction := Vector2.RIGHT
var planned: Array[Vector2] = []  # world positions of the spikes this cast will raise
var spikes_spawned := 0
var ground_start := Vector2.ZERO  # where the line starts (the card's x, the feet row)
var _spike_nodes: Array[Node2D] = []
var targets_damaged := 0
var stopped_by_wall := false
var _damaged: Array[HurtBox] = []


## Creates and starts one cast under `parent`. `origin` = the card, `dir` = the aim (world space).
static func cast(
	parent: Node,
	origin: Vector2,
	dir: Vector2,
	def: AbilityDef,
	by: Node,
	mask: int,
	ground_y := NAN,
	settings: SequentialDelivery = null
) -> EarthSpikes:
	var spikes := EarthSpikes.new()
	if settings != null:
		spikes.count = settings.count
		spikes.spacing = settings.spacing
		spikes.interval = settings.interval
		spikes.hit_radius = settings.hit_radius
	if def.sheet_dir != "":
		spikes.sheet_dir = def.sheet_dir.trim_suffix("/") + "/"
	spikes.damage = def.damage_per_projectile()
	spikes.aoe_radius = def.area_radius
	spikes.source = by
	spikes.hurt_mask = mask
	spikes.wall_mask = mask
	parent.add_child(spikes)
	spikes.start(origin, dir, ground_y)
	return spikes


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	name = "EarthSpikes"


## Plans the line (stopped by the first wall) and raises one spike every `interval` seconds.
## `origin` = the card; `ground_y` = the feet row of the caster (NAN: the line starts at the card itself).
func start(origin: Vector2, dir: Vector2, ground_y := NAN) -> void:
	global_position = origin
	direction = dir.normalized()
	ground_start = origin if is_nan(ground_y) else Vector2(origin.x, ground_y)
	planned = plan_line(ground_start, direction)
	_add_sprite("cast", Vector2.ZERO)
	if planned.is_empty():
		_finish_later(0.0)
		return
	_raise(0)
	var tween := create_tween()
	for i in range(1, planned.size()):
		tween.tween_callback(_raise.bind(i)).set_delay(interval)
	_finish_later(interval * (planned.size() - 1))


## World positions of the spikes: one every `spacing` px along `dir`, none at or beyond the first wall.
func plan_line(origin: Vector2, dir: Vector2) -> Array[Vector2]:
	var reach := spacing * count
	var wall_distance := INF
	var query := PhysicsRayQueryParameters2D.create(origin, origin + dir * reach, wall_mask)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	query.hit_from_inside = true
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		wall_distance = origin.distance_to(hit["position"])
		stopped_by_wall = true
	var points: Array[Vector2] = []
	for i in range(1, count + 1):
		var distance := spacing * i
		if distance >= wall_distance:
			break
		points.append(origin + dir * distance)
	return points


func _raise(index: int) -> void:
	var point := planned[index]
	var last := index == planned.size() - 1
	var sheet := "aoe" if last else SEGMENT_SHEETS[mini(index, SEGMENT_SHEETS.size() - 1)]
	var spike := Node2D.new()
	spike.name = "Spike%d" % index
	spike.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	get_parent().add_child(spike)
	spike.global_position = point
	_spike_nodes.append(spike)
	_add_sprite("dust", Vector2.ZERO, spike)
	_add_sprite(sheet, Vector2.ZERO, spike)
	spikes_spawned += 1
	# som da progressao: cada espinho sobe mais forte e mais agudo; o ultimo (impacto final) e o mais cheio e grave
	var steps := maxi(planned.size() - 1, 1)
	var rise := float(index) / float(steps)
	var sound := {"volume_db": 0.0, "pitch": 0.88} if last else {"volume_db": -11.0 + 5.0 * rise, "pitch": 0.95 + 0.12 * rise}
	GlobalAudio.cue(&"card.earth_hit", point, sound)
	_hurt_around(point, hit_radius)
	if last:
		_hurt_around(point, aoe_radius)


## Hurts every hurt box inside `radius` of `point` that this cast did not hurt yet.
func _hurt_around(point: Vector2, radius: float) -> void:
	var query := PhysicsShapeQueryParameters2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	query.shape = circle
	query.transform = Transform2D(0.0, point)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	query.collision_mask = hurt_mask
	for info in get_world_2d().direct_space_state.intersect_shape(query, 32):
		var box := info["collider"] as HurtBox
		if box == null or _damaged.has(box) or not box.can_be_hurt:
			continue
		_damaged.append(box)
		targets_damaged += 1
		box.take_hit(damage, source)


func _add_sprite(sheet: String, local: Vector2, host: Node = self) -> void:
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = _frames(sheet_dir, sheet)
	sprite.centered = false
	sprite.offset = -PIVOT
	sprite.position = local
	host.add_child(sprite)
	sprite.play(&"default")


func _finish_later(after: float) -> void:
	var tween := create_tween()
	tween.tween_interval(after + FRAMES / FPS)
	tween.tween_callback(_finish)


func _finish() -> void:
	finished.emit()
	queue_free()


func _exit_tree() -> void:
	if Player.reparenting:
		return
	for spike in _spike_nodes:
		if is_instance_valid(spike):
			spike.queue_free()


static func _frames(dir: String, sheet: String) -> SpriteFrames:
	var key := dir + sheet
	if _frames_cache.has(key):
		return _frames_cache[key]
	var texture := load(key + ".png") as Texture2D
	var frames := SpriteFrames.new()
	frames.set_animation_loop(&"default", false)
	frames.set_animation_speed(&"default", FPS)
	for i in FRAMES:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(Vector2(i * FRAME_SIZE.x, 0), Vector2(FRAME_SIZE))
		frames.add_frame(&"default", atlas)
	_frames_cache[key] = frames
	return frames
