extends Control

## The player's life (fan HUD V01): groups of three orbs next to the portrait. The old top-left HealthBar of the scene
## is replaced at run time (it was a duplicate of this); the public contract (`health`, one child per 3 HP) is kept.
var health_bar: LifeTriangles
## wings + terminals + portrait of the fan HUD (desktop only; the touch layout keeps its own arrangement)
var base_wings: HudBase
@onready var animation_player: AnimationPlayer = $CanvasLayer/AnimationPlayer
@onready var commands: VBoxContainer = $CanvasLayer/Commands
@onready var mobile_buttons: CanvasLayer = $MobileButtons
@onready var virtual_joystick: CardGameVirtualJoystick = $"MobileButtons/Virtual Joystick"
@onready var key_count_label: RichTextLabel = $CanvasLayer/KeyBox/CenterContainer/HBoxContainer/KeyCountLabel

var inventory: Inventory:
	get:
		return inventory
	set(value):
		inventory = value
		inventory.item_added.connect(_on_item_add_to_inventory)

		var keys = inventory.has_item(Enums.ITEM_TYPE.Key_Gold)
		keys_quantity = keys.size()
		key_count_label.text = str(keys_quantity)

var keys_quantity := 0

## Sprint 07: the control legend is shown for the first minute, then only while H is held (no permanent clutter).
const HINT_SECONDS := 60.0
var hint_left := HINT_SECONDS
var _desktop := true
var _fan_layout := true
var _laid_out_for := Vector2.ZERO


# Called when the node enters the scene tree for the first time.
func _ready():
	PerfProfile.install(get_tree())  # graphics profile (stretch mode / lights) as soon as the first scene exists
	add_child(PerfOverlay.new())
	var layer := $CanvasLayer as CanvasLayer
	var old_bar := layer.get_node_or_null("HealthBar")
	if old_bar != null:  # the duplicate top-left life of the old HUD
		layer.remove_child(old_bar)
		old_bar.free()
	health_bar = LifeTriangles.new()
	health_bar.name = "HealthBar"
	layer.add_child(health_bar)
	var touch := OS.get_name() in ["Android", "iOS"] or TouchControls.wanted()
	# touch uses the SAME fan arrangement as the desktop (portrait + life top-left, wings, keys under the portrait)
	commands.offset_top -= 170.0  # the legend must not sit under the Ultimate (bottom-right)
	commands.offset_bottom -= 170.0
	base_wings = HudBase.new()
	base_wings.name = "BaseWings"
	base_wings.part = HudBase.Part.WINGS
	layer.add_child(base_wings)
	layer.move_child(base_wings, 0)  # behind everything, the life orbs sit on top of the wings
	_fan_layout = true
	_apply_layout()
	if touch:
		_desktop = false
		commands.visible = false
		mobile_buttons.visible = false  # replaced by the TouchControls of the AbilityHud (no separate shot button)
	else:
		commands.visible = true
		mobile_buttons.visible = false


## Places the life (and, on desktop, the wings/portrait) for the current viewport: bottom-centre anchored.
func _apply_layout() -> void:
	var view := get_viewport().get_visible_rect().size
	if view == _laid_out_for or view.x <= 0.0:
		return
	_laid_out_for = view
	var s := HudGeometry.scale_for(view)
	health_bar.set_ui_scale(s)
	if _fan_layout:
		health_bar.position = HudGeometry.to_view_tl(HudGeometry.LIFE_FIRST, view)
		_place_keys(view, s)
	else:
		health_bar.position = Vector2(22.0 + 13.0 * s, 22.0 + 12.0 * s)  # top-left, where the hearts used to be


## RC11: the key counter sits at the top-left, directly below the life (it follows a second row of hearts).
func _place_keys(view: Vector2, s: float) -> void:
	var key_box := $CanvasLayer/KeyBox as Control
	var native := Vector2(key_box.offset_right - key_box.offset_left, key_box.offset_bottom - key_box.offset_top)
	var fit := clampf(HudGeometry.KEYS_HEIGHT * s / maxf(native.y, 1.0), 0.3, 1.0)
	var centre := HudGeometry.to_view_tl(HudGeometry.keys_center(_life_groups()), view)
	key_box.pivot_offset = native * 0.5
	key_box.scale = Vector2.ONE * fit
	var top_left := (centre - native * 0.5).round()
	key_box.offset_left = top_left.x - view.x * 0.5  # anchored at the horizontal centre: convert to its offsets (the scene's anchor)
	key_box.offset_top = top_left.y
	key_box.offset_right = key_box.offset_left + native.x
	key_box.offset_bottom = key_box.offset_top + native.y


func _life_groups() -> int:
	return HudGeometry.life_groups(health_bar.max_health) if health_bar != null else 3


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	_apply_layout()
	if base_wings != null and health_bar != null:
		var groups := _life_groups()
		if groups != base_wings.life_groups:  # the frame (and the key counter under it) follow the maximum life
			base_wings.life_groups = groups
			_laid_out_for = Vector2.ZERO
		var combat_hud: AbilityHud = Globals.player.ability_hud if Globals.player is Player else null
		base_wings.fill_center = combat_hud == null or not combat_hud.visible  # lobby: no hole in the bar
	if _desktop:
		hint_left = maxf(hint_left - delta, 0.0)
		commands.visible = hint_left > 0.0 or Input.is_key_pressed(KEY_H)
	# Rotation:
	if virtual_joystick and virtual_joystick.is_pressed:
		rotation = virtual_joystick.output.angle()


func _on_item_add_to_inventory(item: InventoryItem):
	if item.item_type == Enums.ITEM_TYPE.Key_Gold:
		keys_quantity += 1
		key_count_label.text = str(keys_quantity)
