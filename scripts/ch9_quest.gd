extends Node
class_name CH9GiftQuest
signal changed(count: int, state: String)
const IDS = ["CH9_GIFT_01", "CH9_GIFT_02", "CH9_GIFT_03"]
var chapter: int = 9
var state: String = "available"
var collected: Array[String] = []

const LINES=["John, j’ai perdu trois cadeaux dans l’usine. Aide-moi à les retrouver !", "Regarde dans l’atelier, près du tapis roulant et derrière les machines.", "Un cadeau retrouvé ! Il en manque encore deux.", "Plus qu’un paquet, et le traîneau pourra partir !", "Bravo, John ! Les trois cadeaux sont là. Les lutins, à bord !", "Merci, mon ami. Aucun enfant ne sera oublié."]
func talk() -> String:
	if chapter != 9:return ""
	if state=="available":
		state="active"
		changed.emit(0,state)
		return LINES[0]
	if state=="completed":return LINES[5]
	if collected.size()==3:
		state="completed"
		changed.emit(3,state)
		return LINES[4]
	return LINES[1+collected.size()]

func collect(id: String) -> bool:
	if chapter != 9 or state != "active" or not IDS.has(id) or collected.has(id):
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
