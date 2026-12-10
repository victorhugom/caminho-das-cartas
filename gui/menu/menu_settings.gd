class_name MenuSettings
extends RefCounted
## Configuracoes de VIDEO e ACESSIBILIDADE do jogador (menu V0.2): modo de janela, resolucao, reducao de movimento.
## Os volumes NAO vivem aqui: pertencem a `GlobalAudio` (user://audio_settings.cfg, Sprint 11). Persistido em
## user://settings.cfg. `reduce_motion` tambem alimenta `UiTokens.reduce_motion` (HUD/inventario respeitam).

const PATH := "user://settings.cfg"
const MODES: Array[String] = ["Janela", "Tela cheia"]
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1152, 648), Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)
]

static var fullscreen := false
static var resolution := Vector2i(1152, 648)  # padrao do jogo
static var reduce_motion := false
static var loaded := false
## So mexe no tamanho da janela depois que o jogador ESCOLHEU algo (arquivo com secao de video ou mudanca nas Opcoes):
## sem isso o jogo respeita a janela com que foi aberto (maximizada, --resolution, ferramentas de teste).
static var window_managed := false


## Le o arquivo (ausente/corrompido = padroes) e aplica. Idempotente.
static func load_and_apply(path := PATH) -> void:
	var cfg := ConfigFile.new()
	var ok := cfg.load(path) == OK
	fullscreen = bool(cfg.get_value("video", "fullscreen", false)) if ok else false
	var raw: Variant = cfg.get_value("video", "resolution", resolution) if ok else resolution
	resolution = _clean_resolution(raw)
	var motion_default := default_reduce_motion()
	reduce_motion = bool(cfg.get_value("access", "reduce_motion", motion_default)) if ok else motion_default
	window_managed = ok and cfg.has_section_key("video", "resolution")
	loaded = true
	apply()


static func save(path := PATH) -> Error:
	var cfg := ConfigFile.new()
	if window_managed:  # sem escolha de video do jogador, nada de video e gravado
		cfg.set_value("video", "fullscreen", fullscreen)
		cfg.set_value("video", "resolution", resolution)
	cfg.set_value("access", "reduce_motion", reduce_motion)
	return cfg.save(path)


## true on a touch device (Android / iOS): the OS owns the window, so no desktop window setting may touch it
static func is_mobile() -> bool:
	return OS.has_feature("mobile")


## Reduced graphics is the initial setting on mobile (a saved player choice wins); desktop keeps full effects.
static func default_reduce_motion() -> bool:
	return is_mobile()


static func apply() -> void:
	UiTokens.reduce_motion = reduce_motion
	if is_mobile():  # the OS owns the window; only the content scale follows the real screen ratio (no black bars)
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null:
			tree.root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		return
	if DisplayServer.get_name() == "headless":
		return
	var window := Engine.get_main_loop() as SceneTree
	if window == null:
		return
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if not window_managed:
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var screen := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(screen)
	var size := Vector2i(mini(resolution.x, usable.size.x), mini(resolution.y, usable.size.y))
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(usable.position + (usable.size - size) / 2)


static func set_fullscreen(on: bool) -> void:
	fullscreen = on
	window_managed = true
	apply()
	save()


static func set_resolution(value: Vector2i) -> void:
	resolution = _clean_resolution(value)
	window_managed = true
	apply()
	save()


static func set_reduce_motion(on: bool) -> void:
	reduce_motion = on
	apply()
	save()


## Movimento decorativo permitido? (variavel de ambiente OMDC_REDUCE_MOTION=1 tambem desliga, como no resto da UI)
static func motion_on() -> bool:
	return not reduce_motion and OS.get_environment("OMDC_REDUCE_MOTION") != "1"


static func resolution_index() -> int:
	return maxi(RESOLUTIONS.find(resolution), 0)


static func _clean_resolution(raw: Variant) -> Vector2i:
	var value := raw as Vector2i if raw is Vector2i else Vector2i(1152, 648)
	return value if RESOLUTIONS.has(value) else Vector2i(1152, 648)
