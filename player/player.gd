class_name Player extends CharacterBody2D

const PROJECTILE_BASIC_CONFIG = preload("res://player/projectile/playerProjectile/basic_projectile.tres")
const DEATH_SCREEN = preload("res://gui/deathScreen.tscn")
## The shot sound the attack animations used to trigger (an audio track at 0.1 s of attack_*). Those animations
## no longer play (the shot leaves on input), so the sound is played by the real shot, see try_fire.
const SHOT_SOUND = preload("res://assets/sounds/magicshoot.mp3")

@onready var health: Health = $Health
@onready var hurt_box: HurtBox  = $HurtBox
@onready var shooter: Shooter = $Shooter
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var animation_player_take_hit: AnimationPlayer = $AnimationPlayerTakeHit
@onready var follow_camera: FollowCamera = $FollowCamera
@onready var inventory: Inventory = $Inventory

@export var ground_map_tile: TileMapLayer

@export var speed = 32 * 5
@export var dash_speed = 32 * 10
@export var walk_speed = 32 * 5
@export var dash_duration = 0.35
## Seconds counted AFTER the dash ends. M4.1: the timer is now decremented once per frame (it used to be twice, so
## the typed 1.0 was really 0.5 s); 0.5 keeps the approved, measured rhythm: 0.867 s from the input to the next dash.
@export var dash_cooldown = 0.5



var is_dying = false
var is_dashing = false
## true only while a WorldStage hands the Player from one island to the next (Node.reparent leaves and re-enters the tree): the
## children's `_exit_tree` cleanups (touch controls releasing the stick, spikes, menus, mouse mode) are for REAL exits and must not
## run then. Without this, crossing a bridge dropped the held movement.
static var reparenting := false

var is_being_hit = false
## RC12 playtest: after a hit the player is untouchable for this long (the 0.4 s hit stun + a window to walk or dash away).
## Without it a melee enemy (a 0.9 s swing that restarts at once) chained hit -> stun -> hit and the player never got a free frame.
const HIT_GRACE := 0.9
var hit_grace_left := 0.0
## RC12 playtest 2: the hit no longer pins the player. The stun is short (the dash cancels it) and the hit shoves the player
## away from the attacker: a slide that carries them out of the melee reach so they can walk or dash off.
const HIT_STUN := 0.15
const KNOCKBACK_SPEED := 340.0
const KNOCKBACK_DECEL := 1300.0  # px/s^2: ~0.26 s, ~44 px of slide
var hit_stun_left := 0.0
var knock_velocity := Vector2.ZERO
## true while the fire cooldown runs (name kept: scenarios and probes read it). It no longer blocks movement.
var is_atatcking = false
var is_transforming = false
var ultimate_fx: PlayerUltimate  # Sprint 12A: a Ultimate (player_ultimate.gd)

#region Combat 2.0 (360-degree aim)
## Orbit of the aiming card around the head (edit here, in the Player Inspector: CardAim is created by code). Defaults:
## the old circle radius horizontally, a conservative flattening vertically, centre on the chest anchor.
@export_group("Card orbit")
@export var card_orbit_radius_x := 14.0
@export var card_orbit_radius_y := 10.0
## shifts the orbit centre (and the origin of the aim) from the chest anchor (0, -16)
@export var card_orbit_center_offset := Vector2.ZERO
@export_group("")
## seconds the body keeps facing the aim (left/right) after a shot
@export var aim_face_duration := 0.4
## retry delay after a shot blocked by a point-blank wall (nothing consumed)
const BLOCKED_RETRY := 0.12
var card_aim: CardAim
var crosshair: AimCrosshair
var audio: PlayerAudio  # Sprint 11: sons a partir do estado real (player_audio.gd)
## state probe: shot sounds started (exactly one per shot that really leaves)
var shot_sounds_played := 0
## state probe: shots that really left minus shot sounds started (must stay 0: one sound per shot, none per rejection)
var shot_sound_balance: int:
	get:
		return shots_fired - shot_sounds_played
var fire_cooldown_timer := 0.0
var touch_move := Vector2.ZERO  # Android on-screen stick (0..1); ZERO = no finger
## after a card shot blocked by a point-blank wall, a HELD button waits this long before trying again
## (the basic attack has its own retry delay)
var _blocked_retry := 0.0
var shots_fired := 0
const CADENCE_REFERENCE_ANIMATION := "attack_down"
var shots_blocked := 0
## the cooldown the last shot started (evidence: it must be the same for every aim direction)
var last_fire_cooldown := 0.0
## angle between the last shot and the direction the card showed in the last rendered frame (must be 0)
var last_shot_card_error_deg := 0.0
var last_shot_origin := Vector2.ZERO
var last_shot_direction := Vector2.ZERO
var _attack_held := false
var _aim_face_timer := 0.0
## state probe: distance (rounded to 0.01 px) between the aim pivot and where the last projectile was really born
var last_spawn_distance: float:
	get:
		return snappedf(shooter.last_spawn_position.distance_to(card_aim.orbit_center()), 0.01)
## state probe: the last projectile's direction as the Shooter really spawned it
var last_spawn_direction: Vector2:
	get:
		return shooter.last_spawn_direction
#endregion

#region Abilities (M3: mana + individual cooldowns instead of consumable cards)
## mana, cooldowns and cards belong to the RUN (Globals.run) and are borrowed in _ready, so they survive scene changes
var mana: ManaPool
var cooldowns: AbilityCooldowns
var loadout := AbilityLoadout.new()
var run: RunState
var run_cards: RunCardState
var deck_manager: DeckManager
## the draw ritual UI
var ritual: TarotRitual
## a card picked up with a full inventory, waiting for replace-or-refuse (empty = none)
var pending_card: StringName = &""
## the world pickup waiting for the replace/refuse answer (full deck): it stays in the world until accepted
var pending_pickup: PickableItem = null

