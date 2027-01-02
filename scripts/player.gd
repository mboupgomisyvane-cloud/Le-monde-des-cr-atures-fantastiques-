extends CharacterBody3D

const Models = preload("res://scripts/model_assets.gd")
const Motion = preload("res://scripts/hero_motion.gd")
const WALK_SPEED := 4.8
const SPRINT_SPEED := 8.2
const CROUCH_SPEED := 2.15
const JUMP_VELOCITY := 5.2
const STANDING_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.17
const ACCELERATION := 19.0
const BRAKING := 25.0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var yaw := 0.0
var pitch := -0.24
var look_finger := -1
var visual: Node3D
var fallback_mesh: MeshInstance3D
var collider: CollisionShape3D
var camera_pivot: Node3D
var anim: AnimationPlayer
var skeleton: Skeleton3D
var procedural := false
var phase := 0.0
var crouched := false
var sprinting := false
var jump_buffer := 0.0
var coyote := 0.0
var movement_direction := Vector3.ZERO
var rest_rotations := {}
var rest_positions := {}
var rig_bones := {}
var mode := ""
var motion = Motion.new()
var motion_ready := false
var idle_elapsed := 0.0
var idle_wait := 3.5
var idle_clip := ""
var idle_gesture := false
var attack_variant := ""
var attack_clip := ""
var interaction_motion := 0.0
var interaction_clip := ""
var interaction_yaw := 0.0
var interaction_side := false
var mount_remaining := 0.0
var mount_duration := .42
var mount_side := 1.0
var dismount_remaining := 0.0
var dismount_from := Vector3.ZERO
var dismount_yaw_from := 0.0
var dismount_yaw_to := 0.0
var leg_ik: Array[SkeletonIK3D]=[]
var leg_sides: Array[String]=[]
var mount_from := Vector3.ZERO
var mount_clip := ""
var mount_yaw_from := 0.0
var landing_motion := 0.0
var last_airborne := false
var last_motion_clip := ""
var clip_cache:Dictionary={}
var real_speed := 0.0
var gait_speed := 1.0
var attack_motion := 0.0
var attack_yaw := 0.0
var crouch_mix := 0.0
var driving_vehicle: CharacterBody3D
var grip_ik: Array[SkeletonIK3D]=[]
var grip_attempted:=false
var walking_layer := 1
var walking_mask := 1

func is_driving() -> bool:
    return is_instance_valid(driving_vehicle)

func is_riding() -> bool:
    return is_driving() and driving_vehicle.get_meta("horse_mount",false)

func enter_vehicle(car: CharacterBody3D) -> void:
    if is_driving() or dismount_remaining>0.0: return
    var starting_pos:=visual.global_position if visual!=null else global_position
    var starting_yaw:=visual.rotation.y if visual!=null else 0.0
    var local_side:=car.to_local(global_position).x
    driving_vehicle=car
    attack_motion=0.0
    interaction_motion=0.0
    landing_motion=0.0
    crouched=false
    mount_duration=.94 if is_riding() else .42
    mount_remaining=mount_duration
    mount_side=-1.0 if local_side<0 else 1.0
    mount_yaw_from=starting_yaw
    mount_clip=motion.path(("mount_" if is_riding() else "board_")+("left" if local_side<0 else "right")) if motion_ready else ""
    walking_layer=collision_layer
    walking_mask=collision_mask
    collision_layer=0
    collision_mask=0
    velocity=Vector3.ZERO
    global_position=car.global_position
    if visual!=null:
        visual.show()
        mount_from=to_local(starting_pos)
        visual.position=mount_from
        if not mount_clip.is_empty(): _play_clip(mount_clip,.07,1.0,true)
        _vehicle_pose(0.0,Vector2.ZERO)
    if fallback_mesh!=null: fallback_mesh.hide()
    yaw=car.rotation.y
    pitch=-.29
    camera_pivot.position.y=2.3
    camera_pivot.rotation=Vector3(pitch,yaw,0)
    var arm: SpringArm3D=camera_pivot.get_node("CameraArm")
    arm.spring_length=8.5
    arm.add_excluded_object(car.get_rid())
    car.set_occupied(true)

