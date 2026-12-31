extends RefCounted

const IDS=["source","aile","lune"]
const TITLES=["Éclat de la Source","Éclat de l’Aile","Éclat de la Lune"]
var state:="available"
var collected:Array[String]=[]

func talk()->String:
    if state=="available":
        state="active"
        return "John, retrouve les trois éclats d’aurore. Leur lumière guidera les créatures jusque chez elles."
    if state=="completed":
        return "Regarde le ciel, John. L’aurore ne s’éteindra plus."
    if collected.size()==3:
        state="completed"
        return "L’aurore revient ! Elle te protégera du premier coup de chaque boss."
    if collected.size()==2:return "Il manque un seul éclat. Suis la lueur violette de ta boussole."
    if collected.size()==1:return "Un éclat brille déjà. Il t’en reste deux à trouver."
    return "Les trois éclats flottent près des cristaux. Suis ta boussole violette."

func collect(id:String)->bool:
    if state!="active" or not IDS.has(id) or collected.has(id):return false
    collected.append(id)
    return true

func save_data()->Dictionary:
    return {"state":state,"collected":collected.duplicate()}

func load_data(data:Dictionary):
    collected.clear()
    for id in data.get("collected",[]):
        if IDS.has(id) and not collected.has(id):collected.append(id)
    state=str(data.get("state","available"))
    if not state in ["available","active","completed"]:state="available"
    if state=="completed" and collected.size()!=3:state="active"
