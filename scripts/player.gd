extends CharacterBody3D

const Models = preload("res://scripts/model_assets.gd")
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
const IDLE_VARIANTS := ["idle_breath", "idle_weight_shift", "idle_breath", "look_around", "idle_breath", "stretch"]
var idle_index := 0
var idle_elapsed := 0.0
var idle_clip := "idle_breath"
var attack_motion := 0.0
var attack_yaw := 0.0
var crouch_mix := 0.0
var driving_vehicle: CharacterBody3D
var walking_layer := 1
var walking_mask := 1

func is_driving() -> bool:
    return is_instance_valid(driving_vehicle)

func is_riding() -> bool:
    return is_driving() and driving_vehicle.get_meta("horse_mount",false)

func enter_vehicle(car: CharacterBody3D) -> void:
    if is_driving(): return
    driving_vehicle=car
    walking_layer=collision_layer
    walking_mask=collision_mask
    collision_layer=0
    collision_mask=0
    velocity=Vector3.ZERO
    if visual!=null:
        if is_riding():
            visual.show()
            _riding_pose(.2)
        else: visual.hide()
    if fallback_mesh!=null: fallback_mesh.hide()
    global_position=car.global_position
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
    driving_vehicle.set_occupied(false)
    driving_vehicle=null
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
        visual.show()
        if skeleton!=null and procedural: skeleton.reset_bone_poses()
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
        for name in ["Hips", "Spine", "Chest", "UpperLeg_L", "UpperLeg_R", "LowerLeg_L", "LowerLeg_R", "Foot_L", "Foot_R", "UpperArm_L", "UpperArm_R", "ForeArm_L", "ForeArm_R"]:
            var index := skeleton.find_bone(name)
            if index >= 0:
                rig_bones[name] = index
                rest_rotations[name] = skeleton.get_bone_rest(index).basis.get_rotation_quaternion()
                rest_positions[name] = skeleton.get_bone_rest(index).origin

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
    var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    if is_instance_valid(mobile):
        var analog: Vector2 = mobile.movement_vector()
        if analog.length_squared() > input_dir.length_squared():
            input_dir = analog
    var wants_crouch: bool = Input.is_action_pressed("crouch") or (is_instance_valid(mobile) and mobile.held("crouch"))
    var wants_sprint: bool = Input.is_action_pressed("sprint") or (is_instance_valid(mobile) and mobile.held("sprint"))
    if is_driving():
        var brake: bool = wants_crouch or Input.is_action_pressed("jump") or (is_instance_valid(mobile) and mobile.held("jump"))
        if is_instance_valid(mobile): mobile.consume_jump()
        var old_yaw:=driving_vehicle.rotation.y
        driving_vehicle.drive(input_dir,brake,wants_sprint,delta)
        global_position=driving_vehicle.global_position
        if is_riding(): _riding_pose(delta)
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
    var target := direction * speed
    var accel := (ACCELERATION if direction.length_squared() > 0.001 else BRAKING) if is_on_floor() else 9.0
    velocity.x = move_toward(velocity.x, target.x, accel * delta)
    velocity.z = move_toward(velocity.z, target.z, accel * delta)
    if jump_buffer > 0.0 and coyote > 0.0 and not crouched:
        velocity.y = JUMP_VELOCITY
        jump_buffer = 0.0
        coyote = 0.0
    move_and_slide()

    if camera_pivot != null:
        camera_pivot.rotation.y = lerp_angle(camera_pivot.rotation.y, yaw, 1.0 - exp(-16.0 * delta))
        camera_pivot.rotation.x = lerpf(camera_pivot.rotation.x, pitch, 1.0 - exp(-16.0 * delta))
        camera_pivot.position.y = lerpf(camera_pivot.position.y, 1.35 if crouched else 1.63, 1.0 - exp(-9.0 * delta))
    if visual!=null and attack_motion>0:
        visual.rotation.y=lerp_angle(visual.rotation.y,attack_yaw,1.0-exp(-22.0*delta))
    elif visual != null and direction.length_squared() > 0.015:
        var desired_yaw := atan2(direction.x, direction.z)
        visual.rotation.y = lerp_angle(visual.rotation.y, desired_yaw, 1.0 - exp(-12.0 * delta))
    _animate(delta)

func play_attack(target: Vector3) -> void:
    var direction:=target-global_position
    direction.y=0
    attack_yaw=atan2(direction.x,direction.z) if direction.length_squared()>.001 else yaw+PI
    attack_motion=.68 if anim!=null and anim.has_animation("attack_melee") else .46
    # Hero hits visually even when the imported model has no matching attack clip.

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
    var names := anim.get_animation_list()
    for candidate in candidates:
        for clip in names:
            var word := String(clip).to_lower().replace(" ", "_").replace("-", "_")
            if word == candidate or word.ends_with("/" + candidate) or word.ends_with("|" + candidate):
                return String(clip)
    for candidate in candidates:
        for clip in names:
            var word := String(clip).to_lower().replace(" ", "_").replace("-", "_")
            if word.contains(candidate) and not word.contains("back") and not word.contains("strafe") and not word.contains("turn"):
                if candidate == "walk" and word.contains("crouch"):
                    continue
                return String(clip)
    return ""

