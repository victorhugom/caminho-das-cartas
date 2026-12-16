extends Node
## Modo de inspecao (SO desenvolvimento): renderiza cada regiao REAL do Mundo do Vazio, sem HUD, jogador, inimigos nem
## efeitos transitorios, em projecao ortografica 1:1 (1 px do jogo = 1 px da captura), e grava <out>/region_<id>.png
## mais region_<id>.json (retangulo global capturado). Todas as regioes usam a MESMA projecao: o compositor
## (compose_world.py) so posiciona as imagens por coordenada global.
## Uso: run_inspect.ps1 (gera a cena-casca no testbed com make_inspect_scene.gd e a roda como cena principal).

const PAD_TILES := 5
const FRAMES_TO_SETTLE := 8
const MAX_SIDE := 4096


func _ready() -> void:
	_run.call_deferred()


func _arg(prefix: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.trim_prefix(prefix)
	return ""


func _run() -> void:
	var out := _arg("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	var only := _arg("--only=")
	var mode := _arg("--mode=")  # world (padrao): so o cenario, fundo transparente | atmos: com ceu, nevoa e luz
	var wanted: PackedStringArray = only.split(",", false) if only != "" else PackedStringArray()
	for id: String in WorldMap.REGIONS:
		if not wanted.is_empty() and not wanted.has(id):
			continue
		await _capture(id, out, mode)
	get_tree().quit(0)


func _capture(id: String, out: String, mode: String) -> void:
	Globals.start_new_run()
	Globals.current_run().world.arrival = ""
	var viewport := SubViewport.new()
	viewport.size = Vector2i(64, 64)
	viewport.transparent_bg = mode != "atmos"
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_tree().root.add_child(viewport)
	var region := (load(WorldMap.REGIONS[id]["scene"]) as PackedScene).instantiate() as Region
	viewport.add_child(region)
	await get_tree().process_frame
	await get_tree().process_frame
	# sem jogador, inimigos, HUD: so o cenario
	var player := Globals.player as Node2D
	var view := _arg("--view=")  # "x,y,zoom": close (1280x720) centrado em x,y; --player=1 poe o Maguinho no centro
	if is_instance_valid(player):
		var show_player := _arg("--player=") == "1" and view != ""
		player.visible = show_player
		player.process_mode = Node.PROCESS_MODE_DISABLED
		if show_player:
			var parts := view.split(",")
			player.global_position = Vector2(float(parts[0]), float(parts[1]))
	var enemies := region.enemies_root
	if enemies != null:
		for child in enemies.get_children():
			child.queue_free()
	for layer in region.find_children("*", "CanvasLayer", true, false):
		# world: nenhum CanvasLayer (ceu, nevoa, HUD); atmos: so HUD/menus (layer > 0), o ceu e a nevoa ficam
		if mode != "atmos" or (layer as CanvasLayer).layer > 0:
			(layer as CanvasLayer).visible = false
	for camera in region.find_children("*", "Camera2D", true, false):
		(camera as Camera2D).enabled = false
	var rect := region.arena_rect
	for bridge: RegionBridge in region.bridges.values():
		for tile in RegionBridge.tiles_of_path(bridge.path):
			rect = rect.merge(Rect2(Vector2(tile) * 32.0, Vector2(32, 32)))
	rect = rect.grow(PAD_TILES * 32.0)
	rect.size = Vector2(minf(rect.size.x, MAX_SIDE), minf(rect.size.y, MAX_SIDE))
	viewport.size = Vector2i(rect.size)
	var camera := Camera2D.new()
	camera.position = rect.get_center()
	camera.zoom = Vector2.ONE
	if view != "":
		var v := view.split(",")
		camera.position = Vector2(float(v[0]), float(v[1]))
		camera.zoom = Vector2.ONE * float(v[2])
		viewport.size = Vector2i(1280, 720)
	viewport.add_child(camera)
	camera.make_current()
	for i in FRAMES_TO_SETTLE:
		await get_tree().process_frame
	if mode != "atmos":  # o controlador religa o ceu/nevoa sozinho: remove de vez e deixa renderizar
		for layer in region.find_children("*", "CanvasLayer", true, false):
			layer.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	var image := viewport.get_texture().get_image()
	if view != "":
		image.save_png("%s/close_%s.png" % [out, _arg("--tag=")])
		viewport.queue_free()
		Globals.player = null
		return
	image.save_png("%s/%s_%s.png" % [out, "atmos" if mode == "atmos" else "region", id])
	var meta := FileAccess.open("%s/%s_%s.json" % [out, "atmos" if mode == "atmos" else "region", id], FileAccess.WRITE)
	meta.store_string(
		JSON.stringify({"region": id, "rect": [rect.position.x, rect.position.y, rect.size.x, rect.size.y]})
	)
	meta.close()
	viewport.queue_free()
	Globals.player = null
	await get_tree().process_frame
