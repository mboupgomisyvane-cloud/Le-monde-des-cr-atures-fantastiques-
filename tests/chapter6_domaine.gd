extends SceneTree
const Models=preload("res://scripts/model_assets.gd")
func _initialize() -> void:
    call_deferred("run")
func near(g,node) -> void:
    g.player.position=node.position+Vector3(.65,.12,0)
    g.player.velocity=Vector3.ZERO
func collect_decor(n: Node, result: Dictionary) -> void:
    if n.has_meta("decor_glb"):
        var file:String=n.get_meta("decor_glb")
        result[file]=int(result.get(file,0))+1
        assert(n.get_child_count()>0)
    for child in n.get_children():
        collect_decor(child,result)
func run() -> void:
    var cfg:=ConfigFile.new()
    cfg.set_value("chapter","schema",3)
    cfg.set_value("chapter","index",6)
    cfg.set_value("chapter","highest",6)
    cfg.set_value("chapter","xp",5000)
    cfg.set_value("chapter","position",Vector3(0,.25,140))
    assert(cfg.save("user://chapter1.cfg")==OK)
    root.get_node("Updater").resume_game=true
    var g=load("res://scenes/main.tscn").instantiate()
    root.add_child(g)
    current_scene=g
    await process_frame
    assert(g.chapter==6 and g.creatures.size()==5 and g.mushrooms.size()==4 and not g.portal_open)
    var decor:Dictionary={}
    collect_decor(g,decor)
    assert(decor.size()==5)
    assert(decor["CH6-Decor-Temple-Olympe.glb"]==5 and decor["CH6-Decor-Palais-Divin.glb"]==1)
    assert(decor["CH6-Decor-Statue-Divine.glb"]==7 and decor["CH6-Decor-Ile-Flottante.glb"]==7)
    assert(decor["CH6-Decor-Massif-Olympe.glb"]==4)
    print("CH6: 5 ORIGINAL DECOR GLB / 24 INSTANCES PASS")
    assert(g.npc.name=="Théon" and g.npc.get_meta("source_glb")==g.CH6_THEON)
    assert(Models.animation_player(g.npc).has_animation("quest_explain"))
    assert(Models.animation_player(g.wolf).has_animation("thunder_slam"))
    near(g,g.npc)
    g.interact()
    assert(g.quest_started)
    for relic in g.mushrooms:
        assert(relic.has_meta("source_glb") and Models.animation_player(relic)!=null)
        near(g,relic)
        g.interact()
    assert(g.collected.size()==4)
    near(g,g.npc)
    var xp:int=g.xp
    g.interact()
    assert(g.side_done and g.xp==xp+160)
    g.interact()
    assert(g.xp==xp+160)
    for n in g.creatures:
        assert(n.has_meta("source_glb") and Models.animation_player(n).has_animation("rescue_joy"))
        near(g,n)
        g.interact()
        assert(g._guard_alive(n.get_meta("id")))
        var guard:Node3D=g.rescue_guards[n.get_meta("id")]
        for j in range(30):
            if not g._guard_alive(n.get_meta("id")):break
            g.attack_cooldown=0
            near(g,guard)
            g.attack()
        assert(not g._guard_alive(n.get_meta("id")))
        near(g,n)
        g.interact()
    assert(g.rescue_count()==5 and not g.portal_open and g.wildlife.size()==5)
    near(g,g.wolf)
    var boss_ap:=Models.animation_player(g.wolf)
    g._olympus_boss_tick(.01)
    assert(boss_ap.current_animation=="boss_intro")
    boss_ap.stop()
    g.wolf_cooldown=0
    g._olympus_boss_tick(.01)
    assert(g.boss_windup and boss_ap.current_animation=="thunder_charge")
    g.wolf_cooldown=0
    g._olympus_boss_tick(.01)
    assert(not g.boss_windup and boss_ap.current_animation=="thunder_slam")
    for j in range(30):
        if g.boss_defeated:break
        g.attack_cooldown=0
        near(g,g.wolf)
        g.attack()
    assert(g.boss_defeated and g.portal_open)
    g.player.position=g.portal.position+Vector3(0,0,2)
    g._check_portal()
    g.player.position=g.portal.position+Vector3(0,0,-.35)
    g._check_portal()
    var before_id:int=g.get_instance_id()
    await _wait_for_scene_change(before_id)
    var station=current_scene
    assert(station.chapter==7 and station.highest_chapter==7)
    assert(station.chapter_states["6"].finished and station.chapter_states["6"].defeated)
    assert(station.chapter_states["6"].side_done and station.chapter_states["6"].collected.size()==4)
    assert(station.rescue_count()==0 and station.collected.is_empty() and not station.quest_started)
    assert(not station.builder.station.train_running and not station.portal_open)
    assert(cfg.load("user://chapter1.cfg")==OK and cfg.get_value("chapter","index")==7)
    var saved_xp:int=station.xp
    before_id=station.get_instance_id()
    station.player.position=station.return_portal.position+Vector3(0,0,-2)
    station._check_portal()
    station.player.position=station.return_portal.position+Vector3(0,0,.35)
    station._check_portal()
    await _wait_for_scene_change(before_id)
    var returned=current_scene
    assert(returned.chapter==6 and returned.highest_chapter==7 and returned.portal_open)
    assert(returned.chapter_complete and returned.boss_defeated and returned.rescue_count()==5)
    assert(returned.side_done and returned.collected.size()==4 and returned.xp==saved_xp)
    assert(returned.player.position.y>=29.9,"Return to the summit above the terrain")
    # Simulate the last saved screen of v1.5.0, before chapter seven existed.
    assert(cfg.load("user://chapter1.cfg")==OK)
    var previous:Dictionary=cfg.get_value("chapter","world_states")
    previous.erase("7")
    cfg.set_value("chapter","world_states",previous)
    cfg.set_value("chapter","highest",6)
    assert(cfg.save("user://chapter1.cfg")==OK)
    root.get_node("Updater").resume_game=true
    before_id=returned.get_instance_id()
    assert(reload_current_scene()==OK)
    await _wait_for_scene_change(before_id)
    assert(current_scene.chapter==6 and current_scene.highest_chapter==7)
    assert(current_scene.portal_open and current_scene.xp==saved_xp)
    print("CH6: PHYSICAL PORTAL TO CH7 / RETURN TO SUMMIT / V1.5.0 SAVE PASS")
    print("CH6: 5 GLB / 4 relics / Theon / quest / guards / boss / final gate / save PASS")
    quit()

func _wait_for_scene_change(old_id:int) -> void:
    for i in range(240):
        await process_frame
        if current_scene!=null and current_scene.get_instance_id()!=old_id:
            await process_frame
            return
    quit(1)
    assert(false,"Scene did not change")