## a pickup interaction ended with this outcome (the HUD/tests can show `PickupResolver.message`)
signal pickup_reported(outcome: PickupResolver.Outcome, item: InventoryItem)
## a single-use upgrade card finished its activation attempt (M4.4)
signal upgrade_resolved(card: StringName, result: UpgradeActivation.Result)
var ability_hud: AbilityHud
## the 0.5 s hold that confirms a single-use card (M4.4); the HUD reads its progress
var upgrade_activator: UpgradeActivator
var upgrades_activated := 0
var _base_walk_speed := 0.0
## the shooting card the left button fires: lives in the run (survives scene changes); basic = free and infinite
var _ready_done := false
var selected_shot: StringName:
	get:
		return run.selected_shot
	set(value):
		run.selected_shot = value
## the targeted ability in preparation mode (empty = none)
var preparing: StringName = &""
## state probes of the select / instant / prepare flow
var shot_selections := 0
var instants_used := 0
var preparations_started := 0
var preparations_cancelled := 0
var preparations_confirmed := 0
var effects_refused := 0
var selected_shot_name: String:
	get:
		return String(selected_shot)
var preparing_name: String:
	get:
		return String(preparing)
var orbit_card_name: String:
	get:
		return String(card_aim.card_id)
## state probes: abilities cast, casts refused for lack of mana, mana gained from kills
var abilities_cast := 0
var mana_denied := 0
var last_ability: StringName = &""
## the ability whose cast was refused for lack of mana (the HUD flashes its slot); `denied_serial` counts refusals
var last_denied_id: StringName = &""
var denied_serial := 0
## total damage of the last cast (the multiplier x BASE_DAMAGE), for probes
var last_cast_damage := 0.0
## the effect node of the last non-projectile cast (freed when its animation ends), and its typed probe views
var last_delivery: Node
var last_earth_spikes: EarthSpikes:
	get:
		return last_delivery as EarthSpikes if is_instance_valid(last_delivery) else null
var last_fire_meteor: FireMeteor:
	get:
		return last_delivery as FireMeteor if is_instance_valid(last_delivery) else null
## clicks refused because the aimed ground point was not a legal one (ground-point cards)
var meteors_refused := 0
## state probes (scenarios read plain properties): mana, and the seconds left on each equipped ability
## probe (Sprint 10): a Ultimate ja foi desbloqueada nesta run
var ultimate_unlocked: bool:
	get:
		return run != null and run.ultimate.is_unlocked
var mana_now: float:
	get:
		return snappedf(mana.current, 0.01)
## whole MP (rounded down) and the number of spheres on the HUD: coarse probes that do not depend on the regeneration
var mana_whole: int:
	get:
		return floori(mana.current)
var mana_spheres: int:
	get:
		return ability_hud.mana_orbs.count
## "1" per equipped slot whose ability is cooling down, e.g. "100" = only slot 1
var time_scale_now: float:
	get:
		return snappedf(Engine.time_scale, 0.001)
var ritual_open: bool:
	get:
		return is_menu_open()
## the current options as "a-b-c" ability ids, and the draw counter (reopening must keep both)
var options_key: String:
	get:
		var parts: Array[String] = []
		for id in run_cards.option_ids():
			parts.append(String(id))
		return "-".join(parts)
var draw_id_now: int:
	get:
		return run_cards.draw.draw_id
var hp_now: int:
	get:
		return health.current_health
var cooling_slots: String:
	get:
		var out := ""
		for i in AbilityTuning.EQUIPPED_SLOTS:
			out += "0" if cooldowns.is_ready(loadout.ability_at(i)) else "1"
		return out
var cooldown_slot_1: float:
	get:
		return snappedf(cooldowns.remaining(loadout.ability_at(0)), 0.01)
var cooldown_slot_2: float:
	get:
		return snappedf(cooldowns.remaining(loadout.ability_at(1)), 0.01)
var cooldown_slot_3: float:
	get:
		return snappedf(cooldowns.remaining(loadout.ability_at(2)), 0.01)
#endregion

var last_anim_direction = "down"
var move_direction_vector = Vector2(0,0)

var dash_timer = 0.0
var dash_cooldown_timer = 0.0

