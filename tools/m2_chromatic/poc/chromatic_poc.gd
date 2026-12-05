extends Node
## M2 chromatic adaptation, lobby proof of concept. DEV ONLY: lobby.gd adds this node in debug builds
## when the file exists (tools/ is not exported). Version A (default) changes NOTHING. It never edits a scene or
## resource on disk: textures are swapped in memory and every original is restored when the lobby leaves the tree.
##   F1 = A original   F2 = B CanvasModulate only   F3 = C recolored assets only   F4 = D assets + CanvasModulate
##   F9 = extra: tint the lobby's own PointLight2D glow (statue/portal area) with the package fill light #8E8CFF
##   F6 = grayscale (luminosity hierarchy)   F7 = vegetation alternative V0 (current) > V1 > V2 > V3
## Start already in a version: godot ... -- --m2-poc=D [--m2-veg=V1]
## Recolored PNGs: tools/m2_chromatic/recolor.py (deterministic, from the official package). Map: vazio_lobby_map.json.

const OUT := "res://tools/m2_chromatic/out/"
const TILE_ATLASES := ["Tilesets.png", "vegetation.png", "propsandbuildings.png"]
const VEG_TEXTURES := ["bluevegetation2.png", "bluegrass.png"]
const VEG_VARIANTS := ["V0", "V1", "V2", "V3"]
const MODULATE_B := Color("#ABAACB")
const MODULATE_D := Color(0.86, 0.87, 0.97)
const LIGHT_TINT := Color("#8E8CFF")
const NAMES := {
	"A": "A  original",
	"B": "B  CanvasModulate only",
	"C": "C  recolored assets only",
	"D": "D  recolored assets + CanvasModulate"
}

var version := "A"
var veg := "V0"
var gray := false
var light_tint := false

var _scene: Node
var _modulate: CanvasModulate
var _original_modulate := Color.WHITE
var _tile_restore: Array = []  # [{source, texture}]
var _veg_restore: Array = []  # [{atlas_texture, atlas}]
var _cache: Dictionary = {}
var _layer: CanvasLayer
var _label: Label
var _gray_rect: ColorRect
var _label_visible := true
var _lights: Array = []  # [{light, color}]


func _ready() -> void:
	name = "ChromaticPoc"
	_scene = get_parent()
	_modulate = _scene.get_node_or_null("CanvasModulate") as CanvasModulate
	if _modulate:
		_original_modulate = _modulate.color
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--m2-poc="):
			version = arg.get_slice("=", 1).to_upper()
		elif arg.begins_with("--m2-veg="):
			veg = arg.get_slice("=", 1).to_upper()
	if version != "A" or veg != "V0":
		apply_version(version)
		set_vegetation(veg)


func _exit_tree() -> void:
	_restore_all()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_F1:
			apply_version("A")
		KEY_F2:
			apply_version("B")
		KEY_F3:
			apply_version("C")
		KEY_F4:
			apply_version("D")
		KEY_F6:
			set_grayscale(not gray)
		KEY_F9:
			set_light_tint(not light_tint)
		KEY_F7:
			set_vegetation(VEG_VARIANTS[(VEG_VARIANTS.find(veg) + 1) % VEG_VARIANTS.size()])
		_:
			return
	get_viewport().set_input_as_handled()


func apply_version(v: String) -> void:
	version = v if NAMES.has(v) else "A"
	_restore_tiles()
	var assets := version == "C" or version == "D"
	if assets:
		_swap_tiles()
	if _modulate:
		match version:
			"B":
				_modulate.color = MODULATE_B
			"D":
				_modulate.color = MODULATE_D
			_:
				_modulate.color = _original_modulate
	_refresh_label()


func set_vegetation(v: String) -> void:
	veg = v if VEG_VARIANTS.has(v) else "V0"
	_restore_vegetation()
	if veg != "V0":
		_swap_vegetation()
	_refresh_label()


func set_grayscale(on: bool) -> void:
	gray = on
	_ensure_ui()
	_gray_rect.visible = gray
	_refresh_label()


func set_light_tint(on: bool) -> void:
	light_tint = on
	if on and _lights.is_empty():
		for child in _scene.get_children():
			if child is PointLight2D:
				_lights.append({"light": child, "color": (child as PointLight2D).color})
	for r: Dictionary in _lights:
		(r["light"] as PointLight2D).color = LIGHT_TINT if on else r["color"]
	_refresh_label()


