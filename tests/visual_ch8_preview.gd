extends SceneTree
const Scene=preload("res://scenes/chapter8_preview.tscn")
func _initialize():call_deferred("_test")
func _test():
    var s=Scene.instantiate()
    root.add_child(s)
    current_scene=s
    await process_frame
    s.player.set_physics_process(false)
    s.set_physics_process(false)
    assert(s.loaded_models.size()==25 and s.actors.size()==6)
    var camera:=Camera3D.new()
    s.add_child(camera)
    camera.fov=65
    camera.current=true
    var views=[
        [Vector3(10,9,65),Vector3(-4,1.3,36)],
        [Vector3(-38,10,14),Vector3(-18,1.3,0)],
        [Vector3(12,6,-34),Vector3(0,4,-60)]
    ]
    var dir:=OS.get_environment("CH8_QA_DIR")
    for i in range(views.size()):
        camera.position=views[i][0]
        camera.look_at(views[i][1])
        for frame in range(3):await process_frame
        await RenderingServer.frame_post_draw
        var img:=root.get_texture().get_image()
        assert(img.get_width()>=640 and img.get_height()>=360)
        var first:=img.get_pixel(10,10)
        var changed:=0
        for x in range(20,img.get_width(),40):
            for y in range(20,img.get_height(),40):
                if img.get_pixel(x,y)!=first:changed+=1
        assert(changed>30,"Blank render")
        assert(img.save_png(dir+"/royaume-%d.png"%(i+1))==OK)
    print("CH8 VISUAL PASS 3 FRAMES")
    quit()