func leave_vehicle(ground: Vector3) -> void:
    if not is_driving(): return
    var arm: SpringArm3D=camera_pivot.get_node("CameraArm")
    arm.remove_excluded_object(driving_vehicle.get_rid())
    arm.spring_length=5.2
    var was_riding:=is_riding()
    var exit_side:=driving_vehicle.to_local(ground).x
    var exit_yaw:=driving_vehicle.rotation.y+PI
    var animate_exit:=was_riding and visual!=null and ground.distance_to(driving_vehicle.global_position)<3.8
    var old_visual_position:=visual.global_position if visual!=null else global_position
    var old_visual_yaw:=visual.rotation.y if visual!=null else exit_yaw
    _release_grips()
    driving_vehicle.set_occupied(false)
    driving_vehicle=null
    mount_remaining=0.0
    global_position=ground
    collision_layer=walking_layer
    collision_mask=walking_mask
    velocity=Vector3.ZERO
    crouched=false
    jump_buffer=0.0
    coyote=0.0
    camera_pivot.position.y=1.63
    if visual!=null:
        visual.position=Vector3.ZERO
        visual.rotation=Vector3(0,exit_yaw,0)
        if animate_exit:
            dismount_remaining=.78
            dismount_from=to_local(old_visual_position)
            dismount_yaw_from=old_visual_yaw
            # Face the safe landing side as the rider puts both feet down.
            var out:=ground-old_visual_position
            dismount_yaw_to=atan2(out.x,out.z)
            visual.position=dismount_from
            visual.rotation.y=old_visual_yaw
        visual.show()
        if skeleton!=null and procedural: skeleton.reset_bone_poses()
        if motion_ready:
            interaction_clip=motion.path(("dismount_" if was_riding else "exit_car_")+("left" if exit_side<0 else "right"))
            interaction_motion=.78 if animate_exit else .42
            interaction_yaw=dismount_yaw_to if animate_exit else exit_yaw
            _play_clip(interaction_clip,.08,1.0,true)
    elif fallback_mesh!=null: fallback_mesh.show()

func _ready() -> void:
    floor_snap_length = 0.25
    if not OS.has_feature("mobile") and not DisplayServer.is_touchscreen_available():
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func configure_model(model: Node3D, placeholder: MeshInstance3D, collision: CollisionShape3D, pivot: Node3D) -> void:
    visual = model
    fallback_mesh = placeholder
    collider = collision
    camera_pivot = pivot
    camera_pivot.rotation = Vector3(pitch, yaw, 0)
    if visual == null:
        return
    # The supplied hero's face points towards +Z in the imported GLB.
    visual.rotation.y = PI
    anim = Models.animation_player(visual)
    var found := visual.find_children("*", "Skeleton3D", true, false)
    if not found.is_empty():
        skeleton = found[0] as Skeleton3D
        for name in Motion.BONES:
            var index := skeleton.find_bone(name)
            if index >= 0:
                rig_bones[name] = index
                rest_rotations[name] = skeleton.get_bone_rest(index).basis.get_rotation_quaternion()
                rest_positions[name] = skeleton.get_bone_rest(index).origin
        motion_ready=motion.setup(anim,skeleton)
        if motion_ready:
            idle_clip=_clip(["idle_breath","idle","repos"])
            _play_clip(idle_clip,.10,1.0,true)

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        _rotate_camera(event.relative)
    if event.is_action_pressed("ui_cancel"):
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    if event.is_action_pressed("interact"):
        var scene := get_tree().current_scene
        if scene and scene.has_method("interact"):
            scene.interact()
    if event.is_action_pressed("attack"):
        var scene := get_tree().current_scene
        if scene and scene.has_method("attack"): scene.attack()

func _notification(what: int) -> void:
    if what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
        look_finger = -1
        jump_buffer = 0.0

func _rotate_camera(relative: Vector2) -> void:
    yaw -= relative.x * 0.003
    pitch = clampf(pitch - relative.y * 0.002, -0.72, 0.30)

func camera_basis() -> Basis:
    return Basis(Vector3.UP, yaw)

func _controls():
    var scene := get_tree().current_scene
    if scene != null and "mobile_controls" in scene:
        return scene.mobile_controls
    return null

