class_name WorldRouteCheck
extends Node
## DEBUG-ONLY (Sprint 09E): piloto automatico do percurso do Mundo do Vazio dentro do jogo real:
## .\tools\playtest.ps1 -Fresh -World -Route   (ou F12 no playtest do mundo). Cada passo usa o caminho normal do jogo
## (encontro por dano, Door/Interactable das dungeons, costura das pontes, pedestais); so o MOVIMENTO e teletransportado
## (o jogador aparece onde um jogador chegaria andando). Escreve `user://world_route_report.json` e imprime
## `[world-route] RESULT`. Cobre: rota 01-06, travessias das pontes (inclusive portao fechado), entrada/saida das
## 4 dungeons, chaves, encontros finitos, reentrada, areas opcionais/secreta, persistencia das recompensas e a
## preparacao da arena do chefe na regiao 06 (sem chefe). Nada daqui existe em release.

const REPORT_PATH := "user://world_route_report.json"
const MAX_FRAMES := 300
const CLEAR_FRAMES := 1500  # espera maxima por condicao (30 s a 30 fps)

var player: Player
var results: Array[Dictionary] = []
var _tree: SceneTree
var _quit_when_done := false


static func requested() -> bool:
	return OS.is_debug_build() and OS.get_cmdline_user_args().has("--world-route")


func start(target: Player, quit_when_done: bool) -> void:
	player = target
	_quit_when_done = quit_when_done
	_tree = target.get_tree()
	_run()


## O piloto nao testa sobrevivencia: mantem a vida cheia para a morte nao reiniciar a run no meio do percurso.
func _process(_delta: float) -> void:
	if not is_instance_valid(player):
		return
	var health := player.get_node_or_null("Health") as Health
	if health != null and health.current_health < health.max_health:
		health.current_health = health.max_health


func _check(name: String, ok: bool, detail := "") -> void:
	results.append({"name": name, "ok": ok, "detail": detail})
	print("[world-route] %s %s %s" % ["PASS" if ok else "FAIL", name, detail])


func _frames(count: int) -> void:
	for i in count:
		await _tree.process_frame


func _region() -> Region:
	return _tree.current_scene as Region


## espera a regiao `id` estar pronta com o jogador na arvore
func _wait_region(id: String) -> bool:
	for i in MAX_FRAMES:
		var region := _region()
		if region != null and region.region_id == id and region.is_node_ready() and player.is_inside_tree():
			await _frames(3)
			return true
		await _tree.process_frame
	return false


func _wait_scene(path: String) -> bool:
	for i in MAX_FRAMES:
		var scene := _tree.current_scene
		if scene != null and scene.scene_file_path == path and player.is_inside_tree():
			await _frames(5)
			return true
		await _tree.process_frame
	return false


func _keys() -> int:
	return (player.get_node("Inventory") as Inventory).has_item(Enums.ITEM_TYPE.Key_Gold).size()


func _world() -> WorldState:
	return Globals.current_run().world


func _clear(region: Region) -> bool:
	if region.encounter == null:
		return true
	region.encounter.activate()
	Engine.time_scale = 4.0  # orcamentos finitos levam dezenas de segundos: acelera so a espera
	for i in CLEAR_FRAMES:
		if region.encounter.is_cleared():
			break
		region.encounter.debug_kill_all()
		await _frames(5)
	Engine.time_scale = 1.0
	return region.encounter.is_cleared()


func _take_pedestals(region: Region) -> int:
	var taken := 0
	for pedestal in region.get_children():
		if pedestal is RegionPedestal and pedestal.kind == RegionPedestal.Kind.REWARD:
			pedestal._on_interact(player)
			taken += 1
	return taken


## Atravessa a ponte pelo caminho normal: o jogador aparece na costura e o gatilho do jogo faz a troca.
func _cross(region: Region, bridge_id: String, to_region: String) -> bool:
	var bridge: RegionBridge = region.bridges[bridge_id]
	await _frames(45)  # a pausa de chegada da ponte (0,5 s) acaba antes de o jogador poder voltar
	player.global_position = bridge.axis_point(2.0)  # sai da costura (se estava nela) antes de entrar de novo
	await _frames(6)
	player.global_position = bridge.seam_position()
	return await _wait_region(to_region)


