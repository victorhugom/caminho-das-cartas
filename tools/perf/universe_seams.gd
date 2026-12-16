extends Node
## Diagnostico (RC10): atravessa as OITO pontes do Mundo do Vazio NOS DOIS SENTIDOS (16 travessias) com o Maguinho REAL e mede a
## continuidade do universo quadro a quadro: fundo sempre visivel (inclusive na tela de carregamento), sem salto do parallax,
## sem salto de cor, instancia unica, nenhum ceu antigo por baixo. O jogador anda 4 px por quadro ate a costura e alem dela.
## Roda no testbed: tools/perf/run_universe_seams.ps1. Argumentos (apos "--"): out=<json> [only=<id_da_ponte>] [fps=60]

const STEP_PX := 4.0
const START_TILES_BEFORE_SEAM := 5.0
const AFTER_SWAP_FRAMES := 90
const MAX_WALK_FRAMES := 900

var args := {}
var results: Array = []
var _frame_log: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	Engine.max_fps = int(args.get("fps", "60"))
	_run.call_deferred()


func _detach() -> void:
	var root := get_tree().root
	var placeholder := Node.new()
	root.add_child(placeholder)
	get_tree().current_scene = placeholder
	reparent(root)


func _run() -> void:
	await get_tree().create_timer(1.0).timeout
	_detach()
	if args.has("shots"):
		await _shots(str(args["shots"]))
		get_tree().quit()
		return
	for bridge_id: String in WorldMap.BRIDGES:
		if args.has("only") and args["only"] != bridge_id:
			continue
		var info: Dictionary = WorldMap.BRIDGES[bridge_id]
		for from_region: String in [info["a"], info["b"]]:
			await _cross(bridge_id, from_region)
	var f := FileAccess.open(str(args.get("out", "user://universe_seams.json")), FileAccess.WRITE)
	f.store_string(JSON.stringify({"godot": Engine.get_version_info()["string"], "crossings": results}, "  "))
	f.close()
	var bad := 0
	for r: Dictionary in results:
		if not r.get("ok", false):
			bad += 1
	print("UNIVERSE_SEAMS_DONE crossings=%d failed=%d" % [results.size(), bad])
	get_tree().quit()


func _save(dir: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])


func _zoom_all(value: float) -> void:
	for cam in get_tree().root.find_children("*", "Camera2D", true, false):
		(cam as Camera2D).zoom = Vector2(value, value)


## Espera `frames` quadros mantendo a regiao calma (sem inimigos nem projeteis): so evita que o Maguinho morra durante a captura.
func _wait_calm(frames: int) -> void:
	for i in frames:
		if i % 8 == 0:
			for e in get_tree().get_nodes_in_group("enemies"):
				(e as Node).queue_free()
		await get_tree().process_frame


func _bridge_of(region: Node, bridge_id: String) -> RegionBridge:
	return (region.get("bridges") as Dictionary).get(bridge_id) as RegionBridge