func _physics_process(delta: float) -> void:
    var mobile = _controls()
    if is_instance_valid(mobile):
        var drag:Vector2=mobile.consume_camera_drag()
        if drag.length_squared()>.001: _rotate_camera(drag*2.15)
    attack_motion=maxf(0,attack_motion-delta)
    interaction_motion=maxf(0,interaction_motion-delta)
    landing_motion=maxf(0,landing_motion-delta)
    if dismount_remaining>0.0:
        _dismount_pose(delta)
        return
    var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    if is_instance_valid(mobile):
        var analog: Vector2 = mobile.movement_vector()
        if analog.length_squared() > input_dir.length_squared():
            input_dir = analog
    var wants_crouch: bool = Input.is_action_pressed("crouch") or (is_instance_valid(mobile) and mobile.held("crouch"))
    var wants_sprint: bool = Input.is_action_pressed("sprint") or (is_instance_valid(mobile) and mobile.held("sprint"))
    if is_driving():
        var jump_press:bool=Input.is_action_just_pressed("jump")
        if is_instance_valid(mobile) and mobile.consume_jump():jump_press=true
        var brake:bool=wants_crouch
        if is_riding():
            if jump_press and mount_remaining<=0.0:driving_vehicle.request_jump()
        else:
            brake=brake or Input.is_action_pressed("jump") or (is_instance_valid(mobile) and mobile.held("jump"))
        var old_yaw:=driving_vehicle.rotation.y
        if is_riding() and mount_remaining>0.0:
            # A horse waits for the rider to settle; do not jump halfway aboard.
            driving_vehicle.drive(Vector2.ZERO,true,false,delta)
        else:
            driving_vehicle.drive(input_dir,brake,wants_sprint,delta)
        global_position=driving_vehicle.global_position
        _vehicle_pose(delta,input_dir)
        yaw+=angle_difference(old_yaw,driving_vehicle.rotation.y)
        camera_pivot.rotation.y=lerp_angle(camera_pivot.rotation.y,yaw,1.0-exp(-16.0*delta))
        camera_pivot.rotation.x=lerpf(camera_pivot.rotation.x,pitch,1.0-exp(-16.0*delta))
        return
    var wants_jump: bool = Input.is_action_just_pressed("jump")
    if is_instance_valid(mobile) and mobile.consume_jump():
        wants_jump = true
    if wants_jump:
        jump_buffer = 0.14
    else:
        jump_buffer = maxf(0.0, jump_buffer - delta)
    if is_on_floor():
        coyote = 0.10
    else:
        coyote = maxf(0.0, coyote - delta)
        velocity.y -= gravity * delta

    if wants_crouch and is_on_floor():
        crouched = true
    elif crouched and _can_stand():
        crouched = false
    _update_collision(delta)
    sprinting = wants_sprint and not crouched and input_dir.length() > 0.15
    var speed := CROUCH_SPEED if crouched else (SPRINT_SPEED if sprinting else WALK_SPEED)
    var game := get_tree().current_scene
    if game!=null and game.has_method("hero_level"):
        speed *= 1.0+minf(.12,float(game.hero_level()-1)*.018)
    var direction := camera_basis() * Vector3(input_dir.x, 0.0, input_dir.y)
    movement_direction = direction
    # Moving deliberately cancels a standing gesture; never block joystick input.
    if direction.length_squared()>.16: interaction_motion=0.0
    var target := direction * speed
    var accel := (ACCELERATION if direction.length_squared() > 0.001 else BRAKING) if is_on_floor() else 9.0
    velocity.x = move_toward(velocity.x, target.x, accel * delta)
    velocity.z = move_toward(velocity.z, target.z, accel * delta)
    if jump_buffer > 0.0 and coyote > 0.0 and not crouched:
        velocity.y = JUMP_VELOCITY
        jump_buffer = 0.0
        coyote = 0.0
    var was_airborne:=not is_on_floor()
    move_and_slide()
    real_speed=Vector2(get_real_velocity().x,get_real_velocity().z).length()
    if (was_airborne or last_airborne) and is_on_floor() and attack_motion<=0.0 and interaction_motion<=0.0:
        landing_motion=.28
        AudioDirector.effect(self,"land")
    last_airborne=not is_on_floor()

    if camera_pivot != null:
        camera_pivot.rotation.y = lerp_angle(camera_pivot.rotation.y, yaw, 1.0 - exp(-16.0 * delta))
        camera_pivot.rotation.x = lerpf(camera_pivot.rotation.x, pitch, 1.0 - exp(-16.0 * delta))
        camera_pivot.position.y = lerpf(camera_pivot.position.y, 1.35 if crouched else 1.63, 1.0 - exp(-9.0 * delta))
    if visual!=null and attack_motion>0:
        visual.rotation.y=lerp_angle(visual.rotation.y,attack_yaw,1.0-exp(-22.0*delta))
    elif visual!=null and interaction_motion>0:
        visual.rotation.y=lerp_angle(visual.rotation.y,interaction_yaw,1.0-exp(-17.0*delta))
    elif visual != null and direction.length_squared() > 0.015:
        var desired_yaw := atan2(direction.x, direction.z)
        visual.rotation.y = lerp_angle(visual.rotation.y, desired_yaw, 1.0 - exp(-12.0 * delta))
    _animate(delta)

