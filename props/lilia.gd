extends Node2D
## Lilia (lobby). M4.4: she no longer opens the legacy deck builder. She greets (authored lines), orients the player
## about the permanent collection, the journey deck, new cards and power cards (LiliaGuide) and, if the player
## accepts, opens the deck preparation screen. Declining ("cancel") just ends the talk.

const LILIA_CHOOSE_CARDS_CONVERSATION = preload("res://conversation/conversations/lilia_choose_cards_conversation.tres")
const CHAT_BOX = preload("res://conversation/chatBox.tscn")

var player: Player
var chat_box: ChatBox
var _declined := false


func _on_interactable_interact(body: Node2D) -> void:
	if is_instance_valid(chat_box):
		return
	player = body as Player
	GlobalAudio.cue(&"story.lilia")
	player.process_mode = Node.PROCESS_MODE_DISABLED
	_declined = false
	chat_box = CHAT_BOX.instantiate()
	chat_box.conversation = LiliaGuide.conversation(LILIA_CHOOSE_CARDS_CONVERSATION, Globals.current_profile())
	chat_box.cancel_message.connect(_on_cancel_message)
	chat_box.end_conversation.connect(_on_end_conversation)
	get_tree().root.add_child(chat_box)


func _on_cancel_message(_message: ChatMessage) -> void:
	_declined = true


func _on_end_conversation() -> void:
	player.process_mode = Node.PROCESS_MODE_INHERIT
	if not _declined and player.deck_manager != null:
		player.deck_manager.open()
	chat_box = null
