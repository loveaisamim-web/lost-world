extends Control
## Virtual joystick (bottom-left). Touch drag or mouse drag.
## output_vector is normalized -1..1 in screen space (y down = down).

var output_vector := Vector2.ZERO

var _radius := 70.0
var _knob_pos := Vector2.ZERO
var _dragging := false
var _touch_id := -1


func _ready() -> void:
	custom_minimum_size = Vector2(200, 200)
	_radius = 70.0 * GameSettings.joystick_scale


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_dragging = true
			_touch_id = event.index
			_update_knob(event.position)
		elif event.index == _touch_id:
			_dragging = false
			_touch_id = -1
			_reset()
	elif event is InputEventScreenDrag:
		if event.index == _touch_id:
			_update_knob(event.position)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_dragging = true
				_update_knob(event.position)
			else:
				_dragging = false
				_reset()
	elif event is InputEventMouseMotion:
		if _dragging:
			_update_knob(event.position)


func _update_knob(pos: Vector2) -> void:
	var center := size / 2.0
	var off := pos - center
	if off.length() > _radius:
		off = off.normalized() * _radius
	_knob_pos = off
	output_vector = off / _radius
	queue_redraw()


func _reset() -> void:
	_knob_pos = Vector2.ZERO
	output_vector = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	var center := size / 2.0
	draw_circle(center, _radius + 12.0, Color(1, 1, 1, 0.12))
	draw_arc(center, _radius + 12.0, 0, TAU, 48, Color(1, 1, 1, 0.4), 2.0)
	draw_circle(center + _knob_pos, 28.0, Color(1, 1, 1, 0.35))