func play_attack(target: Vector3) -> void:
    if is_driving(): return
    var direction:=target-global_position
    direction.y=0
    attack_yaw=atan2(direction.x,direction.z) if direction.length_squared()>.001 else yaw+PI
    interaction_motion=0.0
    attack_variant=motion.choose_attack(is_on_floor(),crouched) if motion_ready else "punch_right"
    attack_clip=motion.path(attack_variant) if motion_ready else _clip(["attack_melee","attack","slash","punch","hit"])
    attack_motion=motion.duration(attack_variant) if motion_ready else .46
    AudioDirector.effect(self,"swing")
    # A fresh button press always starts a fresh strike, even if a fallback clip repeats.
    if not attack_clip.is_empty(): _play_clip(attack_clip,.055,1.0,true)

func play_interaction(kind: String, target: Vector3) -> void:
    if is_driving() or attack_motion>0.0 or not motion_ready: return
    var aim:=target-global_position
    aim.y=0
    interaction_yaw=atan2(aim.x,aim.z) if aim.length_squared()>.001 else (visual.rotation.y if visual!=null else yaw+PI)
    interaction_side=not interaction_side
    var side:="right" if interaction_side else "left"
    var variant:="pickup_"+side if kind=="pickup" else ("reach_"+side if kind in ["reach","use"] else "scan_"+side)
    interaction_clip=motion.path(variant)
    if kind=="talk":
        interaction_clip=_clip(["wave","talk"])
    if interaction_clip.is_empty(): return
    interaction_motion=minf(anim.get_animation(interaction_clip).length,.95)
    _play_clip(interaction_clip,.08,1.0,true)

func _play_clip(clip: String, blend: float, rate: float, restart: bool=false) -> void:
    if clip.is_empty() or anim==null or not anim.has_animation(clip): return
    if procedural:
        if skeleton!=null: skeleton.reset_bone_poses()
        procedural=false
    if restart or anim.current_animation!=clip:
        anim.play(clip,blend)
    anim.speed_scale=rate
    last_motion_clip=clip

func _can_stand() -> bool:
    if collider == null or not is_inside_tree():
        return true
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.42
    capsule.height = STANDING_HEIGHT
    var query := PhysicsShapeQueryParameters3D.new()
    query.shape = capsule
    query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, STANDING_HEIGHT / 2.0 + 0.04, 0))
    query.collision_mask = collision_mask
    query.exclude = [get_rid()]
    query.collide_with_areas = false
    return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func _update_collision(delta: float) -> void:
    if collider == null or not collider.shape is CapsuleShape3D:
        return
    var shape := collider.shape as CapsuleShape3D
    var target := CROUCH_HEIGHT if crouched else STANDING_HEIGHT
    shape.height = move_toward(shape.height, target, 4.6 * delta)
    collider.position.y = shape.height / 2.0
    if fallback_mesh != null and fallback_mesh.visible and fallback_mesh.mesh is CapsuleMesh:
        (fallback_mesh.mesh as CapsuleMesh).height = shape.height
        fallback_mesh.position.y = shape.height / 2.0

func _clip(candidates: Array) -> String:
    if anim == null:
        return ""
    var key:=str(candidates)
    if clip_cache.has(key): return clip_cache[key]
    var names := anim.get_animation_list()
    for candidate in candidates:
        for clip in names:
            var word := String(clip).to_lower().replace(" ", "_").replace("-", "_")
            if word == candidate or word.ends_with("/" + candidate) or word.ends_with("|" + candidate):
                clip_cache[key]=String(clip)
                return String(clip)
    for candidate in candidates:
        for clip in names:
            var word := String(clip).to_lower().replace(" ", "_").replace("-", "_")
            if word.contains(candidate) and not word.contains("back") and not word.contains("strafe") and not word.contains("turn"):
                if candidate == "walk" and word.contains("crouch"):
                    continue
                clip_cache[key]=String(clip)
                return String(clip)
    clip_cache[key]=""
    return ""

