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
    assert(not updater.is_newer("release","1.1.1"))
    var release := {"tag_name": "v1.1.3", "assets": [{"name": "game.apk", "browser_download_url": updater.RELEASE_PREFIX + "v1.1.3/game.apk", "size": 12345678, "digest": "sha256:" + "a".repeat(64)}]}
    var selected: Dictionary = updater.select_release(release, "1.1.2")
    assert(selected.version == "1.1.3" and selected.bytes == 12345678 and selected.digest.length() == 64)
    assert(updater.select_release(release, "1.1.3").is_empty())
    release.assets[0].browser_download_url = "https://example.com/game.apk"
    assert(updater.select_release(release, "1.1.2").is_empty())
    print("UPDATE SELECTION / VERSION / TRUSTED URL / DIGEST PASS")
    var scene = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    current_scene = scene
    await process_frame
    scene._build_touch_controls()
    var controls = scene.mobile_controls
    assert(controls.control_count() == 5)
    assert(controls.on_touch(10, controls.joystick_center, true))
    assert(controls.on_drag(10, controls.joystick_center + Vector2(70, -70)))
    var diagonal: Vector2 = controls.movement_vector()
    assert(diagonal.x > 0.6 and diagonal.y < -0.6 and diagonal.length() <= 1.001)
    assert(controls.on_touch(11, controls.button_centers["sprint"], true))
    assert(controls.held("sprint") and controls.movement_vector().length() > 0.9)
    assert(controls.on_touch(12, controls.button_centers["jump"], true))
    assert(controls.consume_jump() and not controls.consume_jump())
    assert(controls.on_touch(12, controls.button_centers["jump"], false))
    assert(controls.on_touch(11, controls.button_centers["sprint"], false))
    assert(controls.on_touch(10, controls.joystick_center, false))
    assert(controls.movement_vector() == Vector2.ZERO)
    for i in range(20):
        await physics_frame
    assert(scene.player.is_on_floor())
    # Move along the central path, then verify sprint and facing.
    controls.on_touch(20, controls.joystick_center + Vector2(0, -85), true)
    for i in range(25):
        await physics_frame
    var walking_speed: float = Vector2(scene.player.velocity.x, scene.player.velocity.z).length()
    assert(walking_speed > 3.2 and walking_speed <= 4.9)
    controls.on_touch(21, controls.button_centers["sprint"], true)
    for i in range(25):
        await physics_frame
    var running_speed: float = Vector2(scene.player.velocity.x, scene.player.velocity.z).length()
    assert(running_speed > walking_speed + 1.5)
    controls.on_touch(21, controls.button_centers["sprint"], false)
    controls.on_touch(20, controls.joystick_center, false)
    controls.on_touch(22, controls.button_centers["crouch"], true)
    for i in range(30):
        await physics_frame
    assert(scene.player.crouched)
    assert((scene.player.collider.shape as CapsuleShape3D).height < 1.31)
    controls.on_touch(22, controls.button_centers["crouch"], false)
    for i in range(32):
        await physics_frame
    assert(not scene.player.crouched)
    assert((scene.player.collider.shape as CapsuleShape3D).height > 1.7)
    controls.on_touch(23, controls.button_centers["jump"], true)
    for i in range(6):
        await physics_frame
    assert(scene.player.velocity.y > 0.0)
    controls.on_touch(23, controls.button_centers["jump"], false)
    for i in range(80):
        await physics_frame
    assert(scene.player.is_on_floor())
    scene.player.global_position = Vector3(0,0.2,15)
    scene.player.velocity = Vector3.ZERO
    assert(controls.on_touch(24, controls.button_centers["interact"], true))
    assert(controls.consume_interact() and not controls.consume_interact())
    controls.on_touch(24, controls.button_centers["interact"], false)
    print("FIVE TOUCH CONTROLS / MULTITOUCH / WALK / SPRINT / CROUCH / JUMP PASS")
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
    scene._find_target()
    for i in range(10):
        await process_frame
    assert(not scene.quest_started)
    assert(scene.waypoint.visible and scene.waypoint.meters >= 0)
    controls.on_touch(27, controls.button_centers["interact"], true)
    await process_frame
    await process_frame
    controls.on_touch(27, controls.button_centers["interact"], false)
    assert(scene.quest_started)
    if is_instance_valid(scene.golden_cat):
        scene.player.global_position = scene.golden_cat.global_position + Vector3(0.5, 0, 0)
        scene.interact()
        assert(scene.cat_captured)
        assert(not scene.golden_cat.is_in_group("interactables"))
        var save := ConfigFile.new()
        assert(save.load(scene.SAVE_PATH) == OK and save.get_value("chapter", "cat_captured") == true)
        print("CAT CAPTURE / SAVE PASS")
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
    print("MENU / SETTINGS / GUIDANCE / MANUAL INTERACTION / QUEST / BOSS / PORTAL PASS")
    quit()
