extends PanelContainer
class_name DialogueUI
## Phase 4 dialogue panel. Built in code (no .tscn). Opens when the
## player talks to an NPC (Interact nearby); pauses the world while open.
## Choices are rebuilt from live quest/inventory state every time the
## panel refreshes: quest offers, deliveries, Bram's trade, feeding Pip.

var _player: Player = null
var _npc: NPC = null
var _name_label: Label = null
var _text_label: Label = null
var _gold_label: Label = null
var _choices_box: VBoxContainer = null
var _trade_mode := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	custom_minimum_size = Vector2(820, 420)
	add_theme_stylebox_override("panel", _panel_style())
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	add_child(vbox)
	var header := HBoxContainer.new()
	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 26)
	_name_label.add_theme_color_override("font_color", Color(0.50, 0.85, 0.41))
	header.add_child(_name_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_gold_label = Label.new()
	_gold_label.add_theme_font_size_override("font_size", 18)
	_gold_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	header.add_child(_gold_label)
	vbox.add_child(header)
	_text_label = Label.new()
	_text_label.add_theme_font_size_override("font_size", 20)
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_text_label)
	_choices_box = VBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 8)
	vbox.add_child(_choices_box)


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


func open(npc: NPC) -> void:
	_npc = npc
	_trade_mode = false
	visible = true
	_center()
	get_tree().paused = true
	# Talking counts for "talk to" quest objectives.
	if _player != null and _player.quests != null:
		_player.quests.register_talk(npc.npc_id)
	npc.known = true
	_refresh()


func close() -> void:
	visible = false
	_npc = null
	get_tree().paused = false


func _center() -> void:
	var ms := get_combined_minimum_size()
	size = ms
	position = (get_viewport_rect().size - ms) * 0.5


func _refresh() -> void:
	if _npc == null or _player == null:
		return
	_name_label.text = _npc.display_name
	_gold_label.text = "Gold: %d" % _player.survival.gold if _player.survival != null else ""
	for child in _choices_box.get_children():
		child.queue_free()
	if _trade_mode:
		_show_trade()
	else:
		match _npc.npc_id:
			"nara":
				_show_nara()
			"bram":
				_show_bram()
			"pip":
				_show_pip()
			_:
				_text_label.text = "..."
				_add_choice("Goodbye", close)


func _add_choice(text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 46)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(action)
	_choices_box.add_child(b)


func _add_disabled(text: String) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 46)
	b.add_theme_font_size_override("font_size", 18)
	b.disabled = true
	_choices_box.add_child(b)


# ---- Elder Nara ----

func _show_nara() -> void:
	var q := _player.quests
	_text_label.text = "So... another soul the sea has spat out. I am Nara, last of Solara. This island remembers what the world forgot."
	if q != null and q.is_available("sq03"):
		_add_choice("Accept: Herbal Help (bring 5 Mushrooms)", func() -> void:
			q.accept_quest("sq03")
			_text_label.text = "The red-capped mushrooms grow in the deep forest. Bring me five, and I will teach you a healing draught."
			_refresh_choices_only())
	if q != null and q.is_active("sq03"):
		if _player.inventory.count("mushrooms") >= 5:
			_add_choice("Give 5 Mushrooms to Nara", func() -> void:
				if q.try_deliver("sq03", "mushrooms", 5):
					_text_label.text = "Good hands. The recipe is yours now — two mushrooms, one berry, and patience. You will need it where you are going."
				_refresh())
		else:
			_add_disabled("Give 5 Mushrooms to Nara (%d/5)" % _player.inventory.count("mushrooms"))
	_add_choice("Ask about Solara", func() -> void:
		_text_label.text = "A thousand years ago Solara drew light from the Heart of the Island. Our priest Malor broke the seal and took it. The light died — and he became the Ashen Warden."
		_refresh_choices_only())
	_add_choice("Ask about the relic", func() -> void:
		_text_label.text = "Three Sun Relics guard the old places. One sleeps in the ruin to the north-east, behind two skeleton guardians. The Heart calls to those who carry them."
		_refresh_choices_only())
	_add_choice("Goodbye", close)


