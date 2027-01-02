extends RefCounted
## Keep the chapter 1–7 save as the single XP ledger. Later levels keep their
## own world snapshot. Only the destination is marked active, including on return.
const Legacy=preload("res://scripts/chapter8_access.gd")
const SAVES={8:Legacy.CH8_SAVE,9:"user://chapter9.cfg",10:"user://chapter10.cfg",11:"user://chapter_bonus.cfg"}
const SCENES={7:"res://scenes/main.tscn",8:Legacy.CH8_SCENE,9:"res://scenes/chapter9.tscn",10:"res://scenes/chapter10.tscn",11:"res://scenes/chapter_bonus.tscn"}

static func from_chapter(owner:Node)->int:
    var root:=owner.get_tree().root
    if not root.has_meta("arrival_from"):return 0
    var source:=int(root.get_meta("arrival_from"))
    root.remove_meta("arrival_from")
    return source

static func resume_path()->String:
    var cfg:=ConfigFile.new()
    if cfg.load(Legacy.CAMPAIGN_SAVE)!=OK or not Legacy.completed_chapter7(cfg):return ""
    for index in [11,10,9,8]:
        if index==11 and not bonus_unlocked():continue
        var save:=ConfigFile.new()
        if save.load(SAVES[index])==OK and bool(save.get_value("campaign","active",false)):
            return SCENES[index]
    return ""

static func set_active(index:int,value:bool)->Error:
    var path:String=SAVES[index]
    var save:=ConfigFile.new()
    if FileAccess.file_exists(path):
        var status:=save.load(path)
        if status!=OK:return status
    elif not value:return OK
    save.set_value("campaign","active",value)
    return save.save(path)

static func travel(owner:Node,to:int)->bool:
    var access:=owner.get_tree().root.get_node_or_null("PlayAccess")
    if access!=null and not access.can_access_chapter(to):
        access.show_unlock(owner)
        return false
    if to==11 and not bonus_unlocked():return false
    if not SCENES.has(to) or not ResourceLoader.exists(SCENES[to]):return false
    var tree:=owner.get_tree()
    var origin:int=SCENES.find_key(owner.scene_file_path) if SCENES.values().has(owner.scene_file_path) else 7
    if abs(origin-to)!=1:return false
    if to>7 and set_active(to,true)!=OK:return false
    if origin>7 and set_active(origin,false)!=OK:
        if to>7:set_active(to,false)
        return false
    var updater:=tree.root.get_node_or_null("Updater")
    if updater!=null:updater.resume_game=true
    if to>7:tree.root.set_meta("arrival_from",origin)
    elif tree.root.has_meta("arrival_from"):tree.root.remove_meta("arrival_from")
    var err:=tree.change_scene_to_file(SCENES[to])
    if err==OK:return true
    if tree.root.has_meta("arrival_from"):tree.root.remove_meta("arrival_from")
    if origin>7:set_active(origin,true)
    if to>7:set_active(to,false)
    return false

static func sync(index:int,freed:Array,defeated:Array,side_done:bool,boss_won:bool,finished:bool)->int:
    var cfg:=ConfigFile.new()
    if cfg.load(Legacy.CAMPAIGN_SAVE)!=OK or not Legacy.completed_chapter7(cfg):
        return freed.size()*100
    var states:Dictionary=cfg.get_value("chapter","world_states",{})
    var xp:=int(cfg.get_value("chapter","xp",0))
    if index>8 and not states.get(str(index-1),{}).get("finished",false):return xp
    var ids:Array=cfg.get_value("chapter","rescued",[])
    var guards:Array=cfg.get_value("chapter","defeated_guards",[])
    var prefix:=str(index)+":"
    for id in freed:
        var key:=prefix+str(id)
        if key not in ids:
            ids.append(key)
            xp+=100
    for id in defeated:
        var key:=prefix+str(id)
        if key not in guards:guards.append(key)
    var state:Dictionary=states.get(str(index),{})
    state.merge({"side_done":side_done,"defeated":boss_won,"finished":finished,
        "rescued":freed.duplicate(),"guard_ids":defeated.duplicate()},true)
    states[str(index)]=state
    cfg.set_value("chapter","world_states",states)
    cfg.set_value("chapter","rescued",ids)
    cfg.set_value("chapter","defeated_guards",guards)
    cfg.set_value("chapter","xp",xp)
    if cfg.save(Legacy.CAMPAIGN_SAVE)!=OK:push_warning("Impossible de sauvegarder les XP du chapitre "+str(index))
    return xp

# Called only by the confirmed New Game path. Avoid importing previous victories
# into the next playthrough, while retaining the previous checkpoints as backups.
static func archive_late_saves()->bool:
    var moved:Dictionary={}
    for path in SAVES.values():
        if not FileAccess.file_exists(path):continue
        var backup:String=path+".previous-"+str(Time.get_ticks_usec())
        if DirAccess.rename_absolute(ProjectSettings.globalize_path(path),ProjectSettings.globalize_path(backup))!=OK:
            for saved in moved:DirAccess.rename_absolute(ProjectSettings.globalize_path(moved[saved]),ProjectSettings.globalize_path(saved))
            return false
        moved[path]=backup
    return true

# Bonus is gated by completion, never by merely entering the last chapter.
static func bonus_unlocked()->bool:
    var s:=ConfigFile.new()
    if s.load(SAVES[10])!=OK:return false
    return bool(s.get_value("chapter","completed",false)) and bool(s.get_value("boss","defeated",false))

static func open_bonus(owner:Node)->bool:
    if not bonus_unlocked():return false
    var access:=owner.get_tree().root.get_node_or_null("PlayAccess")
    if access!=null and not access.can_access_chapter(11):
        access.show_unlock(owner)
        return false
    # Legacy saves already in the bonus keep their progress. If the player has
    # never entered it, restore the missing narrative first, in chapter 10.
    var finale:=ConfigFile.new()
    var bonus:=ConfigFile.new()
    if finale.load(SAVES[10])==OK and not bool(finale.get_value("chapter","ending_finale_seen",false)) and (bonus.load(SAVES[11])!=OK or not bonus.has_section("chapter")):
        if set_active(10,true)!=OK:return false
        if owner.get_tree().change_scene_to_file(SCENES[10])!=OK:return false
        for i in [8,9,11]:set_active(i,false)
        return true
    if not ResourceLoader.exists(SCENES[11]) or set_active(11,true)!=OK:return false
    if owner.get_tree().change_scene_to_file(SCENES[11])!=OK:
        set_active(11,false)
        return false
    for i in [8,9,10]:set_active(i,false)
    return true

