class_name WorldPlaytest
extends Node
## DEBUG-ONLY playtest integrado do percurso (Sprint 09C): .\tools\playtest.ps1 -Fresh -World
## (ou --world-test / OMDC_WORLD_TEST=1).
## Nada daqui existe em release (todas as entradas checam OS.is_debug_build()). O estado do percurso NAO vive neste no:
## fica em RunState.world, entao sobrevive as trocas de cena.
##   F1..F6  salta para a regiao 01..06 (SO depuracao: nunca marca encontro como limpo)
##   Shift+F1 / F2 / F3  salta para o Desafio / Santuario / Segredo
##   F7  reinicia a run (nova run, volta ao Lobby como a morte faria)      F8  encher vida e mana
##   F9  derrota os inimigos vivos do encontro (pelo dano normal)           F10 relatorio no console + arquivo
##   F11 painel liga/desliga                                               F12 piloto automatico 01-06 (WorldRouteCheck)
## O painel mostra regiao, estado do encontro, orcamento (gerados/vivos/abatidos), tempo por regiao, abates por
## variante, cartas usadas, mana e vida restantes.
const JUMP_KEYS := {
	KEY_F1: "01_despertar",
	KEY_F2: "02_primeiro_contato",
	KEY_F3: "03_descoberta",
	KEY_F4: "04_travessia",
	KEY_F5: "05_corrupcao",
	KEY_F6: "06_encontro",
}
const BRANCH_KEYS := {KEY_F1: "d_desafio", KEY_F2: "s_santuario", KEY_F3: "x_segredo"}
const REPORT_PATH := "user://world_playtest_report.json"

var player: Player
var _label: Label
var _panel_on := true


static func enabled() -> bool:
	if not OS.is_debug_build():
		return false
	return OS.get_environment("OMDC_WORLD_TEST") == "1" or OS.get_cmdline_user_args().has("--world-test")


static func setup(target: Player) -> void:
	_attach.call_deferred(target)


static func _attach(target: Player) -> void:
	if not is_instance_valid(target):
		return
	var probe := WorldPlaytest.new()
	probe.name = "WorldPlaytest"
	probe.player = target
	target.add_child(probe)


func _ready() -> void:
	if WorldBalanceBot.bot_requested():
		_start_bot.call_deferred()  # -Bot (Sprint 12A): bot de medicao sem assistencia
	elif WorldRouteCheck.requested():
		_start_route.call_deferred(true)  # -Route: piloto automatico do percurso (Sprint 09E)
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(8, 96)
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0))
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 3)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_label)


func _world() -> WorldState:
	return Globals.current_run().world


func _region() -> Region:
	return WorldStage.region_in(get_tree().current_scene)


func _process(_delta: float) -> void:
	_label.visible = _panel_on
	if _panel_on:
		_label.text = _panel_text()


func _panel_text() -> String:
	var world := _world()
	var region := _region()
	var text := "[MUNDO] F1-F6 regiao 01-06 | Shift+F1-3 D/S/? | F7 nova run | F8 encher | F9 derrota | F10 relatorio\n"
	text += "Regiao: %s" % (region.region_id if region != null else "(fora das regioes)")
	if region != null and region.encounter != null:
		var plan := region.encounter.plan
		text += (
			" | encontro %s %s: gerados %d/%d, vivos %d, abatidos %d\n"
			% [
				region.encounter.definition.id,
				WorldState.Encounter.keys()[region.encounter.state],
				plan.spawned,
				plan.total(),
				plan.alive,
				plan.killed
			]
		)
	else:
		text += " | sem encontro\n"
	text += (
		"Tempo (s): %s | abates: %d | saltos de debug: %d\n"
		% [_times_text(world), world.total_kills(), world.debug_jumps]
	)
	text += (
		"Vida %d/%d | mana %.1f/%d | cartas usadas %d | negadas por mana %d"
		% [
			player.health.current_health,
			player.health.max_health,
			player.mana.current,
			int(player.mana.maximum),
			player.abilities_cast,
			player.mana_denied
		]
	)
	return text