## Capturas de evidencia (RC10): travessia real de duas pontes, 3 perfis sobre a ponte e as 9 regioes afastadas.
func _shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	VoidUniverse.set_mode(VoidUniverse.Mode.HIGH, get_tree(), false)
	# 1) travessia real: Maguinho atravessando 01->02 e 04->s (cada quadro sem inimigos)
	for pair in [["01_02", "01_despertar"], ["04_s", "04_travessia"]]:
		var bridge_id: String = pair[0]
		var from_region: String = pair[1]
		await _load_region(from_region)
		var region := get_tree().current_scene
		var bridge := _bridge_of(region, bridge_id)
		_calm(region, bridge)
		var dir_v := (bridge.axis_point(bridge.seam_arc + 0.5) - bridge.axis_point(bridge.seam_arc - 0.5)).normalized()
		(Globals.player as Node2D).global_position = bridge.axis_point(_start_arc(bridge) - 3.0)
		await _wait_calm(30)
		var target := WorldMap.across(bridge_id, from_region)
		var walked := 0
		var swapped_at := -1
		while walked < MAX_WALK_FRAMES and (swapped_at < 0 or walked - swapped_at < 60):
			await get_tree().process_frame
			walked += 1
			if walked % 8 == 0:
				for e in get_tree().get_nodes_in_group("enemies"):
					(e as Node).queue_free()
			var current := Globals.player as Node2D
			if is_instance_valid(current) and current.is_inside_tree():
				current.global_position += dir_v * STEP_PX
			if swapped_at < 0 and _region_of_current() == target:
				swapped_at = walked
			var rel := walked - swapped_at if swapped_at >= 0 else -999
			if swapped_at < 0 and walked in [20, 60]:
				await _save(dir, "travessia_%s_antes_%d" % [bridge_id, walked])
			elif rel in [1, 2, 5, 30, 60]:
				await _save(dir, "travessia_%s_depois_%d" % [bridge_id, rel])
	# 2) os 3 perfis sobre a ponte 04->S (mais vazio no quadro), mesmo ponto
	await _load_region("04_travessia")
	var region_04 := get_tree().current_scene
	var bridge_04 := _bridge_of(region_04, "04_s")
	_calm(region_04, bridge_04)
	(Globals.player as Node2D).global_position = bridge_04.axis_point(bridge_04.seam_arc - 3.0)
	await _wait_calm(60)
	for m in [0, 1, 2]:
		VoidUniverse.set_mode(m, get_tree(), false)
		await _wait_calm(30)
		await _save(dir, "perfil_%d_%s" % [m, VoidUniverse.NAMES[m]])
	VoidUniverse.set_mode(VoidUniverse.Mode.HIGH, get_tree(), false)
	# 3) as 9 regioes, vista normal e afastada
	for region_id: String in ["01_despertar", "02_primeiro_contato", "03_descoberta", "04_travessia", "05_corrupcao", "06_encontro", "d_desafio", "s_santuario", "x_segredo"]:
		await _load_region(region_id)
		await _wait_calm(60)
		await _save(dir, "regiao_%s_normal" % region_id)
		_zoom_all(0.6)
		await _wait_calm(40)
		await _save(dir, "regiao_%s_afastada" % region_id)


func _universe() -> VoidUniverse:
	return VoidUniverse.instance(get_tree())


func _region_of_current() -> String:
	var scene := get_tree().current_scene
	return WorldMap.region_of_scene(scene.scene_file_path) if scene != null else ""


func _load_region(region_id: String) -> void:
	Globals.current_run().world.arrival = ""
	get_tree().change_scene_to_file(WorldMap.region(region_id)["scene"])
	await get_tree().process_frame
	while get_tree().current_scene == null or not get_tree().current_scene.is_node_ready() or _region_of_current() != region_id:
		await get_tree().process_frame
	for i in 40:
		await get_tree().process_frame


## Mantem a regiao calma: ponte aberta, sem inimigos (nada disso e o que se mede; so impede de morrer/travar no caminho).
func _calm(region: Node, bridge: RegionBridge) -> void:
	bridge.locked = false
	for e in get_tree().get_nodes_in_group("enemies"):
		(e as Node).queue_free()
	var encounter := region.get_node_or_null("Encounter")
	if encounter != null and encounter.has_method("debug_kill_all"):
		encounter.call("debug_kill_all")


func _sample(row: Dictionary, label: String) -> void:
	var u := _universe()
	var layers_behind := 0
	var scene := get_tree().current_scene
	if scene != null:
		for layer in scene.find_children("*", "CanvasLayer", true, false):
			if (layer as CanvasLayer).layer < 0:
				layers_behind += 1
	var instances := 0
	for child in get_tree().root.get_children():
		if child is VoidUniverse:
			instances += 1
	row["frames"] += 1
	if args.has("trace") and u != null:
		print("TRACE ", row["bridge"], " f=", row["frames"], " scene=", scene.scene_file_path.get_file() if scene != null else "<null>",
			" center=", u._center, " travel=", u.travel, " step=", snappedf(u.last_travel_step, 0.01), " vis=", u.visible)
	row["max_instances"] = maxi(row["max_instances"], instances)
	if layers_behind > 0:
		row["old_sky_frames"] += 1
	if u == null:
		row["missing_frames"] += 1
		return
	var path := scene.scene_file_path if scene != null else ""
	var loading := path == VoidUniverse.LOADING_SCENE
	if loading:
		row["loading_frames"] += 1
	if not u.visible:
		row["hidden_frames"] += 1
		_frame_log.append("%s hidden path=%s" % [label, path])
	if u.travel_jump:
		row["travel_jump_frames"] += 1
	if u.tint_jump:
		row["tint_jump_frames"] += 1
		print("TINTJUMP ", row["bridge"], " ", row["from"], " f=", row["frames"], " scene=", path.get_file(), " center=", u._center, " tint=", u.tint)
	if row["frames"] > 6:
		row["max_travel_step"] = maxf(row["max_travel_step"], u.last_travel_step)