func _ready() -> void:
	
	shooter.projectile_config = PROJECTILE_BASIC_CONFIG
	shooter.spawn_impact_fx = true
	shooter.source = self

	#aim setup: the orbiting card sits at chest height (the old side markers were at y = -16)
	card_aim = CardAim.new()
	card_aim.name = "CardAim"
	card_aim.position = Vector2(0, -16)
	card_aim.aim_source = CardAim.AimSource.MOVE_DIRECTION if OS.has_feature("mobile") else CardAim.AimSource.MOUSE
	card_aim.orbit_radius_x = card_orbit_radius_x
	card_aim.orbit_radius_y = card_orbit_radius_y
	card_aim.orbit_center_offset = card_orbit_center_offset
	card_aim.body_sprite = $LittleMage
	add_child(card_aim)

	# the aiming crosshair: the only cursor system while the player has control (hides itself in menus/dialogs/touch)
	crosshair = AimCrosshair.new()
	crosshair.name = "AimCrosshair"
	crosshair.card_aim = card_aim
	crosshair.subject = self
	add_child(crosshair)

	last_anim_direction = "down"
	animation_player.play("idle_down")
	
	is_transforming = false
	
	#camera setup
	follow_camera.ground_map_tile = ground_map_tile
	follow_camera.set_camera_limit()
	
	#health setup
	health.health_empty.connect(_on_health_empty)
	# the run remembers health, mana, cooldowns and cards between scenes (a new run starts in the lobby)
	if get_tree().current_scene.scene_file_path.contains("lobby"):
		Globals.start_new_run()
	run = Globals.current_run()
	run_cards = run.cards
	mana = run.mana
	cooldowns = run.cooldowns
	_base_walk_speed = walk_speed
	_apply_run_speed()
	upgrade_activator = UpgradeActivator.new()
	upgrade_activator.name = "UpgradeActivator"
	upgrade_activator.completed.connect(_on_upgrade_hold_completed)
	add_child(upgrade_activator)
	RunTelemetry.area(get_tree().current_scene.scene_file_path)
	# first Player of the run: full from the base max; later ones: as the run left it
	run.bind_health(health, PlayerBaseStats.max_health())
	hurt_box.damaged.connect(_on_hit)
	Hud.health_bar.health = health
	
	#inventory setup
	Hud.inventory = inventory
	inventory.item_added.connect(_on_inventory_item_added)
	
	run_cards.changed.connect(sync_loadout)
	sync_loadout()
	sync_loadout()
	card_aim.set_card(AbilityTuning.get_def(selected_shot), false)
	_ready_done = true
	if UpgradePlaytest.enabled() and abilities_enabled():
		UpgradePlaytest.spawn(self)  # debug-only controlled environment (playtest.ps1 -Upgrades)
	if EarthPlaytest.enabled() and abilities_enabled():
		debug_equip([&"basic", &"earth", &"fire"])  # the hand to compare Earth with the free shot and Fire
		debug_earth_arena()  # debug-only controlled environment (playtest.ps1 -Earth)
	PlaytestModes.setup(self)  # debug-only arenas: -Environment, -Ui, -Fire, -Card <id>

	ability_hud = AbilityHud.new()
	ability_hud.name = "AbilityHud"
	ability_hud.player = self
	add_child(ability_hud)
	ritual = TarotRitual.new()
	ritual.name = "TarotRitual"
	ritual.player = self
	add_child(ritual)
	deck_manager = DeckManager.new()
	deck_manager.name = "DeckManager"
	deck_manager.player = self
	add_child(deck_manager)

	ultimate_fx = PlayerUltimate.new()
	ultimate_fx.name = "PlayerUltimate"
	ultimate_fx.player = self
	add_child(ultimate_fx)

	audio = PlayerAudio.new()
	audio.name = "PlayerAudio"
	audio.body = self
	audio.player = self
	add_child(audio)

	Globals.player = self
	get_tree().call_group("enemies", "update_target")

func _physics_process(_delta: float) -> void:

	if follow_camera.zoom.x != Globals.camera_zoom:
		follow_camera.zoom.x = Globals.camera_zoom
		follow_camera.zoom.y = Globals.camera_zoom

	hit_grace_left = maxf(hit_grace_left - _delta, 0.0)
	hurt_box.can_be_hurt = can_take_damage()
	_blink_while_protected()
	
	# the dash cooldown: the ONLY place it is decremented (always, also while hit)
	if dash_cooldown_timer > 0:
		dash_cooldown_timer -= _delta
	
	ability_hud.visible = abilities_enabled()
	
	if is_menu_open() and is_dialog_active():
		ritual.close()  # a conversation started while the draw was open: the dialog wins, the controls come back
	mana.tick(_delta)
	cooldowns.tick(_delta)
	upgrade_activator.tick(_delta, _controls_blocked() or preparing != &"")
	_update_firing(_delta)

	if is_dying: return
	if is_being_hit:
		hit_stun_left -= _delta
		if hit_stun_left <= 0.0:
			is_being_hit = false
		else:
			velocity = knock_velocity  # stunned: no input, but the shove still slides the player away
			knock_velocity = knock_velocity.move_toward(Vector2.ZERO, KNOCKBACK_DECEL * _delta)
			if is_transforming == false:
				move_and_slide()
			return

	handle_movement_input()
	update_animation()
	
	if is_dashing:
		speed = dash_speed
		dash_timer -= _delta
		if dash_timer <= 0:
			is_dashing = false
			speed = walk_speed
			dash_cooldown_timer = dash_cooldown  # Começa o cooldown depois que o dash acabou
	
	if knock_velocity != Vector2.ZERO:
		velocity += knock_velocity  # the shove adds to what the player is doing (it never fights the input)
		knock_velocity = knock_velocity.move_toward(Vector2.ZERO, KNOCKBACK_DECEL * _delta)
	if is_transforming == false:
		move_and_slide()

## Attack input. _unhandled_input (not _input): a click that a UI control consumed (cards, menus) never shoots.
## Mouse events synthesised from touch are ignored exactly as before (touching the virtual joystick must not attack);
## the mobile AttackButton sends an InputEventAction and still works.
func _unhandled_input(event: InputEvent) -> void:
	if is_dying: return
	if Helper.is_touch_emulated_mouse(event): return
	if event.is_action_pressed("ui_attack"):
		if preparing != &"":
			confirm_preparation()  # this click confirms the ability: the shot of the selected card does NOT leave too
			return
		_attack_held = true
		try_fire()
	elif event.is_action_released("ui_attack"):
		_attack_held = false

