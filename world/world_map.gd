class_name WorldMap
extends RefCounted
## A topologia canonica do Mundo do Vazio (Sprint 09C): regioes -> cenas, e quem liga com quem. E a UNICA tabela de rota
## (como EnvironmentRegistry e a unica tabela cena -> perfil). A grade do Mapa Mestre V02 e referencia espacial,
## nao pixels.
##
## Rota principal: 01 > 02 > 03 > 04 > 05 > 06. Ramificacoes a partir da 04: D (desafio), S (santuario), X (segredo,
## ligado so ao desafio). Nao existe atalho que pule uma regiao obrigatoria.

const DIR := "res://levels/world/"
const OPEN_WORLD_FLAG := "OMDC_OPEN_WORLD"  # 0/1 forces the continuous map off/on (default: the player's option, on)
const OPEN_WORLD_SCENE := "res://levels/world/world_void.tscn"
const LOBBY_DOOR_TARGET := "res://levels/main.tscn"  # o que a porta do Lobby aponta; a rota do mundo a desvia p/ 01
const MAIN := ["01_despertar", "02_primeiro_contato", "03_descoberta", "04_travessia", "05_corrupcao", "06_encontro"]

## id -> {scene, title, profile (EnvironmentProfile), encounter ("" = sem), layout (txt), kind}
const REGIONS := {
	"01_despertar":
	{
		"scene": DIR + "region_01_despertar.tscn",
		"title": "O Despertar",
		"profile": "01_ilha",
		"encounter": "r01_despertar",
		"kind": "main"
	},
	"02_primeiro_contato":
	{
		"scene": DIR + "region_02_primeiro_contato.tscn",
		"title": "Primeiro Contato",
		"profile": "02_primeiro_contato",
		"encounter": "r02_primeiro_contato",
		"kind": "main"
	},
	"03_descoberta":
	{
		"scene": DIR + "region_03_descoberta.tscn",
		"title": "A Descoberta",
		"profile": "03_descoberta",
		"encounter": "r03_descoberta",
		"kind": "main"
	},
	"04_travessia":
	{
		"scene": DIR + "region_04_travessia.tscn",
		"title": "A Travessia",
		"profile": "04_travessia",
		"encounter": "r04_travessia",
		"kind": "main"
	},
	"05_corrupcao":
	{
		"scene": DIR + "region_05_corrupcao.tscn",
		"title": "A Corrupcao",
		"profile": "05_corrupcao",
		"encounter": "r05_corrupcao",
		"kind": "main"
	},
	"06_encontro":
	{
		"scene": DIR + "region_06_encontro.tscn",
		"title": "O Encontro",
		"profile": "06_encontro",
		"encounter": "",
		"boss": true,
		"kind": "main"
	},
	"d_desafio":
	{
		"scene": DIR + "region_d_desafio.tscn",
		"title": "Desafio",
		"profile": "04_travessia",
		"encounter": "rd_desafio",
		"kind": "optional"
	},
	"s_santuario":
	{
		"scene": DIR + "region_s_santuario.tscn",
		"title": "Santuario",
		"profile": "s_santuario",
		"encounter": "",
		"kind": "optional"
	},
	"x_segredo":
	{
		"scene": DIR + "region_x_segredo.tscn",
		"title": "Segredo",
		"profile": "04_travessia",
		"encounter": "",
		"kind": "secret"
	},
}

## PONTES fisicas (Sprint 09E) entre regioes: id -> {a, b, main}. Cada ponte e um unico objeto andavel nos dois sentidos
## (nao ha portal entre regioes: portais ficam so para a entrada/saida do mundo e das dungeons). `a` e a regiao de
## origem na rota (a que vem antes); `main` = ponte da rota obrigatoria: o lado `a` so abre com o encontro de `a` limpo.
## As pontes opcionais/secreta so fecham enquanto ha combate na regiao em que o jogador esta.
const BRIDGES := {
	"01_02": {"a": "01_despertar", "b": "02_primeiro_contato", "main": true},
	"02_03": {"a": "02_primeiro_contato", "b": "03_descoberta", "main": true},
	"03_04": {"a": "03_descoberta", "b": "04_travessia", "main": true},
	"04_05": {"a": "04_travessia", "b": "05_corrupcao", "main": true},
	"05_06": {"a": "05_corrupcao", "b": "06_encontro", "main": true},
	"04_d": {"a": "04_travessia", "b": "d_desafio", "main": false},
	"04_s": {"a": "04_travessia", "b": "s_santuario", "main": false},
	"d_x": {"a": "d_desafio", "b": "x_segredo", "main": false},
}


const GEOMETRY_PATH := "res://world/layouts/world_bridges.json"
static var _geometry: Dictionary = {}
static var _geometry_loaded := false