func set_label_visible(on: bool) -> void:
	_label_visible = on
	_refresh_label()


# ---- tiles -------------------------------------------------------------------------------------------------------
func _tile_set() -> TileSet:
	for layer in _scene.find_children("*", "TileMapLayer", true, false):
		if (layer as TileMapLayer).tile_set:
			return (layer as TileMapLayer).tile_set
	return null


func _swap_tiles() -> void:
	var ts := _tile_set()
	if ts == null:
		return
	for i in ts.get_source_count():
		var src := ts.get_source(ts.get_source_id(i)) as TileSetAtlasSource
		if src == null or src.texture == null:
			continue
		var file := src.texture.resource_path.get_file()
		if file in TILE_ATLASES:
			var tex := _load(OUT + "vazio_poc/" + file)
			if tex:
				_tile_restore.append({"source": src, "texture": src.texture})
				src.texture = tex
	_refresh_tilemaps()


func _restore_tiles() -> void:
	for r: Dictionary in _tile_restore:
		(r["source"] as TileSetAtlasSource).texture = r["texture"]
	var had := not _tile_restore.is_empty()
	_tile_restore.clear()
	if had:
		_refresh_tilemaps()


func _refresh_tilemaps() -> void:
	for layer in _scene.find_children("*", "TileMapLayer", true, false):
		(layer as TileMapLayer).update_internals()


# ---- vegetation alternatives (AnimatedSprite2D props, shared AtlasTexture resources: restored on exit) ----
func _swap_vegetation() -> void:
	for sprite in _scene.find_children("*", "AnimatedSprite2D", true, false):
		var frames := (sprite as AnimatedSprite2D).sprite_frames
		if frames == null:
			continue
		for anim in frames.get_animation_names():
			for f in frames.get_frame_count(anim):
				var at := frames.get_frame_texture(anim, f) as AtlasTexture
				if at == null or at.atlas == null:
					continue
				var file := at.atlas.resource_path.get_file()
				if file in VEG_TEXTURES:
					var tex := _load(OUT + "veg_%s/%s" % [veg, file])
					if tex and not _veg_restore.any(func(r: Dictionary) -> bool: return r["atlas_texture"] == at):
						_veg_restore.append({"atlas_texture": at, "atlas": at.atlas})
					if tex:
						at.atlas = tex


func _restore_vegetation() -> void:
	for r: Dictionary in _veg_restore:
		(r["atlas_texture"] as AtlasTexture).atlas = r["atlas"]
	_veg_restore.clear()


func _restore_all() -> void:
	_restore_tiles()
	_restore_vegetation()
	if _modulate and is_instance_valid(_modulate):
		_modulate.color = _original_modulate


func _load(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var img := Image.load_from_file(path)
	if img == null:
		push_warning("ChromaticPoc: missing %s (run tools/m2_chromatic/recolor.py)" % path)
		return null
	var tex := ImageTexture.create_from_image(img)
	_cache[path] = tex
	return tex


# ---- tiny UI (created only when something is switched on) --------------------------------------------------------
func _ensure_ui() -> void:
	if _layer:
		return
	_layer = CanvasLayer.new()
	_layer.layer = 120
	add_child(_layer)
	_gray_rect = ColorRect.new()
	_gray_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gray_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = (
		"shader_type canvas_item;\nuniform sampler2D scr : hint_screen_texture, filter_nearest;\n"
		+ "void fragment(){ vec3 c = texture(scr, SCREEN_UV).rgb; "
		+ "float l = dot(c, vec3(0.2126, 0.7152, 0.0722)); COLOR = vec4(vec3(l), 1.0); }"
	)
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_gray_rect.material = mat
	_gray_rect.visible = false
	_layer.add_child(_gray_rect)
	_label = Label.new()
	_label.position = Vector2(6, 4)
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 3)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_label)


func _refresh_label() -> void:
	_ensure_ui()
	_label.visible = _label_visible
	_label.text = (
		"M2 PoC  %s  |  vegetation %s  |  gray %s\nF1 A  F2 B  F3 C  F4 D  F6 gray  F7 veg"
		% [NAMES[version], veg, "on" if gray else "off"]
	)