func _vehicle_pose(delta: float, input_dir: Vector2) -> void:
    if visual==null or not is_driving(): return
    var riding:=is_riding()
    if riding:
        _horse_pose(delta,input_dir)
        return
    var vehicle_speed:=absf(float(driving_vehicle.speed))
    var target_yaw:=driving_vehicle.rotation.y+PI
    var steer:=input_dir.x
    if not riding: steer=float(driving_vehicle.steering)
    var turn:="left" if steer<-.22 else ("right" if steer>.22 else "center")
    mount_remaining=maxf(0,mount_remaining-delta)
    var mounting:=mount_remaining>0.0
    var blend:=smoothstep(0.0,1.0,1.0-mount_remaining/mount_duration)
    visual.rotation.y=lerp_angle(mount_yaw_from,target_yaw,blend) if mounting else target_yaw
    var clip:=""
    var rate:=1.0
    if mounting and not mount_clip.is_empty():
        clip=mount_clip
        rate=1.28
    elif motion_ready:
        clip=motion.path("drive_"+turn)
    if not clip.is_empty():
        if not mounting: anim.get_animation(clip).loop_mode=Animation.LOOP_NONE if clip.ends_with("/ride_jump") else Animation.LOOP_LINEAR
        _play_clip(clip,.14,rate)
    elif skeleton!=null:
        if not procedural:
            if anim!=null: anim.stop()
            skeleton.reset_bone_poses()
            procedural=true
        _bone("UpperLeg_L",-1.02 if riding else -1.35,delta)
        _bone("UpperLeg_R",-1.02 if riding else -1.35,delta)
        _bone("LowerLeg_L",1.20,delta)
        _bone("LowerLeg_R",1.20,delta)
        _bone("Spine",.10,delta)
        _bone("UpperArm_L",-.67-steer*.17,delta)
        _bone("UpperArm_R",-.67+steer*.17,delta)
        _bone("ForeArm_L",-.80+steer*.18,delta)
        _bone("ForeArm_R",-.80-steer*.18,delta)
    phase+=delta*clampf(vehicle_speed*1.25,0.0,15.0)
    var seat_local:=Vector3(0,driving_vehicle.saddle_height,driving_vehicle.saddle_offset) if riding else Vector3(-.36,.91,.17)
    var saddle:=to_local(driving_vehicle.to_global(seat_local))
    var hips:=Vector3(0,.86,0)
    if skeleton!=null and rig_bones.has("Hips"):
        var hip_index: int=rig_bones["Hips"]
        hips=visual.to_local(skeleton.to_global(skeleton.get_bone_global_pose(hip_index).origin))
    var seat: Vector3=saddle-visual.basis*hips
    seat.y+=sin(phase)*.025*clampf(vehicle_speed/4.0,0.0,1.0) if riding else sin(phase)*.005
    visual.position=mount_from.lerp(seat,blend) if mounting else seat
    if not mounting and not grip_attempted: _connect_grips()

