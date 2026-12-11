extends CanvasLayer
## Phase 2 HUD — opening-sequence section 6 layout:
## top Health + Hunger bars (display-only full values; survival drain is
## Phase 3), side Stamina bar (display-only), bottom Inventory Hotbar,
## left Movement Joystick, right Attack (disabled — combat is Phase 3) +
## Interact/GATHER buttons, Mini Map (static, no fog-of-war yet),
## Current Mission display (MISSION 01: SURVIVE, tied to gathered counts).
## BAG button / I key opens the Inventory panel (pauses the world).

var run_held := false

var _player: Player = null
var _inventory_ui: InventoryUI = null
var _dialogue_ui: DialogueUI = null
var _quest_journal_ui: QuestJournalUI = null
var _badge_label: Label = null
var _hotbar_slots: Array = []
var _tool_label: Label = null
var _mission_wood: Label = null
var _mission_food: Label = null
var _fps_label: Label = null
var _attack_button: Button = null
# Phase 3: live survival bars (fill rect + label each).
var _hp_fill: ColorRect = null
var _hp_label: Label = null
var _hunger_fill: ColorRect = null
var _hunger_label: Label = null
var _thirst_fill: ColorRect = null
var _thirst_label: Label = null
var _stamina_fill: ColorRect = null
var _status_label: Label = null

@onready var joystick: Control = $Joystick
@onready var run_button: Button = $RunButton
@onready var pause_button: Button = $PauseButton
@onready var pause_panel: PanelContainer = $PausePanel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	pause_panel.visible = false
	run_button.button_down.connect(func() -> void: run_held = true)
	run_button.button_up.connect(func() -> void: run_held = false)
	pause_button.pressed.connect(_on_pause_pressed)
	$PausePanel/VBox/ResumeButton.pressed.connect(_on_resume_pressed)
	$PausePanel/VBox/MenuButton.pressed.connect(_on_menu_pressed)
	_player = get_tree().get_first_node_in_group("player")
	_build_bars()
	_build_mission_panel()
	_build_stamina_bar()
	_build_minimap()
	_build_action_buttons()
	_build_hotbar()
	_build_fps_label()
	_inventory_ui = InventoryUI.new()
	add_child(_inventory_ui)
	_dialogue_ui = DialogueUI.new()
	add_child(_dialogue_ui)
	_quest_journal_ui = QuestJournalUI.new()
	add_child(_quest_journal_ui)
	if _player != null and _player.inventory != null:
		_inventory_ui.setup(_player.inventory, _player.crafting, _player)
		_dialogue_ui.setup(_player)
		_quest_journal_ui.setup(_player)
		_player.inventory.changed.connect(_refresh_hotbar)
		_player.inventory.changed.connect(_refresh_badge)
	_refresh_hotbar()
	_refresh_badge()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_I:
				toggle_inventory()
			elif k.keycode == KEY_Q:
				toggle_quest_journal()
			elif k.keycode == KEY_ESCAPE:
				if _dialogue_ui != null and _dialogue_ui.is_open():
					_dialogue_ui.close()
				elif _quest_journal_ui != null and _quest_journal_ui.is_open():
					_quest_journal_ui.close()
				elif _inventory_ui != null and _inventory_ui.is_open():
					close_inventory()


func _process(_delta: float) -> void:
	var p = get_tree().get_first_node_in_group("player")
	if p:
		p.joy_vector = joystick.output_vector
		p.run_held = run_held
		_update_mission(p)
		_update_bars(p)
	if _fps_label != null:
		_fps_label.visible = GameSettings.show_fps
		if GameSettings.show_fps:
			_fps_label.text = "FPS: %d" % Engine.get_frames_per_second()


## Phase 3: bars follow the live Survival values.
func _update_bars(p: Player) -> void:
	if p == null or p.survival == null:
		return
	var s := p.survival
	_set_bar(_hp_fill, _hp_label, 220.0, float(s.hp) / float(s.max_hp), "Health %d/%d" % [s.hp, s.max_hp])
	_set_bar(_hunger_fill, _hunger_label, 220.0, float(s.hunger) / float(s.max_hunger), "Hunger %d/%d" % [s.hunger, s.max_hunger])
	_set_bar(_thirst_fill, _thirst_label, 220.0, float(s.thirst) / float(s.max_thirst), "Thirst %d/%d" % [s.thirst, s.max_thirst])
	if _stamina_fill != null:
		var h := 180.0 * (s.stamina / float(s.max_stamina))
		_stamina_fill.size = Vector2(20, h)
		_stamina_fill.position = Vector2(1244, 248 + (180.0 - h))
	if _status_label != null:
		var gold: int = s.gold
		_status_label.text = "Lv %d   XP %d/%d   Gold %d   |   Temp: %s" % [s.level, s.xp, s.xp_to_next, gold, s.temperature_state()]


