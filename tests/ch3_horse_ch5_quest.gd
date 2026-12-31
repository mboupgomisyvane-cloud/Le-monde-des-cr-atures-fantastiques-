extends SceneTree
const Models=preload("res://scripts/model_assets.gd")
func _initialize() -> void:
    call_deferred("run")
func frames(n: int) -> void:
    for i in range(n): await physics_frame
func near(g,node) -> void:
    g.player.position=node.position+Vector3(.65,.12,0)
    g.player.velocity=Vector3.ZERO
func run() -> void:
    var updater=root.get_node("Updater")
    updater.resume_game=false
    var g=load("res://scenes/main.tscn").instantiate()
    g.chapter=3
    g.highest_chapter=3
    root.add_child(g)
    current_scene=g
    g._build_touch_controls()
    await frames(4)
    var horse=g.player_horse
    var hero=g.player
    var controls=g.mobile_controls
    assert(is_instance_valid(horse) and horse.get_meta("source_glb")==horse.PATH)
    assert(horse.anim!=null and horse.anim.get_animation_list().size()>1)
    assert(g.creatures.size()==5 and horse not in g.creatures)
    hero.position=horse.position+Vector3(1.7,.1,0)
    await frames(3)
    g.interact()
    assert(hero.is_riding() and horse.occupied and hero.visual.visible and hero.collision_layer==0)
    assert(controls.riding and g._interaction_caption()=="DESCENDRE")
    assert(hero.mount_remaining>0.0)
    var parked:Vector3=horse.position
    await frames(60)
    assert(hero.mount_remaining<=0.0 and horse.position.distance_to(parked)<.30)
    assert(hero.leg_ik.size()==2 and hero.grip_ik.size()==2)
    var start:Vector3=horse.position
    controls.on_touch(10,controls.joystick_center+Vector2(0,-85),true)
    await frames(72)
    assert(start.distance_to(horse.position)>2.0 and horse.speed>2.0)
    assert(hero.position.distance_to(horse.position)<.05)
    assert(horse.anim.is_playing())
    g.interact()
    assert(hero.is_riding(),"Cannot dismount at speed")
    assert(controls.control_count()==5)
    var base_y:float=horse.position.y
    controls.on_touch(11,controls.button_centers.jump,true)
    await frames(14)
    assert(horse.jumping and horse.position.y>base_y+.65,"Mounted jump must raise the real collision body")
    assert(hero.position.distance_to(horse.position)<.05)
    controls.on_touch(11,controls.button_centers.jump,false)
    await frames(70)
    controls.on_touch(11,controls.button_centers.crouch,true)
    await frames(50)
    controls.on_touch(10,controls.joystick_center,false)
    controls.on_touch(11,controls.button_centers.crouch,false)
    assert(absf(horse.speed)<.5)
    g.interact()
    assert(not hero.is_driving() and hero.collision_layer==1 and not horse.occupied)
    assert(hero.dismount_remaining>0.0 and hero.visual.visible)
    await frames(50)
    assert(hero.dismount_remaining<=0.0 and hero.visual.position.length()<.05)
    g._save_progress()
    var cfg:=ConfigFile.new()
    assert(cfg.load(g.SAVE_PATH)==OK)
    var saved:Vector3=cfg.get_value("chapter","horse_position")
    assert(saved.distance_to(horse.position)<.05)
    g.queue_free()
    await process_frame
    updater.resume_game=true
    var restored=load("res://scenes/main.tscn").instantiate()
    root.add_child(restored)
    current_scene=restored
    await frames(4)
    assert(restored.chapter==3 and not restored.player.is_driving())
    assert(restored.player_horse.position.distance_to(saved)<.05)
    print("CH3 ORIGINAL HORSE / RIDER / MOVEMENT / BRAKE / DISMOUNT / SAVE PASS")
    restored.queue_free()
    await process_frame
    # Same save schema that exists on a phone with 1.4.5.
    cfg=ConfigFile.new()
    cfg.set_value("chapter","schema",3)
    cfg.set_value("chapter","index",5)
    cfg.set_value("chapter","highest",5)
    cfg.set_value("chapter","xp",2340)
    cfg.set_value("chapter","world_states",{"5":{"quest":false,"collected":[],"side_done":false}})
    assert(cfg.save("user://chapter1.cfg")==OK)
    var ch5=load("res://scenes/main.tscn").instantiate()
    root.add_child(ch5)
    current_scene=ch5
    await frames(4)
    assert(ch5.chapter==5 and not is_instance_valid(ch5.player_horse) and ch5.creatures.size()==5)
    assert(ch5.npc.get_meta("source_glb")==ch5.CH5_GUIDE and Models.animation_player(ch5.npc)!=null)
    assert(ch5.mushrooms.size()==1)
    var key=ch5.mushrooms[0]
    assert(key.get_meta("source_glb")==ch5.CH5_KEY and Models.animation_player(key)!=null)
    assert(ch5._side_objective()==ch5.npc)
    near(ch5,key)
    ch5.interact()
    assert(ch5.collected.is_empty())
    near(ch5,ch5.npc)
    ch5.interact()
    assert(ch5.quest_started and ch5._side_objective()==key)
    near(ch5,key)
    ch5.interact()
    assert(ch5.collected.size()==1 and not key.visible and ch5._side_objective()==ch5.npc)
    near(ch5,ch5.npc)
    ch5.interact()
    assert(ch5.side_done and ch5.xp==2440 and ch5._side_objective()==null)
    ch5.interact()
    assert(ch5.xp==2440)
    ch5.queue_free()
    await process_frame
    var resumed=load("res://scenes/main.tscn").instantiate()
    root.add_child(resumed)
    current_scene=resumed
    await frames(3)
    assert(resumed.side_done and resumed.quest_started and not resumed.mushrooms[0].visible and resumed.xp==2440)
    print("CH5 ORIGINAL GUIDE / KEY / QUEST / REWARD ONCE / SAVE PASS")
    quit()