func _horse_pose(delta:float,input_dir:Vector2)->void:
    var horse=driving_vehicle
    var speed:float=absf(horse.speed)
    mount_remaining=maxf(0.0,mount_remaining-delta)
    var mounting:=mount_remaining>0.0
    var t:=clampf(1.0-mount_remaining/mount_duration,0.0,1.0)
    var target_yaw:float=horse.rotation.y+PI
    var blend:=smoothstep(.20,.84,t)
    var tilt:float=horse.rider_pitch() if horse.has_method("rider_pitch") else 0.0
    visual.rotation=Vector3(tilt*.55*blend,lerp_angle(mount_yaw_from,target_yaw,blend) if mounting else target_yaw,clampf(input_dir.x,-1,1)*.075*blend if not mounting else .08*mount_side*sin(PI*t))
    var clip:=""
    var rate:=1.0
    var gait:String=horse.gait if "gait" in horse else "idle"
    if mounting:
        clip=mount_clip
    elif motion_ready:
        clip=motion.path("ride_jump" if horse.jumping else "ride_"+gait)
    if not clip.is_empty():
        if not mounting and not horse.jumping and horse.anim!=null and horse.anim.is_playing() and horse.anim.current_animation_length>.001:
            rate=clampf(anim.get_animation(clip).length*horse.anim.speed_scale/horse.anim.current_animation_length,.30,2.4)
        _play_clip(clip,.10,rate)
        # Keep the jog of the pelvis and arms on the same beat as the horse.
        # Avoid repeatedly seeking the non-looped boarding/jump clips.
        if not mounting and not horse.jumping and gait!="idle" and "gait_phase" in horse and horse.anim!=null:
            var length:=anim.get_animation(clip).length
            var ph:float=horse.gait_phase
            var drift:=absf(wrapf(anim.current_animation_position/length-ph,-.5,.5))
            if drift>.09:anim.seek(ph*length,true)
    var saddle:=to_local(horse.rider_seat()) if horse.has_method("rider_seat") else to_local(horse.to_global(Vector3(0,horse.saddle_height,horse.saddle_offset)))
    var hips:=Vector3(0,.90,0)
    if skeleton!=null and rig_bones.has("Hips"):
        skeleton.force_update_all_bone_transforms()
        hips=visual.to_local(skeleton.to_global(skeleton.get_bone_global_pose(rig_bones["Hips"]).origin))
    var seat:=saddle-visual.basis*hips
    # A true rise in the stirrups at trot/gallop, and a forward two-point
    # posture during takeoff, instead of an independent floating body.
    var phase_now:float=horse.gait_phase if "gait_phase" in horse else 0.0
    var rise:float=0.0
    if not mounting:
        if horse.jumping:rise=.10*sin(PI*clampf(horse.jump_time/1.10,0.0,1.0))
        elif gait=="trot":rise=.075*(.5-.5*cos(TAU*phase_now*2.0))
        elif gait=="gallop":rise=.065*(.5-.5*cos(TAU*phase_now))
    seat.y+=rise
    if mounting:
        # Keep the body on the approach side until the near leg is lifted,
        # then arc up and over the saddle before settling.
        var f:=smoothstep(.10,.92,t)
        visual.position=mount_from.lerp(seat,f)
        visual.position.y+=.23*sin(PI*t)
    else:
        visual.position=seat
        if not grip_attempted:_connect_grips()
        _update_leg_poles()

func _dismount_pose(delta:float)->void:
    dismount_remaining=maxf(0.0,dismount_remaining-delta)
    var t:=1.0-dismount_remaining/.78
    velocity=Vector3(0,-gravity*delta,0)
    move_and_slide()
    if visual!=null:
        var f:=smoothstep(.12,1.0,t)
        visual.position=dismount_from.lerp(Vector3.ZERO,f)+Vector3.UP*(.12*sin(PI*t))
        visual.rotation=Vector3(0,lerp_angle(dismount_yaw_from,dismount_yaw_to,smoothstep(.35,1.0,t)),0)
        if dismount_remaining<=0.0:visual.position=Vector3.ZERO
    if camera_pivot!=null:
        camera_pivot.rotation.y=lerp_angle(camera_pivot.rotation.y,yaw,1.0-exp(-16.0*delta))

