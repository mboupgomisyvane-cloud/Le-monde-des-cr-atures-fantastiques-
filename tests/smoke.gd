extends SceneTree

func _initialize():
    call_deferred("_test")

func _test():
    var menu = load("res://scenes/menu.tscn").instantiate()
    root.add_child(menu)
    current_scene = menu
    await process_frame
    assert(menu.get_node_or_null("Jouer") is Button)
    assert(menu.get_node_or_null("Continuer") is Button)
    assert(menu.get_node_or_null("Réglages") is Button)
    assert(menu.get_node_or_null("Quitter") is Button)
    menu._settings()
    assert(paused)
    paused = false
    menu.queue_free()
    await process_frame
    var updater = root.get_node("Updater")
    assert(updater.is_newer("1.2.0","1.1.0"))
    assert(not updater.is_newer("1.0.0","1.1.0"))
    assert(not updater.is_newer("1.1.0","1.1.0"))
    var scene = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    current_scene = scene
    await process_frame
    scene._build_touch_controls()
    assert(scene.touch_buttons.size() == 6)
    if OS.get_environment("REQUIRE_CHAPTER_ASSETS") == "1":
        assert(scene.player.has_node("ModeleGLB"))
        assert(scene.wolf.has_node("ModeleGLB"))
        assert(scene.npc.has_node("ModeleGLB"))
        assert(scene.golden_cat != null and scene.golden_cat.has_node("ModeleGLB"))
        for mushroom in scene.mushrooms:
            assert(mushroom.has_node("ModeleGLB"))
        print("FIVE GLB MODELS LOADED")
    assert(not scene.quest_started)
    scene.player.global_position = scene.npc.global_position + Vector3(1,0,0)
    scene.interact()
    assert(scene.quest_started)
    for mushroom in scene.mushrooms.duplicate():
        scene.player.global_position = mushroom.global_position + Vector3(1,0,0)
        scene.interact()
        await process_frame
    assert(scene.mushrooms_found == 2)
    assert(not scene.portal_open)
    for i in range(4):
        scene.player.global_position = scene.wolf.global_position + Vector3(1,0,0)
        scene.attack_cooldown = 0.0
        scene.interact()
    assert(scene.boss_defeated and scene.portal_open)
    scene.player.global_position = scene.portal.global_position + Vector3(1,0,0)
    scene.interact()
    assert(scene.chapter_complete)
    print("MENU / SETTINGS / VERSION COMPARISON / QUEST / BOSS / PORTAL PASS")
    quit()
