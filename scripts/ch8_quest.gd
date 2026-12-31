extends Node
class_name CH8CandyQuest
signal changed(count: int, state: String)
const IDS = ["CH8_CANDY_01", "CH8_CANDY_02", "CH8_CANDY_03"]
var chapter: int = 8
var state: String = "available"
var collected: Array[String] = []

func talk() -> String:
	if chapter != 8:
		return ""
	if state == "available":
		state = "active"
		changed.emit(0, state)
		return "Retrouve les trois bonbons magiques et rapporte-les-moi."
	if state == "active" and collected.size() == 3:
		state = "completed"
		changed.emit(3, state)
		return "Bravo ! Tu as retrouvé les trois bonbons magiques."
	if state == "completed":
		return "Merci pour ton aide !"
	return "Bonbons retrouvés : %d / 3." % collected.size()

func collect(id: String) -> bool:
	if chapter != 8 or state != "active" or not IDS.has(id) or collected.has(id):
		return false
	collected.append(id)
	changed.emit(collected.size(), state)
	return true

func save_data() -> Dictionary:
	return {"state":state, "collected":collected.duplicate()}

func load_data(data: Dictionary) -> void:
	collected.clear()
	for id in data.get("collected", []):
		if IDS.has(id) and not collected.has(id):
			collected.append(id)
	state = String(data.get("state","available"))
	if not ["available","active","completed"].has(state):
		state = "available"
	if state == "completed" and collected.size() != 3:
		state = "active"
	changed.emit(collected.size(), state)