## Ponto de partida na MESMA reta da costura (pontes em L: a esquina pode ficar entre a cabeceira e a costura).
func _start_arc(bridge: RegionBridge) -> float:
	var arc := 0.0
	var previous_vertex := 0.0
	for i in bridge.path.size() - 1:
		arc += float(maxi(absi(bridge.path[i + 1].x - bridge.path[i].x), absi(bridge.path[i + 1].y - bridge.path[i].y)))
		if arc < bridge.seam_arc:
			previous_vertex = arc
	return maxf(bridge.seam_arc - START_TILES_BEFORE_SEAM, minf(previous_vertex + 1.5, bridge.seam_arc - 1.0))


func _cross(bridge_id: String, from_region: String) -> void:
	var target := WorldMap.across(bridge_id, from_region)
	var row := {
		"bridge": bridge_id, "from": from_region, "to": target, "ok": false, "crossed": false, "frames": 0, "loading_frames": 0,
		"hidden_frames": 0, "missing_frames": 0, "old_sky_frames": 0, "travel_jump_frames": 0, "tint_jump_frames": 0,
		"max_travel_step": 0.0, "max_instances": 0, "swap_cam_delta": 0.0, "swap_sky_delta": -1.0, "swaps": 0,
		"tint_before": [], "tint_after": [], "problem": ""
	}
	results.append(row)
	await _load_region(from_region)
	var region := get_tree().current_scene
	var bridge := (region.get("bridges") as Dictionary).get(bridge_id) as RegionBridge
	if bridge == null:
		row["problem"] = "ponte ausente na regiao de origem"
		return
	_calm(region, bridge)
	var dir := (bridge.axis_point(bridge.seam_arc + 0.5) - bridge.axis_point(bridge.seam_arc - 0.5)).normalized()
	var player := Globals.player as Node2D
	player.global_position = bridge.axis_point(_start_arc(bridge))
	for i in 30:
		await get_tree().process_frame
	var u := _universe()
	if u == null:
		row["problem"] = "universo inexistente"
		return
	var swaps_before := u.swap_count
	row["tint_before"] = [snappedf(u.tint.x, 0.001), snappedf(u.tint.y, 0.001), snappedf(u.tint.z, 0.001)]
	var swapped_at := -1
	var walked := 0
	while walked < MAX_WALK_FRAMES:
		await get_tree().process_frame
		walked += 1
		var current := Globals.player as Node2D
		if is_instance_valid(current) and current.is_inside_tree():
			current.global_position += dir * STEP_PX
		if _region_of_current() == from_region and walked % 20 == 0:
			_calm(get_tree().current_scene, bridge) if is_instance_valid(bridge) else null
		_sample(row, "%s:%s" % [bridge_id, from_region])
		if swapped_at < 0 and _region_of_current() == target:
			swapped_at = walked
			row["crossed"] = true
		if swapped_at >= 0 and walked - swapped_at >= AFTER_SWAP_FRAMES:
			break
	u = _universe()
	if u != null:
		row["swaps"] = u.swap_count - swaps_before
		row["swap_cam_delta"] = snappedf(u.last_swap_cam_delta, 0.01)
		row["swap_sky_delta"] = snappedf(u.last_swap_sky_delta, 0.001)
		row["tint_after"] = [snappedf(u.tint.x, 0.001), snappedf(u.tint.y, 0.001), snappedf(u.tint.z, 0.001)]
	row["max_travel_step"] = snappedf(row["max_travel_step"], 0.01)
	row["ok"] = (
		row["crossed"]
		and row["swaps"] == 1
		and row["hidden_frames"] == 0
		and row["missing_frames"] == 0
		and row["old_sky_frames"] == 0
		and row["travel_jump_frames"] == 0
		and row["tint_jump_frames"] == 0
		and row["max_instances"] == 1
		and float(row["swap_sky_delta"]) < 0.01
	)
	print("UNIVERSE_SEAM ", JSON.stringify(row))