func _input(event):

	if is_dying: return

	if event.is_action_pressed("ui_dash") and not is_menu_open() and not is_dialog_active():
		if preparing != &"":
			cancel_preparation()  # the right button cancels a preparation instead of dashing
		else:
			dash()
	var can_draw := abilities_enabled() and not get_tree().paused and not is_dialog_active()
	if event.is_action_pressed("ui_draw_cards") and can_draw:
		ritual.open()  # Tab; closing (Tab/Esc) is done by the ritual itself, which keeps listening while the tree is paused
	if event.is_action_pressed("ui_special_attack") and can_draw and preparing == &"":
		trigger_ultimate()
	if event.is_action_pressed("ui_test"):
		inventory.drop_item(0, global_position)
	if event is InputEventKey and not event.pressed:
		upgrade_activator.release(int(event.keycode) - int(KEY_1))  # letting go before 0.5 s cancels
	# keys 1/2/3 act by card type (select a shot / instant ability / prepare a targeted one)
	if event is InputEventKey and event.pressed and not event.echo:
		var slot := int(event.keycode) - int(KEY_1)
		if event.keycode == KEY_ESCAPE and preparing != &"":
			cancel_preparation()
			get_viewport().set_input_as_handled()  # the Esc that cancels a preparation must not also open the pause menu
		elif event.keycode == KEY_ESCAPE and can_draw and not ritual.is_open:
			ritual.open()  # Esc = pause menu = the card inventory (Sprint 10)
		elif slot >= 0 and slot < AbilityTuning.EQUIPPED_SLOTS:
			press_slot(slot)

func handle_movement_input():
	move_direction_vector = Input.get_vector( "ui_left", "ui_right", "ui_up","ui_down")
	if touch_move != Vector2.ZERO: move_direction_vector = touch_move
	velocity = move_direction_vector * speed

func update_animation():
	
	var direction = last_anim_direction
	var animation_type = "walk_"
	
	if velocity.length() > 0: #idle
		if is_dashing:
			animation_type = "dash_"
		
		var angle = atan2(velocity.y, velocity.x) # angle in [-PI, PI]
		if abs(angle) < 0.25 * PI:
			direction = "right"
		elif abs(angle) > 0.75 * PI:
			direction = "left"
		elif angle > 0.0:
			direction = "down"
		else:
			direction = "up"

	else: #walking
		animation_type = "idle_"
		
	# while shooting the body faces the aim horizontally (the card shows the exact angle); walking/dash direction is independent
	if _aim_face_timer > 0.0 and not is_dashing:
		direction = "right" if card_aim.aim_direction.x >= 0.0 else "left"

	last_anim_direction = direction
	if is_transforming == false:
		if animation_type == "dash_":
			animation_player.play(animation_type + direction, -1, 2)
		else:
			animation_player.play(animation_type + direction)
	
## Per-frame firing: cooldown, hold-to-fire, and the aim hints (facing before the mouse is used / mobile movement).
func _update_firing(delta: float) -> void:
	fire_cooldown_timer = maxf(fire_cooldown_timer - delta, 0.0)
	_blocked_retry = maxf(_blocked_retry - delta, 0.0)
	_aim_face_timer = maxf(_aim_face_timer - delta, 0.0)
	if _attack_held:
		_aim_face_timer = aim_face_duration  # keep facing the aim for as long as the button is held (no flip-flop between shots)
	is_atatcking = fire_cooldown_timer > 0.0
	card_aim.set_hint(move_direction_vector if move_direction_vector != Vector2.ZERO else _facing_vector())
	if _attack_held:
		if not Input.is_action_pressed("ui_attack"):
			_attack_held = false  # a release was lost (pause, focus): do not keep firing
		else:
			_cast(selected_shot, true)  # holding: repeats at the card's own cadence, refusals stay silent
	if preparing != &"":
		_refresh_preparation()
	else:
		_sync_shot_preview()

func _facing_vector() -> Vector2:
	match last_anim_direction:
		"left": return Vector2.LEFT
		"right": return Vector2.RIGHT
		"up": return Vector2.UP
		_: return Vector2.DOWN

## Left button / Space: fires the SELECTED shooting card (the basic attack by default: infinite, free, independent of
## any card). Returns true if a volley was fired. Nothing is spent unless a volley really leaves: cooldown, pause, or a
## point-blank wall return false untouched.
func try_fire() -> bool:
	return _cast(selected_shot)


## Scenario/test hook: select-and-use in one call. A shot card is selected AND fired once; an instant card executes;
## a targeted card enters preparation. (The real keys only select/execute/prepare: see press_slot.)
func cast_slot(slot: int) -> bool:
	var id := loadout.ability_at(slot)
	var def := AbilityTuning.get_def(id) if id != &"" else null
	if def == null or not abilities_enabled() or _controls_blocked():
		return false
	if def.is_shot():
		select_shot(id)
		return _cast(id)
	return press_slot(slot)


## Keys 1/2/3 (0-based slot): what the key does depends on the card equipped there (AbilityDef.Kind).
func press_slot(slot: int) -> bool:
	var id := loadout.ability_at(slot)
	var def := AbilityTuning.get_def(id) if id != &"" else null
	if def == null or not abilities_enabled() or _controls_blocked():
		return false
	match def.kind:
		AbilityDef.Kind.SHOT:
			cancel_preparation()
			select_shot(id)
			return true
		AbilityDef.Kind.INSTANT:
			cancel_preparation()
			return _use_effect(def, Vector2.ZERO, card_aim.aim_direction)
		AbilityDef.Kind.UNLOCK:
			cancel_preparation()
			return upgrade_activator.begin(slot, id)  # single-use power card: hold the key (see _on_upgrade_hold_completed)
		_:
			if preparing == id:
				cancel_preparation()
				return false
			return begin_preparation(def)


