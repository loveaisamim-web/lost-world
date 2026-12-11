extends CanvasLayer
## Phase 4 shipwreck scene (opening-sequence.md section 4).
## Runs on NEW GAME only: the map loads paused with Ari hidden, then
## black fades, "Ari wakes on the beach...", Ari stands, and the
## MISSION 01: SURVIVE briefing appears before control is handed over.
## Tap / click / Esc skips straight to control.

var _elapsed := 0.0
var _black: ColorRect = null
var _text: Label = null
var _player: Player = null
var _done := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 1)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_black)
	_text = Label.new()
	_text.add_theme_font_size_override("font_size", 30)
	_text.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85))
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_text)
	_player = get_tree().get_first_node_in_group("player")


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
	var t := _elapsed
	if t < 1.0:
		_black.color.a = 1.0 - t
		_text.text = ""
	elif t < 3.0:
		_black.color.a = 0.0
		_text.text = "Ari wakes on the beach..."
		_text.modulate.a = 1.0
	elif t < 4.0:
		_text.text = ""
		if _player != null:
			_player.visible = true
	elif t < 6.5:
		_text.text = "MISSION 01: SURVIVE\nFind Food  •  Collect Wood  •  Find Shelter"
		_text.modulate.a = 1.0
	else:
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	if _player != null:
		_player.visible = true
	get_tree().paused = false
	queue_free()
