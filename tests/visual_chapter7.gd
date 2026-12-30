extends SceneTree
# Render the in-game chapter. For each original GLB, compare identical viewpoints
# with and without its model. Never replace a missing asset with a test mesh.
const Models=preload("res://scripts/model_assets.gd")
var folder:String

func _initialize() -> void:
    call_deferred("_run")

func _capture() -> Image:
    for i in range(2):
        await process_frame
        await RenderingServer.frame_post_draw
    return root.get_texture().get_image()

func _changed(a:Image,b:Image) -> int:
    if a.get_size()!=b.get_size():return 0
    var count:=0
    # Ignore cinematic edges and UI. Sample every other pixel in the subject area.
    for y in range(int(a.get_height()*.12),int(a.get_height()*.88),2):
        for x in range(int(a.get_width()*.2),int(a.get_width()*.8),2):
            var c:=a.get_pixel(x,y)
            var d:=b.get_pixel(x,y)
            if maxf(absf(c.r-d.r),maxf(absf(c.g-d.g),absf(c.b-d.b)))>.09: count+=4
    return count

func _record(frame:Image,title:String) -> void:
    assert(frame!=null and frame.get_width()>=640 and frame.get_height()>=360)
    assert(frame.save_png(folder.path_join(title+".png"))==OK)

func _show(g,cam:Camera3D,actor:Node3D,model:Node3D,clip:String) -> bool:
    var path:String=actor.get_meta("source_glb","")
    if model==null or model.name!="ModeleGLB" or model.get_meta("source_glb","")!=path: return false
    if not path.begins_with("res://assets/glb/CH7-"):return false
    # Invoke regular distance culling with a nearby hero, without forcing any
    # of the displayed GLB meshes to be visible.
    g.player.position=actor.position+Vector3(.65,.12,0)
    g._animate_rescues(.016)
    if not model.is_visible_in_tree():return false
    var ap:=Models.animation_player(model)
    if ap==null or not ap.has_animation(clip):return false
    ap.play(clip,0.0)
    ap.seek(ap.get_animation(clip).length*.35,true)
    ap.advance(0.0)
    var bounds:=Models.mesh_bounds(model)
    var focus:=model.to_global(bounds.get_center())
    var size:=maxf(bounds.size.y,maxf(bounds.size.x,bounds.size.z))
    var distance:=maxf(1.7,size*1.50)
    # Back up to the other side of a column or a wall if one viewpoint is occluded.
    for side in [Vector3(.4,.26,1),Vector3(-.6,.30,.8),Vector3(.4,.24,-1),Vector3(-1,.35,0)]:
        cam.global_position=focus+side*distance
        cam.look_at(focus)
        var with_model:Image=await _capture()
        model.hide()
        var without_model:Image=await _capture()
        model.show()
        var changed:=_changed(with_model,without_model)
        print("CH7 ORIGINAL PIXELS ",path.get_file()," ",changed)
        if changed>=750:
            _record(with_model,path.get_file().get_basename())
            return true
    return false

func _run() -> void:
    folder=OS.get_environment("CH7_QA_DIR")
    if folder.is_empty():folder=ProjectSettings.globalize_path("user://chapter7-proof")
    assert(DirAccess.make_dir_recursive_absolute(folder)==OK)
    root.size=Vector2i(960,540)
    var scene=load("res://scenes/main.tscn").instantiate()
    scene.chapter=7
    root.get_node("Updater").resume_game=false
    root.add_child(scene)
    current_scene=scene
    await process_frame
    assert(scene.chapter==7 and scene.creatures.size()==5 and scene.mushrooms.size()==1)
    scene.process_mode=Node.PROCESS_MODE_DISABLED
    for layer in scene.get_children():
        if layer is CanvasLayer: layer.hide()
    scene.player.hide()
    var cam:=Camera3D.new()
    cam.fov=65
    scene.add_child(cam)
    cam.make_current()
    for label in scene.find_children("*","Label3D",true,false): label.hide()
    cam.global_position=Vector3(0,5,142)
    cam.look_at(Vector3(0,9,95))
    var hall:Image=await _capture()
    _record(hall,"CH7-Hall-Horloge")
    for guard in scene.enemies:guard.node.hide()
    var targets:Array=[]
    for animal in scene.creatures:
        animal.get_node("Sceau").hide()
        targets.append([animal,animal.get_meta("model"),"station_idle"])
    var lever:Node3D=scene.mushrooms[0]
    targets.append([scene.npc,scene.npc.get_node("ModeleGLB"),"quest_wait"])
    targets.append([lever,lever.get_node("ModeleGLB"),"lever_idle"])
    targets.append([scene.wolf,scene.wolf.get_meta("model"),"boss_intro"])
    var passed:Dictionary={}
    for target in targets:
        var visible:bool=await _show(scene,cam,target[0],target[1],target[2])
        if visible:passed[target[0].get_meta("source_glb")]=true
        else:push_error("CH7 not visibly rendered: "+str(target[0].name))
    if passed.size()!=8:
        quit(1)
        return
    var station=scene.builder.station
    assert(not station.train_running)
    # Observe the departure triggered by the actual handover, not a direct start call.
    for actor in [scene.npc,lever,scene.npc]:
        scene.player.position=actor.position+Vector3(.65,.12,0)
        scene.interact()
        if actor==lever:
            assert(scene._side_objective()==scene.npc and not lever.is_in_group("interactables"))
    assert(scene.side_done)
    assert(is_instance_valid(scene.departure_camera) and scene.departure_camera.is_current())
    var red_before:Vector3=station.red_train.global_position
    var before:Vector3=station.special_train.global_position
    for i in range(100):
        scene._station_departure_tick(.02)
        station.tick(.02)
    assert(station.train_running)
    for i in range(60): station.tick(1.0/30.0)
    var after:Vector3=station.special_train.global_position
    assert(before.distance_to(after)>.2)
    cam.global_position=Vector3(13,3,112)
    cam.look_at(after+Vector3.UP*2.0)
    cam.make_current()
    var departure:Image=await _capture()
    station.special_train.hide()
    var empty_track:Image=await _capture()
    station.special_train.show()
    var train_pixels:=_changed(departure,empty_track)
    print("CH7 TRAIN PIXELS ",train_pixels)
    assert(train_pixels>1500,"Special train not rendered at departure")
    _record(departure,"CH7-Depart-Train-Special")
    var red_after:Vector3=station.red_train.global_position
    assert(red_after.x==-26.0 and red_after.z>red_before.z+.2)
    cam.global_position=red_after+Vector3(5.1,3.8,12.0)
    cam.look_at(red_after+Vector3.UP*2.0)
    for label in station.home.find_children("*","Label3D",true,false):
        if label.text=="QUAI  2": label.show()
    var red_departure:Image=await _capture()
    station.red_train.hide()
    var empty_west:Image=await _capture()
    station.red_train.show()
    var red_pixels:=_changed(red_departure,empty_west)
    print("CH7 QUAI 2 TRAIN PIXELS ",red_pixels)
    assert(red_pixels>1500,"Red train not rendered at platform 2")
    _record(red_departure,"CH7-Quai-2-Train-Rouge")
    print("CHAPTER 7 VISUAL RENDER PASS 8 ORIGINAL GLB")
    quit()
