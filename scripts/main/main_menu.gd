extends Control
## Main Menu — opening-sequence section 3 structure.
## NEW GAME starts on the beach map directly in Phase 2 (the cinematic
## intro + shipwreck stand-up scene belong to Phase 4 — NOT built here).
## CONTINUE and LOAD GAME are visibly disabled: no save exists yet, and the
## save system is Phase 6 — never fake-functional buttons.
## SETTINGS (Graphics / Controls / Audio note) and CREDITS work.
## Background: simple animated drifting clouds. The full living menu
## background (sea waves, moving trees, birds, light music) is a later
## phase — recorded as NOT IMPLEMENTED in DEVELOPMENT_STATUS.md.

var _clouds: Array[TextureRect] = []
var _cloud_speeds: Array[float] = []
var _cloud_tex: Texture2D = preload("res://assets/sprites/cloud.png")
# In-app update (2026-12-11): checks GitHub Releases on launch, downloads
# the new APK inside the game, and hands it to Android's installer.
# No browser is ever opened. See scripts/systems/app_updater.gd.
var _updater: AppUpdater = null
var _popup: UpdatePopup = null
var _manual_check: bool = false
var _update_status: Label = null

@onready var vbox: VBoxContainer = $VBox
@onready var settings_panel: PanelContainer = $SettingsPanel
@onready var credits_panel: PanelContainer = $CreditsPanel


func _ready() -> void:
	$VBox/NewGameButton.pressed.connect(_on_new_game_pressed)
	$VBox/SettingsButton.pressed.connect(_on_settings_pressed)
	$VBox/CreditsButton.pressed.connect(_on_credits_pressed)
	_spawn_clouds()
	_build_settings_panel()
	_build_credits_panel()
	_updater = AppUpdater.new()
	add_child(_updater)
	_popup = UpdatePopup.new()
	add_child(_popup)
	_popup.setup(_updater)
	_updater.check_completed.connect(_on_update_check_completed)
	# Auto-check once per launch. Silent when up to date / offline:
	# the popup only appears when a real update is found.
	_updater.check_for_updates()


func _on_update_check_completed(available: bool, info: Dictionary) -> void:
	var was_manual: bool = _manual_check
	_manual_check = false
	if available:
		var code: int = int(info.get("version_code", -1))
		if code >= 0 and code == _updater.dismissed_code:
			if _update_status != null:
				_update_status.text = "Update v%s available (dismissed this session)." % str(info.get("version_name", "?"))
			return
		if _update_status != null:
			_update_status.text = "Update available: v%s." % str(info.get("version_name", "?"))
		_popup.show_available(info)
	elif info.has("error"):
		if _update_status != null:
			_update_status.text = "Update check failed."
		if was_manual:
			_popup.show_check_error(str(info["error"]))
	else:
		if _update_status != null:
			_update_status.text = "You are up to date (v%s)." % AppVersion.VERSION_NAME
		if was_manual:
			_popup.show_up_to_date()


func _spawn_clouds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var clouds_layer: Control = $Clouds
	for i in 6:
		var c := TextureRect.new()
		c.texture = _cloud_tex
		c.position = Vector2(rng.randf_range(0, 1280), rng.randf_range(10, 320))
		c.scale = Vector2(rng.randf_range(0.8, 1.6), rng.randf_range(0.8, 1.6))
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clouds_layer.add_child(c)
		_clouds.append(c)
		_cloud_speeds.append(rng.randf_range(8.0, 26.0))


func _process(delta: float) -> void:
	for i in _clouds.size():
		var c := _clouds[i]
		c.position.x += _cloud_speeds[i] * delta
		if c.position.x > 1300.0:
			c.position.x = -220.0


func _on_new_game_pressed() -> void:
	# Phase 4: New Game opens with the shipwreck stand-up scene.
	GameSettings.play_shipwreck_intro = true
	get_tree().change_scene_to_file("res://scenes/world/forest_map.tscn")


func _on_settings_pressed() -> void:
	vbox.visible = false
	credits_panel.visible = false
	settings_panel.visible = true


func _on_credits_pressed() -> void:
	vbox.visible = false
	settings_panel.visible = false
	credits_panel.visible = true


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.13, 0.10, 0.97)
	style.border_color = Color(0.16, 0.50, 0.44)
	style.set_border_width_all(3)
	style.set_corner_radius_all(10)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	return style


func _section_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(0.50, 0.85, 0.41))
	return l


