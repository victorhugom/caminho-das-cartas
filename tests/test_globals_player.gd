extends GdUnitTestSuite


func after_test() -> void:
	Globals.player = null


func test_a_freed_player_reads_as_null_instead_of_a_dangling_reference() -> void:
	var node := Node2D.new()
	Globals.player = node
	assert_object(Globals.player).is_same(node)
	node.free()  # what a scene change does to the previous scene's Player
	assert_object(Globals.player).is_null()
	assert_object(Globals.player as Node2D).is_null()  # the cast that used to raise "Trying to cast a freed object"


func test_a_live_player_is_returned_unchanged_and_can_be_cleared() -> void:
	var node: Node2D = auto_free(Node2D.new())
	Globals.player = node
	assert_object(Globals.player as Node2D).is_same(node)
	Globals.player = null
	assert_object(Globals.player).is_null()
