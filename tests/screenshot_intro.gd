extends SceneTree
## Renders the opening cinematic mid-storm (ship + rain + lightning).
## Run under Xvfb (not headless): xvfb-run -a godot --path . -s res://tests/screenshot_intro.gd

var _frames := 0


func _initialize() -> void:
	var scene: PackedScene = load("res://scenes/main/intro_cutscene.tscn")
	var intro = scene.instantiate()
	root.add_child(intro)
	current_scene = intro
	physics_frame.connect(_on_physics_frame)


func _on_physics_frame() -> void:
	_frames += 1
	if _frames == 100:
		var img := root.get_texture().get_image()
		img.save_png("/tmp/lostworld_intro_shot.png")
		print("SCREENSHOT_SAVED size=%s" % str(img.get_size()))
		quit(0)
