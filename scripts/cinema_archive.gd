extends RefCounted
## The gallery is a read-only projection of the existing campaign saves.
## Replay requests are held only in the SceneTree root, never persisted.
const REQUEST := &"cinema_replay"
const MAIN := "user://chapter1.cfg"
const PATHS := {8:"user://chapter8_preview.cfg",9:"user://chapter9.cfg",10:"user://chapter10.cfg"}
const SCENES := {8:"res://scenes/chapter8_preview.tscn",9:"res://scenes/chapter9.tscn",10:"res://scenes/chapter10.tscn",11:"res://scenes/chapter_bonus.tscn"}
const NAMES := ["La forêt des murmures","La rivière éternelle","Les quatre lieux hantés","La cité magique","Le désert mystique","Le domaine des dieux","La gare gigantesque","Le royaume des bonbons","L’usine du Père Noël","Le sanctuaire de cristal"]
const TITLES := [
    {"chat":"Chat doré","biche":"Biche électrique","renard":"Renard de feu","ours":"Ours de pierre","loup":"Loup de glace"},
    {"pingouin":"Pingouin sauteur","hippopotame":"Hippopotame","tortue":"Tortue des cascades","serpent":"Serpent des courants","baleine":"Baleine étoilée"},
    {"chat_fantome":"Chat fantôme","hibou":"Hibou fantôme","corbeau":"Corbeau des ombres","araignee":"Araignée hantée","licorne":"Licorne sombre"},
    {"chien_angelique":"Chien angélique","paon_enchante":"Paon enchanté","renard_runique":"Renard runique","cerf_cristal":"Cerf de cristal","cameleon_enchante":"Caméléon enchanté"},
    {"dromadaire_mystique":"Dromadaire mystique","lion_sables":"Lion des sables","scorpion_braise":"Scorpion de braise","renard_desert":"Renard à neuf queues","phenix_solaire":"Phénix solaire"},
    {"griffon_sacre":"Griffon sacré","cerbere_nuages":"Cerbère des nuages","pegase_celeste":"Pégase céleste","phenix_celeste":"Phénix céleste","cerf_zeus":"Cerf de lumière de Zeus"},
    {"lynx_signaux":"Lynx des signaux","bison_cuivre":"Bison de cuivre","loutre_aiguillages":"Loutre des aiguillages","mante_metallique":"Mante métallique","blaireau_magnetique":"Blaireau magnétique"},
    {"dragon_fraise":"Dragon fraise","serpent_reglisse":"Serpent réglisse","lapin_guimauve":"Lapin guimauve","papillon_sucette":"Papillon sucette","tortue_chocolat":"Tortue chocolat"},
    {"alligator_rouages":"Alligator des rouages","tigre_rubans":"Tigre des rubans","panda_peluches":"Panda des peluches","perroquet_jouets":"Perroquet des jouets","girafe_cadeaux":"Girafe des cadeaux"},
    {"crocodile_cristal":"Crocodile cristallisé","gorille_cristal":"Gorille cristallisé","panthere_cristal":"Panthère cristallisée","elephant_cristal":"Éléphant cristallisé","pieuvre_cristal":"Pieuvre cristallisée"}
]

static func request(owner:Node)->Dictionary:
    return owner.get_tree().root.get_meta(REQUEST, {})

static func active(owner:Node)->bool:
    return not request(owner).is_empty()

