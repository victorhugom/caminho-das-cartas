class_name LifeTriangles
extends Control
## The player's life in the fan HUD: groups of three red orbs in a triangle (one on top, two below), next to the
## portrait. No numbers and no continuous bar. It keeps the public contract of the old HealthBar (`health` property,
## one child per group = one per 3 HP, rounded up), so Player / SausageMonster / tests keep binding `Hud.health_bar`.
## The unit order is the one of the hearts it replaces: top, bottom-left, bottom-right; an incomplete last group
## shows only the units that exist. Enemies keep their own HealthBar (this is the PLAYER's life only).

const FULL := preload("res://assets/gui/hud_leque_v01/vida/cheia_14x14.png")
const EMPTY := preload("res://assets/gui/hud_leque_v01/vida/vazia_14x14.png")

@export var health: Health:
	set(value):
		if health != null and health.health_changed.is_connected(update_hearts):
			health.health_changed.disconnect(update_hearts)  # a transformation swaps the Health: never listen to two
		health = value
		health.health_changed.connect(update_hearts)
		set_max_hearts(health.max_health)
		update_hearts(health.current_health)
	get:
		return health

var max_health := 0
## uniform design->view scale (set by the layout)
var ui_scale := 1.8


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # native pixel art, no mipmaps
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_max_hearts(value: int = 3, _transformation := false) -> void:
	for group in get_children():
		remove_child(group)
		group.queue_free()
	max_health = value
	for i in HudGeometry.life_groups(max_health):
		var group := LifeGroup.new()
		group.name = "Group%d" % (i + 1)
		group.units = HudGeometry.life_units_in_group(max_health, i)
		add_child(group)
	_layout()


func update_hearts(current_health: int) -> void:
	if health != null and health.max_health != max_health:  # a permanent upgrade changed the maximum
		set_max_hearts(health.max_health)
	for i in get_child_count():
		(get_child(i) as LifeGroup).lit = HudGeometry.life_lit_in_group(current_health, max_health, i)


func set_ui_scale(new_scale: float) -> void:
	ui_scale = new_scale
	_layout()


## Probes: lit units of every group, in order.
func lit_units() -> Array[int]:
	var out: Array[int] = []
	for group in get_children():
		out.append((group as LifeGroup).lit)
	return out


func existing_units() -> Array[int]:
	var out: Array[int] = []
	for group in get_children():
		out.append((group as LifeGroup).units)
	return out


## Group centres are relative to the first one: this node's origin is the centre of group 0.
func _layout() -> void:
	var first := HudGeometry.life_group_center(0)
	for i in get_child_count():
		var group := get_child(i) as LifeGroup
		group.ui_scale = ui_scale
		group.position = (HudGeometry.life_group_center(i) - first) * ui_scale
		group.queue_redraw()


class LifeGroup:
	extends Control

	var units := 3
	var lit := 0:
		set(value):
			if value != lit:
				lit = value
				queue_redraw()
	var ui_scale := 1.8

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		var side := roundf(HudGeometry.LIFE_UNIT * ui_scale)
		for u in units:
			var centre: Vector2 = HudGeometry.LIFE_OFFSETS[u] * ui_scale
			var texture: Texture2D = LifeTriangles.FULL if u < lit else LifeTriangles.EMPTY
			draw_texture_rect(texture, Rect2((centre - Vector2(side, side) * 0.5).round(), Vector2(side, side)), false)
