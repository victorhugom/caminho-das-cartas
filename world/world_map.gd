class_name WorldMap
extends RefCounted
## A topologia canonica do Mundo do Vazio (Sprint 09C): regioes -> cenas, e quem liga com quem. E a UNICA tabela de rota
## (como EnvironmentRegistry e a unica tabela cena -> perfil). A grade do Mapa Mestre V02 e referencia espacial,
## nao pixels.
##
## Rota principal: 01 > 02 > 03 > 04 > 05 > 06. Ramificacoes a partir da 04: D (desafio), S (santuario), X (segredo,
## ligado so ao desafio). Nao existe atalho que pule uma regiao obrigatoria.

const DIR := "res://levels/world/"
const LOBBY_DOOR_TARGET := "res://levels/main.tscn"  # o que a porta do Lobby aponta; a rota do mundo a desvia p/ 01
const MAIN := ["01_despertar", "02_primeiro_contato", "03_descoberta", "04_travessia", "05_corrupcao", "06_encontro"]

## id -> {scene, title, profile (EnvironmentProfile), encounter ("" = sem), layout (txt), kind}
const REGIONS := {
	"01_despertar":
	{
		"scene": DIR + "region_01_despertar.tscn",
		"title": "O Despertar",
		"profile": "01_despertar",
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
		"profile": "04_travessia",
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

## Portais PAREADOS: id do portal -> {region, to (id do portal de destino)}. O destino e onde o jogador chega.
## Nome = "<regiao>_<para>": cada ponta e um no RegionPortal da cena, posto pelo marcador do layout.
const PORTALS := {
	"01_to_02": {"region": "01_despertar", "to": "02_from_01", "main": true},
	"02_from_01": {"region": "02_primeiro_contato", "to": "", "main": false},
	"02_to_03": {"region": "02_primeiro_contato", "to": "03_from_02", "main": true},
	"03_from_02": {"region": "03_descoberta", "to": "", "main": false},
	"03_to_04": {"region": "03_descoberta", "to": "04_from_03", "main": true},
	"04_from_03": {"region": "04_travessia", "to": "", "main": false},
	"04_to_05": {"region": "04_travessia", "to": "05_from_04", "main": true},
	"05_from_04": {"region": "05_corrupcao", "to": "", "main": false},
	"05_to_06": {"region": "05_corrupcao", "to": "06_from_05", "main": true},
	"06_from_05": {"region": "06_encontro", "to": "", "main": false},
	"04_to_d": {"region": "04_travessia", "to": "d_from_04", "main": false},
	"d_from_04": {"region": "d_desafio", "to": "", "main": false},
	"d_to_04": {"region": "d_desafio", "to": "04_from_d", "main": false},
	"04_from_d": {"region": "04_travessia", "to": "", "main": false},
	"04_to_s": {"region": "04_travessia", "to": "s_from_04", "main": false},
	"s_from_04": {"region": "s_santuario", "to": "", "main": false},
	"s_to_04": {"region": "s_santuario", "to": "04_from_s", "main": false},
	"04_from_s": {"region": "04_travessia", "to": "", "main": false},
	"d_to_x": {"region": "d_desafio", "to": "x_from_d", "main": false},
	"x_from_d": {"region": "x_segredo", "to": "", "main": false},
	"x_to_d": {"region": "x_segredo", "to": "d_from_x", "main": false},
	"d_from_x": {"region": "d_desafio", "to": "", "main": false},
}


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
	return REGIONS[MAIN[0]]["scene"] if scene_path == LOBBY_DOOR_TARGET else scene_path


## Problemas da propria tabela (usado pelo teste): destino inexistente, par sem volta, atalho que pula regiao principal.
static func problems() -> PackedStringArray:
	var out := PackedStringArray()
	for pid: String in PORTALS:
		var info: Dictionary = PORTALS[pid]
		if not REGIONS.has(info["region"]):
			out.append("portal %s: regiao desconhecida" % pid)
		var to: String = info["to"]
		if to != "" and not PORTALS.has(to):
			out.append("portal %s: destino %s inexistente" % [pid, to])
		if to != "" and PORTALS.has(to) and bool(info["main"]):
			var src: int = MAIN.find(info["region"])
			var dst: int = MAIN.find(PORTALS[to]["region"])
			if dst != src + 1:
				out.append("portal %s pula ou volta regiao principal" % pid)
	for id: String in REGIONS:
		if not ResourceLoader.exists(REGIONS[id]["scene"]):
			out.append("cena ausente: %s" % REGIONS[id]["scene"])
	return out


## Viaja para a ponta `portal_id` (a regiao dela e o ponto de chegada): mesma troca de cena das portas (tela de
## carregamento, jogador tirado da arvore e recolocado pela regiao de destino).
static func travel_to(portal_id: String, tree: SceneTree) -> bool:
	var info: Dictionary = PORTALS.get(portal_id, {})
	var target: Dictionary = REGIONS.get(info.get("region", ""), {})
	if target.is_empty():
		return false
	var run := Globals.current_run()
	run.world.arrival = portal_id
	Globals.next_scence_path = target["scene"]
	Globals.previous_scence_path = tree.current_scene.scene_file_path
	var player := Globals.player as Node
	if player != null and player.get_parent() != null:
		player.get_parent().remove_child(player)
	tree.change_scene_to_packed(Globals.loading_screen)
	return true