## Makes `id` the card the left button fires. Costs nothing, starts no cooldown, fires nothing.
func select_shot(id: StringName, animate := true) -> void:
	var def := AbilityTuning.get_def(id)
	if def == null or not def.is_shot():
		return
	if selected_shot != id:
		shot_selections += 1
	selected_shot = id
	card_aim.set_card(def, animate)
	_sync_shot_preview()


## Opens the preparation mode of a targeted card: preview on, orbit card = that card. Nothing is spent yet.
func begin_preparation(def: AbilityDef) -> bool:
	if not cooldowns.is_ready(def.id):
		return false
	if not mana.can_spend(def.mana_cost):
		_deny(def.id)
		return false
	preparing = def.id
	preparations_started += 1
	_attack_held = false
	card_aim.set_card(def)
	card_aim.show_preview(def.target_range, def.target_radius)
	return true


## Back to the previously selected shooting card; mana and cooldown untouched.
func cancel_preparation() -> void:
	if preparing == &"":
		return
	preparations_cancelled += 1
	_end_preparation()


func confirm_preparation() -> bool:
	var def := AbilityTuning.get_def(preparing)
	if def == null:
		_end_preparation()
		return false
	if not _use_effect(def, card_aim.target_point(), card_aim.aim_direction):
		return false  # invalid target / no mana: stays in preparation, nothing spent
	preparations_confirmed += 1
	_end_preparation()
	return true


func _end_preparation() -> void:
	preparing = &""
	card_aim.clear_preview()
	card_aim.set_card(AbilityTuning.get_def(selected_shot))
	_sync_shot_preview()


## Fire V04: while the meteor card is the selected shot the aim shows where it would fall (a pixel ring at the cursor
## point, 48-192 px from the card); the ring turns red when the click would be refused (no mana or not a legal point).
func _sync_shot_preview() -> void:
	if preparing != &"" or card_aim == null or mana == null:
		return
	var def := AbilityTuning.get_def(selected_shot)
	var live := def != null and abilities_enabled() and not _controls_blocked()
	var ok := live and CardCharges.can_afford(run_cards, mana, def)
	DeliveryModule.sync_preview(card_aim, def if live else null, global_position, ok)


## Keeps the preview colour honest: red when the click would be refused.
func _refresh_preparation() -> void:
	var def := AbilityTuning.get_def(preparing)
	if def == null or not card_aim.preview_active:
		return
	var ok := cooldowns.is_ready(def.id) and mana.can_spend(def.mana_cost)
	if ok and def.effect:
		ok = def.effect.can_use(self, card_aim.target_point(), card_aim.aim_direction)
	card_aim.preview_valid = ok


## Instant and targeted cards: mana, cooldown and the effect's own condition are checked; spent only on success.
func _use_effect(def: AbilityDef, target: Vector2, direction: Vector2) -> bool:
	if not cooldowns.is_ready(def.id):
		return false
	if not mana.can_spend(def.mana_cost):
		_deny(def.id)
		return false
	if def.effect and not def.effect.can_use(self, target, direction):
		effects_refused += 1
		return false
	mana.spend(def.mana_cost)
	RunTelemetry.ability(def.id, def.mana_cost)
	cooldowns.start(def.id, def.cooldown)
	if def.effect:
		def.effect.execute(self, target, direction)
	abilities_cast += 1
	last_ability = def.id
	last_cast_damage = 0.0
	if def.kind == AbilityDef.Kind.INSTANT:
		instants_used += 1
	var green := Color(0.45, 1.0, 0.55)
	CombatFx.burst(_fx_parent(), global_position + Vector2(0, -16), green, Vector2.UP, 8, 60.0, 0.4, 180.0)
	return true


func _fx_parent() -> Node:
	return get_tree().current_scene if get_tree().current_scene else self


func _deny(id: StringName) -> void:
	mana_denied += 1
	RunTelemetry.count(&"mana_denied")
	denied_serial += 1
	last_denied_id = id


func _controls_blocked() -> bool:
	return is_dying or is_transforming or get_tree().paused or is_menu_open() or is_dialog_active()


## Cards and abilities are not used in the lobby (the old hand was hidden there too).
func abilities_enabled() -> bool:
	return not get_tree().current_scene.scene_file_path.contains("lobby")


## the equipped slots always mirror the run's hand
func sync_loadout() -> void:
	var ids := run_cards.equipped_ids()
	for i in AbilityTuning.EQUIPPED_SLOTS:
		loadout.slots[i] = ids[i]
	# a card that left the hand can no longer be the selected shot / the one in preparation
	if preparing != &"" and not ids.has(preparing):
		cancel_preparation()
	# the selected shot must be in hand: otherwise the first shot card of the hand (none = nothing to fire)
	if selected_shot == &"" or not ids.has(selected_shot):
		var fallback := run_cards.first_shot_id()
		if fallback != &"":
			select_shot(fallback, _ready_done)
		else:
			selected_shot = &""


## Leaving the lobby for the first time of a run requires the initial 3-card build.
func needs_build_selection() -> bool:
	return not run.build_confirmed and get_tree().current_scene.scene_file_path.contains("lobby")


## true while a conversation box is on screen
func is_dialog_active() -> bool:
	return get_tree().get_nodes_in_group("dialog").size() > 0


## true while the draw menu is open: no attack, ability or dash may leave through it
func is_menu_open() -> bool:
	return ritual != null and ritual.is_open


