extends Node
## Diagnostic only (never shipped: lives under tools/, overlaid into the TESTBED copy by export_probe.ps1).
## Exercises one rendering feature at a time and prints PROBE lines, so the engine errors in logcat can be
## attributed to the case that was active when they appeared.

const SHADERS := [
	"res://utils/shader/acceleration.gdshader", "res://utils/shader/burn_dissolver.gdshader", "res://utils/shader/crt.gdshader",
	"res://utils/shader/shine.gdshader", "res://utils/shader/stars.gdshader", "res://utils/shader/wind.gdshader",
	"res://environment/shaders/cosmic_sky.gdshader", "res://environment/shaders/fog_veil.gdshader",
	"res://gui/menu/shaders/menu_mist.gdshader", "res://gui/menu/shaders/menu_stars.gdshader",
]
const SCENES := [
	"res://gui/menu/main_menu.tscn", "res://gui/HUD.tscn", "res://gui/pauseScreen.tscn", "res://gui/deathScreen.tscn",
	"res://cards/card.tscn", "res://levels/lobby.tscn", "res://levels/world/region_01_despertar.tscn",
	"res://levels/world/region_06_encontro.tscn",
]

var _host: Node2D


func _ready() -> void:
	_host = Node2D.new()
	add_child(_host)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _case(name: String, build: Callable) -> void:
	print("PROBE_BEGIN ", name)
	var node: Node = build.call()
	if node:
		_host.add_child(node)
	await _frames(20)
	await get_tree().create_timer(0.8).timeout
	print("PROBE_END ", name)
	if node:
		node.queue_free()
	await _frames(3)


func _run() -> void:
	print("PROBE_START gpu=", RenderingServer.get_video_adapter_name(), " api=", RenderingServer.get_video_adapter_api_version())
	await get_tree().create_timer(2.0).timeout
	await _case("blank", func(): return null)
	await _case("colorrect_plain", func():
		var r := ColorRect.new(); r.size = Vector2(200, 200); return r)
	await _case("light2d_point", func():
		var n := Node2D.new(); var l := PointLight2D.new()
		var g := GradientTexture2D.new(); g.fill = GradientTexture2D.FILL_RADIAL; g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1, 0.5)
		l.texture = g; l.shadow_enabled = false; n.add_child(l)
		var s := ColorRect.new(); s.size = Vector2(300, 300); n.add_child(s); return n)
	await _case("light2d_shadow", func():
		var n := Node2D.new(); var l := PointLight2D.new()
		var g := GradientTexture2D.new(); g.fill = GradientTexture2D.FILL_RADIAL; g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1, 0.5)
		l.texture = g; l.shadow_enabled = true; n.add_child(l)
		var o := LightOccluder2D.new(); var p := OccluderPolygon2D.new()
		p.polygon = PackedVector2Array([Vector2(10, 10), Vector2(60, 10), Vector2(60, 60)]); o.occluder = p; n.add_child(o)
		var s := ColorRect.new(); s.size = Vector2(300, 300); n.add_child(s); return n)
	await _case("canvas_modulate", func():
		var n := Node2D.new(); var c := CanvasModulate.new(); c.color = Color(0.9, 0.8, 0.8); n.add_child(c)
		var s := ColorRect.new(); s.size = Vector2(300, 300); n.add_child(s); return n)
	await _case("mesh3d", func():
		var n := Node3D.new(); var m := MeshInstance3D.new(); m.mesh = BoxMesh.new(); n.add_child(m)
		var c := Camera3D.new(); c.position = Vector3(0, 0, 3); n.add_child(c); return n)
	print("PROBE_BEGIN trivial_custom_shader_hold (green rect with a shader that paints RED; green on screen = shader did not bind)")
	var tsh := Shader.new(); tsh.code = "shader_type canvas_item;
void fragment() { COLOR = vec4(1.0, 0.0, 0.0, 1.0); }"
	var tr := ColorRect.new(); tr.position = Vector2(576, 0); tr.size = Vector2(576, 648); tr.color = Color(0, 1, 0)
	var ctl := ColorRect.new(); ctl.size = Vector2(576, 648); ctl.color = Color(0, 0, 1); _host.add_child(ctl)  # control: plain BLUE, left half
	var tm := ShaderMaterial.new(); tm.shader = tsh; tr.material = tm
	_host.add_child(tr)
	await get_tree().create_timer(8.0).timeout
	print("PROBE_END trivial_custom_shader_hold")
	tr.queue_free()
	for path in SHADERS:
		await _case("shader " + path.get_file(), func():
			var sh := load(path) as Shader
			var r := ColorRect.new(); r.size = Vector2(400, 300)
			var mat := ShaderMaterial.new(); mat.shader = sh; r.material = mat
			return r)
	for path in SCENES:
		await _case("scene " + path.get_file(), func():
			var ps := load(path) as PackedScene
			return ps.instantiate() if ps else null)
	print("PROBE_DONE")
