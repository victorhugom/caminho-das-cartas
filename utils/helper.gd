extends Node

func _ready():
	pass


## True for a mouse event that Godot synthesised from a touch (project setting
## input_devices/pointing/emulate_mouse_from_touch). Such events carry DEVICE_ID_EMULATION; a real mouse does not.
## The emulation must stay ON (Buttons in the landing/pause/death/deck/chat UIs only react to mouse events), but a
## touch on the virtual joystick must not also count as a left click bound to "ui_attack". On mobile, attacking is
## done by the AttackButton (TouchScreenButton -> InputEventAction), which this does not filter.
static func is_touch_emulated_mouse(event: InputEvent) -> bool:
	var mouse := event is InputEventMouseButton or event is InputEventMouseMotion
	return mouse and event.device == InputEvent.DEVICE_ID_EMULATION
