## Harness de RESPONSIVIDADE do menu V0.2 em resolucao EXATA, mesmo maior que a tela (o Windows limita janelas
## ao tamanho maximo do monitor: ex. 2560x1440 num monitor 1920x1080 vira 1924x1061).
## O menu roda dentro de um SubViewport de LxA pixels reais que reproduz o esticamento do projeto (canvas_items +
## aspect EXPAND, base 1152x648): size_2d_override = pixels / min(L/1152, A/648). Entradas (hover, clique, Esc, Enter)
## entram pelo `push_input` desse viewport, o mesmo caminho do mouse real.
extends SceneTree

const BASE := Vector2(1152, 648)

var _w := 1280
var _h := 720
var _out := ""
var _sub: SubViewport
var _menu: Control
var _frame := 0
var _log: Array = []
var _snaps: Array = []
var _pending_snap := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		match kv[0]:
			"w":
				_w = int(kv[1])
			"h":
				_h = int(kv[1])
			"out":
				_out = kv[1]
	DirAccess.make_dir_recursive_absolute(_out)
	var stretch := minf(_w / BASE.x, _h / BASE.y)
	_sub = SubViewport.new()
	_sub.size = Vector2i(_w, _h)
	_sub.size_2d_override = Vector2i((Vector2(_w, _h) / stretch).round())
	_sub.size_2d_override_stretch = true
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_sub)
	_menu = (load("res://gui/menu/main_menu.tscn") as PackedScene).instantiate()
	_sub.add_child(_menu)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	RenderingServer.frame_post_draw.connect(_post_draw)


func _center(path: String) -> Vector2:
	var c := _menu.get_node(path) as Control
	return c.get_global_rect().get_center() * (Vector2(_sub.size) / Vector2(_sub.size_2d_override))


func _action(name: StringName, pressed: bool) -> void:
	var e := InputEventAction.new()
	e.action = name
	e.pressed = pressed
	_sub.push_input(e)


func _mouse_move(px: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = px
	m.global_position = px
	_sub.push_input(m)


func _mouse_button(px: Vector2, pressed: bool) -> void:
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = pressed
	m.position = px
	m.global_position = px
	m.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	_sub.push_input(m)


func _process(_delta: float) -> bool:
	match _frame:
		8:
			_snap("splash")
		10:
			_action(&"ui_accept", true)
		11:
			_action(&"ui_accept", false)
		45:
			_snap("menu")
		50:
			_mouse_move(_center("Layers/Column/Buttons/Btn_deck"))
		60:
			_snap("hover")
		64:
			_mouse_move(_center("Layers/Column/Buttons/Btn_options"))
		66:
			_mouse_button(_center("Layers/Column/Buttons/Btn_options"), true)
		67:
			_mouse_button(_center("Layers/Column/Buttons/Btn_options"), false)
		90:
			_snap("options_by_click")
		100:
			_action(&"ui_cancel", true)
		101:
			_action(&"ui_cancel", false)
		112:
			_mouse_move(_center("Layers/Column/Buttons/Btn_credits"))
		114:
			_mouse_button(_center("Layers/Column/Buttons/Btn_credits"), true)
		115:
			_mouse_button(_center("Layers/Column/Buttons/Btn_credits"), false)
		140:
			_snap("credits_by_click")
		150:
			_finish()
			return true
	_frame += 1
	return false


func _snap(snap_name: String) -> void:
	_pending_snap = snap_name


func _post_draw() -> void:
	if _pending_snap == "":
		return
	var img := _sub.get_texture().get_image()
	var file := "%s/%s.png" % [_out, _pending_snap]
	img.save_png(file)
	var layout: Dictionary = _menu.get("layout_report") if _menu.get("layout_report") != null else {}
	(
		_snaps
		. append(
			{
				"name": _pending_snap,
				"size": [img.get_width(), img.get_height()],
				"phase": _menu.get("phase"),
				"selected": _menu.get("selected"),
				"layout": var_to_str(layout),
			}
		)
	)
	_pending_snap = ""


func _finish() -> void:
	var f := FileAccess.open(_out + "/report.json", FileAccess.WRITE)
	(
		f
		. store_string(
			(
				JSON
				. stringify(
					{
						"requested": [_w, _h],
						"subviewport_px": [_sub.size.x, _sub.size.y],
						"units": [_sub.size_2d_override.x, _sub.size_2d_override.y],
						"snapshots": _snaps,
						"gpu": RenderingServer.get_video_adapter_name(),
					},
					"  "
				)
			)
		)
	)
	f.close()
	print("MENU_RES_DONE ", _w, "x", _h)
