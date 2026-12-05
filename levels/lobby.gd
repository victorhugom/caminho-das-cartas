class_name Lobby extends Level

@onready var conversation_trigger: ConversationTrigger = $ConversationTrigger
@onready var player: Player = $Player

func _ready() -> void:
	conversation_trigger.can_play = player.deck_cards.size() <= 0
	GlobalAudio.play()
	super._ready()
	_add_chromatic_poc()

func _on_cehck_deck_area_body_entered(_body: Node2D) -> void:
	conversation_trigger.can_play = player.deck_cards.size() <= 0

# M2 proof of concept (dev only): present just in debug builds and only if tools/ is there; version A changes nothing.
func _add_chromatic_poc() -> void:
	var poc := "res://tools/m2_chromatic/chromatic_poc.gd"
	if OS.is_debug_build() and ResourceLoader.exists(poc):
		add_child((load(poc) as GDScript).new())