## Geometria global das pontes (montagem definitiva): {path: Array[Vector2i] de tiles do eixo, a -> b; seam: tiles da
## cabeceira de `a` ate a costura}. Vazio = ponte reta antiga. Dado versionado (tools/world_map/build_world.py).
static func bridge_geometry(bridge_id: String) -> Dictionary:
	if not _geometry_loaded:
		_geometry_loaded = true
		var text := FileAccess.get_file_as_string(GEOMETRY_PATH) if FileAccess.file_exists(GEOMETRY_PATH) else ""
		var parsed: Variant = JSON.parse_string(text) if text != "" else {}
		_geometry = parsed if parsed is Dictionary else {}
	if not _geometry.has(bridge_id):
		return {}
	var raw: Dictionary = _geometry[bridge_id]
	var axis: Array[Vector2i] = []
	for point: Array in raw["path"]:
		axis.append(Vector2i(int(point[0]), int(point[1])))
	return {"path": axis, "seam": float(raw["seam"])}


static func region(id: String) -> Dictionary:
	return REGIONS.get(id, {})


static func region_of_scene(scene_path: String) -> String:
	for id: String in REGIONS:
		if REGIONS[id]["scene"] == scene_path:
			return id
	return ""


static func next_main(id: String) -> String:
	var index := MAIN.find(id)
	return MAIN[index + 1] if index >= 0 and index + 1 < MAIN.size() else ""


## A porta do Lobby aponta para o mapa antigo; com a rota do mundo ela entra na regiao 01 (o Lobby nao e editado).
static func redirect(scene_path: String) -> String:
	if scene_path != LOBBY_DOOR_TARGET:
		return scene_path
	return OPEN_WORLD_SCENE if open_world_enabled() else REGIONS[MAIN[0]]["scene"]


## The continuous map (one scene for the whole Void) is the default route. Off: the old route, one scene per region.
## OMDC_OPEN_WORLD=0/1 forces it (tests, tools); otherwise the player's option (MenuSettings.open_world).
static func open_world_enabled() -> bool:
	var flag := OS.get_environment(OPEN_WORLD_FLAG)
	if flag == "0":
		return false
	if flag == "1":
		return true
	return MenuSettings.open_world


## The scene that holds region `id` right now: the open-world stage, or the region's own scene on the old route.
static func scene_for_region(id: String) -> String:
	return OPEN_WORLD_SCENE if open_world_enabled() else str(region(id).get("scene", ""))


## Problemas da propria tabela (usado pelo teste): regiao inexistente, ponte principal que pula regiao.
static func problems() -> PackedStringArray:
	var out := PackedStringArray()
	for bridge_id: String in BRIDGES:
		var info: Dictionary = BRIDGES[bridge_id]
		for end: String in ["a", "b"]:
			if not REGIONS.has(info[end]):
				out.append("ponte %s: regiao desconhecida (%s)" % [bridge_id, info[end]])
		if bool(info["main"]) and MAIN.find(info["b"]) != MAIN.find(info["a"]) + 1:
			out.append("ponte %s pula ou volta regiao principal" % bridge_id)
	for id: String in REGIONS:
		if not ResourceLoader.exists(REGIONS[id]["scene"]):
			out.append("cena ausente: %s" % REGIONS[id]["scene"])
	return out


## Pontes que tocam uma regiao.
static func bridges_of(region_id: String) -> Array[String]:
	var out: Array[String] = []
	for bridge_id: String in BRIDGES:
		if BRIDGES[bridge_id]["a"] == region_id or BRIDGES[bridge_id]["b"] == region_id:
			out.append(bridge_id)
	return out


## Regiao do outro lado da ponte, vista de `from_region` ("" se a ponte nao toca essa regiao).
static func across(bridge_id: String, from_region: String) -> String:
	var info: Dictionary = BRIDGES.get(bridge_id, {})
	if info.is_empty():
		return ""
	if info["a"] == from_region:
		return info["b"]
	return info["a"] if info["b"] == from_region else ""


## Atravessa a ponte `bridge_id` a partir de `from_region`: a regiao de destino coloca o jogador no ponto de costura da
## MESMA ponte (continuidade visual). Mesma troca de cena das portas (tela de carregamento, jogador fora da arvore).
static func cross(bridge_id: String, from_region: String, tree: SceneTree) -> bool:
	var target := region(across(bridge_id, from_region))
	if target.is_empty():
		return false
	Globals.current_run().world.arrival = "bridge:%s" % bridge_id
	Globals.next_scence_path = target["scene"]
	Globals.previous_scence_path = tree.current_scene.scene_file_path
	var player := Globals.player as Node
	if player != null and player.get_parent() != null:
		player.get_parent().remove_child(player)
	tree.change_scene_to_packed(Globals.loading_screen)
	return true
