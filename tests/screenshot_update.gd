extends SceneTree
## Update popup screenshot tool (2026-12-11).
## Run under Xvfb:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --resolution 1280x720 \
##     --path . -s res://tests/screenshot_update.gd
## Captures two renders into ~/workspace/lost-world/:
##   update-popup-available.png   (New Update Available popup)
##   update-popup-downloading.png (download progress at 50%)
## Uses the MOCKED updater (no network) — the popup is driven exactly
## the way the Main Menu drives it (check -> available -> download).

var _frames := 0
var _updater: AppUpdater = null
var _popup: UpdatePopup = null
var _bg: ColorRect = null


func _newer_json() -> String:
	return '{"tag_name": "v1.5-update-9", "body": "LOST WORLD v1.5 update.\\n\\nVERSION_CODE: 7\\nVERSION_NAME: 1.5\\n", "assets": [{"name": "lost-world-release.apk", "size": 123456, "browser_download_url": "https://example.invalid/x.apk"}]}'


func _initialize() -> void:
	# A plain dark background like the main menu, so the popup reads
	# the way a player would see it.
	_bg = ColorRect.new()
	_bg.color = Color(0.07, 0.2, 0.12)
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_bg)
	var title := Label.new()
	title.text = "LOST WORLD"
	title.add_theme_font_size_override("font_size", 64)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_top = 120
	title.offset_left = -400
	title.offset_right = 400
	root.add_child(title)
	_updater = AppUpdater.new()
	root.add_child(_updater)
	_popup = UpdatePopup.new()
	root.add_child(_popup)
	_popup.setup(_updater)
	_updater.mock_mode = true
	_updater.mock_release_json = _newer_json()
	physics_frame.connect(_on_physics_frame)


func _on_physics_frame() -> void:
	_frames += 1
	if _frames == 5:
		# Drive the exact Main Menu flow: check -> available -> popup.
		_updater.check_for_updates()
		if _updater.state == AppUpdater.State.AVAILABLE:
			_popup.show_available(_updater.pending_info)
		else:
			print("ERROR: mock check did not reach AVAILABLE (state=%d)" % _updater.state)
			quit(1)
			return
	if _frames == 30:
		var img := root.get_texture().get_image()
		img.save_png("/home/hatch/workspace/lost-world/update-popup-available.png")
		print("SCREENSHOT_SAVED update-popup-available.png size=%s" % str(img.get_size()))
		# Now render the download progress state at 50%.
		_popup.show_downloading()
		_popup._on_download_progress(61728, 123456)
	if _frames == 60:
		var img2 := root.get_texture().get_image()
		img2.save_png("/home/hatch/workspace/lost-world/update-popup-downloading.png")
		print("SCREENSHOT_SAVED update-popup-downloading.png size=%s" % str(img2.get_size()))
		quit(0)