func _cast(id: StringName, silent := false) -> bool:
	var def := AbilityTuning.get_def(id)
	var held_retry_wait := silent and _blocked_retry > 0.0
	if def == null or not def.is_shot() or _controls_blocked() or held_retry_wait:
		return false
	var is_basic := id == AbilityTuning.BASIC
	if is_basic and fire_cooldown_timer > 0.0:
		return false
	if not is_basic and not cooldowns.is_ready(id):
		return false
	if not CardCharges.can_afford(run_cards, mana, def):
		if not silent:
			_deny(id)
		return false
	var module := def.get_module()
	var ctx := CastContext.new()
	ctx.player = self
	ctx.def = def
	ctx.aim = card_aim
	ctx.shot = card_aim.solve_shot()
	ctx.point = card_aim.target_point()
	ctx.mask = shooter.projectile_mask()
	ctx.shooter = shooter
	ctx.follow_up = _follow_up_origin
	ctx.feet = global_position
	var shot := ctx.shot
	if not module.target_ok(ctx):  # a legal target (ground-point cards need a legal point: refused for free)
		shot.ok = false
		meteors_refused += 1 if module.ground_point() else 0
	if not shot.ok:
		shots_blocked += 1
		if is_basic:
			fire_cooldown_timer = BLOCKED_RETRY
		else:
			_blocked_retry = BLOCKED_RETRY
		card_aim.play_fizzle()
		return false
	last_delivery = module.cast(ctx)  # the module carries the cast out (projectile, sequence, meteor, area...)
	card_aim.element = def.element
	card_aim.play_recoil(CombatFx.element_color(def.element))
	var paid := CardCharges.pay(run_cards, mana, def)  # atomic: settled once, after the shot left
	RunTelemetry.shot(id, paid)
	if audio.cast(def):  # one cue per shot that really leaves (a refused shot never gets here)
		shot_sounds_played += 1
	if is_basic:
		fire_cooldown_timer = def.cooldown
		last_fire_cooldown = fire_cooldown_timer
	else:
		cooldowns.start(id, def.cooldown)
		abilities_cast += 1
		last_ability = id
	last_cast_damage = def.damage_mult * AbilityTuning.BASE_DAMAGE
	_aim_face_timer = aim_face_duration
	shots_fired += 1
	last_shot_origin = shot.origin
	last_shot_direction = shot.direction
	last_shot_card_error_deg = snappedf(rad_to_deg(absf(shot.direction.angle_to(card_aim.aim_direction))), 0.001)
	return true


## Test hook (scenarios/tests): a deterministic fresh run (fixed draw seed, playtest reserve, build confirmed).
func debug_reset_run(seed_value: int) -> void:
	Globals.run = RunState.new_run(AbilityTuning.DEFAULT_LOADOUT, AbilityTuning.PLAYTEST_RESERVE, seed_value)
	Globals.run.build_confirmed = true
	run = Globals.run
	run_cards = run.cards
	mana = run.mana
	cooldowns = run.cooldowns
	run_cards.changed.connect(sync_loadout)
	sync_loadout()
	run.bind_health(health, health.max_health)


## Test hook (scenarios/tests): equips these 3 card ids (units owned, reserve empty) and keeps the run's draw seed.
func debug_equip(ids: Array) -> void:
	var typed: Array[StringName] = []
	for id in ids:
		typed.append(StringName(id))
	run_cards.reset_build(typed, [], 7)


## Test hook (scenarios/tests): a known deck: these card ids equipped (empty id = empty slot) and these in the reserve.
func debug_deck(equipped: Array, reserve: Array) -> void:
	var hand: Array[StringName] = []
	for id in equipped:
		hand.append(StringName(id))
	var extra: Array[StringName] = []
	for id in reserve:
		extra.append(StringName(id))
	run_cards.reset_build(hand, extra, 7)


## Test hook (scenarios): marks the journey as not started yet (the deck screen asks again)
func debug_set_build_confirmed(value: bool) -> void:
	run.build_confirmed = value


## state probes: empty hand positions and whether the journey was confirmed (deck screen scenario)
var empty_slots: int:
	get:
		return run_cards.equipped_ids().count(&"")
var journey_started: bool:
	get:
		return run.build_confirmed


## the hand as text ("basic,fire,-"): state probe for the deck screen scenario
var equipped_text: String:
	get:
		var parts: Array[String] = []
		for id in run_cards.equipped_ids():
			parts.append(String(id) if id != &"" else "-")
		return ",".join(parts)


## Test hook (scenarios/tests): puts the current health at a known value.
## Test hook (playtest.ps1 -Earth, tests): the Earth spikes arena around the player.
func debug_earth_arena() -> Node2D:
	return EarthPlaytest.spawn(self)


## Test hook (playtest.ps1 -Card, scenarios): equips the card and builds the generic arena around the player.
func debug_card_arena(id: StringName) -> Node2D:
	return CardPlaytest.setup(self, id)


## Test hook (playtest.ps1 -Fire, tests): the Fire meteor arena around the player.
func debug_fire_arena() -> Node2D:
	return FirePlaytest.spawn(self)


func debug_set_hp(value: int) -> void:
	health.current_health = clampi(value, 1, health.max_health)
	health.health_changed.emit(health.current_health)


## Test hook (scenarios/tests): puts the mana at a known value.
func debug_set_mana_capacity(units: float, regen := -1.0) -> void:
	mana.set_capacity(units)
	if regen >= 0.0:
		mana.set_base_regen(regen)  # scenarios freeze the regeneration (0.0) to read exact balances


func debug_set_mana(value: float) -> void:
	if value > mana.maximum:
		mana.set_capacity(minf(ceilf(value), mana.hard_cap))  # a scenario that asks for plenty gets the room for it
	mana.current = clampf(value, 0.0, mana.maximum)


## Test hook (scenarios): a common-kill reward, exactly what on_enemy_killed pays (no enemy needed).
func debug_kill_reward() -> void:
	mana.add(AbilityTuning.MANA_PER_COMMON_KILL, &"kill")


