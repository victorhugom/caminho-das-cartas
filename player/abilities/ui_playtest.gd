class_name UiPlaytest
extends Node
## DEBUG-ONLY unified playtest of the Sprint 07 UI (HUD, inventory, tarot draw): `.\tools\playtest.ps1 -Fresh -Ui`
## (or --ui-test / OMDC_UI_TEST=1 in a debug build). Hand = Fire, Water, Wind; the reserve holds every other card of the
## catalog; the Fire arena stations give targets. The real systems run (mana, cooldown, ritual with Q); these keys only
## push the HUD through its states without touching any rule:
##   F1 / Shift+F1  take 1 / 3 thirds of a heart      F2  heal a heart       F3  start a cooldown on the whole hand
##   F4  reserve size 0 > 1 > 3 > 7 > 9 (full) > all  F5  show or hide the control legend (it hides after 60 s)
##   F6/F7 switch the arena card, F9-F12 mana (see FirePlaytest)
const RESERVE_STEPS: Array[int] = [0, 1, 3, 7, 9, -1]

var player: Player
var _reserve_step := 5


static func enabled() -> bool:
	if not OS.is_debug_build():
		return false
	return OS.get_environment("OMDC_UI_TEST") == "1" or OS.get_cmdline_user_args().has("--ui-test")


static func setup(target: Player) -> Node2D:
	var probe := UiPlaytest.new()
	probe.name = "UiPlaytest"
	probe.player = target
	target.add_child(probe)
	probe._apply_reserve()
	return FirePlaytest.spawn(target)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo or player == null:
		return
	match (event as InputEventKey).keycode:
		KEY_F1:
			player.health.decrease_health(3 if event.shift_pressed else 1)
		KEY_F2:
			player.health.increase_health(3)
		KEY_F3:
			for id in player.loadout.slots:
				if id != &"":
					player.cooldowns.start(id, 6.0)
		KEY_F4:
			_reserve_step = (_reserve_step + 1) % RESERVE_STEPS.size()
			_apply_reserve()
		KEY_F5:
			Hud.hint_left = 0.0 if Hud.hint_left > 0.0 else Hud.HINT_SECONDS


## The hand stays Fire/Water/Wind; the reserve is the requested amount of cards cycled from the catalog.
func _apply_reserve() -> void:
	var pool: Array[StringName] = []
	for id in CardCatalog.ids():
		if id not in [&"fire", &"water", &"wind"]:
			pool.append(id)
	var want: int = RESERVE_STEPS[_reserve_step]
	var reserve: Array[StringName] = []
	var total: int = pool.size() if want < 0 else want
	for i in total:
		reserve.append(pool[i % pool.size()])
	player.debug_deck([&"fire", &"water", &"wind"], reserve)
	print("[UiPlaytest] reserve: %d cards" % reserve.size())