static func read_catalogue()->Array[Dictionary]:
    var cfg:=ConfigFile.new()
    var exists:=cfg.load(MAIN)==OK
    var states:Dictionary=cfg.get_value("chapter","world_states",{}) if exists else {}
    var rescued:Array=cfg.get_value("chapter","rescued",[]) if exists else []
    var current:int=int(cfg.get_value("chapter","index",1)) if exists else 1
    var schema:int=int(cfg.get_value("chapter","schema",1)) if exists else 1
    var result:Array[Dictionary]=[]
    for ch in range(1,11):
        var state:Dictionary=states.get(str(ch),{})
        var completed:=bool(state.get("finished",false)) and bool(state.get("defeated",false))
        var side:=bool(state.get("side_done",false))
        var ids:Array=[]
        for value in rescued:
            var id:=String(value)
            if id.begins_with(str(ch)+":"):ids.append(id.get_slice(":",1))
        if ch<=7:
            if ch==current:
                completed=completed or (bool(cfg.get_value("chapter","finished",false)) and bool(cfg.get_value("chapter","defeated",false)))
                side=side or bool(cfg.get_value("chapter","side_done",false))
            if schema<3 and ch<current:completed=true
        else:
            var late:=ConfigFile.new()
            if late.load(PATHS[ch])==OK:
                completed=completed or (bool(late.get_value("chapter","completed",false)) and bool(late.get_value("boss","defeated",false)))
                var q:Dictionary=late.get_value("quest","data",{})
                side=side or String(q.get("state",""))=="completed"
                for value in late.get_value("rescue","freed",[]):
                    if value not in ids:ids.append(value)
        var films:Array[Dictionary]=[]
        if completed:
            films.append({"event":"intro","label":"Introduction"})
            films.append({"event":"outro","label":"Fin du chapitre"})
            if ch==10:films.append({"event":"finale","label":"Épilogue • Le chemin du retour"})
            var title_map:Dictionary=TITLES[ch-1]
            # Older campaigns might have no rescue order, but completion implies the five rescues.
            for id in title_map.keys():
                if id not in ids:ids.append(id)
            var rank:=0
            for id in ids:
                if rank>=5:break
                if not title_map.has(id):continue
                rank+=1
                films.append({"event":"rescue","subject":id,"rank":rank,"label":"Libération • "+String(title_map[id])})
            if ch==2 and side:films.append({"event":"bonus_rescue","subject":"crabe","label":"Libération • Crabe"})
        result.append({"chapter":ch,"name":NAMES[ch-1],"completed":completed,"side_done":side,"rescued":ids,"films":films})
    var bonus:=ConfigFile.new()
    if result[9].completed and bonus.load("user://chapter_bonus.cfg")==OK and bool(bonus.get_value("chapter","completed",false)):
        result.append({"chapter":11,"name":"Le retour à la ferme","completed":true,"side_done":false,"rescued":[],"films":[{"event":"intro","label":"Introduction"},{"event":"outro","label":"Fin du chapitre"}]})
    return result

static func start(owner:Node,ch:int,event:String,subject:String="")->bool:
    if ch<1 or ch>11 or active(owner):return false
    var access:=owner.get_tree().root.get_node_or_null("PlayAccess")
    if access!=null and not access.can_access_chapter(ch):
        access.show_unlock(owner)
        return false
    var catalogue:=read_catalogue()
    if ch>catalogue.size():return false
    var entry:=catalogue[ch-1]
    if not entry.completed:return false
    for f in entry.films:
        if f.event!=event or String(f.get("subject",""))!=subject:continue
        var data:Dictionary=f.duplicate()
        data["chapter"]=ch
        data["side_done"]=entry.side_done
        data["rescued"]=entry.rescued
        owner.get_tree().root.set_meta(REQUEST,data)
        var scene:String=SCENES.get(ch,"res://scenes/main.tscn")
        var err:=owner.get_tree().change_scene_to_file(scene)
        if err==OK:return true
        owner.get_tree().root.remove_meta(REQUEST)
        return false
    return false

static func finish(owner:Node)->void:
    # Block gameplay until the transition returns to the gallery. No archive playback
    # ever invokes the ordinary quest, completion, XP or travel callbacks.
    owner.get_tree().root.set_meta("reopen_cinema_gallery",true)
    owner.get_tree().root.remove_meta(REQUEST)
    owner.set_process(false)
    owner.set_physics_process(false)
    owner.get_tree().call_deferred("change_scene_to_file","res://scenes/menu.tscn")

