extends SceneTree
# Optional end-to-end physical movement. Run --fixed-fps 60 with a fresh XDG_DATA_HOME.
# No teleport, no prior quest, no XP bonus from previous rescues in this chapter.
const Level=preload("res://scenes/chapter10.tscn")
var scene
func _initialize():
    var home:=OS.get_environment("XDG_DATA_HOME")
    if home.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(home+"/") or FileAccess.file_exists("user://chapter1.cfg") or FileAccess.file_exists("user://chapter10.cfg"):
        push_error("Use an isolated, empty XDG_DATA_HOME")
        quit(1)
        return
    OS.set_environment("CHK_SKIP_FILMS","1")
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
    for frame in range(430):
        if scene.player.position.distance_to(pos)<1.:return
        _steer(pos)
        await physics_frame
    print("Blocked en route to ",pos," from ",scene.player.position)
    quit(1)
    assert(false)

func _run():
    var cfg:=ConfigFile.new()
    cfg.set_value("chapter","index",7)
    cfg.set_value("chapter","finished",true)
    cfg.set_value("chapter","defeated",true)
    cfg.set_value("chapter","world_states",{"9":{"finished":true},"8":{"finished":true}})
    cfg.set_value("chapter","xp",5240)
    assert(cfg.save("user://chapter1.cfg")==OK)
    scene=Level.instantiate()
    root.add_child(scene)
    current_scene=scene
    await physics_frame
    for i in [0,1,4,2,3]:
        var a=scene.actors[i]
        await _goto(Vector3(0,0,a.position.z-1.6 if i==3 else a.position.z))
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
        await _goto(Vector3(0,0,a.position.z-1.6 if i==3 else a.position.z))
    assert(scene.boss.unlocked)
    await _goto(Vector3(0,0,-34))
    for frame in range(2600):
        if scene.chapter_complete:break
        _steer(scene.boss.position)
        if scene.boss.in_range(scene.player.position):scene.attack()
        await physics_frame
    assert(scene.chapter_complete and scene.boss_defeated and scene.stage==2)
    assert(scene.quest.state=="available" and scene.life>0 and scene.xp==5740)
    print("CH10 WALK PASS • 5 rescues, no side quest, 3 encounters without teleporting")
    quit()