## Test hook (scenarios): moves the maximum mana like a permanent upgrade would (the new sphere materialises).
func debug_set_max_mana(value: float) -> void:
	var stats := PlayerStats.base()
	stats.max_mana = value
	run.apply_profile_stats(stats)


## Called by Health when a projectile of this player empties an enemy. Common enemies pay mana; the boss does not.
func on_enemy_killed(enemy: Node) -> void:
	if not is_instance_valid(enemy) or not (enemy is VoidBoss or enemy.is_in_group("enemies")):
		return
	mana.add(AbilityTuning.MANA_PER_BOSS_KILL if enemy is VoidBoss else AbilityTuning.MANA_PER_COMMON_KILL, &"kill")
	if not (enemy is VoidBoss):
		run.ultimate.add_kill()  # Sprint 10: a Ultimate carrega por abates (o chefe nao conta)
	RunTelemetry.enemy_defeated(enemy)


## Origin of the 2nd..nth projectile of a volley: the muzzle follows the moving character, the direction stays.
func _follow_up_origin(direction: Vector2) -> Variant:
	var shot := card_aim.solve_shot(direction)
	return shot.origin if shot.ok else null

## Seconds between shots: the SAME in every direction (D-31). Reference = the length of the attack_down animation
## (0.5 s) / shoot_speed, i.e. the cadence of the left/up/down shots the game always had; attack_right (0.6 s) used to
## make the right side slower and no longer counts. `direction` is kept for per-direction rules in the future.
func fire_cooldown_for(card_data: CardDataProjectile, _direction: Vector2) -> float:
	if card_data.fire_cooldown >= 0.0:
		return card_data.fire_cooldown
	var length := animation_player.get_animation(CADENCE_REFERENCE_ANIMATION).length
	return length / maxf(float(card_data.shoot_speed), 0.01)

static func _quadrant(direction: Vector2) -> String:
	var angle := atan2(direction.y, direction.x)
	if absf(angle) < 0.25 * PI:
		return "right"
	if absf(angle) > 0.75 * PI:
		return "left"
	return "down" if angle > 0.0 else "up"

## Legacy entry point of the attack_* animation call tracks. Those animations are no longer played (the shot leaves on
## input, see try_fire); kept so a stale track can never call a missing method.
func attack() -> void:
	pass

func dash():
	# Só executa o dash se o cooldown já passou
	if dash_cooldown_timer <= 0:
		is_being_hit = false  # the dodge cancels the hit stun: it is the way out of a melee exchange
		hit_stun_left = 0.0
		is_dashing = true
		dash_timer = dash_duration
		dash_cooldown_timer = dash_cooldown  # Reseta o cooldown após um dash

func _on_animation_player_animation_finished(anim_name: StringName) -> void:
	if anim_name.begins_with("hit"):
		is_being_hit = false
	if anim_name.begins_with("transform"):
		ultimate_fx.attach()
	if anim_name.begins_with("death"):
		var death_screen = DEATH_SCREEN.instantiate()
		get_tree().root.add_child(death_screen)

func _on_hit():
	if is_dying: return
	is_being_hit = true
	hit_stun_left = HIT_STUN
	hit_grace_left = HIT_GRACE
	var source := hurt_box.last_source as Node2D
	if is_instance_valid(source):
		var away := (global_position - source.global_position)
		knock_velocity = (away.normalized() if away.length() > 0.01 else Vector2.DOWN) * KNOCKBACK_SPEED
	animation_player_take_hit.play("hit_" + last_anim_direction)
	
func _on_health_empty():
	is_dying = true
	Globals.end_run("death")  # the run is over: the next one starts in the lobby
	if ritual:
		ritual.close()
	animation_player.play("death")
		
func recover_life(value: int) -> void:
	health.increase_health(value)

func can_take_damage():
	return is_dying == false && health.current_health > 0 && is_dashing == false && hit_grace_left <= 0.0


## Readable feedback of the post-hit protection: the mage blinks until it ends (steady when motion is reduced).
func _blink_while_protected() -> void:
	var body := get_node_or_null("LittleMage") as CanvasItem
	if body == null:
		return
	var blinking := hit_grace_left > 0.0 and not is_dying and UiTokens.motion_on()
	body.modulate.a = (0.45 if int(hit_grace_left * 12.0) % 2 == 0 else 1.0) if blinking else 1.0
	
## A card found while exploring (M3.3): to the reserve; with a full inventory the player must replace one or refuse.
func acquire_card(id: StringName) -> void:
	if id == &"" or not AbilityTuning.is_card(id):
		return  # not a card of the deck (PickupResolver classifies the unmapped pickups before they get here)
	if run_cards.acquire(id) == RunCardState.Result.FULL:
		pending_card = id
		ritual.open_replace()


## RC11: a golden key just collected stays acquired in the permanent profile, saved right away (the safe store writes a
## temp file, verifies it and keeps a backup). If the disk write fails the key still counts in this run and stays in the
## in-memory profile, which the next successful save persists.
func _record_permanent_key(spot: String) -> void:
	var profile := Globals.current_profile()
	if profile.acquire_key(spot) != PlayerProfile.Result.DONE:
		return
	if Globals.save_profile() != OK:
		push_warning("Chave '%s' adquirida, mas o perfil não pôde ser gravado agora" % spot)


