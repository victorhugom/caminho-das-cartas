class_name DungeonIdentity
extends RefCounted
## Identidades arquitetonicas das dungeons (Sprint 09D, pacote OMDC_Dungeons_Implementacao_V02). E a UNICA tabela
## identidade -> arte/colisao e cena -> identidade (como WorldMap e EnvironmentRegistry: unicas tabelas de rota/perfil).
## Tres identidades NAO significam tres dungeons: as quatro cenas reais (dungeon_1..4) continuam, com as mesmas chaves,
## portas e conexoes (levels/main.tscn); so recebem a pele do interior. Mudar o mapeamento = editar SCENES.
##
## Coordenadas de entrada: px do PNG (256 x 288). `base_y` = linha do chao onde a base da fachada pousa: e a origem do
## y-sort e do no (acima dela o sprite cobre o jogador, abaixo o jogador cobre os degraus). Colisao = so a base fisica,
## escrita a mao (nunca derivada do canal alfa). `door` = vao de acesso ao sul (livre de colisao).

const DIR := "res://assets/dungeons/"

const IDENTITIES := {
	"castelinho":
	{
		"title": "Castelinho",
		"region": "02_primeiro_contato",
		"base_y": 270,
		# pedra azul: torres/muralha macicas; o arco da porta fica sempre livre ate a soleira
		"collision":
		[
			[Vector2(24, 226), Vector2(100, 226), Vector2(100, 270), Vector2(24, 270)],
			[Vector2(160, 226), Vector2(238, 226), Vector2(238, 270), Vector2(160, 270)],
			[Vector2(100, 226), Vector2(160, 226), Vector2(160, 244), Vector2(100, 244)],
		],
		"door": Rect2(100, 244, 60, 44),
	},
	"alcapao":
	{
		"title": "Alçapão Abissal",
		"region": "04_travessia",
		"base_y": 231,
		# poco: o eixo inteiro (elipse do anel de pedra) bloqueia; a borda sul pousa o jogador diante da escada
		"collision":
		[
			[
				Vector2(210, 177),
				Vector2(204, 198),
				Vector2(186, 215),
				Vector2(159, 227),
				Vector2(128, 231),
				Vector2(97, 227),
				Vector2(70, 215),
				Vector2(52, 198),
				Vector2(46, 177),
				Vector2(52, 156),
				Vector2(70, 139),
				Vector2(97, 127),
				Vector2(128, 123),
				Vector2(159, 127),
				Vector2(186, 139),
				Vector2(204, 156),
			],
			[Vector2(22, 182), Vector2(46, 182), Vector2(46, 196), Vector2(22, 196)],
			[Vector2(210, 182), Vector2(234, 182), Vector2(234, 196), Vector2(210, 196)],
		],
		"door": Rect2(86, 231, 84, 40),
	},
	"fortaleza":
	{
		"title": "Fortaleza Arruinada",
		"region": "05_corrupcao",
		"base_y": 272,
		# V02: terraco + torres + ameias (espessura visivel); a base fisica e a faixa inferior da fachada
		"collision":
		[
			[Vector2(18, 222), Vector2(96, 222), Vector2(96, 272), Vector2(18, 272)],
			[Vector2(168, 222), Vector2(246, 222), Vector2(246, 272), Vector2(168, 272)],
			[Vector2(96, 222), Vector2(168, 222), Vector2(168, 240), Vector2(96, 240)],
		],
		"door": Rect2(96, 240, 72, 48),
	},
}

## cena de dungeon real -> identidade do interior. Quatro cenas, tres identidades: frio -> quente ao longo da progressao
## (1 e 2 = Castelinho, 3 = Alcapao, 4 = Fortaleza). Decisao reversivel (so esta tabela); as chaves/portas nao mudam.
## Acesso as quatro dungeons, IDENTICO ao das portas de levels/main.tscn (Sprint 09E): chave exigida e quantidade.
## A dungeon 4 so declara a quantidade (a porta antiga nunca marcou requires_key): preservado como estava.
const ACCESS := {
	"res://levels/dungeons/dungeon_1.tscn": {"requires_key": true, "quantity": 1},
	"res://levels/dungeons/dungeon_2.tscn": {"requires_key": true, "quantity": 2},
	"res://levels/dungeons/dungeon_3.tscn": {"requires_key": true, "quantity": 3},
	"res://levels/dungeons/dungeon_4.tscn": {"requires_key": false, "quantity": 4},
}

const SCENES := {
	"res://levels/dungeons/dungeon_1.tscn": "castelinho",
	"res://levels/dungeons/dungeon_2.tscn": "castelinho",
	"res://levels/dungeons/dungeon_3.tscn": "alcapao",
	"res://levels/dungeons/dungeon_4.tscn": "fortaleza",
}


static func ids() -> Array:
	return IDENTITIES.keys()


static func has(id: String) -> bool:
	return IDENTITIES.has(id)


static func info(id: String) -> Dictionary:
	return IDENTITIES.get(id, {})


static func for_scene(scene_path: String) -> String:
	return SCENES.get(scene_path, "")


static func has_scene(scene_path: String) -> bool:
	return SCENES.has(scene_path)


static func atlas_path(id: String) -> String:
	return DIR + id + "/Tilesets.png"


static func entrance_path(id: String) -> String:
	return DIR + id + "/entrada.png"


## Problemas da tabela (usado pelo teste): arquivo ausente, regiao desconhecida, colisao fora do PNG, vao sem acesso.
static func problems() -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in IDENTITIES:
		var data: Dictionary = IDENTITIES[id]
		if not ResourceLoader.exists(atlas_path(id)):
			out.append("%s: sem Tilesets.png" % id)
		if not ResourceLoader.exists(entrance_path(id)):
			out.append("%s: sem entrada.png" % id)
		if not WorldMap.REGIONS.has(data["region"]):
			out.append("%s: regiao %s desconhecida" % [id, data["region"]])
		var bounds := Rect2(0, 0, 256, 288)
		for poly: Array in data["collision"]:
			for point in poly:
				if not bounds.has_point(point):
					out.append("%s: ponto de colisao %s fora do PNG" % [id, point])
		var door: Rect2 = data["door"]
		var free_zone := Rect2(door.position.x + 2, door.position.y + 14, door.size.x - 4, door.size.y - 14)
		for poly: Array in data["collision"]:
			var rect := Rect2(poly[0], Vector2.ZERO)
			for point in poly:
				rect = rect.expand(point)
			if rect.intersects(free_zone):
				out.append("%s: colisao invade o vao de acesso" % id)
	for scene_path: String in SCENES:
		if not ResourceLoader.exists(scene_path):
			out.append("cena ausente: %s" % scene_path)
		if not IDENTITIES.has(SCENES[scene_path]):
			out.append("%s: identidade %s desconhecida" % [scene_path, SCENES[scene_path]])
	return out
