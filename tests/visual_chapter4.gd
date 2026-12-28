extends SceneTree
# Original-model pixel visibility checks in the actual Chapter 4 level.
const Models=preload("res://scripts/model_assets.gd")
var folder: String

func _initialize() -> void:
    call_deferred("_test")

func _capture() -> Image:
    await process_frame
    await RenderingServer.frame_post_draw
    await process_frame
    await RenderingServer.frame_post_draw
    return root.get_texture().get_image()

func _pixels(a: Image,b: Image) -> int:
    if a.get_width()!=b.get_width() or a.get_height()!=b.get_height(): return 0
    var count:=0
    for y in range(0,a.get_height(),2):
        for x in range(0,a.get_width(),2):
            var c:=a.get_pixel(x,y)
            var d:=b.get_pixel(x,y)
            if maxf(absf(c.r-d.r),maxf(absf(c.g-d.g),absf(c.b-d.b)))>.09: count+=4
    return count

func _test() -> void:
    folder=OS.get_environment("CH4_QA_DIR")
    if folder.is_empty(): folder="user://chapter4-proof"
    DirAccess.make_dir_recursive_absolute(folder)
    root.size=Vector2i(960,540)
    var scene=load("res://scenes/main.tscn").instantiate()
    scene.chapter=4
    root.get_node("Updater").resume_game=false
    root.add_child(scene)
    current_scene=scene
    await process_frame
    scene.process_mode=Node.PROCESS_MODE_DISABLED
    for child in scene.get_children():
        if child is CanvasLayer: child.hide()
    scene.player.hide()
    var cam:=Camera3D.new()
    cam.fov=65
    scene.add_child(cam)
    cam.make_current()
    # Hide guards for close inspection of the original imported models.
    for e in scene.enemies: e.node.hide()
    var targets: Array[Node3D]=[]
    var titles: Array[String]=[]
    for n in scene.creatures:
        targets.append(n.get_meta("model"))
        titles.append(String(n.get_meta("species")))
    for plan in scene.mushrooms:
        targets.append(plan.get_node("ModeleGLB"))
        titles.append("plan-"+str(plan.get_meta("pickup_id")))
    assert(scene.wolf.get_meta("source_glb","")==scene.RAT_BOSS and scene.wolf.name=="Rat guerrier")
    targets.append(scene.wolf.get_node("ModeleGLB"))
    titles.append("rat-guerrier-boss")
    var failures:=0
    for i in range(targets.size()):
        var model:=targets[i]
        if model==null or model.name!="ModeleGLB":
            failures+=1
            continue
        model.show()
        model.get_parent_node_3d().show()
        var owner3d:=model.get_parent_node_3d()
        var label:=owner3d.get_node_or_null("Label3D") as Label3D
        if label!=null: label.hide()
        var bounds:=Models.mesh_bounds(model)
        var focus:=model.global_position+Vector3(0,bounds.size.y*.48,0)
        var distance:=maxf(2.6,maxf(bounds.size.y,maxf(bounds.size.x,bounds.size.z))*1.6)
        cam.position=focus+Vector3(distance*.35,distance*.3,distance)
        cam.look_at(focus)
        var ap:=Models.animation_player(model)
        if ap!=null: ap.advance(.25)
        var with_model:Image=await _capture()
        model.hide()
        var without_model:Image=await _capture()
        model.show()
        with_model.save_png(folder+"/"+titles[i]+".png")
        var pixels:=_pixels(with_model,without_model)
        print("CH4 ORIGINAL PIXELS ",titles[i]," ",pixels)
        if pixels<100:
            failures+=1
            push_error("Model not visibly rendered: "+titles[i])
    for e in scene.enemies: e.node.show()
    var names:=["place-centrale","marche","quartier-residentiel","quartier-des-tours","chateau"]
    var views: Array[Vector3]=[Vector3(10,9,214),Vector3(-38,9,125),Vector3(0,8,40),Vector3(0,13,-37),Vector3(0,14,-140)]
    for i in range(5):
        cam.position=views[i]
        cam.look_at(cam.position+Vector3(0,-3,-30))
        var img:=await _capture()
        img.save_png(folder+"/"+names[i]+".png")
    var vehicle: Node3D=scene.player_car
    var car_focus:=vehicle.global_position+Vector3(0,.8,0)
    cam.position=car_focus+Vector3(5,3.8,-7)
    cam.look_at(car_focus)
    var visible_car:=await _capture()
    vehicle.hide()
    var hidden_car:=await _capture()
    vehicle.show()
    visible_car.save_png(folder+"/voiture-du-joueur.png")
    var vehicle_pixels:=_pixels(visible_car,hidden_car)
    print("CH4 PLAYER VEHICLE PIXELS ",vehicle_pixels)
    if vehicle_pixels<100: failures+=1
    if failures>0 or targets.size()!=9:
        quit(1)
    else:
        print("CHAPTER 4 VISUAL RENDER PASS 5 ANIMALS, 3 PLANS AND ORIGINAL RAT BOSS")
        quit()
