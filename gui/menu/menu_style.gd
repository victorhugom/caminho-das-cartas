class_name MenuStyle
extends RefCounted
## Estilo visual compartilhado do menu V0.2: serifada elegante (fonte do SISTEMA: nao redistribui arquivo de fonte; e
## provisoria, igual ao prototipo aprovado), dourado/azul do Mundo do Vazio, moldura ornamental dos paineis.
## Independente de UiTokens (que e o estilo pixel do gameplay): o menu e pintura ilustrativa por decisao de direcao de
## arte.

const GOLD := Color("f4dfad")
const GOLD_DIM := Color("b99b62")
const BLUE_TEXT := Color("b6c9e0")
const MUTED := Color("8490a3")
const PANEL_FILL := Color(0.035, 0.065, 0.15, 0.97)

static var _font: SystemFont


static func font() -> Font:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(
			["Georgia", "Cambria", "Palatino Linotype", "Liberation Serif", "DejaVu Serif"]
		)
		_font.font_weight = 500
		_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return _font


static func panel_box() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = PANEL_FILL
	s.border_color = GOLD_DIM
	s.set_border_width_all(2)
	s.set_corner_radius_all(8)
	s.shadow_color = Color(0.1, 0.45, 0.9, 0.22)
	s.shadow_size = 14
	s.content_margin_left = 26
	s.content_margin_right = 26
	s.content_margin_top = 20
	s.content_margin_bottom = 20
	return s


static func label(text: String, size := 20, color := Color("e9edf6")) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func button(text: String, size := 20) -> OmdcMenuButton:
	var b := OmdcMenuButton.new()
	b.setup("", text, font())
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = Vector2(0, 42)
	return b
