class_name UiOrnament
extends RefCounted
## The ornamental kit V01 (UI Polish, RC5) as ONE shared service: textures, nine-patch panels, button styles and the
## helpers that draw them without deforming the corners. Screens never load these PNGs themselves; they ask for a
## panel kind / button state, so every frame in the game comes from the same pieces.
##
## Source art: `assets/gui/ui_ornamental_v01/` (50 % candidates of the approved board, nearest filtering, drawn 1:1 in
## the 1152x648 UI space or at a uniform scale in the HUD). Nothing here is stretched except the plain edges between
## ornamented corners.

const DIR := "res://assets/gui/ui_ornamental_v01/"

enum Frame { PLAIN, NEBULA, TALL, SQUARE, MODAL }
enum Btn { NORMAL, HOVER, PRESSED, SELECTED, DISABLED }

## panel kind -> [file, nine-patch margin in texture px]. The corners (notch + gold rim) live inside the margin.
const PANELS := {
	Frame.PLAIN: ["panels/panel_plain.png", 10],
	Frame.NEBULA: ["panels/panel_nebula.png", 10],
	Frame.TALL: ["panels/panel_tall.png", 10],
	Frame.SQUARE: ["panels/panel_square.png", 10],
	Frame.MODAL: ["panels/modal_gradient.png", 12],
}
## button state -> source (NORMAL is the quiet gold, HOVER the bright gold, PRESSED the dark gold sunk by 1 px,
## SELECTED the violet, DISABLED the dim violet). Shape cues (sunk text, focus outline) are added in `button_style`.
const BUTTONS := {
	Btn.NORMAL: "buttons/button_gold_02.png",
	Btn.HOVER: "buttons/button_gold_01.png",
	Btn.PRESSED: "buttons/button_gold_02.png",
	Btn.SELECTED: "buttons/button_violet_01.png",
	Btn.DISABLED: "buttons/button_violet_02.png",
}
const BUTTON_MARGIN := Vector4(12, 9, 12, 9)  # l, t, r, b (manifest proposal, checked in the engine)
const BUTTON_MIN := Vector2(108, 30)

## textures held STRONGLY (a texture used only inside a _draw() would otherwise be freed and draw as a white box)
static var _textures: Dictionary = {}
static var _styles: Dictionary = {}


static func texture(rel: String) -> Texture2D:
	if not _textures.has(rel):
		_textures[rel] = load(DIR + rel) as Texture2D
	return _textures[rel]


## Nine-patch style of a panel kind. `padding` = inner space for the content, independent of the ornament margin.
static func panel_style(kind: Frame, padding := 14.0) -> StyleBoxTexture:
	var key := "p%d_%d" % [kind, int(padding)]
	if not _styles.has(key):
		var entry: Array = PANELS[kind]
		var style := StyleBoxTexture.new()
		style.texture = texture(entry[0])
		style.set_texture_margin_all(float(entry[1]))
		style.set_content_margin_all(padding)
		style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		_styles[key] = style
	return _styles[key]


## Style of a button state. PRESSED sinks the text 1 px, DISABLED is a different (dim violet) plate, FOCUS is a separate
## outline (see `focus_style`), so no state depends on colour alone.
static func button_style(state: Btn) -> StyleBoxTexture:
	var key := "b%d" % state
	if not _styles.has(key):
		var style := StyleBoxTexture.new()
		style.texture = texture(BUTTONS[state])
		style.texture_margin_left = BUTTON_MARGIN.x
		style.texture_margin_top = BUTTON_MARGIN.y
		style.texture_margin_right = BUTTON_MARGIN.z
		style.texture_margin_bottom = BUTTON_MARGIN.w
		style.content_margin_left = 14.0
		style.content_margin_right = 14.0
		style.content_margin_top = 6.0 + (1.0 if state == Btn.PRESSED else 0.0)
		style.content_margin_bottom = 6.0 - (1.0 if state == Btn.PRESSED else 0.0)
		style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		_styles[key] = style
	return _styles[key]


