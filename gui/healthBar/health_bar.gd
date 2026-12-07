class_name HealthBar extends HBoxContainer

@export var health: Health:
	set(value):
		health = value
		health.health_changed.connect(update_hearts)
		set_max_hearts(health.max_health)
		update_hearts(health.current_health)
	get:
		return health

const HEART = preload("res://gui/healthBar/heart.tscn")
var max_health = 0

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	pass

func set_max_hearts(value: int = 3, transformation = false):
	
	var hearts = get_children()
	for h in hearts:
		remove_child(h)
		h.queue_free()  # removed hearts were never freed (orphan nodes)

	max_health = value
	# One heart per 3 HP, rounded UP: a max that is not a multiple of 3 (e.g. 5) still gets its last, partial heart.
	for i in range(0, ceili(max_health / 3.0)):
		var heart = HEART.instantiate()
		if transformation:
			heart.set_texture(preload("res://assets/heart_transformation.png"))
			
		add_child(heart)
		
func update_hearts(current_health: int):

	# a permanent upgrade changed the maximum: one heart more (M4.4); the redraw below fills it in
	if health != null and health.max_health != max_health:
		set_max_hearts(health.max_health)

	var hearts = get_children()

	# Health can be above the max or below zero (overkill damage): the bar only ever shows 0..max_health.
	var remaining = clampi(current_health, 0, max_health)

	# Heart i holds the thirds [3*i, 3*i+3). EVERY heart is redrawn: the old code skipped the heart at index
	# `full_hearts` when current % 3 == 0, leaving a stale frame (e.g. 4 -> 3 HP kept showing one third).
	for i in range(hearts.size()):
		var thirds = clampi(remaining - i * 3, 0, 3)
		if thirds == 3:
			hearts[i].update(true)
		else:
			hearts[i].update(false, thirds)
