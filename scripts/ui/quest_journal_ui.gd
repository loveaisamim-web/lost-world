extends PanelContainer
class_name QuestJournalUI
## Phase 4 quest journal. Built in code (no .tscn). Opens with the
## QUEST button; pauses the world while open. Lists ACTIVE, AVAILABLE
## and COMPLETED quests with their objective checkmarks.

var _player: Player = null
var _list: VBoxContainer = null


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(820, 520)
	add_theme_stylebox_override("panel", _panel_style())
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	add_child(vbox)
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Quest Journal"
	title.add_theme_font_size_override("font_size", 28)
	header.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var close_btn := Button.new()
	close_btn.text = "X  Close"
	close_btn.custom_minimum_size = Vector2(110, 44)
	close_btn.pressed.connect(close)
	header.add_child(close_btn)
	vbox.add_child(header)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 12)
	vbox.add_child(_list)


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.13, 0.10, 0.07, 0.97)
	style.border_color = Color(0.16, 0.50, 0.44)
	style.set_border_width_all(3)
	style.set_corner_radius_all(10)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	return style


func setup(player: Player) -> void:
	_player = player


func is_open() -> bool:
	return visible


func open() -> void:
	visible = true
	var ms := get_combined_minimum_size()
	size = ms
	position = (get_viewport_rect().size - ms) * 0.5
	get_tree().paused = true
	_refresh()


func close() -> void:
	visible = false
	get_tree().paused = false


func _refresh() -> void:
	for child in _list.get_children():
		child.queue_free()
	if _player == null or _player.quests == null:
		return
	var qm := _player.quests
	var shown := 0
	for q in qm.quests:
		var st: String = qm.state.get(q.id, "locked")
		if st == "locked":
			continue
		shown += 1
		var block := VBoxContainer.new()
		block.add_theme_constant_override("separation", 2)
		var head := Label.new()
		var state_text: String = str({"active": "ACTIVE", "available": "AVAILABLE", "completed": "DONE"}.get(st, st))
		head.text = "%s  [%s]" % [q.display_name, state_text]
		head.add_theme_font_size_override("font_size", 22)
		if st == "completed":
			head.add_theme_color_override("font_color", Color(0.50, 0.85, 0.41))
		elif st == "available":
			head.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
		block.add_child(head)
		var desc := Label.new()
		desc.text = q.description
		desc.add_theme_font_size_override("font_size", 16)
		desc.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		block.add_child(desc)
		if st != "available":
			for i in q.objectives.size():
				var line := Label.new()
				line.text = qm.objective_text(q, i)
				line.add_theme_font_size_override("font_size", 18)
				block.add_child(line)
		_list.add_child(block)
	if shown == 0:
		var none := Label.new()
		none.text = "No quests yet. Explore the island and talk to people."
		none.add_theme_font_size_override("font_size", 18)
		_list.add_child(none)