## Keyboard / gamepad focus: a pale outline OUTSIDE the plate (a shape, not a colour change).
static func focus_style() -> StyleBoxFlat:
	if not _styles.has("focus"):
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0, 0, 0, 0)
		style.border_color = UiTokens.PAPER
		style.set_border_width_all(2)
		style.set_expand_margin_all(2.0)
		style.set_corner_radius_all(0)
		style.anti_aliasing = false
		_styles["focus"] = style
	return _styles["focus"]


## Draws a panel of `kind` into `rect` of `canvas` (inside its _draw) at uniform pixel scale `k`: the corners keep their
## proportions, only the plain edges between them stretch. `canvas.texture_filter` must be NEAREST.
static func draw_panel(canvas: CanvasItem, rect: Rect2, kind: Frame, k := 1.0) -> void:
	var style := panel_style(kind, 0.0)
	canvas.draw_set_transform(rect.position, 0.0, Vector2(k, k))
	canvas.draw_style_box(style, Rect2(Vector2.ZERO, rect.size / k))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Draws a texture of the kit centred on `center`, at scale `k`, pixel-snapped.
static func draw_centered(canvas: CanvasItem, rel: String, center: Vector2, k := 1.0, modulate := Color.WHITE) -> void:
	var tex := texture(rel)
	var size := tex.get_size() * k
	canvas.draw_texture_rect(tex, Rect2((center - size * 0.5).round(), size), false, modulate)


## Installs the kit on a Theme: Button states, Panel / PanelContainer. Called once by `UiTokens.theme()`.
static func apply_to_theme(theme: Theme) -> void:
	theme.set_stylebox("normal", "Button", button_style(Btn.NORMAL))
	theme.set_stylebox("hover", "Button", button_style(Btn.HOVER))
	theme.set_stylebox("pressed", "Button", button_style(Btn.PRESSED))
	theme.set_stylebox("hover_pressed", "Button", button_style(Btn.SELECTED))
	theme.set_stylebox("disabled", "Button", button_style(Btn.DISABLED))
	theme.set_stylebox("focus", "Button", focus_style())
	theme.set_stylebox("panel", "Panel", panel_style(Frame.PLAIN))
	theme.set_stylebox("panel", "PanelContainer", panel_style(Frame.PLAIN))


const SOCKET_FILL := Color(0.05, 0.035, 0.095, 0.97)
const SOCKET_SHADE := Color(0.02, 0.012, 0.05, 0.9)
const SOCKET_EDGE := Color(0.62, 0.47, 0.22, 0.95)


## A recessed cradle carved into a bar (V02-fb1): a darker body with chamfered ends, a gold hairline all round and a
## shadow line under the top edge, so what sits in it reads as part of the same object. `rect` in canvas units, `k` =
## canvas units per art pixel (the chamfer and the lines are art pixels, never fractions of one).
static func draw_socket(canvas: CanvasItem, rect: Rect2, k := 1.0) -> void:
	var c := maxf(roundf(2.0 * k), 1.0)
	var line := maxf(roundf(k), 1.0)
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	var outline := PackedVector2Array(
		[
			Vector2(x0 + c, y0),
			Vector2(x1 - c, y0),
			Vector2(x1, y0 + c),
			Vector2(x1, y1 - c),
			Vector2(x1 - c, y1),
			Vector2(x0 + c, y1),
			Vector2(x0, y1 - c),
			Vector2(x0, y0 + c),
			Vector2(x0 + c, y0)
		]
	)
	canvas.draw_colored_polygon(outline.slice(0, 8), SOCKET_FILL)
	canvas.draw_rect(Rect2(x0 + c, y0 + line, rect.size.x - 2.0 * c, line), SOCKET_SHADE)  # the lip's shadow
	canvas.draw_polyline(outline, SOCKET_EDGE, line)