## M4.1: every pickup interaction ends in a named outcome (PickupResolver); nothing is lost silently and nothing
## is consumed unless it was granted. Returns the outcome.
func collect_pickup(pickable: PickableItem) -> PickupResolver.Outcome:
	var item := pickable.inventory_item
	var profile := Globals.current_profile()
	var outcome := PickupResolver.classify(item, pickable.spot_id(), run, profile)
	match outcome:
		PickupResolver.Outcome.GRANTED:
			if item.item_type == Enums.ITEM_TYPE.Card:
				CardReward.unlock(PickupResolver.ability_id(item), pickable.spot_id())
			inventory.add_item(item)
			if item.item_type == Enums.ITEM_TYPE.Key_Gold:
				RunTelemetry.count(&"keys")
				_record_permanent_key(pickable.spot_id())
			pickable.consume()
		PickupResolver.Outcome.RESERVED:
			CardReward.find_single_use(PickupResolver.reserved_card(item), pickable.spot_id())
			Globals.save_profile()
			pickable.consume()
		PickupResolver.Outcome.ALREADY_UNLOCKED:
			if item.item_type == Enums.ITEM_TYPE.Key_Gold:
				Globals.ensure_key_in_run(pickable.spot_id())  # profile has it: the run must too (never twice)
			pickable.consume()
		PickupResolver.Outcome.UPGRADE_FOUND when UpgradeCatalog.applies_on_collect(item.single_use_id):
			# RC11: capacity upgrade collected = applied now (never held in the reserve, never needs a slot)
			var done := UpgradeActivation.collect(item.single_use_id, pickable.spot_id(), run, profile, Globals.save_profile)
			if done == UpgradeActivation.Result.DONE:
				pickable.consume()
			else:
				pickable.keep_in_world("Não foi possível salvar o progresso")
		PickupResolver.Outcome.UPGRADE_FOUND:
			CardReward.find_single_use(item.single_use_id, pickable.spot_id())
			if Globals.save_profile() == OK:
				run_cards.acquire(item.single_use_id)
				pickable.consume()
			else:
				profile.found.erase(String(item.single_use_id))  # not persisted: it stays in the world
				pickable.keep_in_world("Não foi possível salvar o progresso")
		PickupResolver.Outcome.MANA_ORB:
			var taken := mana.add(AbilityTuning.MANA_ORB_AMOUNT, &"orb")
			RunTelemetry.count(&"orbs")
			RunTelemetry.count(&"orb_mana", taken)
			pickable.consume()  # once per run: the spot is run-scoped (a scene reload does not bring it back)
		PickupResolver.Outcome.DECK_FULL:
			pending_pickup = pickable
			pending_card = PickupResolver.ability_id(item)
			pickable.keep_in_world(PickupResolver.message(outcome, item))
			ritual.open_replace()
		_:
			pickable.keep_in_world(PickupResolver.message(outcome, item))
			if outcome == PickupResolver.Outcome.CONFIG_ERROR:
				push_warning("Pickup %s: %s" % [pickable.name, PickupResolver.message(outcome, item)])
	pickup_reported.emit(outcome, item)
	return outcome


## The replace/refuse menu answered for the full-deck pickup: accepted = the card was swapped in (the pickup is
## consumed); refused = it stays in the world, untouched.
func finish_pending_pickup(accepted: bool) -> void:
	var pickable := pending_pickup
	pending_pickup = null
	if pickable == null or not is_instance_valid(pickable):
		return
	if accepted:
		CardReward.unlock(PickupResolver.ability_id(pickable.inventory_item), pickable.spot_id())
		inventory.add_item(pickable.inventory_item, false)
		pickable.consume()
	else:
		pickable.keep_in_world("")


## Full deck, third answer (M4.3): the card goes straight to the permanent collection and the deck stays as it is.
## Refused (false, nothing changes) when the card is already in the collection or there is nothing pending.
func send_pending_to_collection() -> bool:
	var pickable := pending_pickup
	var spot := pickable.spot_id() if is_instance_valid(pickable) else ""
	if not CardReward.send_to_collection(pending_card, spot):
		return false
	pending_card = &""
	pending_pickup = null
	if is_instance_valid(pickable):
		pickable.consume()  # the reward was taken: the world spot is spent, the deck was not touched
	return true


## The hold was completed: ONE transaction (UpgradeActivation), then the feedback. Nothing here changes a number.
func _on_upgrade_hold_completed(slot: int, card: StringName) -> void:
	if loadout.ability_at(slot) != card:
		return  # the card left the slot during the hold
	var result := UpgradeActivation.activate(card, run, Globals.current_profile(), Globals.save_profile)
	upgrade_resolved.emit(card, result)
	if result != UpgradeActivation.Result.DONE:
		_deny(card)  # the card stays where it was (save failed / already used): the HUD blinks
		return
	upgrades_activated += 1
	RunTelemetry.count(&"upgrades")
	_apply_run_speed()
	var def := AbilityTuning.get_def(card)
	UpgradeFx.play(_fx_parent(), global_position + Vector2(0, -16), UpgradeCatalog.tint(card), def.effect_text())


## The walk speed is the scene's BASE speed times the run's permanent multiplier (never accumulated; the dash keeps
## its own speed, duration and cooldown).
func _apply_run_speed() -> void:
	walk_speed = _base_walk_speed * run.speed_multiplier
	if not is_dashing:
		speed = walk_speed


func _on_inventory_item_added(item: InventoryItem):
	if item.item_type == Enums.ITEM_TYPE.Card:
		acquire_card(AbilityTuning.LEGACY_CARD_TO_ABILITY.get(item.resouce.resource_path, &""))

## Q: a Ultimate (ver PlayerUltimate)
func trigger_ultimate() -> bool:
	return ultimate_fx.trigger()


func transform(_transformation_card = CardConfig) -> void:
	ultimate_fx.begin()
