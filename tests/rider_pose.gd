extends SceneTree
const Models=preload("res://scripts/model_assets.gd")
const Player=preload("res://scripts/player.gd")
const Horse=preload("res://scripts/player_horse.gd")
func _initialize()->void:call_deferred("_test")
func bone(rig:Skeleton3D,name:String)->Vector3:
    return rig.to_global(rig.get_bone_global_pose(rig.find_bone(name)).origin)
func _test()->void:
    var scene:=Node3D.new()
    root.add_child(scene)
    var floor:=StaticBody3D.new()
    scene.add_child(floor)
    var col:=CollisionShape3D.new()
    var box:=BoxShape3D.new()
    box.size=Vector3(30,.4,30)
    floor.add_child(col)
    col.shape=box
    col.position.y=-.2
    var horse=Horse.new()
    scene.add_child(horse)
    if ResourceLoader.exists(Horse.PATH):
        horse.configure()
    else:
        assert(OS.get_environment("LOCAL_RIDER_PROXY")=="1","Real original horse must be present in release QA")
        horse.model=Node3D.new()
        horse.add_child(horse.model)
        horse.saddle_frame=Node3D.new()
        horse.add_child(horse.saddle_frame)
        horse.saddle_frame.position=Vector3(0,1.52,0)
        horse.set_meta("horse_mount",true)
        for side in ["L","R"]:
            var sign_side:float=-1.0 if side=="L" else 1.0
            horse._rider_marker("hand_target_"+side,Vector3(sign_side*.23,.31,-.42))
            horse._rider_marker("foot_target_"+side,Vector3(sign_side*.48,-.59,-.13))
            horse._rider_marker("knee_target_"+side,Vector3(sign_side*.52,-.26,-.46))
        horse._make_tack()
    var hero:=CharacterBody3D.new()
    hero.set_script(Player)
    scene.add_child(hero)
    hero.set_physics_process(false)
    hero.position=Vector3(-1.6,.02,0)
    var model:=Models.attach(hero,Models.PLAYER,1.8)
    var pivot:=Node3D.new()
    hero.add_child(pivot)
    var arm:=SpringArm3D.new()
    arm.name="CameraArm"
    pivot.add_child(arm)
    hero.configure_model(model,null,null,pivot)
    assert(hero.motion_ready)
    var rig:Skeleton3D=hero.skeleton
    var before:Vector3=hero.visual.global_position
    hero.enter_vehicle(horse)
    assert(hero.mount_remaining>.8 and hero.mount_clip.ends_with("mount_left"))
    assert(hero.visual.global_position.distance_to(before)<.05)
    hero._vehicle_pose(.43,Vector2.ZERO)
    assert(hero.mount_remaining>0.0 and hero.visual.global_position.y>before.y+.10)
    hero._vehicle_pose(.55,Vector2.ZERO)
    assert(hero.mount_remaining<=0.0 and hero.grip_ik.size()==2 and hero.leg_ik.size()==2)
    for i in 12:
        hero._vehicle_pose(.016,Vector2.ZERO)
        await process_frame
    for ik in hero.grip_ik:ik.start(true)
    for ik in hero.leg_ik:ik.start(true)
    rig.force_update_all_bone_transforms()
    for side in ["L","R"]:
        var foot:Node3D=horse.get_meta("foot_target_"+side)
        var hand:Node3D=horse.get_meta("hand_target_"+side)
        var foot_gap:=bone(rig,"Foot_"+side).distance_to(foot.global_position)
        var hand_gap:=bone(rig,"Hand_"+side).distance_to(hand.global_position)
        print("RIDER CONTACT ",side," foot=",foot_gap," hand=",hand_gap)
        assert(foot_gap<.13 and hand_gap<.13,"Rider contacts must be within reach")
    assert(bone(rig,"Foot_L").distance_to(bone(rig,"Foot_R"))>.55)
    assert(bone(rig,"Hips").distance_to(horse.rider_seat())<.14)
    for gait in ["walk","trot","gallop"]:
        horse.gait=gait
        horse.speed=2.0 if gait=="walk" else (5.0 if gait=="trot" else 9.0)
        hero._vehicle_pose(.016,Vector2.ZERO)
        assert(hero.anim.current_animation==hero.motion.path("ride_"+gait))
    horse.jumping=true
    horse.jump_time=.44
    hero._vehicle_pose(.016,Vector2.ZERO)
    assert(hero.anim.current_animation==hero.motion.path("ride_jump"))
    horse.jumping=false
    hero.leave_vehicle(Vector3(-1.7,.05,0))
    assert(hero.dismount_remaining>.7 and hero.leg_ik.is_empty() and hero.grip_ik.is_empty())
    for i in 50:
        hero._dismount_pose(1.0/60)
        await physics_frame
    assert(hero.dismount_remaining<=0.0 and hero.visual.position.length()<.005 and hero.collision_layer==1)
    print("RIDER POSE PASS / MOUNT ARC / FOUR CONTACTS / WALK TROT GALLOP JUMP / SAFE DISMOUNT")
    quit()
