extends Node
class_name Survival
## Phase 3 survival: Hunger, Thirst, Stamina, Temperature, Health.
## Rates from spec section 9: Hunger -1/60s, Thirst -1/45s. HP drains
## while Hunger or Thirst is 0. Stamina drains on run/attack/dodge and
## regens while resting. Temperature is mild in the forest (no effect
## here); cold/heat effects arrive with the Snowy Mountain / Desert
## biomes in Phase 6. XP/levels: killing enemies grants XP; a level up
## restores full HP and raises max HP by 10.

signal changed
signal died
signal leveled_up(new_level: int)

const HUNGER_TICK := 60.0
const THIRST_TICK := 45.0
const STARVE_HP_PER_TICK := 2.0
const STARVE_TICK := 5.0
const STAMINA_REGEN := 8.0
const RUN_DRAIN := 12.0
const ATTACK_COST := 10.0
const DODGE_COST := 20.0

var max_hp := 100
var hp := 100
var max_stamina := 100
var stamina := 100.0
var max_hunger := 100
var hunger := 100
var max_thirst := 100
var thirst := 100
var temperature := 22.0  # forest: mild
var level := 1
var xp := 0
var xp_to_next := 100
var base_attack := 10
var base_defense := 5
var gold := 0  # Phase 4: trader currency (Bram, treasure, quest rewards).

var _inventory: Inventory = null
var _hunger_left := HUNGER_TICK
var _thirst_left := THIRST_TICK
var _starve_left := STARVE_TICK
var _dead := false


func setup(inventory: Inventory) -> void:
	_inventory = inventory


func _process(delta: float) -> void:
	if _dead:
		return
	_hunger_left -= delta
	if _hunger_left <= 0.0:
		_hunger_left += HUNGER_TICK
		hunger = maxi(0, hunger - 1)
		changed.emit()
	_thirst_left -= delta
	if _thirst_left <= 0.0:
		_thirst_left += THIRST_TICK
		thirst = maxi(0, thirst - 1)
		changed.emit()
	if hunger <= 0 or thirst <= 0:
		_starve_left -= delta
		if _starve_left <= 0.0:
			_starve_left += STARVE_TICK
			_apply_damage(STARVE_HP_PER_TICK, true)
	else:
		_starve_left = STARVE_TICK
	# Stamina regens when it is not being spent (player calls
	# drain_run() while running; attacks/dodges spend directly).
	if stamina < max_stamina:
		stamina = minf(max_stamina, stamina + STAMINA_REGEN * delta)
		changed.emit()


## Running costs stamina. Returns false when too exhausted to run.
func drain_run(delta: float) -> bool:
	if stamina <= 0.0:
		return false
	stamina = maxf(0.0, stamina - RUN_DRAIN * delta)
	changed.emit()
	return stamina > 0.0


func spend_stamina(amount: float) -> bool:
	if stamina < amount:
		return false
	stamina -= amount
	changed.emit()
	return true


## Damage after defense. Returns the HP actually lost.
func take_damage(amount: float, ignore_defense := false) -> float:
	var taken: float = amount if ignore_defense else maxf(1.0, amount - total_defense())
	return _apply_damage(taken, ignore_defense)


func _apply_damage(amount: float, _ignore_defense: bool) -> float:
	if _dead:
		return 0.0
	hp = maxi(0, hp - int(ceil(amount)))
	changed.emit()
	if hp <= 0:
		_dead = true
		died.emit()
	return amount


func heal(amount: int) -> void:
	if _dead:
		return
	hp = mini(max_hp, hp + amount)
	changed.emit()


func total_defense() -> int:
	return base_defense


## Eat one food item from the inventory. Returns false when the item is
## not food, not owned, or the player is already full.
func eat(item_id: String) -> bool:
	if _inventory == null:
		return false
	var def: ItemData = _inventory.get_def(item_id)
	if def == null or (def.hunger_restore <= 0 and def.thirst_restore <= 0 and def.heal <= 0):
		return false
	if hunger >= max_hunger and thirst >= max_thirst and hp >= max_hp:
		return false
	if not _inventory.remove(item_id, 1):
		return false
	hunger = mini(max_hunger, hunger + def.hunger_restore)
	thirst = mini(max_thirst, thirst + def.thirst_restore)
	if def.heal > 0:
		heal(def.heal)
	changed.emit()
	return true


## Drink from the river. Caller must check the player is near water.
func drink() -> bool:
	if thirst >= max_thirst:
		return false
	thirst = mini(max_thirst, thirst + 30)
	changed.emit()
	return true


func add_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		xp_to_next = 100 + (level - 1) * 50
		max_hp += 10
		hp = max_hp
		base_attack += 2
		leveled_up.emit(level)
	changed.emit()


func temperature_state() -> String:
	if temperature <= 5.0:
		return "Cold"
	if temperature >= 32.0:
		return "Hot"
	return "Mild"


## Respawn after death: half health/food/water, full stamina.
func respawn() -> void:
	_dead = false
	hp = max_hp / 2
	hunger = max_hunger / 2
	thirst = max_thirst / 2
	stamina = max_stamina
	_hunger_left = HUNGER_TICK
	_thirst_left = THIRST_TICK
	_starve_left = STARVE_TICK
	changed.emit()
