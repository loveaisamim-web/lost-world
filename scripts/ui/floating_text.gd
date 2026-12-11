extends Label
class_name FloatingText
## Small "+1 Wood" text that floats up and fades in world space.
## Created in code (no scene); add as a child of the map.

var _tween: Tween = null


func _ready() -> void:
	add_theme_font_size_override("font_size", 20)
	add_theme_color_override("font_color", Color(1, 1, 1))
	add_theme_color_override("font_outline_color", Color(0, 0, 0))
	add_theme_constant_override("outline_size", 4)
	z_index = 100
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "position:y", position.y - 36.0, 1.0)
	_tween.tween_property(self, "modulate:a", 0.0, 1.0)
	_tween.chain().tween_callback(queue_free)