func _note_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _build_settings_panel() -> void:
	settings_panel.add_theme_stylebox_override("panel", _panel_style())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	settings_panel.add_child(v)
	var title := Label.new()
	title.text = "SETTINGS"
	title.add_theme_font_size_override("font_size", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)

	v.add_child(_section_label("Graphics"))
	var zoom_row := HBoxContainer.new()
	var zoom_label := Label.new()
	zoom_label.text = "Camera Zoom"
	zoom_label.add_theme_font_size_override("font_size", 18)
	zoom_row.add_child(zoom_label)
	var zoom_value := Label.new()
	zoom_value.text = "%.2f" % GameSettings.camera_zoom
	zoom_value.add_theme_font_size_override("font_size", 18)
	zoom_row.add_child(zoom_value)
	v.add_child(zoom_row)
	var zoom := HSlider.new()
	zoom.min_value = GameSettings.CAMERA_ZOOM_MIN
	zoom.max_value = GameSettings.CAMERA_ZOOM_MAX
	zoom.step = 0.05
	zoom.value = GameSettings.camera_zoom
	zoom.custom_minimum_size = Vector2(0, 30)
	zoom.value_changed.connect(func(val: float) -> void:
		GameSettings.camera_zoom = val
		zoom_value.text = "%.2f" % val)
	v.add_child(zoom)
	v.add_child(_note_label("Applies when a new game starts."))
	var fps := CheckButton.new()
	fps.text = "Show FPS counter"
	fps.button_pressed = GameSettings.show_fps
	fps.toggled.connect(func(on: bool) -> void: GameSettings.show_fps = on)
	v.add_child(fps)

	v.add_child(_section_label("Controls"))
	var joy_row := HBoxContainer.new()
	var joy_label := Label.new()
	joy_label.text = "Joystick Size"
	joy_label.add_theme_font_size_override("font_size", 18)
	joy_row.add_child(joy_label)
	var joy_value := Label.new()
	joy_value.text = "%.2f" % GameSettings.joystick_scale
	joy_value.add_theme_font_size_override("font_size", 18)
	joy_row.add_child(joy_value)
	v.add_child(joy_row)
	var joy := HSlider.new()
	joy.min_value = 0.8
	joy.max_value = 1.3
	joy.step = 0.05
	joy.value = GameSettings.joystick_scale
	joy.custom_minimum_size = Vector2(0, 30)
	joy.value_changed.connect(func(val: float) -> void:
		GameSettings.joystick_scale = val
		joy_value.text = "%.2f" % val)
	v.add_child(joy)
	v.add_child(_note_label("Applies when a new game starts."))

	v.add_child(_section_label("Audio"))
	v.add_child(_note_label("No audio yet — sounds and music come in a later phase."))
	var mute := CheckButton.new()
	mute.text = "Mute (no audio yet)"
	mute.disabled = true
	v.add_child(mute)

	v.add_child(_section_label("Updates"))
	v.add_child(_note_label("Version %s (code %d). The game checks GitHub for updates when it starts. Updates download inside the game — no browser." % [AppVersion.VERSION_NAME, AppVersion.VERSION_CODE]))
	_update_status = _note_label("Checking for updates…")
	v.add_child(_update_status)
	var check_btn := Button.new()
	check_btn.text = "Check for Updates"
	check_btn.custom_minimum_size = Vector2(0, 48)
	check_btn.pressed.connect(func() -> void:
		_manual_check = true
		_update_status.text = "Checking…"
		_updater.check_for_updates())
	v.add_child(check_btn)

	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(0, 48)
	back.pressed.connect(func() -> void:
		settings_panel.visible = false
		vbox.visible = true)
	v.add_child(back)


func _build_credits_panel() -> void:
	credits_panel.add_theme_stylebox_override("panel", _panel_style())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	credits_panel.add_child(v)
	var title := Label.new()
	title.text = "CREDITS"
	title.add_theme_font_size_override("font_size", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var body := Label.new()
	body.text = "LOST WORLD\n\nA game by Samim\nHero: Ari, 19 — apprentice cartographer\n\nArt: original placeholder sprites\n(see ASSET_LICENSES.md)\n\nEngine: Godot 4.5 (GDScript)"
	body.add_theme_font_size_override("font_size", 18)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(body)
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(0, 48)
	back.pressed.connect(func() -> void:
		credits_panel.visible = false
		vbox.visible = true)
	v.add_child(back)
