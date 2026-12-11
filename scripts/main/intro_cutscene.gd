extends Control
## Phase 4 opening cinematic (opening-sequence.md sections 1-2).
## Game Launch -> Studio Logo -> Cinematic Story -> Main Menu.
## Code-built storm sea: rain, lightning, a small ship rocking on the
## waves, then black-screen story lines. Tap / click / Esc skips to the
## menu. The first watch is recorded in user://intro_seen.cfg.

## Rain streaks. A separate Control layered ABOVE the sea (a parent's
## own _draw is painted under its children, so rain drawn there would
## be hidden by the sea ColorRect).
class RainLayer:
	extends Control
	var drops: Array[Vector2] = []

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 60:
			drops.append(Vector2(rng.randf_range(0, 1280), rng.randf_range(0, 720)))

	func _process(delta: float) -> void:
		for i in drops.size():
			drops[i] += Vector2(-40, 420) * delta
			if drops[i].y > 720.0:
				drops[i] = Vector2(randf_range(0, 1280), -10.0)
		queue_redraw()

	func _draw() -> void:
		for drop in drops:
			draw_line(drop, drop + Vector2(-3, 12), Color(0.6, 0.75, 0.9, 0.7), 1.5)


const SEEN_PATH := "user://intro_seen.cfg"
const TOTAL := 12.0

var _elapsed := 0.0
var _sea: ColorRect = null
var _flash: ColorRect = null
var _ship: Polygon2D = null
var _sail: Polygon2D = null
var _rain_layer: RainLayer = null
var _text: Label = null
var _hint: Label = null
var _flash_left := 0.0
var _next_flash := 1.5
var _done := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_sea = ColorRect.new()
	_sea.color = Color(0.04, 0.10, 0.18)
	_sea.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_sea)
	# Ship silhouette: hull + mast + torn sail.
	_ship = Polygon2D.new()
	_ship.polygon = PackedVector2Array([
		Vector2(-70, 0), Vector2(70, 0), Vector2(55, 18), Vector2(-55, 18)])
	_ship.color = Color(0.02, 0.05, 0.08)
	_ship.scale = Vector2(1.6, 1.6)
	add_child(_ship)
	_sail = Polygon2D.new()
	_sail.polygon = PackedVector2Array([
		Vector2(-8, -70), Vector2(-8, 0), Vector2(28, 0)])
	_sail.color = Color(0.10, 0.14, 0.20)
	_sail.scale = Vector2(1.6, 1.6)
	add_child(_sail)
	# Wave lines under the ship.
	for wy in [430.0, 470.0, 510.0]:
		var wave := Line2D.new()
		wave.points = PackedVector2Array([Vector2(0, wy), Vector2(1280, wy)])
		wave.default_color = Color(0.10, 0.20, 0.32)
		wave.width = 3.0
		add_child(wave)
	_rain_layer = RainLayer.new()
	add_child(_rain_layer)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_text = Label.new()
	_text.add_theme_font_size_override("font_size", 34)
	_text.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85))
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_text)
	_hint = Label.new()
	_hint.text = "Tap to skip"
	_hint.add_theme_font_size_override("font_size", 16)
	_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	_hint.anchor_left = 1.0
	_hint.anchor_right = 1.0
	_hint.offset_left = -140.0
	_hint.offset_top = 676.0
	_hint.offset_right = -16.0
	_hint.offset_bottom = 700.0
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_hint)


func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_finish()
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and (k.keycode == KEY_ESCAPE or k.keycode == KEY_SPACE or k.keycode == KEY_ENTER):
			_finish()


func _process(delta: float) -> void:
	if _done:
		return
	_elapsed += delta
	if _rain_layer != null:
		_rain_layer.visible = _elapsed < 3.0
	# Ship rocks on the waves, then sinks as the storm takes it.
	var t := _elapsed
	var ship_y := 400.0 + sin(t * 1.4) * 14.0
	var ship_x := 640.0 + sin(t * 0.5) * 30.0
	if t > 6.0:
		ship_y += (t - 6.0) * 40.0
	_ship.position = Vector2(ship_x, ship_y)
	_ship.rotation = sin(t * 1.1) * 0.10 + (0.0 if t < 6.0 else (t - 6.0) * 0.12)
	_sail.position = _ship.position
	_sail.rotation = _ship.rotation
	# Lightning: random flashes.
	_next_flash -= delta
	if _next_flash <= 0.0:
		_next_flash = randf_range(1.2, 3.0)
		_flash_left = 0.18
	if _flash_left > 0.0:
		_flash_left -= delta
		_flash.color.a = 0.55 if _flash_left > 0.09 else 0.15
	else:
		_flash.color.a = 0.0
	# Story beats.
	if t < 3.0:
		_set_text("", 0.0)
		_sea.color = Color(0.04, 0.10, 0.18)
	elif t < 6.0:
		_set_text("Somewhere beyond the known world...", 1.0)
		_sea.color = Color(0.0, 0.0, 0.0)
	elif t < 9.0:
		_set_text("A storm. A broken ship.\nA boy lost to the sea.", 1.0)
		_sea.color = Color(0.0, 0.0, 0.0)
	else:
		_set_text("I don't know where I am...\nBut I have to survive.", 1.0)
		_sea.color = Color(0.0, 0.0, 0.0)
	if t >= TOTAL:
		_finish()


func _set_text(text: String, alpha: float) -> void:
	if _text.text != text:
		_text.text = text
	_text.modulate.a = alpha


func _finish() -> void:
	if _done:
		return
	_done = true
	var cfg := ConfigFile.new()
	cfg.set_value("intro", "seen", true)
	cfg.save(SEEN_PATH)
	get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
