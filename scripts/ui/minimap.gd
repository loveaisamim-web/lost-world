extends Control
class_name Minimap
## Simple static minimap of the forest (opening-sequence section 6).
## Draws the map shape — grass, river, beach, path — plus tree dots and a
## red player dot. No fog-of-war in Phase 2 (that is a later phase).

const MAP_W := 64
const MAP_H := 48


func _ready() -> void:
	custom_minimum_size = Vector2(170, 128)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var sx := w / MAP_W
	var sy := h / MAP_H
	draw_rect(Rect2(0, 0, w, h), Color(0.18, 0.42, 0.23))
	# Beach (south).
	draw_rect(Rect2(0, 42 * sy, w, 6 * sy), Color(0.85, 0.75, 0.54))
	# River (east, vertical) + bridges.
	draw_rect(Rect2(50 * sx, 0, 2 * sx, h), Color(0.23, 0.49, 0.65))
	draw_rect(Rect2(50 * sx, 12 * sy, 2 * sx, sy), Color(0.55, 0.42, 0.28))
	draw_rect(Rect2(50 * sx, 32 * sy, 2 * sx, sy), Color(0.55, 0.42, 0.28))
	# Dirt path (spawn -> clearing) and clearing.
	draw_rect(Rect2(31 * sx, 24 * sy, 2 * sx, 22 * sy), Color(0.55, 0.42, 0.28))
	draw_rect(Rect2(20 * sx, 23 * sy, 25 * sx, 2 * sy), Color(0.55, 0.42, 0.28))
	draw_rect(Rect2(26 * sx, 19 * sy, 13 * sx, 10 * sy), Color(0.62, 0.48, 0.32))
	# Tree dots.
	var map = get_tree().current_scene
	if map != null and "tree_positions" in map:
		for p in map.tree_positions:
			draw_circle(Vector2(p.x / 32.0 * sx, p.y / 32.0 * sy), 1.5, Color(0.10, 0.30, 0.14))
	# Player dot.
	var player = get_tree().get_first_node_in_group("player")
	if player != null:
		var pp := Vector2(player.global_position.x / 32.0 * sx, player.global_position.y / 32.0 * sy)
		draw_circle(pp, 4.0, Color(0.75, 0.22, 0.17))
		draw_arc(pp, 5.5, 0, TAU, 16, Color(1, 1, 1), 1.5)
	# Known NPCs (talked to): gold dots. Nara's dot appears after MQ04.
	if map != null and "npcs" in map:
		for n in map.npcs:
			if n.known:
				var np := Vector2(n.global_position.x / 32.0 * sx, n.global_position.y / 32.0 * sy)
				draw_circle(np, 3.0, Color(1.0, 0.85, 0.3))
	draw_rect(Rect2(0, 0, w, h), Color(1, 1, 1, 0.5), false, 2.0)
