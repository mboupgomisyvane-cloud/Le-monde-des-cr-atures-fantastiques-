extends SceneTree
const Campaign=preload("res://scripts/late_campaign.gd")
const SAVE="user://chapter1.cfg"
func _initialize():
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
    old.set_value("john","position",Vector3(9,0,-52))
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
    assert(a._nearest()==a.portal)
    a.interact()
    a.interact()
    watch(a,"outro")
    var b=await arrive(9)
    watch(b,"intro")
    assert(b.player.is_physics_processing() and b.xp==4740 and b.actors.size()==6)
    b.player.position=b.portal.position+Vector3(0,0,1.8)
    b.interact()
    assert(not b.leaving and not b.portal.opened)
    print("MIGRATED CH8 4740 XP / BUTTON / OUTRO / CH9 INTRO / LOCK PASS")
    b.player.position=b.actors[-1].position+Vector3(.4,.1,1.2)
    b.interact()
    watch(b,"quest")
    assert(b.quest.state=="active")
    b.interact()
    assert(b.film.active and b.film.subtitle.text.contains("atelier"))
    b.film.skip()
    for id in b.candy_nodes:
        b.player.position=b.candy_nodes[id].position+Vector3(.4,.1,.4)
        b.interact()
        assert(id in b.quest.collected)
    b.player.position=b.actors[-1].position+Vector3(.4,.1,1.2)
    b.interact()
    assert(b.film.active and b.quest.state=="completed")
    b.film.skip()
    assert(b.departure_active)
    for i in 500:
        await process_frame
        if not b.departure_active:break
    assert(not b.departure_active and b.player.is_physics_processing())
    for g in b.guards:
        b.player.position=g.body.position+Vector3(.4,.1,.4)
        for hit in 24:
            if g.hp<=0:break
            b.attack_timer=0
            b.attack()
        assert(g.id in b.defeated)
        for animal in b.actors:
            if str(animal.name)!=g.id:continue
            b.player.position=animal.position+Vector3(.45,.1,.45)
            b.interact()
            assert(g.id in b.freed)
            assert(b.film.active and b.film.kind=="rescue")
            b.film.skip()
    assert(b.freed.size()==5 and b.boss.unlocked and b.xp==5240)
    b.player.position=b.boss.position+Vector3(.1,0,2.4)
    for hit in 30:
        if b.boss.defeated:break
        b.attack_timer=0
        b.attack()
    assert(b.boss_defeated and b.portal.opened)
    print("CH9 SANTA / GIFTS / SLEIGH / 5 RESCUES / BEAR PASS")
    b.player.position=b.portal.position+Vector3(.1,0,2)
    b._check_portals()
    b.player.position=b.portal.position+Vector3(.1,0,-.35)
    b._check_portals()
    watch(b,"outro")
    var c=await arrive(10)
    watch(c,"intro")
    assert(c.xp==5240)
    c.player.position=c.return_portal.position+Vector3(.1,0,-1.7)
    c.interact()
    b=await arrive(9)
    assert(b.freed.size()==5 and b.boss_defeated and b.quest.state=="completed" and not b.film.active)
    b.player.position=b.return_portal.position+Vector3(.1,0,-2)
    b.interact()
    a=await arrive(8)
    assert(a.quest.state=="completed" and a.chapter_complete and not a.film.active)
    a.player.position=a.portal.position+Vector3(.1,0,2)
    a._check_portals()
    a.player.position=a.portal.position+Vector3(.1,0,-.35)
    a._check_portals()
    b=await arrive(9)
    assert(not b.film.active and b.xp==5240)
    assert(cfg.load(SAVE)==OK and cfg.get_value("chapter","world_states")["7"]["lever"])
    b._leave()
    for i in 60:
        await process_frame
        if current_scene and current_scene.scene_file_path=="res://scenes/menu.tscn":break
    current_scene._continue_game()
    b=await arrive(9)
    assert(not b.film.active and b.xp==5240)
    print("CH8 > 9 > 10 > 9 > 8 > 9 / MENU CONTINUE / XP AND QUESTS PASS")
    quit()
