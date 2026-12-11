extends Node
## Diagnostic only (never shipped: lives under tools/, overlaid into the TESTBED copy by export_probe.ps1).
## Exercises one rendering feature at a time and prints PROBE lines, so the engine errors in logcat can be attributed to
## the case that was active when they appeared.

const SHADERS := [
	"res://utils/shader/acceleration.gdshader",
	"res://utils/shader/burn_dissolver.gdshader",
	"res://utils/shader/crt.gdshader",
	"res://utils/shader/shine.gdshader",
	"res://utils/shader/stars.gdshader",
	"res://utils/shader/wind.gdshader",
	"res://environment/shaders/cosmic_sky.gdshader",
	"res://environment/shaders/fog_veil.gdshader",
	"res://gui/menu/shaders/menu_mist.gdshader",
	"res://gui/menu/shaders/menu_stars.gdshader",
]
const SCENES := [
	"res://gui/menu/main_menu.tscn",
	"res://gui/HUD.tscn",
	"res://gui/pauseScreen.tscn",
	"res://gui/deathScreen.tscn",
	"res://cards/card.tscn",
	"res://levels/lobby.tscn",
	"res://levels/world/region_01_despertar.tscn",
	"res://levels/world/region_06_encontro.tscn",
]
const TRIVIAL := "shader_type canvas_item;\nvoid fragment() { COLOR = vec4(1.0, 0.0, 0.0, 1.0); }"

var _host: Node2D
var _shader_path := ""
var _scene_path := ""


func _ready() -> void:
	_host = Node2D.new()
	add_child(_host)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _case(label: String, build: Callable) -> void:
	print("PROBE_BEGIN ", label)
	var node: Node = build.call()
	if node:
		_host.add_child(node)
	await _frames(20)
	await get_tree().create_timer(0.8).timeout
	print("PROBE_END ", label)
	if node:
		node.queue_free()
	await _frames(3)


func _gradient() -> GradientTexture2D:
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1, 0.5)
	return g


func _rect(w: float, h: float) -> ColorRect:
	var r := ColorRect.new()
	r.size = Vector2(w, h)
	return r


func _b_blank() -> Node:
	return null


func _b_plain() -> Node:
	return _rect(200, 200)


func _b_light(shadow: bool) -> Node:
	var n := Node2D.new()
	var l := PointLight2D.new()
	l.texture = _gradient()
	l.shadow_enabled = shadow
	n.add_child(l)
	if shadow:
		var o := LightOccluder2D.new()
		var p := OccluderPolygon2D.new()
		p.polygon = PackedVector2Array([Vector2(10, 10), Vector2(60, 10), Vector2(60, 60)])
		o.occluder = p
		n.add_child(o)
	n.add_child(_rect(300, 300))
	return n


func _b_light_plain() -> Node:
	return _b_light(false)


func _b_light_shadow() -> Node:
	return _b_light(true)


func _b_modulate() -> Node:
	var n := Node2D.new()
	var c := CanvasModulate.new()
	c.color = Color(0.9, 0.8, 0.8)
	n.add_child(c)
	n.add_child(_rect(300, 300))
	return n


func _b_mesh3d() -> Node:
	var n := Node3D.new()
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	n.add_child(m)
	var c := Camera3D.new()
	c.position = Vector3(0, 0, 3)
	n.add_child(c)
	return n


func _b_shader() -> Node:
	var r := _rect(400, 300)
	var mat := ShaderMaterial.new()
	mat.shader = load(_shader_path) as Shader
	r.material = mat
	return r


func _b_scene() -> Node:
	var ps := load(_scene_path) as PackedScene
	return ps.instantiate() if ps else null


func _hold_trivial() -> void:
	print("PROBE_BEGIN trivial_custom_shader_hold (left BLUE = plain rect, right RED = custom shader)")
	var ctl := _rect(576, 648)
	ctl.color = Color(0, 0, 1)
	_host.add_child(ctl)
	var tsh := Shader.new()
	tsh.code = TRIVIAL
	var tr := _rect(576, 648)
	tr.position = Vector2(576, 0)
	var tm := ShaderMaterial.new()
	tm.shader = tsh
	tr.material = tm
	_host.add_child(tr)
	await get_tree().create_timer(8.0).timeout
	print("PROBE_END trivial_custom_shader_hold")
	ctl.queue_free()
	tr.queue_free()


func _run() -> void:
	print(
		"PROBE_START gpu=",
		RenderingServer.get_video_adapter_name(),
		" api=",
		RenderingServer.get_video_adapter_api_version()
	)
	await get_tree().create_timer(2.0).timeout
	await _case("blank", _b_blank)
	await _case("colorrect_plain", _b_plain)
	await _case("light2d_point", _b_light_plain)
	await _case("light2d_shadow", _b_light_shadow)
	await _case("canvas_modulate", _b_modulate)
	await _case("mesh3d", _b_mesh3d)
	await _hold_trivial()
	for path: String in SHADERS:
		_shader_path = path
		await _case("shader " + path.get_file(), _b_shader)
	for path: String in SCENES:
		_scene_path = path
		await _case("scene " + path.get_file(), _b_scene)
	print("PROBE_DONE")
