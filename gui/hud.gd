extends Control

@onready var health_bar: HealthBar = $CanvasLayer/HealthBar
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
		
		
var keys_quantity:= 0

## Sprint 07: the control legend is shown for the first minute, then only while H is held (no permanent clutter).
const HINT_SECONDS := 60.0
var hint_left := HINT_SECONDS
var _desktop := true

# Called when the node enters the scene tree for the first time.
func _ready():
	var key_box := $CanvasLayer/KeyBox as Control
	key_box.offset_top += 36.0  # the mana units now sit under the hearts (AbilityHud)
	key_box.offset_bottom += 36.0
	if OS.get_name() in ["Android", "iOS"] or TouchControls.wanted():
		_desktop = false
		commands.visible = false
		mobile_buttons.visible = false  # replaced by the TouchControls of the AbilityHud (no separate shot button)
	else:
		commands.visible = true
		mobile_buttons.visible = false


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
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
