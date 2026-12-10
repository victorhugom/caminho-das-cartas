class_name WorldBalanceBot
extends WorldRouteCheck
## DEBUG-ONLY (Sprint 12A): bot de MEDICAO, `.\tools\playtest.ps1 -Fresh -World -Bot`. Joga os encontros 01-05 e o chefe
## no jogo real, SEM assistencia de vida (o piloto -Route enche a vida):
## recompensas, mana, recarga, dano, inimigos e a morte sao os do jogo. So o movimento entre regioes e teletransportado.
## NAO e um jogador humano: mira no inimigo mais proximo, usa a carta mais eficiente que a mana paga e recua de inimigos
## corpo a corpo (sem esquiva e sem leitura de telegrafos). Serve como linha de base reprodutivel e comparavel entre
## perfis de balanceamento (a escuta/avaliacao humana continua obrigatoria). Grava `user://balance_bot_report.json`.

const BOT_REPORT := "user://balance_bot_report.json"
const MAX_SECONDS := 420.0  # tempo de jogo maximo por encontro/luta
const KITE_DISTANCE := 96.0
const PRIORITY: Array[StringName] = [&"earth", &"fire", &"basic", &"water", &"wind"]
const STAGES := [
	["01_despertar", "01_02", "02_primeiro_contato"],
	["02_primeiro_contato", "02_03", "03_descoberta"],
	["03_descoberta", "03_04", "04_travessia"],
	["04_travessia", "04_05", "05_corrupcao"],
	["05_corrupcao", "05_06", "06_encontro"],
]
const WANTED_CARDS: Array[String] = ["water", "fire"]

var rows: Array[Dictionary] = []
var _starved_frames := 0
var _pressed: Dictionary = {}


static func bot_requested() -> bool:
	return OS.is_debug_build() and OS.get_cmdline_user_args().has("--world-bot")


func _process(_delta: float) -> void:
	pass  # sem assistencia: a vida NAO e reposta


func _run() -> void:
	var playtest := get_parent() as WorldPlaytest
	if _region() == null or _region().region_id != "01_despertar":
		playtest.jump_to("01_despertar")
	if not await _wait_region("01_despertar"):
		print("[balance-bot] FAIL: regiao 01 nao carregou")
		_finish_bot()
		return
	CardAim.deterministic_input = true  # a mira segue o cursor "roteirizado" (o bot), nunca o mouse real
	var alive := true
	for step: Array in STAGES:
		var region := _region()
		_prepare(region)
		var row := await _fight_encounter(region)
		rows.append(row)
		if not row["cleared"]:
			alive = false
			break
		_take_pedestals(region)
		_activate_upgrades()
		if not await _cross(region, step[1], step[2]):
			break
	if alive and _region() != null and _region().region_id == "06_encontro":
		_prepare(_region())
		rows.append(await _fight_boss(_region()))
	_finish_bot()


## Pega as cartas que o percurso oferece (agua no 01, fogo no 03) e monta a mao: basico + as melhores que tem.
func _prepare(region: Region) -> void:
	for pedestal in region.pedestals:
		if is_instance_valid(pedestal) and pedestal.kind == RegionPedestal.Kind.CARD and pedestal.value in WANTED_CARDS:
			pedestal._on_interact(player)
	var owned: Array = Globals.current_run().cards.owned
	var hand: Array = ["basic"]
	for id: String in ["fire", "water"]:
		if owned.has(StringName(id)):
			hand.append(id)
	player.debug_equip(hand)
	player.select_shot(&"basic")


## Ativa as melhorias recebidas (o jogador seguraria a tecla 0,5 s): mesmo caminho do jogo.
func _activate_upgrades() -> void:
	var run := Globals.current_run()
	for id: StringName in UpgradeCatalog.ids():
		UpgradeActivation.activate(id, run, Globals.current_profile(), Globals.save_profile)


func _hand_snapshot() -> Dictionary:
	var hand: Array = []
	for id in Globals.current_run().cards.equipped_ids():
		hand.append(String(id))
	return {
		"hand": hand,
		"capacity": player.mana.maximum,
		"basic_cost": AbilityTuning.get_def(&"basic").mana_cost,
		"regen": AbilityTuning.MANA_REGEN_PER_SECOND,
	}


