class_name BridgeAtlas
extends RefCounted
## Atlas das Pontes Suspensas V03 (assets/world/bridges/suspensa_v03/, manifest.json do pacote): 15 modulos de
## 96x96 px (3x3 celulas de 32). So os modulos usados pelas pontes do Mundo do Vazio: retas, curvas e ancoragens.
## As orientacoes ja existem no atlas: nada e girado nem espelhado. Portas: N = -y, E = +x, S = +y, O = -x.

const TEXTURE := preload("res://assets/world/bridges/suspensa_v03/ponte_suspensa_atlas.png")
const MODULE_PX := 96
const DECK_HALF_WIDTH := 25.0  # abertura geometrica do tablado = 60 px; a mascara do pacote caminha 50 (margem de 5 px)

## id -> celula do atlas (em modulos de 96 px)
const CELLS := {
	&"reta_NS": Vector2i(0, 0),
	&"reta_EO": Vector2i(1, 0),
	&"curva_NE": Vector2i(2, 0),
	&"curva_NO": Vector2i(3, 0),
	&"curva_SE": Vector2i(4, 0),
	&"curva_SO": Vector2i(0, 1),
	&"ancora_N": Vector2i(1, 2),
	&"ancora_E": Vector2i(2, 2),
	&"ancora_S": Vector2i(3, 2),
	&"ancora_O": Vector2i(4, 2),
}


static func port_of(dir: Vector2i) -> String:
	if dir.y < 0:
		return "N"
	if dir.y > 0:
		return "S"
	return "E" if dir.x > 0 else "O"


static func rect_of(id: StringName) -> Rect2:
	var cell: Vector2i = CELLS[id]
	return Rect2(Vector2(cell * MODULE_PX), Vector2(MODULE_PX, MODULE_PX))


static func straight_for(dir: Vector2i) -> StringName:
	return &"reta_EO" if dir.x != 0 else &"reta_NS"


## Curva que liga a porta voltada para o trecho anterior (-din) e a voltada para o seguinte (dout).
static func curve_for(din: Vector2i, dout: Vector2i) -> StringName:
	var ports := [port_of(-din), port_of(dout)]
	ports.sort()
	match "".join(ports):
		"EN":
			return &"curva_NE"
		"ES":
			return &"curva_SE"
		"NO":
			return &"curva_NO"
		"OS":
			return &"curva_SO"
	return &""


## Ancoragem cuja porta de terra (`landing`) fica voltada para a ilha: `to_island` = direcao do tablado para a ilha.
static func anchor_for(to_island: Vector2i) -> StringName:
	return StringName("ancora_" + port_of(to_island))
