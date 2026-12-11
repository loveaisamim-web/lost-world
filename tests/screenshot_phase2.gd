extends SceneTree
## Renders the forest map with the inventory UI open and saves a PNG.
## Run under Xvfb (not headless): xvfb-run -a godot --path . -s res://tests/screenshot_phase2.gd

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
		# Gather a little so the inventory is not empty in the shot.
		p.inventory.add("wood", 7)
		p.inventory.add("stone", 4)
		p.inventory.add("berries", 3)
		p.inventory.add("fiber", 2)
		p.inventory.add("mushrooms", 1)
		p.inventory.equip("")  # bare hands
		var hud = current_scene.get_node("HUD")
		hud.open_inventory()
	if _frames == 90:
		var img := root.get_texture().get_image()
		img.save_png("/tmp/lostworld_phase2_shot.png")
		print("SCREENSHOT_SAVED size=%s" % str(img.get_size()))
		quit(0)
