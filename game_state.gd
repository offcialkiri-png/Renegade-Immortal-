extends Node
## Autoload "GameState": cultivation, inventory, quests and saving.
## Holds no scene references, so it can be tested on its own.

signal toast(text: String)
signal breakthrough_done

## "insight" and "stones" are the price of reaching that realm from the one before.
const REALMS: Array[Dictionary] = [
	{"title": "Qi Condensation I", "hp": 100.0, "qi": 60.0, "power": 11.0, "insight": 0, "stones": 0},
	{"title": "Qi Condensation II", "hp": 135.0, "qi": 80.0, "power": 14.0, "insight": 60, "stones": 3},
	{"title": "Qi Condensation III", "hp": 175.0, "qi": 100.0, "power": 19.0, "insight": 140, "stones": 6},
	{"title": "Foundation Establishment", "hp": 270.0, "qi": 160.0, "power": 29.0, "insight": 260, "stones": 10},
	{"title": "Core Formation", "hp": 410.0, "qi": 260.0, "power": 45.0, "insight": 600, "stones": 22},
	{"title": "Nascent Soul", "hp": 620.0, "qi": 400.0, "power": 70.0, "insight": 1200, "stones": 45},
]

const QUESTS: Array[Dictionary] = [
	{"title": "The Elder's Summons", "text": "Speak with Elder Tao at Cloudrest Pavilion", "kind": "talk", "target": "elder", "count": 1, "insight": 20, "stones": 0},
	{"title": "Seeds of Cultivation", "text": "Gather spirit stones around the village", "kind": "collect", "target": "stone", "count": 5, "insight": 40, "stones": 0},
	{"title": "Wolves on the Old Road", "text": "Hunt Mist Wolves along the roads", "kind": "kill", "target": "wolf", "count": 4, "insight": 60, "stones": 4},
	{"title": "Laying the Foundation", "text": "Meditate and break through to Foundation Establishment", "kind": "realm", "target": "foundation", "count": 3, "insight": 0, "stones": 5},
	{"title": "The Hollow General", "text": "Defeat the Hollow General on the Broken Banner Field", "kind": "kill", "target": "general", "count": 1, "insight": 400, "stones": 20},
	{"title": "Isle Above the Clouds", "text": "Fly your sword to the floating isle and open its chest", "kind": "open", "target": "isle_chest", "count": 1, "insight": 500, "stones": 25},
]

const FOUNDATION_REALM: int = 3
const HERB_GOAL: int = 3

var save_path: String = "user://save.json"

var realm_index: int = 0
var hp: float = 100.0
var qi: float = 60.0
var insight: int = 0
var stones: int = 0
var herbs: int = 0
var quest_index: int = 0
var quest_progress: int = 0
var herb_quest: int = 0 ## 0 not taken, 1 active, 2 done
var flags: Dictionary = {}
var saved_position: Vector3 = Vector3.ZERO
var has_saved_position: bool = false


func reset() -> void:
	realm_index = 0
	hp = max_hp()
	qi = max_qi()
	insight = 0
	stones = 0
	herbs = 0
	quest_index = 0
	quest_progress = 0
	herb_quest = 0
	flags = {}
	saved_position = Vector3.ZERO
	has_saved_position = false


# --- stats -------------------------------------------------------------------

func realm_title() -> String:
	return str(REALMS[realm_index]["title"])


func max_hp() -> float:
	return float(REALMS[realm_index]["hp"])


func max_qi() -> float:
	return float(REALMS[realm_index]["qi"])


func power() -> float:
	return float(REALMS[realm_index]["power"])


func heal(amount: float) -> void:
	hp = minf(hp + amount, max_hp())


func restore_qi(amount: float) -> void:
	qi = minf(qi + amount, max_qi())


func spend_qi(amount: float) -> bool:
	if qi < amount:
		return false
	qi -= amount
	return true


## Returns true when this damage is fatal.
func damage(amount: float) -> bool:
	hp = maxf(hp - amount, 0.0)
	return hp <= 0.0


func revive() -> void:
	hp = max_hp()
	qi = max_qi()
	insight -= insight / 10


# --- cultivation -------------------------------------------------------------

func has_next_realm() -> bool:
	return realm_index + 1 < REALMS.size()


func next_insight() -> int:
	return int(REALMS[realm_index + 1]["insight"]) if has_next_realm() else 0


func next_stones() -> int:
	return int(REALMS[realm_index + 1]["stones"]) if has_next_realm() else 0


func can_breakthrough() -> bool:
	return has_next_realm() and insight >= next_insight() and stones >= next_stones()


func breakthrough() -> bool:
	if not can_breakthrough():
		return false
	insight -= next_insight()
	stones -= next_stones()
	realm_index += 1
	hp = max_hp()
	qi = max_qi()
	toast.emit("Breakthrough! You reached %s" % realm_title())
	if realm_index == FOUNDATION_REALM:
		toast.emit("New divine ability: Heaven Drum")
	breakthrough_done.emit()
	_check_already_done()
	return true


# --- items -------------------------------------------------------------------

func collect(kind: String) -> void:
	if kind == "stone":
		stones += 1
		notify_event("collect", "stone")
	elif kind == "herb":
		herbs += 1
		toast.emit("Spirit herb gathered (%d)" % herbs)


