class_name InteractionUI extends Control

@onready var canvas_layer: CanvasLayer = $CanvasLayer
@onready var rich_text_label: RichTextLabel = $CanvasLayer/HBoxContainer/CenterContainer/RichTextLabel

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	canvas_layer.visible = false
	# This autoload Control covers the whole screen but is display-only. With the default STOP filter it swallowed every
	# mouse click before the game could see it, which would make mouse-aimed shooting (Combat 2.0) impossible.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The prompt itself is display-only too (no gui_input, no buttons), but its RichTextLabel kept the default STOP filter:
	# near a door/portal (the only place the prompt shows) a click on the text was consumed and the shot never left.
	# Set in code, like the filter above, so the .tscn stays untouched.
	rich_text_label.scroll_active = false
	for node in canvas_layer.find_children("*", "Control", true, false):
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	pass

func show_interaction(text) -> void:
	canvas_layer.visible = true
	rich_text_label.text = text

func hide_interaction() -> void:
	canvas_layer.visible = false
