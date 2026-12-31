extends SceneTree
const Models=preload("res://scripts/model_assets.gd")
const Player=preload("res://scripts/player.gd")
const Wardrobe=preload("res://scripts/chapter_wardrobe.gd")
const Traffic=preload("res://scripts/city_traffic.gd")

func _initialize() -> void:
    call_deferred("_capture")

func _capture() -> void:
    var scene:=Node3D.new()
    root.add_child(scene)
    var env:=WorldEnvironment.new()
    env.environment=Environment.new()
    env.environment.background_mode=Environment.BG_COLOR
    env.environment.background_color=Color("#35455d")
    env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.environment.ambient_light_color=Color("#cfd8eb")
    env.environment.ambient_light_energy=.75
    scene.add_child(env)
    var light:=DirectionalLight3D.new()
    light.light_energy=1.4
    light.rotation_degrees=Vector3(-36,35,0)
    light.shadow_enabled=true
    scene.add_child(light)
    var floor_mesh:=MeshInstance3D.new()
    var floor_plane:=PlaneMesh.new()
    floor_plane.size=Vector2(12,12)
    floor_mesh.mesh=floor_plane
    scene.add_child(floor_mesh)
    var hero:=CharacterBody3D.new()
    hero.set_script(Player)
    scene.add_child(hero)
    hero.set_physics_process(false)
    var visual:=Models.attach(hero,Models.PLAYER,1.8)
    Wardrobe.apply(visual,1)
    var pivot:=Node3D.new()
    hero.add_child(pivot)
    var arm:=SpringArm3D.new()
    arm.name="CameraArm"
    pivot.add_child(arm)
    hero.configure_model(visual,null,null,pivot)
    assert(hero.motion_ready)
    var cam:=Camera3D.new()
    scene.add_child(cam)
    cam.position=Vector3(3.2,1.8,-5.0)
    cam.look_at(Vector3(0,.92,0))
    cam.projection=Camera3D.PROJECTION_ORTHOGONAL
    cam.size=2.65
    cam.current=true
    var folder:=OS.get_environment("HERO_MOTION_CAPTURE")
    assert(not folder.is_empty())
    DirAccess.make_dir_recursive_absolute(folder)
    var frames:Dictionary={"punch_left":.22,"punch_right":.22,"kick_left":.22,"kick_right":.22,"pickup_right":.34,"scan_left":.80,"run_cycle":.18,"sprint_cycle":.11}
    for action in frames:
        var clip:String=hero.motion.path(action)
        assert(hero.anim.has_animation(clip))
        hero.anim.play(clip,0)
        hero.anim.seek(float(frames[action]),true)
        hero.anim.pause()
        for i in range(3): await process_frame
        await RenderingServer.frame_post_draw
        assert(root.get_texture().get_image().save_png(folder+"/"+String(action)+".png")==OK)
    var traffic:=Traffic.new()
    scene.add_child(traffic)
    traffic.set_physics_process(false)
    var car:CharacterBody3D=traffic.player_car
    car.position=Vector3.ZERO
    hero.position=Vector3(2.4,.1,0)
    Wardrobe.apply(visual,4)
    hero.enter_vehicle(car)
    hero._vehicle_pose(.6,Vector2.ZERO)
    hero.anim.advance(.15)
    for i in range(8):
        hero._vehicle_pose(.016,Vector2.ZERO)
        await process_frame
    cam.position=Vector3(4.5,2.4,-5.0)
    cam.look_at(Vector3(0,.95,0))
    cam.size=5.1
    await RenderingServer.frame_post_draw
    assert(root.get_texture().get_image().save_png(folder+"/driver.png")==OK)
    print("HERO MOTION VISUAL CAPTURE PASS 9 FRAMES")
    quit()