func open_chest(chest_id: String) -> bool:
	if flags.has(chest_id):
		return false
	flags[chest_id] = true
	stones += 15
	insight += 200
	toast.emit("Ancient chest opened: +15 spirit stones, +200 insight")
	notify_event("open", chest_id)
	return true


# --- quests ------------------------------------------------------------------

func current_quest() -> Dictionary:
	if quest_index < QUESTS.size():
		return QUESTS[quest_index]
	return {}


func objective_text() -> String:
	var quest: Dictionary = current_quest()
	if quest.is_empty():
		return "The valley is at peace. Keep cultivating."
	var line: String = "%s\n%s" % [quest["title"], quest["text"]]
	var count: int = int(quest["count"])
	if count > 1 and str(quest["kind"]) != "realm":
		line += " (%d/%d)" % [quest_progress, count]
	if herb_quest == 1:
		line += "\n\nSide: herbs for Su Qinghe (%d/%d)" % [mini(herbs, HERB_GOAL), HERB_GOAL]
	return line


func notify_event(kind: String, target: String, amount: int = 1) -> void:
	var quest: Dictionary = current_quest()
	if quest.is_empty():
		return
	if str(quest["kind"]) != kind or str(quest["target"]) != target:
		return
	quest_progress += amount
	if quest_progress >= int(quest["count"]):
		_complete_quest()


func _complete_quest() -> void:
	var quest: Dictionary = current_quest()
	quest_index += 1
	quest_progress = 0
	insight += int(quest["insight"])
	stones += int(quest["stones"])
	toast.emit("Quest complete: %s" % quest["title"])
	_check_already_done()


## A quest whose goal was met before it became active completes at once.
func _check_already_done() -> void:
	var quest: Dictionary = current_quest()
	if quest.is_empty():
		return
	var done: bool = false
	if str(quest["kind"]) == "realm":
		done = realm_index >= int(quest["count"])
	else:
		done = flags.has(str(quest["target"]))
	if done:
		_complete_quest()


## Runs the conversation logic for an NPC and returns the lines to show.
func talk(npc_id: String) -> PackedStringArray:
	if npc_id == "elder":
		return _talk_elder()
	if npc_id == "healer":
		return _talk_healer()
	return PackedStringArray()


func _talk_elder() -> PackedStringArray:
	var quest: Dictionary = current_quest()
	if not quest.is_empty() and str(quest["kind"]) == "talk":
		notify_event("talk", "elder")
		return PackedStringArray([
			"Shen Yao. You wake at last. The mountain's breath has been uneven since the new moon.",
			"Your meridians are open, but thin. Gather spirit stones; you will need them to break through.",
			"When you have enough insight and stones, sit in stillness. The rest is your own heart.",
		])
	if quest.is_empty():
		return PackedStringArray(["You have walked farther than I ever did. Rest a while."])
	return PackedStringArray(["Your path lies ahead of you: %s." % str(quest["text"])])


func _talk_healer() -> PackedStringArray:
	if herb_quest == 0:
		herb_quest = 1
		return PackedStringArray([
			"My furnace is cold for want of spirit herbs. They glow green by the lake.",
			"Bring me three and I will repay you properly.",
		])
	if herb_quest == 1:
		if herbs < HERB_GOAL:
			return PackedStringArray(["Three herbs. You have %d so far." % herbs])
		herbs -= HERB_GOAL
		herb_quest = 2
		insight += 60
		stones += 8
		toast.emit("Side quest complete: +60 insight, +8 spirit stones")
		return PackedStringArray(["Good roots, unbroken. Take these, and this pill for your insight."])
	heal(max_hp())
	restore_qi(max_qi())
	return PackedStringArray(["Sit. Let me ease your meridians. There - you are whole again."])


# --- saving ------------------------------------------------------------------

func save_game() -> bool:
	var file: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("Could not write save file")
		return false
	var data: Dictionary = {
		"realm": realm_index, "hp": hp, "qi": qi, "insight": insight,
		"stones": stones, "herbs": herbs, "quest": quest_index,
		"progress": quest_progress, "herb_quest": herb_quest, "flags": flags,
	}
	if has_saved_position:
		data["position"] = [saved_position.x, saved_position.y, saved_position.z]
	file.store_string(JSON.stringify(data))
	file.close()
	return true


func load_game() -> bool:
	if not FileAccess.file_exists(save_path):
		reset()
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if typeof(parsed) != TYPE_DICTIONARY:
		reset()
		return false
	var data: Dictionary = parsed
	reset()
	realm_index = clampi(int(data.get("realm", 0)), 0, REALMS.size() - 1)
	hp = clampf(float(data.get("hp", max_hp())), 1.0, max_hp())
	qi = clampf(float(data.get("qi", max_qi())), 0.0, max_qi())
	insight = int(data.get("insight", 0))
	stones = int(data.get("stones", 0))
	herbs = int(data.get("herbs", 0))
	quest_index = clampi(int(data.get("quest", 0)), 0, QUESTS.size())
	quest_progress = int(data.get("progress", 0))
	herb_quest = int(data.get("herb_quest", 0))
	var saved_flags: Variant = data.get("flags", {})
	if typeof(saved_flags) == TYPE_DICTIONARY:
		flags = saved_flags
	var spot: Variant = data.get("position", null)
	if typeof(spot) == TYPE_ARRAY and spot.size() == 3:
		saved_position = Vector3(float(spot[0]), float(spot[1]), float(spot[2]))
		has_saved_position = true
	return true
