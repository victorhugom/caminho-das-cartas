class_name DrawState
extends RefCounted
## The state of the tarot draw (M3.3), persisted with the run so closing/reopening the menu or the game never re-rolls.
## `options` are UNIT indexes into RunCardState.owned (reserve cards currently on the table).

var drawn := false  # a draw exists (the free one was used or a paid shuffle happened)
var free_used := false  # the once-per-run free draw
var draw_id := 0  # increments with every new set of options
var shuffles := 0  # paid shuffles so far (stats / tests)
var seed := 0  # persisted RNG seed: the next draw is a pure function of it
var options: Array[int] = []


func to_dict() -> Dictionary:
	return {
		"drawn": drawn,
		"free_used": free_used,
		"draw_id": draw_id,
		"shuffles": shuffles,
		"seed": seed,
		"options": options.duplicate()
	}


static func from_dict(data: Dictionary) -> DrawState:
	var state := DrawState.new()
	state.drawn = bool(data.get("drawn", false))
	state.free_used = bool(data.get("free_used", false))
	state.draw_id = int(data.get("draw_id", 0))
	state.shuffles = int(data.get("shuffles", 0))
	state.seed = int(data.get("seed", 0))
	for unit: Variant in data.get("options", []):
		state.options.append(int(unit))
	return state
