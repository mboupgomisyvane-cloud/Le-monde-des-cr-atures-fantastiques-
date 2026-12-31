extends RefCounted
## Campaign migration: the chapter 8 save is independent; never replace the chapter 1-7 save.
const CAMPAIGN_SAVE="user://chapter1.cfg"
const CH8_SAVE="user://chapter8_preview.cfg"
const CH8_SCENE="res://scenes/chapter8_preview.tscn"

static func completed_chapter7(cfg:ConfigFile)->bool:
    if int(cfg.get_value("chapter","index",1))!=7:return false
    var states:Dictionary=cfg.get_value("chapter","world_states",{})
    var station:Dictionary=states.get("7",{})
    return (bool(cfg.get_value("chapter","finished",false)) and bool(cfg.get_value("chapter","defeated",false))) or (bool(station.get("finished",false)) and bool(station.get("defeated",false)))

static func mark_campaign()->Error:
    var cfg:=ConfigFile.new()
    if FileAccess.file_exists(CH8_SAVE):
        var result:=cfg.load(CH8_SAVE)
        if result!=OK:return result
    cfg.set_value("campaign","active",true)
    return cfg.save(CH8_SAVE)

# Share real campaign XP and rescued IDs without changing the saved station state.
# New rescues are credited exactly once even when migrating the earlier preview.
static func sync_campaign(freed:Array,defeated:Array,side_done:bool,boss_won:bool,finished:bool)->int:
    var cfg:=ConfigFile.new()
    if cfg.load(CAMPAIGN_SAVE)!=OK or not completed_chapter7(cfg):
        return freed.size()*100
    var ids:Array=cfg.get_value("chapter","rescued",[])
    var guards:Array=cfg.get_value("chapter","defeated_guards",[])
    var xp:=int(cfg.get_value("chapter","xp",0))
    for id in freed:
        var key:="8:"+str(id)
        if key not in ids:
            ids.append(key)
            xp+=100
    for id in defeated:
        var key:="8:"+str(id)
        if key not in guards:guards.append(key)
    var states:Dictionary=cfg.get_value("chapter","world_states",{})
    var state:Dictionary=states.get("8",{})
    # The optional chapter 8 quest has no specified XP amount in the design.
    state["side_done"]=side_done
    state["defeated"]=boss_won
    state["finished"]=finished
    state["rescued"]=freed.duplicate()
    state["guard_ids"]=defeated.duplicate()
    states["8"]=state
    cfg.set_value("chapter","world_states",states)
    cfg.set_value("chapter","rescued",ids)
    cfg.set_value("chapter","defeated_guards",guards)
    cfg.set_value("chapter","xp",xp)
    if cfg.save(CAMPAIGN_SAVE)!=OK:push_warning("Chapitre 8 : impossible de synchroniser les XP")
    return xp
