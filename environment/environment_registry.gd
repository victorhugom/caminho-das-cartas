class_name EnvironmentRegistry
extends RefCounted
## Qual perfil ambiental cada cena usa. E a UNICA tabela cena -> perfil: o mapa nao guarda nada disso.
## A distribuicao definitiva entre as areas e da Sprint 09 (level design): ate la, valores provisorios e conservadores.
## Fora da tabela (playgrounds de teste) nada e aplicado: o visual antigo permanece.

const DIR := "res://environment/profiles/"
const SCENES := {
	"res://levels/lobby.tscn": "01_despertar",
	"res://levels/main.tscn": "02_primeiro_contato",
	"res://levels/dungeons/dungeon_1.tscn": "dungeon",
	"res://levels/dungeons/dungeon_2.tscn": "dungeon",
	"res://levels/dungeons/dungeon_3.tscn": "dungeon",
	"res://levels/dungeons/dungeon_4.tscn": "dungeon",
}
## ordem de comparacao do playtest (frio -> boss)
const SEQUENCE: Array[String] = [
	"01_despertar", "02_primeiro_contato", "03_descoberta", "04_travessia", "05_corrupcao", "06_encontro", "dungeon"
]


static func profile_id_for(scene_path: String) -> String:
	if SCENES.has(scene_path):
		return SCENES[scene_path]
	# Sprint 09C: as regioes do Mundo do Vazio declaram o perfil no WorldMap (a rota e a unica tabela das regioes)
	return str(WorldMap.region(WorldMap.region_of_scene(scene_path)).get("profile", ""))


static func load_profile(profile_name: String) -> EnvironmentProfile:
	return load(DIR + profile_name + ".tres") as EnvironmentProfile


static func all_profiles() -> Array[EnvironmentProfile]:
	var out: Array[EnvironmentProfile] = []
	for profile_name in SEQUENCE:
		var profile := load_profile(profile_name)
		if profile != null:
			out.append(profile)
	return out
