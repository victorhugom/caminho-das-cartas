class_name Level extends Node2D

const PAUSE_SCREEN = preload("res://gui/pauseScreen.tscn")

@export var camera_zoom : float = 2

var pause_screen: PauseScreen
func _ready() -> void:
		Globals.camera_zoom = camera_zoom
		VoidChromatic.attach(self)
		EnvironmentController.attach(self)  # Sprint 08: perfil ambiental da cena (EnvironmentRegistry)
		DungeonDecor.attach(self)  # Sprint 09E: props da identidade nos interiores das dungeons (no-op fora delas)

func _input(event):
	if event is InputEventKey && event.keycode == KEY_M:
		var bus_idx = AudioServer.get_bus_index("Master")
		AudioServer.set_bus_mute(bus_idx, true) # or false
	# Sprint 10: with abilities the pause menu IS the card inventory (TarotRitual, opened by the Player); the old screen
	# stays only for scenes without a player or with abilities off
	var player: Player = Globals.player as Player
	var legacy: bool = player == null or not is_instance_valid(player) or not player.abilities_enabled()
	if legacy and event.is_action_released("ui_pause"):
		if pause_screen == null:
			GlobalAudio.cue(&"ui.pause")  # so no menu legado (sem jogador): o inventario tem o proprio som
			pause_screen = PAUSE_SCREEN.instantiate()
			add_child(pause_screen)
