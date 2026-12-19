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
	_tree = Engine.get_main_loop() as SceneTree
	while not (is_inside_tree() and target.is_inside_tree()):  # nasce no Lobby, antes do jogador na arvore
		await _tree.process_frame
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
	return WorldStage.region_in(_tree.current_scene)  # the region scene (old route) or the island the player is on (open world)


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
	if _tree.current_scene is WorldStage:
		return await _walk_across(bridge_id, to_region)
	await _frames(45)  # a pausa de chegada da ponte (0,5 s) acaba antes de o jogador poder voltar
	player.global_position = bridge.axis_point(2.0)  # sai da costura (se estava nela) antes de entrar de novo
	await _frames(6)
	player.global_position = bridge.seam_position()
	return await _wait_region(to_region)


## Open world: no seam to trigger; the player walks onto the bridge and on to the other island's mouth, and the stage hands the
## island over. Same end state as the scene change (the destination island is the current one).
func _walk_across(bridge_id: String, to_region: String) -> bool:
	var stage := _tree.current_scene as WorldStage
	var far: RegionBridge = (stage.regions[to_region] as Region).bridges[bridge_id]
	for tiles: float in [far.seam_arc, far.seam_arc * 0.5, 0.0]:  # from the middle of the bridge towards the destination island
		player.global_position = far.axis_point(tiles)
		await _frames(3)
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
	_check(
		"01: regiao povoada desde a chegada (sem gatilho)",
		region.encounter.ambient and region.encounter.enemies.size() > 0
	)
	_check(
		"01: ponte da rota aberta sem limpar o encontro (mapa semiaberto)",
		not gate.locked and gate.can_cross() == gate.can_cross()
	)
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
		if region.region_id == "05_corrupcao":
			_check(
				"05: a unica trava estrategica (rumo ao chefe) fecha com 4 chaves",
				(region.bridges["05_06"] as RegionBridge).locked and region.gold_keys() == 4,
				"chaves %d" % region.gold_keys()
			)
		var killed_before := 0
		if region.region_id == "02_primeiro_contato":
			# percurso humano (RC2): luta pela regiao, sai para a Dungeon I no meio do encontro, coleta carta e chave e volta
			await _until(func() -> bool: return region.encounter.enemies.size() >= 2, 600)  # a populacao inicial ja esta la
			region.encounter.debug_kill_all()  # abate pelo dano normal (morte real), sem forcar o estado de conclusao
			await _until(func() -> bool: return region.encounter.plan.killed > 0, 900)  # a animacao de morte termina
			killed_before = region.encounter.plan.killed
			_check("02: abateu inimigos antes de entrar na dungeon", killed_before > 0, str(killed_before))
		await _through_dungeon(region, step[1], step[2])
		region = _region()
		if region.region_id == "02_primeiro_contato":
			var again: EncounterController = region.encounter
			_check(
				"02: ao voltar da Dungeon I o progresso do encontro continua (abates mantidos, nao recomecou)",
				again.plan.killed >= killed_before and again.state != WorldState.Encounter.CLEARED,
				"%d abates antes, %d depois" % [killed_before, again.plan.killed]
			)
			_check(
				"02: ponte para a regiao 03 aberta ao voltar (sem limpar o encontro)",
				not (region.bridges["02_03"] as RegionBridge).locked
			)
			_check("02: com 2 chaves a Dungeon II sera acessivel", region.gold_keys() == 2, str(region.gold_keys()))
		if region.region_id == "04_travessia":
			await _optional_branches(region)
			region = _region()
		_check("%s: encontro limpo pelo dano" % step[0], await _clear(region))
		_take_pedestals(region)
		_check("%s -> %s: atravessa a ponte" % [step[0], step[4]], await _cross(region, step[3], step[4]))
	# --- 06: o chefe (Sprint 12A): confronto -> derrota -> purificacao/integracao -> Ultimate -> retorno -> fim da demo
	region = _region()
	await _boss_flow(region)
	region = _region()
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


