extends SceneTree
const Models=preload("res://scripts/model_assets.gd")
const Wardrobe=preload("res://scripts/chapter_wardrobe.gd")
func _initialize():
    call_deferred("_capture")
func _capture():
    var scene:=Node3D.new()
    root.add_child(scene)
    var env:=WorldEnvironment.new()
    env.environment=Environment.new()
    env.environment.background_mode=Environment.BG_COLOR
    env.environment.background_color=Color("#323741")
    env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.environment.ambient_light_color=Color("#cfd8eb")
    env.environment.ambient_light_energy=.75
    scene.add_child(env)
    var light:=DirectionalLight3D.new()
    light.light_energy=1.35
    light.rotation_degrees=Vector3(-28,25,0)
    scene.add_child(light)
    var fill:=DirectionalLight3D.new()
    fill.light_energy=.45
    fill.rotation_degrees=Vector3(-20,-45,0)
    scene.add_child(fill)
    for i in range(8):
        var holder:=Node3D.new()
        scene.add_child(holder)
        holder.position=Vector3((i%4-1.5)*1.24,2.1 if i<4 else 0,0)
        var hero:=Models.attach(holder,Models.PLAYER,1.8)
        Wardrobe.apply(hero,i+1)
        var anim:=Models.animation_player(hero)
        anim.play("idle_breath")
        anim.advance(.3)
        anim.pause()
        var label:=Label3D.new()
        label.text="CHAPITRE "+str(i+1)
        label.font_size=42
        label.pixel_size=.0033
        label.position=Vector3(0,-.08,.0)
        label.no_depth_test=true
        holder.add_child(label)
    var cam:=Camera3D.new()
    scene.add_child(cam)
    cam.position=Vector3(0,1.96,9)
    cam.projection=Camera3D.PROJECTION_ORTHOGONAL
    cam.size=4.25
    cam.current=true
    for i in range(20): await process_frame
    await RenderingServer.frame_post_draw
    var path:=OS.get_environment("WARDROBE_CAPTURE")
    if path=="":path="user://wardrobe.png"
    assert(root.get_texture().get_image().save_png(path)==OK)
    print("WARDROBE VISUAL CAPTURE PASS ",path)
    quit()
