extends SceneTree
const Scene=preload("res://scenes/chapter8_preview.tscn")
func _initialize():call_deferred("_test")
func _test():
    DirAccess.remove_absolute(ProjectSettings.globalize_path("user://chapter8_preview.cfg"))
    var scene=Scene.instantiate()
    root.add_child(scene)
    current_scene=scene
    await process_frame
    assert(scene.loaded_models.size()==25,str(scene.loaded_models.keys()))
    assert(scene.actors.size()==6)
    for a in scene.actors:
        assert(a.player_anim!=null)
        assert(a.player_anim.get_animation_list().size()>=18)
    assert(scene.player.visual!=null)
    assert(scene.guards.size()==5)
    assert(scene.player.get_meta("hero_name")=="John")
    assert(scene.boss.model!=null and scene.boss.anim.get_animation_list().size()>=76)
    assert(not scene.boss.unlocked)
    assert(not scene.boss.receive_hit())
    for guard in scene.guards:
        scene.player.position=guard.body.position+Vector3(.1,0,.1)
        for i in range(3):
            scene.attack_timer=0
            scene.attack()
        assert(guard.id in scene.defeated)
        for a in scene.actors:
            if str(a.name)==guard.id:
                scene.player.position=a.position+Vector3(.1,0,.1)
                scene.interact()
        assert(guard.id in scene.freed)
    assert(scene.boss.unlocked and scene.freed.size()==5)
    assert(scene.boss_bar.visible and scene.boss_bar.value==18)
    scene.quest.load_data({"state":"available","collected":[]})
    for c in scene.candy_nodes.values():c.show()
    scene.player.position=scene.actors[-1].position+Vector3(.1,0,.1)
    scene.interact()
    assert(scene.quest.state=="active")
    for id in scene.candy_nodes:
        scene.player.position=scene.candy_nodes[id].position+Vector3(.1,0,.1)
        scene.interact()
        assert(id in scene.quest.collected)
    assert(scene.quest.collected.size()==3)
    scene.player.position=scene.actors[-1].position+Vector3(.1,0,.1)
    scene.interact()
    assert(scene.quest.state=="completed")
    # Verify a telegraphed attack, the second phase, victory and portal.
    scene.player.position=scene.boss.position+Vector3(0,0,2.4)
    scene.boss.cooldown=0
    scene.boss.tick(.01,scene.player)
    assert(scene.boss.state=="windup" and scene.boss.telegraph.visible)
    var initial_life:int=scene.life
    scene.boss.tick(1.2,scene.player)
    assert(scene.life==initial_life-1)
    assert(not scene.boss.telegraph.visible)
    for i in range(9):
        scene.attack_timer=0
        scene.attack()
    assert(scene.boss.phase==2 and scene.boss.hp==9)
    for i in range(9):
        scene.attack_timer=0
        scene.attack()
    assert(scene.boss_defeated and scene.boss.defeated and scene.portal.visible)
    scene.player.position=scene.portal.position+Vector3(.1,0,.1)
    scene.interact()
    assert(scene.chapter_complete)
    scene._save_quest()
    scene.quest.changed.disconnect(scene._quest_changed)
    scene.quest.load_data({})
    scene.boss_defeated=false
    scene.chapter_complete=false
    scene._load_quest()
    assert(scene.quest.state=="completed" and scene.quest.collected.size()==3)
    assert(scene.boss_defeated and scene.chapter_complete and scene.freed.size()==5)
    print("CH8 BOSS PASS 76+ CLIPS / 5 RESCUES / 2 PHASES / VICTORY / PORTAL / SAVE")
    print("CH8 PREVIEW PASS 25 GLB / SIX ACTORS / QUEST / SAVE")
    quit()