func _set_bar(fill: ColorRect, label: Label, full_w: float, frac: float, text: String) -> void:
	if fill == null or label == null:
		return
	fill.size = Vector2(full_w * clampf(frac, 0.0, 1.0), fill.size.y)
	label.text = text


# ---- Top bars: Health + Hunger + Thirst (live in Phase 3) ----

## Returns [fill ColorRect, label] so _update_bars can resize them.
func _bar(x: float, y: float, w: float, h: float, label: String, fill: Color) -> Array:
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.55)
	bg.position = Vector2(x, y)
	bg.size = Vector2(w, h)
	add_child(bg)
	var f := ColorRect.new()
	f.name = "Fill"
	f.color = fill
	f.position = Vector2(x, y)
	f.size = Vector2(w, h)
	add_child(f)
	var t := Label.new()
	t.text = label
	t.add_theme_font_size_override("font_size", 14)
	t.add_theme_color_override("font_color", Color(1, 1, 1))
	t.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	t.add_theme_constant_override("outline_size", 4)
	t.position = Vector2(x, y)
	t.size = Vector2(w, h)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(t)
	return [f, t]


func _build_bars() -> void:
	var hp := _bar(16, 12, 220, 20, "Health 100/100", Color(0.75, 0.22, 0.17))
	_hp_fill = hp[0]
	_hp_label = hp[1]
	var hu := _bar(16, 38, 220, 16, "Hunger 100/100", Color(0.91, 0.66, 0.18))
	_hunger_fill = hu[0]
	_hunger_label = hu[1]
	var th := _bar(16, 58, 220, 16, "Thirst 100/100", Color(0.22, 0.55, 0.85))
	_thirst_fill = th[0]
	_thirst_label = th[1]
	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 14)
	_status_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_status_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_status_label.add_theme_constant_override("outline_size", 4)
	_status_label.position = Vector2(16, 196)
	_status_label.size = Vector2(320, 20)
	add_child(_status_label)


# ---- Mission display ----

func _build_mission_panel() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 82)
	panel.custom_minimum_size = Vector2(300, 108)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.10, 0.08, 0.75)
	style.border_color = Color(0.16, 0.50, 0.44)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	panel.add_child(vbox)
	var title := Label.new()
	title.text = "MISSION 01: SURVIVE"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.50, 0.85, 0.41))
	vbox.add_child(title)
	_mission_wood = Label.new()
	_mission_wood.add_theme_font_size_override("font_size", 16)
	vbox.add_child(_mission_wood)
	_mission_food = Label.new()
	_mission_food.add_theme_font_size_override("font_size", 16)
	vbox.add_child(_mission_food)
	var shelter := Label.new()
	shelter.text = "Find Shelter — later phase"
	shelter.add_theme_font_size_override("font_size", 16)
	shelter.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	vbox.add_child(shelter)


func _update_mission(p: Player) -> void:
	if _mission_wood == null:
		return
	var wood: int = p.gathered_count("wood")
	var food: int = p.gathered_count("berries") + p.gathered_count("mushrooms")
	_mission_wood.text = ("[x] Collect Wood: %d/5" % wood) if wood >= 5 else ("[ ] Collect Wood: %d/5" % wood)
	_mission_food.text = ("[x] Find Food: %d/3" % food) if food >= 3 else ("[ ] Find Food: %d/3" % food)


# ---- Side Stamina bar (display-only, full in Phase 2) ----

func _build_stamina_bar() -> void:
	var label := Label.new()
	label.text = "STAMINA"
	label.add_theme_font_size_override("font_size", 12)
	label.position = Vector2(1226, 228)
	label.size = Vector2(48, 16)
	add_child(label)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.55)
	bg.position = Vector2(1244, 248)
	bg.size = Vector2(20, 180)
	add_child(bg)
	var fill := ColorRect.new()
	fill.name = "StaminaFill"
	fill.color = Color(0.16, 0.65, 0.35)
	fill.position = Vector2(1244, 248)
	fill.size = Vector2(20, 180)
	add_child(fill)
	_stamina_fill = fill


