extends SceneTree
const Models=preload("res://scripts/model_assets.gd")
func _initialize() -> void:
    call_deferred("run")
func near(g,node) -> void:
    g.player.position=node.position+Vector3(.65,.12,0)
    g.player.velocity=Vector3.ZERO
func run() -> void:
    # Simulate the real saved Chapter 4 victory in the 1.4.4 APK.
    var cfg:=ConfigFile.new()
    cfg.set_value("chapter","schema",3)
    cfg.set_value("chapter","index",4)
    cfg.set_value("chapter","highest",4)
    cfg.set_value("chapter","finished",true)
    cfg.set_value("chapter","defeated",true)
    cfg.set_value("chapter","xp",2340)
    cfg.set_value("chapter","world_states",{"4":{"finished":true,"defeated":true,"side_done":true,"collected":[1,2,3]}})
    cfg.set_value("chapter","rescued",["4:chien_angelique","4:paon_enchante","4:renard_runique","4:cerf_cristal","4:cameleon_enchante"])
    cfg.set_value("chapter","position",Vector3(0,.25,-238))
    assert(cfg.save("user://chapter1.cfg")==OK)
    root.get_node("Updater").resume_game=true
    var g=load("res://scenes/main.tscn").instantiate()
    root.add_child(g)
    current_scene=g
    await process_frame
    assert(g.chapter==4 and g.highest_chapter==5 and g.portal_open)
    g.player.position=g.portal.position+Vector3(0,0,2)
    g._check_portal()
    g.player.position=g.portal.position+Vector3(0,0,-.35)
    g._check_portal()
    for i in range(120):
        await process_frame
        if current_scene!=null and current_scene!=g: break
    await process_frame
    var ch5=current_scene
    assert(ch5!=g and ch5.chapter==5 and ch5.creatures.size()==5 and ch5.rescue_count()==0)
    assert(ch5.xp==2340 and not ch5.portal_open)
    assert(ch5.creatures[0].position.distance_to(ch5.player.position)<25.0)
    assert(ch5.wolf.name=="Scarabée" and ch5.wolf.get_meta("source_glb")==ch5.SCARAB_BOSS)
    var boss_model: Node3D=ch5.wolf.get_meta("model")
    var boss_ap:=Models.animation_player(boss_model)
    for clip in ["idle","walk","attack_mandibles","attack_slam","magic_aura","defend","hit","defeat"]:
        assert(boss_ap.has_animation(clip))
    near(ch5,ch5.wolf)
    var hp:int=ch5.boss_hp
    ch5.attack()
    assert(ch5.boss_hp==hp,"boss locked before five rescues")
    var xp:int=ch5.xp
    for n in ch5.creatures:
        near(ch5,n)
        ch5._animate_rescues(.016)
        assert(n.get_node("Animal").visible)
        var model: Node3D=n.get_meta("model")
        assert(model.name=="ModeleGLB" and String(n.get_meta("source_glb")).begins_with("res://assets/glb/CH5-"))
        assert(Models.mesh_bounds(model).size.length()>1.0)
        var ap:=Models.animation_player(model)
        var count:=0
        for clip in ap.get_animation_list():
            if not String(clip).ends_with("_clean"):continue
            count+=1
            ap.play(clip)
            ap.seek(ap.get_animation(clip).length*.43,true)
            ap.advance(0.0)
        assert(count==4,n.name)
        var id:String=n.get_meta("id")
        ch5.interact()
        assert(id not in ch5.rescued and ch5._guard_alive(id))
        var guard:Node3D=ch5.rescue_guards[id]
        for j in range(30):
            if not ch5._guard_alive(id):break
            ch5.attack_cooldown=0
            near(ch5,guard)
            ch5.attack()
        assert(not ch5._guard_alive(id))
        near(ch5,n)
        ch5.interact()
        assert(id in ch5.rescued)
        print("CH5 ORIGINAL MODEL / GUARD / RESCUE ",n.name," clips ",count)
    assert(ch5.rescue_count()==5 and ch5.xp==xp+500 and ch5.wildlife.size()==5)
    assert(ch5._objective()==ch5.wolf and not ch5.portal_open)
    # The real boss can attack and lose health only once the seals are gone.
    near(ch5,ch5.wolf)
    ch5.wolf_cooldown=0
    ch5._scarab_tick(.01)
    assert(ch5.boss_windup)
    ch5.wolf_cooldown=0
    ch5._scarab_tick(.01)
    assert(boss_ap.current_animation=="attack_mandibles")
    for j in range(30):
        if ch5.boss_defeated:break
        ch5.attack_cooldown=0
        near(ch5,ch5.wolf)
        ch5.attack()
    assert(ch5.boss_defeated and ch5.portal_open)
    ch5.player.position=ch5.portal.position+Vector3(0,0,2)
    ch5._check_portal()
    ch5.player.position=ch5.portal.position+Vector3(0,0,-.35)
    ch5._check_portal()
    for i in range(120):
        await process_frame
        if current_scene!=null and current_scene!=ch5:break
    await process_frame
    var ch6=current_scene
    assert(ch6.chapter==6 and ch6.highest_chapter==6)
    assert(cfg.load("user://chapter1.cfg")==OK and cfg.get_value("chapter","index")==6)
    assert(ch6.chapter_states["5"].finished and ch6.chapter_states["5"].defeated)
    assert(cfg.get_value("chapter","rescued").size()==10)
    ch6.player.position=ch6.return_portal.position+Vector3(0,0,-2)
    ch6._check_portal()
    ch6.player.position=ch6.return_portal.position+Vector3(0,0,.35)
    ch6._check_portal()
    for i in range(120):
        await process_frame
        if current_scene!=null and current_scene!=ch6:break
    await process_frame
    var returned=current_scene
    assert(returned.chapter==5 and returned.highest_chapter==6 and returned.portal_open)
    assert(returned.chapter_complete and returned.boss_defeated and returned.rescue_count()==5)
    returned.player.position=returned.return_portal.position+Vector3(0,0,-2)
    returned._check_portal()
    returned.player.position=returned.return_portal.position+Vector3(0,0,.35)
    returned._check_portal()
    for i in range(120):
        await process_frame
        if current_scene!=null and current_scene!=returned:break
    await process_frame
    assert(current_scene.chapter==4 and current_scene.highest_chapter==6 and current_scene.portal_open)
    assert(current_scene.chapter_states["5"].finished and current_scene.chapter_states["5"].defeated)
    print("CH5 FIVE ORIGINAL MODELS / CURATED CLIPS / VISIBILITY PASS")
    print("CH5 ACTUAL PORTAL / FIVE RESCUES / ORIGINAL SCARAB BOSS / SAVE / RETURN PASS")
    quit()

