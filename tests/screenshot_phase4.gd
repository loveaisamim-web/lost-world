extends SceneTree
## Renders the forest map with Elder Nara's dialogue open.
## Run under Xvfb (not headless): xvfb-run -a godot --path . -s res://tests/screenshot_phase4.gd

var _frames := 0


func _initialize() -> void:
	var scene: PackedScene = load("res://scenes/world/forest_map.tscn")
	var map = scene.instantiate()
	root.add_child(map)
	current_scene = map
	physics_frame.connect(_on_physics_frame)


func _on_physics_frame() -> void:
	_frames += 1
	if _frames == 30:
		var p = get_first_node_in_group("player")
		var nara: NPC = null
		for n in current_scene.npcs:
			if n.npc_id == "nara":
				nara = n
		if nara != null:
			p.global_position = nara.global_position + Vector2(-70, 20)
			p.velocity = Vector2.ZERO
			p.try_interact()
	if _frames == 90:
		var img := root.get_texture().get_image()
		img.save_png("/tmp/lostworld_phase4_shot.png")
		print("SCREENSHOT_SAVED size=%s" % str(img.get_size()))
		quit(0)
