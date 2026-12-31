extends SceneTree
const World=preload("res://scripts/ch10_sanctuary.gd")
func _initialize():call_deferred("_run")
func _run():
    var scene:=World.new()
    root.add_child(scene)
    scene.collectible(Vector3(-2,1,55))
    var cam:=Camera3D.new()
    root.add_child(cam)
    cam.current=true
    var folder:=OS.get_environment("CHK_RENDER_DIR")
    if folder.is_empty():quit(1);return
    for shot in [[Vector3(0,3,65),Vector3(-1,1,54)],[Vector3(-6,4,-35),Vector3(0,5,-58)],[Vector3(7,4,20),Vector3(14,1,11)]]:
        cam.position=shot[0]
        cam.look_at(shot[1])
        await process_frame
        await RenderingServer.frame_post_draw
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png(folder+"/ch10-"+str(int(cam.position.z))+".png")
        scene.sunrise(1,true)
    quit()
