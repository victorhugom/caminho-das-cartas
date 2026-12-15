class_name PerfOverlay
extends CanvasLayer
## FPS / draw-call readout for measuring on the device (Configurações > Vídeo > Mostrar FPS). Refreshes twice a second;
## costs nothing while hidden.

var _label: Label
var _timer := 0.0


func _init() -> void:
	name = "PerfOverlay"
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label = Label.new()
	_label.position = Vector2(8.0, 120.0)
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.5))
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	visible = false


func _process(delta: float) -> void:
	if visible != PerfProfile.show_fps:
		visible = PerfProfile.show_fps
	if not visible:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.5
	_label.text = (
		"%d fps | %d draws | %d objs | %d nós | %s | %dx%d"
		% [
			Engine.get_frames_per_second(),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			PerfProfile.NAMES[int(PerfProfile.quality)],
			get_viewport().get_visible_rect().size.x,
			get_viewport().get_visible_rect().size.y,
		]
	)
