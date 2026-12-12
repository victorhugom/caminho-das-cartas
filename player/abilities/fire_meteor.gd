class_name FireMeteor
extends Node2D
## Fire V04 (V22 handoff, D-112): the Fire card no longer fires a projectile. The click confirms a ground point (the
## cursor, clamped to the card's range); the point is FIXED. The card conjures at the orbit (0.33 s), the meteor falls
## straight down onto the point (0.25 s) and the damage happens ONLY at the impact, in one area, once per enemy.
## Walls protect: a point inside a wall, or not reachable in a straight line from the caster, is refused (the Player
## spends nothing), and an enemy separated from the centre of the impact by a wall takes no damage.
## Numbers: the defaults below are the module's own; each card sets its own through its MeteorDelivery (Sprint 03), the
## Fire card's numbers live in AbilityTuning (FIRE_METEOR_*). Art: the approved Fogo V04 sheets (8 frames 32x32,
## pivot (16,16), head towards +X: the falling sheet is turned 90 degrees). Anticipation: the V03 telegraph art when the
## cast radius is the 32 px of the art (the Fire card), the procedural ring otherwise (see `telegraph_art_fits`).
## The cast runs on its own clock (_process), so it follows Engine.time_scale and pauses with the tree.

signal impacted
signal finished

const SHEET_DIR := "res://assets/props/projectile/fire_v04/"
const SHEET_NAMES: Array[String] = ["conjuracao", "percurso", "impacto"]
const FRAMES := 8
const FRAME_SIZE := Vector2i(32, 32)
const PIVOT := Vector2(16, 16)
## the impact sheet plays at its native 12 FPS; the other two are stretched over the authorised times
const IMPACT_FPS := 12.0
## obstacles that stop a line of sight: furniture (layer 3) + wall (layer 4), the same as CardAim.obstacle_mask
const WALL_LAYERS := 12
const HEAT := Color(1.0, 0.5, 0.12)
## the project's soft light texture (the Eyes' glow): a warm light travels with the meteor and flashes at the impact
const LIGHT_TEXTURE := "res://assets/lights/light.png"
## art V03 of the anticipation (see `telegraph_art_fits`)
const TELEGRAPH_FRAMES := preload("res://assets/props/projectile/fire_v04/telegrafia_spriteframes.tres")
const TELEGRAPH_LIMIT := preload("res://assets/props/projectile/fire_v04/telegrafia_r32.png")
const TELEGRAPH_RADIUS := 32.0
const TELEGRAPH_SECONDS := 0.58

static var _frames_cache := {}

var damage := 0.0
var source: Node
var hurt_mask := 256
var radius := 32.0
var conjure_time := 0.33
var fall_time := 0.25
var fall_height := 160.0
var impact_scale := 2.0
var sheet_dir := SHEET_DIR
var conjure_art := true  # false: only the marker counts down (AreaBurstDelivery)
var follow: CardAim  # the orbiting card the conjuration sprite stays on

## state probes (tests and scenarios)
var impact_point := Vector2.ZERO
var impact_rounded: Vector2:  # the point in whole pixels (stable text for scenario probes)
	get:
		return impact_point.round()
var elapsed := 0.0
var phase := &"conjuring"  # conjuring -> falling -> impact -> done
var has_impacted := false
var targets_damaged := 0
var targets_shielded := 0

var _damaged: Array[HurtBox] = []
var _conjure: AnimatedSprite2D
var _meteor: AnimatedSprite2D
var _marker: _Marker


## Creates and starts one cast under `parent`. `card` = the orbiting card, `point` = the confirmed ground point.
static func cast(
	parent: Node, card: CardAim, point: Vector2, def: AbilityDef, by: Node, mask: int, settings: MeteorDelivery = null
) -> FireMeteor:
	var meteor := FireMeteor.new()
	if settings != null:
		meteor.conjure_time = settings.conjure
		meteor.fall_time = settings.fall
		meteor.fall_height = settings.height
		meteor.impact_scale = settings.impact_scale
		meteor.conjure_art = settings.shows_conjure()
	if def.sheet_dir != "":
		meteor.sheet_dir = def.sheet_dir.trim_suffix("/") + "/"
	meteor.damage = def.damage_per_projectile()
	meteor.radius = def.area_radius
	meteor.source = by
	meteor.hurt_mask = mask
	meteor.follow = card
	meteor.impact_point = point
	parent.add_child(meteor)
	meteor.global_position = point
	meteor._sync_conjure()
	if meteor.total_time() <= 0.0:
		meteor._impact()  # no conjuration and no fall: the area hit lands at once
	return meteor


