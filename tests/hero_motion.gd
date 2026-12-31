extends SceneTree
const Models=preload("res://scripts/model_assets.gd")
const Player=preload("res://scripts/player.gd")
const Motion=preload("res://scripts/hero_motion.gd")
const Vehicle=preload("res://scripts/player_vehicle.gd")
const Traffic=preload("res://scripts/city_traffic.gd")

func _initialize() -> void:
    call_deferred("_test")

func _synthetic_rig(hero: Node3D) -> Node3D:
    var pivot:=Node3D.new()
    hero.add_child(pivot)
    var rig:=Skeleton3D.new()
    rig.name="Skeleton3D"
    pivot.add_child(rig)
    for bone in Motion.BONES:
        rig.add_bone(bone)
        var idx:=rig.find_bone(bone)
        if idx>0: rig.set_bone_parent(idx,0)
        rig.set_bone_rest(idx,Transform3D(Basis.IDENTITY,Vector3(0,.82 if idx==0 else .12,0)))
    rig.reset_bone_poses()
    var ap:=AnimationPlayer.new()
    pivot.add_child(ap)
    var bank:=AnimationLibrary.new()
    var clip:=Animation.new()
    clip.length=2.0
    bank.add_animation("idle_breath",clip)
    ap.add_animation_library("",bank)
    return pivot

func _test() -> void:
    var stage:=Node3D.new()
    root.add_child(stage)
    var hero:=CharacterBody3D.new()
    hero.set_script(Player)
    stage.add_child(hero)
    hero.set_physics_process(false)
    var original:=OS.get_environment("HERO_MOTION_SYNTHETIC")!="1"
    var visual:=Models.attach(hero,Models.PLAYER,1.8) if original else _synthetic_rig(hero)
    assert(visual!=null)
    var pivot:=Node3D.new()
    hero.add_child(pivot)
    var arm:=SpringArm3D.new()
    arm.name="CameraArm"
    pivot.add_child(arm)
    hero.configure_model(visual,null,null,pivot)
    assert(hero.motion_ready)
    var rig:Skeleton3D=hero.skeleton
    var ap:AnimationPlayer=hero.anim
    if original: assert(rig.get_bone_count()==57)
    assert(ap.has_animation("idle_breath"))
    var unique:Dictionary={}
    var last:=""
    for i in range(24):
        var pick:String=hero.motion.choose_attack(true,false)
        assert(pick!=last,"attack repetition")
        last=pick
        unique[pick]=true
        if i%6==5:
            assert(unique.size()==6)
            unique.clear()
    for i in range(20):
        assert(not String(hero.motion.choose_attack(false,false)).begins_with("kick"))
    var angles:Dictionary={}
    for variant in Motion.ATTACKS:
        var key:String=hero.motion.path(variant)
        assert(ap.has_animation(key))
        var a:=ap.get_animation(key)
        assert(a.get_track_count()>=13 and a.length<=.55)
        ap.play(key)
        ap.advance(.22)
        var pose:Array=[]
        for bone in ["UpperArm_L","UpperArm_R","UpperLeg_L","UpperLeg_R","Spine","Chest"]:
            pose.append(rig.get_bone_pose_rotation(rig.find_bone(bone)))
        angles[variant]=pose
    assert(angles["punch_right"]!=angles["punch_left"])
    assert(angles["kick_right"]!=angles["kick_left"])
    assert(angles["hook_right"]!=angles["punch_right"])
    for gait in ["walk_cycle","run_cycle","sprint_cycle","crouch_cycle"]:
        assert(ap.has_animation(hero.motion.path(gait)))
    if original:
        for variant in ["kick_left","kick_right","pickup_left","pickup_right","check_ground"]:
            ap.play(hero.motion.path(variant),0)
            ap.seek(.22 if variant.begins_with("kick") else .33,true)
            rig.force_update_all_bone_transforms()
            var l:=rig.to_global(rig.get_bone_global_pose(rig.find_bone("Foot_L")).origin).y
            var r:=rig.to_global(rig.get_bone_global_pose(rig.find_bone("Foot_R")).origin).y
            assert(minf(l,r)>-.02,variant+" foot penetrated ground")

    for side in ["right","left"]:
        for name in ["pickup_","reach_","mount_","dismount_"]:
            assert(ap.has_animation(hero.motion.path(name+side)))
    var idles:Dictionary={}
    for i in range(6):
        var v:String=hero.motion.choose_idle()
        assert(not idles.has(v))
        idles[v]=true
        var clip:String=hero.motion.path(v)
        assert(ap.has_animation(clip))
        ap.play(clip)
        ap.advance(.85)
        if v.begins_with("scan"):
            var idx:=rig.find_bone("Head")
            if idx>=0: assert(absf(rig.get_bone_pose_rotation(idx).dot(hero.motion.base_rot["Head"]))<.999)
    hero.play_interaction("pickup",hero.global_position+Vector3(0,0,1))
    assert(hero.interaction_motion>0 and hero.interaction_clip.contains("pickup"))
    hero.play_attack(hero.global_position+Vector3(0,0,1))
    assert(hero.attack_motion>0 and hero.interaction_motion==0)
    # Actual vehicle controller, preserving layer/occupancy and showing a posed rider.
    var traffic:=Traffic.new()
    stage.add_child(traffic)
    traffic.set_physics_process(false)
    var car:CharacterBody3D=traffic.player_car
    car.position=Vector3(3,0,0)
    assert(car.has_meta("steering_visual") and car.has_meta("hand_target_L") and car.has_meta("hand_target_R"))
    hero.enter_vehicle(car)
    assert(hero.is_driving() and hero.visual.visible and hero.collision_layer==0)
    hero._vehicle_pose(.50,Vector2.ZERO)
    ap.advance(.1)
    assert(ap.current_animation==hero.motion.path("drive_center"))
    if original:
        assert(hero.grip_ik.size()==2)
        for ik in hero.grip_ik: assert(ik.is_running())
        for frame in range(5):
            hero._vehicle_pose(.016,Vector2.ZERO)
            await process_frame
        # The one-shot solve exercises the real chain even under the headless renderer.
        for ik in hero.grip_ik: ik.start(true)
        rig.force_update_all_bone_transforms()
        for hand in ["L","R"]:
            var marker:Node3D=car.get_meta("hand_target_"+String(hand))
            var pos:=rig.to_global(rig.get_bone_global_pose(rig.find_bone("Hand_"+String(hand))).origin)
            print("DRIVER GRIP ",hand,": ",pos.distance_to(marker.global_position))
            assert(pos.distance_to(marker.global_position)<.055)
        for ik in hero.grip_ik: ik.start()
    car.steering=.9
    hero._vehicle_pose(.10,Vector2(1,0))
    assert(ap.current_animation==hero.motion.path("drive_right"))
    hero.leave_vehicle(Vector3(5,0,0))
    assert(hero.grip_ik.is_empty())
    assert(not hero.is_driving() and hero.visual.visible and hero.visual.position.length()<.001)
    assert(hero.interaction_clip.contains("exit_car"))
    print("HERO MOTION PASS / SIX STRIKES / SIX IDLES / PICKUP / SEATED DRIVER / DISMOUNT")
    stage.queue_free()
    await process_frame
    quit()