# ---- Mini Map (static, top-right under the buttons) ----

func _build_minimap() -> void:
	var mm := Minimap.new()
	mm.position = Vector2(1094, 82)
	add_child(mm)


# ---- Right-side buttons: BAG, GATHER, ATTACK ----

func _build_action_buttons() -> void:
	var quest := Button.new()
	quest.name = "QuestButton"
	quest.text = "QUEST"
	quest.anchor_left = 1.0
	quest.anchor_right = 1.0
	quest.offset_left = -276.0
	quest.offset_top = 16.0
	quest.offset_right = -196.0
	quest.offset_bottom = 66.0
	quest.pressed.connect(open_quest_journal)
	add_child(quest)

	var bag := Button.new()
	bag.name = "InventoryButton"
	bag.text = "BAG"
	bag.anchor_left = 1.0
	bag.anchor_right = 1.0
	bag.offset_left = -186.0
	bag.offset_top = 16.0
	bag.offset_right = -106.0
	bag.offset_bottom = 66.0
	bag.pressed.connect(open_inventory)
	add_child(bag)
	_badge_label = Label.new()
	_badge_label.add_theme_font_size_override("font_size", 16)
	_badge_label.add_theme_color_override("font_color", Color(1, 0.9, 0.3))
	_badge_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_badge_label.add_theme_constant_override("outline_size", 4)
	_badge_label.position = Vector2(52, -8)
	_badge_label.size = Vector2(30, 22)
	bag.add_child(_badge_label)

	var gather := Button.new()
	gather.name = "InteractButton"
	gather.text = "GATHER"
	gather.anchor_left = 1.0
	gather.anchor_top = 1.0
	gather.anchor_right = 1.0
	gather.anchor_bottom = 1.0
	gather.offset_left = -350.0
	gather.offset_top = -160.0
	gather.offset_right = -215.0
	gather.offset_bottom = -70.0
	gather.pressed.connect(_on_gather_pressed)
	add_child(gather)

	_attack_button = Button.new()
	_attack_button.name = "AttackButton"
	_attack_button.text = "ATTACK"
	_attack_button.anchor_left = 1.0
	_attack_button.anchor_top = 1.0
	_attack_button.anchor_right = 1.0
	_attack_button.anchor_bottom = 1.0
	_attack_button.offset_left = -200.0
	_attack_button.offset_top = -255.0
	_attack_button.offset_right = -60.0
	_attack_button.offset_bottom = -170.0
	_attack_button.pressed.connect(_on_attack_pressed)
	add_child(_attack_button)

	var dodge := Button.new()
	dodge.name = "DodgeButton"
	dodge.text = "DODGE"
	dodge.anchor_left = 1.0
	dodge.anchor_top = 1.0
	dodge.anchor_right = 1.0
	dodge.anchor_bottom = 1.0
	dodge.offset_left = -350.0
	dodge.offset_top = -255.0
	dodge.offset_right = -215.0
	dodge.offset_bottom = -170.0
	dodge.pressed.connect(_on_dodge_pressed)
	add_child(dodge)


func _on_attack_pressed() -> void:
	var p = get_tree().get_first_node_in_group("player")
	if p:
		p.try_attack()


func _on_dodge_pressed() -> void:
	var p = get_tree().get_first_node_in_group("player")
	if p:
		p.try_dodge()


func _on_gather_pressed() -> void:
	var p = get_tree().get_first_node_in_group("player")
	if p:
		p.try_interact()


# ---- Bottom Inventory Hotbar ----

func _build_hotbar() -> void:
	_tool_label = Label.new()
	_tool_label.add_theme_font_size_override("font_size", 16)
	_tool_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_tool_label.add_theme_constant_override("outline_size", 4)
	_tool_label.anchor_left = 0.5
	_tool_label.anchor_right = 0.5
	_tool_label.offset_left = -180.0
	_tool_label.offset_top = 556.0
	_tool_label.offset_right = 180.0
	_tool_label.offset_bottom = 580.0
	_tool_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_tool_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.anchor_left = 0.5
	row.anchor_top = 1.0
	row.anchor_right = 0.5
	row.anchor_bottom = 1.0
	row.offset_left = -183.0
	row.offset_top = -130.0
	row.offset_right = 183.0
	row.offset_bottom = -66.0
	add_child(row)
	for i in 6:
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(56, 56)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.25, 0.20, 0.15, 0.9)
		style.border_color = Color(0.45, 0.38, 0.30)
		style.set_border_width_all(2)
		style.set_corner_radius_all(6)
		slot.add_theme_stylebox_override("panel", style)
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		slot.add_child(icon)
		var count_label := Label.new()
		count_label.name = "Count"
		count_label.add_theme_font_size_override("font_size", 14)
		count_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		count_label.add_theme_constant_override("outline_size", 4)
		count_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		count_label.position = Vector2(-24, -20)
		count_label.size = Vector2(22, 18)
		count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		slot.add_child(count_label)
		slot.gui_input.connect(_on_hotbar_slot_input.bind(slot))
		row.add_child(slot)
		_hotbar_slots.append(slot)


