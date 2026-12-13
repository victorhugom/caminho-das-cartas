class_name BossEncounter
extends Node

const INTERACTABLE_SCENE := preload("res://interactable/interactable.tscn")
const BLUE_LIGHT := preload("res://assets/lights/lbluelight.png")
const PORTAL_ART := [
	preload("res://assets/world/portal/portal_mundos_ativo_01_96.png"),
	preload("res://assets/world/portal/portal_mundos_ativo_02_96.png"),
	preload("res://assets/world/portal/portal_mundos_ativo_03_96.png"),
]
const PORTAL_FPS := 6.0
## O encontro com a Sombra na regiao 06 (Sprint 10): apresentacao, chefe, derrota, purificacao, INTEGRACAO da sombra
## (o Maguinho nao a destroi), desbloqueio da Ultimate, prova opcional da transformacao, portal para o Mundo da Terra
## e encerramento da demo. Conduzido por este no (que sobrevive ao chefe) e guardado em RunState.world.claimed:
## "boss:purified" (sequencia concluida: reentrar nao refaz nada), "boss:trial" (prova usada), "boss:ended".
## Todos os numeros do chefe estao em BossDefinition; os tempos da sequencia, nas constantes abaixo.

signal stage_changed(stage: int)

enum Stage { DORMANT, INTRO, FIGHT, DEFEAT, INTEGRATE, DONE }

const BOSS_SCENE := preload("res://enemies/VoidBoss.tscn")
const PURIFY_SHEET := preload("res://assets/enemies/boss/purificacao_overlay.png")
const MONSTER_SHEET := preload("res://assets/player/personagem-Sheet.png")
const MONSTER_FRAME := 187  # idle do Monstro jogavel (sausage_monster.tscn)
const DEFINITION_PATH := "res://enemies/defs/boss_void_shadow.tres"
const TRIGGER_DISTANCE := 560.0
const INTRO_SECONDS := 3.0
const SHADE_TRAVEL := 1.8
const KEY_PURIFIED := "boss:purified"
const KEY_TRIAL := "boss:trial"
const KEY_ENDED := "boss:ended"
const LINES := {
	"intro": "Algo antigo desperta no centro da ilha.",
	"phase2": "A sombra se agita. Ela não quer ser vista.",
	"phase3": "Tudo o que ela guardou vem de uma vez.",
	"purify": "A corrupção se desfaz. Sobra só o que ela escondia.",
	"integrate": "O Maguinho não a destrói. Ele a aceita.",
	"unlock": "Transformação desbloqueada. Cada abate a carrega (Q).",
	"trial": "A sombra obedece.",
	"portal": "Um portal se abre: o Mundo da Terra.",
}

var region: Region
var stage := Stage.DORMANT
var definition: BossDefinition
var boss: VoidBoss
var portal: Node2D
var trial_pedestal: Node2D
var trial_encounter: EncounterController
var caption_text := ""
var boss_position := Vector2.ZERO
var portal_position := Vector2.ZERO
var ended := false
var _caption: Label
var _bar: Control
var _bar_fill := 1.0
var _caption_tween: Tween
var _ui: CanvasLayer


static func load_definition() -> BossDefinition:
	if ResourceLoader.exists(DEFINITION_PATH):
		var loaded := load(DEFINITION_PATH) as BossDefinition
		if loaded != null:
			return loaded
	return BossDefinition.new()  # os padroes do script valem o mesmo que o recurso salvo


func setup(owner_region: Region) -> void:
	region = owner_region
	name = "BossEncounter"
	definition = load_definition()
	var boss_cells: Array = region.layout.cells_of("B")
	var portal_cells: Array = region.layout.cells_of("U")
	boss_position = region.cell_to_world(boss_cells[0]) if not boss_cells.is_empty() else region.arena_rect.get_center()
	portal_position = region.cell_to_world(portal_cells[0]) if not portal_cells.is_empty() else boss_position
	_build_ui()
	if region.world.is_claimed(KEY_PURIFIED):
		stage = Stage.DONE  # ja concluido nesta run: nada reaparece, o portal continua la
		_make_portal()
		_offer_trial()
		return
	_spawn_boss()


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 6
	add_child(_ui)
	_caption = UiTokens.label("", UiTokens.FONT_BODY, UiTokens.PAPER)
	_caption.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_caption.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_caption.offset_top = -190.0
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_color_override("font_outline_color", Color.BLACK)
	_caption.add_theme_constant_override("outline_size", 5)
	_caption.modulate.a = 0.0
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_caption)
	_bar = Control.new()
	_bar.name = "BossBar"
	_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.offset_top = 56.0
	_bar.custom_minimum_size = Vector2(420, 34)
	_bar.size = Vector2(420, 34)
	_bar.position.x = -210.0
	_bar.visible = false
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	_ui.add_child(_bar)


