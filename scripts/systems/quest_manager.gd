extends Node
class_name QuestManager
## Data-driven quests (spec section 6). Quest definitions live in
## res://resources/quests/*.tres (QuestData). States: LOCKED (prereq
## unmet) / AVAILABLE (offered by an NPC) / ACTIVE / COMPLETED.
## Main quests (mq*) auto-activate when their prerequisites complete;
## side quests (sq*) must be accepted in dialogue with the giver.
## Progress is checked on every relevant event (gather, kill, talk,
## pickup, delivery, build, cook). Rewards (XP / gold / items) are
## granted automatically on completion.

signal quest_completed(quest_id: String)
signal quest_updated

var quests: Array[QuestData] = []
var state: Dictionary = {}      # quest_id -> "locked"/"available"/"active"/"completed"
var progress: Dictionary = {}   # quest_id -> { objective_index: current_count }
var kills: Dictionary = {}      # enemy kind -> count
var talked: Dictionary = {}     # npc_id -> true
var found: Dictionary = {}      # target id -> true

var _player: Player = null


func setup(player: Player) -> void:
	_player = player
	_load_quests()
	for q in quests:
		state[q.id] = "locked"
		progress[q.id] = {}
	# Main quests with no prerequisites start immediately.
	for q in quests:
		if q.auto_start:
			state[q.id] = "active"
	_update_availability()


func _load_quests() -> void:
	var dir := DirAccess.open("res://resources/quests")
	if dir == null:
		push_warning("QuestManager: no resources/quests/ folder")
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if fname.ends_with(".tres"):
			var q: QuestData = load("res://resources/quests/" + fname)
			if q != null and q.id != "":
				quests.append(q)
		fname = dir.get_next()
	dir.list_dir_end()
	quests.sort_custom(func(a: QuestData, b: QuestData) -> bool: return a.id < b.id)


func get_quest(quest_id: String) -> QuestData:
	for q in quests:
		if q.id == quest_id:
			return q
	return null


func is_complete(quest_id: String) -> bool:
	return state.get(quest_id, "") == "completed"


func is_active(quest_id: String) -> bool:
	return state.get(quest_id, "") == "active"


func is_available(quest_id: String) -> bool:
	return state.get(quest_id, "") == "available"


## Accept an AVAILABLE side quest (offered in dialogue).
func accept_quest(quest_id: String) -> bool:
	if state.get(quest_id, "") != "available":
		return false
	state[quest_id] = "active"
	quest_updated.emit()
	return true


func register_kill(kind: String) -> void:
	kills[kind] = int(kills.get(kind, 0)) + 1
	_check_all()


func register_talk(npc_id: String) -> void:
	talked[npc_id] = true
	_check_all()


func register_found(target: String) -> void:
	found[target] = true
	_check_all()


func register_collect(item_id: String) -> void:
	_check_all()


## Public re-check (called after gathering — gather objectives read
## player.gathered live, so they need a nudge on every pickup).
func check_now() -> void:
	_check_all()


## Deliver items to an NPC (dialogue choice). Returns true when the
## delivery matched an active quest objective and was handed over.
func try_deliver(quest_id: String, item_id: String, count: int) -> bool:
	var q := get_quest(quest_id)
	if q == null or state.get(quest_id, "") != "active":
		return false
	if _player == null or _player.inventory.count(item_id) < count:
		return false
	for i in q.objectives.size():
		var obj: Dictionary = q.objectives[i]
		if str(obj.get("type", "")) == "deliver" and str(obj.get("item", "")) == item_id:
			if not _player.inventory.remove(item_id, count):
				return false
			_set_progress(quest_id, i, count)
			_check_all()
			return true
	return false


## Phase 5 hooks: building / cooking progress.
func register_build(building: String) -> void:
	for q in quests:
		if state.get(q.id, "") != "active":
			continue
		for i in q.objectives.size():
			var obj: Dictionary = q.objectives[i]
			if str(obj.get("type", "")) == "build" and str(obj.get("building", "")) == building:
				_set_progress(q.id, i, 1)
	_check_all()


func register_cook(item_id: String, count: int) -> void:
	for q in quests:
		if state.get(q.id, "") != "active":
			continue
		for i in q.objectives.size():
			var obj: Dictionary = q.objectives[i]
			if str(obj.get("type", "")) == "cook" and str(obj.get("item", "")) == item_id:
				_set_progress(q.id, i, int(progress[q.id].get(i, 0)) + count)
	_check_all()