func _times_text(world: WorldState) -> String:
	var parts: PackedStringArray = []
	for id: String in world.time_by_region:
		parts.append("%s %d" % [id.substr(0, 2).to_upper(), int(world.time_by_region[id])])
	return ", ".join(parts) if not parts.is_empty() else "-"


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := event as InputEventKey
	var code := key.keycode
	if key.shift_pressed and BRANCH_KEYS.has(code):
		jump_to(BRANCH_KEYS[code])
	elif JUMP_KEYS.has(code):
		jump_to(JUMP_KEYS[code])
	elif code == KEY_F7:
		restart_run()
	elif code == KEY_F8:
		player.health.current_health = player.health.max_health
		player.mana.restore(player.mana.maximum)
	elif code == KEY_F9:
		var region := _region()
		if region != null and region.boss_encounter != null:
			region.boss_encounter.debug_defeat()  # Sprint 10: F9 na 06 derrota o chefe
		elif region != null and region.encounter != null:
			region.encounter.debug_kill_all()
	elif code == KEY_F10:
		print_report()
	elif code == KEY_F11:
		_panel_on = not _panel_on
	elif code == KEY_F12:
		_start_route(false)


## Piloto automatico do percurso 01-06 (F12 ou `-Route`): ver WorldRouteCheck.
func _start_route(quit_when_done: bool) -> void:
	var check := WorldRouteCheck.new()
	check.name = "WorldRouteCheck"
	add_child(check)
	check.start(player, quit_when_done)


## Bot de medicao (-Bot): ver WorldBalanceBot.
func _start_bot() -> void:
	var bot := WorldBalanceBot.new()
	bot.name = "WorldBalanceBot"
	add_child(bot)
	bot.start(player, true)


## Salto de DEPURACAO: vai direto a uma regiao, sem tocar no estado dos encontros (nada vira "limpo").
func jump_to(region_id: String) -> bool:
	var info := WorldMap.region(region_id)
	if info.is_empty():
		return false
	var world := _world()
	world.debug_jumps += 1
	world.arrival = WorldStage.JUMP_ARRIVAL if WorldMap.open_world_enabled() else ""
	world.current_region = region_id
	Globals.next_scence_path = WorldMap.scene_for_region(region_id)
	var tree := Engine.get_main_loop() as SceneTree  # o no pode estar fora da arvore (piloto nascido no Lobby)
	Globals.previous_scence_path = tree.current_scene.scene_file_path
	if player.get_parent() != null:
		player.get_parent().remove_child(player)
	tree.change_scene_to_packed(Globals.loading_screen)
	return true


## Nova run: como a morte faria, volta ao Lobby (a run nova nasce la). O perfil permanente nao e tocado.
func restart_run() -> void:
	Globals.end_run("playtest_restart")
	Globals.next_scence_path = "res://levels/lobby.tscn"
	Globals.previous_scence_path = get_tree().current_scene.scene_file_path
	if player.get_parent() != null:
		player.get_parent().remove_child(player)
	Globals.player = null
	get_tree().change_scene_to_packed(Globals.loading_screen)


func report() -> Dictionary:
	var world := _world()
	var states := {}
	for id: StringName in world.encounters:
		states[String(id)] = WorldState.Encounter.keys()[world.state_of(id)]
	return {
		"region": world.current_region,
		"seconds_by_region": world.time_by_region,
		"visits": world.visits,
		"kills_by_enemy": world.kills_by_id,
		"encounters": states,
		"rewards_claimed": world.claimed.keys(),
		"debug_jumps": world.debug_jumps,
		"abilities_cast": player.abilities_cast,
		"mana_denied": player.mana_denied,
		"mana": snappedf(player.mana.current, 0.01),
		"mana_capacity": player.mana.maximum,
		"health": player.health.current_health,
		"health_max": player.health.max_health,
		"cards_owned": Globals.current_run().cards.owned.size(),
	}


func print_report() -> void:
	var data := report()
	print("[world-playtest] ", JSON.stringify(data))
	var file := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data, "  "))
