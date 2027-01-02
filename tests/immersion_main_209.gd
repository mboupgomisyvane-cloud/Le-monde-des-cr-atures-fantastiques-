extends SceneTree
const Checkpoint=preload("res://scripts/session_checkpoint.gd")
func _initialize()->void:call_deferred("_test")
func _test()->void:
    var updater:=root.get_node("Updater")
    updater.resume_game=false
    assert(change_scene_to_file("res://scenes/main.tscn")==OK)
    await scene_changed
    var c=current_scene
    c.set_process(false)
    c.set_physics_process(false)
    c.player.set_physics_process(false)
    assert(c.chapter==1 and not c.film.active)
    var pos:Vector3=c.player.position+Vector3(.34,.08,-.43)
    c.player.position=pos
    c.player.yaw=.64
    c.player.pitch=-.31
    c.player_hp=maxi(1,c.max_health()-1)
    var hp:int=c.player_hp
    assert(c.save_and_quit())
    var save:=ConfigFile.new()
    assert(save.load("user://chapter1.cfg")==OK and save.get_value("chapter","index")==1)
    assert(save.get_value(Checkpoint.SECTION,"position")==pos)
    assert(save.get_value("chapter","hp")==hp)
    updater.resume_game=true
    assert(change_scene_to_file("res://scenes/menu.tscn")==OK)
    await scene_changed
    assert(change_scene_to_file("res://scenes/main.tscn")==OK)
    await scene_changed
    c=current_scene
    c.set_process(false)
    c.set_physics_process(false)
    c.player.set_physics_process(false)
    assert(c.player.position.distance_to(pos)<.02)
    assert(is_equal_approx(c.player.yaw,.64) and is_equal_approx(c.player.pitch,-.31))
    assert(c.player_hp==hp)
    root.get_node("AudioDirector").stop_all()
    c.queue_free()
    await process_frame
    print("MAIN 209 PASS: exact chapter 1 position / camera / health restored")
    quit()
