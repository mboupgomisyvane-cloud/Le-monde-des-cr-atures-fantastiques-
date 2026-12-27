extends SceneTree
# Rendering integration test: compare actual pixels with/without each imported
# original, using a camera above the playable bridge, in the real Chapter 2.
const Models=preload("res://scripts/model_assets.gd")
const SPECIES=["hippopotame","tortue","serpent","baleine"]
var output: String
var failed:=false

func _initialize() -> void:
    call_deferred("_test")

func _capture() -> Image:
    await process_frame
    await RenderingServer.frame_post_draw
    await process_frame
    await RenderingServer.frame_post_draw
    return root.get_texture().get_image()

func _pixel_count(before: Image, after: Image, center: Vector2) -> int:
    var count:=0
    var w:=before.get_width()
    var h:=before.get_height()
    if w<100 or h<100 or after.get_width()!=w or after.get_height()!=h: return 0
    var p:=center
    var xmin:=clampi(int(p.x-w*.36),0,w-1)
    var xmax:=clampi(int(p.x+w*.36),0,w-1)
    var ymin:=clampi(int(p.y-h*.39),0,h-1)
    var ymax:=clampi(int(p.y+h*.39),0,h-1)
    for yy in range(ymin,ymax,2):
        for xx in range(xmin,xmax,2):
            var a:=before.get_pixel(xx,yy)
            var b:=after.get_pixel(xx,yy)
            if maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b)))>.105:
                count+=4
    return count

func _capture_pair(scene: Node3D, cam: Camera3D, animal: Node3D, rescued: bool, saved_z: float, side: float) -> void:
    var model:Node3D=animal.get_meta("model")
    var label:Label3D=animal.get_meta("label")
    var height:float=animal.get_meta("animal_height")
    # Keep the camera over the accessible terrace, never beyond the railing.
    if rescued:
        cam.position=Vector3(side*8.15,8.9,saved_z+3.3)
    else:
        cam.position=Vector3(side*2.7,8.0,saved_z+9.0)
    scene._animate_rescues(0.0)
    var target:=model.global_position+Vector3(0,height*.55,0)
    cam.look_at(target,Vector3.UP)
    if not model.is_visible_in_tree():
        push_error("Model remains hidden at the viewpoint: "+str(animal.name))
        failed=true
    model.show()
    label.hide()
    var image_with:Image=await _capture()
    var center:=cam.unproject_position(target)
    model.hide()
    var without:Image=await _capture()
    model.show()
    label.show()
    var pixels:=_pixel_count(image_with,without,center)
    var phase:="libere" if rescued else "captif"
    image_with.save_png(output+"/"+str(animal.get_meta("species"))+"-"+phase+".png")
    print("AQUATIC PIXELS ",animal.get_meta("species")," ",phase," ",pixels," bounds ",Models.mesh_bounds(model))
    if pixels<650:
        push_error("Original not visibly rendered: "+str(animal.name)+" "+phase+" ("+str(pixels)+" pixels)")
        failed=true

func _test() -> void:
    output=OS.get_environment("AQUATIC_QA_DIR")
    if output.is_empty(): output="user://aquatic-proof"
    DirAccess.make_dir_recursive_absolute(output)
    root.size=Vector2i(960,540)
    var updater=root.get_node("Updater")
    updater.resume_game=false
    var scene=load("res://scenes/main.tscn").instantiate()
    scene.chapter=2
    root.add_child(scene)
    current_scene=scene
    await process_frame
    scene.process_mode=Node.PROCESS_MODE_DISABLED
    for child in scene.get_children():
        if child is CanvasLayer: child.hide()
    var water:MeshInstance3D=scene.world_root.get_node("RiviereEternelle")
    water.material_override.set_shader_parameter("test_time",1.25)
    var cam:=Camera3D.new()
    cam.fov=65.0
    scene.add_child(cam)
    cam.make_current()
    var count:=0
    for animal in scene.creatures:
        var species:=String(animal.get_meta("species"))
        if not species in SPECIES: continue
        var model:Node3D=animal.get_meta("model")
        if model.name!="ModeleGLB":
            if OS.get_environment("REQUIRE_CHAPTER_ASSETS")=="1":
                push_error("Missing original "+species)
                failed=true
            continue
        count+=1
        var position_before:Vector3=animal.position
        var side:=signf(position_before.x)
        scene.player.position=Vector3(side*3.0,5.0,position_before.z+4.0)
        var hero_visual:Node=scene.player.get_node_or_null("ModeleGLB")
        if hero_visual!=null: hero_visual.hide()
        # Models normally animate; freeze at a nonzero pose for reproducible A/B
        # comparison. Normalisation remains external to animation targets.
        var anim:=Models.animation_player(model)
        if anim!=null:
            anim.advance(.35)
        await _capture_pair(scene,cam,animal,false,position_before.z,side)
        scene.rescued.append(String(animal.get_meta("id")))
        animal.get_node("Sceau").hide()
        scene._start_wildlife(animal)
        var brain=scene.wildlife.back()
        brain._refresh_animation(true)
        if anim!=null: anim.advance(.35)
        scene.player.position=Vector3(side*7.0,5.0,position_before.z+2.0)
        await _capture_pair(scene,cam,animal,true,position_before.z,side)
    if OS.get_environment("REQUIRE_CHAPTER_ASSETS")=="1" and count!=4: failed=true
    if count==0: failed=true
    if failed:
        quit(1)
    else:
        print("AQUATIC VISUAL RENDER PASS ",count," ORIGINAL MODELS, BEFORE AND AFTER RESCUE")
        quit()