func _on_hotbar_slot_input(event: InputEvent, slot: PanelContainer) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var item_id: String = slot.get_meta("item_id", "")
			if item_id == "" or _player == null or _player.inventory == null:
				return
			var def: ItemData = _player.inventory.get_def(item_id)
			if def == null:
				return
			# Food: tap to eat. Tools: tap to equip.
			if def.hunger_restore > 0 or def.thirst_restore > 0 or def.heal > 0:
				_player.eat_item(item_id)
			elif def.kind == "tool":
				_player.inventory.equip(item_id)


func _refresh_hotbar() -> void:
	if _player == null or _player.inventory == null:
		return
	var inv := _player.inventory
	if _tool_label != null:
		_tool_label.text = "Tool: " + inv.equipped_name()
	# Slot 0 = equipped tool; slots 1-5 = first owned items (sorted).
	var owned: Array[String] = []
	for item_id in inv.items.keys():
		owned.append(item_id)
	owned.sort()
	var shown: Array[String] = []
	if inv.equipped_tool_id != "":
		shown.append(inv.equipped_tool_id)
	for item_id in owned:
		if shown.size() >= 6:
			break
		if not shown.has(item_id):
			shown.append(item_id)
	for i in 6:
		var slot: PanelContainer = _hotbar_slots[i]
		var icon: TextureRect = slot.get_node("Icon")
		var count_label: Label = slot.get_node("Count")
		if i < shown.size():
			var item_id: String = shown[i]
			var def: ItemData = inv.get_def(item_id)
			icon.texture = def.icon if def != null else null
			count_label.text = str(inv.count(item_id))
			slot.set_meta("item_id", item_id)
			slot.tooltip_text = (def.display_name if def != null else item_id) + (" (equipped)" if inv.equipped_tool_id == item_id else "")
		else:
			icon.texture = null
			count_label.text = ""
			slot.set_meta("item_id", "")
			slot.tooltip_text = ""


func _refresh_badge() -> void:
	if _badge_label == null or _player == null or _player.inventory == null:
		return
	var total: int = _player.inventory.total_count()
	_badge_label.text = str(total) if total > 0 else ""


func _build_fps_label() -> void:
	_fps_label = Label.new()
	_fps_label.visible = false
	_fps_label.add_theme_font_size_override("font_size", 16)
	_fps_label.position = Vector2(600, 12)
	_fps_label.size = Vector2(100, 24)
	add_child(_fps_label)


# ---- Dialogue / Quest Journal ----

func open_dialogue(npc: NPC) -> void:
	if _dialogue_ui != null:
		_dialogue_ui.open(npc)


func open_quest_journal() -> void:
	if _quest_journal_ui != null:
		_quest_journal_ui.open()


func toggle_quest_journal() -> void:
	if _quest_journal_ui == null:
		return
	if _quest_journal_ui.is_open():
		_quest_journal_ui.close()
	else:
		open_quest_journal()


# ---- Inventory open / close ----

func open_inventory() -> void:
	if _inventory_ui != null:
		_inventory_ui.open()


func close_inventory() -> void:
	if _inventory_ui != null:
		_inventory_ui.close()


func toggle_inventory() -> void:
	if _inventory_ui == null:
		return
	if _inventory_ui.is_open():
		close_inventory()
	else:
		open_inventory()


# ---- Pause / menu (Phase 1 behaviour) ----

func _on_pause_pressed() -> void:
	if _inventory_ui != null and _inventory_ui.is_open():
		close_inventory()
	get_tree().paused = true
	pause_panel.visible = true


func _on_resume_pressed() -> void:
	get_tree().paused = false
	pause_panel.visible = false


func _on_menu_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
