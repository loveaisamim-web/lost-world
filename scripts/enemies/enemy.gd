extends CharacterBody2D
class_name Enemy
## Phase 3 enemy base. Kinds from spec section 5:
## - boar: HP 30, patrol, charge when close, flees below 20% HP.
## - wolf: HP 40, pack attack — calls nearby wolves within 200px,
##   circles the player instead of stacking on one spot.
## - skeleton: HP 50, patrols the old ruin, chases, sword swing.
## States: PATROL -> CHASE -> ATTACK -> FLEE -> RETURN.
## Movement is steering + move_and_slide (no A* yet — the forest is
## open ground and obstacles slide; A* is a Phase 6 polish item).

enum State { PATROL, CHASE, ATTACK, FLEE, RETURN }

const STATS := {
	"boar": {"hp": 30, "speed": 70.0, "charge_speed": 130.0, "damage": 8.0,
		"sight": 170.0, "attack_range": 42.0, "xp": 20,
		"drops": {"leather": 2}, "sprite": "res://assets/sprites/boar.png"},
	"wolf": {"hp": 40, "speed": 95.0, "charge_speed": 130.0, "damage": 10.0,
		"sight": 200.0, "attack_range": 44.0, "xp": 25,
		"drops": {"leather": 1, "bone": 1}, "sprite": "res://assets/sprites/wolf.png"},
	"skeleton": {"hp": 50, "speed": 60.0, "charge_speed": 90.0, "damage": 12.0,
		"sight": 190.0, "attack_range": 48.0, "xp": 30,
		"drops": {"bone": 2}, "sprite": "res://assets/sprites/skeleton.png"},
}
const PACK_CALL_RANGE := 200.0
const LOSE_RANGE := 320.0
const FLEE_SECONDS := 3.0

var kind: String = "boar"
var home: Vector2 = Vector2.ZERO
var state: int = State.PATROL

var _hp := 30
var _max_hp := 30
var _speed := 70.0
var _damage := 8.0
var _sight := 170.0
var _attack_range := 42.0
var _xp := 20
var _drops := {}
var _target: Vector2 = Vector2.ZERO
var _retarget_left := 0.0
var _attack_cd := 0.0
var _flee_left := 0.0
var _lost_left := 0.0
var _flash_left := 0.0
var _orbit_angle := 0.0
var _dead := false

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group("enemies")
	# Camera & World Visibility: soft ground shadow under the enemy.
	var sh := Sprite2D.new()
	sh.name = "Shadow"
	sh.texture = load("res://assets/sprites/shadow.png")
	sh.position = Vector2(0, 14)
	add_child(sh)
	move_child(sh, 0)
	var st: Dictionary = STATS.get(kind, STATS["boar"])
	_max_hp = int(st["hp"])
	_hp = _max_hp
	_speed = float(st["speed"])
	_damage = float(st["damage"])
	_sight = float(st["sight"])
	_attack_range = float(st["attack_range"])
	_xp = int(st["xp"])
	_drops = st["drops"]
	sprite.texture = load(str(st["sprite"]))
	if home == Vector2.ZERO:
		home = global_position
	_target = home
	_orbit_angle = randf() * TAU


func setup(p_kind: String, p_home: Vector2) -> void:
	kind = p_kind
	home = p_home


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_attack_cd = maxf(0.0, _attack_cd - delta)
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			sprite.modulate = Color.WHITE
	var player = get_tree().get_first_node_in_group("player")
	var player_pos := Vector2.INF
	if player != null:
		player_pos = player.global_position
	var dist_home: float = global_position.distance_to(home)
	var dist_player: float = INF
	if player != null:
		dist_player = global_position.distance_to(player_pos)

	match state:
		State.PATROL:
			if player != null and dist_player < _sight:
				_enter_chase(player_pos)
			else:
				_patrol(delta)
		State.CHASE:
			if player == null or dist_player > LOSE_RANGE:
				_lost_left += delta
				if _lost_left > 3.0:
					state = State.RETURN
					_lost_left = 0.0
			else:
				_lost_left = 0.0
				if dist_player <= _attack_range:
					state = State.ATTACK
				else:
					_chase(delta, player_pos, dist_player)
		State.ATTACK:
			if player == null or dist_player > _attack_range + 12.0:
				state = State.CHASE
			else:
				velocity = Vector2.ZERO
				move_and_slide()
				if _attack_cd <= 0.0:
					_attack_cd = 1.0
					_hit_player(player)
		State.FLEE:
			_flee_left -= delta
			var away: Vector2 = (global_position - player_pos).normalized()
			velocity = away * _speed * 1.4
			move_and_slide()
			if _flee_left <= 0.0:
				state = State.RETURN
		State.RETURN:
			if dist_home < 24.0:
				state = State.PATROL
				_target = home
			else:
				var dir: Vector2 = (home - global_position).normalized()
				velocity = dir * _speed
				move_and_slide()
	if velocity.x != 0.0:
		sprite.flip_h = velocity.x < 0.0


