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
    var guard:Dictionary=scene.guards[0]
    scene.player.position=guard.body.position+Vector3(.1,0,.1)
    for i in range(3):
        scene.attack_timer=0
        scene.attack()
    assert(guard.id in scene.defeated)
    scene.player.position=scene.actors[0].position+Vector3(.1,0,.1)
    scene.interact()
    assert(guard.id in scene.freed)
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
    scene._save_quest()
    scene.quest.changed.disconnect(scene._quest_changed)
    scene.quest.load_data({})
    scene._load_quest()
    assert(scene.quest.state=="completed" and scene.quest.collected.size()==3)
    print("CH8 PREVIEW PASS 25 GLB / SIX ACTORS / QUEST / SAVE")
    quit()