func _set_progress(quest_id: String, index: int, value: int) -> void:
	var p: Dictionary = progress.get(quest_id, {})
	p[index] = value
	progress[quest_id] = p


## Current count for one objective (recomputed live for gather/kill/
## talk/find/collect; stored for deliver/build/cook).
func objective_progress(q: QuestData, index: int) -> int:
	var obj: Dictionary = q.objectives[index]
	var t := str(obj.get("type", ""))
	match t:
		"gather":
			return _player.gathered_count(str(obj.get("item", ""))) if _player != null else 0
		"kill":
			return int(kills.get(str(obj.get("kind", "")), 0))
		"talk":
			return 1 if talked.get(str(obj.get("npc", "")), false) else 0
		"find":
			return 1 if found.get(str(obj.get("target", "")), false) else 0
		"collect":
			if _player != null and _player.inventory.count(str(obj.get("item", ""))) > 0:
				return 1
			return 0
		_:
			return int(progress.get(q.id, {}).get(index, 0))


func objective_needed(q: QuestData, index: int) -> int:
	var obj: Dictionary = q.objectives[index]
	var t := str(obj.get("type", ""))
	if t == "talk" or t == "find" or t == "collect" or t == "build":
		return 1
	return int(obj.get("count", 1))


func objective_done(q: QuestData, index: int) -> bool:
	return objective_progress(q, index) >= objective_needed(q, index)


func _check_all() -> void:
	_update_availability()
	for q in quests:
		if state.get(q.id, "") != "active":
			continue
		var done := true
		for i in q.objectives.size():
			if not objective_done(q, i):
				done = false
				break
		if done:
			_complete(q)
	quest_updated.emit()


func _update_availability() -> void:
	for q in quests:
		var st: String = state.get(q.id, "locked")
		if st != "locked" and st != "available":
			continue
		var prereqs_done := true
		for pre in q.prerequisites:
			if not is_complete(pre):
				prereqs_done = false
				break
		if not prereqs_done:
			continue
		if q.id.begins_with("mq"):
			# Main quests start on their own when the previous one ends.
			state[q.id] = "active"
		else:
			state[q.id] = "available"


func _complete(q: QuestData) -> void:
	state[q.id] = "completed"
	_grant_rewards(q)
	quest_completed.emit(q.id)
	# Completing a quest can unlock the next main quest.
	_update_availability()


func _grant_rewards(q: QuestData) -> void:
	if _player == null:
		return
	var r: Dictionary = q.rewards
	if int(r.get("xp", 0)) > 0:
		_player.add_xp(int(r["xp"]))
	if int(r.get("gold", 0)) > 0 and _player.survival != null:
		_player.survival.gold += int(r["gold"])
		_player.survival.changed.emit()
	var item_id := str(r.get("item", ""))
	if item_id != "":
		var count := int(r.get("item_count", 1))
		# Don't duplicate a tool the player already owns (MQ01 hatchet).
		if _player.inventory.get_def(item_id) != null:
			var def: ItemData = _player.inventory.get_def(item_id)
			if def.kind == "tool" and _player.inventory.count(item_id) > 0:
				return
			_player.inventory.add(item_id, count)


## Human-readable objective line for the journal.
func objective_text(q: QuestData, index: int) -> String:
	var obj: Dictionary = q.objectives[index]
	var t := str(obj.get("type", ""))
	var have := objective_progress(q, index)
	var need := objective_needed(q, index)
	var check := "[x]" if have >= need else "[ ]"
	match t:
		"gather":
			return "%s Gather %s: %d/%d" % [check, str(obj.get("item", "")).capitalize(), have, need]
		"talk":
			return "%s Talk to %s" % [check, str(obj.get("npc", "")).capitalize()]
		"kill":
			return "%s Defeat %s: %d/%d" % [check, str(obj.get("kind", "")).capitalize(), have, need]
		"collect":
			return "%s Find the %s" % [check, str(obj.get("item", "")).capitalize()]
		"deliver":
			return "%s Give %d %s to %s" % [check, need, str(obj.get("item", "")).capitalize(), str(obj.get("npc", "")).capitalize()]
		"find":
			return "%s Find the %s" % [check, str(obj.get("target", "")).capitalize()]
		"build":
			return "%s Build a %s" % [check, str(obj.get("building", "")).capitalize()]
		"cook":
			return "%s Cook %d %s" % [check, need, str(obj.get("item", "")).capitalize()]
	return "%s %s" % [check, t]
