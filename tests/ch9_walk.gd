extends SceneTree
# Optional end-to-end physical movement. Run --fixed-fps 60 with a fresh XDG_DATA_HOME.
# No teleport, no prior quest, no XP bonus from previous rescues in this chapter.
const Level=preload("res://scenes/chapter9.tscn")
var scene
func _initialize():
    var home:=OS.get_environment("XDG_DATA_HOME")
    if home.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(home+"/") or FileAccess.file_exists("user://chapter1.cfg") or FileAccess.file_exists("user://chapter9.cfg"):
        push_error("Use an isolated, empty XDG_DATA_HOME")
        quit(1)
        return
    OS.set_environment("CHK_SKIP_FILMS","0")
    call_deferred("_run")

func _enable(action:String,held:bool):
    if held and not Input.is_action_pressed(action):Input.action_press(action)
    if not held and Input.is_action_pressed(action):Input.action_release(action)

func _steer(goal:Vector3):
    var gap:Vector3=goal-scene.player.position
    var dx:float=gap.x-scene.player.velocity.x*absf(scene.player.velocity.x)/49.
    var dz:float=gap.z-scene.player.velocity.z*absf(scene.player.velocity.z)/49.
    _enable("move_back",dz>.17)
    _enable("move_forward",dz<-.17)
    _enable("move_right",dx>.17)
    _enable("move_left",dx<-.17)
    _enable("sprint",gap.length()>4.)

func _goto(pos:Vector3):
    for frame in range(1280):
        if scene.player.position.distance_to(pos)<.80:return
        _steer(pos)
        await physics_frame
    print("Blocked en route to ",pos," from ",scene.player.position)
    quit(1)
    assert(false)


func _stop():
    for action in ["move_left","move_right","move_back","move_forward","sprint"]:_enable(action,false)

func _skip(kind:String):
    assert(scene.film.active and scene.film.kind==kind,"Expected "+kind)
    scene.film.step(.28)
    scene.film.skip()

func _rescue(i:int):
    var a=scene.actors[i]
    var z:float=a.position.z
    await _goto(Vector3(0,0,z))
    for frame in range(540):
        if a.name in scene.freed:break
        if a.name in scene.defeated:
            _steer(a.position)
            if scene._nearest()==a:scene.interact()
        else:
            var guard=scene.guards[i].body
            _steer(guard.position)
            if not scene._near_guard().is_empty():scene.attack()
        await physics_frame
    print("Rescue ",a.name," at ",scene.player.position," XP ",scene.xp)
    assert(a.name in scene.freed)
    _skip("rescue")
    await _goto(Vector3(0,0,z))

func _gift(index:int):
    var gift=scene.candy_nodes.values()[index]
    await _goto(gift.position)
    assert(scene._nearest()==gift)
    scene.interact()
    assert(not gift.visible and scene.quest.collected.size()==index+1)
    print("Collected gift ",index+1," at ",scene.player.position," / gift position ",gift.position)

func _santa():
    await _goto(Vector3(0,0,55))
    await _goto(Vector3(-14.63,0,55))
    assert(scene._nearest()==scene.actors.back())
    _stop()
    scene.interact()
    print("Santa says ",scene.film.subtitle.text)
    _skip("quest")
    if scene.quest.state=="completed":
        assert(scene.departure_active)
        for i in range(460):
            if not scene.departure_active:break
            await process_frame
        assert(not scene.departure_active and scene.player.is_physics_processing())
        print("Sleigh departed at ",scene.sleigh.position)
    await _goto(Vector3(0,0,55))

func _run():
    var cfg:=ConfigFile.new()
    cfg.set_value("chapter","index",7)
    cfg.set_value("chapter","finished",true)
    cfg.set_value("chapter","defeated",true)
    cfg.set_value("chapter","world_states",{"8":{"finished":true}})
    cfg.set_value("chapter","xp",4740)
    assert(cfg.save("user://chapter1.cfg")==OK)
    var save:=ConfigFile.new()
    save.set_value("campaign","active",true)
    assert(save.save("user://chapter9.cfg")==OK)
    scene=Level.instantiate()
    root.add_child(scene)
    current_scene=scene
    await physics_frame
    _skip("intro")
    await _santa()
    assert(scene.quest.state=="active")
    for i in [2,3,4]:await _rescue(i)
    await _goto(Vector3(0,0,14))
    await _gift(0)
    await _goto(Vector3(0,0,14))
    for i in [1,0]:await _rescue(i)
    assert(scene.boss.unlocked)
    await _goto(Vector3(0,0,-23))
    await _goto(Vector3(27,0,-23))
    await _gift(1)
    await _goto(Vector3(27,0,-23))
    await _goto(Vector3(0,0,-23))
    await _goto(Vector3(0,0,-34))
    for frame in range(1200):
        if scene.boss_defeated:break
        _steer(scene.boss.position)
        if scene.boss.in_range(scene.player.position):scene.attack()
        await physics_frame
    assert(scene.boss_defeated and scene.portal.opened)
    print("Bear defeated at ",scene.player.position)
    await _goto(Vector3(0,0,-53))
    await _gift(2)
    await _goto(Vector3(0,0,-53))
    await _santa()
    assert(scene.quest.state=="completed" and scene.life>0 and scene.xp==5240)
    for frame in range(1300):
        if scene.film.active:break
        _steer(Vector3(0,0,-69))
        await physics_frame
    _stop()
    print("Portal reached at ",scene.player.position)
    _skip("outro")
    for frame in range(60):
        await process_frame
        if current_scene and current_scene.scene_file_path=="res://scenes/chapter10.tscn":
            scene=current_scene
            _skip("intro")
            assert(scene.xp==5240)
            print("CH9 WALK PASS • 5 rescues, 3 gifts, Santa, sleigh, bear, portal to 10 without teleporting")
            quit()
            return
    quit(1)
    assert(false,"Transition to CH10 failed")
