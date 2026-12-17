@tool
class_name RegionLayout
extends RefCounted
## Planta autoral de uma regiao em texto (world/layouts/<id>.txt) -> celulas por marcador. NAO e geracao procedural:
## o texto e desenhado a partir da grade do Mapa Mestre V02 e este parser so o le (deterministico).
## Cabecalho (antes da linha `---`):  scale: 2 | bridge <char> <id da ponte> (Sprint 09E) | card <char> <card_id>
## | heal <char> <n>
## | upgrade <char> <upgrade id> [mandatory] [sealed] (RC12: a capacity card placed in the world from the start;
## `mandatory` = on the obligatory route: the main exit of the region stays closed until it is taken; `sealed` =
## visible but only reachable once the region's encounter is cleared)
## | entrance <char> <identidade> [<n da dungeon>] (Sprint 09D: a celula marca o MEIO DA BASE da fachada; com <n> a
## entrada abre dungeon_<n>, Sprint 09E) | key <char> <item_id> (chave dourada unica do mundo)
## Legenda: espaco = Vazio, `.` piso, `,` trilha de terra, `#` obstaculo (ruina), `s` spawn, `J` inicio,
## `t` gatilho do combate, `R` recompensa do encontro, `B`/`U` marcadores do boss/purificacao;
## letras de ponte/carta/cura vem do cabecalho.

## Montagem definitiva (REFERENCIA.png): `origin: <x> <y>` = celula GLOBAL da primeira coluna/linha do texto. As celulas
## devolvidas por `cells_of`, `floor_cells`, `char_at` e `reachable_from` sao globais (origem do mundo = 0,0), entao
## a cena
## da regiao fica na mesma posicao que a ilha tem no mapa completo. Sem a diretiva (origem 0,0) nada muda.
const FLOOR_CHARS := ".,#sJtRBUX"

var scale := 2
var origin := Vector2i.ZERO  # em celulas (ver acima)
var width := 0
var height := 0
var rows: PackedStringArray = []
var cells: Dictionary = {}  # char -> Array[Vector2i]
var bridges: Dictionary = {}  # char -> id da ponte (WorldMap.BRIDGES); a celula e o ponto onde a ponte sai da ilha
var cards: Dictionary = {}  # char -> card id
var heals: Dictionary = {}  # char -> vida
var entrances: Dictionary = {}  # char -> identidade de dungeon (DungeonIdentity)
var entrance_hidden: Dictionary = {}  # char -> true: sem fachada nem colisao (D2 da referencia); o acesso fica
var entrance_dungeons: Dictionary = {}  # char -> cena da dungeon que a entrada abre (Sprint 09E; opcional)
var keys: Dictionary = {}  # char -> item_id da chave dourada colocada no mundo (Sprint 09E)
var upgrades: Dictionary = {}  # char -> {"id": id da melhoria, "mandatory": bool, "sealed": bool} (RC12)


static func load_file(path: String) -> RegionLayout:
	if not FileAccess.file_exists(path):
		return null
	return parse(FileAccess.get_file_as_string(path))


static func parse(text: String) -> RegionLayout:
	var layout := RegionLayout.new()
	var in_rows := false
	for raw in text.replace("\r", "").split("\n"):
		if not in_rows:
			var line := raw.strip_edges()
			if line == "---":
				in_rows = true
			elif line.begins_with("scale:"):
				layout.scale = maxi(int(line.substr(6).strip_edges()), 1)
			elif line.begins_with("origin:"):
				var xy := line.substr(7).strip_edges().split(" ", false)
				if xy.size() >= 2:
					layout.origin = Vector2i(int(xy[0]), int(xy[1]))
			elif line.begins_with("bridge "):
				var parts := line.split(" ", false)
				if parts.size() >= 3:
					layout.bridges[parts[1]] = parts[2]
			elif line.begins_with("card "):
				var parts := line.split(" ", false)
				if parts.size() >= 3:
					layout.cards[parts[1]] = parts[2]
			elif line.begins_with("entrance "):
				var parts := line.split(" ", false)
				if parts.size() >= 3:
					layout.entrances[parts[1]] = parts[2]
				if parts.size() >= 4:
					layout.entrance_dungeons[parts[1]] = "res://levels/dungeons/dungeon_%s.tscn" % parts[3]
				if parts.size() >= 5 and parts[4] == "hidden":
					layout.entrance_hidden[parts[1]] = true
			elif line.begins_with("upgrade "):
				var parts := line.split(" ", false)
				if parts.size() >= 3:
					layout.upgrades[parts[1]] = {
						"id": parts[2], "mandatory": parts.has("mandatory"), "sealed": parts.has("sealed")
					}
			elif line.begins_with("key "):
				var parts := line.split(" ", false)
				if parts.size() >= 3:
					layout.keys[parts[1]] = parts[2]
			elif line.begins_with("heal "):
				var parts := line.split(" ", false)
				if parts.size() >= 3:
					layout.heals[parts[1]] = int(parts[2])
			continue
		layout.rows.append(raw)
	while not layout.rows.is_empty() and layout.rows[layout.rows.size() - 1].strip_edges() == "":
		layout.rows.remove_at(layout.rows.size() - 1)
	layout.height = layout.rows.size()
	for y in layout.height:
		layout.width = maxi(layout.width, layout.rows[y].length())
		for x in layout.rows[y].length():
			var ch := layout.rows[y][x]
			if ch != " ":
				if not layout.cells.has(ch):
					layout.cells[ch] = []
				(layout.cells[ch] as Array).append(Vector2i(x, y) + layout.origin)
	return layout


func cells_of(ch: String) -> Array:
	return cells.get(ch, [])


func is_floor_char(ch: String) -> bool:
	return (
		FLOOR_CHARS.contains(ch)
		or bridges.has(ch)
		or cards.has(ch)
		or heals.has(ch)
		or entrances.has(ch)
		or keys.has(ch)
		or upgrades.has(ch)
	)


func floor_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in height:
		for x in rows[y].length():
			if is_floor_char(rows[y][x]):
				out.append(Vector2i(x, y) + origin)
	return out


func char_at(global_cell: Vector2i) -> String:
	var cell := global_cell - origin
	if cell.y < 0 or cell.y >= height or cell.x < 0 or cell.x >= rows[cell.y].length():
		return " "
	return rows[cell.y][cell.x]


## Celulas livres para andar (piso que nao e obstaculo), conectadas por 4 vizinhos a partir de `from`.
func reachable_from(from: Vector2i) -> Dictionary:
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for step in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			var ch := char_at(next)
			if seen.has(next) or ch == " " or ch == "#" or entrances.has(ch) or not is_floor_char(ch):
				continue
			seen[next] = true
			queue.append(next)
	return seen


## Validacao estrutural usada pelo teste generico: toda celula de interesse tem de ser alcancavel a pe.
func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if width == 0 or height == 0:
		out.append("planta vazia")
		return out
	var start: Array = cells_of("J")
	if start.is_empty():
		out.append("sem marcador de inicio J")
		return out
	var reach := reachable_from(start[0])
	for ch: String in cells:
		if ch == "#" or ch == "." or ch == "," or entrances.has(ch):
			continue
		for cell: Vector2i in cells[ch]:
			if not reach.has(cell) and ch != "t":
				out.append("marcador '%s' em %s inalcancavel a pe" % [ch, cell])
	var trigger: Array = cells_of("t")
	for cell: Vector2i in cells_of("J"):
		if trigger.has(cell):
			out.append("o inicio nao pode estar dentro do gatilho de combate")
	return out
