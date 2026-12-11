extends PanelContainer
class_name InventoryUI
## Inventory + Crafting panel. Built in code (no .tscn).
## Opened with the BAG button or the I key; pauses the world while open.
## Tabs: "Items" (grid, icons, counts, tap a tool to equip) and
## "Crafting" (recipe list with needs, greyed out when ingredients missing,
## Craft button consumes ingredients and adds the tool).

const SLOT_COUNT := 20
const GRID_COLUMNS := 5

var _inventory: Inventory = null
var _crafting: Crafting = null
var _player: Player = null
var _slots: Array = []  # slot PanelContainers, in inventory order
var _summary_label: Label = null
var _craft_rows: VBoxContainer = null
var _craft_buttons: Dictionary = {}  # recipe_id -> Button
var _craft_need_labels: Dictionary = {}  # recipe_id -> Label


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(760, 520)
	# Anchors stay top-left (0,0): position is then the absolute
	# top-left corner, and open() centers the panel from its real size.
	# (PRESET_CENTER + position = (-380,-260) put the panel off-screen:
	# with 0.5 anchors, position is absolute, not anchor-relative.)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.13, 0.10, 0.07, 0.97)
	style.border_color = Color(0.16, 0.50, 0.44)
	style.set_border_width_all(3)
	style.set_corner_radius_all(10)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	add_child(vbox)

	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Inventory"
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

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(tabs)

	# ---- Items tab ----
	var items_tab := VBoxContainer.new()
	items_tab.name = "Items"
	tabs.add_child(items_tab)
	var grid := GridContainer.new()
	grid.columns = GRID_COLUMNS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	items_tab.add_child(grid)
	for i in SLOT_COUNT:
		var slot := _make_slot()
		grid.add_child(slot)
		_slots.append(slot)
	_summary_label = Label.new()
	_summary_label.add_theme_font_size_override("font_size", 20)
	items_tab.add_child(_summary_label)

	# ---- Crafting tab ----
	var craft_tab := VBoxContainer.new()
	craft_tab.name = "Crafting"
	tabs.add_child(craft_tab)
	_craft_rows = VBoxContainer.new()
	_craft_rows.add_theme_constant_override("separation", 8)
	craft_tab.add_child(_craft_rows)


func setup(inventory: Inventory, crafting: Crafting, player: Player) -> void:
	_inventory = inventory
	_crafting = crafting
	_player = player
	_build_craft_rows()
	if _inventory != null:
		_inventory.changed.connect(_refresh)
	_refresh()


func _make_slot() -> PanelContainer:
	var slot := PanelContainer.new()
	slot.custom_minimum_size = Vector2(72, 72)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.25, 0.20, 0.15)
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
	count_label.add_theme_font_size_override("font_size", 18)
	count_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	count_label.add_theme_constant_override("outline_size", 4)
	count_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	count_label.position = Vector2(-30, -26)
	count_label.size = Vector2(28, 24)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slot.add_child(count_label)
	slot.gui_input.connect(_on_slot_input.bind(slot))
	return slot


func _on_slot_input(event: InputEvent, slot: PanelContainer) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var item_id: String = slot.get_meta("item_id", "")
			if item_id == "" or _inventory == null:
				return
			var def: ItemData = _inventory.get_def(item_id)
			if def == null:
				return
			# Food: tap to eat. Tools: tap to equip / unequip.
			if (def.hunger_restore > 0 or def.thirst_restore > 0 or def.heal > 0) and _player != null:
				_player.eat_item(item_id)
			elif def.kind == "tool":
				if _inventory.equipped_tool_id == item_id:
					_inventory.equip("")
				else:
					_inventory.equip(item_id)