## Is `point` a legal impact point for a caster standing at `from` (its feet)? Not inside a wall, and reachable in a
## straight line (a wall between caster and point refuses it: closed rooms cannot be hit through the wall).
static func target_ok(world: World2D, from: Vector2, point: Vector2, walls := WALL_LAYERS) -> bool:
	if world == null:
		return false
	var space := world.direct_space_state
	var inside := PhysicsPointQueryParameters2D.new()
	inside.position = point
	inside.collision_mask = walls
	inside.collide_with_areas = false
	if not space.intersect_point(inside, 1).is_empty():
		return false
	return line_clear(space, from, point, walls)


## True when no wall/furniture body lies between the two points.
static func line_clear(space: PhysicsDirectSpaceState2D, from: Vector2, to: Vector2, walls := WALL_LAYERS) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(from, to, walls)
	ray.collide_with_areas = false
	ray.collide_with_bodies = true
	ray.hit_from_inside = true
	return space.intersect_ray(ray).is_empty()


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	name = "FireMeteor"


func _ready() -> void:
	_marker = _Marker.new()
	_marker.owner_cast = self
	_marker.z_index = 1
	add_child(_marker)
	if telegraph_art_fits():
		_build_telegraph_art(_marker)
	if conjure_art and conjure_time > 0.0:
		_conjure = _sprite("conjuracao", FRAMES / conjure_time, false)
		_conjure.name = "Conjure"
		_conjure.z_index = 1


func total_time() -> float:
	return conjure_time + fall_time


## Art V03 of the anticipation (72x72 canvas, pivot (36,36), visual radius 32): a static limit + a 29-frame count ring
## (50 FPS = 0.58 s at speed 1). It only fits a cast whose area is the 32 px of the art (the Fire card): any other
## would need a non-integer scale (blurred pixels), so those casts keep the procedural ring. The count is stretched
## to the REAL time of the cast (conjure + fall), never the other way round: damage area and impact time are untouched.
static func telegraph_art_fits_radius(cast_radius: float) -> bool:
	return absf(cast_radius - TELEGRAPH_RADIUS) < 0.01


func telegraph_art_fits() -> bool:
	return telegraph_art_fits_radius(radius) and total_time() > 0.0


## Playback speed that makes the count of the art last exactly `seconds` (the real anticipation of the cast).
static func telegraph_speed_for(seconds: float) -> float:
	return TELEGRAPH_SECONDS / maxf(seconds, 0.0001)


func _build_telegraph_art(host: Node2D) -> void:
	var limit := Sprite2D.new()
	limit.name = "TelegraphLimit"
	limit.texture = TELEGRAPH_LIMIT
	limit.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.add_child(limit)
	var count := AnimatedSprite2D.new()
	count.name = "TelegraphCount"
	count.sprite_frames = TELEGRAPH_FRAMES
	count.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	count.speed_scale = telegraph_speed_for(total_time())
	host.add_child(count)
	count.play(&"antecipacao")
	host.art_on = true


func _process(delta: float) -> void:
	elapsed += delta
	if phase == &"conjuring":
		_sync_conjure()
		if elapsed >= conjure_time:
			if fall_time > 0.0:
				_begin_fall()
			else:
				_impact()
	if phase == &"falling":
		var t := clampf((elapsed - conjure_time) / fall_time, 0.0, 1.0)
		_meteor.position = Vector2(0.0, -fall_height * (1.0 - t * t))
		if elapsed >= total_time():
			_impact()
	if _marker != null:
		_marker.queue_redraw()


## The conjuration sprite stays on the orbiting card (or on the point when there is none).
func _sync_conjure() -> void:
	if _conjure != null:
		_conjure.global_position = _card_position()


func _card_position() -> Vector2:
	if follow != null and is_instance_valid(follow):
		return follow.get_muzzle_position()
	return impact_point


func _begin_fall() -> void:
	phase = &"falling"
	if _conjure != null:
		_conjure.queue_free()
		_conjure = null
	_meteor = _sprite("percurso", FRAMES / fall_time, true)
	_meteor.name = "Meteor"
	_meteor.rotation = PI / 2.0  # the art flies towards +X: turned so the head points down
	_meteor.z_index = 2
	_meteor.position = Vector2(0.0, -fall_height)
	_light(_meteor, 0.45, 0.9)
	GlobalAudio.cue_if_defined(&"card.fire_fall", impact_point)  # Polish V0.3: so soa no banco v03 (no atual o evento nao existe)


## The one moment of damage: everything inside `radius` of the point that no wall protects.
func _impact() -> void:
	phase = &"impact"
	has_impacted = true
	if _conjure != null:
		_conjure.queue_free()
		_conjure = null
	if _meteor != null:
		_meteor.queue_free()
		_meteor = null
	if _marker != null:
		_marker.queue_free()
		_marker = null
	var blast := _sprite("impacto", IMPACT_FPS, false)
	blast.name = "Impact"
	blast.scale = Vector2(impact_scale, impact_scale)
	blast.z_index = 1
	blast.animation_finished.connect(_finish)
	CombatFx.burst(get_parent(), impact_point, HEAT, Vector2.UP, 12, 90.0, 0.4, 170.0)
	var flash := _light(self, 0.9, 1.6)
	flash.create_tween().tween_property(flash, "energy", 0.0, FRAMES / IMPACT_FPS)
	GlobalAudio.cue(&"card.fire_hit", impact_point)
	_hurt_area()
	impacted.emit()