func _patrol(delta: float) -> void:
	_retarget_left -= delta
	if global_position.distance_to(_target) < 16.0 or _retarget_left <= 0.0:
		_retarget_left = randf_range(3.0, 6.0)
		_target = home + Vector2(randf_range(-110, 110), randf_range(-110, 110))
	var dir: Vector2 = (_target - global_position).normalized()
	velocity = dir * _speed * 0.5
	move_and_slide()


func _chase(delta: float, player_pos: Vector2, dist_player: float) -> void:
	var dir: Vector2
	if kind == "wolf":
		# Circle the player at attack distance instead of stacking.
		_orbit_angle += delta * 0.9
		var orbit_point: Vector2 = player_pos + Vector2(cos(_orbit_angle), sin(_orbit_angle)) * (_attack_range + 26.0)
		dir = (orbit_point - global_position).normalized()
		velocity = dir * _speed
	else:
		dir = (player_pos - global_position).normalized()
		var spd: float = float(STATS[kind]["charge_speed"]) if dist_player < 120.0 else _speed
		velocity = dir * spd
	move_and_slide()


func _enter_chase(player_pos: Vector2) -> void:
	state = State.CHASE
	if kind == "wolf":
		_call_pack(player_pos)


## Wolf pack: nearby wolves within 200px join the chase.
func _call_pack(player_pos: Vector2) -> void:
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Enemy
		if e == null or e == self or e.kind != "wolf" or e._dead:
			continue
		if e.state == State.PATROL and global_position.distance_to(e.global_position) <= PACK_CALL_RANGE:
			e.state = State.CHASE


func _hit_player(player: Node) -> void:
	if player == null or not player.has_method("take_damage"):
		return
	# Face the player for the swing.
	sprite.flip_h = player.global_position.x < global_position.x
	player.take_damage(_damage)


## Player attack lands. Returns true when the hit killed this enemy.
func take_damage(amount: float, from_pos: Vector2) -> bool:
	if _dead:
		return false
	_hp -= int(amount)
	_flash_left = 0.1
	sprite.modulate = Color(2.0, 2.0, 2.0)
	# Knockback away from the attacker.
	var away: Vector2 = (global_position - from_pos).normalized()
	velocity = away * 140.0
	move_and_slide()
	if _hp <= 0:
		_die()
		return true
	# Boars flee below 20% HP.
	if kind == "boar" and _hp <= int(_max_hp * 0.2):
		state = State.FLEE
		_flee_left = FLEE_SECONDS
	elif state == State.PATROL:
		state = State.CHASE
		if kind == "wolf":
			_call_pack(from_pos)
	return false


func _die() -> void:
	_dead = true
	# Drops: bonus pickups on the ground.
	for item_id in _drops:
		var pk := ItemPickup.new_pickup(item_id, int(_drops[item_id]))
		pk.position = global_position + Vector2(randf_range(-16, 16), randf_range(-8, 16))
		get_parent().add_child(pk)
	var player = get_tree().get_first_node_in_group("player")
	if player != null:
		if player.has_method("add_xp"):
			player.add_xp(_xp)
		if player.has_method("register_kill"):
			player.register_kill(kind)
	# Fade out, then free.
	var tw := create_tween()
	tw.tween_property(sprite, "modulate:a", 0.0, 0.4)
	tw.tween_callback(queue_free)


func hp_fraction() -> float:
	return float(_hp) / float(maxi(1, _max_hp))


func is_dead() -> bool:
	return _dead