func _draw_bar() -> void:
	var rect := Rect2(Vector2(0, 14), Vector2(420, 12))
	_bar.draw_rect(rect.grow(2), Color(0.02, 0.0, 0.06, 0.85))
	_bar.draw_rect(Rect2(rect.position, Vector2(rect.size.x * _bar_fill, rect.size.y)), Color(0.86, 0.38, 0.3))
	for at: float in [definition.phase2_at, definition.phase3_at]:
		_bar.draw_rect(Rect2(Vector2(rect.size.x * at - 1, 10), Vector2(2, 20)), UiTokens.GOLD)
	var font := ThemeDB.fallback_font
	_bar.draw_string(
		font, Vector2(0, 10), definition.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTokens.FONT_BODY, UiTokens.PAPER
	)


func say(key: String, seconds := 3.2) -> void:
	caption_text = String(LINES.get(key, key))
	_caption.text = caption_text
	if _caption_tween != null:
		_caption_tween.kill()
	_caption_tween = create_tween()
	_caption_tween.tween_property(_caption, "modulate:a", 1.0, 0.4)
	_caption_tween.tween_interval(seconds)
	_caption_tween.tween_property(_caption, "modulate:a", 0.0, 0.8)


func _set_stage(value: Stage) -> void:
	stage = value
	stage_changed.emit(int(value))


# ---------- chefe ----------


func _spawn_boss() -> void:
	boss = BOSS_SCENE.instantiate() as VoidBoss
	boss.definition = definition
	boss.position = boss_position
	boss.target = Globals.player
	region.enemies_root.add_child(boss)
	boss.phase_changed.connect(_on_phase_changed)
	boss.defeat_started.connect(_on_defeat_started)
	boss.defeated.connect(_on_boss_defeated)


func _process(delta: float) -> void:
	if stage == Stage.DORMANT and is_instance_valid(boss) and is_instance_valid(Globals.player):
		if Globals.player.global_position.distance_to(boss_position) < TRIGGER_DISTANCE:
			begin_intro()
	if stage == Stage.FIGHT and is_instance_valid(boss):
		_bar_fill = lerpf(_bar_fill, boss.health_fraction(), minf(delta * 8.0, 1.0))
		_bar.queue_redraw()


func begin_intro() -> void:
	if stage != Stage.DORMANT:
		return
	_set_stage(Stage.INTRO)
	GlobalAudio.cue(&"boss.appear", boss)
	say("intro", INTRO_SECONDS)
	if _camera() != null:
		Shaker.shake_by_preset(preload("res://utils/screen_shaker.tres"), _camera(), 2, 5, 20)
	await get_tree().create_timer(INTRO_SECONDS).timeout
	begin_fight()


func _camera() -> Node2D:
	var player_node: Node = Globals.player as Node
	return player_node.get_node_or_null("FollowCamera") as Node2D if player_node != null else null


func begin_fight() -> void:
	if stage != Stage.DORMANT and stage != Stage.INTRO:
		return
	if not is_instance_valid(boss):
		return
	_set_stage(Stage.FIGHT)
	RunTelemetry.boss_started()
	_bar.visible = true
	_bar_fill = 1.0
	_lock_exits(true)
	GlobalAudio.music.request(&"boss", &"BOSS")
	boss.activate()


func _lock_exits(value: bool) -> void:
	for bridge: RegionBridge in region.bridges.values():
		bridge.locked = value


func _on_phase_changed(phase: int) -> void:
	say("phase%d" % phase, 2.6)


func _on_defeat_started() -> void:
	if stage != Stage.FIGHT:
		return
	_set_stage(Stage.DEFEAT)
	RunTelemetry.boss_ended("defeated")
	_bar.visible = false
	# resolucao contemplativa: a trilha desce (nao some) enquanto a derrota, a purificacao e a integracao
	# soam UMA vez cada,
	# em sequencia (nunca sobrepostas): boss.death (VoidBoss) -> story.purification -> monster.awaken ->
	# story.void_complete
	GlobalAudio.music.request(&"boss", &"RESOLUTION")
	GlobalAudio.duck(&"Music", -5.0, 1.0, &"resolution")