func _build_craft_rows() -> void:
	if _crafting == null:
		return
	for child in _craft_rows.get_children():
		child.queue_free()
	_craft_buttons.clear()
	_craft_need_labels.clear()
	for recipe in _crafting.recipes:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var def: ItemData = _inventory.get_def(recipe.result_id) if _inventory != null else null
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(48, 48)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if def != null and def.icon != null:
			icon.texture = def.icon
		row.add_child(icon)
		var mid := VBoxContainer.new()
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name_label := Label.new()
		name_label.text = recipe.display_name
		name_label.add_theme_font_size_override("font_size", 22)
		mid.add_child(name_label)
		var need_label := Label.new()
		need_label.name = "Needs"
		need_label.add_theme_font_size_override("font_size", 18)
		mid.add_child(need_label)
		_craft_need_labels[recipe.id] = need_label
		row.add_child(mid)
		var craft_btn := Button.new()
		craft_btn.text = "Craft"
		craft_btn.custom_minimum_size = Vector2(110, 48)
		craft_btn.pressed.connect(_on_craft_pressed.bind(recipe.id))
		_craft_buttons[recipe.id] = craft_btn
		row.add_child(craft_btn)
		_craft_rows.add_child(row)


func _on_craft_pressed(recipe_id: String) -> void:
	if _crafting == null:
		return
	_crafting.craft(recipe_id)
	_refresh()


func open() -> void:
	visible = true
	# Center on the viewport from the panel's real (content-driven) size.
	var ms := get_combined_minimum_size()
	size = ms
	position = (get_viewport_rect().size - ms) * 0.5
	get_tree().paused = true
	_refresh()


func close() -> void:
	visible = false
	# Only unpause if the pause menu is not the one holding the pause.
	var hud = get_parent()
	if hud != null and hud.has_node("PausePanel") and hud.get_node("PausePanel").visible:
		return
	get_tree().paused = false


func is_open() -> bool:
	return visible


func _refresh() -> void:
	if _inventory == null:
		return
	# Items grid: one slot per owned item, in a stable order.
	var owned: Array[String] = []
	for item_id in _inventory.items.keys():
		owned.append(item_id)
	owned.sort()
	for i in SLOT_COUNT:
		var slot: PanelContainer = _slots[i]
		var icon: TextureRect = slot.get_node("Icon")
		var count_label: Label = slot.get_node("Count")
		if i < owned.size():
			var item_id: String = owned[i]
			var def: ItemData = _inventory.get_def(item_id)
			icon.texture = def.icon if def != null else null
			count_label.text = str(_inventory.count(item_id))
			slot.set_meta("item_id", item_id)
			slot.tooltip_text = def.display_name if def != null else item_id
			if _inventory.equipped_tool_id == item_id:
				slot.tooltip_text += " (equipped)"
		else:
			icon.texture = null
			count_label.text = ""
			slot.set_meta("item_id", "")
			slot.tooltip_text = ""
	# Summary: resource counts + equipped tool.
	var parts: Array[String] = []
	for res_id in ["wood", "stone", "berries", "mushrooms", "fiber"]:
		var def: ItemData = _inventory.get_def(res_id)
		var label: String = def.display_name if def != null else res_id
		parts.append("%s: %d" % [label, _inventory.count(res_id)])
	parts.append("Tool: " + _inventory.equipped_name())
	_summary_label.text = "  |  ".join(parts)
	# Crafting rows: needs text + greyed-out state.
	if _crafting != null:
		for recipe in _crafting.recipes:
			var need_label: Label = _craft_need_labels.get(recipe.id, null)
			var btn: Button = _craft_buttons.get(recipe.id, null)
			if _crafting.is_locked(recipe):
				if need_label != null:
					need_label.text = "Locked — finish 'Herbal Help' (Nara)"
				if btn != null:
					btn.disabled = true
				continue
			var need_parts: Array[String] = []
			for item_id in recipe.ingredients:
				var need: int = int(recipe.ingredients[item_id])
				var have: int = _inventory.count(item_id)
				var def: ItemData = _inventory.get_def(item_id)
				var label: String = def.display_name if def != null else item_id
				need_parts.append("%s %d/%d" % [label, have, need])
			if need_label != null:
				need_label.text = ", ".join(need_parts)
			if btn != null:
				btn.disabled = not _crafting.can_craft(recipe)