func _through_dungeon(region: Region, dungeon_scene: String, label: String) -> void:
	var region_id := region.region_id  # a cena velha e liberada na troca
	var entrance: DungeonEntrance = null
	for node in region.entrances:
		if node.dungeon_scene == dungeon_scene:
			entrance = node
	_check("%s: entrada existe na regiao" % label, entrance != null)
	if entrance == null:
		return
	var access: Dictionary = DungeonIdentity.ACCESS[dungeon_scene]
	entrance.door.interactable.interactor = player
	var open := entrance.door.interactable.can_interact()
	_check("%s: chaves exigidas x possuidas" % label, open, "possui %d, exige %d" % [_keys(), access["quantity"]])
	player.global_position = entrance.door_front()
	entrance.door._on_interactable_interact(player)
	if not await _wait_scene(dungeon_scene):
		_check("%s: entra na dungeon" % label, false)
		return
	_check("%s: entra na dungeon" % label, true)
	var before := _keys()
	for node in _tree.current_scene.get_children():
		if node is PickableGoldKey:
			node.interact(player)
	await _frames(3)
	_check("%s: chave da dungeon pega uma vez" % label, _keys() == before + 1, "%d -> %d" % [before, _keys()])
	var exit_door := _tree.current_scene.get_node("Exit") as Door
	player.global_position = exit_door.global_position
	exit_door._on_interactable_interact(player)
	var ok := await _wait_region(region_id)
	_check("%s: sai para a mesma regiao" % label, ok)
	if ok:
		var back := _region()
		var node: DungeonEntrance = null
		for e in back.entrances:
			if e.dungeon_scene == dungeon_scene:
				node = e
		var distance := player.global_position.distance_to(node.return_point()) if node != null else 9999.0
		_check("%s: volta diante da fachada" % label, distance < 4.0, "distancia %.1f" % distance)


