class_name Lobby extends Level

@onready var conversation_trigger: ConversationTrigger = $ConversationTrigger
@onready var player: Player = $Player

func _ready() -> void:
	TileNav.dedupe($Grass as TileMapLayer, $Floor as TileMapLayer)  # floor drawn over grass = stacked nav polygons
	_update_lilia_call()
	GlobalAudio.play()
	super._ready()

func _on_cehck_deck_area_body_entered(_body: Node2D) -> void:
	_update_lilia_call()


## Lilia calls the player who has not prepared this journey's deck yet (the legacy condition was "no deck cards";
## the legacy deck is gone, M4.4: the same intent, asked of the deck preparation the door also requires).
func _update_lilia_call() -> void:
	conversation_trigger.can_play = false  # playtest RC12: Lilia no longer interrupts at the portal (the door opens the card screen)