## Fim da animacao de morte original (5 s): purificacao -> integracao -> desbloqueio -> portal.
func _on_boss_defeated() -> void:
	if stage != Stage.DEFEAT:
		return
	await _purify()
	await _integrate()
	_set_stage(Stage.DONE)
	_lock_exits(false)
	GlobalAudio.duck(&"Music", 0.0, 3.0, &"resolution")
	GlobalAudio.music.release(&"boss")
	region.world.claim(KEY_PURIFIED)
	_offer_trial()
	await get_tree().create_timer(1.6).timeout
	_make_portal(true)
	say("portal", 4.0)


func _purify() -> void:
	GlobalAudio.cue(&"story.purification")
	say("purify", 2.8)
	var overlay := Sprite2D.new()
	overlay.texture = PURIFY_SHEET
	overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	overlay.hframes = 5
	overlay.vframes = 5
	overlay.scale = Vector2(2.2, 2.2)
	overlay.position = boss.position + Vector2(0, -30)
	overlay.z_index = 5
	region.enemies_root.add_child(overlay)
	var run := create_tween()
	run.tween_property(overlay, "frame", 24, definition.purify_seconds).from(0)
	await get_tree().create_timer(definition.purify_seconds * 0.4).timeout  # o clarao: aqui o sprite troca
	_flash_screen(Color(1.0, 0.86, 0.45, 0.65))
	boss.sprite_2d.visible = false
	var shade := Sprite2D.new()  # a sombra purificada: o Monstro jogavel, sem a corrupcao
	shade.name = "Shade"
	shade.texture = MONSTER_SHEET
	shade.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shade.hframes = 12
	shade.vframes = 25
	shade.frame = MONSTER_FRAME
	shade.offset = Vector2(0, -28)
	shade.scale = Vector2(1.5, 1.5)
	shade.position = boss.position
	region.enemies_root.add_child(shade)
	await run.finished
	overlay.queue_free()
	await get_tree().create_timer(1.0).timeout


func _integrate() -> void:
	_set_stage(Stage.INTEGRATE)
	GlobalAudio.cue(&"monster.awaken")  # a sombra e integrada (SFX_030, despertar narrativo do Monstro)
	say("integrate", 3.4)
	var shade := region.enemies_root.get_node_or_null("Shade") as Sprite2D
	var who: Node2D = Globals.player as Node2D
	if shade != null and is_instance_valid(who):
		var spark := CPUParticles2D.new()
		spark.amount = 24
		spark.lifetime = 0.9
		spark.initial_velocity_min = 10.0
		spark.initial_velocity_max = 40.0
		spark.gravity = Vector2.ZERO
		spark.color = Color(1.0, 0.85, 0.4)
		spark.scale_amount_min = 1.5
		spark.scale_amount_max = 3.0
		shade.add_child(spark)
		var tween := create_tween()
		tween.tween_property(shade, "global_position", who.global_position, SHADE_TRAVEL).set_trans(Tween.TRANS_SINE)
		tween.parallel().tween_property(shade, "scale", Vector2(0.5, 0.5), SHADE_TRAVEL)
		tween.parallel().tween_property(shade, "modulate:a", 0.0, SHADE_TRAVEL)
		await tween.finished
		shade.queue_free()
	if is_instance_valid(who):
		var flash := create_tween()
		(who as CanvasItem).modulate = Color(2.0, 1.7, 0.9)
		flash.tween_property(who, "modulate", Color.WHITE, 0.8)
	_flash_screen(Color(1.0, 0.9, 0.55, 0.45))
	Globals.current_run().ultimate.unlock()
	say("unlock", 4.4)
	if is_instance_valid(boss):
		boss.queue_free()
	await get_tree().create_timer(1.2).timeout


func _flash_screen(color: Color) -> void:
	var rect := ColorRect.new()
	rect.color = color
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(rect)
	var tween := create_tween()
	tween.tween_property(rect, "color:a", 0.0, 0.6)
	tween.finished.connect(rect.queue_free)


# ---------- prova opcional da transformacao ----------


