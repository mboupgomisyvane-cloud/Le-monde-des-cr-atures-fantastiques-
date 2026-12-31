extends Node
class_name CH8CandyQuest
signal changed(count: int, state: String)
const IDS = ["CH8_CANDY_01", "CH8_CANDY_02", "CH8_CANDY_03"]
var chapter: int = 8
var state: String = "available"
var collected: Array[String] = []

const LINES=["John, trois bonbons ont disparu ! Retrouve l’étoile, le rubis et le saphir.", "Cherche près du pont, du moulin et du château.", "Tu en as trouvé un ! Il en reste deux.", "Encore un bonbon et la recette sera complète !", "Les trois bonbons ! Grâce à toi, le royaume retrouve ses couleurs.", "Merci, John ! Je te garde la première part."]
func talk() -> String:
	if chapter != 8:return ""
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
