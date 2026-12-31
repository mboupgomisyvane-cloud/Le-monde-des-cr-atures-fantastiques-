extends SceneTree
# --fixed-fps 60, fresh XDG_DATA_HOME. CH8_CASTLE=1 starts further away
# in the castle courtyard. Otherwise use the old 1.6.8 portal plane.
const Campaign=preload("res://scripts/late_campaign.gd")
const SAVE="user://chapter1.cfg"
func _initialize():
    var home:=OS.get_environment("XDG_DATA_HOME")
    if home.is_empty() or not ProjectSettings.globalize_path(SAVE).begins_with(home+"/") or FileAccess.file_exists(SAVE) or FileAccess.file_exists(Campaign.SAVES[8]) or FileAccess.file_exists(Campaign.SAVES[9]):
        push_error("Use an isolated, empty XDG_DATA_HOME")
        quit(1)
        return
    OS.set_environment("CHK_SKIP_FILMS","0")
    call_deferred("_test")
func arrive(ch):
    for i in 240:
        await process_frame
        if current_scene and current_scene.scene_file_path==Campaign.SCENES[ch]:
            await process_frame
            assert(Campaign.resume_path()==Campaign.SCENES[ch])
            return current_scene
    quit(1)
    assert(false,"Wrong destination")
func watch(g,event):
    assert(g.film.active and g.film.kind==event,event)
    assert(not g.player.is_physics_processing())
    var shot:Transform3D=g.film.camera.global_transform
    for i in 9:g.film.step(.08)
    assert(not shot.is_equal_approx(g.film.camera.global_transform),"camera stuck")
    for i in 1500:
        if not g.film.active:break
        g.film.step(.1)
    assert(not g.film.active,"film did not release controls")
func _test():
    assert(not FileAccess.file_exists(SAVE),"isolated XDG_DATA_HOME required")
    var cfg:=ConfigFile.new()
    cfg.set_value("chapter","index",7)
    cfg.set_value("chapter","finished",true)
    cfg.set_value("chapter","defeated",true)
    cfg.set_value("chapter","xp",4740)
    cfg.set_value("chapter","world_states",{"7":{"finished":true,"defeated":true,"lever":true}})
    assert(cfg.save(SAVE)==OK)
    var old:=ConfigFile.new()
    var ids=["dragon_fraise","serpent_reglisse","lapin_guimauve","papillon_sucette","tortue_chocolat"]
    old.set_value("chapter","completed",true)
    old.set_value("campaign","active",true)
    var castle:=OS.get_environment("CH8_CASTLE")=="1"
    old.set_value("john","position",Vector3(9,0,-38 if castle else -52))
    old.set_value("rescue","freed",ids)
    old.set_value("rescue","defeated",ids)
    old.set_value("quest","data",{"state":"completed","collected":["CH8_CANDY_01","CH8_CANDY_02","CH8_CANDY_03"]})
    old.set_value("boss","defeated",true)
    var prior:Array=[]
    for key in ids:prior.append("8:"+key)
    cfg.set_value("chapter","rescued",prior)
    assert(cfg.save(SAVE)==OK)
    assert(old.save(Campaign.SAVES[8])==OK)
    assert(change_scene_to_file(Campaign.resume_path())==OK)
    var a=await arrive(8)
    assert(not a.film.active and a.chapter_complete and a.portal.opened and a.xp==4740)
    if not castle:assert(a._nearest()==a.portal)
    assert(a.freed.size()==5 and a.boss_defeated and a.quest.state=="completed" and a.quest.collected.size()==3)

    print("CH8 legacy save loaded at ",a.player.position)
    Input.action_press("move_forward")
    for frame in range(268):
        if a.film.active:break
        await physics_frame
    Input.action_release("move_forward")
    print("CH8 walking, crossed plane at ",a.player.position)
    assert(a.player.position.z<a.portal.position.z)
    watch(a,"outro")
    print("CH8 outro camera moved and finished")
    var b=await arrive(9)
    watch(b,"intro")
    print("CH9 intro camera moved and finished")
    assert(b.player.is_physics_processing() and b.xp==4740 and b.actors.size()==6)
    Input.action_press("move_back")
    for frame in range(180):
        if current_scene!=b:break
        await physics_frame
    Input.action_release("move_back")
    a=await arrive(8)
    assert(not a.film.active and a.quest.state=="completed" and a.chapter_complete and a.xp==4740)
    print("CH8 walking, returned from chapter 9 to ",a.player.position)
    Input.action_press("move_forward")
    Input.action_press("sprint")
    for frame in range(180):
        if current_scene!=a:break
        await physics_frame
    Input.action_release("move_forward")
    Input.action_release("sprint")
    b=await arrive(9)
    assert(b.xp==4740 and not b.film.active)
    print("CH8 PHYSICAL WALK PASS • 8 > 9 > 8 > 9, old 4740 XP save, no teleporting")
    quit()