func _connect_grips() -> void:
    grip_attempted=true
    if skeleton==null or not is_instance_valid(driving_vehicle): return
    for hand in ["L","R"]:
        var meta: String="hand_target_"+String(hand)
        if not driving_vehicle.has_meta(meta): continue
        var target:Node3D=driving_vehicle.get_meta(meta)
        if not is_instance_valid(target): continue
        var start_idx:=skeleton.find_bone("UpperArm_"+hand)
        var tip_idx:=skeleton.find_bone("Hand_"+hand)
        if start_idx<0 or tip_idx<0: continue
        var ancestor:=skeleton.get_bone_parent(tip_idx)
        while ancestor>=0 and ancestor!=start_idx:
            ancestor=skeleton.get_bone_parent(ancestor)
        if ancestor!=start_idx: continue
        var ik:=SkeletonIK3D.new()
        ik.name="GripIK_"+hand
        ik.root_bone=skeleton.get_bone_name(start_idx)
        ik.tip_bone=skeleton.get_bone_name(tip_idx)
        skeleton.add_child(ik)
        ik.override_tip_basis=false
        ik.max_iterations=12
        ik.min_distance=.018
        ik.target_node=ik.get_path_to(target)
        ik.start()
        grip_ik.append(ik)
    if is_riding():
        for side in ["L","R"]:
            var marker:String="foot_target_"+side
            if not driving_vehicle.has_meta(marker):continue
            var foot:Node3D=driving_vehicle.get_meta(marker)
            if not is_instance_valid(foot):continue
            var upper:=skeleton.find_bone("UpperLeg_"+side)
            var tip:=skeleton.find_bone("Foot_"+side)
            if upper<0 or tip<0:continue
            var ik:=SkeletonIK3D.new()
            ik.name="StirrupIK_"+side
            ik.root_bone=skeleton.get_bone_name(upper)
            ik.tip_bone=skeleton.get_bone_name(tip)
            ik.override_tip_basis=false
            ik.use_magnet=true
            ik.max_iterations=16
            ik.min_distance=.012
            skeleton.add_child(ik)
            ik.target_node=ik.get_path_to(foot)
            leg_ik.append(ik)
            leg_sides.append(side)
            ik.start()
        _update_leg_poles()

func _update_leg_poles()->void:
    if skeleton==null or not is_instance_valid(driving_vehicle):return
    for i in leg_ik.size():
        var key:String="knee_target_"+leg_sides[i]
        if driving_vehicle.has_meta(key):
            var knee:Node3D=driving_vehicle.get_meta(key)
            if is_instance_valid(knee):leg_ik[i].magnet=skeleton.to_local(knee.global_position)

func _release_grips() -> void:
    for ik in grip_ik:
        if is_instance_valid(ik):
            ik.stop()
            ik.queue_free()
    grip_ik.clear()
    for ik in leg_ik:
        if is_instance_valid(ik):
            ik.stop()
            ik.queue_free()
    leg_ik.clear()
    leg_sides.clear()
    grip_attempted=false

func _animate(delta: float) -> void:
    if visual == null: return
    var horizontal:=real_speed
    var moving:=horizontal>.16
    var next_mode:="idle"
    var candidates:Array=[]
    var custom:=""
    var loop:=true
    var rate:=1.0
    if attack_motion>0:
        next_mode="attack"
        loop=false
        custom=attack_clip
        candidates=["attack_melee","attack"]
    elif interaction_motion>0 and is_on_floor():
        next_mode="interaction"
        custom=interaction_clip
        loop=false
    elif not is_on_floor():
        next_mode="jump" if velocity.y>=0.0 else "fall"
        candidates=["jump_forward","jump","saut"] if velocity.y>=0.0 else ["fall","jump","saut"]
        loop=next_mode=="fall"
    elif landing_motion>0.0 and horizontal<2.0 and motion_ready:
        next_mode="land"
        custom=motion.path("land")
        loop=false
    elif crouched:
        next_mode="crouch_walk" if moving else "crouch"
        candidates=["crouch_walk","sneak","crouch"] if moving else ["crouch_idle","crouch","kneel"]
        if moving:
            if motion_ready: custom=motion.path("crouch_cycle")
            rate=clampf(horizontal/1.6,.30,1.65)
    elif moving:
        # Hysteresis stops walk/run flicker with an analogue joystick and slope collisions.
        if horizontal>6.1 or (mode=="sprint" and horizontal>5.5):
            next_mode="sprint"
            candidates=["sprint","run","course"]
            if motion_ready: custom=motion.path("sprint_cycle")
            rate=clampf(horizontal/6.4,.65,1.55)
        elif horizontal>3.0 or (mode=="run" and horizontal>2.55):
            next_mode="run"
            candidates=["run","course","sprint","walk"]
            if motion_ready: custom=motion.path("run_cycle")
            rate=clampf(horizontal/4.0,.65,1.50)
        else:
            next_mode="walk"
            candidates=["walk","marche","run"]
            if motion_ready: custom=motion.path("walk_cycle")
            rate=clampf(horizontal/1.85,.30,1.70)
    else:
        if mode!="idle" and mode!="idle_gesture":
            idle_elapsed=0.0
            idle_wait=motion.rng.randf_range(2.5,5.5) if motion_ready else 4.0
            idle_gesture=false
            idle_clip=""
        idle_elapsed+=delta
        if idle_gesture and idle_elapsed>=motion.duration(motion.last_idle):
            idle_gesture=false
            idle_elapsed=0.0
            idle_wait=motion.rng.randf_range(2.2,5.4)
        elif not idle_gesture and idle_elapsed>=idle_wait and motion_ready:
            idle_gesture=true
            idle_elapsed=0.0
            idle_clip=motion.path(motion.choose_idle())
        if idle_gesture:
            next_mode="idle_gesture"
            custom=idle_clip
            loop=false
        else: candidates=["idle_breath","idle","repos","stand"]
    var changed:=mode!=next_mode
    mode=next_mode
    var clip:=custom if not custom.is_empty() else _clip(candidates)
    if not clip.is_empty() and anim!=null:
        anim.get_animation(clip).loop_mode=Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
        gait_speed=lerpf(gait_speed,rate,1.0-exp(-12.0*delta)) if loop else rate
        if not loop and not changed and last_motion_clip==clip and not anim.is_playing():
            return
        _play_clip(clip,.10 if changed else .14,gait_speed)
        return
    if skeleton==null: return
    if not procedural:
        if anim!=null: anim.stop()
        skeleton.reset_bone_poses()
        procedural=true
    _procedural_pose(delta,horizontal)
    if attack_motion>0:
        var swing:=sin(clampf(1.0-attack_motion/.46,0,1)*PI)
        _bone("Spine",-.15*swing,delta)
        _bone("UpperArm_R",-1.7*swing,delta)
        _bone("ForeArm_R",-1.15*swing,delta)