func _run() -> void:
	var playtest := get_parent() as WorldPlaytest
	if _region() == null or _region().region_id != "01_despertar":
		playtest.jump_to("01_despertar")  # salto de depuracao so para chegar ao ponto de partida
	await _wait_region("01_despertar")
	var region := _region()
	# --- 01: chave inicial, portao fechado, encontro finito, recompensa, ponte
	var key: PickableGoldKey = region.get_node_or_null("GoldKey_maingoldkey1")
	_check("01: chave inicial do mapa antigo esta no mundo", key != null)
	if key != null:
		key.interact(player)
		await _frames(3)
	_check("01: jogador tem 1 chave", _keys() == 1, str(_keys()))
	var gate: RegionBridge = region.bridges["01_02"]
	_check("01: ponte da rota fechada antes do encontro", gate.locked and not gate.can_cross())
	player.global_position = gate.seam_position()
	await _frames(20)
	_check("01: costura fechada nao troca de regiao", _region() == region)
	_check("01: encontro limpo pelo dano", await _clear(region))
	var claimed_before := _world().claimed.size()
	var taken := _take_pedestals(region)
	_check("01: recompensa entregue", taken >= 1 and _world().claimed.size() > claimed_before)
	_check("01: ponte abre depois do encontro", not gate.locked)
	_check("01 -> 02: atravessa a ponte", await _cross(region, "01_02", "02_primeiro_contato"))
	# --- 02 / 03 / 04 / 05: dungeon da regiao, encontro, ponte
	var chain := [
		["02_primeiro_contato", "res://levels/dungeons/dungeon_1.tscn", "dungeon 1", "02_03", "03_descoberta"],
		["03_descoberta", "res://levels/dungeons/dungeon_2.tscn", "dungeon 2 (2 chaves)", "03_04", "04_travessia"],
		["04_travessia", "res://levels/dungeons/dungeon_3.tscn", "dungeon 3 (3 chaves)", "04_05", "05_corrupcao"],
		["05_corrupcao", "res://levels/dungeons/dungeon_4.tscn", "dungeon 4 (4 chaves)", "05_06", "06_encontro"],
	]
	for step: Array in chain:
		region = _region()
		await _through_dungeon(region, step[1], step[2])
		region = _region()
		if region.region_id == "04_travessia":
			await _optional_branches(region)
			region = _region()
		_check("%s: encontro limpo pelo dano" % step[0], await _clear(region))
		_take_pedestals(region)
		_check("%s -> %s: atravessa a ponte" % [step[0], step[4]], await _cross(region, step[3], step[4]))
	# --- 06: so preparada
	region = _region()
	_check(
		"06: sem encontro nem chefe (Sprint 10)",
		region.encounter == null and region.enemies_root.get_child_count() == 0
	)
	_check(
		"06: marcadores de purificacao e chefe",
		not region.layout.cells_of("U").is_empty() and not region.layout.cells_of("B").is_empty()
	)
	_check("06: ponte de volta aberta", not (region.bridges["05_06"] as RegionBridge).locked)
	# --- reentrada de areas concluidas
	var claimed_all := _world().claimed.keys().duplicate()
	_check("06 -> 05: reentra na area concluida", await _cross(region, "05_06", "05_corrupcao"))
	region = _region()
	_check(
		"05: nada reaparece (sem inimigos, sem gatilho)",
		region.enemies_root.get_child_count() == 0 and region.get_node_or_null("CombatTrigger") == null
	)
	_check("05 -> 04: volta", await _cross(region, "04_05", "04_travessia"))
	region = _region()
	_check(
		"04: nada reaparece",
		region.enemies_root.get_child_count() == 0 and region.get_node_or_null("CombatTrigger") == null
	)
	var states_ok := true
	for id: String in WorldMap.REGIONS:
		var def_id: String = WorldMap.REGIONS[id]["encounter"]
		if def_id != "" and _world().state_of(StringName(def_id)) != WorldState.Encounter.CLEARED:
			states_ok = false
	_check("todos os encontros da rota concluidos", states_ok)
	_check(
		"recompensas nao duplicam apos reentradas",
		_world().claimed.keys().size() == claimed_all.size(),
		"%d" % claimed_all.size()
	)
	_check("chaves da run: 1 inicial + 1 por dungeon = 5", _keys() == 5, str(_keys()))
	_finish()


func _optional_branches(region: Region) -> void:
	# Desafio (combate opcional) e Segredo por ele; Santuario (cura)
	_check("04 -> Desafio: ponte opcional", await _cross(region, "04_d", "d_desafio"))
	var d := _region()
	_check("Desafio: encontro opcional limpo", await _clear(d))
	_take_pedestals(d)
	_check("Desafio -> Segredo: ponte secreta", await _cross(d, "d_x", "x_segredo"))
	var x := _region()
	_check("Segredo: tem a recompensa unica (carta)", not x.pedestals.is_empty())
	_check("Segredo -> Desafio: volta", await _cross(x, "d_x", "d_desafio"))
	d = _region()
	_check(
		"Desafio concluido nao reaparece",
		d.enemies_root.get_child_count() == 0 and d.get_node_or_null("CombatTrigger") == null
	)
	_check("Desafio -> 04: volta", await _cross(d, "04_d", "04_travessia"))
	var r4 := _region()
	_check("04 -> Santuario", await _cross(r4, "04_s", "s_santuario"))
	var s := _region()
	_check("Santuario: cura unica", s.pedestals.size() == 1)
	_check("Santuario -> 04", await _cross(s, "04_s", "04_travessia"))


func _finish() -> void:
	var failed := 0
	for entry in results:
		if not entry["ok"]:
			failed += 1
	var summary := {"total": results.size(), "failed": failed, "results": results}
	var file := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(summary, "\t"))
	print(
		(
			"[world-route] RESULT %d/%d passos ok, %d falhas (relatorio: %s)"
			% [results.size() - failed, results.size(), failed, REPORT_PATH]
		)
	)
	if _quit_when_done:
		_tree.quit(1 if failed > 0 else 0)
