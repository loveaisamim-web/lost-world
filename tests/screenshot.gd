extends SceneTree
## Renders the forest map for ~1.5s and saves a PNG screenshot.
## Run under Xvfb (not headless): xvfb-run -a godot --path . -s res://tests/screenshot.gd

var _frames := 0


func _initialize() -> void:
	var scene: PackedScene = load("res://scenes/world/forest_map.tscn")
	var map = scene.instantiate()
	root.add_child(map)
	current_scene = map
	physics_frame.connect(_on_physics_frame)


func _on_physics_frame() -> void:
	_frames += 1
	if _frames == 90:
		var img := root.get_texture().get_image()
		img.save_png("/tmp/lostworld_shot.png")
		print("SCREENSHOT_SAVED size=%s" % str(img.get_size()))
		quit(0)