func _bone(name: String, angle: float, delta: float) -> void:
    if not rig_bones.has(name):
        return
    var idx: int = rig_bones[name]
    var rest: Quaternion = rest_rotations[name]
    var desired := rest * Quaternion(Vector3.RIGHT, angle)
    skeleton.set_bone_pose_rotation(idx, skeleton.get_bone_pose_rotation(idx).slerp(desired, 1.0 - exp(-18.0 * delta)))

func _procedural_pose(delta: float, horizontal: float) -> void:
    phase += delta * (13.5 if sprinting else (7.5 if crouched else 8.8))
    crouch_mix = move_toward(crouch_mix, 1.0 if crouched else 0.0, delta * 6.0)
    var mag := clampf(horizontal / WALK_SPEED, 0.0, 1.0)
    var step := sin(phase) * mag * (0.72 if sprinting else 0.43)
    var airborne := not is_on_floor()
    var crouch_amount := crouch_mix
    var thigh := -0.76 * crouch_amount
    var knee := 1.55 * crouch_amount
    if airborne:
        thigh = -0.30
        knee = 0.66
        step *= 0.25
    _bone("UpperLeg_L", thigh + step * (1.0 - crouch_amount * 0.5), delta)
    _bone("UpperLeg_R", thigh - step * (1.0 - crouch_amount * 0.5), delta)
    _bone("LowerLeg_L", knee + maxf(0.0, -step) * 0.7, delta)
    _bone("LowerLeg_R", knee + maxf(0.0, step) * 0.7, delta)
    _bone("Foot_L", -0.79 * crouch_amount, delta)
    _bone("Foot_R", -0.79 * crouch_amount, delta)
    _bone("Spine", 0.22 * crouch_amount + (0.14 if sprinting else 0.025 * sin(phase * 0.35)), delta)
    _bone("UpperArm_L", -step * 0.8 - 0.18 * crouch_amount, delta)
    _bone("UpperArm_R", step * 0.8 - 0.18 * crouch_amount, delta)
    _bone("ForeArm_L", -0.36 if sprinting else -0.12 - 0.15 * crouch_amount, delta)
    _bone("ForeArm_R", -0.36 if sprinting else -0.12 - 0.15 * crouch_amount, delta)
    if rig_bones.has("Hips"):
        var hip: int = rig_bones["Hips"]
        var origin: Vector3 = rest_positions["Hips"]
        var offset := Vector3(0, -0.165 * crouch_amount + (0.012 * absf(sin(phase)) * mag if not airborne else 0.0), 0)
        skeleton.set_bone_pose_position(hip, skeleton.get_bone_pose_position(hip).lerp(origin + offset, 1.0 - exp(-18.0 * delta)))



