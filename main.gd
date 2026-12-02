extends Node3D


func _ready() -> void:
	var br := BattleRoyaleManager.new()
	br.name = "BattleRoyaleManager"
	add_child(br)

	await RenderingServer.frame_post_draw
	if has_node("%FixStutters"):
		%FixStutters.queue_free()