func _offer_trial() -> void:
	if region.world.is_claimed(KEY_TRIAL):
		return
	var node := Node2D.new()
	node.name = "TrialPedestal"
	node.position = region.cell_to_world(Vector2i(8, 7))
	var area := INTERACTABLE_SCENE.instantiate() as Interactable
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(44, 44)
	shape.shape = rect
	area.add_child(shape)
	area.interact_message = "Provar a transformação"
	area.interact.connect(_on_trial_interact)
	node.add_child(area)
	var light := PointLight2D.new()
	light.texture = BLUE_LIGHT
	light.energy = 0.5
	light.texture_scale = 0.5
	node.add_child(light)
	region.add_child(node)
	trial_pedestal = node


## Prova CONTROLADA e unica: enche a carga uma vez e solta um encontro pequeno e finito (nada da arena reaparece).
func _on_trial_interact(_body: Node2D) -> void:
	start_trial()


func start_trial() -> bool:
	if not region.world.claim(KEY_TRIAL):
		return false
	if is_instance_valid(trial_pedestal):
		trial_pedestal.queue_free()
	Globals.current_run().ultimate.fill()
	var def := EncounterCatalog.get_def(&"r06_prova")
	trial_encounter = EncounterController.new()
	trial_encounter.name = "TrialEncounter"
	region.add_child(trial_encounter)
	if (
		def == null
		or not trial_encounter.setup(def, region.world, region.spawn_positions, Globals.player, region.enemies_root)
	):
		trial_encounter.queue_free()
		trial_encounter = null
		push_warning("BossEncounter: encontro da prova ausente")
		return false
	trial_encounter.arena_rect = region.arena_rect
	trial_encounter.cleared.connect(func() -> void: say("trial", 3.0))
	trial_encounter.activate()
	say("Pressione Q: a sombra responde ao seu chamado.", 4.0)
	return true


# ---------- portal e encerramento ----------


func _make_portal(announce := false) -> void:
	if is_instance_valid(portal):
		return
	if announce:
		GlobalAudio.cue(&"story.void_complete")  # conclusao do Mundo do Vazio: so na revelacao, nao ao reentrar
	portal = _PortalMark.new()
	portal.name = "PortalTerra"
	portal.position = portal_position
	var area := INTERACTABLE_SCENE.instantiate() as Interactable
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(56, 56)
	shape.shape = rect
	area.add_child(shape)
	area.interact_message = "Atravessar o portal"
	area.interact.connect(func(_body: Node2D) -> void: end_demo())
	portal.add_child(area)
	region.add_child(portal)


func end_demo() -> void:
	if ended:
		return
	ended = true
	region.world.claim(KEY_ENDED)
	GlobalAudio.cue(&"world.portal_traverse")  # travessia entre MUNDOS (ponte de regiao: sem som)
	GlobalAudio.music.play_theme(&"ending_beyond", 2.5)  # MUS_003: encerramento, reproducao unica
	GlobalAudio.ambience.stop(2.5)
	var screen := DemoEnd.new()
	screen.name = "DemoEnd"
	get_tree().root.add_child(screen)


## Gancho de playtest/cenarios (DEBUG): derrota o chefe pelo caminho normal de dano.
func debug_defeat() -> bool:
	if not is_instance_valid(boss) or boss.brain == VoidBoss.Brain.DEAD:
		return false
	if stage == Stage.DORMANT or stage == Stage.INTRO:
		begin_fight()
	boss.health.apply_damage(float(boss.health.current_health), null)
	return true


## Portal para o Mundo da Terra: arte V03 (96x96, base fixa, 3 quadros de energia). E a saida da demo, nunca uma
## ligacao entre regioes (essas sao pontes). O brilho azul e a interacao seguem os mesmos.
class _PortalMark:
	extends Node2D
	var sprite: AnimatedSprite2D

	func _ready() -> void:
		z_index = 1
		var frames := SpriteFrames.new()
		frames.add_animation(&"ativo")
		frames.set_animation_speed(&"ativo", PORTAL_FPS)
		frames.set_animation_loop(&"ativo", true)
		for tex: Texture2D in PORTAL_ART:
			frames.add_frame(&"ativo", tex)
		sprite = AnimatedSprite2D.new()
		sprite.name = "PortalArt"
		sprite.sprite_frames = frames
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(sprite)
		sprite.play(&"ativo")
		var light := PointLight2D.new()
		light.texture = BLUE_LIGHT
		light.energy = 0.9
		light.texture_scale = 0.9
		add_child(light)
