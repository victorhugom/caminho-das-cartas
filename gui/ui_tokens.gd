class_name UiTokens
extends RefCounted
## Design tokens of the game UI (Sprint 07, "Altar de tarô"): ONE place for palette, scale, timings, pixel font and the
## shared Theme. HUD, tarot ritual, deck screen and tooltips read these instead of repeating raw colours and numbers.
## The game's native UI space is 1152x648 (Godot default viewport, canvas_items stretch).
##
## Rules: colour is never the only signal (every state also changes a shape, icon or number); pixel art is drawn 1:1 or
## at integer scale with nearest filtering; text is the project's own Minecraft.ttf at 16 (body) / 24 (title).

# ---- palette (semantic) ----------------------------------------------------------------------------------------------
const INK := Color(0.086, 0.078, 0.172)  # panel background
const INK_ALPHA := Color(0.086, 0.078, 0.172, 0.84)
const LINE := Color(0.337, 0.298, 0.588)  # resting border
const PAPER := Color(0.92, 0.91, 0.98)  # text
const MUTED := Color(0.59, 0.57, 0.71)  # secondary text, disabled
const GOLD := Color(0.94, 0.83, 0.51)  # selection / the player's action
const GOLD_DARK := Color(0.59, 0.47, 0.24)
const MANA := Color(0.38, 0.59, 1.0)  # the resource
const MANA_HI := Color(0.67, 0.84, 1.0)
const OK := Color(0.51, 0.92, 0.73)  # improvement / ready
const DANGER := Color(1.0, 0.31, 0.35)  # shortage / damage / refused
const OUTLINE := Color(0.03, 0.02, 0.08)  # text outline
const SHADE := Color(0.024, 0.02, 0.07, 0.67)  # darkening over art (cooldown)

# ---- scale -----------------------------------------------------------------------------------------------------------
const CARD := Vector2(88, 132)  # the V03 card face, 1:1
const ART_RECT := Rect2(6, 25, 76, 76)  # where the 76x76 art sits inside the face
const ORB := 24  # one mana unit
const ORB_GAP := 4
const MARGIN := 24
const FONT_BODY := 16
const FONT_TITLE := 24

# ---- timings (seconds). Fast game: 80..450 ms. -----------------------------------------------------------------------
const T_FAST := 0.1
const T_MED := 0.2
const T_SLOW := 0.45
const T_NEW_ORB := 0.45
const T_DENIED := 0.4
const T_SHAKE := 0.04
const LIFT := 8.0  # selected card rises this many px

const ICON_DIR := "res://assets/gui/icons/"
const FACE_DIR := "res://assets/cards/face_v03/"
const RARITY_FRAMES := ["comum", "incomum", "rara", "epica", "lendaria"]  # index = CardDefinition.Rarity

static var _font: Font
## textures held STRONGLY: a texture used only inside a _draw() would otherwise be freed as soon as the function ends
## (the resource cache is weak) and draw as a white rectangle
static var _textures: Dictionary = {}
static var _theme: Theme

## `OMDC_REDUCE_MOTION=1` (or the `reduce_motion` static) turns decorative motion off: durations collapse to 0 and
## shakes/pulses are skipped. Information (numbers, icons, outlines) never depends on motion.
static var reduce_motion := false


static func motion_on() -> bool:
	return not reduce_motion and OS.get_environment("OMDC_REDUCE_MOTION") != "1"


## `seconds`, or 0 when reduced motion is on.
static func dur(seconds: float) -> float:
	return seconds if motion_on() else 0.0


## The project's pixel font with the smoothing off (crisp at 16/24).
static func font() -> Font:
	if _font == null:
		var base := load("res://assets/fonts/Minecraft.ttf") as FontFile
		if base != null:
			var copy := base.duplicate() as FontFile
			copy.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			copy.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
			copy.hinting = TextServer.HINTING_NONE
			_font = copy
		else:
			_font = ThemeDB.fallback_font
	return _font


## Icon `name` ("mana", "recarga", "dano", "vitalidade", "alcance", "area_efeito", "cadencia") at 16 or 24 px.
static func icon(icon_name: String, px := 24) -> Texture2D:
	return _texture("%s%s_%d.png" % [ICON_DIR, icon_name, px])


## Any texture of the project through the same cache (the mana atlas V02 uses it).
static func texture(path: String) -> Texture2D:
	return _texture(path)


static func _texture(path: String) -> Texture2D:
	if not _textures.has(path):
		_textures[path] = load(path) as Texture2D
	return _textures[path]


## The face parts of the V03 card (base, rarity frame, verso).
static func face_base() -> Texture2D:
	return _texture(FACE_DIR + "base.png")


static func face_frame(rarity: int) -> Texture2D:
	return _texture("%sframes/%s.png" % [FACE_DIR, RARITY_FRAMES[clampi(rarity, 0, RARITY_FRAMES.size() - 1)]])


static func face_back() -> Texture2D:
	return _texture(FACE_DIR + "verso.png")


static func box(fill: Color, border: Color, width := 2, radius := 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.anti_aliasing = false
	return style


## The shared Theme (Label / Button / Panel / tooltip). Applied once to each UI root; children inherit.
static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = FONT_BODY
	t.set_color("font_color", "Label", PAPER)
	t.set_color("font_outline_color", "Label", OUTLINE)
	t.set_constant("outline_size", "Label", 3)
	t.set_stylebox("normal", "Button", box(INK_ALPHA, LINE))
	t.set_stylebox("hover", "Button", box(INK, PAPER))
	t.set_stylebox("pressed", "Button", box(Color(0.2, 0.17, 0.06), GOLD, 3))
	t.set_stylebox("focus", "Button", box(Color(0, 0, 0, 0), GOLD, 2))
	t.set_stylebox("disabled", "Button", box(Color(0.08, 0.075, 0.14, 0.6), Color(0.33, 0.31, 0.45)))
	t.set_color("font_color", "Button", PAPER)
	t.set_color("font_hover_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", MUTED)
	t.set_color("font_outline_color", "Button", OUTLINE)
	t.set_constant("outline_size", "Button", 2)
	t.set_stylebox("panel", "Panel", box(INK_ALPHA, LINE))
	t.set_stylebox("panel", "PanelContainer", box(INK_ALPHA, LINE))
	_theme = t
	return t


## A label with the project font and an outline; `size` 16 (body) or 24 (title).
static func label(text: String, size := FONT_BODY, color := PAPER) -> Label:
	var node := Label.new()
	node.text = text
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	return node