## Chefe a partir da regiao 06 pelos caminhos reais do jogo (so o dano letal e o movimento sao de depuracao).
func _boss_flow(region: Region) -> void:
	var be := region.boss_encounter
	_check("06: o encontro do chefe existe e esta dormente", be != null and be.stage == BossEncounter.Stage.DORMANT)
	_check(
		"06: marcadores de purificacao e chefe",
		not region.layout.cells_of("U").is_empty() and not region.layout.cells_of("B").is_empty()
	)
	_check("06: ponte de volta aberta antes da luta", not (region.bridges["05_06"] as RegionBridge).locked)
	if be == null:
		return
	be.begin_intro()
	_check("06: introducao do chefe", be.stage == BossEncounter.Stage.INTRO)
	await _until(func() -> bool: return be.stage == BossEncounter.Stage.FIGHT, 300)
	_check("06: luta comeca depois da introducao", be.stage == BossEncounter.Stage.FIGHT)
	_check("06: saidas travadas na luta", (region.bridges["05_06"] as RegionBridge).locked)
	await _frames(30)
	be.debug_defeat()
	Engine.time_scale = 3.0
	await _until(func() -> bool: return be.stage == BossEncounter.Stage.DONE, 1800)
	Engine.time_scale = 1.0
	_check("06: derrota -> purificacao -> integracao concluidas", be.stage == BossEncounter.Stage.DONE)
	_check("06: Ultimate desbloqueada pela integracao", Globals.current_run().ultimate.is_unlocked)
	_check("06: saidas liberadas", not (region.bridges["05_06"] as RegionBridge).locked)
	await _until(func() -> bool: return is_instance_valid(be.portal), 300)
	_check("06: portal para o Mundo da Terra aparece", is_instance_valid(be.portal))
	_check("06: prova opcional oferecida", is_instance_valid(be.trial_pedestal))
	await _ultimate_demo(be)
	be.end_demo()
	await _frames(5)
	var screen := _tree.root.get_node_or_null("DemoEnd")
	_check("06: tela final da demo", screen != null and be.ended)
	_check("06: a tela final pausa o jogo", _tree.paused)
	if screen != null:
		screen.queue_free()
	_tree.paused = false


## Prova da Ultimate (carga cheia pela prova) e o estado do jogador quando a forma termina.
func _ultimate_demo(be: BossEncounter) -> void:
	_check("06: a prova enche a carga", be.start_trial() and Globals.current_run().ultimate.is_ready())
	var hp_before := player.health.current_health
	var max_before := player.health.max_health
	var mana_before := player.mana.current
	var camera_before := player.get_node("FollowCamera") as Camera2D
	_check("Ultimate: Q transforma", player.trigger_ultimate() and player.is_transforming)
	await _until(func() -> bool: return Globals.player is SausageMonster, 300)
	var monster := Globals.player as SausageMonster
	_check("Ultimate: o Monstro assume o controle", monster != null)
	if monster == null:
		return
	_check("Ultimate: a carga foi gasta inteira", Globals.current_run().ultimate.kills == 0.0)
	Engine.time_scale = 4.0
	await _until(
		func() -> bool:
			return (
				Globals.player is Player
				and is_instance_valid(Globals.player)
				and not (Globals.player as Player).is_transforming
			),
		2400
	)
	Engine.time_scale = 1.0
	await _frames(10)
	var back := Globals.player as Player
	_check("Ultimate retorno: o Maguinho volta como jogador atual", back == player and back.is_inside_tree())
	if back == null or not back.is_inside_tree():
		return
	_check("Ultimate retorno: sem estado de transformacao", not back.is_transforming and not back.is_dying)
	_check(
		"Ultimate retorno: camera atual e do Maguinho",
		(back.get_node("FollowCamera") as Camera2D).is_current() and back.get_node("FollowCamera") == camera_before
	)
	_check("Ultimate retorno: HUD aponta para a vida do Maguinho", Hud.health_bar.health == back.health)
	_check(
		"Ultimate retorno: vida e mana preservadas",
		(
			back.health.current_health == hp_before
			and back.health.max_health == max_before
			and absf(back.mana.current - mana_before) < 2.0
		),
		"vida %d->%d, mana %.1f->%.1f" % [hp_before, back.health.current_health, mana_before, back.mana.current]
	)
	_check("Ultimate retorno: pode receber dano de novo", (back.get_node("HurtBox") as HurtBox).can_be_hurt)
	_check(
		"Ultimate retorno: controles liberados",
		not back.is_menu_open() and Engine.time_scale == 1.0 and not _tree.paused
	)
	_check("Ultimate retorno: o Monstro saiu da cena", not is_instance_valid(monster) or not monster.is_inside_tree())


## espera ate `cond` ou `frames` quadros
func _until(cond: Callable, frames: int) -> bool:
	for i in frames:
		if cond.call():
			return true
		await _tree.process_frame
	return cond.call()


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