func _riding_pose(delta: float) -> void:
    if visual==null: return
    visual.rotation.y=driving_vehicle.rotation.y+PI
    var horse_speed:=absf(float(driving_vehicle.speed))
    var riding_clip:=_clip(["ride_gallop","ride_trot","ride"] if horse_speed>5.0 else (["ride_trot","ride"] if horse_speed>0.6 else ["ride","horse_riding","riding","mounted"]))
    if riding_clip!="" and anim!=null:
        if procedural and skeleton!=null: skeleton.reset_bone_poses()
        procedural=false
        if anim.current_animation!=riding_clip: anim.play(riding_clip,.12)
        anim.get_animation(riding_clip).loop_mode=Animation.LOOP_LINEAR
        anim.speed_scale=1.0
    elif skeleton!=null:
        if not procedural:
            if anim!=null: anim.stop()
            skeleton.reset_bone_poses()
            procedural=true
        _bone("UpperLeg_L",-1.02,delta)
        _bone("UpperLeg_R",-1.02,delta)
        _bone("LowerLeg_L",1.2,delta)
        _bone("LowerLeg_R",1.2,delta)
        _bone("Spine",.10,delta)
        _bone("UpperArm_L",-.52,delta)
        _bone("UpperArm_R",-.52,delta)
        _bone("ForeArm_L",-1.0,delta)
        _bone("ForeArm_R",-1.0,delta)
        for side in ["L","R"]:
            var name: String="UpperLeg_"+side
            if rig_bones.has(name):
                var idx: int=rig_bones[name]
                var rest: Quaternion=rest_rotations[name]
                var desired:=rest*Quaternion(Vector3.RIGHT,-1.02)*Quaternion(Vector3.FORWARD,.48 if side=="L" else -.48)
                skeleton.set_bone_pose_rotation(idx,skeleton.get_bone_pose_rotation(idx).slerp(desired,1.0-exp(-18.0*delta)))
    phase+=delta*clampf(absf(driving_vehicle.speed)*1.25,0.0,15.0)
    var saddle:=driving_vehicle.to_global(Vector3(0,driving_vehicle.saddle_height,driving_vehicle.saddle_offset))-global_position
    var hips:=Vector3(0,.86,0)
    if skeleton!=null and rig_bones.has("Hips"):
        var hip_index: int=rig_bones["Hips"]
        hips=visual.to_local(skeleton.to_global(skeleton.get_bone_global_pose(hip_index).origin))
    var seat: Vector3=saddle-visual.basis*hips
    seat.y+=sin(phase)*.025*clampf(absf(driving_vehicle.speed)/4.0,0.0,1.0)
    visual.position=seat

func _animate(delta: float) -> void:
    if visual == null:
        return
    var horizontal := Vector2(velocity.x, velocity.z).length()
    var moving := horizontal > 0.2
    var candidates: Array
    var next_mode := "idle"
    if attack_motion>0:
        next_mode="attack"
        candidates=["attack_melee","attack","slash","punch","hit"]
    elif not is_on_floor():
        next_mode = "jump" if velocity.y >= 0.0 else "fall"
        candidates = ["jump_forward", "jump", "saut"] if velocity.y >= 0.0 else ["fall", "jump", "saut"]
    elif crouched:
        next_mode = "crouch_walk" if moving else "crouch"
        candidates = ["crouch_walk", "crouch", "sneak"] if moving else ["crouch_idle", "crouch", "kneel"]
    elif sprinting and moving:
        next_mode = "sprint"
        candidates = ["sprint", "run", "course"]
    elif moving:
        next_mode = "walk"
        candidates = ["walk", "marche", "run"]
    else:
        if mode != "idle":
            idle_index=0
            idle_elapsed=0.0
            idle_clip=IDLE_VARIANTS[0]
        else:
            idle_elapsed+=delta
            var duration:=maxf(2.0,anim.get_animation(idle_clip).length) if anim!=null and anim.has_animation(idle_clip) else 4.5
            if idle_elapsed>=duration:
                idle_index=(idle_index+1)%IDLE_VARIANTS.size()
                idle_clip=IDLE_VARIANTS[idle_index]
                idle_elapsed=0.0
        candidates = [idle_clip, "idle_breath", "idle", "repos", "stand"]
    mode = next_mode
    var clip := _clip(candidates)
    if clip != "" and anim != null:
        if procedural:
            if skeleton != null:
                skeleton.reset_bone_poses()
            procedural = false
        if mode in ["walk", "sprint", "crouch_walk", "fall"]:
            anim.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
        if mode=="idle":
            anim.get_animation(clip).loop_mode=Animation.LOOP_LINEAR if idle_clip=="idle_breath" else Animation.LOOP_NONE
        if anim.current_animation != clip:
            anim.play(clip, 0.14)
        else:
            # One-shot jump/landing should not play from zero every frame.
            if not anim.is_playing() and mode in ["idle", "walk", "sprint", "crouch_walk", "crouch"]:
                anim.play(clip, 0.14)
        anim.speed_scale = clampf(horizontal / (SPRINT_SPEED if mode=="sprint" else WALK_SPEED), 0.75, 1.45) if mode in ["walk", "sprint"] else 1.0
        return
    if skeleton == null:
        return
    if not procedural:
        if anim != null:
            anim.stop()
        skeleton.reset_bone_poses()
        procedural = true
    _procedural_pose(delta, horizontal)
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