# ---- Bram the Trader ----

func _show_bram() -> void:
	var q := _player.quests
	_text_label.text = "Well met, traveller! Bram's the name — I buy, I sell, I never ask where things came from."
	if q != null and q.is_available("sq01"):
		_add_choice("Accept: Bram's Lost Crate", func() -> void:
			q.accept_quest("sq01")
			_text_label.text = "Lost it in the west forest, I did — a wooden crate, my whole stock of trinkets. Find it, and there is gold in it for you."
			_refresh_choices_only())
	# (Talking to Bram after finding the crate completes SQ01 —
	# the talk itself is the report back, so no separate choice.)
	_add_choice("Trade (buy / sell)", func() -> void:
		_trade_mode = true
		_refresh())
	_add_choice("Goodbye", close)


func _show_trade() -> void:
	_text_label.text = "Bram's wares. Coin first, questions never."
	var gold: int = _player.survival.gold if _player.survival != null else 0
	_add_trade_buy("Buy Berries — 5 gold", "berries", 5, gold)
	_add_trade_buy("Buy Mushrooms — 4 gold", "mushrooms", 4, gold)
	_add_trade_sell("Sell Leather — 10 gold", "leather", 10)
	_add_trade_sell("Sell Bone — 8 gold", "bone", 8)
	_add_choice("Back", func() -> void:
		_trade_mode = false
		_refresh())


func _add_trade_buy(text: String, item_id: String, price: int, gold: int) -> void:
	if gold >= price:
		_add_choice(text, func() -> void:
			_player.survival.gold -= price
			_player.inventory.add(item_id, 1)
			_refresh())
	else:
		_add_disabled(text + " (not enough gold)")


func _add_trade_sell(text: String, item_id: String, price: int) -> void:
	if _player.inventory.count(item_id) > 0:
		_add_choice(text, func() -> void:
			_player.inventory.remove(item_id, 1)
			_player.survival.gold += price
			_refresh())
	else:
		_add_disabled(text + " (none to sell)")


# ---- Pip ----

func _show_pip() -> void:
	var q := _player.quests
	_text_label.text = "Pip! Pip pip! (The little creature looks at you with big hopeful eyes.)"
	if q != null and q.is_available("sq02"):
		_add_choice("Accept: Feed Pip", func() -> void:
			q.accept_quest("sq02")
			_text_label.text = "Pip bounces with excitement! (Bring Pip 5 Berries.)"
			_refresh_choices_only())
	if q != null and q.is_active("sq02"):
		if _player.inventory.count("berries") >= 5:
			_add_choice("Give 5 Berries to Pip", func() -> void:
				if q.try_deliver("sq02", "berries", 5):
					_text_label.text = "Pip squeaks happily and scampers off into the trees — follow!"
					_npc.walking_to = Vector2(14.5 * 32.0, 36.5 * 32.0)
					close())
		else:
			_add_disabled("Give 5 Berries to Pip (%d/5)" % _player.inventory.count("berries"))
	_add_choice("Goodbye", close)


## Rebuild only the choice buttons (keeps the current lore text).
func _refresh_choices_only() -> void:
	for child in _choices_box.get_children():
		child.queue_free()
	if _trade_mode:
		_show_trade()
	else:
		match _npc.npc_id:
			"nara":
				_add_choice("Ask about Solara", func() -> void:
					_text_label.text = "A thousand years ago Solara drew light from the Heart of the Island. Our priest Malor broke the seal and took it. The light died — and he became the Ashen Warden."
					_refresh_choices_only())
				_add_choice("Ask about the relic", func() -> void:
					_text_label.text = "Three Sun Relics guard the old places. One sleeps in the ruin to the north-east, behind two skeleton guardians. The Heart calls to those who carry them."
					_refresh_choices_only())
				_add_choice("Goodbye", close)
			"bram":
				_add_choice("Trade (buy / sell)", func() -> void:
					_trade_mode = true
					_refresh())
				_add_choice("Goodbye", close)
			"pip":
				_add_choice("Goodbye", close)
			_:
				_add_choice("Goodbye", close)