func _hurt_area() -> void:
	var space := get_world_2d().direct_space_state
	var query := PhysicsShapeQueryParameters2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	query.shape = circle
	query.transform = Transform2D(0.0, impact_point)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	query.collision_mask = hurt_mask
	for info in space.intersect_shape(query, 64):
		var box := info["collider"] as HurtBox
		if box == null or _damaged.has(box) or not box.can_be_hurt:
			continue
		if not line_clear(space, impact_point, _feet_of(box)):
			targets_shielded += 1
			continue
		_damaged.append(box)
		targets_damaged += 1
		box.take_hit(damage, source)


## Ground position of whoever owns the hurt box (the hurt box itself sits above the feet).
static func _feet_of(box: HurtBox) -> Vector2:
	var owner_node := box.get_parent() as Node2D
	return owner_node.global_position if owner_node != null else box.global_position


func _finish() -> void:
	phase = &"done"
	finished.emit()
	queue_free()


func _light(host: Node2D, light_scale: float, energy: float) -> PointLight2D:
	var light := PointLight2D.new()
	light.texture = load(LIGHT_TEXTURE) as Texture2D
	light.color = HEAT
	light.energy = energy
	light.scale = Vector2(light_scale, light_scale)
	host.add_child(light)
	return light


func _sprite(sheet: String, fps: float, looped: bool) -> AnimatedSprite2D:
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = _frames(sheet_dir + sheet, fps, looped)
	sprite.centered = false
	sprite.offset = -PIVOT
	add_child(sprite)
	sprite.play(&"default")
	return sprite


## Keeps the aim preview of the selected card honest (Fire V04): while the selected shot is a METEOR the aim shows a
## pixel ring where it would fall, red when the click would be refused (no mana or not a legal point); any other card
## (or `def` null) shows nothing. 48-192 px from the card, 32 px radius (AbilityTuning.FIRE_METEOR_*).
static func sync_preview(aim: CardAim, def: AbilityDef, feet: Vector2, affordable: bool) -> void:
	DeliveryModule.sync_preview(aim, def, feet, affordable)


## Pixel-art ring around `centre` (1 px squares on whole pixels, never anti-aliased). Used by the marker of the cast and
## by the aim preview, so both read the same.
static func draw_ring(item: CanvasItem, centre: Vector2, ring_radius: float, color: Color, dashes := 0) -> void:
	if ring_radius < 1.0:
		return
	var steps := int(ceilf(TAU * ring_radius))
	var last := Vector2i(-99999, -99999)
	var index := 0
	for i in steps:
		var a := TAU * float(i) / float(steps)
		var p := Vector2i((centre + Vector2.from_angle(a) * ring_radius).round())
		if p == last:
			continue
		last = p
		index += 1
		if dashes > 0 and (index / dashes) % 2 == 1:
			continue
		item.draw_rect(Rect2(Vector2(p), Vector2.ONE), color)


static func _frames(path: String, fps: float, looped: bool) -> SpriteFrames:
	var key := "%s@%.3f" % [path, fps]
	if _frames_cache.has(key):
		return _frames_cache[key]
	var texture := load(path + ".png") as Texture2D
	var frames := SpriteFrames.new()
	frames.set_animation_loop(&"default", looped)
	frames.set_animation_speed(&"default", fps)
	for i in FRAMES:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(Vector2(i * FRAME_SIZE.x, 0), Vector2(FRAME_SIZE))
		frames.add_frame(&"default", atlas)
	_frames_cache[key] = frames
	return frames


## The anticipation: the full area as a ring, plus a second ring closing on the centre until the impact.
class _Marker:
	extends Node2D
	var owner_cast: FireMeteor
	var art_on := false  # true = the V03 art draws the anticipation; the procedural ring stays off

	func _draw() -> void:
		if owner_cast == null or art_on:
			return
		var progress := clampf(owner_cast.elapsed / maxf(owner_cast.total_time(), 0.0001), 0.0, 1.0)
		var r := owner_cast.radius
		FireMeteor.draw_ring(self, Vector2.ZERO, r, Color(HEAT.r, HEAT.g, HEAT.b, 0.55))
		FireMeteor.draw_ring(
			self, Vector2.ZERO, maxf(r * (1.0 - progress), 1.0), Color(1.0, 0.85, 0.4, 0.5 + 0.4 * progress)
		)
		draw_rect(Rect2(-1, -1, 2, 2), Color(1.0, 0.85, 0.4, 0.8))
