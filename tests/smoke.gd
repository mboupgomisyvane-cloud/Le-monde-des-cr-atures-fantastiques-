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
    var controls = scene.mobile_controls
    assert(controls.control_count() == 4)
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
    print("FOUR TOUCH CONTROLS / MULTITOUCH / WALK / SPRINT / CROUCH / JUMP PASS")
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
    scene._auto_interact()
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