func _fight_encounter(region: Region) -> Dictionary:
	var row := _hand_snapshot()
	row["region"] = region.region_id
	row["hp_in"] = player.health.current_health
	var frames0 := Engine.get_physics_frames()
	var kills0: int = Globals.current_run().world.total_kills()
	var casts0: int = player.shots_fired + player.abilities_cast
	_starved_frames = 0
	region.encounter.activate()
	Engine.time_scale = 3.0
	var limit := int(MAX_SECONDS * Engine.physics_ticks_per_second)
	while not region.encounter.is_cleared() and not player.is_dying and Engine.get_physics_frames() - frames0 < limit:
		await _tree.physics_frame
		_step()
	_release_all()
	Engine.time_scale = 1.0
	row["cleared"] = region.encounter.is_cleared()
	row["died"] = player.is_dying
	row["seconds"] = snappedf(float(Engine.get_physics_frames() - frames0) / Engine.physics_ticks_per_second, 0.1)
	row["hp_out"] = player.health.current_health
	row["damage_taken"] = row["hp_in"] - row["hp_out"]
	row["kills"] = Globals.current_run().world.total_kills() - kills0
	row["casts"] = player.shots_fired + player.abilities_cast - casts0
	row["starved_s"] = snappedf(float(_starved_frames) / Engine.physics_ticks_per_second, 0.1)
	print("[balance-bot] ", JSON.stringify(row))
	return row


func _fight_boss(region: Region) -> Dictionary:
	var row := _hand_snapshot()
	row["region"] = "boss"
	row["hp_in"] = player.health.current_health
	var be := region.boss_encounter
	var frames0 := Engine.get_physics_frames()
	_starved_frames = 0
	be.begin_intro()
	Engine.time_scale = 3.0
	var limit := int(MAX_SECONDS * Engine.physics_ticks_per_second)
	while be.stage != BossEncounter.Stage.DEFEAT and be.stage != BossEncounter.Stage.DONE and not player.is_dying:
		await _tree.physics_frame
		if be.stage == BossEncounter.Stage.FIGHT:
			_step()
		if Engine.get_physics_frames() - frames0 > limit:
			break
	_release_all()
	Engine.time_scale = 1.0
	row["cleared"] = be.stage == BossEncounter.Stage.DEFEAT or be.stage == BossEncounter.Stage.DONE
	row["died"] = player.is_dying
	row["seconds"] = snappedf(float(Engine.get_physics_frames() - frames0) / Engine.physics_ticks_per_second, 0.1)
	row["hp_out"] = player.health.current_health
	row["damage_taken"] = row["hp_in"] - row["hp_out"]
	row["boss_hp_left"] = be.boss.health.current_health if is_instance_valid(be.boss) else 0
	row["starved_s"] = snappedf(float(_starved_frames) / Engine.physics_ticks_per_second, 0.1)
	print("[balance-bot] ", JSON.stringify(row))
	return row


## Um quadro de decisao: mira, recua de corpo a corpo e usa a carta mais eficiente que a mana paga.
func _step() -> void:
	if player.is_dying or player.is_transforming:
		_release_all()
		return
	var target: Node2D = null
	var best := INF
	for node in _tree.get_nodes_in_group("enemies"):
		var enemy := node as Node2D
		if enemy == null or not is_instance_valid(enemy) or ("is_dying" in enemy and enemy.is_dying):
			continue
		var d := enemy.global_position.distance_to(player.global_position)
		if d < best:
			best = d
			target = enemy
	if target == null:
		_release_all()
		return
	var to := target.global_position - player.global_position
	var view := player.get_viewport()
	player.card_aim.set_mouse_view_position(view.get_canvas_transform() * target.global_position)
	player.card_aim.aim_direction = to.normalized()
	_drive(-to.normalized() if best < KITE_DISTANCE and not _is_eye(target) else Vector2.ZERO)
	var chosen := _pick_card()
	if chosen == &"":
		_starved_frames += 1
		return
	if player.selected_shot != chosen:
		player.select_shot(chosen, false)
	player.try_fire()


func _is_eye(node: Node) -> bool:
	return node is EnemyEye or node is VoidBoss


func _pick_card() -> StringName:
	var hand: Array = Globals.current_run().cards.equipped_ids()
	for id: StringName in PRIORITY:
		if not hand.has(id):
			continue
		var def := AbilityTuning.get_def(id)
		if def != null and def.is_shot() and player.mana.can_spend(def.mana_cost) and player.cooldowns.is_ready(id):
			return id
	return &""


func _drive(direction: Vector2) -> void:
	for pair: Array in [
		["ui_left", -direction.x], ["ui_right", direction.x], ["ui_up", -direction.y], ["ui_down", direction.y]
	]:
		var strength := maxf(float(pair[1]), 0.0)
		if strength > 0.05:
			Input.action_press(pair[0], strength)
			_pressed[pair[0]] = true
		elif _pressed.get(pair[0], false):
			Input.action_release(pair[0])
			_pressed[pair[0]] = false


func _release_all() -> void:
	for action: String in _pressed:
		if _pressed[action]:
			Input.action_release(action)
	_pressed.clear()


func _finish_bot() -> void:
	var summary := {"bot": true, "assisted_health": false, "rows": rows, "unit": "game seconds / PV / mana units"}
	var file := FileAccess.open(BOT_REPORT, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(summary, "\t"))
	print("[balance-bot] RESULT ", JSON.stringify(summary))
	if _quit_when_done:
		_tree.quit(0)
