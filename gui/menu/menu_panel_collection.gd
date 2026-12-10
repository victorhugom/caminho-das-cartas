class_name MenuPanelCollection
extends MenuPanel
## Baralho: a COLECAO PERMANENTE do jogador (`PlayerProfile.collection_ids`), lida do catalogo real (`CardCatalog`) com
## o
## widget de carta do jogo. NAO e a mao nem a reserva de uma jornada (essas sao montadas na preparacao, no Lobby, e
## vivem
## na run). Cartas ainda nao conquistadas aparecem como verso, sem nome, sem revelar o que fazem.

const COLUMNS := 6
const TILE := Vector2(100, 148)

var detail: Label
var tiles: Array[Button] = []
var owned_count := 0
var total_count := 0


func _init(profile: PlayerProfile = null) -> void:
	super._init("Baralho")
	custom_minimum_size = Vector2(720, 0)
	var current := profile if profile != null else Globals.current_profile()
	var owned := current.collection_ids()
	var all := CardCatalog.collection_ids()
	total_count = all.size()
	add_text(
		"Sua coleção permanente. A mão e a reserva de cada jornada são escolhidas na preparação, no Lobby.",
		17,
		MenuStyle.BLUE_TEXT
	)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(668, 168)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	body.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	for id in all:
		var has := owned.has(id)
		owned_count += 1 if has else 0
		var tile := _tile(id, has)
		grid.add_child(tile)
		tiles.append(tile)
	detail = add_text("", 18, Color("e9edf6"))
	detail.custom_minimum_size.y = 52
	default_focus = tiles[0] if not tiles.is_empty() else add_back()
	if not tiles.is_empty():
		add_back()
		_show_detail(0)


func _tile(id: StringName, has: bool) -> Button:
	var tile := Button.new()
	tile.custom_minimum_size = TILE
	tile.flat = true
	tile.focus_mode = Control.FOCUS_ALL
	tile.name = "Tile_%s" % id
	tile.set_meta("card_id", id)
	tile.set_meta("owned", has)
	var focus_style := StyleBoxFlat.new()
	focus_style.bg_color = Color(0.2, 0.45, 0.85, 0.12)
	focus_style.border_color = MenuStyle.GOLD
	focus_style.set_border_width_all(2)
	focus_style.set_corner_radius_all(6)
	tile.add_theme_stylebox_override("focus", focus_style)
	tile.add_theme_stylebox_override("hover", focus_style)
	var face: Control
	if has:
		face = CardView.build(id)
	else:
		var back := TextureRect.new()
		back.texture = UiTokens.face_back()
		back.custom_minimum_size = UiTokens.CARD
		back.modulate = Color(0.55, 0.6, 0.72, 0.85)
		face = back
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.position = (TILE - UiTokens.CARD) / 2.0
	tile.add_child(face)
	var index := tiles.size()
	tile.focus_entered.connect(
		func() -> void:
			_show_detail(index)
			cue.emit(&"navigate")
	)
	tile.mouse_entered.connect(tile.grab_focus)
	return tile


func _ready() -> void:
	_wire_neighbors()


func _show_detail(index: int) -> void:
	var tile := tiles[index]
	var id := StringName(tile.get_meta("card_id"))
	if not bool(tile.get_meta("owned")):
		detail.text = "Carta ainda não conquistada. (%d de %d na coleção)" % [owned_count, total_count]
		return
	var card := CardCatalog.card(id)
	detail.text = (
		"%s · custo %d\n%s" % [card.display_name, int(card.mana_cost), card.description.replace("\n", " ")]
		if card != null
		else String(id)
	)


## Grade <-> botao Voltar: baixo da ultima linha desce ao Voltar, cima do Voltar sobe a ultima carta.
func _wire_neighbors() -> void:
	if tiles.is_empty():
		return
	var back := buttons.get_child(0) as Control
	for i in tiles.size():
		var below := i + COLUMNS
		if below >= tiles.size():
			tiles[i].focus_neighbor_bottom = back.get_path()
	back.focus_neighbor_top = tiles[tiles.size() - 1].get_path()
